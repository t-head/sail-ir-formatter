//===- DowngradeMaskedIntrinsics.cpp - Masked Intrinsic Rewriter ----------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "llvm/Transforms/Utils/DowngradeMaskedIntrinsics.h"
#include "llvm/ADT/SmallVector.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/DataLayout.h"
#include "llvm/IR/DerivedTypes.h"
#include "llvm/IR/Function.h"
#include "llvm/IR/InstrTypes.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/Module.h"
#include "llvm/IR/Value.h"
#include "llvm/Support/Casting.h"

#include <algorithm>
#include <string>

#define DEBUG_TYPE "masked-intrinsics-downgrade"

using namespace llvm;

bool llvm::downgradeMaskedIntrinsics(Module &M) {
  bool Changed = false;
  SmallVector<Function *, 8> DeclsToUpgrade;
  for (Function &F : M) {
    if (!F.isDeclaration())
      continue;
    unsigned IID = F.getIntrinsicID();
    if (!isMaskedIntrinsic(F.getIntrinsicID()))
      continue;
    if (F.arg_size() != 3)
      continue;
    DeclsToUpgrade.push_back(&F);
  }
  if (DeclsToUpgrade.empty())
    return Changed;

  for (Function *OldFn : DeclsToUpgrade) {
    Intrinsic::ID IID = OldFn->getIntrinsicID();
    bool IsLoadGather =
        (IID == Intrinsic::masked_load || IID == Intrinsic::masked_gather);
    unsigned PtrIdx = IsLoadGather ? 0 : 1;
    Type *RetTy = OldFn->getReturnType();
    Type *PtrTy = PointerType::get(M.getContext(), 0);

    // Build 4-arg function type
    SmallVector<Type *, 4> NewParams;
    if (IsLoadGather) {
      // (ptr, i32, mask, passthru)
      NewParams.push_back(PtrTy);
      NewParams.push_back(Type::getInt32Ty(M.getContext()));
      NewParams.push_back(OldFn->getArg(1)->getType());
      NewParams.push_back(OldFn->getArg(2)->getType());
    } else {
      // (val, ptr, i32, mask)
      NewParams.push_back(OldFn->getArg(0)->getType());
      NewParams.push_back(PtrTy);
      NewParams.push_back(Type::getInt32Ty(M.getContext()));
      NewParams.push_back(OldFn->getArg(2)->getType());
    }

    FunctionType *NewFTy =
        FunctionType::get(RetTy, NewParams, /*isVarArg=*/false);

    // Rename old and create new declaration
    std::string OrigName = std::string(OldFn->getName());
    OldFn->setName(OrigName + ".old");
    Function *NewFn = Function::Create(NewFTy, OldFn->getLinkage(),
                                       OldFn->getAddressSpace(), OrigName, &M);
    NewFn->copyAttributesFrom(OldFn);

    // Replace all uses
    while (!OldFn->use_empty()) {
      User *Usr = *OldFn->user_begin();
      CallBase *CB = dyn_cast<CallBase>(Usr);
      if (CB && CB->getCalledFunction() == OldFn) {
        // Compute alignment from param attribute or data layout
        Value *PtrOp = CB->getArgOperand(PtrIdx);
        unsigned AlignVal = 1;
        if (Argument *A = dyn_cast<Argument>(PtrOp)) {
          if (A->hasAttribute(Attribute::Alignment)) {
            MaybeAlign MA =
                A->getAttribute(Attribute::Alignment).getAlignment();
            if (MA)
              AlignVal = MA->value();
          }
        }
        if (AlignVal == 1) {
          Attribute AlignAttr = CB->getParamAttr(PtrIdx, Attribute::Alignment);
          if (AlignAttr.isValid()) {
            MaybeAlign MA = AlignAttr.getAlignment();
            if (MA && MA->value() != 0)
              AlignVal = MA->value();
          }
        }
        if (AlignVal == 1) {
          Type *ValTy = IsLoadGather ? RetTy : OldFn->getArg(0)->getType();
          unsigned EltSize =
              ValTy->getScalarType()->getPrimitiveSizeInBits() / 8;
          Align DefaultAlign(EltSize ? EltSize : 4);
          Align PtrAlign = PtrOp->getPointerAlignment(M.getDataLayout());
          AlignVal = std::max(DefaultAlign, PtrAlign).value();
        }

        Value *AlignOp =
            ConstantInt::get(Type::getInt32Ty(M.getContext()), AlignVal);

        SmallVector<Value *, 4> NewArgs;
        if (IsLoadGather) {
          NewArgs.push_back(CB->getArgOperand(0)); // ptr
          NewArgs.push_back(AlignOp);
          NewArgs.push_back(CB->getArgOperand(1)); // mask
          NewArgs.push_back(CB->getArgOperand(2)); // passthru
        } else {
          NewArgs.push_back(CB->getArgOperand(0)); // val
          NewArgs.push_back(CB->getArgOperand(1)); // ptr
          NewArgs.push_back(AlignOp);
          NewArgs.push_back(CB->getArgOperand(2)); // mask
        }

        CallInst *NewCall = CallInst::Create(NewFTy, NewFn, NewArgs, "", CB);
        NewCall->setCallingConv(CB->getCallingConv());
        NewCall->setDebugLoc(CB->getDebugLoc());
        NewCall->copyMetadata(*CB);
        if (auto *OldCI = dyn_cast<CallInst>(CB))
          NewCall->setTailCallKind(OldCI->getTailCallKind());

        if (IsLoadGather)
          CB->replaceAllUsesWith(NewCall);
        CB->eraseFromParent();
      } else {
        CB ? CB->replaceUsesOfWith(
                 OldFn, ConstantExpr::getBitCast(NewFn, OldFn->getType()))
           : Usr->replaceUsesOfWith(
                 OldFn, ConstantExpr::getBitCast(NewFn, OldFn->getType()));
      }
    }
    OldFn->removeDeadConstantUsers();
    OldFn->eraseFromParent();
    Changed = true;
  }

  return Changed;
}

PreservedAnalyses DowngradeMaskedIntrinsics::run(Module &M,
                                                 ModuleAnalysisManager &MAM) {
  if (downgradeMaskedIntrinsics(M))
    return PreservedAnalyses::none();
  return PreservedAnalyses::all();
}

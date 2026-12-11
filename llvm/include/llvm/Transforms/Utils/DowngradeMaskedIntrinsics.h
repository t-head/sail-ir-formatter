//===- DowngradeMaskedIntrinsics.h ------------------------------*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#ifndef LLVM_TRANSFORMS_UTILS_DOWNGRADEMASKEDINTRINSICS_H
#define LLVM_TRANSFORMS_UTILS_DOWNGRADEMASKEDINTRINSICS_H

#include "llvm/IR/Intrinsics.h"
#include "llvm/IR/PassManager.h"

namespace llvm {

class Module;

inline bool isMaskedIntrinsic(unsigned IID) {
  return IID == Intrinsic::masked_store || IID == Intrinsic::masked_load ||
         IID == Intrinsic::masked_gather || IID == Intrinsic::masked_scatter;
}

// Rewrites masked intrinsics to the 4-arg form required by target llvm.
bool downgradeMaskedIntrinsics(Module &M);

class DowngradeMaskedIntrinsics
    : public PassInfoMixin<DowngradeMaskedIntrinsics> {
public:
  DowngradeMaskedIntrinsics() = default;

  PreservedAnalyses run(Module &M, ModuleAnalysisManager &MAM);
};

} // end namespace llvm

#endif // LLVM_TRANSFORMS_UTILS_DOWNGRADEMASKEDINTRINSICS_H

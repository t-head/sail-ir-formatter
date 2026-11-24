; RUN: %split-file %s %t.parts
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/canonical.ll 2>&1 | FileCheck %t.parts/canonical.ll --implicit-check-not='Segmentation fault' --implicit-check-not='Assertion'
; RUN: not --crash sail-irformatter -S --type-pointers=false < %t.parts/canonical.ll 2>&1 | FileCheck %t.parts/canonical.ll --check-prefix=SIGNATURE --implicit-check-not='Assertion'
; RUN: not --crash sail-irformatter -S --type-pointers=false < %t.parts/renamed.ll 2>&1 | FileCheck %t.parts/renamed.ll --check-prefix=SIGNATURE --implicit-check-not='Assertion'
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/global.ll 2>&1 | FileCheck %t.parts/global.ll --check-prefix=USER --implicit-check-not='Assertion'
; RUN: sail-irformatter -S --verify-pointers < %t.parts/maximum.ll | FileCheck %t.parts/maximum.ll --check-prefix=MAX
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/formal.ll 2>&1 | FileCheck %t.parts/formal.ll --check-prefix=FORMAL --implicit-check-not='Assertion'
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/call.ll 2>&1 | FileCheck %t.parts/call.ll --check-prefix=MASKED --implicit-check-not='Assertion'
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/declaration.ll 2>&1 | FileCheck %t.parts/declaration.ll --check-prefix=MASKED --implicit-check-not='Assertion'
; RUN: not --crash sail-irformatter -S --type-pointers=false < %t.parts/invoke.ll 2>&1 | FileCheck %t.parts/invoke.ll --implicit-check-not='Assertion' --implicit-check-not='Segmentation fault'
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/invoke.ll 2>&1 | FileCheck %t.parts/invoke.ll --implicit-check-not='Assertion' --implicit-check-not='Segmentation fault'
; RUN: not --crash sail-irformatter -S --type-pointers=false < %t.parts/renamed-global.ll 2>&1 | FileCheck %t.parts/renamed-global.ll --implicit-check-not='Assertion' --implicit-check-not='Segmentation fault'
; RUN: not --crash sail-irformatter -S --verify-pointers < %t.parts/renamed-global.ll 2>&1 | FileCheck %t.parts/renamed-global.ll --implicit-check-not='Assertion' --implicit-check-not='Segmentation fault'
;
; Cover invalid calls and legacy alignment limits without extra tool dependencies.

;--- canonical.ll
; A mismatched mask must reach an explicit rejection, not a null dereference.
; CHECK: LLVM ERROR: masked intrinsic must have direct call users
; SIGNATURE: LLVM ERROR: masked intrinsic must have direct call users: call signature does not match declaration

declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)

define <2 x float> @mismatched_mask(ptr %p, <4 x i1> %mask) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr %p, <4 x i1> %mask, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

;--- renamed.ll
; Reject mismatched direct calls even when pointer conversion is disabled.
; SIGNATURE: LLVM ERROR: masked intrinsic must have direct call users: call signature does not match declaration
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr, <2 x i1>, <2 x float>)
define <2 x float> @renamed(ptr %p, <4 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr %p, <4 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

;--- global.ll
; A live address-taken intrinsic is not a dead ConstantExpr; reject it separately.
; USER: LLVM ERROR: masked intrinsic must have direct call users: unsupported non-call user
@fn_ptr = global ptr @llvm.masked.load.v2f32.p0
declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)

;--- maximum.ll
; LLVM 13 limits parameter alignment to 2^29, below the i32 encoding limit.
; MAX-LABEL: define <2 x float> @maximum(
; MAX-SAME: i8* align 536870912
; MAX: call <2 x float> @llvm.masked.load.v2f32.p0v2f32({{.*}}, i32 536870912,
declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)
define <2 x float> @maximum(ptr align 536870912 %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

;--- formal.ll
; FORMAL: LLVM ERROR: pointer parameter alignment exceeds LLVM 13 limit
declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)
define <2 x float> @formal(ptr align 4294967296 %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr align 1 %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

;--- call.ll
; MASKED: LLVM ERROR: masked intrinsic alignment exceeds LLVM 13 limit
declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)
define <2 x float> @call_alignment(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr align 1073741824 %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

;--- declaration.ll
; Reject larger alignments rather than truncating or fixing only call operands.
; MASKED: LLVM ERROR: masked intrinsic alignment exceeds LLVM 13 limit
declare <2 x float> @llvm.masked.load.v2f32.p0(ptr align 4294967296, <2 x i1>, <2 x float>)
define <2 x float> @declaration_alignment(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr align 1 %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

;--- invoke.ll
; Reject unsupported invoke users before name upgrading can remove their EH edges.
; CHECK: LLVM ERROR: masked intrinsic must have direct call users: unsupported invoke or callbr user
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr, <2 x i1>, <2 x float>)
declare i32 @__gxx_personality_v0(...)
define <2 x float> @invoked(ptr %p, <2 x i1> %m) personality ptr @__gxx_personality_v0 {
entry:
  %r = invoke <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer)
      to label %normal unwind label %unwind
normal:
  ret <2 x float> %r
unwind:
  %exception = landingpad { ptr, i32 } cleanup
  resume { ptr, i32 } %exception
}

;--- renamed-global.ll
; A live global user must be rejected before the renamed declaration is erased.
; CHECK: LLVM ERROR: masked intrinsic must have direct call users: unsupported non-call user
@fn_ptr = global ptr @llvm.masked.load.v2f32.p0v2f32
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr, <2 x i1>, <2 x float>)

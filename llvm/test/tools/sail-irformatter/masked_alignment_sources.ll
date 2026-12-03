; RUN: sail-irformatter -S --verify-pointers %s -o %t
; RUN: FileCheck %s --check-prefix=TYPED --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}' < %t
; RUN: sail-irformatter -S --type-pointers=false %s | FileCheck %s --check-prefix=RAW
;
; Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
; See https://llvm.org/LICENSE.txt for license information.
; SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
;
; Derive alignment from proofs, not from the accessed element size.
; Preserve the original signature when pointer conversion is disabled.

@storage = global <4 x float> zeroinitializer, align 32

declare <4 x float> @llvm.masked.load.v4f32.p0(ptr, <4 x i1>, <4 x float>)
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr align 8, <2 x i1>, <2 x float>)
declare <4 x i32> @llvm.masked.load.v4i32.p0v4i32(ptr, i32 immarg, <4 x i1>, <4 x i32>)

; TYPED-LABEL: define <4 x float> @unknown(
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 1,
; RAW-LABEL: define <4 x float> @unknown(
; RAW: call <4 x float> @llvm.masked.load.v4f32.p0(ptr %p, <4 x i1> %m, <4 x float> zeroinitializer)
define <4 x float> @unknown(ptr %p, <4 x i1> %m) {
  %v = call <4 x float> @llvm.masked.load.v4f32.p0(ptr %p, <4 x i1> %m, <4 x float> zeroinitializer)
  ret <4 x float> %v
}

; TYPED-LABEL: define <4 x float> @formal_and_offsets(
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 16,
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 4,
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 1,
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 1,
define <4 x float> @formal_and_offsets(ptr align 16 %p, <4 x i1> %m) {
  %a = call <4 x float> @llvm.masked.load.v4f32.p0(ptr %p, <4 x i1> %m, <4 x float> zeroinitializer)
  %p4 = getelementptr i8, ptr %p, i64 4
  %b = call <4 x float> @llvm.masked.load.v4f32.p0(ptr %p4, <4 x i1> %m, <4 x float> %a)
  %p1 = getelementptr i8, ptr %p, i64 1
  %c = call <4 x float> @llvm.masked.load.v4f32.p0(ptr %p1, <4 x i1> %m, <4 x float> %b)
  %d = call <4 x float> @llvm.masked.load.v4f32.p0(ptr align 1 %p, <4 x i1> %m, <4 x float> %c)
  ret <4 x float> %d
}

; TYPED-LABEL: define <4 x float> @allocation_and_global(
; TYPED: alloca <4 x float>, align 32
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 32,
; TYPED: call <4 x float> @llvm.masked.load.{{[^ (]+}}({{.*}}, i32 32,
define <4 x float> @allocation_and_global(<4 x i1> %m) {
  %p = alloca <4 x float>, align 32
  %a = call <4 x float> @llvm.masked.load.v4f32.p0(ptr %p, <4 x i1> %m, <4 x float> zeroinitializer)
  %b = call <4 x float> @llvm.masked.load.v4f32.p0(ptr @storage, <4 x i1> %m, <4 x float> %a)
  ret <4 x float> %b
}

; TYPED-LABEL: define <2 x float> @declaration_and_rename(
; TYPED: tail call fast <2 x float> @llvm.masked.load.v2f32.p0v2f32({{.*}}, i32 8,{{.*}}) [ "deopt"(i8* {{.*}}) ]
; RAW-LABEL: define <2 x float> @declaration_and_rename(
; RAW: tail call fast <2 x float> @llvm.masked.load.v2f32.p0(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer) [ "deopt"(ptr %p) ]
define <2 x float> @declaration_and_rename(ptr %p, <2 x i1> %m) {
  %a = tail call fast <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer) [ "deopt"(ptr %p) ]
  ret <2 x float> %a
}

; TYPED-LABEL: define <4 x i32> @existing_four(
; TYPED: call <4 x i32> @llvm.masked.load.v4i32.p0v4i32({{.*}}, i32 2,
; RAW-LABEL: define <4 x i32> @existing_four(
; RAW: call <4 x i32> @llvm.masked.load.v4i32.p0v4i32(ptr %p, i32 2,
define <4 x i32> @existing_four(ptr align 16 %p, <4 x i1> %m) {
  %a = call <4 x i32> @llvm.masked.load.v4i32.p0v4i32(ptr %p, i32 2, <4 x i1> %m, <4 x i32> zeroinitializer)
  ret <4 x i32> %a
}

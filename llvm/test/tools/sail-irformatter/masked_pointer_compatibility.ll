; RUN: %split-file %s %t.parts
; RUN: sail-irformatter -S --verify-pointers < %t.parts/pointers.ll | FileCheck %t.parts/pointers.ll --implicit-check-not=" ptr"
; RUN: sail-irformatter -S --verify-pointers < %t.parts/payloads.ll | FileCheck %t.parts/payloads.ll --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}' --implicit-check-not='fake.cast'
; RUN: sail-irformatter -S --verify-pointers < %t.parts/proofs.ll | FileCheck %t.parts/proofs.ll --check-prefix=TYPED --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
; RUN: sail-irformatter -S --type-pointers=false < %t.parts/proofs.ll | FileCheck %t.parts/proofs.ll --check-prefix=RAW
; RUN: sail-irformatter -S --verify-pointers < %t.parts/merging.ll | FileCheck %t.parts/merging.ll --check-prefix=TYPED --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
; RUN: sail-irformatter -S --type-pointers=false < %t.parts/merging.ll | FileCheck %t.parts/merging.ll --check-prefix=RAW
;
; Cover masked pointer types, payloads, alignment proofs and declaration merging.
; Keep each input module independent to preserve its original type and attributes.

;--- pointers.ll

; CHECK-LABEL: define ptx_kernel void @a(
; CHECK: call <4 x float> @llvm.masked.load.v4f32.p0v4f32(<4 x float>* {{.*}}, i32 4, <4 x i1> <i1 true, i1 false, i1 true, i1 false>, <4 x float> zeroinitializer)
; CHECK-LABEL: define ptx_kernel void @b(
; CHECK: call <4 x float> @llvm.masked.load.v4f32.p0v4f32(<4 x float>* {{.*}}, i32 1,
; CHECK-LABEL: define ptx_kernel void @shared(
; CHECK: call <4 x float> @llvm.masked.load.v4f32.p3v4f32(<4 x float> addrspace(3)* {{.*}}, i32 8,
; CHECK: call void @llvm.masked.store.v4f32.p3v4f32(<4 x float> {{.*}}, <4 x float> addrspace(3)* {{.*}}, i32 4,
; CHECK-LABEL: define <4 x float> @gather(
; CHECK: call <4 x float> @llvm.masked.gather.v4f32.v4p3f32(<4 x float addrspace(3)*> {{.*}}, i32 1, <4 x i1> %{{.*}}, <4 x float> %{{.*}})
; CHECK-LABEL: define void @scatter(
; CHECK: call void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float> %{{.*}}, <4 x float addrspace(3)*> {{.*}}, i32 1, <4 x i1> %{{.*}})
; CHECK-DAG: declare <4 x float> @llvm.masked.load.v4f32.p0v4f32(<4 x float>* {{.*}}, i32 immarg,
; CHECK-DAG: declare <4 x float> @llvm.masked.load.v4f32.p3v4f32(<4 x float> addrspace(3)* {{.*}}, i32 immarg,
; CHECK-DAG: declare void @llvm.masked.store.v4f32.p3v4f32(<4 x float>, <4 x float> addrspace(3)* {{.*}}, i32 immarg,
; CHECK-DAG: declare <4 x float> @llvm.masked.gather.v4f32.v4p3f32(<4 x float addrspace(3)*>, i32 immarg, <4 x i1>, <4 x float>)
; CHECK-DAG: declare void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float>, <4 x float addrspace(3)*>, i32 immarg, <4 x i1>)

declare <4 x float> @llvm.masked.load.v4f32.p0(ptr, <4 x i1>, <4 x float>)
declare <4 x float> @llvm.masked.load.v4f32.p3(ptr addrspace(3), <4 x i1>, <4 x float>)
declare void @llvm.masked.store.v4f32.p3(<4 x float>, ptr addrspace(3), <4 x i1>)

define ptx_kernel void @a(ptr %in, ptr %out) {
  %g = getelementptr float, ptr %out, i64 0
  %v = call <4 x float> @llvm.masked.load.v4f32.p0(ptr align 4 %in, <4 x i1> <i1 true, i1 false, i1 true, i1 false>, <4 x float> zeroinitializer)
  %element = extractelement <4 x float> %v, i32 0
  store float %element, ptr %g, align 4
  ret void
}

define ptx_kernel void @b(ptr %in, ptr %out) {
  %g = getelementptr float, ptr %out, i64 0
  %v = call <4 x float> @llvm.masked.load.v4f32.p0(ptr align 1 %in, <4 x i1> <i1 false, i1 true, i1 false, i1 true>, <4 x float> zeroinitializer)
  %element = extractelement <4 x float> %v, i32 1
  store float %element, ptr %g, align 4
  ret void
}

define ptx_kernel void @shared(ptr addrspace(3) %in, ptr addrspace(3) %out) {
  %v = call <4 x float> @llvm.masked.load.v4f32.p3(ptr addrspace(3) align 8 %in, <4 x i1> <i1 true, i1 false, i1 true, i1 false>, <4 x float> zeroinitializer)
  call void @llvm.masked.store.v4f32.p3(<4 x float> %v, ptr addrspace(3) align 4 %out, <4 x i1> <i1 false, i1 true, i1 false, i1 true>)
  ret void
}

; Gather and scatter use a vector of scalar pointers, not a pointer to a vector.
declare <4 x float> @llvm.masked.gather.v4f32.v4p3(<4 x ptr addrspace(3)>, <4 x i1>, <4 x float>)
declare void @llvm.masked.scatter.v4f32.v4p3(<4 x float>, <4 x ptr addrspace(3)>, <4 x i1>)

define <4 x float> @gather(<4 x ptr addrspace(3)> %p, <4 x i1> %mask, <4 x float> %passthrough) {
  %value = call <4 x float> @llvm.masked.gather.v4f32.v4p3(<4 x ptr addrspace(3)> %p, <4 x i1> %mask, <4 x float> %passthrough)
  ret <4 x float> %value
}

define void @scatter(<4 x ptr addrspace(3)> %p, <4 x i1> %mask, <4 x float> %value) {
  call void @llvm.masked.scatter.v4f32.v4p3(<4 x float> %value, <4 x ptr addrspace(3)> %p, <4 x i1> %mask)
  ret void
}

;--- payloads.ll
; Payload pointers and memory addresses use distinct address spaces.
; Exercise all four masked families and bridge the loaded result into its uses.

declare <2 x ptr addrspace(3)> @llvm.masked.load.v2p3.p1(ptr addrspace(1), <2 x i1>, <2 x ptr addrspace(3)>)
declare void @llvm.masked.store.v2p3.p1(<2 x ptr addrspace(3)>, ptr addrspace(1), <2 x i1>)
declare <2 x ptr addrspace(3)> @llvm.masked.gather.v2p3.v2p1(<2 x ptr addrspace(1)>, <2 x i1>, <2 x ptr addrspace(3)>)
declare void @llvm.masked.scatter.v2p3.v2p1(<2 x ptr addrspace(3)>, <2 x ptr addrspace(1)>, <2 x i1>)

; CHECK-LABEL: define <2 x i8 addrspace(3)*> @pointer_payloads(
; CHECK: %[[LOAD:[0-9]+]] = call <2 x i8 addrspace(3)*> @llvm.masked.load.{{[^ (]+}}(<2 x i8 addrspace(3)*> addrspace(1)* {{.*}}, i32 8,
; CHECK: call void @llvm.masked.store.{{[^ (]+}}(<2 x i8 addrspace(3)*> %[[LOAD]], <2 x i8 addrspace(3)*> addrspace(1)* {{.*}}, i32 8,
; CHECK: %[[GATHER:[0-9]+]] = call <2 x i8 addrspace(3)*> @llvm.masked.gather.{{[^ (]+}}(<2 x i8 addrspace(3)* addrspace(1)*> {{.*}}, i32 1, <2 x i1> {{.*}}, <2 x i8 addrspace(3)*> %[[LOAD]])
; CHECK: call void @llvm.masked.scatter.{{[^ (]+}}(<2 x i8 addrspace(3)*> %[[GATHER]], <2 x i8 addrspace(3)* addrspace(1)*> {{.*}}, i32 1,
; CHECK: ret <2 x i8 addrspace(3)*> %[[GATHER]]
define <2 x ptr addrspace(3)> @pointer_payloads(ptr addrspace(1) %base, <2 x ptr addrspace(1)> %addresses, <2 x i1> %mask, <2 x ptr addrspace(3)> %pass) {
  %loaded = call <2 x ptr addrspace(3)> @llvm.masked.load.v2p3.p1(ptr addrspace(1) align 8 %base, <2 x i1> %mask, <2 x ptr addrspace(3)> %pass)
  call void @llvm.masked.store.v2p3.p1(<2 x ptr addrspace(3)> %loaded, ptr addrspace(1) align 8 %base, <2 x i1> %mask)
  %gathered = call <2 x ptr addrspace(3)> @llvm.masked.gather.v2p3.v2p1(<2 x ptr addrspace(1)> %addresses, <2 x i1> %mask, <2 x ptr addrspace(3)> %loaded)
  call void @llvm.masked.scatter.v2p3.v2p1(<2 x ptr addrspace(3)> %gathered, <2 x ptr addrspace(1)> %addresses, <2 x i1> %mask)
  ret <2 x ptr addrspace(3)> %gathered
}

;--- proofs.ll
; Derive alignment from proofs, not from the accessed element size.
; Preserve the original signature when pointer conversion is disabled.

@storage = global <4 x float> zeroinitializer, align 32

declare <4 x float> @llvm.masked.load.v4f32.p0(ptr, <4 x i1>, <4 x float>)
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr align 8, <2 x i1>, <2 x float>)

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

;--- merging.ll
; Merging names must not transfer one declaration's guarantees to other calls.
; Cover declaration order, stronger call attributes and all four masked families.

declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr nonnull align 32 dereferenceable(64), <2 x i1>, <2 x float>)
declare void @llvm.masked.store.v4f32.p0v4f32(<4 x float>, ptr align 16, <4 x i1>)
declare void @llvm.masked.store.v4f32.p0(<4 x float>, ptr align 4, <4 x i1>)
declare <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)>, <2 x i1>, <2 x float>)
declare <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x ptr addrspace(3)> align 8, <2 x i1>, <2 x float>)
declare void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float>, <4 x ptr addrspace(3)> align 16, <4 x i1>)
declare void @llvm.masked.scatter.v4f32.v4p3(<4 x float>, <4 x ptr addrspace(3)>, <4 x i1>)

; TYPED-LABEL: define <2 x float> @load_unknown(
; TYPED: call <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* %{{[0-9]+}}, i32 1,
; RAW-LABEL: define <2 x float> @load_unknown(
; RAW: call <2 x float> @llvm.masked.load.v2f32.p0(ptr %p,
define <2 x float> @load_unknown(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

; TYPED-LABEL: define <2 x float> @load_aligned(
; TYPED: call <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* nonnull align 32 dereferenceable(64) %{{[0-9]+}}, i32 32,
; RAW-LABEL: define <2 x float> @load_aligned(
; RAW: call <2 x float> @llvm.masked.load.v2f32.p0(ptr nonnull align 32 dereferenceable(64) %p,
define <2 x float> @load_aligned(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr align 1 dereferenceable(16) %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

; TYPED-LABEL: define void @store_alignment_sources(
; TYPED: call void @llvm.masked.store.v4f32.p0v4f32(<4 x float> %{{[0-9]+}}, <4 x float>* align 4 %{{[0-9]+}}, i32 4,
; TYPED: call void @llvm.masked.store.v4f32.p0v4f32(<4 x float> %{{[0-9]+}}, <4 x float>* align 32 %{{[0-9]+}}, i32 32,
; RAW-LABEL: define void @store_alignment_sources(
; RAW: call void @llvm.masked.store.v4f32.p0(<4 x float> %v, ptr align 4 %p,
; RAW: call void @llvm.masked.store.v4f32.p0(<4 x float> %v, ptr align 32 %p,
define void @store_alignment_sources(ptr %p, <4 x i1> %m, <4 x float> %v) {
  call void @llvm.masked.store.v4f32.p0(<4 x float> %v, ptr %p, <4 x i1> %m)
  call void @llvm.masked.store.v4f32.p0v4f32(<4 x float> %v, ptr align 32 %p, <4 x i1> %m)
  ret void
}

; TYPED-LABEL: define <2 x float> @gather_alignment_sources(
; TYPED: call <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x float addrspace(3)*> %{{[0-9]+}}, i32 1,
; TYPED: call <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x float addrspace(3)*> %{{[0-9]+}}, i32 8,
; RAW-LABEL: define <2 x float> @gather_alignment_sources(
; RAW: call <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)> %p,
; RAW: call <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)> align 8 %p,
define <2 x float> @gather_alignment_sources(<2 x ptr addrspace(3)> %p, <2 x i1> %m) {
  %a = call <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)> %p, <2 x i1> %m, <2 x float> zeroinitializer)
  %b = call <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x ptr addrspace(3)> %p, <2 x i1> %m, <2 x float> %a)
  ret <2 x float> %b
}

; TYPED-LABEL: define void @scatter_alignment_sources(
; TYPED: call void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float> %{{[0-9]+}}, <4 x float addrspace(3)*> %{{[0-9]+}}, i32 1,
; TYPED: call void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float> %{{[0-9]+}}, <4 x float addrspace(3)*> %{{[0-9]+}}, i32 16,
; RAW-LABEL: define void @scatter_alignment_sources(
; RAW: call void @llvm.masked.scatter.v4f32.v4p3(<4 x float> %v, <4 x ptr addrspace(3)> %p,
; RAW: call void @llvm.masked.scatter.v4f32.v4p3(<4 x float> %v, <4 x ptr addrspace(3)> align 16 %p,
define void @scatter_alignment_sources(<4 x ptr addrspace(3)> %p, <4 x i1> %m, <4 x float> %v) {
  call void @llvm.masked.scatter.v4f32.v4p3(<4 x float> %v, <4 x ptr addrspace(3)> %p, <4 x i1> %m)
  call void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float> %v, <4 x ptr addrspace(3)> %p, <4 x i1> %m)
  ret void
}

; A weaker call-site attribute must not override the declaration's guarantee.
declare <8 x float> @llvm.masked.load.v8f32.p0(ptr align 8, <8 x i1>, <8 x float>)
; TYPED-LABEL: define <8 x float> @single_declaration_strength(
; TYPED: call <8 x float> @llvm.masked.load.v8f32.p0v8f32(<8 x float>* align 1 %{{[0-9]+}}, i32 8,
; RAW-LABEL: define <8 x float> @single_declaration_strength(
; RAW: call <8 x float> @llvm.masked.load.v8f32.p0(ptr align 1 %p,
define <8 x float> @single_declaration_strength(ptr %p, <8 x i1> %m) {
  %r = call <8 x float> @llvm.masked.load.v8f32.p0(ptr align 1 %p, <8 x i1> %m, <8 x float> zeroinitializer)
  ret <8 x float> %r
}

; TYPED-DAG: declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* nocapture, i32 immarg,
; TYPED-DAG: declare void @llvm.masked.store.v4f32.p0v4f32(<4 x float>, <4 x float>* nocapture, i32 immarg,
; TYPED-DAG: declare <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x float addrspace(3)*>, i32 immarg,
; TYPED-DAG: declare void @llvm.masked.scatter.v4f32.v4p3f32(<4 x float>, <4 x float addrspace(3)*>, i32 immarg,

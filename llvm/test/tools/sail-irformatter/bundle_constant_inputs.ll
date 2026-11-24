; RUN: %split-file %s %t.parts
; RUN: sail-irformatter -S --verify-pointers < %t.parts/bundles.ll | FileCheck %t.parts/bundles.ll --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}' --implicit-check-not='fake.cast'
; RUN: sail-irformatter -S --verify-pointers < %t.parts/constants.ll | FileCheck %t.parts/constants.ll --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
; RUN: sail-irformatter -S --verify-pointers < %t.parts/tail.ll | FileCheck %t.parts/tail.ll --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}' --implicit-check-not='fake.cast'
; RUN: sail-irformatter -S --verify-pointers < %t.parts/assume_alignment.ll | FileCheck %t.parts/assume_alignment.ll --implicit-check-not='ptrtoint' --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
; RUN: sail-irformatter -S --verify-pointers < %t.parts/nonintegral.ll | FileCheck %t.parts/nonintegral.ll --implicit-check-not='ptrtoint' --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
;
; Cover bundle inputs, constants, call information and alignment assumptions.
; Keep distinct DataLayouts in independent modules.

;--- bundles.ll
; i128 elements retain ConstantArray representation, unlike ConstantDataArray.
; Literal pointer vectors must be converted lane by lane in both bundle paths.
; Attached-call operands must remain Function values, not data-pointer casts.

declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, <2 x i1>, <2 x float>)
declare <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)>, <2 x i1>, <2 x float>)
declare ptr @producer()
declare ptr @llvm.objc.retainAutoreleasedReturnValue(ptr)

; CHECK-LABEL: define i8* @bundle_inputs(
; CHECK: call fast <2 x float> @llvm.masked.load.v2f32.p0v2f32({{.*}}i32 4,{{.*}}) [ "deopt"([2 x i128] [i128 1, i128 2], <2 x i8 addrspace(3)*> <i8 addrspace(3)* null, i8 addrspace(3)* inttoptr (i32 16 to i8 addrspace(3)*)>) ]
; CHECK: call fast <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x float addrspace(3)*> <float addrspace(3)* null, float addrspace(3)* inttoptr (i32 16 to float addrspace(3)*)>, i32 1,
; CHECK: %[[OBJ:[0-9]+]] = call i8* @producer() [ "clang.arc.attachedcall"(i8* (i8*)* @llvm.objc.retainAutoreleasedReturnValue), "deopt"([2 x i128] [i128 1, i128 2], [2 x i32] [i32 1, i32 2], <2 x i8 addrspace(3)*> <i8 addrspace(3)* null, i8 addrspace(3)* inttoptr (i32 16 to i8 addrspace(3)*)>) ]
; CHECK: ret i8* %[[OBJ]]
define ptr @bundle_inputs(ptr %p, <2 x i1> %mask) {
  %loaded = call fast <2 x float> @llvm.masked.load.v2f32.p0(ptr align 4 %p, <2 x i1> %mask, <2 x float> zeroinitializer) [ "deopt"([2 x i128] [i128 1, i128 2], <2 x ptr addrspace(3)> <ptr addrspace(3) null, ptr addrspace(3) inttoptr (i32 16 to ptr addrspace(3))>) ]
  %gathered = call fast <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)> <ptr addrspace(3) null, ptr addrspace(3) inttoptr (i32 16 to ptr addrspace(3))>, <2 x i1> %mask, <2 x float> %loaded)
  %object = call ptr @producer() [ "clang.arc.attachedcall"(ptr @llvm.objc.retainAutoreleasedReturnValue), "deopt"([2 x i128] [i128 1, i128 2], [2 x i32] [i32 1, i32 2], <2 x ptr addrspace(3)> <ptr addrspace(3) null, ptr addrspace(3) inttoptr (i32 16 to ptr addrspace(3))>) ]
  ret ptr %object
}

; Ordinary calls and assumptions share bundle pointer conversion.
declare void @sink(ptr)
declare void @llvm.assume(i1)

; CHECK-LABEL: define void @call_bundle(
; CHECK: tail call void @sink(i8* {{.*}}) [ "deopt"(i8* {{.*}}, i32 7) ], !nosanitize
define void @call_bundle(ptr %p) {
  tail call void @sink(ptr %p) [ "deopt"(ptr %p, i32 7) ], !nosanitize !0
  ret void
}

; CHECK-LABEL: define void @mixed_assume(
; CHECK-SAME: i8* %[[P:[0-9]+]], i1 %[[C:[0-9]+]])
; CHECK: call void @llvm.assume(i1 %[[C]]) [ "align"(i8* %[[P]], i64 16), "nonnull"(i8* %[[P]]), "dereferenceable"(i8* %[[P]], i64 16) ]
define void @mixed_assume(ptr %p, i1 %condition) {
  call void @llvm.assume(i1 %condition) [ "align"(ptr %p, i64 16), "nonnull"(ptr %p), "dereferenceable"(ptr %p, i64 16) ]
  ret void
}

; CHECK-LABEL: define void @false_condition(
; CHECK: call void @llvm.assume(i1 false) [ "align"(i8* %{{[0-9]+}}, i32 1) ]
define void @false_condition(ptr %p) {
  call void @llvm.assume(i1 false) [ "align"(ptr %p, i32 1) ]
  ret void
}

; Three-argument masked calls preserve bundles, attributes and metadata.
declare <4 x float> @llvm.masked.load.v4f32.p0(ptr, <4 x i1>, <4 x float>)
declare void @llvm.masked.store.v4f32.p3(<4 x float>, ptr addrspace(3), <4 x i1>)
declare <4 x float> @llvm.masked.gather.v4f32.v4p3(<4 x ptr addrspace(3)> align 2, <4 x i1>, <4 x float>)
declare void @llvm.masked.scatter.v4f32.v4p0(<4 x float>, <4 x ptr>, <4 x i1>)

define <4 x float> @load_attributes(ptr %p, <4 x i1> %mask, <4 x float> %pass, ptr %state, { ptr, i32 } %aggregate) {
; CHECK-LABEL: define <4 x float> @load_attributes(
; CHECK: tail call <4 x float> @llvm.masked.load.v4f32.p0v4f32(<4 x float>* nonnull align 8 %{{.*}}, i32 8, <4 x i1> %{{.*}}, <4 x float> %{{.*}}) #[[ATTR:[0-9]+]] [ "deopt"(i32 11, i8* %{{.*}}, { i8*, i32 } %{{.*}}), "sail.test"(i64 101, i8* null) ], !sail.test ![[MD:[0-9]+]]
  %r = tail call <4 x float> @llvm.masked.load.v4f32.p0(ptr nonnull align 8 %p, <4 x i1> %mask, <4 x float> %pass) #0 [ "deopt"(i32 11, ptr %state, { ptr, i32 } %aggregate), "sail.test"(i64 101, ptr null) ], !sail.test !1
  ret <4 x float> %r
}

define void @store_attributes(ptr addrspace(3) %p, <4 x i1> %mask, <4 x float> %value, ptr addrspace(3) %state) {
; CHECK-LABEL: define void @store_attributes(
; CHECK: call void @llvm.masked.store.v4f32.p3v4f32(<4 x float> %{{.*}}, <4 x float> addrspace(3)* nonnull align 4 %{{.*}}, i32 4, <4 x i1> %{{.*}}) #[[ATTR]] [ "deopt"(i32 22, i8 addrspace(3)* %{{.*}}), "sail.test"(i64 102) ], !sail.test ![[MD]]
  call void @llvm.masked.store.v4f32.p3(<4 x float> %value, ptr addrspace(3) nonnull align 4 %p, <4 x i1> %mask) #0 [ "deopt"(i32 22, ptr addrspace(3) %state), "sail.test"(i64 102) ], !sail.test !1
  ret void
}

define <4 x float> @gather_attributes(<4 x ptr addrspace(3)> %p, <4 x i1> %mask, <4 x float> %pass, <2 x ptr> %state) {
; CHECK-LABEL: define <4 x float> @gather_attributes(
; CHECK: call <4 x float> @llvm.masked.gather.v4f32.v4p3f32(<4 x float addrspace(3)*> %{{.*}}, i32 2, <4 x i1> %{{.*}}, <4 x float> %{{.*}}) #[[ATTR]] [ "deopt"(i32 33, <2 x i8*> %{{.*}}), "sail.test"(i64 103) ], !sail.test ![[MD]]
  %r = call <4 x float> @llvm.masked.gather.v4f32.v4p3(<4 x ptr addrspace(3)> %p, <4 x i1> %mask, <4 x float> %pass) #0 [ "deopt"(i32 33, <2 x ptr> %state), "sail.test"(i64 103) ], !sail.test !1
  ret <4 x float> %r
}

define void @scatter_attributes(<4 x ptr> %p, <4 x i1> %mask, <4 x float> %value) {
; CHECK-LABEL: define void @scatter_attributes(
; CHECK: call void @llvm.masked.scatter.v4f32.v4p0f32(<4 x float> %{{.*}}, <4 x float*> %{{.*}}, i32 1, <4 x i1> %{{.*}}) #[[ATTR]] [ "sail.test"(i64 104), "deopt"(i32 44, i8* null) ], !sail.test ![[MD]]
  call void @llvm.masked.scatter.v4f32.v4p0(<4 x float> %value, <4 x ptr> %p, <4 x i1> %mask) #0 [ "sail.test"(i64 104), "deopt"(i32 44, ptr null) ], !sail.test !1
  ret void
}

declare <2 x float> @llvm.masked.load.v2f32.p3(ptr addrspace(3), <2 x i1>, <2 x float>)
declare void @llvm.masked.store.v2f32.p0(<2 x float>, ptr, <2 x i1>)
declare <2 x float> @llvm.masked.gather.v2f32.v2p0(<2 x ptr>, <2 x i1>, <2 x float>)
declare void @llvm.masked.scatter.v2f32.v2p3(<2 x float>, <2 x ptr addrspace(3)>, <2 x i1>)

define <2 x float> @masked_bundle_address_spaces(ptr addrspace(3) %shared, ptr %global, <2 x ptr> %global_addresses, <2 x ptr addrspace(3)> %shared_addresses, <2 x i1> %mask, <2 x float> %pass) {
; CHECK-LABEL: define <2 x float> @masked_bundle_address_spaces(
; CHECK: %[[LOAD:[0-9]+]] = call <2 x float> @llvm.masked.load.v2f32.p3v2f32(<2 x float> addrspace(3)* {{.*}}, i32 4, <2 x i1> %{{.*}}, <2 x float> %{{.*}}) [ "deopt"(i32 55, i8 addrspace(3)* null), "sail.test"(i64 105) ]
; CHECK: call void @llvm.masked.store.v2f32.p0v2f32(<2 x float> %[[LOAD]], <2 x float>* {{.*}}, i32 2, <2 x i1> %{{.*}}) [ "deopt"(i32 66, i8* null), "sail.test"(i64 106) ]
; CHECK: %[[GATHER:[0-9]+]] = call <2 x float> @llvm.masked.gather.v2f32.v2p0f32(<2 x float*> %{{.*}}, i32 1, <2 x i1> %{{.*}}, <2 x float> %[[LOAD]]) [ "deopt"(i32 77, i8* null), "sail.test"(i64 107) ]
; CHECK: call void @llvm.masked.scatter.v2f32.v2p3f32(<2 x float> %[[GATHER]], <2 x float addrspace(3)*> %{{.*}}, i32 1, <2 x i1> %{{.*}}) [ "deopt"(i32 88, i8* null), "sail.test"(i64 108) ]
; CHECK: ret <2 x float> %[[GATHER]]
  %loaded = call <2 x float> @llvm.masked.load.v2f32.p3(ptr addrspace(3) align 4 %shared, <2 x i1> %mask, <2 x float> %pass) [ "deopt"(i32 55, ptr addrspace(3) null), "sail.test"(i64 105) ]
  call void @llvm.masked.store.v2f32.p0(<2 x float> %loaded, ptr align 2 %global, <2 x i1> %mask) [ "deopt"(i32 66, ptr null), "sail.test"(i64 106) ]
  %gathered = call <2 x float> @llvm.masked.gather.v2f32.v2p0(<2 x ptr> %global_addresses, <2 x i1> %mask, <2 x float> %loaded) [ "deopt"(i32 77, ptr null), "sail.test"(i64 107) ]
  call void @llvm.masked.scatter.v2f32.v2p3(<2 x float> %gathered, <2 x ptr addrspace(3)> %shared_addresses, <2 x i1> %mask) [ "deopt"(i32 88, ptr null), "sail.test"(i64 108) ]
  ret <2 x float> %gathered
}

attributes #0 = { nounwind "sail.call"="preserved" }
; CHECK: attributes #[[ATTR]] = { nounwind "sail.call"="preserved" }
; CHECK: ![[MD]] = !{!"preserved"}
!0 = !{}
!1 = !{!"preserved"}

;--- constants.ll
; Integer array types can hide pointer expressions in their elements.
; Preserve each GEP's original inbounds state during pointer conversion.

declare ptr @producer()

; CHECK-LABEL: define i8* @array_expression(
; CHECK: call i8* @producer() [ "deopt"([1 x i64] [i64 ptrtoint (i32* getelementptr (i32, i32* null, i32 1) to i64)]) ]
define ptr @array_expression() {
  %r = call ptr @producer() [ "deopt"([1 x i64] [i64 ptrtoint (ptr getelementptr (i32, ptr null, i32 1) to i64)]) ]
  ret ptr %r
}

; CHECK-LABEL: define i8* @inbounds_expression(
; CHECK: call i8* @producer() [ "deopt"([1 x i64] [i64 ptrtoint (i32* getelementptr inbounds (i32, i32* null, i32 1) to i64)]) ]
define ptr @inbounds_expression() {
  %r = call ptr @producer() [ "deopt"([1 x i64] [i64 ptrtoint (ptr getelementptr inbounds (i32, ptr null, i32 1) to i64)]) ]
  ret ptr %r
}

; CHECK-LABEL: define i8* @nested_arrays_and_structures(
; CHECK: call i8* @producer() [ "deopt"([1 x [1 x i64]] {{\[\[1 x i64\]}} [i64 ptrtoint (i32* getelementptr (i32, i32* null, i32 1) to i64)]], [1 x { i64 }] [{ i64 } { i64 ptrtoint (i32* getelementptr (i32, i32* null, i32 1) to i64) }]) ]
define ptr @nested_arrays_and_structures() {
  %r = call ptr @producer() [ "deopt"([1 x [1 x i64]] [[1 x i64] [i64 ptrtoint (ptr getelementptr (i32, ptr null, i32 1) to i64)]], [1 x { i64 }] [{ i64 } { i64 ptrtoint (ptr getelementptr (i32, ptr null, i32 1) to i64) }]) ]
  ret ptr %r
}

; CHECK-LABEL: define i8* @scalar_and_vector_controls(
; CHECK: call i8* @producer() [ "deopt"(i64 ptrtoint (i32* getelementptr (i32, i32* null, i32 1) to i64), <1 x i64> <i64 ptrtoint (i32* getelementptr (i32, i32* null, i32 1) to i64)>) ]
define ptr @scalar_and_vector_controls() {
  %r = call ptr @producer() [ "deopt"(i64 ptrtoint (ptr getelementptr (i32, ptr null, i32 1) to i64), <1 x i64> <i64 ptrtoint (ptr getelementptr (i32, ptr null, i32 1) to i64)>) ]
  ret ptr %r
}

; CHECK-LABEL: define i8* @pointer_and_integer_arrays(
; CHECK: call i8* @producer() [ "deopt"([2 x i8*] [i8* null, i8* inttoptr (i64 2048 to i8*)], [2 x i128] [i128 1, i128 2]), "sail.test"(i32 7) ]
define ptr @pointer_and_integer_arrays() {
  %r = call ptr @producer() [ "deopt"([2 x ptr] [ptr null, ptr inttoptr (i64 2048 to ptr)], [2 x i128] [i128 1, i128 2]), "sail.test"(i32 7) ]
  ret ptr %r
}

;--- tail.ll
; Preserve musttail, notail and nosanitize even without bundles.
; Return aggregate musttail results without bridging back to the old type.

declare void @sink(ptr)
declare ptr @callee(ptr)
declare { ptr } @aggregate_callee(ptr)

; CHECK-LABEL: define void @void_musttail(
; CHECK: musttail call void @sink(i8* %{{[0-9]+}}), !nosanitize ![[MD:[0-9]+]]
; CHECK-NEXT: ret void
define void @void_musttail(ptr %p) {
  musttail call void @sink(ptr %p), !nosanitize !0
  ret void
}

; CHECK-LABEL: define void @not_tail_call(
; CHECK: notail call void @sink(i8* %{{[0-9]+}})
; CHECK-NEXT: ret void
define void @not_tail_call(ptr %p) {
  notail call void @sink(ptr %p)
  ret void
}

; CHECK-LABEL: define i8* @pointer_musttail(
; CHECK: %[[PTR:[0-9]+]] = musttail call i8* @callee(i8* %{{[0-9]+}}), !nosanitize ![[MD]]
; CHECK-NEXT: ret i8* %[[PTR]]
define ptr @pointer_musttail(ptr %p) {
  %r = musttail call ptr @callee(ptr %p), !nosanitize !0
  ret ptr %r
}

; CHECK-LABEL: define { i8* } @aggregate_musttail(
; CHECK: %[[AGG:[0-9]+]] = musttail call { i8* } @aggregate_callee(i8* %{{[0-9]+}})
; CHECK-NEXT: ret { i8* } %[[AGG]]
define { ptr } @aggregate_musttail(ptr %p) {
  %r = musttail call { ptr } @aggregate_callee(ptr %p)
  ret { ptr } %r
}

!0 = !{}

;--- assume_alignment.ll
; Preserve assume conditions, bundle order, alignment values and signed offsets.
target datalayout = "e-p:64:64-p3:32:32-p4:128:128"
declare void @llvm.assume(i1 noundef)

; CHECK-LABEL: define void @constant_align(
; CHECK-SAME: i8* %[[P:[0-9]+]], i1 %[[COND:[0-9]+]])
; CHECK: call void @llvm.assume(i1 %[[COND]]) [ "align"(i8* %[[P]], i64 128), "nonnull"(i8* %[[P]]) ]
define void @constant_align(ptr %p, i1 %condition) {
  call void @llvm.assume(i1 %condition) [ "align"(ptr %p, i64 128), "nonnull"(ptr %p) ]
  ret void
}

; CHECK-LABEL: define void @unit_align(
; CHECK-SAME: i8* %[[UNIT_P:[0-9]+]], i1 %[[UNIT_C:[0-9]+]])
; CHECK: call void @llvm.assume(i1 %[[UNIT_C]]) [ "align"(i8* %[[UNIT_P]], i64 1) ]
define void @unit_align(ptr %p, i1 %condition) {
  call void @llvm.assume(i1 %condition) [ "align"(ptr %p, i64 1) ]
  ret void
}

; CHECK-LABEL: define void @offset_align(
; CHECK-SAME: i8 addrspace(3)* %[[SHARED:[0-9]+]])
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8 addrspace(3)* %[[SHARED]], i32 16, i32 3) ]
define void @offset_align(ptr addrspace(3) %p) {
  call void @llvm.assume(i1 true) [ "align"(ptr addrspace(3) %p, i32 16, i32 3) ]
  ret void
}

; CHECK-LABEL: define void @dynamic_align(
; CHECK-SAME: i8* %[[DP:[0-9]+]], i32 %[[ALIGN:[0-9]+]], i32 %[[OFFSET:[0-9]+]], i1 %[[DC:[0-9]+]])
; CHECK: call void @llvm.assume(i1 %[[DC]]) [ "align"(i8* %[[DP]], i32 %[[ALIGN]], i32 %[[OFFSET]]) ]
define void @dynamic_align(ptr %p, i32 %alignment, i32 %offset, i1 %condition) {
  call void @llvm.assume(i1 %condition) [ "align"(ptr %p, i32 %alignment, i32 %offset) ]
  ret void
}

; CHECK-LABEL: define void @zero_alignment(
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* %{{[0-9]+}}, i32 0) ]
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* null, i32 0) ]
define void @zero_alignment(ptr %p) {
  call void @llvm.assume(i1 true) [ "align"(ptr %p, i32 0) ]
  call void @llvm.assume(i1 true) [ "align"(ptr null, i32 0) ]
  ret void
}
; CHECK-LABEL: define void @non_power_alignment(
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* %{{[0-9]+}}, i32 3) ]
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* null, i32 3) ]
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* inttoptr (i64 12 to i8*), i32 3) ]
define void @non_power_alignment(ptr %p) {
  call void @llvm.assume(i1 true) [ "align"(ptr %p, i32 3) ]
  call void @llvm.assume(i1 true) [ "align"(ptr null, i32 3) ]
  call void @llvm.assume(i1 true) [ "align"(ptr inttoptr (i64 12 to ptr), i32 3) ]
  ret void
}

; CHECK-LABEL: define void @wide_pointer(
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8 addrspace(4)* %{{[0-9]+}}, i128 16) ]
define void @wide_pointer(ptr addrspace(4) %p) {
  call void @llvm.assume(i1 true) [ "align"(ptr addrspace(4) %p, i128 16) ]
  ret void
}

; Preserve literal pointer values, signed offsets and wide alignment constants.
; Offset is displacement from an aligned base, not displacement towards one.
; CHECK-LABEL: define void @positive_offset_ok()
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* inttoptr (i64 19 to i8*), i32 16, i32 3) ]
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* inttoptr (i64 19 to i8*), i32 16, i32 1) ]
define void @positive_offset_ok() {
  call void @llvm.assume(i1 true) [ "align"(ptr inttoptr (i64 19 to ptr), i32 16, i32 3) ]
  call void @llvm.assume(i1 true) [ "align"(ptr inttoptr (i64 19 to ptr), i32 16, i32 1) ]
  ret void
}
; CHECK-LABEL: define void @negative_offset_ok()
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* inttoptr (i64 13 to i8*), i32 16, i32 -3) ]
define void @negative_offset_ok() {
  call void @llvm.assume(i1 true) [ "align"(ptr inttoptr (i64 13 to ptr), i32 16, i32 -3) ]
  ret void
}
; CHECK-LABEL: define void @wide_alignment(
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8* %{{[0-9]+}}, i128 1208925819614629174706176) ]
define void @wide_alignment(ptr %p) {
  call void @llvm.assume(i1 true) [ "align"(ptr %p, i128 1208925819614629174706176) ]
  ret void
}

;--- nonintegral.ll
; Preserve alignment on non-integral pointers without integer lowering.
; CHECK-LABEL: define void @unsupported(
; CHECK-SAME: i8 addrspace(1)* %[[P:[0-9]+]])
; CHECK: call void @llvm.assume(i1 true) [ "align"(i8 addrspace(1)* %[[P]], i64 16) ]
target datalayout = "e-p:64:64-p1:64:64-ni:1"
declare void @llvm.assume(i1)
define void @unsupported(ptr addrspace(1) %p) {
  call void @llvm.assume(i1 true) [ "align"(ptr addrspace(1) %p, i64 16) ]
  ret void
}

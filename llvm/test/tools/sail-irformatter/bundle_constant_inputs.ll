; RUN: sail-irformatter -S --verify-pointers %s -o %t
; RUN: FileCheck %s --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}' --implicit-check-not='fake.cast' < %t
;
; Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
; See https://llvm.org/LICENSE.txt for license information.
; SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
;
; i128 elements retain ConstantArray representation, unlike ConstantDataArray.
; Literal pointer vectors must be converted lane by lane in both bundle paths.
; Attached-call operands must remain Function values, not data-pointer casts.

declare <2 x float> @llvm.masked.load.v2f32.p0(ptr, i32, <2 x i1>, <2 x float>)
declare <2 x float> @llvm.masked.gather.v2f32.v2p3(<2 x ptr addrspace(3)>, <2 x i1>, <2 x float>)
declare ptr @producer()
declare ptr @llvm.objc.retainAutoreleasedReturnValue(ptr)

; CHECK-LABEL: define i8* @bundle_inputs(
; CHECK: call fast <2 x float> @llvm.masked.load.v2f32.p0v2f32({{.*}}i32 4,{{.*}}) [ "deopt"([2 x i128] [i128 1, i128 2], <2 x i8 addrspace(3)*> <i8 addrspace(3)* null, i8 addrspace(3)* inttoptr (i32 16 to i8 addrspace(3)*)>) ]
; CHECK: call fast <2 x float> @llvm.masked.gather.v2f32.v2p3f32(<2 x float addrspace(3)*> <float addrspace(3)* null, float addrspace(3)* inttoptr (i32 16 to float addrspace(3)*)>, i32 1,
; CHECK: %[[OBJ:[0-9]+]] = call i8* @producer() [ "clang.arc.attachedcall"(i8* (i8*)* @llvm.objc.retainAutoreleasedReturnValue), "deopt"([2 x i128] [i128 1, i128 2], [2 x i32] [i32 1, i32 2], <2 x i8 addrspace(3)*> <i8 addrspace(3)* null, i8 addrspace(3)* inttoptr (i32 16 to i8 addrspace(3)*)>) ]
; CHECK: ret i8* %[[OBJ]]
define ptr @bundle_inputs(ptr %p, <2 x i1> %mask) {
  %loaded = call fast <2 x float> @llvm.masked.load.v2f32.p0(ptr %p, i32 4, <2 x i1> %mask, <2 x float> zeroinitializer) [ "deopt"([2 x i128] [i128 1, i128 2], <2 x ptr addrspace(3)> <ptr addrspace(3) null, ptr addrspace(3) inttoptr (i32 16 to ptr addrspace(3))>) ]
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

; Masked calls preserve bundles and metadata through both signature forms.
declare <4 x float> @llvm.masked.load.v4f32.p0(ptr, i32 immarg, <4 x i1>, <4 x float>)
declare void @llvm.masked.store.v4f32.p3(<4 x float>, ptr addrspace(3), i32 immarg, <4 x i1>)
declare <4 x float> @llvm.masked.gather.v4f32.v4p3(<4 x ptr addrspace(3)>, i32 immarg, <4 x i1>, <4 x float>)
declare void @llvm.masked.scatter.v4f32.v4p0(<4 x float>, <4 x ptr>, i32 immarg, <4 x i1>)

define <4 x float> @load4(ptr %p, <4 x i1> %mask, <4 x float> %pass, ptr %state, { ptr, i32 } %aggregate) {
; CHECK-LABEL: define <4 x float> @load4(
; CHECK: tail call <4 x float> @llvm.masked.load.v4f32.p0v4f32(<4 x float>* nonnull %{{.*}}, i32 8, <4 x i1> %{{.*}}, <4 x float> %{{.*}}) #[[ATTR:[0-9]+]] [ "deopt"(i32 11, i8* %{{.*}}, { i8*, i32 } %{{.*}}), "sail.test"(i64 101, i8* null) ], !sail.test ![[MD:[0-9]+]]
  %r = tail call <4 x float> @llvm.masked.load.v4f32.p0(ptr nonnull %p, i32 8, <4 x i1> %mask, <4 x float> %pass) #0 [ "deopt"(i32 11, ptr %state, { ptr, i32 } %aggregate), "sail.test"(i64 101, ptr null) ], !sail.test !1
  ret <4 x float> %r
}

define void @store4(ptr addrspace(3) %p, <4 x i1> %mask, <4 x float> %value, ptr addrspace(3) %state) {
; CHECK-LABEL: define void @store4(
; CHECK: call void @llvm.masked.store.v4f32.p3v4f32(<4 x float> %{{.*}}, <4 x float> addrspace(3)* nonnull %{{.*}}, i32 4, <4 x i1> %{{.*}}) #[[ATTR]] [ "deopt"(i32 22, i8 addrspace(3)* %{{.*}}), "sail.test"(i64 102) ], !sail.test ![[MD]]
  call void @llvm.masked.store.v4f32.p3(<4 x float> %value, ptr addrspace(3) nonnull %p, i32 4, <4 x i1> %mask) #0 [ "deopt"(i32 22, ptr addrspace(3) %state), "sail.test"(i64 102) ], !sail.test !1
  ret void
}

define <4 x float> @gather4(<4 x ptr addrspace(3)> %p, <4 x i1> %mask, <4 x float> %pass, <2 x ptr> %state) {
; CHECK-LABEL: define <4 x float> @gather4(
; CHECK: call <4 x float> @llvm.masked.gather.v4f32.v4p3f32(<4 x float addrspace(3)*> %{{.*}}, i32 2, <4 x i1> %{{.*}}, <4 x float> %{{.*}}) #[[ATTR]] [ "deopt"(i32 33, <2 x i8*> %{{.*}}), "sail.test"(i64 103) ], !sail.test ![[MD]]
  %r = call <4 x float> @llvm.masked.gather.v4f32.v4p3(<4 x ptr addrspace(3)> %p, i32 2, <4 x i1> %mask, <4 x float> %pass) #0 [ "deopt"(i32 33, <2 x ptr> %state), "sail.test"(i64 103) ], !sail.test !1
  ret <4 x float> %r
}

define void @scatter4(<4 x ptr> %p, <4 x i1> %mask, <4 x float> %value) {
; CHECK-LABEL: define void @scatter4(
; CHECK: call void @llvm.masked.scatter.v4f32.v4p0f32(<4 x float> %{{.*}}, <4 x float*> %{{.*}}, i32 1, <4 x i1> %{{.*}}) #[[ATTR]] [ "sail.test"(i64 104), "deopt"(i32 44, i8* null) ], !sail.test ![[MD]]
  call void @llvm.masked.scatter.v4f32.v4p0(<4 x float> %value, <4 x ptr> %p, i32 1, <4 x i1> %mask) #0 [ "sail.test"(i64 104), "deopt"(i32 44, ptr null) ], !sail.test !1
  ret void
}

declare <2 x float> @llvm.masked.load.v2f32.p3(ptr addrspace(3), <2 x i1>, <2 x float>)
declare void @llvm.masked.store.v2f32.p0(<2 x float>, ptr, <2 x i1>)
declare <2 x float> @llvm.masked.gather.v2f32.v2p0(<2 x ptr>, <2 x i1>, <2 x float>)
declare void @llvm.masked.scatter.v2f32.v2p3(<2 x float>, <2 x ptr addrspace(3)>, <2 x i1>)

define <2 x float> @load3(ptr addrspace(3) %p, <2 x i1> %mask, <2 x float> %pass) {
; CHECK-LABEL: define <2 x float> @load3(
; CHECK: call <2 x float> @llvm.masked.load.v2f32.p3v2f32(<2 x float> addrspace(3)* {{.*}}, i32 4, <2 x i1> %{{.*}}, <2 x float> %{{.*}}) [ "deopt"(i32 55, i8 addrspace(3)* null), "sail.test"(i64 105) ]
  %r = call <2 x float> @llvm.masked.load.v2f32.p3(ptr addrspace(3) align 4 %p, <2 x i1> %mask, <2 x float> %pass) [ "deopt"(i32 55, ptr addrspace(3) null), "sail.test"(i64 105) ]
  ret <2 x float> %r
}

define void @store3(ptr %p, <2 x i1> %mask, <2 x float> %value) {
; CHECK-LABEL: define void @store3(
; CHECK: call void @llvm.masked.store.v2f32.p0v2f32(<2 x float> %{{.*}}, <2 x float>* {{.*}}, i32 2, <2 x i1> %{{.*}}) [ "deopt"(i32 66, i8* null), "sail.test"(i64 106) ]
  call void @llvm.masked.store.v2f32.p0(<2 x float> %value, ptr align 2 %p, <2 x i1> %mask) [ "deopt"(i32 66, ptr null), "sail.test"(i64 106) ]
  ret void
}

define <2 x float> @gather3(<2 x ptr> %p, <2 x i1> %mask, <2 x float> %pass) {
; CHECK-LABEL: define <2 x float> @gather3(
; CHECK: call <2 x float> @llvm.masked.gather.v2f32.v2p0f32(<2 x float*> %{{.*}}, i32 1, <2 x i1> %{{.*}}, <2 x float> %{{.*}}) [ "deopt"(i32 77, i8* null), "sail.test"(i64 107) ]
  %r = call <2 x float> @llvm.masked.gather.v2f32.v2p0(<2 x ptr> %p, <2 x i1> %mask, <2 x float> %pass) [ "deopt"(i32 77, ptr null), "sail.test"(i64 107) ]
  ret <2 x float> %r
}

define void @scatter3(<2 x ptr addrspace(3)> %p, <2 x i1> %mask, <2 x float> %value) {
; CHECK-LABEL: define void @scatter3(
; CHECK: call void @llvm.masked.scatter.v2f32.v2p3f32(<2 x float> %{{.*}}, <2 x float addrspace(3)*> %{{.*}}, i32 1, <2 x i1> %{{.*}}) [ "deopt"(i32 88, i8* null), "sail.test"(i64 108) ]
  call void @llvm.masked.scatter.v2f32.v2p3(<2 x float> %value, <2 x ptr addrspace(3)> %p, <2 x i1> %mask) [ "deopt"(i32 88, ptr null), "sail.test"(i64 108) ]
  ret void
}

attributes #0 = { nounwind "sail.call"="preserved" }
; CHECK: attributes #[[ATTR]] = { nounwind "sail.call"="preserved" }
; CHECK: ![[MD]] = !{!"preserved"}
!0 = !{}
!1 = !{!"preserved"}

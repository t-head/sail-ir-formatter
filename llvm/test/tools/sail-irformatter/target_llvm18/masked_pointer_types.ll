; RUN: sail-irformatter --target-llvm=18 -S < %s | FileCheck %s

declare <4 x float> @llvm.masked.load.v4f32.p3(ptr addrspace(3), <4 x i1>, <4 x float>)
declare void @llvm.masked.store.v4f32.p3(<4 x float>, ptr addrspace(3), <4 x i1>)
declare <4 x float> @llvm.masked.gather.v4f32.v4p1(<4 x ptr addrspace(1)>, <4 x i1>, <4 x float>)
declare void @llvm.masked.scatter.v4f32.v4p1(<4 x float>, <4 x ptr addrspace(1)>, <4 x i1>)

; CHECK-LABEL: define void @masked_ops(
; CHECK: [[LOADED:%[^ ]+]] = call <4 x float> @llvm.masked.load.v4f32.p3(ptr addrspace(3){{( align 4)?}} %ptr, i32 4, <4 x i1> %mask, <4 x float> %passthru)
; CHECK: call void @llvm.masked.store.v4f32.p3(<4 x float> [[LOADED]], ptr addrspace(3){{( align 4)?}} %ptr, i32 4, <4 x i1> %mask)
; CHECK: [[GATHERED:%[^ ]+]] = call <4 x float> @llvm.masked.gather.v4f32.v4p1(<4 x ptr addrspace(1)>{{( align 4)?}} %ptrs, i32 4, <4 x i1> %mask, <4 x float> %passthru)
; CHECK: call void @llvm.masked.scatter.v4f32.v4p1(<4 x float> [[GATHERED]], <4 x ptr addrspace(1)>{{( align 4)?}} %ptrs, i32 4, <4 x i1> %mask)
; CHECK-DAG: declare <4 x float> @llvm.masked.load.v4f32.p3(ptr addrspace(3){{[^,]*}}, i32{{[^,]*}}, <4 x i1>, <4 x float>)
; CHECK-DAG: declare void @llvm.masked.store.v4f32.p3(<4 x float>, ptr addrspace(3){{[^,]*}}, i32{{[^,]*}}, <4 x i1>)
; CHECK-DAG: declare <4 x float> @llvm.masked.gather.v4f32.v4p1(<4 x ptr addrspace(1)>{{[^,]*}}, i32{{[^,]*}}, <4 x i1>, <4 x float>)
; CHECK-DAG: declare void @llvm.masked.scatter.v4f32.v4p1(<4 x float>, <4 x ptr addrspace(1)>{{[^,]*}}, i32{{[^,]*}}, <4 x i1>)
define void @masked_ops(ptr addrspace(3) %ptr, <4 x ptr addrspace(1)> %ptrs, <4 x i1> %mask, <4 x float> %passthru) {
  %loaded = call <4 x float> @llvm.masked.load.v4f32.p3(ptr addrspace(3) align 4 %ptr, <4 x i1> %mask, <4 x float> %passthru)
  call void @llvm.masked.store.v4f32.p3(<4 x float> %loaded, ptr addrspace(3) align 4 %ptr, <4 x i1> %mask)
  %gathered = call <4 x float> @llvm.masked.gather.v4f32.v4p1(<4 x ptr addrspace(1)> align 4 %ptrs, <4 x i1> %mask, <4 x float> %passthru)
  call void @llvm.masked.scatter.v4f32.v4p1(<4 x float> %gathered, <4 x ptr addrspace(1)> align 4 %ptrs, <4 x i1> %mask)
  ret void
}

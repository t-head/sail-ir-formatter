; RUN: sail-irformatter -S -verify-pointers < %s | FileCheck %s

target datalayout = "e-i64:64-v16:16-v32:32-n16:32:64"
target triple = "nvptx64-nvidia-gpulibs"

; CHECK-LABEL: define ptx_kernel void @k(
; CHECK: call <4 x i32> @llvm.ppu.remote.load.bulk.volatile.b32x4(<4 x i32> addrspace(1)*
; CHECK: call <2 x i32> @llvm.ppu.remote.load.bulk.ncp.b32x2(<2 x i32> addrspace(1)*
; CHECK: call i32 @llvm.ppu.remote.load.bulk.b32(i32 addrspace(1)*
; CHECK: call void @llvm.ppu.remote.store.bulk.volatile.b32x4(<4 x i32> {{.*}}, <4 x i32> addrspace(1)*
; CHECK: call void @llvm.ppu.remote.signal.add.u32.strong.flush(i32 1, i32 addrspace(1)*
; CHECK: call i32 @llvm.ppu.tsm.cast.spin.i32(i32 addrspace(3)*
; CHECK: call i64 @llvm.ppu.tsm.cast.i64(i64 addrspace(3)*
; CHECK: call i32 @llvm.ppu.tsm.load.mbar(i32 addrspace(3)*
; CHECK: call i32 @llvm.ppu.tsm.mbar.arrive.drop(i64 addrspace(3)*
; CHECK: call i32 @llvm.ppu.tsm.mbar.arv.c(i32 {{.*}}, i64 addrspace(3)*
; CHECK: call void @llvm.ppu.acp.commit.mbar(i64 addrspace(3)*
; CHECK: call void @llvm.ppu.vmem.ld.tsm.b32x4.kp2.pf128(<4 x i32> addrspace(3)* {{.*}}, <4 x i32> addrspace(1)*
; CHECK: call void @llvm.ppu.vmem.conv.ld.tsm.kp1(i32 addrspace(3)* {{.*}}, i32 addrspace(1)*
; CHECK: call void @llvm.ppu.vmem.aiu.ld.tsm.tile(i32 addrspace(3)*
; CHECK: call void @llvm.ppu.vmem.pred.ld.tsm.b32x4(<4 x i32> addrspace(3)* {{.*}}, <4 x i32> addrspace(1)* {{.*}}, i1 true)
; CHECK: call void @llvm.ppu.remote.store.bulk.trcp(i32 0, i8 addrspace(1)*
; CHECK: %[[GEP:[0-9]+]] = getelementptr i8, i8 addrspace(1)* %{{[0-9]+}}, i64 16
; CHECK: %[[BC:[0-9]+]] = bitcast i8 addrspace(1)* %[[GEP]] to <4 x i32> addrspace(1)*
; CHECK: call <4 x i32> @llvm.ppu.remote.load.bulk.volatile.b32x4(<4 x i32> addrspace(1)* %[[BC]], i32 0)
; CHECK: call void @llvm.ppu.store.bulk.volatile.v4i32.p1(<4 x i32> {{.*}}, i8 addrspace(1)*
; CHECK: call <4 x i32> @llvm.ppu.tix.pred.remote.load.bulk.volatile.b32x4(<4 x i32> addrspace(1)*
; CHECK: call void @llvm.ppu.tix.pred.remote.store.bulk.b32x4(<4 x i32> {{.*}}, <4 x i32> addrspace(1)*
define ptx_kernel void @k(ptr addrspace(1) %g, ptr addrspace(3) %s) #0 {
  %v4 = call <4 x i32> @llvm.ppu.remote.load.bulk.volatile.b32x4(ptr addrspace(1) %g, i32 0)
  %v2 = call <2 x i32> @llvm.ppu.remote.load.bulk.ncp.b32x2(ptr addrspace(1) %g, i32 0)
  %v1 = call i32 @llvm.ppu.remote.load.bulk.b32(ptr addrspace(1) %g, i32 0)
  call void @llvm.ppu.remote.store.bulk.volatile.b32x4(<4 x i32> %v4, ptr addrspace(1) %g, i32 0)
  call void @llvm.ppu.remote.signal.add.u32.strong.flush(i32 1, ptr addrspace(1) %g)
  %c32 = call i32 @llvm.ppu.tsm.cast.spin.i32(ptr addrspace(3) %s, i32 0, i32 0)
  %c64 = call i64 @llvm.ppu.tsm.cast.i64(ptr addrspace(3) %s, i64 0, i64 0)
  %m = call i32 @llvm.ppu.tsm.load.mbar(ptr addrspace(3) %s)
  %a = call i32 @llvm.ppu.tsm.mbar.arrive.drop(ptr addrspace(3) %s, i1 false, i1 false)
  %ac = call i32 @llvm.ppu.tsm.mbar.arv.c(i32 0, ptr addrspace(3) %s, i1 false, i1 false)
  call void @llvm.ppu.acp.commit.mbar(ptr addrspace(3) %s)
  call void @llvm.ppu.vmem.ld.tsm.b32x4.kp2.pf128(ptr addrspace(3) %s, ptr addrspace(1) %g)
  call void @llvm.ppu.vmem.conv.ld.tsm.kp1(ptr addrspace(3) %s, ptr addrspace(1) %g, i32 0, i32 0, i32 0, i32 0, i32 0, i32 0)
  call void @llvm.ppu.vmem.aiu.ld.tsm.tile(ptr addrspace(3) %s, i32 0, <8 x i32> zeroinitializer, i32 0, i32 0, i32 0, i32 0, i32 0)
  call void @llvm.ppu.vmem.pred.ld.tsm.b32x4(ptr addrspace(3) %s, ptr addrspace(1) %g, i1 true)
  call void @llvm.ppu.remote.store.bulk.trcp(i32 0, ptr addrspace(1) %g, i32 0)
  %gep = getelementptr i8, ptr addrspace(1) %g, i64 16
  %g4 = call <4 x i32> @llvm.ppu.remote.load.bulk.volatile.b32x4(ptr addrspace(1) %gep, i32 0)
  call void @llvm.ppu.store.bulk.volatile.v4i32.p1(<4 x i32> %v4, ptr addrspace(1) %g)
  %p4 = call <4 x i32> @llvm.ppu.tix.pred.remote.load.bulk.volatile.b32x4(ptr addrspace(1) %g, <4 x i32> zeroinitializer, i1 true, i32 0)
  call void @llvm.ppu.tix.pred.remote.store.bulk.b32x4(<4 x i32> %p4, ptr addrspace(1) %g, i32 0, i1 true)
  ret void
}

; CHECK: declare <4 x i32> @llvm.ppu.remote.load.bulk.volatile.b32x4(<4 x i32> addrspace(1)*, i32
declare <4 x i32> @llvm.ppu.remote.load.bulk.volatile.b32x4(ptr addrspace(1), i32) #1
; CHECK: declare <2 x i32> @llvm.ppu.remote.load.bulk.ncp.b32x2(<2 x i32> addrspace(1)*, i32
declare <2 x i32> @llvm.ppu.remote.load.bulk.ncp.b32x2(ptr addrspace(1), i32) #1
; CHECK: declare i32 @llvm.ppu.remote.load.bulk.b32(i32 addrspace(1)*, i32
declare i32 @llvm.ppu.remote.load.bulk.b32(ptr addrspace(1), i32) #1
; CHECK: declare void @llvm.ppu.remote.store.bulk.volatile.b32x4(<4 x i32>, <4 x i32> addrspace(1)*, i32
declare void @llvm.ppu.remote.store.bulk.volatile.b32x4(<4 x i32>, ptr addrspace(1), i32) #2
; CHECK: declare void @llvm.ppu.remote.signal.add.u32.strong.flush(i32, i32 addrspace(1)*
declare void @llvm.ppu.remote.signal.add.u32.strong.flush(i32, ptr addrspace(1)) #2
; CHECK: declare i32 @llvm.ppu.tsm.cast.spin.i32(i32 addrspace(3)*, i32, i32
declare i32 @llvm.ppu.tsm.cast.spin.i32(ptr addrspace(3), i32, i32) #1
; CHECK: declare i64 @llvm.ppu.tsm.cast.i64(i64 addrspace(3)*, i64, i64
declare i64 @llvm.ppu.tsm.cast.i64(ptr addrspace(3), i64, i64) #1
; CHECK: declare i32 @llvm.ppu.tsm.load.mbar(i32 addrspace(3)*
declare i32 @llvm.ppu.tsm.load.mbar(ptr addrspace(3)) #1
; CHECK: declare i32 @llvm.ppu.tsm.mbar.arrive.drop(i64 addrspace(3)*, i1, i1
declare i32 @llvm.ppu.tsm.mbar.arrive.drop(ptr addrspace(3), i1, i1) #1
; CHECK: declare i32 @llvm.ppu.tsm.mbar.arv.c(i32, i64 addrspace(3)*, i1, i1
declare i32 @llvm.ppu.tsm.mbar.arv.c(i32, ptr addrspace(3), i1, i1) #1
; CHECK: declare void @llvm.ppu.acp.commit.mbar(i64 addrspace(3)*
declare void @llvm.ppu.acp.commit.mbar(ptr addrspace(3)) #2
; CHECK: declare void @llvm.ppu.vmem.ld.tsm.b32x4.kp2.pf128(<4 x i32> addrspace(3)*, <4 x i32> addrspace(1)*
declare void @llvm.ppu.vmem.ld.tsm.b32x4.kp2.pf128(ptr addrspace(3), ptr addrspace(1)) #2
; CHECK: declare void @llvm.ppu.vmem.conv.ld.tsm.kp1(i32 addrspace(3)*, i32 addrspace(1)*, i32, i32, i32, i32, i32, i32
declare void @llvm.ppu.vmem.conv.ld.tsm.kp1(ptr addrspace(3), ptr addrspace(1), i32, i32, i32, i32, i32, i32) #2
; CHECK: declare void @llvm.ppu.vmem.aiu.ld.tsm.tile(i32 addrspace(3)*, i32, <8 x i32>, i32, i32, i32, i32, i32
declare void @llvm.ppu.vmem.aiu.ld.tsm.tile(ptr addrspace(3), i32, <8 x i32>, i32, i32, i32, i32, i32) #2
; CHECK: declare void @llvm.ppu.vmem.pred.ld.tsm.b32x4(<4 x i32> addrspace(3)*, <4 x i32> addrspace(1)*, i1
declare void @llvm.ppu.vmem.pred.ld.tsm.b32x4(ptr addrspace(3), ptr addrspace(1), i1) #2
; CHECK: declare void @llvm.ppu.remote.store.bulk.trcp(i32, i8 addrspace(1)*, i32
declare void @llvm.ppu.remote.store.bulk.trcp(i32, ptr addrspace(1), i32) #2
; CHECK: declare void @llvm.ppu.store.bulk.volatile.v4i32.p1(<4 x i32>, i8 addrspace(1)*
declare void @llvm.ppu.store.bulk.volatile.v4i32.p1(<4 x i32>, ptr addrspace(1)) #2
; CHECK: declare <4 x i32> @llvm.ppu.tix.pred.remote.load.bulk.volatile.b32x4(<4 x i32> addrspace(1)*, <4 x i32>, i1, i32
declare <4 x i32> @llvm.ppu.tix.pred.remote.load.bulk.volatile.b32x4(ptr addrspace(1), <4 x i32>, i1, i32) #1
; CHECK: declare void @llvm.ppu.tix.pred.remote.store.bulk.b32x4(<4 x i32>, <4 x i32> addrspace(1)*, i32, i1
declare void @llvm.ppu.tix.pred.remote.store.bulk.b32x4(<4 x i32>, ptr addrspace(1), i32, i1) #2

attributes #0 = { "nvvm.reqntid"="32,1,1" }
attributes #1 = { nounwind memory(argmem: read) }
attributes #2 = { nounwind memory(argmem: write) }
; RUN: sail-irformatter -S -verify-pointers < %s | FileCheck %s

target triple = "nvptx64-nvidia-cuda"

; CHECK-LABEL: define void @select_mixed_operands(
; CHECK: %[[A0:.+]] = insertelement <2 x i8 addrspace(1)*> poison, i8 addrspace(1)* %{{.+}}, i32 0
; CHECK-NEXT: %[[A1:.+]] = insertelement <2 x i8 addrspace(1)*> %[[A0]], i8 addrspace(1)* %{{.+}}, i32 1
; CHECK-NEXT: %[[B0:.+]] = insertelement <2 x i8 addrspace(1)*> poison, i8 addrspace(1)* %{{.+}}, i32 0
; CHECK-NEXT: %[[B1:.+]] = insertelement <2 x i8 addrspace(1)*> %[[B0]], i8 addrspace(1)* %{{.+}}, i32 1
; CHECK-NEXT: %[[S1:.+]] = select <2 x i1> %{{.+}}, <2 x i8 addrspace(1)*> %[[A1]], <2 x i8 addrspace(1)*> %{{.+}}
; CHECK-NEXT: %[[S2:.+]] = select <2 x i1> %{{.+}}, <2 x i8 addrspace(1)*> %[[A1]], <2 x i8 addrspace(1)*> %[[B1]]
; CHECK-NEXT: %[[S3:.+]] = select <2 x i1> %{{.+}}, <2 x i8 addrspace(1)*> %[[S1]], <2 x i8 addrspace(1)*> %[[S2]]
; CHECK-NEXT: call void @use(<2 x i8 addrspace(1)*> %[[S3]])
define void @select_mixed_operands(<2 x ptr addrspace(1)> %other, <2 x i1> %cond, ptr addrspace(1) %p0, ptr addrspace(1) %p1, ptr addrspace(1) %q0, ptr addrspace(1) %q1) {
entry:
  %a0 = insertelement <2 x ptr addrspace(1)> poison, ptr addrspace(1) %p0, i32 0
  %a1 = insertelement <2 x ptr addrspace(1)> %a0, ptr addrspace(1) %p1, i32 1
  %b0 = insertelement <2 x ptr addrspace(1)> poison, ptr addrspace(1) %q0, i32 0
  %b1 = insertelement <2 x ptr addrspace(1)> %b0, ptr addrspace(1) %q1, i32 1
  %s1 = select <2 x i1> %cond, <2 x ptr addrspace(1)> %a1, <2 x ptr addrspace(1)> %other
  %s2 = select <2 x i1> %cond, <2 x ptr addrspace(1)> %a1, <2 x ptr addrspace(1)> %b1
  %s3 = select <2 x i1> %cond, <2 x ptr addrspace(1)> %s1, <2 x ptr addrspace(1)> %s2
  call void @use(<2 x ptr addrspace(1)> %s3)
  ret void
}

declare void @use(<2 x ptr addrspace(1)>)

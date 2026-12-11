; RUN: sail-irformatter -S < %s | FileCheck %s

; BackendOption: -nvptx-fma-level=2
; BackendOption: -nvptx-prec-divf32=1
; BackendOption: -nvptx-prec-sqrtf32=1
; BackendOption: -misched-stall-cycle=1
; a plain comment that must not survive

; CHECK: ; BackendOption: -nvptx-fma-level=2
; CHECK-NEXT: ; BackendOption: -nvptx-prec-divf32=1
; CHECK-NEXT: ; BackendOption: -nvptx-prec-sqrtf32=1
; CHECK-NEXT: ; BackendOption: -misched-stall-cycle=1
; CHECK-NEXT: ; ModuleID
; CHECK-NOT: a plain comment that must not survive

target triple = "nvptx64-nvidia-cuda"

define float @divf32(float %a, float %b) {
entry:
  %r = fdiv float %a, %b
  ret float %r
}

; Option-looking lines inside module asm are data, not options.
module asm "first
; BackendOption: -nvptx-prec-divf32=0
last"

; RUN: sail-irformatter -S < %s | FileCheck %s
; RUN: sail-irformatter -S < %s | sed -n 1p | FileCheck %s --check-prefix=TOP

; BackendOption: -nvptx-fma-level=2
; BackendOption: -nvptx-prec-divf32=1
; BackendOption: -nvptx-prec-sqrtf32=1
; BackendOption: -misched-stall-cycle=1
; a plain comment that must not survive

; TOP: ; BackendOption: -nvptx-fma-level=2
; CHECK: ; BackendOption: -nvptx-fma-level=2
; CHECK-NEXT: ; BackendOption: -nvptx-prec-divf32=1
; CHECK-NEXT: ; BackendOption: -nvptx-prec-sqrtf32=1
; CHECK-NEXT: ; BackendOption: -misched-stall-cycle=1
; CHECK-NOT: a plain comment that must not survive

target triple = "nvptx64-nvidia-cuda"

define float @divf32(float %a, float %b) {
entry:
  %r = fdiv float %a, %b
  ret float %r
}

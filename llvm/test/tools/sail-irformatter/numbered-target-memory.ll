; RUN: %split-file %s %t.parts
; RUN: sail-irformatter --target-llvm=13 -S < %t.parts/valid.ll | FileCheck %s --check-prefix=LLVM13
; RUN: sail-irformatter --target-llvm=18 -S < %t.parts/valid.ll | FileCheck %s --check-prefix=LLVM18
; RUN: not sail-irformatter -S < %t.parts/unknown-slot.ll 2>&1 | FileCheck %s --check-prefix=UNKNOWN-SLOT
; RUN: not sail-irformatter -S < %t.parts/default-after-slot.ll 2>&1 | FileCheck %s --check-prefix=DEFAULT-AFTER-SLOT

; LLVM13: declare void @slot_union(){{$}}
; LLVM13: Function Attrs: writeonly
; LLVM13-NEXT: declare void @override_one_slot()
; LLVM13: declare void @preserve_default(){{$}}
; LLVM13: Function Attrs: readonly
; LLVM13-NEXT: declare void @override_group_default()
; LLVM13: Function Attrs: writeonly
; LLVM13-NEXT: declare void @inherit_slot()

; LLVM18: Function Attrs: memory(readwrite, argmem: none, inaccessiblemem: none)
; LLVM18-NEXT: declare void @slot_union()
; LLVM18: Function Attrs: memory(write, argmem: none, inaccessiblemem: none)
; LLVM18-NEXT: declare void @override_one_slot()
; LLVM18: Function Attrs: memory(readwrite)
; LLVM18-NEXT: declare void @preserve_default()
; LLVM18: Function Attrs: memory(read, argmem: none, inaccessiblemem: none)
; LLVM18-NEXT: declare void @override_group_default()
; LLVM18: Function Attrs: memory(write, argmem: none, inaccessiblemem: none)
; LLVM18-NEXT: declare void @inherit_slot()

; UNKNOWN-SLOT: error: expected memory location
; DEFAULT-AFTER-SLOT: error: target memory default access kind must be specified first

;--- valid.ll
declare void @slot_union() memory(target_mem0: read, target_mem1: write)
declare void @override_one_slot() memory(target_mem0: read, target_mem1: write, target_mem0: none)
declare void @preserve_default() memory(readwrite, target_mem0: none, target_mem1: none)
declare void @override_group_default() memory(target_mem: readwrite, target_mem0: read, target_mem1: none)
declare void @inherit_slot() memory(target_mem: write, target_mem0: none)

;--- unknown-slot.ll
declare void @probe() memory(target_mem2: read)

;--- default-after-slot.ll
declare void @probe() memory(target_mem0: write, target_mem: none)

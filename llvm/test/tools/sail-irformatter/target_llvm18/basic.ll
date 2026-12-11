; RUN: sail-irformatter --target-llvm=18 -S < %s | FileCheck %s

; 18 mode keeps opaque pointers, parameter names and memory(...) attributes,
; and only rewrites 3-arg masked intrinsics to the 4-arg form.

; CHECK: define i32 @f(ptr %p)
; CHECK: %x = load i32, ptr %p, align 4
define i32 @f(ptr %p) {
  %x = load i32, ptr %p, align 4
  ret i32 %x
}

; CHECK: define void @store(ptr align 4 %p, <4 x i32> %v, <4 x i1> %m)
; CHECK: call void @llvm.masked.store.v4i32.p0(<4 x i32> %v, ptr %p, i32 4, <4 x i1> %m)
declare void @llvm.masked.store.v4i32.p0(<4 x i32>, ptr, <4 x i1>)
define void @store(ptr align 4 %p, <4 x i32> %v, <4 x i1> %m) {
  call void @llvm.masked.store.v4i32.p0(<4 x i32> %v, ptr %p, <4 x i1> %m)
  ret void
}

; CHECK: define void @readonly_fn(ptr %p) #0
; CHECK: attributes #0 = { memory(argmem: read) }
define void @readonly_fn(ptr %p) memory(argmem: read) {
  ret void
}

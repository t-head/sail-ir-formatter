; RUN: %python -c "import base64,pathlib,re; \
; RUN:   text=pathlib.Path('%s').read_text(); \
; RUN:   data=re.search(r'^; BITCODE: (.+)$', text, re.M).group(1); \
; RUN:   pathlib.Path('%t.bc').write_bytes(base64.b64decode(data))"
; RUN: sail-irformatter -S --verify-pointers %t.bc | FileCheck %s --check-prefix=TYPED --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
; RUN: sail-irformatter -S --type-pointers=false %t.bc | FileCheck %s --check-prefix=RAW
; RUN: sail-irformatter -S --verify-pointers %s | FileCheck %s --check-prefix=TYPED --implicit-check-not='{{(^|[[:space:]<])ptr([^[:alnum:]_]|$)}}'
; RUN: sail-irformatter -S --type-pointers=false %s | FileCheck %s --check-prefix=RAW
;
; The embedded bitcode preserves all three declarations and their original calls.
; Generate it without llvm-as remangling or adding a new CI tool dependency.
; Do not inspect all users before materialization; preserve each source guarantee.

source_filename = "masked-bitcode-input"
declare <2 x float> @llvm.masked.load.v2f32.p0(ptr align 16, <2 x i1>, <2 x float>)
declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr align 32, <2 x i1>, <2 x float>)
declare <2 x float> @llvm.masked.load.v2f32.p0i8(ptr, <2 x i1>, <2 x float>)

; TYPED-LABEL: define <2 x float> @canonical_caller(
; TYPED: call <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* align 16 %{{[0-9]+}}, i32 16,
; RAW-LABEL: define <2 x float> @canonical_caller(
; RAW: call <2 x float> @llvm.masked.load.v2f32.p0(ptr align 16 %{{[^, ]+}},
define <2 x float> @canonical_caller(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

; TYPED-LABEL: define <2 x float> @renamed_caller(
; TYPED: call <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* align 32 %{{[0-9]+}}, i32 32,
; RAW-LABEL: define <2 x float> @renamed_caller(
; RAW: call <2 x float> @llvm.masked.load.v2f32.p0(ptr align 32 %{{[^, ]+}},
define <2 x float> @renamed_caller(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0v2f32(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}

; TYPED-LABEL: define <2 x float> @unknown_caller(
; TYPED: call <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* %{{[0-9]+}}, i32 1,
; RAW-LABEL: define <2 x float> @unknown_caller(
; RAW: call <2 x float> @llvm.masked.load.v2f32.p0(ptr %{{[^, ]+}},
define <2 x float> @unknown_caller(ptr %p, <2 x i1> %m) {
  %r = call <2 x float> @llvm.masked.load.v2f32.p0i8(ptr %p, <2 x i1> %m, <2 x float> zeroinitializer)
  ret <2 x float> %r
}
; TYPED: declare <2 x float> @llvm.masked.load.v2f32.p0v2f32(<2 x float>* nocapture, i32 immarg,

; BITCODE: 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

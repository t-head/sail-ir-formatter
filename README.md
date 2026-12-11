# Sail IR Formatter

A command-line tool that prepares LLVM IR for PPU code generation. The output targets one of the two ppu-llc generations, selected with `--target-llvm`:

- `13` (default): converts opaque pointers to typed pointers and rewrites `memory(...)` attributes for the LLVM 13 based ppu-llc.
- `18`: keeps opaque pointers and `memory(...)` attributes for the LLVM 18 based ppu-llc, only rewriting 3-arg masked intrinsics to the required 4-arg form.

For example, [triton-for-sail](https://github.com/t-head/triton-for-sail/blob/235464c50eb706e09b981198c1117b5a5e6c91b2/third_party/ppu/backend/compiler.py#L471) uses it to prepare LLVM IR for PPU code generation.

## Build

Run from the repository root:

```sh
./build.sh
```

The script builds all default targets in Release mode and runs the formatter tests. The executable is `build/bin/sail-irformatter`; no separate LLVM installation is required.

## Usage

Write converted textual IR:

```sh
build/bin/sail-irformatter -S input.ll -o output.ll
```

Prepare IR for the LLVM 18 based ppu-llc:

```sh
build/bin/sail-irformatter --target-llvm=18 -S input.ll -o output.ll
```

Omit `-S` to write **bitcode**, regardless of the output extension:

```sh
build/bin/sail-irformatter input.ll -o output.bc
```

Input supports textual IR and compatible bitcode. Input and output default to standard input and standard output; `-` selects either explicitly:

```sh
build/bin/sail-irformatter -S < input.ll > output.ll
```

| Option | Default | Description |
| --- | --- | --- |
| `--target-llvm=<13\|18>` | `13` | LLVM version of the ppu-llc consuming the output |
| `-S` | Off | Write textual IR instead of bitcode |
| `-o <filename>` | `-` | Output file; `-` means standard output |
| `--type-pointers=<bool>` | `true` | Convert pointers and apply related compatibility handling (`--target-llvm=13` only) |
| `--trans-memory-attributes=<bool>` | `true` | Convert `memory(...)` to legacy attributes (`--target-llvm=13` only) |
| `--verify-pointers` | Off | Check remaining opaque pointers; not full IR verification (`--target-llvm=13` only) |
| `-f` | Off | Allow binary output to a terminal |

Use `=false` to disable boolean options. `--help-hidden` includes `-S` and use-list order options omitted from `--help`.

Conversion may discard unsupported information; always validate the output with your target toolchain.

## Testing

`./build.sh` runs the formatter tests automatically. To rerun them after building:

```sh
build/bin/llvm-lit -v llvm/test/tools/sail-irformatter
```

Tests cover pointers, attributes, and syntax compatibility, including `llvm18_dev/` and `mlirTrans/`. The latter contains LLVM IR, not MLIR text.

## Source layout

| Path | Purpose |
| --- | --- |
| [`llvm/tools/sail-irformatter/`](llvm/tools/sail-irformatter/) | CLI and conversion pipeline |
| [`TypingPointers.cpp`](llvm/lib/Transforms/Utils/TypingPointers.cpp) | Pointer conversion and checks |
| [`TransMemoryAttr.cpp`](llvm/lib/Transforms/Utils/TransMemoryAttr.cpp) | Memory-attribute conversion |
| [`DowngradeMaskedIntrinsics.cpp`](llvm/lib/Transforms/Utils/DowngradeMaskedIntrinsics.cpp) | 3-arg to 4-arg masked intrinsic rewrite (both target versions) |
| [`llvm/lib/AsmParser/`](llvm/lib/AsmParser/) | Parsing and syntax compatibility |
| [`AutoUpgrade.cpp`](llvm/lib/IR/AutoUpgrade.cpp) | Intrinsic compatibility |
| [`llvm/test/tools/sail-irformatter/`](llvm/test/tools/sail-irformatter/) | Regression tests |

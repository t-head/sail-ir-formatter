set(LLVM_LINK_COMPONENTS
  Analysis
  BinaryFormat
  BitWriter
  Core
  IPO
  IRReader
  IRPrinter
  Passes
  Support
  )

add_llvm_tool(sail-irformatter
  sail-irformatter.cpp

  DEPENDS
  intrinsics_gen
  llvm_vcsrevision_h
  )

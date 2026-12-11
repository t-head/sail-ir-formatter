set(LLVM_LINK_COMPONENTS
  Analysis
  BitWriter
  Core
  IPO
  IRReader
  IRPrinter
  Passes
  Support
  )

set(SAIL_IRFORMATTER_GIT_REV "unknown")
find_package(Git QUIET)
if(GIT_FOUND)
  execute_process(
    COMMAND ${GIT_EXECUTABLE} rev-parse HEAD
    WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
    RESULT_VARIABLE rev_result
    OUTPUT_VARIABLE rev_output
    ERROR_QUIET OUTPUT_STRIP_TRAILING_WHITESPACE)
  if(rev_result EQUAL 0)
    set(SAIL_IRFORMATTER_GIT_REV ${rev_output})
    execute_process(
      COMMAND ${GIT_EXECUTABLE} status --porcelain
      WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
      RESULT_VARIABLE status_result
      OUTPUT_VARIABLE status_output
      ERROR_QUIET)
    if(status_result EQUAL 0 AND NOT status_output STREQUAL "")
      string(APPEND SAIL_IRFORMATTER_GIT_REV "-dirty")
    endif()
  endif()
endif()

add_llvm_tool(sail-irformatter
  sail-irformatter.cpp

  DEPENDS
  intrinsics_gen
  )

target_compile_definitions(sail-irformatter PRIVATE
  SAIL_IRFORMATTER_GIT_REV="${SAIL_IRFORMATTER_GIT_REV}")

include(cmake/LibFuzzer.cmake)
include(CMakeDependentOption)
include(CheckCXXCompilerFlag)


include(CheckCXXSourceCompiles)


macro(ParaCL_supports_sanitizers)
  # Emscripten doesn't support sanitizers
  if(EMSCRIPTEN)
    set(SUPPORTS_UBSAN OFF)
    set(SUPPORTS_ASAN OFF)
  elseif((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND NOT WIN32)

    message(STATUS "Sanity checking UndefinedBehaviorSanitizer, it should be supported on this platform")
    set(TEST_PROGRAM "int main() { return 0; }")

    # Check if UndefinedBehaviorSanitizer works at link time
    set(CMAKE_REQUIRED_FLAGS "-fsanitize=undefined")
    set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=undefined")
    check_cxx_source_compiles("${TEST_PROGRAM}" HAS_UBSAN_LINK_SUPPORT)

    if(HAS_UBSAN_LINK_SUPPORT)
      message(STATUS "UndefinedBehaviorSanitizer is supported at both compile and link time.")
      set(SUPPORTS_UBSAN ON)
    else()
      message(WARNING "UndefinedBehaviorSanitizer is NOT supported at link time.")
      set(SUPPORTS_UBSAN OFF)
    endif()
  else()
    set(SUPPORTS_UBSAN OFF)
  endif()

  if((CMAKE_CXX_COMPILER_ID MATCHES ".*Clang.*" OR CMAKE_CXX_COMPILER_ID MATCHES ".*GNU.*") AND WIN32)
    set(SUPPORTS_ASAN OFF)
  else()
    if (NOT WIN32)
      message(STATUS "Sanity checking AddressSanitizer, it should be supported on this platform")
      set(TEST_PROGRAM "int main() { return 0; }")

      # Check if AddressSanitizer works at link time
      set(CMAKE_REQUIRED_FLAGS "-fsanitize=address")
      set(CMAKE_REQUIRED_LINK_OPTIONS "-fsanitize=address")
      check_cxx_source_compiles("${TEST_PROGRAM}" HAS_ASAN_LINK_SUPPORT)

      if(HAS_ASAN_LINK_SUPPORT)
        message(STATUS "AddressSanitizer is supported at both compile and link time.")
        set(SUPPORTS_ASAN ON)
      else()
        message(WARNING "AddressSanitizer is NOT supported at link time.")
        set(SUPPORTS_ASAN OFF)
      endif()
    else()
      set(SUPPORTS_ASAN ON)
    endif()
  endif()
endmacro()

macro(ParaCL_setup_options)
  option(ParaCL_ENABLE_HARDENING "Enable hardening" ON)
  option(ParaCL_ENABLE_COVERAGE "Enable coverage reporting" OFF)
  cmake_dependent_option(
    ParaCL_ENABLE_GLOBAL_HARDENING
    "Attempt to push hardening options to built dependencies"
    ON
    ParaCL_ENABLE_HARDENING
    OFF)

  ParaCL_supports_sanitizers()

  if(NOT PROJECT_IS_TOP_LEVEL OR ParaCL_PACKAGING_MAINTAINER_MODE)
    option(ParaCL_ENABLE_IPO "Enable IPO/LTO" OFF)
    option(ParaCL_WARNINGS_AS_ERRORS "Treat Warnings As Errors" OFF)
    option(ParaCL_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" OFF)
    option(ParaCL_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(ParaCL_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" OFF)
    option(ParaCL_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(ParaCL_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(ParaCL_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(ParaCL_ENABLE_CLANG_TIDY "Enable clang-tidy" OFF)
    option(ParaCL_ENABLE_INCLUDE_WHAT_YOU_USE "Enable include-what-you-use" OFF)
    option(ParaCL_ENABLE_CPPCHECK "Enable cpp-check analysis" OFF)
    option(ParaCL_ENABLE_PCH "Enable precompiled headers" OFF)
    option(ParaCL_ENABLE_CACHE "Enable ccache" OFF)
  else()
    option(ParaCL_ENABLE_IPO "Enable IPO/LTO" ON)
    option(ParaCL_WARNINGS_AS_ERRORS "Treat Warnings As Errors" ON)
    option(ParaCL_ENABLE_SANITIZER_ADDRESS "Enable address sanitizer" ${SUPPORTS_ASAN})
    option(ParaCL_ENABLE_SANITIZER_LEAK "Enable leak sanitizer" OFF)
    option(ParaCL_ENABLE_SANITIZER_UNDEFINED "Enable undefined sanitizer" ${SUPPORTS_UBSAN})
    option(ParaCL_ENABLE_SANITIZER_THREAD "Enable thread sanitizer" OFF)
    option(ParaCL_ENABLE_SANITIZER_MEMORY "Enable memory sanitizer" OFF)
    option(ParaCL_ENABLE_UNITY_BUILD "Enable unity builds" OFF)
    option(ParaCL_ENABLE_CLANG_TIDY "Enable clang-tidy" ON)
    option(ParaCL_ENABLE_INCLUDE_WHAT_YOU_USE "Enable include-what-you-use" OFF)
    option(ParaCL_ENABLE_CPPCHECK "Enable cpp-check analysis" ON)
    option(ParaCL_ENABLE_PCH "Enable precompiled headers" OFF)
    option(ParaCL_ENABLE_CACHE "Enable ccache" ON)
  endif()

  if(NOT PROJECT_IS_TOP_LEVEL)
    mark_as_advanced(
      ParaCL_ENABLE_IPO
      ParaCL_WARNINGS_AS_ERRORS
      ParaCL_ENABLE_SANITIZER_ADDRESS
      ParaCL_ENABLE_SANITIZER_LEAK
      ParaCL_ENABLE_SANITIZER_UNDEFINED
      ParaCL_ENABLE_SANITIZER_THREAD
      ParaCL_ENABLE_SANITIZER_MEMORY
      ParaCL_ENABLE_UNITY_BUILD
      ParaCL_ENABLE_CLANG_TIDY
      ParaCL_ENABLE_INCLUDE_WHAT_YOU_USE
      ParaCL_ENABLE_CPPCHECK
      ParaCL_ENABLE_COVERAGE
      ParaCL_ENABLE_PCH
      ParaCL_ENABLE_CACHE)
  endif()

  ParaCL_check_libfuzzer_support(LIBFUZZER_SUPPORTED)
  if(LIBFUZZER_SUPPORTED AND (ParaCL_ENABLE_SANITIZER_ADDRESS OR ParaCL_ENABLE_SANITIZER_THREAD OR ParaCL_ENABLE_SANITIZER_UNDEFINED))
    set(DEFAULT_FUZZER ON)
  else()
    set(DEFAULT_FUZZER OFF)
  endif()

  option(ParaCL_BUILD_FUZZ_TESTS "Enable fuzz testing executable" ${DEFAULT_FUZZER})

endmacro()

macro(ParaCL_global_options)
  if(ParaCL_ENABLE_IPO)
    include(cmake/InterproceduralOptimization.cmake)
    ParaCL_enable_ipo()
  endif()

  ParaCL_supports_sanitizers()

  if(ParaCL_ENABLE_HARDENING AND ParaCL_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR ParaCL_ENABLE_SANITIZER_UNDEFINED
       OR ParaCL_ENABLE_SANITIZER_ADDRESS
       OR ParaCL_ENABLE_SANITIZER_THREAD
       OR ParaCL_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    message("${ParaCL_ENABLE_HARDENING} ${ENABLE_UBSAN_MINIMAL_RUNTIME} ${ParaCL_ENABLE_SANITIZER_UNDEFINED}")
    ParaCL_enable_hardening(ParaCL_options ON ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()
endmacro()

macro(ParaCL_local_options)
  if(PROJECT_IS_TOP_LEVEL)
    include(cmake/StandardProjectSettings.cmake)
  endif()

  add_library(ParaCL_warnings INTERFACE)
  add_library(ParaCL_options INTERFACE)

  include(cmake/CompilerWarnings.cmake)
  ParaCL_set_project_warnings(
    ParaCL_warnings
    ${ParaCL_WARNINGS_AS_ERRORS}
    ""
    ""
    ""
    "")

  include(cmake/Linker.cmake)
  # Must configure each target with linker options, we're avoiding setting it globally for now

  if(NOT EMSCRIPTEN)
    include(cmake/Sanitizers.cmake)
    ParaCL_enable_sanitizers(
      ParaCL_options
      ${ParaCL_ENABLE_SANITIZER_ADDRESS}
      ${ParaCL_ENABLE_SANITIZER_LEAK}
      ${ParaCL_ENABLE_SANITIZER_UNDEFINED}
      ${ParaCL_ENABLE_SANITIZER_THREAD}
      ${ParaCL_ENABLE_SANITIZER_MEMORY})
  endif()

  set_target_properties(ParaCL_options PROPERTIES UNITY_BUILD ${ParaCL_ENABLE_UNITY_BUILD})

  if(ParaCL_ENABLE_PCH)
    target_precompile_headers(
      ParaCL_options
      INTERFACE
      <vector>
      <string>
      <utility>)
  endif()

  if(ParaCL_ENABLE_CACHE)
    include(cmake/Cache.cmake)
    ParaCL_enable_cache()
  endif()

  include(cmake/StaticAnalyzers.cmake)
  if(ParaCL_ENABLE_CLANG_TIDY)
    ParaCL_enable_clang_tidy(ParaCL_options ${ParaCL_WARNINGS_AS_ERRORS})
  endif()

  if(ParaCL_ENABLE_INCLUDE_WHAT_YOU_USE)
    ParaCL_enable_include_what_you_use()
  endif()

  if(ParaCL_ENABLE_CPPCHECK)
    ParaCL_enable_cppcheck(${ParaCL_WARNINGS_AS_ERRORS} "" # override cppcheck options
    )
  endif()

  if(ParaCL_ENABLE_COVERAGE)
    include(cmake/Tests.cmake)
    ParaCL_enable_coverage(ParaCL_options)
  endif()

  if(ParaCL_WARNINGS_AS_ERRORS)
    check_cxx_compiler_flag("-Wl,--fatal-warnings" LINKER_FATAL_WARNINGS)
    if(LINKER_FATAL_WARNINGS)
      # This is not working consistently, so disabling for now
      # target_link_options(ParaCL_options INTERFACE -Wl,--fatal-warnings)
    endif()
  endif()

  if(ParaCL_ENABLE_HARDENING AND NOT ParaCL_ENABLE_GLOBAL_HARDENING)
    include(cmake/Hardening.cmake)
    if(NOT SUPPORTS_UBSAN 
       OR ParaCL_ENABLE_SANITIZER_UNDEFINED
       OR ParaCL_ENABLE_SANITIZER_ADDRESS
       OR ParaCL_ENABLE_SANITIZER_THREAD
       OR ParaCL_ENABLE_SANITIZER_LEAK)
      set(ENABLE_UBSAN_MINIMAL_RUNTIME FALSE)
    else()
      set(ENABLE_UBSAN_MINIMAL_RUNTIME TRUE)
    endif()
    ParaCL_enable_hardening(ParaCL_options OFF ${ENABLE_UBSAN_MINIMAL_RUNTIME})
  endif()

endmacro()

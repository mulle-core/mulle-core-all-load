#
# Vendored constituent test suite for the amalgamated mulle-core-all-load
# library.
#
# The sources under test/<constituent>/... are snapshots of the constituent
# projects' behavioral tests. The amalgamation's own tests (test/10-first,
# test/20-cmake-subdir) live here as well. They compile against the
# amalgamated library (the `mulle-core-all-load` target) and are driven by
# cmake/RunConstituentTest.cmake, which follows the file conventions of
# `mulle-sde test` / `mulle-test`.
#
# Enable with -DBUILD_TESTING=ON (opt-in) and run `ctest`. The test tree is
# deliberately not flattened: goldens named `default.*` and `.skip.*` files
# apply per directory, and test basenames are not required to be unique.
#
# See test/README.md for the conventions and test/include.h for the shared
# umbrella header.
#

if( NOT BUILD_TESTING)
   return()
endif()

enable_testing()

set( MULLE_CORE_ALL_LOAD_TEST_ROOT "${CMAKE_CURRENT_SOURCE_DIR}")

# The tests use `#include "include.h"` (shared umbrella header). The library's
# own usage requirements put every constituent's private `include.h` on the
# include path, so the test root must win the lookup.
include_directories( BEFORE "${MULLE_CORE_ALL_LOAD_TEST_ROOT}")

# libraries the constituent tests may need in addition to mulle-core-all-load
if( NOT WIN32)
   find_package( Threads)
   set( MULLE_CORE_ALL_LOAD_TEST_LIBRARIES Threads::Threads ${CMAKE_DL_LIBS} m)
   if( CMAKE_SYSTEM_NAME STREQUAL "Linux")
      list( APPEND MULLE_CORE_ALL_LOAD_TEST_LIBRARIES rt)
   endif()
else()
   set( MULLE_CORE_ALL_LOAD_TEST_LIBRARIES)
endif()

# mulle-core-all-load is a static library whose own dependencies are not part
# of its link interface, so a consumer links them as well. The variables below
# are filled in by the project's Dependencies.cmake and hold absolute paths.
list( APPEND MULLE_CORE_ALL_LOAD_TEST_LIBRARIES
   ${DEPENDENCY_LIBRARIES}
   ${DEPENDENCY_FRAMEWORKS}
   ${OPTIONAL_DEPENDENCY_LIBRARIES}
   ${OPTIONAL_DEPENDENCY_FRAMEWORKS}
   ${OS_SPECIFIC_LIBRARIES}
   ${OS_SPECIFIC_FRAMEWORKS} )

set( MULLE_CORE_ALL_LOAD_TEST_PLATFORM "${CMAKE_SYSTEM_NAME}")
string( TOLOWER "${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}" MULLE_CORE_ALL_LOAD_TEST_PLATFORM)
set( MULLE_CORE_ALL_LOAD_TEST_ARCH "${CMAKE_SYSTEM_PROCESSOR}")

# pick <dir>/<base>.<platform> if it exists, else <dir>/<base>
function( mulle_core_all_load_resolve_variant out dir base)
   if( EXISTS "${dir}/${base}.${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}")
      set( ${out} "${dir}/${base}.${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}" PARENT_SCOPE)
   elseif( EXISTS "${dir}/${base}")
      set( ${out} "${dir}/${base}" PARENT_SCOPE)
   else()
      set( ${out} "" PARENT_SCOPE)
   endif()
endfunction()

file( GLOB_RECURSE MULLE_CORE_ALL_LOAD_TEST_SOURCES
      RELATIVE "${MULLE_CORE_ALL_LOAD_TEST_ROOT}"
      CONFIGURE_DEPENDS
      "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/*.c")

list( SORT MULLE_CORE_ALL_LOAD_TEST_SOURCES)

foreach( TEST_SOURCE ${MULLE_CORE_ALL_LOAD_TEST_SOURCES})
   get_filename_component( TEST_DIR "${TEST_SOURCE}" DIRECTORY)
   get_filename_component( TEST_NAME "${TEST_SOURCE}" NAME_WE)

   # A subdirectory with its own CMakeLists.txt is a CMake-driven test, not a
   # single-source test. Those are registered separately below.
   if( EXISTS "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_DIR}/CMakeLists.txt")
      continue()
   endif()

   # skip the whole directory / single test, mirroring mulle-test
   set( TEST_SKIPPED FALSE)
   foreach( _skip
            "no-mulle-test"
            "no-mulle-test.${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}"
            "${TEST_NAME}.skip"
            "${TEST_NAME}.skip.${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}"
            "${TEST_NAME}.skip.${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}.${MULLE_CORE_ALL_LOAD_TEST_ARCH}")
      if( EXISTS "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_DIR}/${_skip}")
         set( TEST_SKIPPED TRUE)
      endif()
   endforeach()
   if( TEST_SKIPPED)
      message( STATUS "Skipping test ${TEST_SOURCE} (platform ${MULLE_CORE_ALL_LOAD_TEST_PLATFORM})")
      continue()
   endif()

   # compile-failure tests (mulle-test `.ccdiag`) are not runnable executables;
   # the driver does not implement compiler-diagnostic matching yet
   if( EXISTS "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_DIR}/${TEST_NAME}.ccdiag")
      message( STATUS "Skipping compile-failure test ${TEST_SOURCE}")
      continue()
   endif()

   string( MAKE_C_IDENTIFIER "test_${TEST_SOURCE}" TEST_TARGET)

   add_executable( "${TEST_TARGET}" "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_SOURCE}")
   target_link_libraries( "${TEST_TARGET}" PRIVATE
      mulle-core-all-load ${MULLE_CORE_ALL_LOAD_TEST_LIBRARIES})
   set_target_properties( "${TEST_TARGET}" PROPERTIES
      RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/bin"
      C_STANDARD 11
      C_STANDARD_REQUIRED ON)

   # mulle-test links tests with the executable's symbols in the dynamic
   # symbol table, so tests may use dlsym( RTLD_DEFAULT, ...).
   if( WIN32)
      target_link_options( "${TEST_TARGET}" PRIVATE "-Wl,--export-all-symbols")
   elseif( NOT APPLE)
      target_link_options( "${TEST_TARGET}" PRIVATE "-Wl,--export-dynamic")
   endif()

   add_test( NAME "${TEST_SOURCE}"
      COMMAND "${CMAKE_COMMAND}"
         "-DTEST_SOURCE=${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_SOURCE}"
         "-DTEST_BINARY=$<TARGET_FILE:${TEST_TARGET}>"
         "-DTEST_SOURCE_DIR=${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_DIR}"
         "-DTEST_OUTPUT_DIR=${CMAKE_CURRENT_BINARY_DIR}/output"
         "-DTEST_PLATFORM=${MULLE_CORE_ALL_LOAD_TEST_PLATFORM}"
         "-DTEST_ARCH=${MULLE_CORE_ALL_LOAD_TEST_ARCH}"
         "-DTEST_CONFIG=$<CONFIG>"
         -P "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/cmake/RunConstituentTest.cmake")

   set_tests_properties( "${TEST_SOURCE}" PROPERTIES
      TIMEOUT 120
      WORKING_DIRECTORY "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/${TEST_DIR}")
endforeach()

#
# CMake-driven tests: a few tests ship their own CMake project instead of a
# single source file. They are configured, built and run by
# cmake/RunCMakeDrivenTest.cmake.
#
get_filename_component( MULLE_CORE_ALL_LOAD_ROOT "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/.." ABSOLUTE)

# include flags for the nested build: the amalgamated sources and the
# dependency headers (which the main target gets through its usage
# requirements, but a separate CMake invocation does not)
set( MULLE_CORE_ALL_LOAD_DRIVEN_CFLAGS
   "-I${MULLE_CORE_ALL_LOAD_ROOT}/src"
   "-I${MULLE_CORE_ALL_LOAD_TEST_ROOT}")
foreach( _inc ${CMAKE_INCLUDE_PATH})
   list( APPEND MULLE_CORE_ALL_LOAD_DRIVEN_CFLAGS "-I${_inc}")
endforeach()
string( REPLACE ";" " " MULLE_CORE_ALL_LOAD_DRIVEN_CFLAGS "${MULLE_CORE_ALL_LOAD_DRIVEN_CFLAGS}")

# libraries for a nested build: the amalgamated archive plus its dependencies.
# No imported targets (Threads::Threads) here: they do not exist in the nested
# CMake project. The dependencies are absolute paths, and the C library names
# are plain linker flags.
set( MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARIES
   "$<TARGET_FILE:mulle-core-all-load>"
   ${DEPENDENCY_LIBRARIES}
   ${OPTIONAL_DEPENDENCY_LIBRARIES}
   ${OS_SPECIFIC_LIBRARIES} )
if( NOT WIN32)
   list( APPEND MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARIES ${CMAKE_DL_LIBS} m)
   if( CMAKE_SYSTEM_NAME STREQUAL "Linux")
      list( APPEND MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARIES rt)
   endif()
endif()

# Values passed to the driven test on the ctest command line are space
# separated: a CMake list would be split into separate ctest arguments. The
# driver separates them again.
string( REPLACE ";" " " MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARIES
        "${MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARIES}")
string( REPLACE ";" " " MULLE_CORE_ALL_LOAD_DRIVEN_INCLUDE_PATH
        "${CMAKE_INCLUDE_PATH}")
string( REPLACE ";" " " MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARY_PATH
        "${CMAKE_LIBRARY_PATH}")

function( mulle_core_all_load_add_driven_test name source_dir binary
          stdout_base environment_base stderr_base)
   string( MAKE_C_IDENTIFIER "${name}" _ident)
   set( _build "${CMAKE_CURRENT_BINARY_DIR}/cmake-driven/${_ident}")

   set( _stdout "")
   set( _environment "")
   set( _stderr "")
   if( stdout_base)
      mulle_core_all_load_resolve_variant( _stdout "${source_dir}" "${stdout_base}")
   endif()
   if( environment_base)
      mulle_core_all_load_resolve_variant( _environment "${source_dir}" "${environment_base}")
   endif()
   if( stderr_base)
      mulle_core_all_load_resolve_variant( _stderr "${source_dir}" "${stderr_base}")
   endif()

   set( _args
      "-DSUBTEST_NAME=${name}"
      "-DSUBTEST_SOURCE_DIR=${source_dir}"
      "-DSUBTEST_BUILD_DIR=${_build}"
      "-DSUBTEST_BINARY=${binary}"
      "-DSUBTEST_OUTPUT_DIR=${CMAKE_CURRENT_BINARY_DIR}/output"
      "-DSUBTEST_CONFIG=$<CONFIG>"
      "-DSUBTEST_LIBRARIES=${MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARIES}"
      "-DSUBTEST_CFLAGS=${MULLE_CORE_ALL_LOAD_DRIVEN_CFLAGS}"
      "-DSUBTEST_INCLUDE_PATH=${MULLE_CORE_ALL_LOAD_DRIVEN_INCLUDE_PATH}"
      "-DSUBTEST_LIBRARY_PATH=${MULLE_CORE_ALL_LOAD_DRIVEN_LIBRARY_PATH}")

   if( _stdout)
      list( APPEND _args "-DSUBTEST_EXPECTED_STDOUT=${_stdout}")
   endif()
   if( _environment)
      list( APPEND _args "-DSUBTEST_ENVIRONMENT=${_environment}")
   endif()
   if( _stderr)
      list( APPEND _args "-DSUBTEST_EXPECTED_STDERR=${_stderr}")
   endif()

   add_test( NAME "${name}"
      COMMAND "${CMAKE_COMMAND}" ${_args}
         -P "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/cmake/RunCMakeDrivenTest.cmake")

   set_tests_properties( "${name}" PROPERTIES
      TIMEOUT 300
      LABELS "cmake-driven")
endfunction()

# mulle-atinit/20-dynamic: shared library load-order test. The executable is
# named `dynamic.exe` on POSIX too (the CMake project only strips the suffix
# on Windows, where CMake would not add a second one).
if( EXISTS "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/mulle-atinit/20-dynamic/CMakeLists.txt")
   mulle_core_all_load_add_driven_test(
      "mulle-atinit/20-dynamic"
      "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/mulle-atinit/20-dynamic"
      "dynamic.exe"
      "20-dynamic.stdout"
      "dynamic.environment"
      "")
endif()

# external consumer using add_subdirectory, verifying the force-link interface
if( EXISTS "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/20-cmake-subdir/CMakeLists.txt")
   mulle_core_all_load_add_driven_test(
      "20-cmake-subdir"
      "${MULLE_CORE_ALL_LOAD_TEST_ROOT}/20-cmake-subdir"
      "cmake-subdir.exe"
      "default.stdout"
      ""
      "")
endif()

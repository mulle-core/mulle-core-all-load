# Configure, build and run a CMake-driven constituent test.
#
# A couple of constituent tests are not single-source programs; they ship their
# own CMake project (a shared-library load-order test, an external-consumer
# package test). This script drives such a project: it configures it in a
# scratch build directory, builds it, runs the resulting executable and
# compares stdout, following the same conventions as RunConstituentTest.cmake.
#
# Required:
#   SUBTEST_NAME             identifier, also used for message text
#   SUBTEST_SOURCE_DIR       the test project's source directory
#   SUBTEST_BUILD_DIR        scratch build directory
#   SUBTEST_BINARY           executable name, relative to the build directory
#   SUBTEST_OUTPUT_DIR       where actual output is stored
# Optional:
#   SUBTEST_LIBRARIES        semicolon list passed on as -DTEST_LIBRARIES
#   SUBTEST_CFLAGS           extra compiler flags (for example -I...)
#   SUBTEST_INCLUDE_PATH     passed on as -DCMAKE_INCLUDE_PATH (semicolon list)
#   SUBTEST_LIBRARY_PATH     passed on as -DCMAKE_LIBRARY_PATH (semicolon list)
#   SUBTEST_EXPECTED_STDOUT  golden stdout file
#   SUBTEST_EXPECTED_STDERR  golden stderr file (whitespace-insensitive)
#   SUBTEST_ENVIRONMENT      environment file (export KEY=VALUE / KEY=VALUE)
#   SUBTEST_CONFIG           build configuration (default Debug)

foreach( _required SUBTEST_NAME SUBTEST_SOURCE_DIR SUBTEST_BUILD_DIR
                   SUBTEST_BINARY SUBTEST_OUTPUT_DIR)
   if( NOT DEFINED ${_required})
      message( FATAL_ERROR "RunCMakeDrivenTest: ${_required} must be defined")
   endif()
endforeach()

if( NOT DEFINED SUBTEST_CONFIG OR "${SUBTEST_CONFIG}" STREQUAL "")
   set( SUBTEST_CONFIG "Debug")
endif()

string( MAKE_C_IDENTIFIER "${SUBTEST_NAME}" _subtest_ident)

file( REMOVE_RECURSE "${SUBTEST_BUILD_DIR}")
file( MAKE_DIRECTORY "${SUBTEST_BUILD_DIR}")
file( MAKE_DIRECTORY "${SUBTEST_OUTPUT_DIR}")

set( _configure_args
   -S "${SUBTEST_SOURCE_DIR}"
   -B "${SUBTEST_BUILD_DIR}"
   "-DCMAKE_BUILD_TYPE=${SUBTEST_CONFIG}"
   "-DCMAKE_C_FLAGS=${SUBTEST_CFLAGS}")
# The values below arrive space separated (they were joined on the ctest
# command line) and become CMake lists again. Semicolons must then be escaped
# so that they survive as a single argument through the list expansion of
# ${_configure_args} below.
if( DEFINED SUBTEST_LIBRARIES AND NOT "${SUBTEST_LIBRARIES}" STREQUAL "")
   separate_arguments( _libs_list UNIX_COMMAND "${SUBTEST_LIBRARIES}")
   string( REPLACE ";" "\\;" _libs "${_libs_list}")
   list( APPEND _configure_args "-DTEST_LIBRARIES=${_libs}")
endif()
if( DEFINED SUBTEST_INCLUDE_PATH AND NOT "${SUBTEST_INCLUDE_PATH}" STREQUAL "")
   separate_arguments( _inc_list UNIX_COMMAND "${SUBTEST_INCLUDE_PATH}")
   string( REPLACE ";" "\\;" _incs "${_inc_list}")
   list( APPEND _configure_args "-DCMAKE_INCLUDE_PATH=${_incs}")
endif()
if( DEFINED SUBTEST_LIBRARY_PATH AND NOT "${SUBTEST_LIBRARY_PATH}" STREQUAL "")
   separate_arguments( _libpath_list UNIX_COMMAND "${SUBTEST_LIBRARY_PATH}")
   string( REPLACE ";" "\\;" _libs_path "${_libpath_list}")
   list( APPEND _configure_args "-DCMAKE_LIBRARY_PATH=${_libs_path}")
endif()

execute_process(
   COMMAND "${CMAKE_COMMAND}" ${_configure_args}
   RESULT_VARIABLE _rc
   OUTPUT_VARIABLE _out
   ERROR_VARIABLE _err )
if( NOT "${_rc}" STREQUAL "0")
   message( "configure stdout:\n${_out}")
   message( "configure stderr:\n${_err}")
   message( FATAL_ERROR "${SUBTEST_NAME}: configure failed (${_rc})")
endif()

execute_process(
   COMMAND "${CMAKE_COMMAND}" --build "${SUBTEST_BUILD_DIR}" --config "${SUBTEST_CONFIG}"
   RESULT_VARIABLE _rc
   OUTPUT_VARIABLE _out
   ERROR_VARIABLE _err )
if( NOT "${_rc}" STREQUAL "0")
   message( "build stdout:\n${_out}")
   message( "build stderr:\n${_err}")
   message( FATAL_ERROR "${SUBTEST_NAME}: build failed (${_rc})")
endif()

# environment
if( DEFINED SUBTEST_ENVIRONMENT AND EXISTS "${SUBTEST_ENVIRONMENT}")
   file( STRINGS "${SUBTEST_ENVIRONMENT}" _env_lines)
   foreach( _line ${_env_lines})
      if( "${_line}" MATCHES "^[ \t]*(export[ \t]+)?([A-Za-z_][A-Za-z0-9_]*)[ \t]*=[ \t]*(.*)$")
         set( _key "${CMAKE_MATCH_2}")
         set( _value "${CMAKE_MATCH_3}")
         string( REGEX REPLACE "^\"(.*)\"$" "\\1" _value "${_value}")
         string( REGEX REPLACE "^'(.*)'$" "\\1" _value "${_value}")
         set( ENV{${_key}} "${_value}")
      endif()
   endforeach()
endif()

set( _binary "${SUBTEST_BUILD_DIR}/${SUBTEST_BINARY}")
if( NOT EXISTS "${_binary}")
   message( FATAL_ERROR "${SUBTEST_NAME}: expected executable \"${_binary}\" was not built")
endif()

set( _actual_stdout "${SUBTEST_OUTPUT_DIR}/${_subtest_ident}.actual.stdout")
set( _actual_stderr "${SUBTEST_OUTPUT_DIR}/${_subtest_ident}.actual.stderr")

execute_process(
   COMMAND "${_binary}"
   WORKING_DIRECTORY "${SUBTEST_BUILD_DIR}"
   OUTPUT_FILE "${_actual_stdout}"
   ERROR_FILE "${_actual_stderr}"
   RESULT_VARIABLE _rc
   TIMEOUT 120 )

if( NOT "${_rc}" STREQUAL "0")
   file( READ "${_actual_stdout}" _o)
   file( READ "${_actual_stderr}" _e)
   message( "stdout:\n${_o}")
   message( "stderr:\n${_e}")
   message( FATAL_ERROR "${SUBTEST_NAME} failed (exit ${_rc})")
endif()

if( DEFINED SUBTEST_EXPECTED_STDOUT AND EXISTS "${SUBTEST_EXPECTED_STDOUT}")
   file( READ "${SUBTEST_EXPECTED_STDOUT}" _expected_stdout)
   file( READ "${_actual_stdout}" _actual_stdout_text)
   if( NOT "${_actual_stdout_text}" STREQUAL "${_expected_stdout}")
      string( REGEX REPLACE "[ \t\r\n]+" "" _a "${_actual_stdout_text}")
      string( REGEX REPLACE "[ \t\r\n]+" "" _e "${_expected_stdout}")
      if( "${_a}" STREQUAL "${_e}")
         message( "WARNING: ${SUBTEST_NAME} stdout differs only in whitespace")
      else()
         message( "actual stdout:\n${_actual_stdout_text}")
         message( "expected stdout (${SUBTEST_EXPECTED_STDOUT}):\n${_expected_stdout}")
         message( FATAL_ERROR "${SUBTEST_NAME} produced different stdout")
      endif()
   endif()
endif()

if( DEFINED SUBTEST_EXPECTED_STDERR AND EXISTS "${SUBTEST_EXPECTED_STDERR}")
   file( READ "${SUBTEST_EXPECTED_STDERR}" _expected_stderr)
   file( READ "${_actual_stderr}" _actual_stderr_text)
   string( REGEX REPLACE "[ \t\r\n]+" "" _a "${_actual_stderr_text}")
   string( REGEX REPLACE "[ \t\r\n]+" "" _e "${_expected_stderr}")
   if( NOT "${_a}" STREQUAL "${_e}")
      message( "actual stderr:\n${_actual_stderr_text}")
      message( "expected stderr (${SUBTEST_EXPECTED_STDERR}):\n${_expected_stderr}")
      message( FATAL_ERROR "${SUBTEST_NAME} produced different stderr")
   endif()
endif()

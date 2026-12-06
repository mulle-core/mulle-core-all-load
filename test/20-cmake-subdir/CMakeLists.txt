cmake_minimum_required(VERSION 3.24)
project(test_external_consumer)

# Simulate an external consumer using add_subdirectory, like a git submodule
# consumer would. mulle-core-all-load is added as its own subdirectory and must
# export its force-link interface.
#
# This used to add a mulle-core checkout (from the mulle-sde sourcetree stash)
# before mulle-core-all-load, but mulle-core-all-load does not depend on
# mulle-core; it is tested on its own. Building the consumer therefore only
# needs mulle-core-all-load's own dependencies (mulle-allocator, mulle-thread,
# mulle-dlfcn), which the test driver passes via CMAKE_C_FLAGS and
# CMAKE_LIBRARY_PATH/CMAKE_INCLUDE_PATH.
add_subdirectory( ../.. mulle-core-all-load_build)

if(NOT TARGET mulle-core-all-load)
    message(FATAL_ERROR "Target mulle-core-all-load not found after add_subdirectory")
endif()
if(NOT TARGET mulle-core-all-load-force)
    message(FATAL_ERROR "Force-link wrapper mulle-core-all-load-force not found")
endif()

get_target_property(INTERFACE_LIBS mulle-core-all-load INTERFACE_LINK_LIBRARIES)
if(NOT INTERFACE_LIBS MATCHES "mulle-core-all-load-force")
    message(FATAL_ERROR "mulle-core-all-load does not reference its force-link wrapper: ${INTERFACE_LIBS}")
endif()

get_target_property(FORCE_LIBS mulle-core-all-load-force INTERFACE_LINK_LIBRARIES)
if(NOT FORCE_LIBS MATCHES "LINK_LIBRARY:WHOLE_ARCHIVE")
    message(FATAL_ERROR "Force-link wrapper does not whole-archive the library: ${FORCE_LIBS}")
endif()

message(STATUS "Force-link flags: ${FORCE_LIBS}")
file(WRITE "${CMAKE_BINARY_DIR}/force_link_detected.txt" "SUCCESS: ${FORCE_LIBS}")

# Create a simple test executable
add_executable(test_consumer test_consumer.c)
target_link_libraries(test_consumer mulle-core-all-load)

# Copy executable to expected location for mulle-test
add_custom_command(TARGET test_consumer POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy $<TARGET_FILE:test_consumer> ${CMAKE_BINARY_DIR}/cmake-subdir.exe
)

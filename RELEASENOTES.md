## 0.10.0





* Skip dependency resolution unless `LINK_PHASE` is set, so a parallel
  multi-phase craft no longer aborts with `"MULLE__FOO__LIBRARY` was not found"
  before dependency libraries have been linked
* Clear `LIBRARY_COMPILE_TARGET` and `LIBRARY_LINK_TARGET` for header-only
  (INTERFACE) libraries, preventing `target_*()` personalization from failing
  with `target "" is not built by this project` and stopping a previous
  library's targets from leaking in




feature: embed libbacktrace and add Windows DbgHelp backend

* libbacktrace is now vendored and compiled in, removing the external mulle-core/libbacktrace dependency; all of its symbols are prefixed with ``mulle_`` so an embedded copy cannot collide with another libbacktrace in the same process
* new DbgHelp stacktrace backend for MSVC and clang-cl (no MinGW), exposed as ``MULLE_STRACKTRACE_BACKEND_DBGHELP`` (3)
* backend is now auto-selected: libbacktrace for GCC/Clang, dbghelp for MSVC/clang-cl, execinfo on ``<execinfo.h>`` (with an Android API >= 33 check) when ``MULLE_STACKTRACE_NO_LIBBACKTRACE`` is defined, else none; ``HAVE_LIB_LIBBACKTRACE`` is no longer required
* trimmed stacktrace format now actually strips the address prefix and drops runtime startup frames `(`__libc_start`,` ``__clone`,` ``start_thread`,` ``_start`,` ``_dyld_start`)`
* libbacktrace state creation is now race-safe (atomic compare-and-swap, loser state intentionally leaked), and repeated errors are reported only once instead of interleaving with the trace
* ``mulle_stacktrace_count_frames`` now counts raw frames via ``backtrace_simple`` without symbolization or filtering


## 0.9.0































* Correct amalgamation documentation to describe sources as copied via clib instead of hardlinked






feature: propagate force-linking to `add_subdirectory` and `find_package` consumers

* mulle-core-all-load now carries its force-link requirement through an INTERFACE wrapper target, so a plain `target_link_libraries(...` mulle-core-all-load) whole-archives the library for both subproject and installed consumers
* new `MULLE_LIBRARY_FORCE_LINK` option (default ON) lets a consumer opt out of force-linking the library into every binary
* new `MULLE_TRANSITIVE_LINKER_FLAGS` switch replaces the previous inline force-link flags and falls back to `MULLE_TRANSITIVE_LINK_LIBRARIES` for existing consumers
* fix Windows DLL builds: amalgamated sub-project symbols are now compiled as dllexport instead of dllimport, eliminating undefined `__declspec(dllimport)` link failures and missing exports in the import library
* the mulle-stacktrace libbacktrace backend is disabled under whole-archive when libbacktrace is not an exportable target, preventing undefined `backtrace_*` symbols; override with `MULLE_STACKTRACE_USE_LIBBACKTRACE`



* reorganize mulle-core-all-load for improved direct header inclusion with -isystem mulle-core-all-load/src


### 0.8.2






* `_GNU_SOURCE` now defined before any system header is included in the execinfo backend, ensuring glibc-specific APIs are always exposed regardless of include order







* API documentation TOC now installed to canonical share path for mulle-sde api
* README links to API documentation summary

### 0.8.1

Various small improvements

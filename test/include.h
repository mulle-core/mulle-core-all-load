#ifndef mulle__core__all__load_test_include_h__
#define mulle__core__all__load_test_include_h__

//
// Shared umbrella header for the amalgamation's tests.
//
// `mulle-sde test craft` generates a per-test-project include.h that pulls in
// every available dependency header. Here the tests are built directly against
// the amalgamated envelope, which re-exports mulle-atinit, mulle-atexit,
// mulle-stacktrace and (transitively) mulle-thread and mulle-dlfcn.
//
// The amalgamation deliberately does not depend on the full mulle-core (it is
// the small force-link initialization library), so the tests use stdio rather
// than mulle_printf/mulle_fprintf.
//
#include <mulle-core-all-load/mulle-core-all-load.h>

#endif /* mulle__core__all__load_test_include_h__ */

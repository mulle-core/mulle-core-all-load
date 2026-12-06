# Vendored constituent tests

This directory carries the behavioral tests of the amalgamated constituent
projects so that a plain CMake checkout can exercise the combined library with
`ctest`, without requiring mulle-sde.

## Layout

```
test/<constituent>/<...>/<name>.c
```

The tree is **not** flattened. `default.*` support files and `.skip.*` markers
apply to everything in the directory they live in, and test basenames are only
unique within a directory.

The files are snapshots. The canonical source for every test is the owning
constituent project; fix a test there and re-vendor it here. The amalgamation's
own tests (`10-first`, `20-cmake-subdir`) live in this repository and are not
vendored.

## Re-vendoring

`test/amalgamate-tests.sh` copies the test trees of the amalgamated
constituents (`mulle-atinit`, `mulle-atexit`). Provenance is tracked by the
meta-repo commit and tags, not by a `VENDORED` manifest. The constituent
repositories are siblings of this repository (the usual mulle-core meta-repo
layout):

```sh
test/amalgamate-tests.sh
test/amalgamate-tests.sh /path/to/mulle-core
MULLE_CORE_ALL_LOAD_CONSTITUENT_ROOTS=/a:/b test/amalgamate-tests.sh
test/amalgamate-tests.sh --dry-run
```

By default it searches `<this repo>/../..`. It aborts before deleting anything
if a constituent repository cannot be found (pass `--allow-missing` to skip
those). `mulle-stacktrace` is amalgamated but ships no tests.

## Running

The suite is off by default, so that building the amalgamation as a mulle-sde
dependency does not build it. Opt in explicitly, and never as an
`add_subdirectory()` subproject (the tests are then not registered):

```sh
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
```

Each `.c` file becomes one CTest test, named by its path relative to `test/`.
Tests are compiled and linked against the `mulle-core-all-load` target, plus
its dependencies (`mulle-allocator`, `mulle-thread`, `mulle-dlfcn`) and `m`,
`pthread`, `dl` and `rt` where needed.

Every test runs in a private copy of its directory under the build tree, so
tests that create, chmod or delete files next to themselves do not mutate the
vendored snapshot.

## CMake-driven tests

Two tests are not single-source programs; they ship their own CMake project.
They are configured, built and run by `cmake/RunCMakeDrivenTest.cmake`, which
uses the same golden-file conventions:

- `mulle-atinit/20-dynamic` — builds three shared libraries `x`, `y`, `z` and
  an executable, then checks the `mulle_atinit` load order. Its executable is
  `dynamic.exe` on every platform.
- `20-cmake-subdir` — simulates an external consumer that pulls
  mulle-core-all-load in with `add_subdirectory()`, and checks that the
  force-link wrapper is exported and whole-archives the library.

## Support files

This mirrors the `mulle-test` conventions that `mulle-sde test` uses. See
`cmake/RunConstituentTest.cmake` for the exact behaviour.

| File | Meaning |
|------|---------|
| `<name>.stdout` | expected standard output |
| `<name>.stderr` | expected standard error, whitespace-insensitive |
| `<name>.errors` | each line is a pattern that must appear on stderr; its presence means a non-zero exit is expected |
| `<name>.stdin` | fed to the test's standard input |
| `<name>.args` | arguments, one per line (`#` comments allowed) |
| `<name>.environment` | `export KEY=VALUE` / `KEY=VALUE` lines |
| `<name>.cat` | script that massages the actual output before comparing |
| `<name>.diff` | script that compares expected and actual itself |
| `<name>.skip` / `.skip.<platform>` / `.skip.<platform>.<arch>` | do not register the test |
| `no-mulle-test[.<platform>]` | do not register any test in the directory |

`<name>` may be replaced by `default` to share a support file with the whole
directory. Platform (`linux`, `darwin`, `windows`) and architecture variants
are preferred when present, e.g. `<name>.stdout.darwin`.

Whitespace-only differences in stdout are reported as a warning but do not fail
the test; this matches `mulle-test`'s default
(`MULLE_TEST_WHITESPACE_DIFFERENCES=warn`).

## Not vendored

- **mulle-testallocator dependency.** Tests that include
  `<mulle-testallocator/mulle-testallocator.h>` are skipped; mulle-testallocator
  is deliberately not part of the amalgamation.
- **Compile-failure tests.** A test with a `<name>.ccdiag` companion is meant
  to fail compilation; the driver does not implement compiler-diagnostic
  matching, so those are skipped at configure time.
- **mulle-core.** The amalgamation is the small force-link initialization
  library and does not depend on the full mulle-core, so the amalgamation's own
  smoke tests use stdio instead of `mulle_printf`/`mulle_fprintf`.

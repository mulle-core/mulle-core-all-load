#!/usr/bin/env bash
#
# Re-vendor the constituent test snapshots under test/<constituent>/... .
#
# The canonical source for every test is the owning constituent project. This
# script copies those test trees into this amalgamation so that a plain CMake
# checkout can run them with `ctest`. See test/README.md.
#
# The amalgamation's own tests (test/10-first, test/20-cmake-subdir) are not
# touched: they live in this repository, not in a constituent.
#
# Constituent repositories are searched across one or more roots (the usual
# mulle-core meta-repo layout, where the constituents are siblings of this
# repository). Override with MULLE_CORE_ALL_LOAD_CONSTITUENT_ROOTS, a colon
# separated list, or with the first positional argument.
#
# Usage:
#   test/amalgamate-tests.sh [root[:root...]] [--dry-run] [--allow-missing]
#
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dest_root="${script_dir}"
default_roots="$(cd "${script_dir}/../.." && pwd)"
src_roots="${MULLE_CORE_ALL_LOAD_CONSTITUENT_ROOTS:-${default_roots}}"

dry_run='NO'
allow_missing='NO'

while [ $# -ne 0 ]; do
   case "$1" in
      -h|--help)
         sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
         exit 0
         ;;
      --dry-run)
         dry_run='YES'
         ;;
      --allow-missing)
         allow_missing='YES'
         ;;
      -*)
         echo "amalgamate-tests: unknown option \"$1\"" >&2
         exit 1
         ;;
      *)
         src_roots="$1"
         ;;
   esac
   shift
done

# every amalgamated constituent with a test tree, except mulle-core-all-load
# itself. mulle-stacktrace is amalgamated but ships no tests.
CONSTITUENTS=(
   mulle-atinit
   mulle-atexit
)

# directories inside a test tree that are not test content: mulle-sde project
# state, craft artifacts, editor/VCS noise or build output. The vendored tests
# run with plain `ctest`, so none of the mulle-sde state (.mulle) is needed.
SKIP_DIRS=( '.git' '.mulle' '.mulle-test' '.idea' '.claude' 'research' 'build'
            'kitchen' 'stash' 'deps' 'CMakeFiles' 'node_modules' '__pycache__' )

# A `dependency` directory is only skipped when it holds mulle-sde craft state
# (a `.state` file or a `Debug`/`Release` build tree), not when a test suite
# happens to have a subdirectory literally named "dependency".
is_craft_dependency_dir()
{
   local dir="$1"
   [ -e "${dir}/.state" ] || [ -d "${dir}/Debug" ] || [ -d "${dir}/Release" ]
}

# individual tests that cannot be vendored as-is, relative to the constituent
# test root. Keep the reason with the entry.
SKIP_TESTS=(
)

# artifacts produced by mulle-test / mulle-sde craft, plus editor and VCS noise
skipped_basename()
{
   case "$1" in
      *.exe|*.o|*.obj|*.a|*.lib|*.so|*.dylib|*.dSYM|*.pdb) return 0 ;;
      *.tmp.*|*.test.*|*.actual.hex|*.expect.hex|*.new) return 0 ;;
      *.html|README*|*.md|.gdb_history|.DS_Store) return 0 ;;
      *.sublime-project|*.sublime-workspace) return 0 ;;
      coverage.json|.gcovr-options|.ackrc|.gitattributes|.gitignore) return 0 ;;
      perf.data|perf.data.old) return 0 ;;
      .mulle-make-build-dir) return 0 ;;
   esac
   return 1
}

skipped_path()
{
   local rel="$1"
   local base="${2:-}"
   local seg
   local prefix=""
   local IFS='/'
   for seg in ${rel}; do
      for skip in "${SKIP_DIRS[@]}"; do
         [ "${seg}" = "${skip}" ] && return 0
      done
      if [ "${seg}" = "dependency" ] && [ -n "${base}" ]; then
         if is_craft_dependency_dir "${base}/${prefix}dependency"; then
            return 0
         fi
      fi
      prefix="${prefix}${seg}/"
   done
   return 1
}

find_repo()
{
   local name="$1"
   local root
   local IFS=':'
   for root in ${src_roots}; do
      if [ -d "${root}/${name}/test" ]; then
         printf '%s' "${root}/${name}"
         return 0
      fi
   done
   return 1
}

missing=()
repo_of=()
for name in "${CONSTITUENTS[@]}"; do
   if repo="$(find_repo "${name}")"; then
      repo_of+=("${repo}")
   else
      repo_of+=("")
      missing+=("${name}")
   fi
done

if [ "${#missing[@]}" -ne 0 ]; then
   if [ "${allow_missing}" = 'YES' ]; then
      echo "amalgamate-tests: skipping ${#missing[@]} missing constituent(s): ${missing[*]}"
   else
      echo "amalgamate-tests: cannot find test tree for: ${missing[*]}" >&2
      echo "amalgamate-tests: searched roots: ${src_roots//:/ }" >&2
      echo "amalgamate-tests: use --allow-missing to skip them" >&2
      exit 1
   fi
fi

for i in "${!CONSTITUENTS[@]}"; do
   name="${CONSTITUENTS[$i]}"
   repo="${repo_of[$i]}"
   [ -n "${repo}" ] || continue
   src="${repo}/test"
   dst="${dest_root}/${name}"

   if [ "${dry_run}" = 'YES' ]; then
      count=$(find "${src}" -name '*.c' -not -path '*/.git/*' -not -path '*/research/*' | wc -l)
      echo "amalgamate-tests: would vendor ${name} (${count} test sources)"
      continue
   fi

   declare -A skip_test=()
   declare -A skip_extra=()
   for extra in "${SKIP_TESTS[@]}"; do
      [ "${extra%%/*}" = "${name}" ] || continue
      rel_extra="${extra#*/}"
      stem="${rel_extra##*/}"; stem="${stem%%.*}"
      skip_extra["${rel_extra%/*}/${stem}"]=1
   done

   rm -rf "${dst}"
   mkdir -p "${dst}"

   vendored=0
   while IFS= read -r -d '' f; do
      rel="${f#./}"
      skipped_path "${rel}" "${src}" && continue
      skipped_basename "${rel##*/}" && continue
      [ -r "${src}/${rel}" ] || continue
      stem="${rel##*/}"; stem="${stem%%.*}"
      dir="${rel%/*}"
      if [ -n "${skip_test["${dir}/${stem}"]:-}" ] || [ -n "${skip_extra["${dir}/${stem}"]:-}" ]; then
         continue
      fi
      mkdir -p "${dst}/${dir}"
      cp "${src}/${rel}" "${dst}/${rel}"
      case "${rel}" in
         *.c) vendored=$(( vendored + 1 )) ;;
      esac
   done < <( cd "${src}" && find . -type f -print0 )

   echo "amalgamate-tests: vendored ${name} (${vendored} test sources)"
done

# provenance is tracked by the meta-repo commit/tags, so no VENDORED manifest
# is written here

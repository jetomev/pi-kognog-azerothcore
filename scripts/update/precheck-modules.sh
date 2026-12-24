#!/usr/bin/env bash
# precheck-modules.sh: will these modules compile against the realm's source?
#
# Runs ON THE PI, as your normal user (no sudo). Give it one or more module folders:
#   bash precheck-modules.sh ~/precheck/mod-aoe-loot ~/precheck/mod-transmog
#
# A full build takes over an hour, and a module that doesn't fit the core can stop it near the
# end. This asks the compiler to read each module's code against the core without building
# anything, which takes a minute or two. It changes nothing in the source, the build folder or
# the running realm: the modules can sit anywhere, they don't have to be in modules/ yet.
#
# It proves the code compiles. It does not prove it links, starts, or behaves in the game.
#
# Ends with OK if every module passed, and with a non-zero exit if any did not.
set -euo pipefail

SRC=${SRC:-/mnt/nvme/azerothcore-wotlk}
BUILD=${BUILD:-$SRC/build-2026-12}
JOBS=${JOBS:-2}
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

die() { echo "STOP: $*"; exit 1; }
[ $# -gt 0 ] || die "give me at least one module folder"
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo"
FLAGS="$BUILD/modules/CMakeFiles/modules.dir/flags.make"
[ -r "$FLAGS" ] || die "no build settings at $FLAGS (configure a build first)"

# The exact settings the real build uses for modules.
flag() { sed -n "s/^$1 = //p" "$FLAGS"; }
{ flag CXX_DEFINES; flag CXX_INCLUDES; flag CXX_FLAGS; } > "$OUT/flags.rsp"
[ -s "$OUT/flags.rsp" ] || die "could not read the build settings"

echo "Core: $(git -C "$SRC" log -1 --format='%h, %cd' --date=short) · build settings: $BUILD"
: > "$OUT/list"
for m in "$@"; do
  m=$(realpath "$m")
  [ -d "$m/src" ] || die "$m has no src folder, is it a module?"
  n=$(find "$m/src" -name '*.cpp' | wc -l)
  [ "$n" -gt 0 ] || die "$m has no .cpp files to check"
  find "$m/src" -name '*.cpp' -printf "$m\t%p\n" >> "$OUT/list"
done

check_one() {
  mod=${1%%$'\t'*}; file=${1#*$'\t'}
  key=$(basename "$mod")__$(basename "$file")
  mapfile -t inc < <(find "$mod/src" -type d -printf '-I%p\n')
  if clang++ @"$OUT/flags.rsp" "${inc[@]}" -w -fsyntax-only "$file" > "$OUT/$key.log" 2>&1
  then echo ok > "$OUT/$key.res"; else echo FAIL > "$OUT/$key.res"; fi
}
export -f check_one; export OUT
SECONDS=0
nice -n 19 xargs -d '\n' -P "$JOBS" -I{} bash -c 'check_one "$1"' _ {} < "$OUT/list"

bad=0
for m in "$@"; do
  name=$(basename "$(realpath "$m")")
  rev=$(git -C "$m" log -1 --format='%h %cd' --date=short 2>/dev/null || echo "no git")
  fails=$(grep -l FAIL "$OUT/$name"__*.res 2>/dev/null || true)
  if [ -z "$fails" ]; then echo "PASS  $name ($rev)"
  else
    bad=$((bad+1)); echo "FAIL  $name ($rev)"
    for r in $fails; do grep -m5 'error:' "${r%.res}.log" | sed 's/^/      /' || tail -3 "${r%.res}.log"; done
  fi
done
echo "Checked $# module(s) in ${SECONDS}s."
[ "$bad" -eq 0 ] || die "$bad module(s) would stop the build"
echo "OK"

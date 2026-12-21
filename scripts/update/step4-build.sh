#!/usr/bin/env bash
# step4-build.sh — Step 4 of the update: build the new server BESIDE the running one.
#
# Runs ON THE PI, as your normal user (no sudo), inside `screen` (it takes over an hour).
#
# What it does NOT touch: the running realm. Its programs in env/dist stay as they are
# (the script fingerprints them before and after to prove it), and July's build folder
# stays as it is.
#
# What it does:
#   1. checks the source is at the version Step 3 put it on, and that there is room;
#   2. configures a NEW build folder (build-2026-12) with July's settings;
#   3. builds, gently: low priority, 3 of the 4 cores, and marked "kill me first" if the
#      Pi ever runs out of memory, so Linux sacrifices the build, not the realm;
#   4. installs into a STAGING folder (DESTDIR), not into env/dist. The programs still
#      believe they live in env/dist (that is where they look for their settings), and
#      Step 7 puts them there;
#   5. checks the new programs say the new version.
#
# Safe to run again: it carries on from where an interrupted build stopped.
set -euo pipefail

SRC=/mnt/nvme/azerothcore-wotlk
BUILD="$SRC/build-2026-12"
PREFIX="$SRC/env/dist"                  # where the programs will live after Step 7
STAGE=/mnt/nvme/update-2026-12-stage    # where they are installed now
CORE_PIN=020e207d7
JOBS=${JOBS:-3}
LOGDIR="$HOME/scripts/update/logs"
STAMP=$(date +%Y%m%d-%H%M%S)
LOG="$LOGDIR/step4-build-$STAMP.log"
MEMLOG="$LOGDIR/step4-build-$STAMP.memory.log"
mkdir -p "$LOGDIR"
exec > >(tee "$LOG") 2>&1
ln -sf "$LOG" "$LOGDIR/step4-build-latest.log"

die() { echo "STOP: $*"; exit 1; }
live_prints() { sha256sum "$PREFIX/bin/worldserver" "$PREFIX/bin/authserver"; }

echo "Step 4: build the new server beside the running one — $(date)"
echo "Log: $LOG"
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo"

# 1. Checks
[ "$(git -C "$SRC" rev-parse --short=9 HEAD)" = "$CORE_PIN" ] \
  || die "the source is at $(git -C "$SRC" rev-parse --short=9 HEAD), not $CORE_PIN: run Step 3 first"
[ -z "$(git -C "$SRC" status --porcelain)" ] || die "the source folder has local changes"
[ ! -e "$SRC/modules/mod-player-bot-level-brackets" ] \
  || die "modules/mod-player-bot-level-brackets is still there: it no longer compiles (mod-playerbots has it built in); move it aside first"
for m in mod-playerbots mod-rndbot-sync mod-duel-reset mod-quest-loot-party; do
  git -C "$SRC/modules/$m" rev-parse -q --verify refs/tags/pre-update-2026-12 >/dev/null \
    || die "modules/$m was not moved by Step 3"
done
free_gb=$(df -BG --output=avail /mnt/nvme | tail -1 | tr -dc 0-9)
[ "$free_gb" -ge 15 ] || die "only ${free_gb} GB free on /mnt/nvme; the build needs about 15"
echo "Source at $CORE_PIN, modules moved, ${free_gb} GB free."
BEFORE=$(live_prints)
echo "The running programs, before:"
echo "$BEFORE"

# Kill-me-first, low priority: everything started from here on inherits it.
echo 1000 > /proc/self/oom_score_adj
renice -n 19 -p $$ >/dev/null
ionice -c 3 -p $$
echo "Build marked kill-me-first ($(cat /proc/self/oom_score_adj)), lowest priority, $JOBS jobs."

# Memory sampler: the lowest free memory seen, written to its own log.
( lowest=999999
  while sleep 30; do
    avail=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
    swap=$(awk '/SwapTotal/ {t=$2} /SwapFree/ {f=$2} END {print int((t-f)/1024)}' /proc/meminfo)
    [ "$avail" -lt "$lowest" ] && lowest=$avail
    echo "$(date +%H:%M:%S) available ${avail} MB, swap used ${swap} MB, lowest so far ${lowest} MB"
  done ) > "$MEMLOG" 2>&1 &
SAMPLER=$!
trap 'kill $SAMPLER 2>/dev/null || true' EXIT

# 2. Configure (same settings as Chapter 05; only the folder is new)
mkdir -p "$BUILD"
cd "$BUILD"
cmake .. \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_C_COMPILER=/usr/bin/clang \
    -DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
    -DWITH_WARNINGS=0 \
    -DTOOLS_BUILD=none \
    -DSCRIPTS=static \
    -DMODULES=static \
    -DCMAKE_BUILD_TYPE=Release > "$LOGDIR/step4-cmake-$STAMP.log" 2>&1 \
  || { tail -30 "$LOGDIR/step4-cmake-$STAMP.log"; die "configure failed (full output: $LOGDIR/step4-cmake-$STAMP.log)"; }
for m in mod-playerbots mod-rndbot-sync mod-duel-reset \
         mod-quest-loot-party mod-learn-spells mod-solo-lfg; do
  grep -q "$m" "$LOGDIR/step4-cmake-$STAMP.log" || die "configure did not list module $m"
done
! grep -q "level-brackets" "$LOGDIR/step4-cmake-$STAMP.log" || die "configure still lists level-brackets"
echo "Configured; all six modules listed, level-brackets left out."

# 3. Build
echo "Building with $JOBS jobs, started $(date +%H:%M)..."
SECONDS=0
make -j"$JOBS" > "$LOGDIR/step4-make-$STAMP.log" 2>&1 \
  || { tail -40 "$LOGDIR/step4-make-$STAMP.log"; die "the build failed after $((SECONDS/60)) min (full output: $LOGDIR/step4-make-$STAMP.log)"; }
echo "Built in $((SECONDS/60)) min $((SECONDS%60)) s."

# 4. Install into the staging folder
make install DESTDIR="$STAGE" > "$LOGDIR/step4-install-$STAMP.log" 2>&1 \
  || { tail -20 "$LOGDIR/step4-install-$STAMP.log"; die "install into $STAGE failed"; }
NEW="$STAGE$PREFIX"
echo "Installed into $NEW"
ls -l "$NEW/bin/worldserver" "$NEW/bin/authserver"

# 5. Checks
ver=$("$NEW/bin/worldserver" --version 2>&1 | tail -1)
echo "New worldserver says: $ver"
[[ "$ver" == *"rev. ${CORE_PIN}"* ]] || die "the new worldserver does not report $CORE_PIN"
AFTER=$(live_prints)
[ "$BEFORE" = "$AFTER" ] || die "the running programs in $PREFIX changed! before/after differ"
echo "The running programs are unchanged (same fingerprints as before)."
systemctl is-active azerothcore-worldserver azerothcore-authserver | paste -sd' ' | sed 's/^/Realm services: /'
kill $SAMPLER 2>/dev/null || true
echo "Memory during the build: $(tail -1 "$MEMLOG" | sed 's/.*lowest so far/lowest available/')"
echo "OK"

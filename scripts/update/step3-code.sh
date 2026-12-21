#!/usr/bin/env bash
# step3-code.sh — Step 3 of the update: move the source code to the pinned versions.
#
# Runs ON THE PI, as your normal user (no sudo): the source folder is yours.
# It only changes the SOURCE code in /mnt/nvme/azerothcore-wotlk. The running server
# uses the programs already built in env/dist, so the realm keeps running untouched.
#
# For every piece (the core and each module) it:
#   1. refuses to go on if the folder has local changes (they would be lost);
#   2. tags the current commit "pre-update-2026-12", so the old version stays one
#      command away (git checkout pre-update-2026-12);
#   3. downloads the new history and checks the pinned commit exists (all pieces are
#      checked before any of them moves);
#   4. moves forward to it. If the move is not a plain step forward (the author
#      rewrote history), it stops, unless the piece is listed in REWRITTEN below.
#
# Change nothing here unless you update to different versions; then change PINS.
set -euo pipefail

SRC=${SRC:-/mnt/nvme/azerothcore-wotlk}
TAG=pre-update-2026-12
LOGDIR="$HOME/scripts/update/logs"
STAMP=$(date +%Y%m%d-%H%M%S)
LOG="$LOGDIR/step3-code-$STAMP.log"
mkdir -p "$LOGDIR"
exec > >(tee "$LOG") 2>&1
ln -sf "$LOG" "$LOGDIR/step3-code-latest.log"

# folder (relative to SRC) | branch | pinned commit
PINS=(
  ".|Playerbot|020e207d7"
  "modules/mod-playerbots|master|43b4ac648"
  "modules/mod-rndbot-sync|main|c58707392"
  "modules/mod-duel-reset|master|36970cda9"
  "modules/mod-quest-loot-party|master|c3955915c"
)
# mod-player-bot-level-brackets is gone on purpose: mod-playerbots has it built in since
# 2026-08 (Playerbots.LevelBrackets.*), and the separate module no longer compiles.
# Step 4 moved it to /mnt/nvme/update-2026-12-aside/.
# Pieces whose author rewrote history on GitHub, so the move is not a plain step forward.
REWRITTEN=" modules/mod-rndbot-sync "

die() { echo "STOP: $*"; echo "Nothing after this point was changed."; exit 1; }

echo "Step 3: source code to the pinned versions — $(date)"
echo "Log: $LOG"
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo"
[ -d "$SRC/.git" ] || die "$SRC is not the source folder"

# Check every piece first (and download its new history, which changes no files),
# move nothing until all of them pass.
for p in "${PINS[@]}"; do
  IFS='|' read -r dir branch pin <<<"$p"
  d="$SRC/$dir"
  [ -d "$d/.git" ] || die "$dir: not a git folder"
  [ -z "$(git -C "$d" status --porcelain)" ] || die "$dir: has local changes (git -C $d status)"
  cur=$(git -C "$d" branch --show-current)
  [ "$cur" = "$branch" ] || die "$dir: on branch '$cur', expected '$branch'"
  if git -C "$d" rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    [ "$(git -C "$d" rev-parse "$TAG^{commit}")" = "$(git -C "$d" rev-parse HEAD)" ] \
      || [ "$(git -C "$d" rev-parse --short=9 HEAD)" = "$(git -C "$d" rev-parse --short=9 "$pin" 2>/dev/null)" ] \
      || die "$dir: tag $TAG already exists on another commit"
  fi
  git -C "$d" fetch --quiet origin "$branch"
  git -C "$d" cat-file -e "$pin^{commit}" 2>/dev/null || die "$dir: pinned commit $pin not found after download"
  full=$(git -C "$d" rev-parse "$pin^{commit}")
  git -C "$d" merge-base --is-ancestor "$full" "origin/$branch" \
    || die "$dir: $pin is not on GitHub's $branch branch"
  if ! git -C "$d" merge-base --is-ancestor HEAD "$full" && [[ "$REWRITTEN" != *" $dir "* ]]; then
    die "$dir: $pin is not a step forward from $(git -C "$d" rev-parse --short=9 HEAD), and this piece is not listed as rewritten"
  fi
done
echo "All pieces clean, on the expected branch, and their pinned versions downloaded."

for p in "${PINS[@]}"; do
  IFS='|' read -r dir branch pin <<<"$p"
  d="$SRC/$dir"
  echo
  echo "== $dir"
  old=$(git -C "$d" rev-parse --short=9 HEAD)
  echo "now:    $old"
  git -C "$d" rev-parse -q --verify "refs/tags/$TAG" >/dev/null || git -C "$d" tag "$TAG" HEAD
  echo "tagged: $TAG -> $(git -C "$d" rev-parse --short=9 "$TAG^{commit}")"
  full=$(git -C "$d" rev-parse "$pin^{commit}")
  if [ "$(git -C "$d" rev-parse HEAD)" = "$full" ]; then
    echo "already at $pin"
  elif git -C "$d" merge-base --is-ancestor HEAD "$full"; then
    git -C "$d" merge --quiet --ff-only "$full"
    echo "moved forward: $(git -C "$d" rev-list --count "$TAG..HEAD") changes"
  elif [[ "$REWRITTEN" == *" $dir "* ]]; then
    git -C "$d" reset --quiet --keep "$full"
    echo "moved (history rewritten upstream; old commit kept under tag $TAG)"
  else
    die "$dir: $pin is not a step forward from $old, and this piece is not listed as rewritten"
  fi
  now=$(git -C "$d" rev-parse --short=9 HEAD)
  [ "$(git -C "$d" rev-parse HEAD)" = "$full" ] || die "$dir: ended at $now, not $pin"
  [ -z "$(git -C "$d" status --porcelain)" ] || die "$dir: not clean after the move"
  echo "now:    $now  (pinned $pin) ✓"
done

echo
echo "Summary:"
for p in "${PINS[@]}"; do
  IFS='|' read -r dir branch pin <<<"$p"
  printf '  %-40s %s -> %s\n' "$dir" "$(git -C "$SRC/$dir" rev-parse --short=9 "$TAG^{commit}")" "$(git -C "$SRC/$dir" rev-parse --short=9 HEAD)"
done
echo "The realm was not touched: its programs are the ones already built in env/dist."
echo "To go back: git -C <folder> checkout -B <branch> $TAG"
echo "OK"

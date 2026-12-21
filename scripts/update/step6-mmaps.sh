#!/usr/bin/env bash
# step6-mmaps.sh — Step 6 of the update: copy the new path-finding maps (mmaps) to the Pi,
# BESIDE the ones the realm is using.
#
# Runs ON YOUR DESKTOP, as your normal user (no sudo). A few minutes over a home network.
#
# What it does NOT touch: the realm's own maps in env/dist/data/mmaps. The new ones go to
# the staging folder from Part C, in the same place inside it, so Step 7 can swap them in.
#
# What it does:
#   1. checks the maps on the desktop against the fingerprint list made in Part B
#      (mmaps.SHA256SUMS), so a damaged file is never copied;
#   2. copies them with rsync, at the Pi's lowest priority, comparing contents (not only
#      dates and sizes), so running it again repairs anything that went wrong;
#   3. has the Pi check every file against the same fingerprint list;
#   4. checks the realm's own maps are as they were, and the realm is still up.
#
# Safe to run again: it only sends what is missing or different.
set -euo pipefail

HERE=$(cd "$(dirname "$0")/../.." && pwd)
EXTRACT=${EXTRACT:-$HOME/azerothcore-update-2026-12/extract}   # Part B's workspace
PI=${PI:-tphome@192.168.1.220}
LIVE=/mnt/nvme/azerothcore-wotlk/env/dist/data/mmaps
DEST=/mnt/nvme/update-2026-12-stage$LIVE
LOGDIR="$HERE/logs"
STAMP=$(date +%Y%m%d-%H%M%S)
LOG="$LOGDIR/step6-mmaps-$STAMP.log"
mkdir -p "$LOGDIR"
exec > >(tee "$LOG") 2>&1
ln -sf "$LOG" "$LOGDIR/step6-mmaps-latest.log"

die() { echo "STOP: $*"; exit 1; }
live_print() { ssh "$PI" "cd $LIVE && find . -type f -printf '%P %s %T@\n' | sort | sha256sum"; }

echo "Step 6: the new path-finding maps onto the Pi — $(date)"
echo "Log: $LOG"
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo"
[ -f "$EXTRACT/mmaps.SHA256SUMS" ] || die "no $EXTRACT/mmaps.SHA256SUMS: do Part B first"

# 1. The desktop's copy, against Part B's list.
files=$(ls "$EXTRACT/mmaps" | wc -l)
listed=$(wc -l < "$EXTRACT/mmaps.SHA256SUMS")
[ "$files" -eq "$listed" ] || die "$files files in mmaps/ but $listed in the list"
echo "Checking $files files on the desktop..."
(cd "$EXTRACT/mmaps" && sha256sum -c --quiet ../mmaps.SHA256SUMS) || die "a map file on the desktop is damaged; make it again (Part B)"
echo "Desktop copy intact."

ssh "$PI" true || die "cannot reach the Pi as $PI"
BEFORE=$(live_print)

# 2. Copy, gently.
ssh "$PI" "mkdir -p $DEST"
start=$(date +%s)
rsync -a --checksum --info=stats1 \
  --rsync-path="ionice -c 3 nice -n 19 rsync" \
  "$EXTRACT/mmaps/" "$EXTRACT/mmaps.SHA256SUMS" "$PI:$DEST/" \
  || die "the copy did not finish; run the script again to carry on"
echo "Copied in $(( $(date +%s) - start )) s."

# 3. The Pi checks every file. The list itself is not one of the maps: leave it out.
echo "The Pi checks every file..."
ssh "$PI" "cd $DEST && n=\$(ls | grep -vc '^mmaps.SHA256SUMS\$') && echo \"\$n files on the Pi\" && [ \"\$n\" -eq $files ] && ionice -c 3 nice -n 19 sha256sum -c --quiet mmaps.SHA256SUMS" \
  || die "the Pi's copy does not match; run the script again (it repairs what differs)"
echo "Pi copy intact: every file matches its fingerprint."

# 4. The realm's own maps, untouched; the realm, up.
[ "$BEFORE" = "$(live_print)" ] || die "the realm's own maps changed while this ran (they should not have)"
echo "The realm's own maps in $LIVE are unchanged."
echo "Realm services: $(ssh "$PI" systemctl is-active azerothcore-worldserver azerothcore-authserver | tr '\n' ' ')"
echo "New maps ready in $DEST; Step 7 puts them in place."
echo OK

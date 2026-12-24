#!/usr/bin/env bash
# Update, last step: clean up what the December 2026 update left beside the realm (issue #5).
#
# Runs ON THE PI. Look first, as your normal user (changes nothing):
#   CHECK=yes bash /home/tphome/scripts/update/step11-cleanup.sh
# Then for real, on or after 2026-12-28:
#   sudo bash /home/tphome/scripts/update/step11-cleanup.sh
#
# HAZARD: after this, step7-rollback.sh no longer works. The old maps exist nowhere else.
#
#   1. checks the realm is up and steady on the new version, and stops if anything is off;
#   2. copies what stays for good into /mnt/nvme/update-2026-12-keep and compares every file:
#      the database copies taken with the realm stopped, the old settings, the version lists,
#      the quest-drop tables, the service files, the old logs, the retired module;
#   3. removes only the old folders it knows. Anything it doesn't recognise stops it first.
# Ends with OK.
set -euo pipefail

ROOT=${ROOT:-/mnt/nvme}
AC=$ROOT/azerothcore-wotlk
DIST=$AC/env/dist
OLD=$ROOT/update-2026-12-old
KIT=$ROOT/update-2026-12-kit
ASIDE=$ROOT/update-2026-12-aside
STAGE=$ROOT/update-2026-12-stage
KEEP=$ROOT/update-2026-12-keep
NEW_REV=020e207d73eb
NOT_BEFORE=20261228
SWITCHED="2026-12-21 18:59"          # last planned restart of the switch
CHECK=${CHECK:-no}

stop() { echo; echo "STOP: $*"; [ "${removing:-0}" = 1 ] && echo "The kept copies are in $KEEP." || echo "Nothing was removed."; exit 1; }
trap 'stop "a command failed unexpectedly (line $LINENO)"' ERR

if [ "$CHECK" != yes ]; then
  [ "$(id -u)" -eq 0 ] || [ "${TEST:-}" = yes ] || stop "run it with sudo: sudo bash $0"
  here="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "$here/logs"
  log="$here/logs/step11-cleanup-$(date +%Y%m%d-%H%M%S).log"
  exec > >(tee "$log") 2>&1
  ln -sfn "$(basename "$log")" "$here/logs/step11-cleanup-latest.log"
  [ "$(id -u)" -ne 0 ] || chown -R "${SUDO_USER:-tphome}:" "$here/logs"
fi
echo "Clean-up after the December update · $(date '+%F %T')"

echo; echo "== 1. Checks (nothing changes yet)"
if [ "$(date +%Y%m%d)" -lt "$NOT_BEFORE" ]; then
  if [ "$CHECK" = yes ]; then echo "  date: too early for the real run, it starts on Dec 28"
  else [ "${EARLY:-}" = yes ] || stop "it is before Dec 28: the way back is kept a full week on purpose"; fi
fi
for d in "$OLD" "$KIT" "$ASIDE" "$STAGE"; do [ -d "$d" ] && [ ! -L "$d" ] || stop "$d is not there (cleaned already?)"; done
[ ! -e "$KEEP" ] || stop "$KEEP already exists: look at it first"

for s in azerothcore-authserver azerothcore-worldserver; do
  [ "$(systemctl show -p ActiveState --value $s)" = active ] || stop "$s is not running"
  n=$(systemctl show -p NRestarts --value $s); [ "$n" = 0 ] || stop "$s had to restart itself $n time(s)"
  bad=$(journalctl -u $s --since "$SWITCHED" --no-pager | grep -cE 'Failed with result|Main process exited|dumped core' || true)
  [ "$bad" = 0 ] || stop "$s: $bad crash line(s) in its log since the switch"
  up=$(( $(date +%s) - $(date -d "$(systemctl show -p ActiveEnterTimestamp --value $s)" +%s) ))
  [ "$up" -ge 3600 ] || stop "$s has been up less than an hour: try again later"
  echo "  $s: up $((up/3600)) h, no crashes since the switch"
done
ready=$(grep -m1 'ready\.\.\.' "$DIST/bin/Server.log" || true)
[[ "$ready" == *"$NEW_REV"* ]] || stop "the running realm does not say it is $NEW_REV"
echo "  version: $NEW_REV, ready"
tiles=$(find "$DIST/data/mmaps/" -name '*.mmtile' | wc -l); oldtiles=$(find "$OLD/mmaps/" -name '*.mmtile' | wc -l)
[ "$tiles" -gt 0 ] && [ "$tiles" -ge "$((oldtiles*9/10))" ] || stop "the live maps look short ($tiles, the old set had $oldtiles)"
echo "  live maps: $tiles pieces (old set: $oldtiles)"

# Nothing the realm uses may point into the old folders, and nothing may be mounted there.
live=$(find "$DIST" -type l -printf '%l\n' | grep -c 'update-2026-12' || true)
[ "$live" = 0 ] || stop "the realm still links into the old folders"
grep -q 'update-2026-12' /proc/mounts && stop "something is mounted inside the old folders"
# Only the pieces we know about. An extra one means someone put it there: look first.
extra=$( { find "$OLD" -mindepth 1 -maxdepth 1 ! -name bin ! -name etc ! -name mmaps ! -name dumps ! -name quest-drops ! -name versions.txt ! -name new-mmaps.SHA256SUMS
           find "$KIT" -mindepth 1 -maxdepth 1 ! -name bin ! -name etc ! -name dumps ! -name systemd ! -name versions.txt ! -name SHA256SUMS
           find "$ASIDE" -mindepth 1 -maxdepth 1 ! -name mod-player-bot-level-brackets
           find "$STAGE" ! -type d; } )
[ -z "$extra" ] || stop "pieces this script does not know: $extra"
for db in acore_auth acore_characters acore_world acore_playerbots; do
  f=$(ls "$OLD"/dumps/"$db"-*.sql.gz 2>/dev/null || true)
  [ "$(printf '%s\n' "$f" | grep -c .)" = 1 ] || stop "expected one copy of $db in $OLD/dumps"
  gzip -t "$f" || stop "the copy of $db does not read cleanly"
  [ "$(gunzip -c "$f" | grep -c '^CREATE TABLE')" -gt 0 ] || stop "the copy of $db holds no tables"
done
echo "  the four database copies read cleanly"
echo "  to keep: about $(du -cm "$OLD"/{dumps,etc,quest-drops} "$ASIDE" | tail -1 | cut -f1) MB · to remove: about $(du -cm "$OLD"/{bin,mmaps} "$KIT" | tail -1 | cut -f1) MB"
if [ "$CHECK" = yes ]; then echo; echo "Look only: nothing changed."; echo "OK"; exit 0; fi

echo; echo "== 2. What stays, copied and compared"
mkdir "$KEEP" "$KEEP/kit" "$KEEP/logs"
keep() { cp -a "$1" "$2"; diff -r --no-dereference "$1" "$2" >/dev/null || stop "the copy of $1 differs"; echo "  kept $(basename "$2")"; }
for p in dumps etc quest-drops versions.txt new-mmaps.SHA256SUMS; do keep "$OLD/$p" "$KEEP/$p"; done
for p in etc systemd versions.txt SHA256SUMS; do keep "$KIT/$p" "$KEEP/kit/$p"; done
for f in "$OLD"/bin/*.log; do [ ! -e "$f" ] || keep "$f" "$KEEP/logs/$(basename "$f")"; done
keep "$ASIDE/mod-player-bot-level-brackets" "$KEEP/mod-player-bot-level-brackets"
echo "Kept from the realm's update of December 2026, on $(date +%F). Database copies are from before the update." > "$KEEP/README.txt"
sync

echo; echo "== 3. Removing the old folders"
before=$(df -Pm "$ROOT" | awk 'NR==2{print $4}')
removing=1
for d in "$OLD" "$KIT" "$ASIDE" "$STAGE"; do rm -rf --one-file-system -- "$d"; echo "  removed $d"; done
after=$(df -Pm "$ROOT" | awk 'NR==2{print $4}')
echo "  freed $((after-before)) MB · kept $(du -sm "$KEEP" | cut -f1) MB in $KEEP"
echo "OK"

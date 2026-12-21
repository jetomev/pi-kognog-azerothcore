#!/usr/bin/env bash
# Update, Step 7 — the switch. The realm goes down for 15–30 minutes.
#
# Runs ON THE PI with sudo:  sudo bash /home/tphome/scripts/update/step7-switch.sh
#
# Checks everything first and stops before touching the realm if anything is off. Then:
#   1. stops the realm (worldserver first, so it saves everyone, then authserver);
#   2. dumps the four databases NOW, with the realm stopped: this is the rollback's
#      restore point, newer than the one from Step 1;
#   3. moves the old programs, settings and path-finding maps aside (never deletes them)
#      into /mnt/nvme/update-2026-12-old, and moves the new ones in from the staging folder;
#   4. starts the realm on the new programs and watches the server's log while it brings
#      the databases up to date, until it says "ready...".
#
# If anything goes wrong after the realm is stopped, it says so, leaves the worldserver
# stopped, and names the way back:  sudo bash /home/tphome/scripts/update/step7-rollback.sh
# Ends with OK.
set -euo pipefail

ROOT=${ROOT:-/mnt/nvme}
AC=$ROOT/azerothcore-wotlk
DIST=$AC/env/dist
STAGE=$ROOT/update-2026-12-stage/mnt/nvme/azerothcore-wotlk/env/dist
KIT=$ROOT/update-2026-12-kit
OLD=$ROOT/update-2026-12-old
BACKUPS=$ROOT/backups/mysql
BACKUP_CMD=${BACKUP_CMD:-/usr/local/bin/acore-backup.sh}
NEW_REV=${NEW_REV:-020e207d73eb}         # the core version Step 4 built
WAIT_MIN=${WAIT_MIN:-45}      # how long to wait for "ready..." before calling it failed
DBS=(acore_auth acore_characters acore_world acore_playerbots)

if [ "${TEST:-}" != yes ]; then
  [ "$(id -u)" -eq 0 ] || { echo "Run it with sudo: sudo bash $0"; exit 1; }
fi
owner="${SUDO_USER:-tphome}"
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$here/logs"
log="$here/logs/step7-switch-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee "$log") 2>&1
ln -sfn "$(basename "$log")" "$here/logs/step7-switch-latest.log"
trap '[ "$(id -u)" -eq 0 ] && chown -R "$owner:" "$here/logs" || true' EXIT

stopped=0
stop() {
  echo
  echo "STOP: $*"
  if [ "$stopped" = 1 ] && [ "$(active azerothcore-worldserver)" = active ]; then
    echo "The new realm IS running, but this check did not pass. Paste this log to Auren"
    echo "before playing. If it has to go back:  sudo bash $here/step7-rollback.sh"
  elif [ "$stopped" = 1 ]; then
    echo "The realm is DOWN. To go back to the old realm, as it was right before the switch:"
    echo "  sudo bash $here/step7-rollback.sh"
  else
    echo "This run changed nothing. Realm now: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)."
  fi
  exit 1
}
# Any command that fails unexpectedly ends here too, with the same message.
trap 'stop "a command failed unexpectedly (line $LINENO of $(basename "$0"))"' ERR
as_owner() { if [ "$(id -u)" -eq 0 ]; then sudo -u "$owner" "$@"; else "$@"; fi; }
sha() { sha256sum "$1" | cut -d' ' -f1; }
active() { systemctl is-active "$1" 2>/dev/null || true; }

echo "Step 7 — the switch · $(date '+%F %T')"
echo "Log: $log"

echo; echo "== 1. Checks (nothing changes yet)"
[ -e "$OLD" ] && stop "$OLD already exists: the switch has run before. Look there before running it again."
for f in bin/worldserver bin/authserver etc/worldserver.conf etc/authserver.conf \
         etc/modules/playerbots.conf data/mmaps/mmaps.SHA256SUMS; do
  [ -s "$STAGE/$f" ] || stop "the staging folder has no $f (Steps 4–6 put it there)"
done
want=$(grep -c . "$STAGE/data/mmaps/mmaps.SHA256SUMS")
have=$(find "$STAGE/data/mmaps" -maxdepth 1 -type f ! -name mmaps.SHA256SUMS | wc -l)
[ "$want" = "$have" ] || stop "the staged maps have $have files, the list says $want (run step6-mmaps.sh again)"
echo "  staging: new programs, settings and $have map files present"
for p in worldserver authserver; do
  v=$(cd /tmp && as_owner "$STAGE/bin/$p" --version 2>&1 | grep -m1 'AzerothCore rev' || true)
  [[ "$v" == *"$NEW_REV"* ]] || stop "the staged $p is not version $NEW_REV (it says: ${v:-nothing})"
done
echo "  staged programs report $NEW_REV"
for p in worldserver authserver; do
  grep -q "$(sha "$DIST/bin/$p")" "$KIT/versions.txt" \
    || stop "the live $p is not the one saved in the rollback kit ($KIT); the kit would not bring it back"
done
echo "  the live programs are the ones in the rollback kit"
head=$(git -c safe.directory='*' -C "$AC" rev-parse --short=12 HEAD)
[ "$head" = "$NEW_REV" ] || stop "the source code is at $head, not $NEW_REV (Step 3); its database updates must match the new programs"
echo "  the source code (which holds the database updates) is at $NEW_REV"
for f in $(cd "$DIST/etc" && find . -name '*.conf' | sort); do
  [ -e "$STAGE/etc/$f" ] && continue
  [ "$f" = ./modules/mod_player_bot_level_brackets.conf ] && continue   # built into mod-playerbots now
  stop "the live settings have $f, which the new settings don't (Step 5 should have carried it)"
done
echo "  every live settings file has its new one (level brackets: built in now)"
[ -x "$BACKUP_CMD" ] || stop "the backup script $BACKUP_CMD is missing"
free_mb=$(df -Pm "$ROOT" | awk 'NR==2{print $4}')
[ "$free_mb" -gt 2048 ] || stop "only ${free_mb} MB free on $ROOT"
echo "  ${free_mb} MB free"
echo "  realm now: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)"
new_ws=$(sha "$STAGE/bin/worldserver"); new_as=$(sha "$STAGE/bin/authserver")

echo; echo "== 2. Stopping the realm"
stopped=1
systemctl stop azerothcore-worldserver
systemctl stop azerothcore-authserver
for i in $(seq 30); do pgrep -x worldserver >/dev/null || pgrep -x authserver >/dev/null || break; sleep 2; done
pgrep -x worldserver >/dev/null && stop "a worldserver is still running after the stop"
pgrep -x authserver >/dev/null && stop "an authserver is still running after the stop"
echo "  stopped at $(date +%T)"

echo; echo "== 3. Database dump, with the realm stopped (the way back)"
"$BACKUP_CMD"
stamp=$(ls -t "$BACKUPS"/acore_world-*.sql.gz | head -1 | sed 's/.*acore_world-\(.*\)\.sql\.gz/\1/')
mkdir -p "$OLD/dumps"
for db in "${DBS[@]}"; do
  f=$BACKUPS/$db-$stamp.sql.gz
  [ -s "$f" ] || stop "$f is missing or empty"
  [ -n "$(find "$f" -mmin -15)" ] || stop "$f is older than 15 minutes; the dump did not run now"
  gzip -t "$f" || stop "$f does not read cleanly"
  cp "$f" "$OLD/dumps/"
  echo "  $db: $(du -h "$f" | cut -f1), reads cleanly"
done

echo; echo "== 4. Old pieces aside, new pieces in"
{ echo "Moved aside $(date '+%F %T') by step7-switch.sh"
  sha256sum "$DIST/bin/worldserver" "$DIST/bin/authserver"; } > "$OLD/versions.txt"
mv "$DIST/bin" "$OLD/bin";             echo "  old programs (and their logs)  -> $OLD/bin"
mv "$DIST/etc" "$OLD/etc";             echo "  old settings                   -> $OLD/etc"
mv "$DIST/data/mmaps" "$OLD/mmaps";    echo "  old path-finding maps          -> $OLD/mmaps"
mv "$STAGE/bin" "$DIST/bin";           echo "  new programs in"
mv "$STAGE/etc" "$DIST/etc";           echo "  new settings in"
mv "$STAGE/data/mmaps" "$DIST/data/mmaps"
mv "$DIST/data/mmaps/mmaps.SHA256SUMS" "$OLD/new-mmaps.SHA256SUMS"
echo "  new path-finding maps in"
[ -e "$OLD/etc/.gitkeep" ] && cp -a "$OLD/etc/.gitkeep" "$DIST/etc/"   # the source folder tracks it
[ "$(sha "$DIST/bin/worldserver")" = "$new_ws" ] && [ "$(sha "$DIST/bin/authserver")" = "$new_as" ] \
  || stop "the programs in place are not the staged ones"
echo "  the programs in place are the staged ones (fingerprints match)"

echo; echo "== 5. Starting the new realm"
started=$(date +%s)
systemctl start azerothcore-authserver
sleep 5
[ "$(active azerothcore-authserver)" = active ] || stop "the authserver did not start (journalctl -u azerothcore-authserver -n 30)"
echo "  authserver up"
systemctl start azerothcore-worldserver
echo "  worldserver starting; it brings the databases up to date first (can take a while)"
ready=0
while [ $(( $(date +%s) - started )) -lt $(( WAIT_MIN * 60 )) ]; do
  sleep 10
  if grep -q 'ready\.\.\.' "$DIST/bin/Server.log" 2>/dev/null; then ready=1; break; fi
  r=$(systemctl show -p NRestarts --value azerothcore-worldserver 2>/dev/null || echo 0)
  if [ "${r:-0}" -gt 0 ] || [ "$(active azerothcore-worldserver)" = failed ]; then
    systemctl stop azerothcore-worldserver
    echo "  --- end of Server.log ---"; tail -20 "$DIST/bin/Server.log" 2>/dev/null || true
    echo "  --- Errors.log ---";        tail -20 "$DIST/bin/Errors.log" 2>/dev/null || true
    stop "the worldserver crashed while starting (stopped now, so it does not try again and again)"
  fi
  echo "  $(date +%T) still starting ($(wc -l < "$DIST/bin/Server.log" 2>/dev/null || echo 0) log lines)"
done
if [ "$ready" != 1 ]; then
  systemctl stop azerothcore-worldserver
  echo "  --- end of Server.log ---"; tail -20 "$DIST/bin/Server.log" 2>/dev/null || true
  stop "no \"ready...\" after $WAIT_MIN minutes (worldserver stopped)"
fi
echo "  ready after $(( ($(date +%s) - started) / 60 )) min $(( ($(date +%s) - started) % 60 )) s"

echo; echo "== 6. What the new server said"
echo "  database update files applied: $(grep -c 'Applying update' "$DIST/bin/Server.log" || true)"
grep -E 'database is up-to-date' "$DIST/bin/Server.log" | sed 's/^/  /' || true
grep -m1 'ready\.\.\.' "$DIST/bin/Server.log" | sed 's/^/  /' || true
grep -q "$NEW_REV" <(grep -m1 'ready\.\.\.' "$DIST/bin/Server.log") || stop "the server that came up is not $NEW_REV"
echo "  Errors.log: $(cat "$DIST/bin/Errors.log" 2>/dev/null | wc -l) lines (Step 9 reads them)"
echo "  realm: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)"
[ "$(active azerothcore-worldserver)" = active ] || stop "the worldserver is not running"
echo
echo "Old programs, settings, maps and the dumps: $OLD (kept until the play test passes)."
echo "OK"

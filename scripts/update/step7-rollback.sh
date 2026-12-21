#!/usr/bin/env bash
# Update, Step 7 — the way back. Only for when the switch went wrong.
#
# Runs ON THE PI with sudo:  sudo bash /home/tphome/scripts/update/step7-rollback.sh
#
# Puts the realm back exactly as it was right before the switch:
#   1. checks everything it needs is there, before touching anything;
#   2. stops the realm;
#   3. dumps the four databases as they are now, and moves the new programs, settings and
#      maps aside (into /mnt/nvme/update-2026-12-failed-<time>), so the failure can be
#      studied later; nothing is deleted;
#   4. moves the old programs, settings and maps back from /mnt/nvme/update-2026-12-old;
#   5. moves the source code back to the old versions (the server reads its database
#      updates from there: left at the new code, the old server would apply them);
#   6. restores the four databases from the dump the switch took with the realm stopped;
#   7. starts the old realm and waits for "ready...".
# Ends with OK.
set -euo pipefail

ROOT=${ROOT:-/mnt/nvme}
AC=$ROOT/azerothcore-wotlk
DIST=$AC/env/dist
KIT=$ROOT/update-2026-12-kit
OLD=$ROOT/update-2026-12-old
ASIDE=$ROOT/update-2026-12-aside
FAILED=$ROOT/update-2026-12-failed-$(date +%Y%m%d-%H%M%S)
OLD_REV=${OLD_REV:-ceeb3116ebed}         # the core version that ran before the update
WAIT_MIN=${WAIT_MIN:-20}
DBS=(acore_auth acore_characters acore_world acore_playerbots)

if [ "${TEST:-}" != yes ]; then
  [ "$(id -u)" -eq 0 ] || { echo "Run it with sudo: sudo bash $0"; exit 1; }
fi
owner="${SUDO_USER:-tphome}"
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$here/logs"
log="$here/logs/step7-rollback-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee "$log") 2>&1
ln -sfn "$(basename "$log")" "$here/logs/step7-rollback-latest.log"
trap '[ "$(id -u)" -eq 0 ] && chown -R "$owner:" "$here/logs" || true' EXIT

stopped=0
stop() {
  echo
  echo "STOP: $*"
  if [ "$stopped" = 1 ]; then
    echo "The realm is DOWN. Paste this log to Auren before trying anything else."
  else
    echo "This run changed nothing. Realm now: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)."
  fi
  exit 1
}
# Any command that fails unexpectedly ends here too, with the same message.
trap 'stop "a command failed unexpectedly (line $LINENO of $(basename "$0"))"' ERR
as_owner() { if [ "$(id -u)" -eq 0 ]; then sudo -u "$owner" "$@"; else "$@"; fi; }
active() { systemctl is-active "$1" 2>/dev/null || true; }

echo "Step 7 rollback — back to the old realm · $(date '+%F %T')"
echo "Log: $log"

echo; echo "== 1. Checks (nothing changes yet)"
[ -d "$OLD" ] || stop "$OLD is not there: the switch never moved anything aside, so there is nothing to roll back to"
for f in bin/worldserver bin/authserver etc/worldserver.conf mmaps; do
  [ -e "$OLD/$f" ] || [ -e "$DIST/${f/mmaps/data/mmaps}" ] \
    || stop "neither $OLD/$f nor the live one exists"
done
if [ ! -e "$OLD/bin" ] && [ ! -e "$OLD/etc" ] && [ ! -e "$OLD/mmaps" ]; then
  stop "the old pieces are already back in place (a rollback ran before?)"
fi
for db in "${DBS[@]}"; do
  n=$(ls "$OLD"/dumps/"$db"-*.sql.gz 2>/dev/null | wc -l)
  [ "$n" = 1 ] || stop "expected one dump of $db in $OLD/dumps, found $n"
  gzip -t "$OLD"/dumps/"$db"-*.sql.gz || stop "the dump of $db does not read cleanly"
done
echo "  the four dumps from the switch are there and read cleanly"
[ -s "$KIT/versions.txt" ] || stop "$KIT/versions.txt (the old source versions) is missing"
# Every source folder named in the kit: present (or set aside), clean, and its old version known.
plan=()
while read -r name full branch; do
  [[ "$full" =~ ^[0-9a-f]{40}$ ]] || continue
  if [ "$name" = azerothcore-wotlk ]; then d=$AC; else d=$AC/modules/$name; fi
  if [ ! -d "$d" ]; then
    [ -d "$ASIDE/$name" ] || stop "$name is neither in modules/ nor in $ASIDE"
    [ -z "$(git -c safe.directory='*' -C "$ASIDE/$name" status --porcelain)" ] || stop "$ASIDE/$name has local changes"
    plan+=("move|$name|$d")
    git -c safe.directory='*' -C "$ASIDE/$name" cat-file -e "$full^{commit}" || stop "$name: old version $full not found"
  else
    [ -z "$(git -c safe.directory='*' -C "$d" status --porcelain)" ] || stop "$name has local changes (git -C $d status)"
    git -c safe.directory='*' -C "$d" cat-file -e "$full^{commit}" || stop "$name: old version $full not found"
  fi
  plan+=("checkout|$name|$d|$full|$branch")
done < "$KIT/versions.txt"
echo "  source: every piece clean, its old version on hand"
free_mb=$(df -Pm "$ROOT" | awk 'NR==2{print $4}')
[ "$free_mb" -gt 4096 ] || stop "only ${free_mb} MB free on $ROOT (the current databases are dumped first)"
echo "  realm now: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)"

echo; echo "== 2. Stopping the realm"
stopped=1
systemctl stop azerothcore-worldserver
systemctl stop azerothcore-authserver
for i in $(seq 30); do pgrep -x worldserver >/dev/null || pgrep -x authserver >/dev/null || break; sleep 2; done
pgrep -x worldserver >/dev/null && stop "a worldserver is still running after the stop"
pgrep -x authserver >/dev/null && stop "an authserver is still running after the stop"
echo "  stopped at $(date +%T)"

echo; echo "== 3. The failed state, kept for study: $FAILED"
mkdir -p "$FAILED/dumps"
for db in "${DBS[@]}"; do
  mysqldump --single-transaction --quick --routines --triggers "$db" | gzip > "$FAILED/dumps/$db.sql.gz"
  gzip -t "$FAILED/dumps/$db.sql.gz" || stop "the dump of the current $db does not read cleanly"
  echo "  $db dumped as it is now ($(du -h "$FAILED/dumps/$db.sql.gz" | cut -f1))"
done
for piece in bin etc mmaps; do
  live=$DIST/$piece; [ "$piece" = mmaps ] && live=$DIST/data/mmaps
  [ -e "$OLD/$piece" ] || { echo "  $piece: the old one is already in place"; continue; }
  if [ -e "$live" ]; then mv "$live" "$FAILED/$piece"; echo "  new $piece -> $FAILED/$piece"; fi
  mv "$OLD/$piece" "$live"; echo "  old $piece back in place"
done
grep -q "$(sha256sum "$DIST/bin/worldserver" | cut -d' ' -f1)" "$KIT/versions.txt" \
  || stop "the worldserver now in place is not the one in the rollback kit"
echo "  the programs in place are the old ones (fingerprints match the kit)"

echo; echo "== 4. Source code back to the old versions"
for p in "${plan[@]}"; do
  IFS='|' read -r what name d full branch <<<"$p"
  if [ "$what" = move ]; then
    mv "$ASIDE/$name" "$d"; echo "  $name back into modules/"
  else
    as_owner git -C "$d" checkout -q -B "$branch" "$full"
    echo "  $name -> ${full:0:9} ($branch)"
  fi
done

echo; echo "== 5. Databases back to the moment before the switch"
for db in "${DBS[@]}"; do
  f=$(ls "$OLD"/dumps/"$db"-*.sql.gz)
  cs=$(mysql -N -e "SELECT CONCAT(default_character_set_name,' ',default_collation_name) FROM information_schema.schemata WHERE schema_name='$db'")
  [ -n "$cs" ] || cs="utf8mb4 utf8mb4_unicode_ci"
  set -- $cs
  mysql -e "DROP DATABASE \`$db\`; CREATE DATABASE \`$db\` CHARACTER SET $1 COLLATE $2"
  gunzip -c "$f" | mysql "$db"
  want=$(gunzip -c "$f" | grep -c '^CREATE TABLE' || true)
  got=$(mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$db'")
  [ "$want" = "$got" ] || stop "$db: the dump has $want tables, the restored database $got"
  echo "  $db restored ($got tables)"
done

echo; echo "== 6. Starting the old realm"
[ -e "$DIST/bin/Server.log" ] && mv "$DIST/bin/Server.log" "$DIST/bin/Server.log.before-rollback-$(date +%H%M%S)"
started=$(date +%s)
systemctl start azerothcore-authserver
sleep 5
[ "$(active azerothcore-authserver)" = active ] || stop "the authserver did not start (journalctl -u azerothcore-authserver -n 30)"
systemctl start azerothcore-worldserver
ready=0
while [ $(( $(date +%s) - started )) -lt $(( WAIT_MIN * 60 )) ]; do
  sleep 10
  if grep -q 'ready\.\.\.' "$DIST/bin/Server.log" 2>/dev/null; then ready=1; break; fi
  r=$(systemctl show -p NRestarts --value azerothcore-worldserver 2>/dev/null || echo 0)
  if [ "${r:-0}" -gt 0 ] || [ "$(active azerothcore-worldserver)" = failed ]; then
    systemctl stop azerothcore-worldserver
    tail -20 "$DIST/bin/Server.log" 2>/dev/null || true
    stop "the old worldserver crashed while starting (stopped now)"
  fi
  echo "  $(date +%T) still starting"
done
[ "$ready" = 1 ] || { systemctl stop azerothcore-worldserver; stop "no \"ready...\" after $WAIT_MIN minutes"; }
grep -m1 'ready\.\.\.' "$DIST/bin/Server.log" | sed 's/^/  /' || true
grep -q "$OLD_REV" <(grep -m1 'ready\.\.\.' "$DIST/bin/Server.log") || stop "the server that came up is not the old $OLD_REV"
echo "  realm: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)"
echo
echo "The failed attempt is kept in $FAILED."
echo "OK"

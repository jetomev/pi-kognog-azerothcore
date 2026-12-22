#!/usr/bin/env bash
# Update, Step 8 — our quest-item drop floor (60%) back on the updated world.
#
# Runs ON THE PI with sudo:  sudo bash /home/tphome/scripts/update/step8-quest-drops.sh
# Needs sql/custom/quest_drop_floor_60.sql from the guide copied next to it.
#
# The new server's first start ran hundreds of world-database updates (Step 7), and some of
# them rewrote loot tables, carrying our floor away. This script:
#   1. counts the quest drops below 60% (the rows the floor will raise);
#   2. saves the two loot tables whole, and writes a NEW rollback file with the exact current
#      value of every row it is about to raise (the August one is stale: sql/README.md);
#   3. tries the floor in a transaction it throws away, and applies it for real only if that
#      trial raised exactly the rows counted in 1 and left nothing below 60%;
#   4. restarts the worldserver so it loads the new chances (the console is off, Ch. 10),
#      and waits for "ready...".
# If nothing is below 60%, it changes nothing and says so. Ends with OK.
set -euo pipefail

ROOT=${ROOT:-/mnt/nvme}
DIST=$ROOT/azerothcore-wotlk/env/dist
KEEP=$ROOT/update-2026-12-old/quest-drops        # beside the other way-back pieces
DB=${DB:-acore_world}
FLOOR=60
WAIT_MIN=${WAIT_MIN:-15}
TABLES=(creature_loot_template gameobject_loot_template)

if [ "${TEST:-}" != yes ]; then
  [ "$(id -u)" -eq 0 ] || { echo "Run it with sudo: sudo bash $0"; exit 1; }
fi
owner="${SUDO_USER:-tphome}"
here="$(cd "$(dirname "$0")" && pwd)"
stamp=$(date +%Y%m%d-%H%M%S)
mkdir -p "$here/logs"
log="$here/logs/step8-quest-drops-$stamp.log"
exec > >(tee "$log") 2>&1
ln -sfn "$(basename "$log")" "$here/logs/step8-quest-drops-latest.log"
trap '[ "$(id -u)" -eq 0 ] && chown -R "$owner:" "$here/logs" || true' EXIT

changed=0
stop() {
  echo
  echo "STOP: $*"
  if [ "$changed" = 1 ]; then
    echo "The floor IS in the database. Paste this log to Auren. To take it off again:"
    echo "  sudo mysql $DB < $KEEP/rollback_quest_drop_floor_$stamp.sql"
  else
    echo "This run changed nothing in the database."
  fi
  echo "Realm now: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)."
  exit 1
}
trap 'stop "a command failed unexpectedly (line $LINENO of $(basename "$0"))"' ERR
active() { systemctl is-active "$1" 2>/dev/null || true; }
q() { mysql -N -B "$DB" -e "$1"; }
below() { q "SELECT COUNT(*) FROM $1 WHERE QuestRequired=1 AND GroupId=0 AND Chance>0 AND Chance<$FLOOR"; }

echo "Step 8 — the quest-item drop floor · $(date '+%F %T')"
echo "Log: $log"

echo; echo "== 1. Measure (nothing changes yet)"
sqlfile="$here/quest_drop_floor_60.sql"
[ -s "$sqlfile" ] || stop "$sqlfile is missing (copy sql/custom/quest_drop_floor_60.sql from the guide next to this script)"
grep -q "SET Chance = $FLOOR" "$sqlfile" || stop "$sqlfile does not set Chance = $FLOOR"
[ "$(active azerothcore-worldserver)" = active ] || stop "the worldserver is not running (Step 7 leaves it running)"
declare -A n
total=0
for t in "${TABLES[@]}"; do
  n[$t]=$(below "$t")
  quest=$(q "SELECT COUNT(*) FROM $t WHERE QuestRequired=1")
  echo "  $t: ${n[$t]} quest drops below $FLOOR% (of $quest quest drops)"
  total=$(( total + ${n[$t]} ))
done
if [ "$total" = 0 ]; then
  echo; echo "Nothing is below $FLOOR%: the floor is already in place. Nothing changed."
  echo "OK"; exit 0
fi

echo; echo "== 2. The way back, written before anything changes"
mkdir -p "$KEEP"
mysqldump --single-transaction "$DB" "${TABLES[@]}" | gzip > "$KEEP/loot-tables-before-$stamp.sql.gz"
gzip -t "$KEEP/loot-tables-before-$stamp.sql.gz"
echo "  both loot tables, whole: $KEEP/loot-tables-before-$stamp.sql.gz ($(du -h "$KEEP/loot-tables-before-$stamp.sql.gz" | cut -f1))"
rb="$KEEP/rollback_quest_drop_floor_$stamp.sql"
{
  echo "-- Rollback of the 60% quest-drop floor, as applied $(date '+%F %T') after the 2026-12 update."
  echo "-- One UPDATE per raised row, with the value it had just before. Apply: sudo mysql $DB < this file"
  for t in "${TABLES[@]}"; do
    q "SELECT CONCAT('UPDATE $DB.$t SET Chance=', Chance, ' WHERE Entry=', Entry, ' AND Item=', Item,
       ' AND Reference=', Reference, ' AND GroupId=0;')
       FROM $t WHERE QuestRequired=1 AND GroupId=0 AND Chance>0 AND Chance<$FLOOR ORDER BY Entry, Item"
  done
} > "$rb"
lines=$(grep -c '^UPDATE' "$rb")
[ "$lines" = "$total" ] || stop "the rollback file has $lines rows, the count was $total"
echo "  rollback, one line per row to be raised: $rb ($lines rows)"

echo; echo "== 3. Apply the floor (a trial first, kept only if the counts agree)"
# The guide's own file, the two UPDATEs and nothing else.
floor_sql=$(sed -n '/^UPDATE/,/;/p' "$sqlfile")
at_floor="(SELECT COUNT(*) FROM creature_loot_template WHERE QuestRequired=1 AND GroupId=0 AND Chance=$FLOOR)
        + (SELECT COUNT(*) FROM gameobject_loot_template WHERE QuestRequired=1 AND GroupId=0 AND Chance=$FLOOR)"
left_sql="(SELECT COUNT(*) FROM creature_loot_template WHERE QuestRequired=1 AND GroupId=0 AND Chance>0 AND Chance<$FLOOR)
        + (SELECT COUNT(*) FROM gameobject_loot_template WHERE QuestRequired=1 AND GroupId=0 AND Chance>0 AND Chance<$FLOOR)"
# Trial: inside a transaction that is never committed, so it is undone when the session ends.
trial=$(mysql -N -B "$DB" <<SQL
SELECT $at_floor INTO @before;
START TRANSACTION;
$floor_sql
SELECT $at_floor - @before, $left_sql;
ROLLBACK;
SQL
)
read -r raised left <<< "$trial"
echo "  trial: $raised rows would rise to $FLOOR%, $left would stay below"
[ "$raised" = "$total" ] && [ "$left" = 0 ] || stop "the trial does not match the count of $total (nothing kept)"
mysql "$DB" <<SQL
START TRANSACTION;
$floor_sql
COMMIT;
SQL
changed=1
for t in "${TABLES[@]}"; do
  left=$(below "$t")
  echo "  $t: ${n[$t]} raised to $FLOOR%, $left left below"
  [ "$left" = 0 ] || stop "$t still has $left quest drops below $FLOOR%"
done

echo; echo "== 4. Restart the worldserver so it loads the new chances"
started=$(date +%s)
before=$(systemctl show -p InvocationID --value azerothcore-worldserver)
systemctl restart azerothcore-worldserver
ready=0
while [ $(( $(date +%s) - started )) -lt $(( WAIT_MIN * 60 )) ]; do
  sleep 10
  now=$(systemctl show -p InvocationID --value azerothcore-worldserver)
  if [ "$now" != "$before" ] && [ "$(stat -c %Y "$DIST/bin/Server.log" 2>/dev/null || echo 0)" -ge "$started" ] \
     && grep -q 'ready\.\.\.' "$DIST/bin/Server.log" 2>/dev/null; then ready=1; break; fi
  [ "$(active azerothcore-worldserver)" = failed ] && break
  echo "  $(date +%T) still starting"
done
[ "$ready" = 1 ] || { tail -20 "$DIST/bin/Server.log" 2>/dev/null || true; stop "the worldserver did not get to \"ready...\" after the restart"; }
echo "  ready after $(( $(date +%s) - started )) s"
echo "  realm: authserver $(active azerothcore-authserver), worldserver $(active azerothcore-worldserver)"
echo "  Errors.log: $(cat "$DIST/bin/Errors.log" 2>/dev/null | wc -l) lines"
echo
echo "The way back: sudo mysql $DB < $rb"
echo "OK"

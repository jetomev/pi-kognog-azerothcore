#!/usr/bin/env bash
# Update, Step 1 — backup and a way back. Changes nothing in the running realm.
#
#   1. Writes down every version in use (core, modules, programs).
#   2. Runs the nightly database dump now, and checks each file reads cleanly.
#   3. Builds a "rollback kit": the running programs, settings, service files and
#      today's four dumps, copied aside and checked file by file.
#   4. Proves the backup can be read back: restores the auth and characters dumps
#      into a throw-away database, compares it with the live one, then removes it.
#
# Usage, on the Pi:  sudo bash ~/scripts/update/step1-backup.sh
# Runs as root (the dump and the throw-away database use MySQL's root login over
# the local socket; no password is stored anywhere). Ends with OK, or says why not.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run it with sudo: sudo bash $0"; exit 1; }
owner="${SUDO_USER:-tphome}"
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$here/logs"
log="$here/logs/step1-backup-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee "$log") 2>&1
ln -sfn "$(basename "$log")" "$here/logs/step1-backup-latest.log"
created=0
cleanup() {
  # Only ever drops the throw-away database this run created itself.
  if [ "$created" = 1 ]; then mysql -e "DROP DATABASE IF EXISTS \`acore_restoretest\`" || true; fi
  chown -R "$owner:" "$here/logs"
}
trap cleanup EXIT

ac=/mnt/nvme/azerothcore-wotlk
dist=$ac/env/dist
kit=/mnt/nvme/update-2026-12-kit
scratch=acore_restoretest
fail() { echo "FAIL: $*"; exit 1; }

echo "Step 1 — backup and a way back · $(date '+%F %T')"
for p in "$dist/bin/worldserver" "$dist/bin/authserver" "$dist/etc" /usr/local/bin/acore-backup.sh; do
  [ -e "$p" ] || fail "$p is missing; nothing was changed."
done
if [ -e "$kit" ] && [ "${FORCE:-}" != yes ]; then
  fail "a rollback kit already exists at $kit. Nothing was changed. (FORCE=yes makes a new one beside it.)"
fi
[ -e "$kit" ] && kit="$kit-$(date +%H%M%S)"
mysql -N -e "SHOW DATABASES LIKE '$scratch'" | grep -q . \
  && fail "a database called $scratch already exists. Nothing was changed."

echo; echo "== 1. Versions in use"
mkdir -p "$kit"/{bin,etc,systemd,dumps}
{
  echo "Recorded $(date '+%F %T') by step1-backup.sh"
  for r in "$ac" "$ac"/modules/*/; do
    [ -e "$r/.git" ] || continue
    printf '%-45s %s %s\n' "$(basename "$r")" \
      "$(git -c safe.directory='*' -C "$r" rev-parse HEAD)" \
      "$(git -c safe.directory='*' -C "$r" branch --show-current)"
  done
  echo
  sha256sum "$dist/bin/worldserver" "$dist/bin/authserver"
} | tee "$kit/versions.txt"

echo; echo "== 2. Database dump, now"
/usr/local/bin/acore-backup.sh
stamp="$(ls -t /mnt/nvme/backups/mysql/acore_world-*.sql.gz | head -1 | sed 's/.*acore_world-\(.*\)\.sql\.gz/\1/')"
for db in acore_auth acore_characters acore_world acore_playerbots; do
  f=/mnt/nvme/backups/mysql/$db-$stamp.sql.gz
  [ -s "$f" ] || fail "$f is missing or empty."
  [ -n "$(find "$f" -mmin -15)" ] || fail "$f is older than 15 minutes; the dump did not run now."
  gzip -t "$f" || fail "$f does not read cleanly."
  cp "$f" "$kit/dumps/"
  echo "  $db: $(du -h "$f" | cut -f1), reads cleanly"
done

echo; echo "== 3. Rollback kit: $kit"
cp -a "$dist/bin/." "$kit/bin/"
cp -a "$dist/etc/." "$kit/etc/"
cp -a /etc/systemd/system/azerothcore-authserver.service \
      /etc/systemd/system/azerothcore-worldserver.service \
      /etc/systemd/system/azerothcore-worldserver.service.d \
      /etc/systemd/system/mysql.service.d "$kit/systemd/"
(cd "$kit" && find bin etc systemd dumps -type f -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
# Check every copy against its original.
for f in bin/worldserver bin/authserver etc/worldserver.conf etc/modules/playerbots.conf; do
  cmp -s "$dist/$f" "$kit/$f" || fail "$kit/$f is not identical to the original."
done
(cd "$kit" && sha256sum -c --quiet SHA256SUMS) || fail "the kit's checksums do not match."
echo "  $(wc -l < "$kit/SHA256SUMS") files copied and checked ($(du -sh "$kit" | cut -f1))"

echo; echo "== 4. Can the backup be read back? (throw-away database $scratch)"
mysql -e "CREATE DATABASE \`$scratch\`"; created=1
for db in acore_auth acore_characters; do
  gunzip -c "$kit/dumps/$db-$stamp.sql.gz" | mysql "$scratch"
  live_tables=$(mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$db'")
  test_tables=$(mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$scratch'")
  case $db in
    acore_auth)       t=account ;;
    acore_characters) t=characters ;;
  esac
  live_rows=$(mysql -N -e "SELECT COUNT(*) FROM \`$db\`.\`$t\`")
  test_rows=$(mysql -N -e "SELECT COUNT(*) FROM \`$scratch\`.\`$t\`")
  echo "  $db: tables $test_tables restored / $live_tables live · $t rows $test_rows restored / $live_rows live"
  [ "$test_tables" = "$live_tables" ] && [ "$test_rows" = "$live_rows" ] \
    || fail "the restored $db does not match the live one."
  # Empty the throw-away database before the next dump goes in.
  mysql -e "DROP DATABASE \`$scratch\`; CREATE DATABASE \`$scratch\`"
done
mysql -e "DROP DATABASE \`$scratch\`"; created=0
echo "  restore test passed; throw-away database removed"

chown -R "$owner:" "$kit"
echo; echo "Realm still running: $(systemctl is-active azerothcore-authserver) / $(systemctl is-active azerothcore-worldserver)"
echo "Space left on the NVMe: $(df -h /mnt/nvme | awk 'NR==2{print $4}')"
echo "OK"

#!/usr/bin/env bash
# step5-settings.sh — Step 5 of the update: carry our settings over to the new settings files.
#
# Runs ON THE PI, as your normal user (no sudo). Takes a second.
#
# What it does NOT touch: the running realm. Its settings in env/dist/etc stay exactly as
# they are (the script fingerprints them before and after to prove it).
#
# What it does, for every settings file:
#   1. MEASURES what we changed: every setting in our live .conf that differs from the
#      default file it was made from (the old .conf.dist next to it);
#   2. finds where each one lives in the NEW default file (Step 4 installed those into the
#      staging folder), following the renames listed below;
#   3. STOPS if any of our changes has no home in the new files: nothing is written then;
#   4. writes the new .conf into the staging folder: the new default file, with only our
#      settings changed, so every new default and every new comment comes along.
#
# The level-brackets module is gone (mod-playerbots has it built in now). For its settings
# the rule is "keep the bots behaving as they do today": each one is carried whenever our
# value differs from the built-in default, which switches the built-in one on with our ranges.
#
# Safe to run again: an earlier result in the staging folder is moved aside, not deleted.
set -euo pipefail

LIVE_ETC=${LIVE_ETC:-/mnt/nvme/azerothcore-wotlk/env/dist/etc}
NEW_ETC=${NEW_ETC:-/mnt/nvme/update-2026-12-stage/mnt/nvme/azerothcore-wotlk/env/dist/etc}
LOGDIR=${LOGDIR:-$HOME/scripts/update/logs}
STAMP=$(date +%Y%m%d-%H%M%S)
LOG="$LOGDIR/step5-settings-$STAMP.log"
mkdir -p "$LOGDIR"
exec > >(tee "$LOG") 2>&1
ln -sf "$LOG" "$LOGDIR/step5-settings-latest.log"

die() { echo "STOP: $*"; echo "Nothing was written."; exit 1; }

echo "Step 5: our settings onto the new settings files — $(date)"
echo "Log: $LOG"
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not with sudo"
[ -f "$LIVE_ETC/worldserver.conf" ] || die "no live settings in $LIVE_ETC"
[ -f "$NEW_ETC/worldserver.conf.dist" ] || die "no new default files in $NEW_ETC: run Step 4 first"

BEFORE=$(cd "$LIVE_ETC" && find . -type f -name '*.conf*' | sort | xargs sha256sum)

STAMP="$STAMP" LIVE_ETC="$LIVE_ETC" NEW_ETC="$NEW_ETC" python3 - <<'PY'
import os, re, sys
LIVE, NEW, STAMP = os.environ["LIVE_ETC"], os.environ["NEW_ETC"], os.environ["STAMP"]
KEY = re.compile(r'^\s*([A-Za-z][\w.]*)\s*=\s*(.*?)\s*$')

# live file -> (new file, rename rule, policy)
#   policy "ours": carry only what we changed from the old default; take every new default.
#   policy "keep": the file is gone; carry whatever differs from the new built-in default.
FILES = {
    "authserver.conf":                          ("authserver.conf", None, "ours"),
    "worldserver.conf":                         ("worldserver.conf", None, "ours"),
    "modules/playerbots.conf":                  ("modules/playerbots.conf", ("AiPlayerbot.", "Playerbots."), "ours"),
    "modules/mod_player_bot_level_brackets.conf": ("modules/playerbots.conf", ("BotLevelBrackets.", "Playerbots.LevelBrackets."), "keep"),
    "modules/duelreset.conf":                   ("modules/duelreset.conf", None, "ours"),
    "modules/mod_learnspells.conf":             ("modules/mod_learnspells.conf", None, "ours"),
    "modules/mod-quest-loot-party.conf":        ("modules/mod-quest-loot-party.conf", None, "ours"),
    "modules/mod_rndbot_sync.conf":             ("modules/mod_rndbot_sync.conf", None, "ours"),
    "modules/SoloLfg.conf":                     ("modules/SoloLfg.conf", None, "ours"),
}
# Settings of the gone level-brackets module with no built-in equivalent, left behind on purpose.
LEFT_BEHIND = {"BotLevelBrackets.FullDebugMode", "BotLevelBrackets.LiteDebugMode",
               "BotLevelBrackets.GuildTrackerUpdateFrequency"}

def parse(path):
    d = {}
    with open(path, errors="replace") as f:
        for line in f:
            m = KEY.match(line)
            if m: d[m.group(1)] = m.group(2)
    return d

def mask(k, v):
    return "(hidden)" if re.search(r"DatabaseInfo|Pass|Token|Secret", k, re.I) else v

# Every live .conf must be in the list, so a new module's settings are never forgotten.
live_confs = sorted(os.path.relpath(os.path.join(r, f), LIVE)
                    for r, _, fs in os.walk(LIVE) for f in fs if f.endswith(".conf"))
unknown = [c for c in live_confs if c not in FILES]
if unknown:
    print("STOP: settings files the script does not know:", ", ".join(unknown)); sys.exit(1)

plan, problems, left = {}, [], []
for live_name, (new_name, rename, policy) in FILES.items():
    live = parse(os.path.join(LIVE, live_name))
    old_dist = parse(os.path.join(LIVE, live_name + ".dist"))
    new_dist = parse(os.path.join(NEW, new_name + ".dist"))
    for k, v in live.items():
        if policy == "ours" and old_dist.get(k) == v:
            continue                                  # not changed by us
        nk = k.replace(rename[0], rename[1], 1) if rename and k.startswith(rename[0]) else k
        if nk not in new_dist:
            if k in LEFT_BEHIND: left.append(f"{k} = {v}")
            else: problems.append(f"{live_name}: {k} = {mask(k, v)} has no place in {new_name}")
            continue
        if policy == "keep" and new_dist[nk] == v:
            continue                                  # the built-in default already matches
        plan.setdefault(new_name, []).append((nk, v, f"{live_name}: {k}", old_dist.get(k), new_dist[nk]))

if problems:
    print("STOP: some of our settings have no home in the new files:")
    for p in problems: print("  " + p)
    sys.exit(1)

print("\nOur settings, and where they go:")
for new_name, items in plan.items():
    for nk, v, came_from, od, nd in items:
        print(f"  {new_name:28} {nk} = {mask(nk, v)}")
        print(f"  {'':28}   from {came_from} (old default {mask(nk, od) if od is not None else '-'}, new default {mask(nk, nd)})")
if left:
    print("\nLeft behind on purpose (the level-brackets module is gone, no built-in equivalent):")
    for l in left: print("  " + l)

# Write: every new .conf = its new .conf.dist with our settings changed.
targets = sorted({n for n, _, _ in FILES.values()})
for new_name in targets:
    src, dst = os.path.join(NEW, new_name + ".dist"), os.path.join(NEW, new_name)
    want = {nk: v for nk, v, *_ in plan.get(new_name, [])}
    done, out = set(), []
    with open(src, errors="replace") as f:
        for line in f:
            m = KEY.match(line)
            if m and m.group(1) in want:
                if m.group(1) in done:
                    print(f"STOP: {m.group(1)} appears twice in {src}"); sys.exit(1)
                line = f"{m.group(1)} = {want[m.group(1)]}\n"; done.add(m.group(1))
            out.append(line)
    if set(want) - done:
        print(f"STOP: could not place {sorted(set(want) - done)} in {dst}"); sys.exit(1)
    if os.path.exists(dst):
        os.rename(dst, f"{dst}.before-{STAMP}")
    with open(dst, "w") as f: f.writelines(out)

# Check: each new .conf differs from its new default in exactly our settings, and has them.
print("\nCheck of the files written:")
bad = False
for new_name in targets:
    got, dist = parse(os.path.join(NEW, new_name)), parse(os.path.join(NEW, new_name + ".dist"))
    want = {nk: v for nk, v, *_ in plan.get(new_name, [])}
    diff = {k for k in dist if got.get(k) != dist[k]} | (set(got) - set(dist))
    ok = diff == {k for k in want if want[k] != dist.get(k)} and all(got.get(k) == v for k, v in want.items())
    bad |= not ok
    print(f"  {'ok ' if ok else 'BAD'} {new_name}: {len(got)} settings, {len(diff)} changed from the new default")
if bad:
    print("STOP: a file written does not match the plan"); sys.exit(1)
PY

AFTER=$(cd "$LIVE_ETC" && find . -type f -name '*.conf*' | sort | xargs sha256sum)
[ "$BEFORE" = "$AFTER" ] || { echo "STOP: the live settings changed while this ran (they should not have)"; exit 1; }
echo
echo "The live settings in $LIVE_ETC are unchanged (same fingerprints as before)."
echo "New settings are ready in $NEW_ETC; Step 7 puts them in place."
echo OK

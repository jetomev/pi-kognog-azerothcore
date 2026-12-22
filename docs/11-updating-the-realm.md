# <img src="assets/icons/license.png" class="nk-title-icon" alt=""> Chapter 11 — Updating the realm

> ✅ **Done, December 2026.** This chapter follows a real update of this realm, done
> December 20–21, 2026, after five months without one. Every part went in only after it ran
> on the Pi and worked, and the realm passed its play test on the new version. One part is
> left on purpose: the clean-up (Part J) waits a week, so that the way back stays one command
> away while the new version proves itself. The whole story is in
> [issue #4](https://github.com/jetomev/pi-kognog-azerothcore/issues/4).

AzerothCore, the Playerbots module and the other modules all keep moving. Bug fixes, better
bots and new features land every week. This chapter brings a running realm up to date
**without losing a single account, character or bot**, and with a way back at every step.

## What this is

An update has three parts:

1. **A way back.** Before anything changes, save the databases, the running programs and
   their settings, and prove the saved copy can actually be read back.
2. **Build beside the running server.** The new code is downloaded and compiled while the
   realm keeps running, so players notice nothing.
3. **The switch.** A short stop (15 to 30 minutes) to put the new programs in place, after
   which the server updates its own databases on first start.

## Why it matters

An update touches the databases, and the databases are your characters. A backup that was
never read back is a hope, not a backup. And if the new build misbehaves, you want to be
back on the old one in minutes, not rebuilding from memory.

## Before you start

- Chapters 00–10 complete: the realm runs as services and the nightly backup from
  Chapter 10 (`/usr/local/bin/acore-backup.sh`) is installed.
- A copy of this guide's repository on your desktop (`git clone
  https://github.com/jetomev/pi-kognog-azerothcore`), for the scripts.
- At least 10 GB free on the NVMe.

---

## Part A — A way back (backup and a proven restore)

One script does all of it:
[`scripts/update/step1-backup.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step1-backup.sh).
It:

- writes down the exact version of the core and every module, and a fingerprint (checksum)
  of the two server programs;
- runs your nightly backup right now, then checks each of the four dumps exists, is fresh
  and is not damaged;
- copies the server programs, their settings and the service files into one folder,
  `/mnt/nvme/update-2026-12-kit`, with a checksum for every file;
- loads the account and character dumps into a temporary database, compares the number of
  tables and rows with the live ones, then deletes the temporary database.

The realm **keeps running** the whole time. The script refuses to run without `sudo`, and
refuses to overwrite a rollback folder that already exists.

### 1. Copy the script to the Pi

**On your desktop**, from inside the repository folder:

```
ssh tphome@192.168.1.220 mkdir -p scripts/update
```

```
scp scripts/update/step1-backup.sh tphome@192.168.1.220:scripts/update/
```

### 2. Run it

**On your desktop** (it connects to the Pi and asks for the Pi user's password for `sudo`):

```
ssh -t tphome@192.168.1.220 sudo bash /home/tphome/scripts/update/step1-backup.sh
```

Write the Pi's path out in full, as above. If you write `~/scripts/...` instead, your
*desktop* replaces the `~` with its own home folder before the command reaches the Pi, and
the script is not found. (If you are already SSH'd into the Pi, `sudo bash
~/scripts/update/step1-backup.sh` is fine.)

It takes **under a minute** on a realm this size (ours: 103 accounts, 1,003 characters
including the bots, a 76 MB world dump).

### ✅ Checkpoint

The output ends like this (your numbers will differ):

```
== 4. Can the backup be read back? (throw-away database acore_restoretest)
  acore_auth: tables 22 restored / 22 live · account rows 103 restored / 103 live
  acore_characters: tables 112 restored / 112 live · characters rows 1003 restored / 1003 live
  restore test passed; throw-away database removed

Realm still running: active / active
Space left on the NVMe: 99G
OK
```

The "restored" and "live" numbers must match on both lines, and the last line must be
`OK`. A full log is kept in `~/scripts/update/logs/` on the Pi.

You can check the rollback folder yourself at any time, **on the Pi**:

```
cd /mnt/nvme/update-2026-12-kit && sha256sum -c --quiet SHA256SUMS && echo all files intact
```

### ⚠ If it went wrong

- **`No such file or directory`** for the script: the `~` problem above. Write the full
  path, `/home/tphome/scripts/update/step1-backup.sh`.
- **"Run it with sudo"**: you left out `sudo`. Nothing was changed.
- **"already exists"**: a rollback folder from an earlier run is there. Look inside it before
  doing anything. To keep it and make a second one, run with `sudo FORCE=yes bash ...`; the
  new folder gets the time added to its name.
- **"does not match the live one"**: the dump did not restore completely. Stop here: do not
  update until a fresh run passes. The temporary database is removed either way.

---

## Part B — New path-finding maps (on your desktop)

### What this is

Bots and creatures find their way around using **path-finding maps** (`mmaps`): a mesh of
the walkable ground, built from the `maps` and `vmaps` you extracted in Chapter 01. The
mesh has a **format version**, and the server only accepts its own. Between July and
December 2026 the Playerbots core moved from **version 19 to version 20**, so the old
`mmaps` must be rebuilt with the new code's generator. (The `maps` and `vmaps` did not
change format; they are reused as they are.)

This is done **on your desktop**, because a desktop builds it many times faster than the Pi.
Nothing touches the Pi in this part, and the realm keeps running.

### 1. Get the new code, at the exact version you will build on the Pi

**On your desktop.** Pin the same core commit you will build in Part C (ours: `020e207d7`,
the `Playerbot` branch on 12/15/2026):

```
mkdir -p ~/azerothcore-update-2026-12 && cd ~/azerothcore-update-2026-12
```

```
git clone --filter=blob:none --branch Playerbot https://github.com/mod-playerbots/azerothcore-wotlk.git fork
```

```
cd fork && git checkout 020e207d7
```

Check it is the new format: `grep "define MMAP_VERSION" src/common/Collision/Maps/MapDefines.h`
should print `20`.

### 2. Build only the map generator

```
mkdir build && cd build
```

```
cmake .. -DTOOLS_BUILD=maps-only -DAPPS_BUILD=none -DSCRIPTS=none -DNOJEM=1 -DCMAKE_BUILD_TYPE=Release
```

```
make -j$(nproc) mmaps_generator
```

Seconds on a 16-core desktop (ours: 17 s). It ends with `Built target mmaps_generator`.

### 3. A fresh workspace with your extracted maps

Copy the `maps` and `vmaps` folders from your Chapter 01 extraction (ours lived in
`~/azeroth-extract`), plus the new generator and **its** settings file:

```
mkdir -p ~/azerothcore-update-2026-12/extract && cd ~/azerothcore-update-2026-12/extract
```

```
cp -a ~/azeroth-extract/maps ~/azeroth-extract/vmaps .
```

```
cp ../fork/build/src/tools/mmaps_generator ../fork/src/tools/mmaps_generator/mmaps-config.yaml .
```

```
cp mmaps-config.yaml mmaps-config.upstream.yaml && mkdir mmaps
```

### 4. Generate

```
./mmaps_generator --threads $(( $(nproc) - 1 )) 2>&1 | tee ../mmaps-gen.log
```

About **11 minutes** on 16 cores. It ends with `Finished. MMAPS were built in ...`.

### 5. Rebuild the pieces it skipped

The new default settings trace the ground in much finer detail, and on the busiest pieces
of the world the mesh goes over the generator's hard limit. It then **skips that piece**
without failing. Count them:

```
grep -c "Too many vertices" ../mmaps-gen.log
```

We had **33**. Give those pieces the older, looser setting with
[`scripts/update/mmaps-fix-too-big.py`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/mmaps-fix-too-big.py)
(copy it from the repository), then run the generator again; it only builds what is missing:

```
python3 mmaps-fix-too-big.py ../mmaps-gen.log mmaps-config.yaml
```

```
./mmaps_generator --threads $(( $(nproc) - 1 )) 2>&1 | tee ../mmaps-gen-2.log
```

About 20 seconds. Our finished settings file is kept as
[`scripts/update/mmaps-config-2026-12.yaml`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/mmaps-config-2026-12.yaml)
for comparison.

### ✅ Checkpoint

```
grep -c "Too many vertices" ../mmaps-gen-2.log
```

prints `0`, and every piece is format 20:

```
for f in mmaps/*.mmtile; do od -An -tu4 -j8 -N4 "$f"; done | sort | uniq -c
```

prints a single line: the number of pieces, then `20` (ours: `3683 20`). Compare the count
with the old set on the Pi (`ls /mnt/nvme/azerothcore-wotlk/env/dist/data/mmaps/*.mmtile | wc -l`,
ours: 3,682). The new set should have **at least as many**: ours has every old piece plus one
more, in Utgarde Keep.

Expect the new set to be **about three times bigger** (ours: 6.0 GB, the old one 2.1 GB),
because of the finer detail. Check you have the room on the Pi's NVMe before Part E.

Last, write down a checksum of every piece, so the copy to the Pi can be checked in Part E:

```
(cd mmaps && sha256sum *) > mmaps.SHA256SUMS
```

### ⚠ If it went wrong

- **`Too many vertices!`, and fewer pieces than the old set**: step 5. If you add the
  overrides by hand, the log prints a piece as `[X,Y]` but the settings file wants `"Y,X"`;
  get it backwards and the same pieces fail again. See
  [Troubleshooting](TROUBLESHOOTING.md#chapter-11--updating-the-realm).
- **The server's log says a piece `was built with generator v19, expected v20`** (or the
  other way round): the generator came from a different core than the server. Build both
  from the same commit. (This is the server's own message, read from its code; we did not
  hit it, because we built both from `020e207d7`.)

## Part C — The new code (on the Pi, beside the running server)

### What this is

The server is built from **source code** (the human-readable program text) kept in
`/mnt/nvme/azerothcore-wotlk` and its `modules/` folder. The realm does **not** run from
that text: it runs the programs already built from it, in `env/dist`. So the source can be
moved to the new versions while the realm keeps running, and nothing changes in the game
until the new programs are built (next) and switched in (Part F).

[`scripts/update/step3-code.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step3-code.sh)
moves the core and each module to its **pinned** version, the exact one you tested in
Part B, not "whatever is newest today". For every piece it:

- **stops if the folder has changes of your own**, which would be lost;
- **tags the old version** as `pre-update-2026-12`, so going back is one command;
- downloads the new history and checks the pinned version is really on GitHub;
- checks **every** piece before it moves **any** of them;
- moves forward, and stops if the move is not a plain step forward, unless that piece is
  listed as having its history rewritten upstream (ours: `mod-rndbot-sync`, whose author
  rewrote it; the "old" change on the Pi is the same change under an older name).

It needs **no `sudo`**: the source folder belongs to your normal user. If you update to
different versions, change the `PINS` list at the top of the script first. Modules that
had nothing new (ours: `mod-learn-spells`, `mod-solo-lfg`) are left out and stay as they are.

Two of our modules changed their place in the list during the build (next part), and the
script above already has both changes:

- **`mod-duel-reset`** is pinned to `36970cda9` (12/08), not its newest `04cabd874` (12/20).
  The newest one was written for the main AzerothCore, whose spell-cooldown code differs
  from the Playerbots edition we run, and two of its lines do not compile against it.
- **`mod-player-bot-level-brackets`** is **gone**. `mod-playerbots` took it in as a
  built-in feature in August 2026 (settings named `Playerbots.LevelBrackets.*`), and the
  separate module no longer compiles against it. Move its folder out of `modules/` (not
  deleted, so it can come back), **on the Pi**:

```
mkdir -p /mnt/nvme/update-2026-12-aside && mv /mnt/nvme/azerothcore-wotlk/modules/mod-player-bot-level-brackets /mnt/nvme/update-2026-12-aside/
```

  The built-in one ships switched **off**; Part D switches it on with your old ranges.

### 1. Copy the script to the Pi

**On your desktop**, from inside the repository folder:

```
scp scripts/update/step3-code.sh tphome@192.168.1.220:scripts/update/
```

### 2. Run it

**On your desktop** (no password needed beyond your SSH login):

```
ssh tphome@192.168.1.220 bash /home/tphome/scripts/update/step3-code.sh
```

About 10 seconds for us. It keeps a log in `~/scripts/update/logs/` on the Pi.

### ✅ Checkpoint

It ends with a summary and `OK`. Ours:

```
Summary:
  .                                        ceeb3116e -> 020e207d7
  modules/mod-playerbots                   3fa1c1e49 -> 43b4ac648
  modules/mod-rndbot-sync                  64d2bb38a -> c58707392
  modules/mod-duel-reset                   e994acd09 -> 36970cda9
  modules/mod-quest-loot-party             6f073c1be -> c3955915c
The realm was not touched: its programs are the ones already built in env/dist.
To go back: git -C <folder> checkout -B <branch> pre-update-2026-12
OK
```

And the realm is still up (both lines say `active`), **on the Pi**:

```
systemctl is-active azerothcore-worldserver azerothcore-authserver
```

Running the script a second time is safe: every piece says it is already there, and it
ends in `OK` again.

### ⚠ If it went wrong

- **`STOP: ... has local changes`**: you (or a module's install step) edited a file in that
  folder. See what with the `git -C ... status` the message prints. Nothing was moved; keep
  the change somewhere safe, undo it, and run the script again.
- **`STOP: ... is not a step forward`**: GitHub's history for that piece no longer contains
  the version on your Pi. Look at what changed before listing it in `REWRITTEN`; nothing was
  moved.
- **To go back to the old code**, for any one piece, **on the Pi** (the branch is
  `Playerbot` for the core, `master` or `main` for a module, as the script's `PINS` list says):

```
git -C /mnt/nvme/azerothcore-wotlk/modules/mod-duel-reset checkout -B master pre-update-2026-12
```

*Proven on a test copy before it ran on the Pi: a local change stops it with nothing
tagged or moved, an unlisted rewritten piece stops it with nothing moved, a second run is
harmless, and the go-back command above returns a piece to its old version.*

The new programs are built from this code next.

### 3. Build the new programs, beside the running ones

[`scripts/update/step4-build.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step4-build.sh)
builds the new server into its **own** folders while the realm keeps running:

- the work goes into `build-2026-12` (next to July's `build`), and the finished programs
  into a staging folder, `/mnt/nvme/update-2026-12-stage`, **not** into `env/dist`;
- it uses July's settings from Chapter 5 (clang, Release, modules built in), so the new
  programs still read their settings from `env/dist/etc` when they are switched in;
- it marks itself **kill-me-first** for the Pi's out-of-memory guard and runs at the
  lowest priority, so if memory ever runs short the build dies, not the realm, and the
  players don't feel it. It writes down free memory every 30 seconds;
- it uses 3 of the Pi's 4 cores, leaving one for the realm;
- it notes the fingerprints of the running programs before it starts and checks them
  again at the end, so you know it did not touch them.

No `sudo`. It takes over an hour, so it runs inside `screen` (a terminal that keeps going
after you disconnect). If it stops, fix the cause and run it again: it picks up where it
stopped instead of starting over.

**On your desktop**, copy it over and start it:

```
scp scripts/update/step4-build.sh tphome@192.168.1.220:scripts/update/
```

```
ssh tphome@192.168.1.220 screen -dmS step4 bash /home/tphome/scripts/update/step4-build.sh
```

To look in on it at any time, **on your desktop**:

```
ssh tphome@192.168.1.220 tail -3 /home/tphome/scripts/update/logs/step4-build-latest.log
```

For us it took **about 2 hours 10 minutes** of building in all (three runs, see below),
with 3 cores at the lowest priority beside a running realm. Free memory never went below
about 8 GB of 16, and the Pi never touched its swap.

### ✅ Checkpoint

The log ends like this (ours):

```
Built in 101 min 24 s.
Installed into /mnt/nvme/update-2026-12-stage/mnt/nvme/azerothcore-wotlk/env/dist
New worldserver says: AzerothCore rev. 020e207d73eb 2026-12-15 14:58:09 -0800 (Playerbot branch) (Unix, Release, Static)
The running programs are unchanged (same fingerprints as before).
Realm services: active active
Memory during the build: lowest available 7973 MB
OK
```

The `rev.` must start with the core version you pinned. The realm is still running the old
programs; they are switched in Part F.

### ⚠ If it went wrong

- **A module does not compile** (`error:` in the build, and the script stops with `the
  build failed after N min`): a module's newest version no longer fits the core. Ours had
  two, and each one cost a restart:
    - `DuelReset.cpp ... member reference base type 'const unsigned int'`: the module's
      newest version was written for the main AzerothCore. Fix: pin the version before it
      (`36970cda9`), move the module there, and run the script again.
    - `mod-player-bot-level-brackets.cpp ... no member named 'equipAndSpecPersistence' in
      'PlayerbotAIConfig'`: the module is now built into `mod-playerbots`. Fix: move its
      folder aside (the command in "What this is" above) and run the script again.

    Both are written into the scripts already; you should not meet them with the pinned
    versions. **Lesson:** check that every module compiles against the new core *before*
    starting a build this long. We found both one at a time, an hour apart.
- **`STOP: the source is at ..., not 020e207d7`**: Step 3 (above) did not run, or ran
  with other pins. Nothing was built.
- **`STOP: only N GB free`**: the build needs about 15 GB on `/mnt/nvme`.

*Proven on the Pi on 12/20/2026: the wrong-version guard stops it with no folders made;
two module stops were fixed and the run resumed where it stopped; the finished build
reports the pinned version, and the running programs kept their fingerprints throughout.*

## Part D — Carrying your settings over (on the Pi, not live yet)

### What this is

Every program and module reads its settings from a `.conf` file in `env/dist/etc`. Each
one was made in Chapters 5–9 by copying a **default file** (`.conf.dist`) and changing a
few lines. The new version comes with **new default files**: new settings, new comments,
some settings renamed. The safe way across is to start from the new default files and
put **only your own changes** back in, so you get every new default and lose nothing of
yours.

[`scripts/update/step5-settings.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step5-settings.sh)
does that, for every settings file:

- it **measures** what you changed: every setting in your live `.conf` that differs from
  the old default file next to it. You don't have to remember what you changed in July;
- it finds where each one lives in the new default files, following the renames
  (`mod-playerbots` changed its settings from `AiPlayerbot.` to `Playerbots.`);
- it **stops, writing nothing,** if any of your changes has no home in the new files, or if
  there is a settings file it does not know about;
- it writes the new `.conf` files **into the staging folder** from Part C, beside the new
  programs. The live settings are fingerprinted before and after, to prove they were not
  touched.

The level-brackets module is gone (Part C). Its settings move into `mod-playerbots`'s own
file (`Playerbots.LevelBrackets.*`), with one twist: the built-in one ships switched
**off**, so the script carries every bracket setting whose value differs from the built-in
default. For us that was only the on-switch: the ranges were already the same, number for
number.

No `sudo`. Takes a second.

### 1. Copy the script to the Pi and run it

**On your desktop**:

```
scp scripts/update/step5-settings.sh tphome@192.168.1.220:scripts/update/
```

```
ssh tphome@192.168.1.220 bash /home/tphome/scripts/update/step5-settings.sh
```

### ✅ Checkpoint

It lists every setting it carried, where it came from, and the old and new defaults, then
checks each file it wrote. Ours (we changed very little in July):

```
Our settings, and where they go:
  worldserver.conf             DataDir = "/mnt/nvme/azerothcore-wotlk/env/dist/data"
  worldserver.conf             Console.Enable = 0
  modules/playerbots.conf      Playerbots.MinRandomBots = 20
  modules/playerbots.conf      Playerbots.MaxRandomBots = 40
  modules/playerbots.conf      Playerbots.LevelBrackets.Enabled = 1

Left behind on purpose (the level-brackets module is gone, no built-in equivalent):
  BotLevelBrackets.FullDebugMode = 0
  BotLevelBrackets.LiteDebugMode = 0
  BotLevelBrackets.GuildTrackerUpdateFrequency = 600

Check of the files written:
  ok  modules/playerbots.conf: 897 settings, 3 changed from the new default
  ok  worldserver.conf: 608 settings, 2 changed from the new default
  ...
The live settings in /mnt/nvme/azerothcore-wotlk/env/dist/etc are unchanged (same fingerprints as before).
OK
```

Your list will be different if you changed other settings; that is the point of measuring.
To see the changes yourself, **on the Pi**, compare a new file with its new default
(one line out, one line in, for each of your settings):

```
diff /mnt/nvme/update-2026-12-stage/mnt/nvme/azerothcore-wotlk/env/dist/etc/modules/playerbots.conf.dist /mnt/nvme/update-2026-12-stage/mnt/nvme/azerothcore-wotlk/env/dist/etc/modules/playerbots.conf
```

**Worth knowing before you switch:** a few defaults changed under us, on settings we never
touched. None of them worried us, but read the list for yours: in `worldserver.conf`,
`DungeonFinder.OptionsMask` 5 → 7, `DisconnectToleranceInterval` 0 → 60,
`Channel.RestrictedLfg` 1 → 0; in `playerbots.conf`, `AutoGreaterBlessings` 1 → 2 and the
odds of each Paladin talent spec. The new features we saw (`ResetBotLevel`, crossrealm
`Cluster`, `CAIS`) all ship switched off.

### ⚠ If it went wrong

- **`STOP: some of our settings have no home in the new files`**: a setting you changed was
  renamed or removed upstream. Look it up in the new `.conf.dist` (search for the part of
  the name after the dot), and add the rename to the `FILES` list in the script, or decide
  to let it go. Nothing was written.
- **`STOP: settings files the script does not know`**: you have a module we don't. Add its
  file to the `FILES` list. Nothing was written.
- **Running it again** is safe: the earlier result in the staging folder is moved aside as
  `.conf.before-<date>`, not deleted.

*Proven on a copy of our settings on the desktop before it ran on the Pi: the result
differs from the new defaults in exactly our five lines; a second run is harmless; a made-up
change with no home in the new files and a made-up unknown module each stop it with
nothing written. On the Pi 12/21/2026: OK, the live settings' fingerprints unchanged, both
services active.*

The new settings go live with the new programs in Part F.

---

## Part E — The new maps onto the Pi (beside the old ones, not live yet)

### What this is

The path-finding maps you built in Part B are on your desktop. This part copies them to the
Pi, into the same staging folder as the new programs and settings, and checks **every file**
against the fingerprint list (checksums) you wrote at the end of Part B. A map file damaged
in the copy would not show up as an error; it would show up as bots walking into walls in
one corner of the world, weeks later. The fingerprints make it show up now.

The script runs **on your desktop** and needs no `sudo`. It:

1. checks the desktop copy first (every file against its fingerprint), so you never copy a
   broken file;
2. copies with `rsync` at the Pi's lowest priority, so the running realm doesn't feel it,
   comparing each file's **contents**, not only its size and date;
3. has the Pi count the files and check every one against the same fingerprint list;
4. checks that the realm's own maps were not touched, and that both services still run.

It ends with `OK`. Running it again is safe: it only sends what is missing or different.

### 1. Run it

**On your desktop**, from the guide's folder (it expects the Part B workspace in
`~/azerothcore-update-2026-12/extract`; change `EXTRACT=` if yours is elsewhere):

```
scripts/update/step6-mmaps.sh
```

About 6 GB goes over the network: a little over a minute on a wired home network, and a
couple more minutes for both machines to check every file.

### ✅ Checkpoint

The script ends like this (ours, 12/21/2026):

```
sent 6,379,127,117 bytes  received 71,881 bytes  89,219,566.41 bytes/sec
Copied in 71 s.
The Pi checks every file...
3781 files on the Pi
Pi copy intact: every file matches its fingerprint.
The realm's own maps in /mnt/nvme/azerothcore-wotlk/env/dist/data/mmaps are unchanged.
Realm services: active active
OK
```

The file count is yours: it must match the number of lines in your `mmaps.SHA256SUMS`.
The new maps take about 6 GB on the Pi, next to the old 2 GB; the old ones are moved aside
in Part F, not deleted.

### ⚠ If it went wrong

- **`STOP: a map file on the desktop is damaged`**: a file in your workspace changed since
  Part B (the line above it names the file, ending `FAILED`). Rebuild that tile (Part B,
  step 5) and write the fingerprints again. Nothing was copied.
- **`STOP: ... files in mmaps/ but ... in the list`**: the workspace and the fingerprint list
  disagree. Write the list again (end of Part B). Nothing was copied.
- **`STOP: the copy did not finish`** (the network dropped, the Pi rebooted): run the script
  again; it carries on where it stopped.
- **`STOP: the Pi's copy does not match`**: run the script again. It compares contents, so it
  sends the damaged or missing file again and checks once more.
- **`Permission denied (publickey)`**: the script uses `tphome@192.168.1.220`. If your SSH
  login to the Pi goes through a name in `~/.ssh/config`, use that: `PI=yourname
  scripts/update/step6-mmaps.sh`.

*Proven 12/21/2026 in both directions: the first run copied 3,781 files in 71 s and every
one matched on the Pi. Then we damaged one byte of one copied tile on the Pi on purpose,
keeping its size and date, so a quick copy would have missed it. The Pi's check said
`FAILED`; a second run sent only that file (about 148 KB) and ended `OK`. The realm kept
running throughout.*

---

## Part F — The switch (and the way back)

### What this is

Everything new is waiting in the staging folder: programs (Part C), settings (Part D),
path-finding maps (Part E). This part swaps them in. The realm goes **offline**, the old
pieces are **moved aside** (never deleted), the new ones take their place, and the new
server starts. On its first start it **updates your databases** to the new version by
itself, from the update files in the source folder.

That last part is the one-way door: once the new server has updated the databases, the old
server can't use them. So the way back is a second script that puts **everything** back:
programs, settings, maps, the source code, and the databases as they were the moment the
realm stopped.

[`scripts/update/step7-switch.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step7-switch.sh)
does the switch, in six sections:

1. **Checks, changing nothing**: every staged piece is there, the staged programs report the
   new version, the live ones are the ones in the rollback kit (Part A), the source code is
   at the new version, every live settings file has its new one. Any miss stops it here,
   with the realm still running.
2. **Stops the realm.**
3. **Dumps all four databases** with the realm stopped, checks each dump reads cleanly, and
   keeps a copy with the old pieces. This is the way back.
4. **Moves the old programs, settings and maps aside** into
   `/mnt/nvme/update-2026-12-old`, and moves the new ones in.
5. **Starts the new realm** and watches it until it says `ready`. If it crashes, it stops it
   (so it doesn't restart in a loop), shows the last lines of its log, and stops.
6. **Reports** what the new server said: how many database updates it applied, and its
   version.

[`scripts/update/step7-rollback.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step7-rollback.sh)
is the way back. It checks first that every old piece and every dump is there, and that the
source folders can go back to the commits in the kit's `versions.txt` (Part A). Then it stops
the realm, dumps the **failed** databases too (so the cause can be found afterwards), moves
the new pieces into `/mnt/nvme/update-2026-12-failed-<date>`, puts the old ones back,
returns the source code and modules to their old commits, reloads the four databases from
the dumps, and starts the old realm.

⚠ **Don't restart the old server between Part C and this part.** The source folder already
holds the new code (Part C), and the server reads its database updates from there. An old
server restarting now would try to apply the new updates to itself.

Both need `sudo`. The realm is down for a few minutes (ours: 2½); plan for half an hour in
case it needs looking at.

### 1. Copy both scripts to the Pi

**On your desktop**:

```
scp scripts/update/step7-switch.sh scripts/update/step7-rollback.sh tphome@192.168.1.220:scripts/update/
```

### 2. Run the switch

**On your desktop** (it logs into the Pi and runs there; `-t` lets `sudo` ask for the
password):

```
ssh -t tphome@192.168.1.220 sudo bash /home/tphome/scripts/update/step7-switch.sh
```

Keep the window open until it finishes. If the connection drops halfway, don't run it
again: read the log in `/home/tphome/scripts/update/logs/step7-switch-latest.log` first.

### ✅ Checkpoint

Ours, 12/21/2026 (shortened):

```
== 1. Checks (nothing changes yet)
  staging: new programs, settings and 3781 map files present
  staged programs report 020e207d73eb
  the live programs are the ones in the rollback kit
  the source code (which holds the database updates) is at 020e207d73eb
  every live settings file has its new one (level brackets: built in now)
  realm now: authserver active, worldserver active
== 2. Stopping the realm
== 3. Database dump, with the realm stopped (the way back)
  acore_auth: 24K, reads cleanly
  acore_characters: 3.4M, reads cleanly
  acore_world: 76M, reads cleanly
  acore_playerbots: 18M, reads cleanly
== 4. Old pieces aside, new pieces in
  the programs in place are the staged ones (fingerprints match)
== 5. Starting the new realm
  authserver up
  worldserver starting; it brings the databases up to date first (can take a while)
  ready after 2 min 36 s
== 6. What the new server said
  database update files applied: 658
  >> Auth database is up-to-date! Containing 18 new and 9 archived updates.
  AzerothCore rev. 020e207d73eb ... (Playerbot branch) ... (worldserver-daemon) ready...
  Errors.log: 0 lines (Step 9 reads them)
  realm: authserver active, worldserver active
OK
```

The new server's log (`/mnt/nvme/azerothcore-wotlk/env/dist/bin/Server.log`) has one line per
database; ours applied 12 updates to the characters, 633 to the world and 14 to the bots.
Find yours **on the Pi**:

```
grep -A1 "^Updating" /mnt/nvme/azerothcore-wotlk/env/dist/bin/Server.log
```

### ⚠ If it went wrong

The script always ends by saying whether the realm is up or down.

- **A `STOP` in section 1**: nothing was changed, the realm is still running. The line names
  what is missing; it is from Parts C–E.
- **`STOP: the new worldserver crashed while starting`** (or did not get to `ready` in
  45 minutes): the realm is down; the last lines of the log are printed above the STOP. Go
  back with the rollback:

  ```
  ssh -t tphome@192.168.1.220 sudo bash /home/tphome/scripts/update/step7-rollback.sh
  ```

  It ends with the **old** server's version and `OK`. The failed attempt is kept in
  `/mnt/nvme/update-2026-12-failed-<date>`, its databases included, for finding the cause.
- **`STOP: /mnt/nvme/update-2026-12-old already exists`**: a switch already ran. Read its log;
  if it failed, roll back first.
- **`Permission denied (publickey)`**: your SSH login to the Pi goes through a name in
  `~/.ssh/config`; use that name instead of `tphome@192.168.1.220`.

*Proven before it ran on the Pi, on a made-up copy of the Pi on the desktop (the same
folders, fake programs, fake services and database): a clean switch; a clean rollback
(programs, settings, maps, source code, modules and databases back); a staged file missing
(stops in section 1, nothing changed); the new server crashing on start (stops it, says the
realm is down, prints the rollback); a rollback after that crash; a rollback with a module
folder changed by hand (stops before touching anything); a second rollback (stops: nothing
to roll back). On the Pi 12/21/2026: the switch, OK in 3 minutes, 20 bots logged in, error
log empty. **The rollback has not run on the real Pi**: we didn't need it.*

---

## Part G — Our own database changes, back on top

### What this is

The new server's first start (Part F) ran hundreds of world-database updates. Some of them
rewrite loot tables, so any change you made to the world database yourself can be quietly
carried away. Ours is the **quest-item drop floor** from [`sql/custom/`](https://github.com/jetomev/pi-kognog-azerothcore/tree/main/sql):
every quest item that dropped less than 60% of the time drops 60% of the time. If you made
no changes of your own, skip this part.

[`scripts/update/step8-quest-drops.sh`](https://github.com/jetomev/pi-kognog-azerothcore/blob/main/scripts/update/step8-quest-drops.sh)
puts it back, carefully:

1. **counts** the quest drops below 60% now, changing nothing. If there are none, it stops
   there: the floor is already in place;
2. **saves the way back first**: both loot tables whole, and a new undo file with the exact
   current chance of every row it is about to raise. The old undo file doesn't describe
   today's values any more (`sql/README.md` warns about this);
3. **tries the floor in a transaction and throws it away**, then applies it for real only
   if the trial raised exactly the rows it counted and left none below 60%;
4. **restarts the worldserver** so it loads the new chances (with the console off,
   Chapter 10, there is no `.reload` without logging in as a GM). The realm blinks for about
   a minute: make sure nobody is playing.

It uses the guide's own `quest_drop_floor_60.sql`, copied next to it. `sudo`, because it
logs into MySQL as root.

### 1. Copy the script and the SQL file to the Pi

**On your desktop**:

```
scp scripts/update/step8-quest-drops.sh sql/custom/quest_drop_floor_60.sql tphome@192.168.1.220:scripts/update/
```

### 2. Run it

**On your desktop**:

```
ssh -t tphome@192.168.1.220 sudo bash /home/tphome/scripts/update/step8-quest-drops.sh
```

### ✅ Checkpoint

Ours, 12/21/2026:

```
== 1. Measure (nothing changes yet)
  creature_loot_template: 1 quest drops below 60% (of 5726 quest drops)
  gameobject_loot_template: 0 quest drops below 60% (of 762 quest drops)
== 2. The way back, written before anything changes
  both loot tables, whole: /mnt/nvme/update-2026-12-old/quest-drops/loot-tables-before-20261221-185815.sql.gz (1.3M)
  rollback, one line per row to be raised: ... (1 rows)
== 3. Apply the floor (a trial first, kept only if the counts agree)
  trial: 1 rows would rise to 60%, 0 would stay below
  creature_loot_template: 1 raised to 60%, 0 left below
  gameobject_loot_template: 0 raised to 60%, 0 left below
== 4. Restart the worldserver so it loads the new chances
  ready after 72 s
  realm: authserver active, worldserver active
OK
```

One row, out of 6,488 quest drops. Five months of updates had carried away almost nothing:
the one was the **Scourge Curio** from the **Flesheating Ghoul** in Icecrown, set to 33% by
an upstream fix in November. Your count depends on how long you waited between updates;
the script doesn't care whether it is 1 or 1,600.

### ⚠ If it went wrong

- **`STOP: ... quest_drop_floor_60.sql is missing`**: copy it next to the script (step 1).
  Nothing was changed.
- **`STOP: the trial does not match the count`**: something else is changing the loot
  tables, or the SQL file was edited. Nothing was kept; paste the log to someone who can
  read it before trying again.
- **`STOP: the worldserver did not get to "ready..."`**: the floor is in, the server didn't
  come back. The way back is printed (`sudo mysql acore_world < .../rollback_...sql`);
  then start the server again with `sudo systemctl start azerothcore-worldserver` and read
  `Errors.log`.

*Proven on a made-up database on the desktop before it ran on the Pi: a clean run, the floor
already in place (nothing changed), a trial that raised too many rows, a trial that left
rows below 60% (both stopped with nothing kept), a floor that did not take, a server that
did not come back, and the SQL file missing. Not run against a real MySQL on the desktop.
On the Pi 12/21/2026: OK, one row raised, the server back in 72 s, error log empty. The
undo file is in the guide as `sql/custom/rollback_quest_drop_floor_20261221.sql`.*

---

## Part H — Health checks

### What this is

The server is up; this part asks it how it is doing before you log in. Five questions, all
answered by reading, nothing changed and nothing restarted: is it the new version, are both
services steady, what went into the error log, are the bots online, and did the path-finding
maps load without complaint. Give the server **ten minutes** after its last start first: some
complaints only show up once the world starts loading areas, and the bots log in over the
first minutes.

All of this runs **on the Pi**, without `sudo`. The logs live with the programs:

```
cd /mnt/nvme/azerothcore-wotlk/env/dist/bin
```

### 1. The version

```
./worldserver --version
```

It should print the new revision, the one Part B pinned (ours: `AzerothCore rev.
020e207d73eb ... (Playerbot branch)`). Run `./authserver --version` too; same revision.

### 2. Both services, steady

```
systemctl show azerothcore-worldserver azerothcore-authserver -p ActiveState,NRestarts
```

Both `ActiveState=active` and both `NRestarts=0`. A number above 0 means the server crashed
and systemd started it again: the realm *looks* up, but something is wrong. Read
`Server.log`'s last lines before going on.

### 3. The error log, compared with the old one

```
sort Errors.log | uniq -c
```

An empty error log is not the goal; AzerothCore always has a few complaints about its own
world data. The question is **whether the update brought new ones**. The old server's error
log was moved aside with the old programs in Part F; compare them:

```
sort /mnt/nvme/update-2026-12-old/bin/Errors.log | uniq -c
```

Ours: the new log had **2 lines**, the old one **36**. The two new lines (a creature in
the Ghostlands, *Eye of Dar'Khan*, without a patrol path) were already in the old log, word
for word. The other 34, scripted creatures trying to say a line of text that doesn't exist,
are gone: fixed upstream in the five months between. Nothing new.

Then the general log, for anything that says error, failure or warning:

```
grep -icE "error|fail|warn|crash" Server.log
```

Ours: `0`.

### 4. The bots

```
grep "logged in" Playerbots.log | tail -1
```

Ours: `36/36 Bot Mumti logged in`, every bot the server picked came online. How many it
picks changes at every start, somewhere between the two numbers in
`../etc/modules/playerbots.conf` (`Playerbots.MinRandomBots = 20`,
`Playerbots.MaxRandomBots = 40`): the old server had picked 28 at its last start, the new
one 20 at its first and 36 after Part G's restart. Anything inside that range, all logged
in, is the bot count as before.

### 5. The path-finding maps

The maps from Parts A and E are read when the world needs them, and they only show up in the
logs when something is wrong (`MMAP` lines, or a version that does not match). So the check is
that they are switched on and that nothing complained:

```
grep -nE "^MoveMaps.Enable|^vmap.enableLOS" ../etc/worldserver.conf
grep -ciE "mmap|navmesh" Server.log Errors.log Playerbots.log
```

You should see `MoveMaps.Enable = 1` and `vmap.enableLOS = 1`, then `0` for each log.
Whether the bots really walk *around* walls is something only playing shows: that is the
play test, next.

### ✅ Checkpoint

Ours, 12/21/2026, 7 minutes after Part G's restart:

```
worldserver / authserver: AzerothCore rev. 020e207d73eb (Playerbot branch)
both services: active, NRestarts=0, ports 3724 and 8085 listening
Errors.log: 2 lines (both in the old log too; the old log had 36)
Server.log: 0 lines with error, fail, warn or crash
bots: 36/36 logged in (range 20–40; the old server had 28)
path-finding maps: switched on, 3,781 files in place, 0 complaints
the Pi: 7.3 of 15 GB memory in use, load about 1.1, 92 GB free on the NVMe
nightly backup timer: still set for 04:00
```

### ⚠ If it went wrong

- **`NRestarts` above 0**: the server is crashing and coming back. `Server.log` is rewritten
  at every start, so it shows the *last* start; `journalctl -u azerothcore-worldserver -n 50`
  shows the crash. If it keeps happening, Part F's rollback script puts the old realm back.
- **New lines in `Errors.log`** that the old log doesn't have: note the creature or quest
  they name. One odd creature is not a reason to roll back; play the area it is in during
  the play test and see whether it matters.
- **`MMAP` lines in the logs**, especially about a version: the maps from Part A don't match
  the server. Check that Part E's copy finished (3,781 files in `../data/mmaps`) and that the
  maps were made with the *new* core's `mmaps_generator`.
- **Fewer bots than `MinRandomBots`**: wait ten minutes, they log in over time. Still short?
  Read `Playerbots.log` for the bots that did not make it.

---

## Part I — The play test

### What this is

Everything so far was read from logs. This part is the one that counts: you log in and
play. Four things to see with your own eyes, because no log shows them:

1. Your bot party **follows** you.
2. The bots **fight** with you.
3. A **quest item drops** (any quest that has you loot something from a creature).
4. The bots walk **around** walls and buildings, not through them: that is the new
   path-finding maps from Parts A and E at work. A town or a cave shows it best.

Ten or fifteen minutes is enough. Nothing on the server changes.

### 1. Play

**On your desktop**, start the game the way Chapter 08 set it up:

```
~/Games/ChromieCraft_3.3.5a/play-wotlk.sh
```

### 2. Read the logs afterwards

**On the Pi**, the same checks as Part H, now with a real session behind them:

```
cd /mnt/nvme/azerothcore-wotlk/env/dist/bin
systemctl show azerothcore-worldserver -p NRestarts
sort Errors.log | uniq -c
grep -ciE "mmap|navmesh" Server.log Errors.log Playerbots.log
```

`NRestarts=0`, no new lines in `Errors.log`, and `0` path-finding complaints.

`Playerbots.log` will have many lines ending in `FAILED` (`A:follow - FAILED`,
`Can cast spell failed`). That is the bots thinking out loud: an action they considered and
skipped because it didn't apply right then. The old server wrote the same lines; ours had
about ten times more of them before the update.

### ✅ Checkpoint

Ours, 12/21/2026: Balih played about 20 minutes (8:10 to 8:32 PM) with his bot party, who
fought the Stonetusk Boars of Elwynn Forest with him. They followed, fought, a quest item dropped, they walked around walls. His words: *"yeap, all
good!"* Afterwards, on the Pi: `NRestarts=0` on both services, `Errors.log` still the same
2 old lines, 0 path-finding complaints, 0 errors in `Server.log`.

### ⚠ If it went wrong

- **The game opens small and blurry, and the mouse does nothing.** That is the client, not
  the update: it happened to us, and the fix is two lines in the game's settings file.
  See [Troubleshooting](TROUBLESHOOTING.md#the-game-opens-small-and-blurry-and-the-mouse-does-nothing).
- **The bots walk through walls**, or stand still when you move: the path-finding maps are
  not being used. Re-check Part H step 5, and that Part E's copy holds 3,781 files.
- **No quest item drops after many kills**: check Part G's floor is in place (its script
  says `already in place` when run again, and changes nothing).
- **Something is badly wrong and you want the old realm back**: Part F's rollback script.
  Run it before you clean anything up; it needs the old pieces kept aside.

---

## Still to come

- **Part J — Cleaning up** (planned for December 28, 2026, a week after the switch). The
  update left about 2.5 GB beside the realm in `/mnt/nvme/update-2026-12-*`: the old
  programs, the old path-finding maps, the old settings, and copies of the databases from
  before the update. Until Part J, **keep all of it**: the rollback in Part F needs it, and
  the old maps exist nowhere else. The plan for that day: keep the "before" database copies,
  the old settings and the version list for good (about 100 MB, because the nightly backup
  forgets anything older than 8 days), and remove the rest, only if the realm is up and
  steady on the new version. It goes in here once it has run.

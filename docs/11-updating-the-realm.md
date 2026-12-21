# <img src="assets/icons/license.png" class="nk-title-icon" alt=""> Chapter 11 — Updating the realm

> 🚧 **Being written as we do it.** This chapter follows a real update of this realm, done in
> December 2026 after five months without one. Each part goes in only after it ran on the Pi
> and worked. Parts not written yet are listed at the end. Progress is tracked in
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

## Still to come

These parts are written as each one is done and proven:

- **Part B** — New path-finding maps (the files that keep bots from walking through walls
  changed format, and must be rebuilt).
- **Part C** — Downloading and building the new code beside the running server.
- **Part D** — Carrying your settings over.
- **Part E** — The switch, and how to roll back.
- **Part F** — Re-applying custom database changes, health checks and a play test.

# pi-kognog-azerothcore — the list

**Updated after every step.** This is the handoff between sessions: what is next, what is
waiting, what was just done. Every fix or feature also gets a GitHub issue, opened with a full
explanation and closed with one.

The guide itself (Chapters 00–10) is complete and was proven by wiping the Pi and rebuilding it
from the text. What is left is optional chapters, modules and upkeep.

---

## 2026-12-20 · The WOW | Game Server & Client room takes over
This project now has its own room (opened 12/20/2026 on Javier's word to the Chief of Staff).
The room owns the game server software (authserver, worldserver, Playerbots, modules, the game
databases, configs, rebuilds) and the client on the desktop. The Pi itself (hardware, Ubuntu,
network, disks) stays with the IT Manager room. Questions and steps for Javier go on the Home
Desk, never in the chat.

**Health check, Sun 12/20/2026 ~7:20 PM (read-only, all green):**
- Pi `tpgaming01`: up 3 days 9 h; authserver, worldserver and MySQL 8.0.46 all running (realm up
  since Fri 12/18 06:05). NVMe 15 % used, SD card 10 %, 9.6 GB memory free
- Server: `mod-playerbots/azerothcore-wotlk` at `ceeb3116e` (2026-07-24) in
  `/mnt/nvme/azerothcore-wotlk`; modules: playerbots (2026-07-18), player-bot-level-brackets,
  rndbot-sync, quest-loot-party, solo-lfg, learn-spells, duel-reset. Nothing updated since July
- Backups: `acore-backup.timer` dumped all four databases at 04:00 today (success, 8 days kept,
  32 files). IT's off-box copy to tphome01 (restic, `homelab/infra/home/realm-backup/`) ran at
  04:30 (success); its weekly check ran at 05:30 (success)
- Client: `~/Games/ChromieCraft_3.3.5a/` present, Wine 11.23 (Staging), menu entry
  `World_of_Warcraft_Pi5.desktop`. The live `play-wotlk.sh` starts **`Wow-HD.exe`** (an HD-models
  exe); the guide's copy starts `Wow.exe`. Not a bug, but the guide doesn't cover the HD exe

**Taken over from IT:**
- [ ] `scripts/pull-backups.sh` (IT's backlog line): it would re-create `~/Backups/tpgaming01-mysql`,
      archived 12/13. Nothing schedules it, and the realm's off-box copy is now IT's nightly restic
      job, so this desktop doesn't need it. The guide still teaches it to readers (optional
      off-box backups chapter), so it stays in the repo. To decide: retire the desktop's own copy
      in `~/Games/ChromieCraft_3.3.5a/` (move aside), and say in the chapter that a restic job is
      the stronger option

**Update check, 12/20 ~7:35 PM (read-only, compared on GitHub; nothing changed on the Pi):**
- Core `mod-playerbots/azerothcore-wotlk` (Playerbot branch): **1,978 commits behind** (installed
  07/24, latest 12/15), with hundreds of database update files among them
- `mod-playerbots`: **324 behind** (installed 07/18, latest 12/15). These two move together
- `mod-rndbot-sync`: 10 behind, and has **1 local change** not upstream (check what before any update)
- `mod-duel-reset` 7 behind (pushed today) · `mod-player-bot-level-brackets` 4 · `mod-quest-loot-party` 1
- `mod-learn-spells`, `mod-solo-lfg`: up to date
- Pi system packages: ~40 waiting, none of them MySQL or build tools (that's IT's)
- [x] The update plan (Javier asked 12/20): `research/2026-12-update-plan.md`, issue #4, 11 steps.
      Found: path-finding maps must be regenerated (mmaps v19 → v20), playerbots settings renamed
- [x] Javier's go for the plan, in chat 12/20 ("let's go!"); wow-02 closed
- [x] Step 1, backup and a way back: Balih ran it 12/20 7:48 PM, OK in 38 s; kit at `/mnt/nvme/update-2026-12-kit` (checksums re-checked), restore test 103/103 accounts, 1003/1003 characters; wow-03 closed. Guide chapter 11 started (Part A)
- [x] Step 2, new path-finding maps (mmaps v20) built on the desktop: 3,683 pieces, all v20, 6.0 GB; 33 too-big pieces fixed with `scripts/update/mmaps-fix-too-big.py`. Guide chapter 11 Part B written
- [x] Step 3, the new code onto the Pi: `scripts/update/step3-code.sh`, run by Auren 12/20 8:43 PM, OK in 10 s; all six pieces at their pinned versions, old ones tagged `pre-update-2026-12`; realm stayed up. Guide Part C (the code)
- [x] Step 4, build the new server beside the running one · OK 12/21 00:04, 101 min (130 min across 3 runs). Staged in /mnt/nvme/update-2026-12-stage, rev 020e207d73eb, live programs unchanged. duel-reset re-pinned to 36970cda9, level-brackets dropped (aside in /mnt/nvme/update-2026-12-aside/), both Balih's yes.
- [ ] Add a module pre-compile check to step4-build.sh (both module stops would have shown in seconds).
- [x] Step 5, our settings onto the new settings files · OK 12/21 00:23. scripts/update/step5-settings.sh measured 4 changes of ours + switched on the built-in level brackets (ranges already identical). New .conf files in the staging etc; live settings untouched.
- [x] Step 6, the new path-finding maps onto the Pi · OK 12/21 17:43. scripts/update/step6-mmaps.sh copied 3,781 files (6 GB) in 71 s into the staging data/mmaps, every file matched on the Pi, live maps untouched. Failing direction proven: one byte damaged on the Pi → FAILED → re-run sent only that tile → OK. Chapter 11 Part E.
- [x] Step 7, the switch · OK 12/21 18:07, realm down 18:04:56 → ready 2 min 36 s after start. scripts/update/step7-switch.sh: dump with realm stopped (in /mnt/nvme/update-2026-12-old/dumps), old bin/etc/mmaps aside in /mnt/nvme/update-2026-12-old, new in. DB updates: chars 12, world 633, bots 14, auth current. Auren's check: NRestarts 0, ports 3724/8085 open, Errors.log 0, 20/20 bots in. Rollback (step7-rollback.sh) proven on the fake Pi only, not run on the real one. Chapter 11 Part F.
- [x] Step 8, quest-drop floor back on · OK 12/21 18:59. scripts/update/step8-quest-drops.sh: 1 row of 6,488 quest drops was below 60% (Scourge Curio 42108 from Flesheating Ghoul 31346, 33% since upstream 2026_11_19_04), raised; trial-then-commit; worldserver restarted, ready in 72 s, Errors.log 0. Undo: sql/custom/rollback_quest_drop_floor_20261221.sql; whole loot tables in /mnt/nvme/update-2026-12-old/quest-drops. Proven on a stub DB only (a real MySQL test on the desktop was blocked). Chapter 11 Part G.
- [x] Step 9 of #4, health checks (2026-12-21, read-only): rev 020e207d73eb on both, NRestarts 0, Errors.log 2 lines (Eye of Dar'Khan, also in the old log; old log had 36), Server.log 0 errors, 36/36 bots (old 28, range 20–40), MoveMaps on, 0 mmap complaints. Chapter 11 Part H.
- [x] Step 10 of #4, play test (2026-12-21, 20:30): Balih: "yeap, all good!" (follow, fight, quest drop, around walls). Pi after: NRestarts 0, Errors.log same 2 lines, 0 mmap. Client first came up at 1024x768 with a dead mouse: Config.wtf gxResolution/gxRefresh back to 2560x1440@144 (backup Config.wtf.bak-20261221-1024) fixed it; Troubleshooting entry. Chapter 11 Part I.
- [x] Step 11 of #4, the write-up (2026-12-21): older chapters fixed with dated notes (7787d11: AiPlayerbot.→Playerbots. in 07/09/handbook, mmaps v19→v20 and 6 GB in 01/06/07/08, level brackets built in), Chapter 11 marked done (c947153), site built, **#4 closed**.
- [ ] **On or after Dec 28:** clean up the update leftovers (#5, Desk card wow-04). Balih's yes 12/21: keep the pre-update dumps, old etc and versions for good (~100 MB, one folder), remove the old bin, old v19 mmaps (exist nowhere else) and duplicates (~2.4 GB); script gated on the realm up and steady on 020e207d73eb. Also the desktop's 8.3 GB ~/azerothcore-update-2026-12 (keep logs, too-big list). Then Chapter 11 Part J.

**Room to-do:**
- [x] Javier forgot his game password (12/20): reset with `scripts/reset-password.sh` (on the
      Pi, same as the repo's copy, no sudo) · done 12/20 7:25 PM, log OK, Balih back in the game; wow-01 closed
- [ ] Javier's items about the server and the client (coming through the Chief of Staff)
- [ ] The windowed-mode note for Troubleshooting (window vanishes under Wine's Wayland driver, 10/07)
- [ ] Decide whether the guide covers the HD-models exe, or the live launcher goes back to stock

## 2026-10-22 · The project's board
- [x] **A board for this project** (https://claude.ai/artifact/BPy5fEbyJT8hoavuRyrjS5): this TODO as a page beside the chat — calling the project opens it first (mindForge boards, `.board`). Ticks made on the page come back here

## Just done
- [x] **2026-10-07 · `play-wotlk.sh` picks Wine's Wayland driver on Sway too** (was Hyprland only). Through XWayland on Sway the pointer escaped the screen while turning the camera (hypeForge F-43, jetomev/forge-suite#25). The script, Chapter 08 and Troubleshooting updated; the live copy in `~/Games/ChromieCraft_3.3.5a/` too. **Proven 2026-10-07 19:40**: started from the launcher on Sway, full screen, the pointer stayed in the game (forge-suite#25 closed). Found: switching to windowed mode in-game under Wine's Wayland driver makes the window vanish while the game runs on → a Troubleshooting note to write

## Next up

- [ ] **Server Batch B: `mod-ah-bot-plus`** (NathanHandley). Check the fork carries AzerothCore
      commit `3f46e05` or later first; it needs a regular (non-bot) character as the auction-house
      character; only ever one auction-house module
- [ ] **Bot population experiment** (40 / ~200 / 500 bots, and how combat feels at each) → a
      "choosing your world's population" note in the guide
- [ ] **Optional chapter: Remote Play — Sharing the Realm** (Tailscale node sharing, client
      `realmlist`, one game account per player). Validated in a VM before it is written, like the
      rest of the guide. Two remote players are waiting on their side (Tailscale account, client)

## Waiting on Balih

- [ ] The two remote players: share the Pi from the Tailscale admin console, then their PCs and
      game accounts

## Ideas, not scheduled

- [x] The realm's backups joining the HomeLab restic chain (off-box copy) — done by IT on
      2026-11-02 (`homelab/infra/home/realm-backup/`), seen running 12/20
- [ ] The client's Hyprland window rule: one general rule for Wine games, instead of a per-machine
      rule (belongs to hypeForge, finding F-40)

## Done — most recent first

- [x] **2026-10-02 · `CLAUDE.md`**: the project rules for the AI co-author (names, the "only what was run" rule, who runs what on the Pi, writing and publishing), public on purpose
- [x] **#3 · 2026-10-01 · On Hyprland the camera spun by itself and menus stopped taking clicks.**
      `play-wotlk.sh` now uses Wine's own Wayland driver on Hyprland only; borderless window plus
      a full-screen window rule. Chapter 08 and a Troubleshooting entry. Played properly, from the
      terminal and from the desktop icon
- [x] **#2 · 2026-10-01 · Password reset without the console.** `scripts/reset-password.sh`
      writes a new SRP6 salt + verifier (same math as AzerothCore's own `account set password`),
      checks it against the database, and keeps the realm running. Used for real on the realm the
      same day; Troubleshooting entry rewritten
- [x] **#1 · 2026-08-31 · The realm stayed down after a MySQL restart.** A drop-in on
      `mysql.service` brings both realm services back (Chapter 10, Step 5)

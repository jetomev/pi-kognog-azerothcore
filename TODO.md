# pi-kognog-azerothcore — the list

**Open work only, newest first.** This is the handoff between sessions: the first items are the
next session's plan. Finished items move to `docs/DONE-YYYY-MM.md` (not on the site). Every fix
or feature also gets a GitHub issue, opened with a full explanation and closed with one.

The guide (Chapters 00–10) was proven by wiping the Pi and rebuilding it from the text; Chapter
11, updating the realm, was proven on the real update of December 2026 (issue #4, closed).
The room (WOW | Game Server & Client, since 12/20/2026) owns the server software and the
client; the Pi's hardware, Ubuntu and network stay with the IT Manager room.

---

## Next
- [ ] **On or after Dec 28:** clean up the update leftovers (#5, Desk card wow-04). Balih's yes 12/21: keep the pre-update dumps, old etc and versions for good (~100 MB, one folder), remove the old bin, old v19 mmaps (exist nowhere else) and duplicates (~2.4 GB); script gated on the realm up and steady on 020e207d73eb. Also the desktop's 8.3 GB ~/azerothcore-update-2026-12 (keep logs, too-big list). Then Chapter 11 Part J.
- [ ] Add a module pre-compile check to step4-build.sh (both module stops would have shown in seconds).

## Room to-do
- [ ] Javier's items about the server and the client (coming through the Chief of Staff)
- [ ] The windowed-mode note for Troubleshooting (window vanishes under Wine's Wayland driver, 10/07)
- [ ] Decide whether the guide covers the HD-models exe, or the live launcher goes back to stock
      (the live `play-wotlk.sh` starts `Wow-HD.exe`; the guide's copy starts `Wow.exe`)
- [ ] `scripts/pull-backups.sh` (taken over from IT): it would re-create `~/Backups/tpgaming01-mysql`,
      archived 12/13. Nothing schedules it, and the realm's off-box copy is now IT's nightly restic
      job, so this desktop doesn't need it. The guide still teaches it to readers (optional
      off-box backups chapter), so it stays in the repo. To decide: retire the desktop's own copy
      in `~/Games/ChromieCraft_3.3.5a/` (move aside), and say in the chapter that a restic job is
      the stronger option

## Next up (guide)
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
- [ ] The client's Hyprland window rule: one general rule for Wine games, instead of a per-machine
      rule (belongs to hypeForge, finding F-40)

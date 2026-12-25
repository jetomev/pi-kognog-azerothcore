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
- [ ] **On or after Dec 28:** clean up the update leftovers (#5, see "Waiting on Balih"). Balih's yes 12/21: keep the pre-update dumps, old etc and versions for good (~100 MB, one folder), remove the old bin, old v19 mmaps (exist nowhere else) and duplicates (~2.4 GB); script gated on the realm up and steady on 020e207d73eb. Also the desktop's 8.3 GB ~/azerothcore-update-2026-12 (keep logs, too-big list). Then Chapter 11 Part J. **Dec 24:** Balih said go on the Desk; held to the 28th, as the card promised. `scripts/update/step11-cleanup.sh` is written, tested on a made-up copy (it refuses when it should), and its look-only run passed on the Pi; the real run has not happened. It refuses before Dec 28. The desktop part is still by hand.
- [ ] **(#6) Voice packs for Outland and Northrend (client), installed 12/24, not heard in the game yet.**
      `AI_VoiceOverData_TBC` and `AI_VoiceOverData_Wrath` sit beside the Vanilla pack; downloads matched
      GitHub's checksums. The TBC pack ships 5 broken clips (quests 6502, 8325, 8476, 9677, 10024) and
      outranks Wrath, so those 5 lines are switched off in its `sound_length_table.lua` and Wrath's copy
      should play (original kept in the client folder as `AI_VoiceOverData_TBC-sound_length_table.lua.orig`).
      Test: a new Blood Elf, first quest = Wrath voice, turning it in = TBC voice. The Wrath pack also
      holds every quest line of the TBC pack: compare the voices, maybe TBC isn't needed (1.8 GB)
- [ ] **(#6) Then CompactRaidFrame 1.14 + `!!!ClassicAPI` 1.34 (client):** both zips opened and look clean,
      not installed; one add-on at a time
- [ ] **(#7) Server batch: `mod-aoe-loot` + `mod-ah-bot-plus`**, go-ahead 12/24. Both pass the pre-check
      against core 020e207d7; the auction bot's needed core commit `3f46e05` is in. Not built, not run.
      Decide in the same build: `mod-multibot-bridge` (the MultiBot add-on needs it) and the newer
      `mod-duel-reset` (04cabd87). Watch: aoe-loot changed a lot on 12/22-23, test it with bots and
      quest items beside quest-loot-party; ah-bot-plus needs a regular, never-played character, and
      its default of 15,000 items per auction house is a lot for a Pi, start lower
- [ ] **(#7) After that batch is proven:** `mod-transmog` (passes the pre-check), then the client's MultiBot
      and Auctionator
- [ ] **`mod-individual-progression`: talk first**, not a quick add
- [ ] Pre-check script written: `scripts/update/precheck-modules.sh` (4 modules in 75 s; it catches the
      retired level-brackets module with the real error). Left: call it from `step4-build.sh`.
      Its four test copies are still in `~/precheck` on the Pi, to delete after the server batch (#7)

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
- [ ] **Bot population experiment** (40 / ~200 / 500 bots, and how combat feels at each) → a
      "choosing your world's population" note in the guide
- [ ] **Optional chapter: Remote Play — Sharing the Realm** (Tailscale node sharing, client
      `realmlist`, one game account per player). Validated in a VM before it is written, like the
      rest of the guide. Two remote players are waiting on their side (Tailscale account, client)

## Waiting on Balih
- [ ] **On or after Mon Dec 28 — waiting for Javier:** will you run the clean-up of the old pieces left
      by the game server update? It keeps the pre-update copies for good and removes about 2.4 GB on
      the Pi. After it there is no going back to the old version. You said go on 12/24; what's left is
      your hand on the Pi's password. Auren hands over the one command in the chat that day (#5) [wow-04]
- [ ] The two remote players: share the Pi from the Tailscale admin console, then their PCs and
      game accounts

## Ideas, not scheduled
- [ ] The client's Hyprland window rule: one general rule for Wine games, instead of a per-machine
      rule (belongs to hypeForge, finding F-40)

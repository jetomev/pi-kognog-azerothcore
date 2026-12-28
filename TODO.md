# pi-kognog-azerothcore — the list

**Open work only, newest first.** This is the handoff between sessions: the first items are the
next session's plan. Finished items move to `docs/DONE-YYYY-MM.md` (not on the site). Every fix
or feature also gets a GitHub issue, opened with a full explanation and closed with one.

The guide (Chapters 00–10) was proven by wiping the Pi and rebuilding it from the text; Chapter
11, updating the realm, was proven on the real update of December 2026 (issue #4, closed).
The room (WOW | Game Server & Client, since 12/20/2026) owns the server software and the
client; the Pi's hardware, Ubuntu and network stay with the IT Manager room.

---

## Waiting on Balih
*Updated Sun 12/27/2026. Each line: what is needed from him, then Auren's pick. Numbered lines can be
answered by number. Nothing here moves until he calls.*

- [ ] **1. The clean-up, on or after Mon Dec 28 (#5) [wow-04].** Needed: his hand on the Pi's password.
      It keeps the pre-update copies for good, then removes about 2.4 GB; after it there is no going back
      to the old version. He said go on 12/24. Pick: run it. First Auren does the look-only run again, then
      hands over `ssh -t tpgaming01 sudo bash /home/tphome/scripts/update/step11-cleanup.sh`; the log must end in OK
- [ ] **2. Keep or drop the TBC voice pack (#6).** The voices play in the game: he made a new Blood Elf on
      12/27, talked to a quest giver and heard everything. Needed: which pack sounds better (same quest
      line in both), and whether he also turned the first quest in. Pick: if Wrath's is as good, drop
      the TBC pack (1.8 GB)
- [ ] **3. Two extras in the next server build (#7).** Needed: yes or no to each. `mod-multibot-bridge` (the
      MultiBot add-on he already approved can't work without it), pick: yes. The newer `mod-duel-reset`,
      pick: not now, fewer changes at once
- [ ] **4. A character for the auction bot (#7).** Needed: one new character he will never play, and its
      name, when the server batch starts. Pick: any race, on an account of its own
- [ ] **5. `mod-individual-progression`.** Needed: a talk before anything, it changes the whole game's pace.
      Not approved. Pick: leave it until #6 and #7 are proven
- [ ] **6. The HD game program.** Needed: a choice. His launcher starts `Wow-HD.exe`; the guide's copy starts
      the normal `Wow.exe`. Pick: he keeps HD, the guide stays on the normal one
- [ ] **7. The old backup script on the desktop** (`pull-backups.sh` in the game folder). Needed: a yes to move
      it aside. IT's nightly backup does that job now, and running it would re-create a folder archived on
      12/13. Pick: yes, move it aside; the guide keeps its copy, with a line that a restic job is stronger
- [ ] **8. The two remote players.** Needed: share the Pi from his Tailscale admin console (Tailscale = the
      private network that lets them in), then help with their PCs and game accounts. They also have to
      make their Tailscale account and get the client. Pick: after the clean-up
- [ ] **9. His own list for the server and the client.** Announced through the Chief of Staff, nothing has
      arrived yet. Needed: the items, told here directly

## Next
- [ ] **On or after Dec 28:** clean up the update leftovers (#5, see "Waiting on Balih"). Balih's yes 12/21: keep the pre-update dumps, old etc and versions for good (~100 MB, one folder), remove the old bin, old v19 mmaps (exist nowhere else) and duplicates (~2.4 GB); script gated on the realm up and steady on 020e207d73eb. Also the desktop's 8.3 GB ~/azerothcore-update-2026-12 (keep logs, too-big list). Then Chapter 11 Part J. **Dec 24:** Balih said go on the Desk; held to the 28th, as the card promised. `scripts/update/step11-cleanup.sh` is written, tested on a made-up copy (it refuses when it should), and its look-only run passed on the Pi; the real run has not happened. It refuses before Dec 28. The desktop part is still by hand.
- [ ] **(#6) Voice packs for Outland and Northrend (client), installed 12/24, heard in the game 12/27.**
      `AI_VoiceOverData_TBC` and `AI_VoiceOverData_Wrath` sit beside the Vanilla pack; downloads matched
      GitHub's checksums. The TBC pack ships 5 broken clips (quests 6502, 8325, 8476, 9677, 10024) and
      outranks Wrath, so those 5 lines are switched off in its `sound_length_table.lua` and Wrath's copy
      should play (original kept in the client folder as `AI_VoiceOverData_TBC-sound_length_table.lua.orig`).
      Balih: a new Blood Elf, "all audio/voices are playing". Not confirmed: that both packs were heard
      (accepting the first quest = Wrath, turning it in = TBC). The Wrath pack also
      holds every quest line of the TBC pack: compare the voices, maybe TBC isn't needed (1.8 GB)
- [ ] **(#6) Then CompactRaidFrame 1.14 + `!!!ClassicAPI` 1.34 (client):** both zips opened and look clean,
      not installed; one add-on at a time
- [ ] **(#7) Server batch: `mod-aoe-loot` + `mod-ah-bot-plus`**, go-ahead 12/24. Both pass the pre-check
      against core 020e207d7; the auction bot's needed core commit `3f46e05` is in. Not built, not run.
      Two extras wait on Balih (3): `mod-multibot-bridge` and the newer `mod-duel-reset` (04cabd87). Watch: aoe-loot changed a lot on 12/22-23, test it with bots and
      quest items beside quest-loot-party; ah-bot-plus needs a regular, never-played character, and
      its default of 15,000 items per auction house is a lot for a Pi, start lower
- [ ] **(#7) After that batch is proven:** `mod-transmog` (passes the pre-check), then the client's MultiBot
      and Auctionator
- [ ] Pre-check script written: `scripts/update/precheck-modules.sh` (4 modules in 75 s; it catches the
      retired level-brackets module with the real error). Left: call it from `step4-build.sh`.
      Its four test copies are still in `~/precheck` on the Pi, to delete after the server batch (#7)

## Room to-do
- [ ] The windowed-mode note for Troubleshooting (window vanishes under Wine's Wayland driver, 10/07)

## Next up (guide)
- [ ] **Bot population experiment** (40 / ~200 / 500 bots, and how combat feels at each) → a
      "choosing your world's population" note in the guide
- [ ] **Optional chapter: Remote Play — Sharing the Realm** (Tailscale node sharing, client
      `realmlist`, one game account per player). Validated in a VM before it is written, like the
      rest of the guide. Two remote players are waiting on their side (Tailscale account, client)

## Ideas, not scheduled
- [ ] The client's Hyprland window rule: one general rule for Wine games, instead of a per-machine
      rule (belongs to hypeForge, finding F-40)

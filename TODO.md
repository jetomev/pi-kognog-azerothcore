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
- [ ] **2. One game test, two things (#6).** Needed: (a) `/immersion`, "Text speed" from 15 to 20 (then 25 if
      the text still lags behind the voice), and which one feels right; (b) a party with a few bots: the new
      raid-style frames show, clicking one targets that bot, no error pop-ups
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
- [ ] **10. Two add-on changes, after the test in 2 (#6).** Needed: yes or no to each. (a) DBM, the boss
      warnings: from 10.1.12 (July 2024) to today's code, 234 changes newer, many in the Classic and
      Outland dungeons. Pick: yes. (b) Try Questie in place of pfQuest, old one set aside. Pick: yes

## Next
- [ ] **On or after Dec 28:** clean up the update leftovers (#5, see "Waiting on Balih"). Balih's yes 12/21: keep the pre-update dumps, old etc and versions for good (~100 MB, one folder), remove the old bin, old v19 mmaps (exist nowhere else) and duplicates (~2.4 GB); script gated on the realm up and steady on 020e207d73eb. Also the desktop's 8.3 GB ~/azerothcore-update-2026-12 (keep logs, too-big list). Then Chapter 11 Part J. **Dec 24:** Balih said go on the Desk; held to the 28th, as the card promised. `scripts/update/step11-cleanup.sh` is written, tested on a made-up copy (it refuses when it should), and its look-only run passed on the Pi; the real run has not happened. It refuses before Dec 28. The desktop part is still by hand.
- [ ] **(#6) Voices for Outland and Northrend (client): Wrath pack only, heard in the game 12/27.** It holds
      every clip of the TBC pack, quests (11,553) and gossip (7,173), none empty, so TBC was deleted on
      12/27 on his yes (1.8 GB). Left: the text speed (Immersion times each line as letters / 15 + 2
      seconds, without listening to the voice); if a faster one fits, it goes in the guide
- [ ] **(#6) CompactRaidFrame 1.14 + `!!!ClassicAPI` 1.34 (client), installed 12/27, not seen in the game yet.**
      Party frames in the raid style are on by default. ClassicAPI 1.35 came out the same day; left for later.
      To undo: game closed, move both folders out of `Interface/AddOns`. After the test: steps and credits in the guide
- [ ] **(#6) Client add-ons checked against their sources, 12/27 (read-only, nothing installed or tried).**
      Same as the newest: Skada, VoiceOver, UnBot, Bagnon. No newer copy since the 2025 one in NoM0Re's
      collection: Atlas, AtlasLoot, GTFO, Postal, Altoholic, TurnIn. Immersion: three small code changes after 1.4.14,
      no release. DBM: see "Waiting on Balih" 10. **pfQuest's project is archived** (read-only, no more
      fixes; 12 small changes after 7.0.1, never released); Questie-335 follows AzerothCore's own
      quest data and was updated 12/27. It has an optional server module, `mod-questie-bridge`, not needed
      to try it. Later, one at a time: OmniCC (cooldown numbers), Leatrix Plus. MultiBot stays the
      pick to replace UnBot, after its server half (#7)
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

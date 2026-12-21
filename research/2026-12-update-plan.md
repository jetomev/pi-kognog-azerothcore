# Updating the realm — the plan (December 2026)

*Written 2026-12-20, before anything was run. Every step below is run one at a time, on the
real Pi, and only what actually worked goes into the guide.* Tracked in GitHub issue
**#4**; the step-by-step results are posted there as comments.

## Where we start

The realm was built in July 2026 and nothing in it has been updated since. A read-only check
on 2026-12-20 compared every piece with its home on GitHub:

| Piece | On the Pi now | Update to | Changes behind |
|---|---|---|---|
| AzerothCore, Playerbots fork (`Playerbot` branch) | `ceeb3116e` (07/24) | `020e207d7` (12/15) | 1,978 |
| `mod-playerbots` | `3fa1c1e4` (07/18) | `43b4ac648` (12/15) | 324 |
| `mod-rndbot-sync` | `64d2bb3` (07/01) | `c58707392` (11/07) | 10 * |
| `mod-duel-reset` | `e994acd` | `36970cda9` (12/08) †, first `04cabd874` (12/20) | 6 |
| `mod-player-bot-level-brackets` | `a178078` | **dropped** ‡ (built into `mod-playerbots`) | — |
| `mod-quest-loot-party` | `6f073c1` | `c3955915c` (10/12) | 1 |
| `mod-learn-spells`, `mod-solo-lfg` | — | — | up to date |

\* The author of `mod-rndbot-sync` rewrote its history on GitHub; the "extra" commit on the
Pi is the same change under an older name. Not a local edit of ours.

† Re-pinned during Step 4 (12/20): `04cabd874` was written for the main AzerothCore,
whose cooldown storage changed after the Playerbots fork was last synced, and two of its
lines do not compile against our core. `36970cda9` (12/08) differs from it by exactly those
two lines and compiles. Balih's yes, in chat.

‡ Dropped during Step 4 (12/20): `mod-playerbots` took level brackets in as a built-in
feature on 2026-08-07 (commit `6cc5e3ad`, settings `Playerbots.LevelBrackets.*`) and later
renamed a setting the separate module still uses, so the module no longer compiles. Its
folder was moved to `/mnt/nvme/update-2026-12-aside/` (not deleted). **Step 5 must switch
on the built-in one** (`Playerbots.LevelBrackets.Enabled = 1`, default 0) with our same nine
ranges and percentages, copied from `mod_player_bot_level_brackets.conf`. Not carried over:
the two debug switches and the guild-tracker timer (no built-in equivalent). The old
module's guild-tracker table in the characters database stays where it is, unused.
Balih's yes, in chat.

The version numbers are pinned here so that the update is the same from the first step to
the last, even if GitHub moves on while we work.

## What the check found that shapes the plan

1. **The path-finding maps must be rebuilt.** The new core reads path-finding maps
   (`mmaps`, what keeps bots and monsters from walking through walls) in **version 20**; the
   Pi's are version 19. The other map files (`maps`, `vmaps`, `dbc`) keep the same format.
   So only the `mmaps` are made again, on the desktop, with the new core's own generator,
   from the same `maps` and `vmaps` the Pi already uses (kept in July's extraction folder).
2. **Settings were renamed.** `mod-playerbots` renamed some of its settings since July, and
   the core's `worldserver.conf.dist` has about 40 changed lines. Our own settings files have
   to be carried over to the new names by hand, checked line by line.
3. **The databases update themselves** when the new server starts (`Updates.EnableDatabases
   = 7` for the core, `Playerbots.Updates.EnableDatabases = 1` for the bots). Hundreds of
   database update files will run. That is one-way, so the backup in Step 1 is the way back.
4. **Our custom SQL** (quest-item drop floor, `sql/custom/`) can be carried away by the
   world-database update and has to be applied again afterwards.
5. **The build tools on the Pi are fine.** The new code asks for the same CMake, C++ and
   Boost versions as July (CMake 3.28, clang 18, Boost 1.83 on the Pi).
6. **A full build took 76 minutes** in July. Expect about that, or a bit more.

## The steps

Each step has: who runs it, whether the realm goes down, and what "done" looks like. A step
that changes something on the Pi is a script in `scripts/update/` that writes a log to
`logs/` and ends with `OK`; it is written and checked right before its step, not before.
**Sudo on the Pi is always Javier's hand.**

| # | Step | Who | Realm down? | Done when |
|---|---|---|---|---|
| 1 | **Backup and a way back.** Write down every version in use; run the nightly database dump now; copy the running server programs and settings aside as a "rollback kit"; restore one dump into a throw-away database to prove the backup can be read | Javier (sudo) | No | log ends in `OK`, dumps from today, kit folder present, test restore matches |
| 2 | **New path-finding maps, on the desktop.** Build the new core's `mmaps_generator`, make the `mmaps` again from July's `maps`/`vmaps`, check every tile says version 20 | Auren | No | 3,780 tiles, all version 20 |
| 3 | **Get the new code onto the Pi.** Move the core and the six modules to the pinned versions | Auren, after Javier's go | No | every piece at its pinned commit, nothing else changed |
| 4 | **Build the new server**, next to the running one (about 75–90 min) | Auren, after Javier's go | No | build finishes with no errors. If a module fails to build: stop, a Desk card with the choice |
| 5 | **Carry our settings over** to the new settings files, prepared beside the live ones, not live yet | Auren | No | a list of every setting we changed and where it lives now; anything that needs a choice goes on the Desk |
| 6 | **Copy the new `mmaps` onto the Pi**, beside the old ones, not live yet | Auren | No | file count and sizes match the desktop |
| 7 | **The switch.** Stop the realm, install the new programs, put the new settings and maps in place (old ones moved aside, never deleted), start it, watch the database updates run | Javier (sudo) | **Yes, about 15–30 min** | log ends in `OK`; server log says the databases are updated and the world is up |
| 8 | **Our custom SQL again** (quest-item drop floor) and check it took | Javier | No | the check query shows the 60% floor in place |
| 9 | **Health checks**: logs, versions, bots online, no path-finding errors | Auren | No | clean logs, the bot count as before |
| 10 | **Play test**: log in, bot party follows and fights, a quest item drops, bots walk around walls, not through them | Javier | No | Javier's "it plays" |
| 11 | **Write it up**: a new guide chapter, *Updating the realm*, from what actually ran; fix any older chapter that changed; close the issue | Auren | No | site rebuilt, issue closed |

**If Step 7 goes wrong:** a rollback script (written with Step 7 and tested to the extent
possible without breaking the live realm) stops the realm, puts the rollback kit's programs,
settings and maps back, restores the four dumps from Step 1, and starts the old realm again.

## How each step is written down

- **GitHub:** issue #4 holds the plan as a checklist; each step gets a comment with what
  ran, how long it took, what it printed, and what went wrong. Each step's commit says
  `Refs #4`; the last one `Closes #4`.
- **The guide site:** the new chapter is written as the steps happen, only with what was
  run, and published on each push (the site rebuilds itself). TROUBLESHOOTING gets an entry for
  every problem met.
- **TODO.md** after every step; a **Vault entry** for every push.

## Not part of this update

- Ubuntu's own updates on the Pi (about 40 waiting) belong to the IT Manager room. Best not
  done the same day as Step 7, so that if something breaks we know which change did it.
- The client on the desktop needs nothing: the game version (3.3.5a) does not change.

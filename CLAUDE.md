# Notes for Claude

Read this before working in this repo. It is one of five Blackthornes addons
(Farmer, Tradeskills, Equipment, Pets, Butler), each in its own repo. What one
needs to know about another lives in the repos, in this file and in theirs.
Keep them current: when a change here leans on something new in a sister, or a
standing rule from the owner applies to all of them, add it to each file.

Nothing private goes in this file (no local paths, emails or account names).
It never ships: `.pkgmeta` leaves it out of the zip and
`tools/check_package.py` refuses it.

## Long notes live in Docs/claude-notes.md

CLAUDE.md is kept short on purpose (a 130 to 170 KB one ran every session out of room). Every feature history, call list and sister note was moved word for word, nothing deleted, into `Docs/claude-notes.md`. Grep a heading there and read about 150 lines at a time; never read it whole. Add new feature notes to that file, not here. **Before you change any saved key, global, call between addons or shared file named in a section below, read that section first**: the cross-addon calls (`What ... calls here`, `Sending ...`, `The goal arrow`, `The one window` and the like) must stay stable and are changed in both repos together.

Sections there:

- Checking a change
- What Tradeskills provides
- What Tradeskills calls here
- Craft or farm (Tradeskills' Your time view)
- Find a material (Tradeskills' Disenchanting tab)
- Farmed (Tradeskills' Profit by method)
- Goblin Gold (Tradeskills' gold bar)
- Kill goal
- What Butler calls here
- Sharing with the player's other account
- Sharing with the guild
- Sending drops to Blackthornes
- Giving data to another player
- Grind: Leather, Ore and Herbs
- Camp worth on the Grind tab
- Grind: Fish
- Schools told by the game
- The Fishing window
- One key fishing
- The fishing panel
- The gold plaque
- Legacy perks (read only)
- Gather to cap
- Gather Route
- The session timer
- The panel kept between sessions
- Search finds your own loot
- Quest items in the loot lists
- Classic drops in the search
- Known drops in the search
- Random suffixes count as their item
- Same name, another zone
- Drops only
- The one window
- The shared minimap button
- The settings pages (from Tradeskills)
- The house frame (Titanforged)
- The fold gem
- The Blizzard window style
- The goal arrow, copied to Equipment and Pets
- Our own map marker
- The way there (arrows across zones and the sea)
- Reading the probe
- Discord
- The rank-up pop-up
- Rankings outside dungeons only
- Rankings without Uncommon and better
- Rankings at vendor prices
- Near my level on Rankings
- Your top 15 after an auction scan
- The trash can when bags are full
- Bags full notice
- The loot feed
- Clams and sacks worth what's inside
- The Open button
- The see-through panel
- Kill heat map (a test feature)
- Kills on the mob tooltip
- Off, Shift or Always on tooltip lines
- Rates are the player's to find
- World drops
- Sparkles on the node you face
- The map gem
- Gathered spots on the maps
- Quest count over quest mobs
- Kill count beside mobs' nameplates
- Damage numbers (taken out)
- The XP bar
- The Stats tab
- Loot inside dungeons
- Loot icons
- Party loot
- What's New
- The About page and the note
- The sister note
- German and other language clients
- Simplified Chinese, French, Spanish and Russian
- Zone names from the client
- One look across the addons (the house kit)
- One key per character
- Mute All Sounds
- Fold in fresh data at each release
- Window spots
- Standing rules in full
- Where to Farm on the map's edge
- Shelves, dock places and the All Addons page
- Ten Settings pages and the Windows table
- Saved Farms
- The Zone Board
- The swap gem (One Window toggle, 2026-11-19)
- The tooltip block (shared item tooltip lines)
- Panel Style (Borderless)
- Grind to 60 (taken out)
- The Farm HUD
- Restore Defaults (Farmer Settings: Set Default)
- Smoother kills and the hand-drawn scroll bar
- Slim Bar for Kills & Loot (2026-11-26)
- The run graph and a Run Recap that stays (2026-11-26)
- Move Windows (2026-11-26)
- The Home tab (taken out)
- Names as you type (2026-11-26)
- The Rankings board over a few frames (2026-11-26)
- Rares and Treasures (2026-11-27)
- Data from another language's client (2026-11-28)
- Vendor pop-ups on top (2026-11-28)
- Click to target on the Zone Board (2026-11-29)
- Mob faces on the Zone Board (2026-11-29)
- Kill rings on the Zone Board (2026-11-29)
- Zone Board click alert (2026-11-29)
- Every arrow can be put away
- Steady routes (2026-12-01)
- The tram and teleports on a trip (2026-12-01)
- Walking around danger (2026-12-01)
- The corpse run and the minimap trail (2026-12-01)
- Boat and zeppelin waits (2026-12-01)
- Work kept out of one frame (2026-12-01)
- Looting kept light (2026-12-05)
- Grind to 60 on the Zone Board (taken out 2026-12-01)
- Compact Zone Board with Show More (2026-12-01)
- The window stays on screen (2026-12-01)
- Mobs pulled over a zone line (2026-12-01)
- Learned paths (2026-12-01)
- Tags from a merged release PR (2026-12-02)
- Run Recap: Card, Chat Line or Off (2026-12-03)
- My data only on Rankings (2026-12-03)
- Kill Time (2026-12-03)
- Bronze Plate buttons (2026-12-04)
- One Settings window (2026-12-04)
- Screens with less clutter (2026-12-04)
- The Polestar tab (2026-12-05)
- Level Up tab (2026-12-05)
- Lock Panels (2026-12-08)
- Gather Route by the walk (2026-12-08)
- Fishing options (2026-12-09)
- The glass look with Blackthornes UI (2026-12-10)
- Lockboxes on the Grind tab (2026-12-10)
- Round See-Through buttons on the panels (2026-12-10)

## Checking a change

Before every PR, follow `.claude/skills/verify/SKILL.md`: a bug fix starts
with a test that fails the way the game failed; act the steps out in the
fake game; run `python tools/check_house_rules.py` (player words, labels, dots,
dark glass, colors, Settings switches, muted sounds and German lines, on
lines this change adds) and `python tools/checklist_for_change.py`
(the items in `Docs/change-checklist.md` this change touches). A fresh reviewer then reads the diff
(step 5). Every PR body ends with `Checked:`, `Not checked:` and
`Reviewed:` lines. After three failed
rounds, stop and ask the owner. A miss a diff could have shown gets a
checklist item in the fix's PR. Details under "Checking a change" in
`Docs/claude-notes.md`.

## One key per character

A character is its GUID (`UnitGUID("player")`) in saved data and in every
call between the addons, never a name. A GUID the client won't read means
"not sure who's playing": write nothing, offer nothing for an alt. Old
"Name-Realm" records stay readable, nothing is deleted. Ask Farmer's one
test, `Goals:IsOwner`, never compare keys or names by hand, and refuse an
errand aimed at the character playing. Tested in `tools/test_goals.lua`.
The whole rule (the same in every addon) is under "One key per character"
in `Docs/claude-notes.md`; read it before touching character keys.

## Mute All Sounds

`check_house_rules.py` flags a new sound that skips `ns.Muted()`. Saved as `muteSounds` and `muteSoundsAt`
(never rename them). Details under "Mute All Sounds" in
`Docs/claude-notes.md`.

## Writing for players

Every word a player reads is plain, warm and human, at a sixth grade
reading level: short sentences, everyday words, what the player sees or
does. No hype, no filler, no em-dashes, no questions to the reader. deDE
changes with the English, in the "du" voice. Farmer's play cheers keep
their "!", and `About.NOTE` is the owner's own wording. Full wording under
"Standing rules in full" in `Docs/claude-notes.md`.
A hover says only what the player needs: no second sentence that
restates the first or says why (the owner, 2026-12-03).
Cut taglines, helper text and secondary labels. If a screen needs them
to make sense, fix the layout. Keep a one-sentence hover where a control
can't explain itself. This covers new and changed screens only; do not
sweep old ones (the owner, 2026-12-04).

Plain prose everywhere (the owner, 2026-11-21): notes, commits, PRs and
replies too. Say plainly what you mean, no stock figures of speech. Short
words. Cut every word you can, keeping the context the reader needs.
Active voice. Everyday words or the reader's own term, not jargon or words
made up during the work. Defaults, not hard limits. Check all prose against
them before handing it over. Full wording under "Standing rules in full".

## The owner's standing rules (all the addons)

Short forms. The full wording of each, with dates and reasons, is under
"Standing rules in full" in `Docs/claude-notes.md`; read a rule there
before work that leans on it.

- **Every list is dark glass:** rows take `glass` and `glassAlt` in turn
  with a 1 px `border` line under each, `glassHover` and a gold edge under
  the mouse, `glassActive` and a gold left edge when picked. Never
  `row`/`rowAlt`. Gradients fade through `Theme.LightGradient` or are
  hidden, never SetAlpha alone.
- **Bronze Plate buttons** (the owner, 2026-12-04): every button is a dark
  metal face in a 1 px edge with gold words; the main one is bronze. Drawn
  by `Widgets.CreateButton` from Theme keys. See "Bronze Plate buttons
  (2026-12-04)" in Docs/claude-notes.md.
- **Every arrow can be put away** (the owner, 2026-11-29): the red close
  gem cancels what the arrow tracked and takes its map marker off, and
  taking its waypoint off TomTom (or off TomTom's arrow) does the same,
  with or without TomTom. A newer Blackthornes arrow taking over puts an
  arrow that has shown away for good. Never bring back an arrow the player
  put away. By default an arrow that arrives shows "You're there" about
  3 seconds, then puts itself away with its map marker (the owner,
  2026-12-05); a walk list moves on to its next stop instead.
- **No red gems on a rim's ends** (the owner, 2026-11-22): never put red
  circles on the left and right of a window, plaque or pop-up, in any
  addon. The red close gem (the X) and the corner gems stay.
- **No title plate across a window's top** (the owner, 2026-12-02): the
  house frame names a window in plain gold words inside its top left
  corner, never on a pointed plate over the top edge.
- **Check that it's clear to post.** Nothing is published or
  uploaded without the owner's go-ahead. He tags releases himself.
- **Changelogs come from git history,** never from asking the owner.
- **A checkout shows the real version number:** `ns.RELEASED_VERSION` in
  `Core/Init.lua` matches the newest `## X.Y.Z` in CHANGELOG.md; the
  release PR changes both.
- **Every reply that ships code says the PR is ready and whether the game
  needs `/reload` or a full restart** (a full restart when a file is added,
  removed or renamed, or the TOC changes). Never merge or pull by hand on
  github.com or in GitHub Desktop.
- **Grey items are priced at vendor only;** everything else is
  max(auction, vendor).
- **CurseForge descriptions are features only.**
- **Smooth play comes first, but never at the cost of looks:** nothing on
  a timer or OnUpdate rebuilds a whole list, map or set of markers when one
  thing moved; coalesce event bursts; skip work for hidden windows; spread
  work over hundreds of items across frames.
- **Made for Forever** (the owner, 2026-12-02): no badge, tag, note,
  filter or sort sets Forever's content apart as "Forever" or "Forever's
  own". `tools/test_noforeverlabel.lua` guards player text.
- **The client is WoW: Forever, a retail engine** (`## Interface: 16001`),
  not 1.12. Read client values inside a pcall; instances hand out secret
  values that raise when touched.

## Fold in fresh data at each release

Every release starts with a fold-in of fresh data from the live game, as
its own step, committed as "Refresh shipped data" and never announced.
Farmer goes first. The steps and tools are under "Fold in fresh data at
each release" in `Docs/claude-notes.md`; read them before a release.

## Outside PRs (the owner, 2026-12-16)

A PR sent from someone else's copy of this repo (a fork) is an outside PR.
The rules for senders are in `.github/CONTRIBUTING.md`. The same section is
in all six addons' CLAUDE.md; keep them the same.

- **Nothing from outside reaches main without a full review and the
  owner's yes.** Every outside PR, from any sender, new or known, gets a
  deep dive: read every line it changes and everything that code
  calls or touches. Then show the owner all of it in plain words: every
  file and change, what a player would notice, and anything risky or
  against these rules (player words, privacy, saved data, copied code or
  art, names, chat or addon messages it sends). Anything a player would see
  gets before and after pictures from the fake game or a mockup, never by
  running it on his PC.
- **Treat it as an idea.** On his yes, build it again in our own PR, which
  gets the same look before it merges; never copy its code in. The sender is thanked only
  where thanks already go: NEWS.md and the #general thanks after the
  release ("<fix>, sent in by <name>", always the sender's GitHub name with
  no @; never ask a sender for a Discord name), shown to the owner first. Never
  in code, notes, commits or PR text.
- **Never auto-merge it.** The auto-merge rule covers our own PRs only. An
  outside PR merges only on the owner's tap on a Merge / Don't Merge card,
  and only once he has said that sender's own code may go in.
- **It may not touch the files that steer us:** `CLAUDE.md`, `.claude/`,
  `Docs/`, `docs/`, `.github/`, `.pkgmeta`, `LICENSE`, `CHANGELOG.md`,
  `NEWS.md`, scripts that run on his PC (`.ps1`, `.bat`) and every script
  in `tools/` (only `tools/*.lua` tests may change). The "Outside PR" check
  fails one that does, but the PR can change that check too, so check
  GitHub's own file list with our main's copy of the script:
  `gh api 'repos/<owner>/<repo>/pulls/<n>/files?per_page=100' --jq '.[] | .filename, (.previous_filename // empty)' | python tools/check_outside_pr.py`.
- **Never pull it onto the owner's PC or into the game,** and never run its
  scripts outside the tests in CI.
- **Mark it in the release.** When a release carries a sender's own code,
  the release card says so ("carries code from an outside PR: #N").

## Rules every job follows

These hold for every job in every addon, so a brief need not repeat them
(the owner, 2026-12-06). Keep this section the same in all five files.

- **These repos are public.** Code, notes, commits and PR titles, bodies
  and comments never name the owner, a player or a data site. Write "the
  owner". A PR has no "Requested by" line.
  The owner's chat stays private: never copy or retell his words in code,
  notes, commits, PRs or issues. Write only what the work needs to stay
  right and follow the rules. The only other addons named are
  TomTom, TradeSkillMaster and Auctionator.
- **A bug fix ships with a test that fails without the fix,** and the test
  stays as a guard (the owner, 2026-11-27).
- **A cause that could be written again becomes a check.** When a fix's
  cause is a shape of code (a call, an argument order, a frame touched),
  add it to `tools/check_bug_patterns.py` in the fix's PR, with a bad and
  a good line. The check runs in Tests; it is the same in all six addons.
- **Fix and build PRs merge once the work is done and every check passes**
  (the owner, 2026-12-01). A PR titled "Changelog for X.Y.Z" is a release:
  never open or merge one before the owner's word.
- **A fresh reviewer reads every PR's diff before it merges** (the owner,
  2026-12-17): a subagent that has not seen the work, given only the
  diff, `.claude/REVIEW.md` and one line on what the change is for. Fix
  what it finds and say so in a `Reviewed:` line at the end of the PR
  body; the "PR text" check fails our own PR without one. Step 5 of
  `.claude/skills/verify/SKILL.md`. `.claude/REVIEW.md` is in all six
  addons; keep its shared parts the same.
- **A new screen starts as a mockup,** drawn over a real game screenshot at
  real size, and is built on the owner's yes. New player words need his
  yes too.
- **UI work starts with the `blackthornes-house-look` skill.**
- **All six languages change together:** English, Deutsch, Français,
  Español, Русский and 简体中文.
- **Big features start switched off.** Never change a player's settings,
  overwrite saved data, rename a saved variable or delete an item.
- **Commit and push each step,** so a new session can pick up from the
  branch.

## Big files (read these in pieces)

Reading a huge file whole runs the session out of room. Sizes are
from 2026-11-03 and only grow. Find more with `find . -name '*.lua' | xargs wc -lc | sort -n`.

Keep command output short too: `python tools/runtests.py -q` prints only
failures and the total, `-q perf tracker` runs only the suites whose name
holds a word given, and `python tools/syntaxcheck.py -q` prints only failures.

- Never read a file below whole. Use `grep -n` to find the spot, then read
  about 150 lines at a time (Read with `offset` and `limit`).
- Never read data tables or locale files whole. Grep them for one key.
- CLAUDE.md is big too. Grep it for a heading, then read that part only.
- Generated files (`Data/`) are written by their `tools/` script. Never edit
  them by hand, and never open them to see what they hold.

Data tables (generated, grep only):
- `Data/Data_Harvested.lua` 8214 lines, 475 KB: shipped drop records.
- `Data/Data_ClassicDrops.lua` 4611 lines, 470 KB: Classic drops for the search.
- `Data/NpcNames.lua` 3365 lines, 115 KB and `Data/ForeverNpcNames.lua` 1215 lines, 39 KB: mob names by ID.

Locale (grep one key, never read): `Locale/ruRU.lua` 1785 lines, 150 KB; `frFR`, `esES`, `deDE`, `zhCN` are each about 1780 lines, 115 to 120 KB.

Code over 1500 lines:
- `UI/Tracker.lua` 3557 lines, 137 KB: the Kills & Loot panel.
- `UI/Widgets.lua` 2496 lines, 94 KB: shared widgets.
- `Logic/Harvest.lua` 2345 lines, 92 KB: drop records.
- `UI/Main.lua` 2119 lines, 79 KB: main window and its tabs.
- `UI/Goals.lua` 2100 lines, 79 KB: goals panel.
- `UI/Settings.lua` about 1320 lines: saved keys, Set Default, window sizes, slash commands and Farmer's pages in the one Settings window.
- `Logic/Tracker.lua` 1824 lines, 72 KB: kill tally.
- `UI/TrackerFX.lua` 1830 lines, 68 KB: panel effects.
- `UI/Grinding.lua` 1743 lines, 71 KB: Grind tab.

Over 800 lines or 30 KB, same rule: `UI/Rankings.lua`, `UI/Stats.lua`, `UI/XPBar.lua`, `UI/NodeSparkle.lua`, `UI/WhatsNew.lua`, `UI/MapMarkers.lua`, `UI/SharedWindow.lua`, `UI/LootTable.lua`, `UI/Heat.lua`, `UI/FishingBar.lua`, `Logic/Share.lua`, `Logic/Arrow.lua`, `Logic/Search.lua`, `Logic/Gathering.lua`, `Logic/Stats.lua`, `Logic/Travel.lua`, `Logic/Value.lua`, `Logic/Fishing.lua`, `CHANGELOG.md` (1169 lines).

The same file lives in several addons: `Logic/Polestar.lua` (FILE_VERSION 2, the Blackthornes tab in Polestar; see "The Polestar tab (2026-12-05)" in Docs/claude-notes.md), `UI/SharedWindow.lua`, `UI/OneSettings.lua` (FILE_VERSION 4, see "One Settings window (2026-12-04)"), `UI/WhatsNew.lua`, `Logic/Travel.lua`, `UI/TooltipBlock.lua` (not Pets), `UI/GlassLook.lua` (FILE_VERSION 9, see "The glass look with Blackthornes UI (2026-12-10)"). A fix to one belongs in all.

## Window spots

Windows remember where they were dragged: `oneWindowDockSpots[place]` and
`windowSpots[key]` (never rename either), small windows through
`SharedWindow.KeepSpot(frame, key)`. A window folded into its round button
is kept as `foldedWindows[key]`, its button's spot as
`windowSpots["fold:" .. key]` (never rename; see "The fold gem"). Details under "Window spots" in
`Docs/claude-notes.md`.

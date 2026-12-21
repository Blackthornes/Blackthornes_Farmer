# Notes for Claude

Read this before working in this repo. It is one of six Blackthornes addons
(Farmer, Tradeskills, Equipment, Pets, Butler and Blackthornes UI), each in
its own repo. What one needs to know about another lives in the repos, in
this file and in theirs.
Keep them current: when a change here leans on something new in a sister, or a
standing rule from the owner applies to all of them, add it to each file.

Nothing private goes in this file (no local paths, emails or account names).
It never ships: `.pkgmeta` leaves it out of the zip and
`tools/check_package.py` refuses it.

## Long notes live in Docs/claude-notes.md

CLAUDE.md is kept short on purpose (a 130 to 170 KB one ran every session out of room). Every feature history, call list and sister note was moved word for word, nothing deleted, into `Docs/claude-notes.md`. Grep a heading there and read about 150 lines at a time; never read it whole. Add new feature notes to that file, not here. **Before you change any saved key, global, call between addons or shared file named there, read its section first**: the cross-addon calls (`What ... calls here`, `Sending ...`, `The goal arrow`, `The one window` and the like) must stay stable and are changed in both repos together.

List its sections with `grep -n '^## ' Docs/claude-notes.md` and read the
one you need.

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
errand aimed at the character playing. Names and realm names change, and on Forever
the same realm can show a different name to each account. Tested in `tools/test_goals.lua`.
The whole rule (the same in every addon) is under "One key per character"
in `Docs/claude-notes.md`; read it before touching character keys.

## Mute All Sounds

`check_house_rules.py` flags a new sound that skips `ns.Muted()`. Saved as `muteSounds` and `muteSoundsAt`
(never rename them). Details under "Mute All Sounds" in
`Docs/claude-notes.md`.

## Writing for players

Every word a player reads is plain, warm and human, at a sixth grade
reading level: short sentences, everyday words, what the player sees or
does. No hype, no filler, no em-dashes, no questions to the reader. All
six languages change together, deDE in the "du" voice. Farmer's play cheers keep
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
  uploaded without the owner's go-ahead. Merging a release PR tags and
  uploads it, so it waits for his word.
- **Keep his data safe.** Never commit saved variables, tokens or anything
  from his machine (`tools/check_private_files.py` refuses them). Never ask
  him to paste a key. The repos are public, so anything committed is seen
  by everyone.
- **Never shorten a character's last name.** Show first and last, made to
  fit by growing or wrapping.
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
(the owner, 2026-12-06). Keep this section the same in all six files.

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
- **Test once, then all once** (the owner, 2026-12-21): run the tests for
  what you changed once, then the full suite once at the end. After a
  failure, run only what failed until it is fixed. Check hard bugs and risky
  changes as much as they need. The fresh review above stays.
- **Do what was asked** (the owner, 2026-12-21). List other ideas at the end
  instead of building them.
- **Effort** (the owner, 2026-12-21, on trial): small fixes start at Medium;
  go higher if that falls short. Visual work stays at High or better, and
  all Blackthornes UI work, small fixes too, at Extra High.
- **A marked-up screenshot** (the owner, 2026-12-21): whatever is not marked
  stays as it was.
- **Speed work** (the owner, 2026-12-21): measure first and fix the biggest
  cause. Keep the change only if it is clearly faster and all tests pass.
  Show the times before and after.
- **The art review panel gets at most two rounds** (the owner, 2026-12-21,
  on trial). If a design still does not pass, show the owner what is left
  instead of running more rounds.
- **Commit and push each step,** so a new session can pick up from the
  branch.

## Big files (read these in pieces)

Reading a huge file whole runs the session out of room.

- Keep command output short too: `python tools/runtests.py -q` prints only
  failures and the total, `-q perf tracker` runs only the suites whose name
  holds a word given, and `python tools/syntaxcheck.py -q` prints only failures.
- Check a file's size first: `wc -lc <file>`, or
  `find . -name '*.lua' | xargs wc -lc | sort -n` for all of them.
- Never read a file over about 800 lines or 30 KB whole. Use `grep -n`
  to find the spot, then read about 150 lines at a time (Read with
  `offset` and `limit`).
- Never read data tables or locale files whole. Grep them for one key.
  Some lines run past 1000 characters: cut the output (`| cut -c1-200`).
- CLAUDE.md and the notes in `Docs/` are big too. Grep a heading, then
  read that part only.
- Generated files (`Data/`) are written by their `tools/` script. Never edit
  them by hand, and never open them to see what they hold.
- The old map of big files and their sizes is under "Big files map" in
  `Docs/claude-notes.md`.

The same file lives in several addons: `Logic/Polestar.lua` (the Blackthornes tab in Polestar; see "The Polestar tab (2026-12-05)" in Docs/claude-notes.md), `UI/SharedWindow.lua`, `UI/OneSettings.lua` (see "One Settings window (2026-12-04)"), `UI/WhatsNew.lua`, `Logic/Travel.lua`, `UI/TooltipBlock.lua` (not Pets), `UI/GlassLook.lua` (see "The glass look with Blackthornes UI (2026-12-10)" and "Glass as the default look (2026-12-17)"). Where one has a FILE_VERSION, read it in the file itself; the number
changes too often to keep here.
A fix to one belongs in all.

## Window spots

Windows remember where they were dragged: `oneWindowDockSpots[place]` and
`windowSpots[key]` (never rename either), small windows through
`SharedWindow.KeepSpot(frame, key)`. A window folded into its round button
is kept as `foldedWindows[key]`, its button's spot as
`windowSpots["fold:" .. key]` (never rename; see "The fold gem"). Details under "Window spots" in
`Docs/claude-notes.md`.

# Change checklist

Things we got wrong before, each with what sets it off. Before a PR, run
`python tools/checklist_for_change.py` and it prints only the items this
change touches (usually a handful). Make sure of each one, or say in the PR
why it does not apply.

When something slips through anyway (a fix that passed the tests but not the
game, a reviewer's catch), add an item here in the same PR as the fix, if the
miss can be spotted from a diff. Take an item out when the code it guards is
gone. Keep each item short: the full story lives in Docs/claude-notes.md.

Fields: `Files` is matched against each changed path, `Lines` against each
added or removed line (both are regular expressions; either one matching is
enough). `Check` is what to make sure of. `Why` is the miss behind it.

## A file shared by all five addons
Files: ^(UI/(SharedWindow|WhatsNew|SharedMinimap|About|HouseKit|TooltipShift|FoldWindow|BlizzardLook|SharedChoices|TravelMap|GlassLook|OneSettings|TravelCard|TooltipBlock)|Logic/(Travel|ClassTraining|Polestar)|Core/SisterNote)\.lua$
Check: Make the same change in each sister addon that has this file, and bump
  FILE_VERSION when the file has one. The number lives in the file only.
Why: Fixes landed in one addon only, and the newest copy loaded first won.

## Dragging or placing a window
Lines: StartMoving|StopMovingOrSizing|ClearAllPoints|KeepSpot|SetUserPlaced|OnDragStart|OnDragStop
Check: Nothing places the window while it is dragged, a spot is saved only
  on the drop, and it stays on screen. The fake game cannot show a drag, so
  the PR says "Not checked: dragging in game".
Why: The one window snapped back under the cursor mid-drag (2026-11-16),
  with every test green.

## The one window's size or place
Files: ^tools/test_windowonscreen\.lua$
Lines: SharedWindow\.(Fit|Room|Reach|KeepOnScreen|Settle)|one:SetHeight|one:SetWidth|OnSizeChanged
Check: All of the one window stays on screen: its height is capped to
  `SharedWindow.Room` and `KeepOnScreen` moves it up when its bottom would
  leave the screen. Keep the `OnSizeChanged` hook and the move in `Fit`;
  `tools/test_windowonscreen.lua` must pass.
Why: The window hung off the bottom four times (last 2026-12-01). Each
  fix capped only the height, so a low saved top, or an addon that grew it
  without asking, ran it off the screen again.

## A saved key
Lines: muteSounds|muteSoundsAt|windowSpots|oneWindowDockSpots|formerCharacters|retiredInto|SavedVariables
Check: Never rename or drop a saved key. Old saves must still load: read the
  old shape, write the new one, delete nothing.
Why: Renamed keys lost players' data; old records are kept on purpose.

## Who is playing
Lines: UnitName\(\s*"player"|GetUnitName|GetRealmName|UnitGUID|"PLAYER_LOGOUT"|:Logout\(
Check: A character is its GUID, never a name. A GUID that will not read
  means write nothing and offer nothing for an alt. Use the one test for
  "same character" in this addon, and refuse an errand aimed at the one
  playing. Something kept at logout for the next login is kept under the
  GUID and shown only to that character.
Why: Errands were sent to the character playing, and a reload wiped alts'
  saved gear (2026-10-11). "Last Time:" was one slot for the account, so
  the next character in was shown another's run (2026-12-14,
  `tools/test_runnumbers.lua`, which logs one character out and another
  in).

## A sound
Lines: PlaySound
Check: Every PlaySound and PlaySoundFile asks ns.Muted() first, fallbacks too.
Why: Mute All Sounds must quiet every sound in all five addons.

## Reading the client
Lines: \bC_[A-Za-z]+\.[A-Za-z]+\(|\bGet[A-Z][A-Za-z]+Info\(
Check: Client values are read inside a pcall. Inside an instance some come
  back as secret values that raise when touched. Never assume an API exists
  on Forever: note what the probe shows in Tradeskills'
  docs/FOREVER_API_FINDINGS.md.
Why: Forever is a retail engine with classic rules; several calls are
  missing or locked in dungeons.

## Events, timers and redraws
Lines: RegisterEvent|OnUpdate|C_Timer\.(After|NewTicker|NewTimer)
Check: Register through ns.RegisterEvent, the owner first:
  `ns.RegisterEvent(self, "EVENT", fn)`. Without the owner nothing is heard
  and nothing says so. Coalesce bag, loot, cast and skill bursts. Nothing on a timer rebuilds a whole list when one thing moved, and
  hidden windows skip the work.
Why: Hitches while crafting and a once-a-second minimap redraw (2026-10-09).
  A window that waited for a fight to end and never heard it (2026-11-20).

## A list that filters by rarity
Lines: QualityOf|ItemQuality|EXCLUDE_FROM
Check: An item's rarity can come in late. A list that leaves items out by
  rarity must ask through `Util.ItemQuality` (it asks the game) and build
  again in its `Util.OnRarity` watcher, not only take the new colour.
Why: Rankings with Uncommon and Above picked kept greens as Best Drop
  until the drop-down was changed once (2026-11-24).

## Walking a table that may change
Lines: \bpairs\(
Check: If anything inside the loop can add to or clear the table being
  walked, walk a copy instead.
Why: "invalid key to next" when a worker started another worker (2026-11).

## Player words
Lines: L\[\s*"|L\.Format\(
Check: Plain, warm, sixth grade, no em-dashes, hype or questions
  (`python tools/check_house_rules.py`). New words need the owner's yes. deDE and
  the other locales change with the English.
Why: The writing rule holds for every word a player reads.

## A call between the addons
Lines: _G\.Blackthornes|BlackthornesTS_API
Check: Calls between addons stay stable and run inside a pcall. A change to
  one is made in both repos together, after reading its section in
  Docs/claude-notes.md.
Why: A sister addon reading an old name breaks silently.

## The TOC, or a file added, removed or renamed
Files: \.toc$
Check: The reply says the game needs a full restart, not /reload. A new
  file is listed in the TOC in the right load order.
Why: A /reload does not pick up new files.

## A release version
Lines: RELEASED_VERSION|^## \d+\.\d+\.\d+
Check: ns.RELEASED_VERSION in Core/Init.lua matches the newest version in
  CHANGELOG.md (`python tools/check_release.py`).
Why: A checkout must show the real version number.

## Generated data
Files: ^Data/
Check: Data files are written by their tools/ script, never by hand.
Why: Hand edits were lost at the next fold-in.

## Defaults and settings
Lines: [Dd]efaults?\s*=|DEFAULTS|SETTING_KEYS|WriteAll\(
Check: Big new features start off. Never change a setting the player
  already chose. A key a Settings row writes is on SETTING_KEYS, rows that
  show only with TomTom or Polestar installed too.
Why: Standing rule from the owner. Set Default put useTomTom back but left
  the "Arrow:" pick (`arrowBy`), which shows only with TomTom or Polestar
  (2026-12-14). `tools/test_restoredefaults.lua` fakes both and clicks the
  All Addons rows as well.

## Sharing code (Farmer)
Files: ^Core/(Comm|Serialize)\.lua$|^Logic/Contribute\.lua$
Check: Core/Serialize.lua matches Tradeskills' but for its header. In
  Core/Comm.lua the wire matches (names, sending, the queue and its pacing,
  the chunks). Farmer's own: the prefix, the last-name lookup, the heard
  lists and Start/Stop. Equipment has copies too (slower pacing, no
  DecodeInSteps). A fix to a shared part belongs in all three. The recipient
  lists in Logic/Contribute.lua match Tradeskills' and Equipment's.
Why: The two copies drifted and shared data stopped reading.

## Drop records (Farmer)
Files: ^Data/Data_Harvested\.lua$|^tools/Data_Harvested_corpses\.txt$
Check: Commit Data_Harvested.lua and Data_Harvested_corpses.txt together,
  made by tools/harvest_import.py with --keep-published, from the live save only.
  A second run on the same save changes no corpse count.
Why: A release must never lose drops or count them twice, and the corpse notes
  live beside the data.

## A harvested row (Farmer)
Lines: pairs\((source|row|src|spot)\)|getmetatable
Check: A row from Data_Harvested.lua holds only its chance and shares the rest
  with its spot. Read fields by name; never walk, copy or save one with pairs,
  and never write into its coords.
Why: Sixty thousand rows share seven thousand spots (tools/test_harvestpack.lua).

## Goals and their owner (Farmer)
Lines: IsOwner|goal\.owner|\.owner\s*=
Check: Ask Goals:IsOwner, never compare keys by hand (tools/test_goals.lua).
Why: One key per character.

## Two values from one call
Lines: local \w+, \w+ = [^,]+ and [\w.:]+\(
Check: `local x, y = thing and Call()` keeps only the first value, so `y` is
  always nil. Declare the locals, then `if thing then x, y = Call() end`.
Why: The trip line never drew on the world map: y was nil and the draw
  raised inside its pcall, in all five addons (2026-11-20).

## Counting days
Lines: 86400|PLAYER_LEVEL_UP
Check: Days on the calendar are stepped from `Util.Noon(at)`, never from the
  time now: a day is 23 or 25 hours when the clocks change, and hours gone by
  are not days on the calendar. At PLAYER_LEVEL_UP take the level from the
  event; UnitLevel still gives the old one for a moment.
Why: A saved farm run yesterday morning read "2 days ago" at night, the Stats
  days counted one day twice the night the clocks went back, and Near my
  level kept the old band after a level up (2026-11-26).

## Our frames on nameplates
Lines: GetNamePlateForUnit|NAME_PLATE_UNIT_ADDED
Check: In a fight a plate's edges are secret and the game can refuse a
  SetPoint without a word. The frame stands on one point that each move
  replaces, never ClearAllPoints; check GetNumPoints after placing, keep
  a placed frame where it is in a fight, and try a refused spot again on
  PLAYER_REGEN_ENABLED. Hiding keeps the spot.
Why: The quest count (1.9.2) and later the kill count (2026-11-30) went
  missing over plates that showed up mid-fight, most of all in a group.

## Under a nameplate's cast bar
Lines: castBar|CastBar
Check: A frame put under a plate's cast bar also clears the spell's name
  and icon, which Forever draws on their own line under the bar.
Why: The kill count set below the plate sat on the spell name while a
  mob cast (2026-12-21, `tools/test_killplates.lua`).

## Patterns over the client's words
Lines: %a|%w|%l|%u
Check: Lua's letter classes know A to Z only. A word the client gives
  (a coin, a skill, a zone) in Russian or Chinese has none of those
  letters and may have no space beside it. Match it as plain text.
Why: Coin words read with `%a+` after a space were never read on Russian
  and Chinese clients, so a group's coin share never counted (2026-12-01).

## A kept list and what makes it stale
Lines: CountCorpses|Harvest.changes|DB.changes|CountSources
Check: A list kept until a number moves is laid out again each time it
  does. A number every kill moves (corpses, harvest changes) or every row
  added moves (DB.changes) must not stand over work that walks the whole
  data in one frame: lay it out over frames (Grinding:MobsSoon,
  DB:ByNameSoon), put the one change in (the index by name), or let a list
  a few kills old stand in (Grinding:Kept). Time it against a save with a
  thousand mobs, not the fake game's empty one.
Why: With the Zone Board on, a new zone after any kill laid 33,000 rows
  out in one frame (110 to 145 ms), and the guild's drops arriving laid the
  index by name out again (35 to 42 ms) (2026-12-01).

## A sum not kept while an item is unnamed
Lines: unsure|IsGear|GetItemQualityByID
Check: The client may never name some items. A sum that is only kept once
  every item is known is then worked out in full each time. Keep it, note
  which items it waits for, and work it out again when one comes in.
Why: One unnamed item in a drop record had the whole record read again on
  every kill, 60,000 questions to the client in one frame (2026-12-29).
  Guarded by `tools/test_lootfreeze.lua`.

## A hover color on the HIGHLIGHT layer
Lines: CreateTexture\([^)]*"HIGHLIGHT"
Check: The game draws HIGHLIGHT above every layer, labels too. A solid
  color there (`glassHover` and the like, alpha 1) hides the words under the
  mouse. Put the hover light on BACKGROUND (sublevel 1) and show it on
  OnEnter, hide it on OnLeave; keep HIGHLIGHT for faint glows or ADD blends.
Why: The Fishing window's Caught and Gold an Hour strip went blank under the
  mouse (2026-12-03). Guarded by `tools/test_fishinghover.lua`.

## Work that runs on every kill or loot
Lines: TrackerUI:Refresh|ui\.Refresh, ui\)|:Needs\(|TextWidth\(|OnLootWindow\(|"CHAT_MSG_LOOT"|"LOOT_CLOSED"|RedrawSearch|UI\.Render|Goals:Update
Check: A redraw after a kill works out only what the kill changed. Nothing
  measures, prices or looks up every line of the session again, and the
  panel is not drawn a second time for the same kill. Count it in a test
  (`TrackerUI.linesMeasured`, `Theme.measuredTexts`, `DB.hiddenLooks`).
Why: Each kill drew the Kills & Loot panel twice and measured every line
  of the session, about 9,200 calls to the game a kill late in a session
  (2026-12-05). Guarded by `tools/test_loothitches.lua`. With the Search
  tab up, each loot of a goal item ran the whole search again for its
  Goal button, over 100 ms with a big save (2026-12-14,
  `tools/test_goalsearchredraw.lua`).

## A kept number and what it hangs on
Lines: Rankings:Entry|Rankings\.Entry|outsideVersion|worthVersion|CachedPerKill|UnitPrice|Worth\(|:Key\(|Value\.Stamp
Check: A number kept from Rankings:Entry is asked again when a Rankings
  choice moves (`Rankings.outsideVersion`), not only on a kill or an
  auction scan. A window's stamp carries the same parts. Any number made
  from prices and kept on a key has `Value.Stamp()` in the key (price
  sources picked, auction scans finished); never read the scan count
  itself.
Why: Grind to 60 kept the old Per Kill and order after Vendor Prices,
  Exclude Rarity or My Data Only was ticked (2026-12-06). Guarded by
  `tools/test_levelupsync.lua`. Gather to cap kept each stop's gold an
  hour past an auction scan (2026-12-14). `tools/test_pricestamp.lua`
  fails when a file other than Value and the Zone Board reads the scan
  count.

## Two windows asking one once-a-second look
Lines: :Tick\(\)|:Look\(\)
Check: When a look changes what several open windows show, it draws them
  all; an answer handed only to the first window to ask leaves the others
  stale. A count of seconds between looks allows for the slowest caller.
Why: The mini panel and the Grind tab's view fell out of step on a Move On
  reached (2026-12-06, `tools/test_levelupsync.lua`); the hidden arrow,
  drawn a second apart, never counted its 3 seconds there
  (`tools/test_arrowhidden.lua`).

## Something that aims the arrow later
Lines: Arrow:Grind\(|Arrow\.Grind,|:SetOn\(true
Check: Code that aims the arrow again by itself (a hunt, a walk, a kill
  count) stops when the player put the arrow away or a newer arrow took
  over. Only an arrow that put itself away on arrival may be aimed again.
Why: A Zone Board hunt turned a closed arrow on again at its mob's 20th
  kill, and took the arrow back from Take Me There on Rankings
  (2026-12-07, `tools/test_zoneboardarrow.lua`).

## Saved data changed over frames
Lines: Steps\(|Share\.SLICE|removing\[
Check: A job that changes saved data a few records a frame crosses each
  record off as it goes. A reload or a crash part way through, then the
  same job again, must not do a record twice.
Why: Remove on an import took the records already out a second time from
  the player's own counts after a reload cut it short (2026-12-07,
  `tools/test_deepaudit.lua`).

## A mob followed by name alone
Lines: Find\(rows|Find\(view\.rows|currentZone|\.current ==
Check: With All Zones on, one mob name can stand in two zones. Follow a
  row by name and zone, and let a Skip touch only the row in its own
  zone.
Why: Grind to 60's Kill Now jumped to a same-named mob in another zone at
  0 kills (2026-12-07, `tools/test_deepaudit.lua`).

## A row look shared with a lead line
Lines: \.Stripe\b|targetHost|Watch\(lead
Check: A hover or stripe function a host hands out may get the lead line
  as well as the rows. The lead has no `index`; read a row's fields only
  when they are there.
Why: Hover on the Grind to 60 mini panel's lead line raised an error in
  LevelUpMini.Stripe, which did `row.index % 2` (2026-12-07,
  `tools/test_levelupminilead.lua`).

## A list that hands its rows to click to target
Lines: ZoneBoardTarget:Watch\(|targetHost
Check: The click to target button lies over the row under the mouse, so
  the row gets its OnLeave. The host needs a Stripe that lights the row by
  `hover`, and a redraw must not take that light off.
Why: Grind to 60 rows on the Grind tab went dark under the mouse; the
  view's host had no Stripe (2026-12-08, `tools/test_leveluphover.lua`).

## Something in a window's top right corner
Lines: "TOPRIGHT"|SetRoom\(
Check: In the glass look the gems sit inside the window's top right
  corner, not on its rim. A button or tab there starts
  `Glass.GemRoom(frame)` in from the right edge (in line with the gems at
  `Glass.GEM_Y` for a button), and goes back where it was when the gems
  are put away inside the one window.
Why: The glass gems sat over Butler's Bags button and Equipment's Settings
  tab (2026-12-10).

## A see-through color out over the world
Lines: "header"|hanging
Check: In the glass look `header`, rows and hovers are faint tints made to
  lie on a window. A piece that hangs outside the window (a hanging tab)
  needs a solid key such as `window` under any tint.
Why: The picked hanging tab was painted `header`, and the world showed
  through Butler's Your Bags tab (2026-12-10).

## A wrapper over a game call
Lines: \.SetClampRectInsets = |\.Set[A-Z][A-Za-z]+ = function
Check: Code that wraps a frame's Set call so it changes what the game gets
  also wraps the matching Get, so the Get answers what the Set was given.
  Read, changed and set back, the value must stay the same.
Why: The glass look added the bar's room to every clamp inset set, but
  the game's GetClampRectInsets answered with the bar in it. Butler reads
  the insets and sets them back, so each visit to Butler moved the one
  window's highest spot one bar further down (2026-12-10).

## A hook on a game call
Lines: hooksecurefunc
Check: Never hook a call the game makes for a protected action: using or
  picking up a bag item (`C_Container.UseContainerItem` and the like),
  casting or targeting. Learn what happened from an event instead
  (`ITEM_LOCK_CHANGED`, the loot window's source).
Why: A hook on the bag-use call gets the addon named when the game blocks
  an item used from the bags. It watched every bag click to learn which
  clam was opened (2026-12-12, `tools/test_baguse_notaint.lua`).

## Something of Blackthornes UI's read as a frame shows
Lines: rawget\(_G, Glass\.BAR\)|BlackthornesUIBar
Check: Blackthornes UI loads after the five, so its bar is not built when
  a panel open at login is. What is read from the bar is read again once
  the world comes in, and when the bar shows, hides, changes size or is
  moved (Unlock Bar: a drag ends in SetPoint and fires no OnSizeChanged).
  Only a bar along the screen's top keeps windows below it.
Why: Panels open at login were built before the bar, so nothing held them
  below it until they were closed and opened again (2026-12-12).

## The hide list
Lines: HidesSource|IsHiddenSource|hiddenVersion|Spots:Candidates|SpotsByMap
Check: A list that names mobs or nodes (a route, a path, a goal's places,
  its arrow) leaves the ones on the hide list out, and an answer kept on a
  key has `DB.hiddenVersion` in it (`Spots.Stamp` for goal places).
  `DB:HidesSource` is for a source table; ask `DB:IsHiddenSource(name)`
  for a name.
Why: A hidden node stayed on the Gather Route and Gather to cap (they
  passed a name to HidesSource, which then said no), and a hidden mob still
  led a goal and its arrow (2026-12-14). `tools/test_hidelistreach.lua`
  hides a node and a mob and asks each list again.

## Taking out a picture
Lines: \.tga|\\Media\\
Check: Before a file under Media/ is deleted or renamed, grep the whole
  addon for its name. Another screen may use it under the same name.
Why: The heat map's new look dropped `HeatDot.tga`, which the Zone Board's
  kill dots still use (caught before merge, 2026-12-15).

## Words in a window's foot (glass)
Lines: "BOTTOMRIGHT"|SetRoom\(|SIZE_GRIP|VERSION_ROOM
Check: In the glass look the tabs, the version and the size grip share the
  window's foot. Each keeps clear of the others at every width the window
  can grow to, in every language, and inside the one window. Work out where
  each one ends; two pieces given the same inset from the right edge are
  drawn on top of each other.
Why: Farmer's Settings tab and version were drawn over each other once the
  window grew (2026-12-18, `tools/test_settingsversion.lua`).

## Farmer laid into the one window
Lines: FarmerTabs:(LayIn|Grow)|GlassHang|glassTabsInside
Check: In the glass look the tabs and the version sit inside the one
  window (`FarmerTabs.GlassHang`): the window stops that far short of the
  area's foot and its tabs hang under it, never below the area.
Why: In the glass look Farmer's tabs and their glass hung off the one
  window's bottom, as Tradeskills' did before (2026-12-20).

## A value moved off its row's line (Farmer)
Lines: row\.(sub|below|right):SetPoint|subStop|rightWidth
Check: Each line of a row stops short of what is drawn at its own right end.
  When a value moves or goes away, look at every line that kept clear of it.
Why: The Loot tab's count moved onto the icon, and the places under an
  item's name then ran under its price (2026-12-21, `tools/test_textfit.lua`).

## A box that catches a long paste
Lines: SetMaxLetters|SetMaxBytes|"OnChar"|ImportCatch|ImportEmpty|CATCH_EVERY
Check: A box that reads a paste through OnChar has no letter limit and is
  emptied as the letters come in. Don't count on one way the game pastes:
  `tools/test_importwindow.lua` acts out several.
Why: The Take data box held 256 letters at most, so a whole paste could look
  cut and be turned away (2026-12-23).

## A number guessed once and used for hours
Files: ^(Logic/Travel\.lua|Data/Travel\.lua|tools/make_travel\.py)$
Check: A guessed length (a ship's loop, a respawn) is never run forward for
  hours, since a small miss grows each time round. Take it from the client's
  tables, or stop using it after a while. A spot that stands for a thing (a
  sign for its ship) is checked against where the thing itself is.
Why: A zeppelin's loop was guessed at 270 seconds for 356, so its wait was
  wrong within the hour and sent a player the long way round (2026-12-23).

## A window shown again while it fades out
Lines: "fade"|FadeOut|FadeCheer|SetAlpha\(1\)
Check: Showing a window stops its own "fade" first (`Motion:Stop(frame,
  "fade")`). The end of the old fade hides the window, whatever it shows now.
Why: A run's card and a level's banner that came up while the last one was
  fading went away with it (2026-12-25, `tools/test_recapchoice.lua`).

## A gem or button added to the Kills & Loot title bar
Lines: gems\.\w+\s*=|openAnchor|WidthFor
Check: Slim Bar's `WidthFor` counts it. The words on the bar end where the
  last gem starts.
Why: The see-through gem and the Open button came later, and the clock ran up
  against one and under the other (2026-12-25, `tools/test_slimbar.lua`).

## A build over frames that is asked for again
Lines: BuildSoon|MobsSoon|:Choices\(|OnRarity\(
Check: News that comes in while a build runs (a rarity, a price, a kill)
  waits for it to end. Only a changed choice drops it. A new choice that
  changes the board is in `Rankings:Choices()`. A mob the list leaves out
  is left out before it is priced.
Why: Late rarities began the first Rankings list again 12 times, and Near
  My Level priced 1,680 mobs to keep 174: 8 seconds over a blank window
  (2026-12-28, `tools/test_loadingbar.lua`).

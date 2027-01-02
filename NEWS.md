# News

What each release says in the Discord server's #general channel: a few
short bullets per version, in plain words for players, saying what they'll
notice, then one line thanking, by their Discord name, everyone whose
feedback or report led to the changes (each name once; no line when nobody
asked). Each release PR writes the new version's section here next to its
CHANGELOG.md section, and after the upload `tools/post_general.py` posts it
under a line with the addon's name and version that points players to
#announcements for the full list. No link or addon card goes with it. This
is the only report that names players. A version with no section here posts
nothing in #general.
This file does not ship in the addon, but its newest sections do, without
the thanks line: `python tools/make_whatsnew.py` writes them into
Core/WhatsNewText.lua for the in-game What's New window. Run it after
writing a section; the release check refuses a tag while it is behind.

The window shows new features only. Write a section's features first, then
a "Fixes and changes:" line with the fixes and other changes under it: those
go to Discord but stay out of the window, and a section of only fixes puts
nothing in it. Say what each feature does in a few plain words, the way you'd
tell a friend: no hype, no questions to the reader, no exclamation marks
outside the thanks line, no dashes as punctuation, no "now you can". The
tool prints a note for a shipped line that reads like an advert.

## 1.68.0

- Move Your Kill Count: Two new sliders in Settings, on the Tooltips page under Farmer Nameplates, move the kill count on a mob's nameplate: Move Count Left or Right and Move Count Up or Down. Kill Worth moves with it. Both start at 0.

## 1.67.0

- Hide Count After 20 Kills: A new switch in Settings, on the Tooltips page under Farmer Nameplates. With it on, a mob's nameplate stops showing your kill count once your characters have killed 20 of that mob. It starts off.

Fixes and changes:
- Search finds items you pick up off the ground or find in treasure chests, like Blood of Heroes.

## 1.66.1

Fixes and changes:
- Farmer no longer reads your whole drop history again after every kill. With a long history, the longest pause on a kill, and on your first loot after you log in, is about 90% shorter.

## 1.66.0

- Drop Sound: Pick Off, Green, Blue or Epic on the Sounds page in Settings. The sound plays for drops that rare or better. It takes the place of the Green or Better Drop switch, and your old choice stays.

Fixes and changes:
- With Epic picked for Drop Sound, the goblin's voice stays quiet on blue drops.

## 1.65.0

- Loading Bar: When Rankings or Grind to 60 takes a moment to load, a bar shows how far along the list is, like "Loading: 53%".
- Rankings: The first list after you log in takes about 90% less time with Near My Level on, and about 50% less with it off.
- Grind to 60: The first list after you log in takes about 80% less time.

## 1.64.5

Fixes and changes:
- Dungeon mobs saved with English names should change to your game's language. After you update, spend a minute or so outside a dungeon, then type `/reload`. Your kills and drops stay. Some names may stay in English.

## 1.64.4

Fixes and changes:
- With Slim Bar and Grow Upward on, Kills & Loot folds to a bar at the top of the screen when you put it there. The list opens down from it.
- The run clock on Kills & Loot no longer runs under the see-through gem.

## 1.64.3

Fixes and changes:
- The gold banner plays on Kills & Loot again when a mob's drop rates unlock, and no plain gold box is left on the panel.

## 1.64.2

Fixes and changes:
- Gather Route carries on when you walk into another zone. Stops you reach or skip there are marked done.
- The step box goes away with the arrow.
- Gather Route's key on the map goes away with the route.
- The gem on the map button follows its switches.
- Quest sparkles show for new items.
- `/farm heat` names the item the glow is for.
- Slim Bar has room for all of its gems and for the Open button. With Grow Upward on, its bottom edge stays put.
- The unlock banner sits under the timer and the run graph.
- A new run card or level banner no longer vanishes with the one before it.
- The Zone Board keeps its order in a fight, and shows new prices once the fight ends.
- Grind to 60's small panel lays out its rows again when you put it back.
- A chest or node nearby no longer takes the credit for another one's loot.
- The run graph counts each minute in a zone once.
- Catches an hour counts only the casts that were timed.
- A saved farm keeps its own zone when you edit it.
- Rare drops show their names in your game's language, and junk no longer counts as fish.
- Names for more than one mob read right, like Calves and Deer.
- Find a Setting leaves out Colors: when your Window Style hides it.
- Floating panels close the gap when the step box moves off their shelf.
- What's New uses the font you picked.

## 1.64.1

**This round of updates is all about making the Blackthornes addons faster and lighter on memory.** Here is what got better, along with a few fixes.

- Memory: On a fresh install, Farmer uses about 45% less memory.
- Login: Farmer's part of logging in takes about 70% less time.
- Kills: Kills & Loot redraws in about 50% less time after each kill.
- Windows: Farmer's window and the Stats tab open in about 50% less time.
- Search: Results show in about 50% less time as you type.

Fixes and changes:
- Farmer's window stays folded into its round button after a `/reload`.

## 1.64.0

- Kills & Loot Key: Set a key to open and close Kills & Loot. It is Open or Close Kills & Loot, under Blackthornes Farmer in the game's Options, Keybindings. No key is set to start.
- Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.

Fixes and changes:
- The wait shown for a boat or zeppelin goes by how long the ship's round trip really takes.
- A trip from Orgrimmar to Undercity takes the zeppelin that goes straight there, not the one to Grom'gol.
- Take Me There keeps your trip and its steps while you are out at sea.

## 1.63.0

- Two more pop-ups have an off switch in Settings. Goal Done Window, for kill goals, is on the Goals page, and Mob Unlocked Banner is on the Zone Board page.
- With the kill goal window off, you still get the chat line and the sound.
- Both are on to start.

## 1.62.0

- Gather Route: With another gathering addon running, Gather Route also uses the herb and ore spots it saved that you can gather. Your own spots come first. You can turn this off on the Settings Map page.

Fixes and changes:
- A long Gather Route picked from another map picks its stops again by what is near once you arrive.
- The paste box in Take Their Data no longer has a letter limit.

## 1.61.0

- Search: Search lists the spots nearest your level first, then your own zone, then the best drop. Goals pick a spot with a known level when there is one.
- Speed: Farmer loads faster at login and uses less memory. The Grind tab opens at once after a kill, and Search answers faster.
- Grind to 60: The arrow stands on the heading the list follows. A click on Per Kill puts the best mobs on top.
- Grind tab: The pages come first and stay put. The mob types show only on the pages that use them.
- Farms tab: Recent Runs has more rows, and dates fit in every language.

Fixes and changes:
- Clear in the middle of a timed run keeps the run's gold in its gold an hour.
- Saved Farms counts what you looted, even when you mail, sell or bank it before the run ends.
- A saved farm's run carries on after a /reload.
- Runs older than two weeks say how many weeks or months ago they were. Best day on the Stats tab does the same.
- Kill cheers show a mob's zone in the usual way, like "Gray Wolf (Westfall)".
- The Farms tab shows zones in your game's language.
- The Grind tab and Gather Route price newly found items, the same as Kills & Loot.
- Kills & Loot shows the hourly number once while the run graph is open, and the graph's line ends at its edge.
- In the glass look, notes that float at the top of the screen, like "Your bags are full.", have a dark back.

## 1.60.8

Fixes and changes:
- The marks on the round window buttons (close, fold, swap, lock, See-Through) are drawn in one matching style, and read better over a bright world.
- The lock shows open while a panel can move and shut while it is locked.
- The See-Through button is an empty ring while off, and half gold while on.
- The heat map eye on Zone Board and Grind to 60 rows is a filled gold eye while on and a grey outline while off.
- Drop-down arrows, the search box, right-click menus, lists that open and shut, and done checks have new marks to match.
- On the Kills & Loot panel's Loot tab, a long list of mobs no longer runs under the price.
- Every vein you mine gets its mark on the map and minimap.

## 1.60.7

Fixes and changes:
- On the Grind tab, the "MOB" heading no longer shows on top of the Gather Route.
- In the gather route window, the close, fold and lock gems no longer sit on the first stop.
- The kill count below a nameplate no longer covers the spell name while a mob casts.

## 1.60.6

Fixes and changes:
- In the glass look, Farmer's tabs no longer hang below the bottom of the one window.
- Mob faces sit inside their round ring.
- On the Kills & Loot run graph, each loot square shows the item's quality color.
- Take Me There on a Grind to 60 mob on the other continent shows the way in Polestar.
- Rankings and the Grind to 60 panel show the same number for a mob. Rankings' estimates add the coin your kills give at that level.
- With Outside Dungeons Only on, a mob that also lives outside dungeons stays on Rankings.
- What's New: Open in Settings only opens the window. A second click no longer closes it.

## 1.60.5

Fixes and changes:
- When you gather in a group, ore, herbs, fish and clams count once on the kills panel, not twice.

## 1.60.4

Fixes and changes:
- After you level up, the Lockpicking Route shows the chests that give skill again, not grey.

## 1.60.3

Fixes and changes:
- In the glass look, words have a soft shadow.
- In the glass look, lists are a step darker, and filter and heading rows a step lighter.
- In the glass look, a soft light runs just inside the window's edge.
- A mob killed near a zone line, or in a named spot inside a zone, stays on one line on the kills panel, not two.

## 1.60.2

Fixes and changes:
- In the glass look, grey words and red numbers are easier to read.
- In the glass look, grey, blue and purple item names are easier to read. Shaman names take the same lighter blue.
- In the glass look, words on the picked row and on the row under the mouse are easier to read.

## 1.60.1

Fixes and changes:
- Try Glass on the new look card, and the Reload buttons in Settings, reload your game again.
- In the glass look, the Settings tab no longer covers the version number.

## 1.60.0

- Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.
- In the glass look, money shows as coin pictures.

## 1.59.1

Fixes and changes:
- The game's XP bar no longer stays invisible after you turn off Farmer's XP bar.

## 1.59.0

- Rogues can turn on Route Mode on the Lockboxes page. It walks you from chest to chest to level Lockpicking.
- Footlockers you haven't opened yet show on the Lockboxes list while they still give you skill.

Fixes and changes:
- The Lockboxes list no longer shows mobs with no level in every level band.

## 1.58.3

Fixes and changes:
- The window no longer opens again on Butler after you leave a vendor.

## 1.58.2

Fixes and changes:
- With sparkles on, a dead mob you can loot no longer shows an empty health bar.

## 1.58.1

Fixes and changes:
- Each addon now has its own section, with its name, on the Key Bindings page.

## 1.58.0

- Kill spots on the map show as a gold wash in three steps, the busiest brightest. The minimap shows it too, fainter.
- With Blackthornes UI, buttons, switches and gems take its new look.

Fixes and changes:
- With Polestar picked under Arrow:, Take Me There no longer opens a place already checked off.
- Goals, Grind to 60 and Gather Route in Polestar no longer check off the next place in the same zone.
- The route map's Next stop line shows in every language.
- Lockboxes keep both camps when a mob drops boxes at two camps in one zone.
- On the fishing panel, This Spot's Caught: and Total: count the spot over all time.
- Time on Pause no longer counts as time at a fishing spot.

## 1.57.2

Fixes and changes:
- Shared drops take in new players again once the list is full.
- A mob that comes back where its old corpse lay can be skinned again.
- Farmer no longer saves creature types for town folk and other friendly NPCs, which keeps your save smaller.
- Windows with buttons the game guards in a fight wait for the fight to end before they move below Blackthornes UI's bar.

## 1.57.1

Fixes and changes:
- On World Drops, the hovers on the column headings name the color you picked.

## 1.57.0

- World Drops on Rankings: click Uncommon, Rare, Epic or Legendary at the top, and open a level band to see those items.

Fixes and changes:
- With Blackthornes UI, windows stay below its bar only while the bar is along the top of the screen.

## 1.56.2

Fixes and changes:
- Nodes you hide stay off the Gather Route and Gather to Cap.
- A mob you hide no longer leads a goal's Where list or its arrow.
- Looting a goal item with the Search tab open no longer stutters.
- Gather to Cap's gold an hour follows new auction prices.
- With the session timer on, Slim Bar's run, gold an hour and kills all follow the timer.
- "Last Time:" shows each character's own last run.
- Your Run and Last Time count the coin from your first kill.
- Set Default puts the "Arrow:" pick back.
- The game's XP bar, when faded, takes no clicks.

## 1.56.1

Fixes and changes:
- Farmer is no longer named when the game blocks an item used from your bags.
- The round See-Through button on the Zone Board and the Grind to 60 small panel takes the box away again.
- Chests show in pale gold on the Farm HUD, not green.
- On the Lockboxes and Rares lists, the gold edge leaves a row when you put its arrow away.

## 1.56.0

- The Fishing window has a Use Lure: row. Turn it Off and the Fish key casts without a lure.

## 1.55.2

Fixes and changes:
- A small update. Nothing changes in how you play.

## 1.55.1

Fixes and changes:
- A running gather route no longer slows the game.

## 1.55.0

- Rogues get a Lockboxes chip on the Grind tab. It shows where to find lockboxes and how much Lockpicking each needs.
- Chests that need Lockpicking get a map pin once you open one.
- Kills & Loot and the Zone Board have a round See-Through button to turn it off and on.

Fixes and changes:
- Buttons on see-through panels keep their words sharp.
- The See-Through row for the Zone Board works again.
- The Panel Style menu says "Transparent" in place of "Quest List".

## 1.54.2

Fixes and changes:
- On a Deutsch client, a mob's second name shows its kills on the tooltip and nameplate.
- On a Deutsch client, kill goals, Kill Time and kill XP count a mob's second name as the same mob.
- On a Deutsch client, click to target on the Zone Board finds the mob by either name.
- Trips keep the right spot for where your Hearthstone lands.

## 1.54.1

Fixes and changes:
- The Grind Style menu shows each name in full.
- On a narrow Grind to 60 panel, the title steps aside while the Grind Style box shows.

## 1.54.0

- The Cast plaque shows your fishing bonus from lures, poles and gear.
- New fishing switches: See-Through Window and Key Skips Lures. Both start off.
- Middle-click the minimap button to bring back Kills & Loot.
- On a Deutsch client, a mob with a male and a female name counts as one mob.

## 1.53.0

- The Rankings tab has a search box. Type a mob, zone, drop or level to find it.

## 1.52.0

- The Gather Route window has no border now. Its buttons show when your mouse is over it.
- The Gather Route window has a lock gem to keep it in place.
- With Polestar as your arrow, Gather Route follows the walk between stops, not a straight line.
- With Polestar as your arrow, Gather Route gets its own tab in Polestar.

Fixes and changes:
- Polestar moves on to the next Gather Route stop instead of stopping after the first one.
- With Polestar as your arrow, our route lines stay off the minimap.

## 1.51.0

- The Zone Board and the Grind to 60 mini panel have no border now. Their buttons show when your mouse is over them.
- The Grind to 60 mini panel shows the mob to kill now. Show More opens the rest.
- A new lock gem keeps Kills & Loot, the Zone Board or the Grind to 60 mini panel in place.

Fixes and changes:
- Like Quest List under Panel Style is now called Borderless.
- Grind to 60 rows stay lit under the mouse.

## 1.50.3

Fixes and changes:
- Data you take from a player whose game is in another language now lands in the right zone.
- Data taken before this update stays in its own zone until you remove it and take it again.

## 1.50.2

Fixes and changes:
- Moving the mouse over the top line of the Grind to 60 small panel no longer shows an error.

## 1.50.1

Fixes and changes:
- Pressing Remove again on an import that was cut short no longer takes away your own kills and loot.
- With All Zones on, Grind to 60 stays in your zone when another zone has a mob with the same name.
- XP a kill counts the group bonus when you are rested.

## 1.50.0

- Grind to 60 has an All Zones switch that adds mobs near your level from every zone.
- Grind Style splits Most Gold into Gold Per Hour and Gold Per Kill.

## 1.49.0

- Grind to 60 has a Grind Style choice: New Mobs First, Most Gold, Fastest Leveling or Easy Kills.
- Right-click a mob on Rankings and pick Take Me There to get an arrow to it.

Fixes and changes:
- Buttons that start an arrow say Take Me There.
- Putting the arrow away during a Zone Board hunt ends the hunt.
- The arrow names a zone once.

## 1.48.0

- Right-click a Grind to 60 row and click Show Skipped. A small window lists every mob and zone you skipped, each with Bring Back.

Fixes and changes:
- Open Clams and Sacks set to Automatically opens the ones already in your bags.
- The Open button stays shown when Open Clams and Sacks is set to Automatically.

## 1.47.0

- With Polestar picked, your goals go in a Goals tab in Polestar, and Grind to 60 gets its own tab with the kill count and the next mobs. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:.
- Grind to 60 remembers the mobs and zones you skip. Right-click a row and click Bring Back to put one back.
- The Grind to 60 small panel resizes, and its long names fit.
- A goal leads with the place that drops the item most.

Fixes and changes:
- Grind to 60 leaves out rares and named mobs.
- Grind to 60 keeps Per Kill and the order in step when you change Vendor Prices, Exclude Rarity or My Data Only on Rankings.
- The Grind tab and the small panel both show the Move On mob when you reach it.
- Polestar keeps a Grind to 60 lead when you reach it.
- The goal arrow puts itself away about 3 seconds after you arrive when TomTom or Polestar shows the way.
- With Polestar picked and then turned off, TomTom gets the place.
- With Polestar picked and a goal that has no place to point to, the Farmer arrow stays away.

## 1.46.0

- The Grind tab has Grind to 60. It lists the mobs near your level in the zone you stand in, best gold a kill first, with a Move On line and a small panel. When no mob here fits, it lists zones that do, each with Take Me There. To turn it off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Grind to 60 Tab:. 4. Turn it off.
- Farmer can hand its arrow to Polestar. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.
- The goal arrow shows "You're there" for about 3 seconds after you arrive, then puts itself away. On a gathering walk it moves on to the next spot.

Fixes and changes:
- Kill Time counts fights with a friend in the party and chains of pulls.
- Kills & Loot redraws less while you loot, so looting runs smoother.
- The numbers on the Loot tab medals stay sharp while the panel is see-through.
- The mob tooltip goes away as soon as the mouse leaves the click-to-target button.

## 1.45.1

Fixes and changes:
- Rankings fills in faster.
- The numbers on the Top 15 gold, silver and bronze medals stay sharp while the panel is see-through.

## 1.45.0

- Settings for all five addons open in one window. To open it: 1. Open Farmer. 2. Click Settings.
- Buttons are dark metal plates with gold words, and the main button is bronze.
- See-through panels get a thin black outline on their words and lighter grey words while the mouse is off them.
- Kills & Loot, Run Recap, the XP bar, Rankings, Stats, the loot table, Rares, the Zone Board, Goals, Saved Farms, Fishing and Gather show fewer extra lines. The numbers that matter are larger.

## 1.44.0

- Mob tooltips show how long you take to kill that mob, once you have five fights on it. Rankings has a Kill Time column. To change the tooltip line: 1. Open Farmer. 2. Click Settings. 3. Open the Tooltips page and find Kill Time:. 4. Pick Off, Shift or Always.
- Rankings has a new My Data Only box that counts only kills you made yourself. It starts off. To turn it on: 1. Open Farmer. 2. Click the Rankings tab. 3. Tick My Data Only.

Fixes and changes:
- The rank on the Kills & Loot cards and the rank-up pop-up follow My Data Only as soon as you tick or untick it.
- Kill Time keeps its fights for a mob that is killed in a second zone.
- Stop on the session timer shows the Run Recap card when you have not picked a recap style.

## 1.43.0

- Your Run can show as a card, as one chat line, or not at all. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Kills page and find Run Recap:. 4. Pick Card, Chat Line or Off.

Fixes and changes:
- The Fishing window keeps its words showing when you point at the Caught, Total and Gold an Hour strip, and at the lure rows.

## 1.42.3

Fixes and changes:
- Windows no longer have the pointed name plate on top. The name sits in the top left corner.

## 1.42.2

Fixes and changes:
- Search, the Grind tab and Rares show every spot and drop the same way.

## 1.42.1

Fixes and changes:
- What is inside a trunk you open after a catch now counts toward a fishing spot's worth per cast and the gold on the Fishing Panel.

## 1.42.0

- Each rare on the Grind tab's Rares list shows its small moving face. To turn faces off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Zone Board. 4. Switch off Mob Faces:.

Fixes and changes:
- The Mob Faces switch is no longer greyed out when the Zone Board is off.

## 1.41.0

- The Zone Board starts short. Show More opens the whole board.
- The arrow keeps the way you are on unless a new one is clearly quicker, takes the Deeprun Tram, starts with a Mage or Druid teleport you know, and goes around zones far above your level and the other side's towns.
- Boat and zeppelin steps tell you when the next one leaves, after your first ride. Walks over a zone line follow the roads and tunnels you have walked.
- When you die, the arrow points to your body, and gold dots on the minimap show the walk ahead.
- To change any of these: 1. Open Farmer. 2. Click Settings. 3. Open the Goals page. 4. Find Use Teleports:, Walk Around Danger:, Trail on Minimap: and Lead Me to My Body: next to Guide Me:.

Fixes and changes:
- The one window stays on screen when a page makes it taller, and after a change of screen size or UI scale.
- Mobs pulled over a zone line no longer show as camps in the other zone on the Zone Board and the Grind tab.
- Less stutter after login, in big fights and when mobs move in the rank-up pop-up.

## 1.40.1

Fixes and changes:
- The Stats tab counts a dear item at its real auction price once that price holds on a later day.
- Coin from a kill shows in the loot feed on Russian and Chinese clients.
- Set Default puts the Kills & Loot panel back at its default height when Grow Upward is on.

## 1.40.0

- The Kills & Loot panel can keep its bottom edge where you put it and grow up as it fills. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open the Kills page. 4. Switch on Grow Upward:.
- Type /farm charts reset confirm to clear the Stats tab. Kill tallies and drop records stay.

Fixes and changes:
- The Stats tab no longer counts an odd auction price far above an item's usual worth.
- Kill counts beside mob nameplates show again after a fight.

## 1.39.1

Fixes and changes:
- Closing the goal arrow with the red X also takes off the gold map marker and forgets what it pointed to.
- Taking Farmer's waypoint off TomTom, or clearing it from TomTom's arrow, puts the arrow away for good.
- A newer Blackthornes arrow puts this one away for good once it has shown.

## 1.39.0

- A Zone Board click that targets a mob plays a short sound and writes "Next target:" and the mob's name in chat. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Zone Board. 4. Use Alert Sound: and Alert in Chat:.

## 1.38.0

- Click a mob on the Zone Board to target it and put a skull on it.
- Each Zone Board row shows a ring of kills and a small moving face of the mob. To turn the faces off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page. 4. Switch off Mob Faces:.
- Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.

## 1.37.1

Fixes and changes:
- Sparkles show after you log in. You no longer need to tick Sparkles off and on.
- Sparkles need the game's Interact Key. Farmer turns it on for you. If you turned it off in the game's settings, tick Sparkles off and on to have Farmer turn it back on.

## 1.37.0

- Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.

Fixes and changes:
- The Fishing window and One Key Fishing pick the best lure your skill can use.
- Group roll loot shows in the loot feed and counts toward a kill goal only when you get the item.

## 1.36.0

- Pasting another player's data no longer freezes the game, and you can paste every part in a row.
- Data from a game in another language joins your own zones, veins and mobs.

Fixes and changes:
- Grouped, your gold counts only your share of the coin.
- Put Everything Back puts back the rank-up pop-up, XP bar, Fishing Buttons and goals panel.
- A killed rare stays killed when you point at its corpse.
- The fishing check no longer raises an error inside a dungeon.
- The vendor window sits under the stack split pop-up.
- The fold gem tooltip reads right on a folded window.

## 1.35.1

Fixes and changes:
- Pointing at or targeting a mob inside a dungeon no longer causes an error.

## 1.35.0

- The Grind tab has Rares and Treasures. Each row shows where it is, what it can give and a Show Way button.
- Rares and treasures can show on your world map. Both start off.
- A sound can play when a rare comes into view. It starts off.

Fixes and changes:
- The search knows 185 more items and the mobs that drop them.

## 1.34.0

- A see-through Farm HUD ring shows your saved spots near you and points to the next stop on your route.
- Kills & Loot has a Slim Bar, a small graph of your run and a Run Recap that stays until you close it.
- Move Windows lets you drag every Farmer piece into place.
- Names show under the search box as you type.
- New Font, Colors and Fold Gem choices on the All Addons page.

Fixes and changes:
- Quest counts no longer borrow the count of a mob with a longer name.
- The minimap button stays where a button drawer puts it.
- Friendly NPCs show their title again after Farmer is turned off.
- The Rankings tab opens without a stall.
- Kills & Loot adds a kill with much less work.
- Mobs in Forever's own dungeons show their names.
- One Key Fishing casts with the Camper's Lure.
- Lists use a hand-drawn scroll bar, so dragging down scrolls down.
- Shift tooltip lines sit at the bottom of the tooltip.
- The route arrow follows the plan's new next stop, and a stop counts as reached from 90 yards.
- Grind to 60 is gone.

## 1.33.4

Fixes and changes:
- Various bug fixes for Farmer.

## 1.33.3

Fixes and changes:
- Various bug fixes for Farmer.

## 1.33.2

Fixes and changes:
- The guide arrow is now a slim bar that takes less room.

## 1.33.1

Fixes and changes:
- Mobs whose names start with a quote, such as "Squealer" Thornmantle, show on the Zone Board.
- Tabs switch more smoothly.

## 1.33.0

- Your Way There is now a small see-through box with only your current step and a dial that points the way.

Fixes and changes:
- Mobs you can attack, such as the Dalaran mobs at Ambermill, stay on the Zone Board.

## 1.32.0

- The All Addons page in Settings has a Set Default button. Click Confirm and this addon's settings go back to how they started.

## 1.31.1

Fixes and changes:
- The Exclude Rarity filter works the first time you open it.

## 1.31.0

- A new Near My Level box on Rankings and Estimates lists only mobs close to your level. It starts off.

## 1.30.1

Fixes and changes:
- The Zone Board unlock card and the New Best banner no longer show on top of each other.
- A mob that respawns where its old corpse lay adds to your kill count.


## 1.30.0

- Right-click a mob on the Zone Board to hide it in that zone. Show Again brings it back.


## 1.29.1

Fixes and changes:
- Mob names that end in "man" show as written, like Shaman.

## 1.29.0

- Windows fold into a round button. Kills & Loot shows your kills on it, and Goals shows goals done.

Fixes and changes:
- Folding the One Window no longer shuts it for good.

## 1.28.0

- Panels and rows have a warm brown-black look.
- Kills & Loot and Goals can look like the game's quest list. Pick Borderless under Panel Style on the Windows page.
- Item rows link in chat and try on gear.
- Farmer has its own key in Key Bindings.

## 1.27.2

Fixes and changes:
- Fishing schools count again when you mouse over them. Type /farm fishing check to see what the game reports.
- Kills and drops go to the right mob again.

## 1.27.1

Fixes and changes:
- The trip line and stop dots now draw on the world map.
- Item search in Deutsch and other languages finds items you looted that the shipped data lacks.
- The Route Window clears after a fight.
- Clear Panel keeps a saved farm run's gold.

## 1.27.0

- Every window has a gold gem on its title bar. Click it to switch between the one window and separate windows.
Fixes and changes:
- Gather Route moves on to the next stop once you are within 30 yards.

## 1.25.0

- The Kill Heat card starts smaller, and you can size it.
- A mob's card shows what you picked from its pockets.
- A new Exclude Rarity choice leaves rarities out of worth per kill.

## 1.22.1

Fixes and changes:
- Various bug fixes for Farmer.

## 1.22.0

- New Marker Size choice makes the marks on your maps smaller or bigger.
- Blackthornes now has one button on your addon bar.
- Settings pages sit in the same order in every Blackthornes addon.
- At a vendor, the window opens on Butler.
- Various bug fixes for Farmer.

## 1.21.1

Fixes and changes:
- The window stays where you drag it.
- On the minimap, a route shows each stop as a thin gold ring and TomTom's pin steps aside.
- Picking herbs out of order now moves your route on.

## 1.21.0

- Farmer has a new Farms tab. Save a farm and run it again with one click.
- Pick the zone and the mob you want, and the best drop chance shows first.

## 1.20.0

- Farmer's new Dock to the Map box lets Where to Farm sit beside the world map.
- Settings is sorted into clearer pages, with an All Addons page for what every addon shares.
- The window can dock in more places and you can resize it by hand.
- Small pieces line up on shelves instead of piling in one spot.
Fixes and changes:
- Where to Farm opens over the main window again.
- Where to Farm and the Fishing Panel no longer cover the bags or the map.
- Kills & Loot redraws faster in long sessions.

## 1.19.1

- There's a new Gather Route. It plans a short loop through the herb, ore and skinning spots you've mapped, and the arrow leads you stop to stop. Turn it on in the Map & goals page of Settings.
- The Grind tab has a Route Mode box on the Herbs, Ore and Leather pages that shows your route.
- A small Route Window can sit on your screen while you run a route. It has a Leveling Mode that puts spots that still give skill first.
Fixes and changes:
- Mobs in City of Dalaran show their names.

## 1.18.0

- There's a session timer for your Kills & Loot panel, with Start, Pause and Stop. You turn it on in the Kills page of Settings.
- Rankings can now price every drop at what a vendor pays. It's a box on the Rankings tab.
- Secret Bait shows up in the Add Lure list.
- Hover a row in the loot feed to see the item's tooltip.

## 1.17.0

- In a group, the quest count over a mob can now show only your own quests. It's a box on the Map & goals page.
- Gear that binds when worn can use its own TSM price. You pick it on the Loot page.
Fixes and changes:
- The search rows lost their extra hint line.
- Farmer uses less memory now.

## 1.16.0

- You can pick which TSM price to use, on the Loot page. It starts on the recent price.
- In a group, only the loot you really got counts now.
Fixes and changes:
- Items that showed a question mark in the loot lists now show their icon.
- The Price Order row explains when it applies.

## 1.15.0

- Windows now remember where you drag them, so they come back in the same spot.
- A new button on the General page puts every window back where it started.

## 1.14.0

- There is a new box that mutes every sound from all the Blackthornes addons at once. It starts off, so nothing changes until you tick it.

## 1.13.0

- Pick where the quest count sits next to a mob's name: above, below, left or right.
- The quest count is bigger and brighter, so it is easier to read.
- It still starts on the right, so nothing moves unless you pick a new spot.

## 1.12.0

- There is a new little gold gem on the world map. One click hides all of Farmer's marks, and another brings them back.
- Right-click the gem to choose which marks to hide.
- Camp swords now only show while the Grind tab is open.

## 1.11.0

- Pick a sound for when you find a node. Your character can call out, a peon can say he is ready to work, or you can get a little ping.
- It starts off, so you only hear it if you choose it.

## 1.10.2

Fixes and changes:

- A goal keeps the item you named, so Salt stays Salt.
- The quest count shows over quest mobs again.
- Holding Shift over a tooltip no longer causes an error.

## 1.10.1

Fixes and changes:

- The fishing panel shows what you caught, not a cast count.
- Cast and Add Lure are the same height now.

## 1.10.0

- Loot Beacons put a beam over the body in front of you while it still has loot. You can pick the color and size. Turn it on in Settings, on the Loot page.

Fixes and changes:

- Search finds items by their Deutsch names on a Deutsch client.

## 1.9.3

Fixes and changes:

- Fixed an error that popped up when you killed a mob.

## 1.9.2

Fixes and changes:

- The quest count is back on mob nameplates, and it still stays off the level.

## 1.9.1

Fixes and changes:

- The quest count over a mob no longer sits on top of its level.

## 1.9.0

- A new box in Settings, on the Map & goals page, called My Professions Only. Ticked, only the herbs, ore and fish your character can gather light up. It starts off.

Fixes and changes:

- Veins now get their beam on Deutsch (German) and other non-English games.

## 1.8.1

Fixes and changes:

- If you share your drops, they now go to one more of our characters. It is still off until you turn it on.

## 1.8.0

- You can turn off the beam over your fishing bobber if it hides the bob. It is in Settings, on the Map & goals page, under Sparkles.

## 1.7.0

- You can drag the Top 15 window where you want it. Set Default in Settings, on the Kills page, puts it back.

## 1.6.6

Fixes and changes:

- Herbs with Forever's new names, like Wilted Peacebloom, now always get a beam in the right skill color.

## 1.6.5

Fixes and changes:

- The interact plate stays off NPCs when friendly NPC nameplates are off. Beams still show on herbs and ore.

## 1.6.4

Fixes and changes:

- One Window keeps its size when it docks while folded.

## 1.6.3

Fixes and changes:

- Fish in the Fishing panel show their icons.
- The Add Lure button shows a dimmed lure icon when you have no lures.

## 1.6.2

Fixes and changes:

- The quest count on nameplates no longer covers the mob's level.
- Sparkles no longer turn the game's Interact Key back on after you turn it off.

## 1.6.1

Fixes and changes:

- Various bug fixes for Farmer.

## 1.6.0

- Drop rates on a mob's loot table count your guild's kills too, once you've killed that mob 20 times yourself. Guild sharing has to be on.

Fixes and changes:

- Various bug fixes for Farmer.

## 1.5.2

Fixes and changes:

- Various bug fixes for Farmer.


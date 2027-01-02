# Long notes moved out of CLAUDE.md

Moved word for word, nothing deleted. CLAUDE.md lists each heading; grep it here with `grep -n '^## ' Docs/claude-notes.md`, then read about 150 lines at a time. Add new feature notes here, not in CLAUDE.md.

## What Tradeskills provides

Tradeskills is the house standard for layout (`Core/ Data/ Logic/ UI/
tools/`), palette, module registry and tooling; check it before inventing a
convention. Its `docs/FOREVER_API_FINDINGS.md` records what the Forever client
actually does.

At runtime it is Farmer's source of auction prices. `Logic/Value.lua` reads,
inside a pcall and read only:

```lua
_G.BlackthornesTS.Prices:GetValue(itemID)   -- Tradeskills' smoothed market value, in copper
```

Since 2026-10-14 Farmer also asks, in a pcall, to hear when a scan
finishes (`_G.BlackthornesTS.Prices:WatchScans(fn)`, see "Your top 15
after an auction scan"). Nothing is copied, nothing is written back, and there is no TOC dependency.
Tradeskills itself fills gaps from TradeSkillMaster, then Auctionator
(2026-10-12; the owner allowed naming both in public). Without Tradeskills,
Farmer reads them itself (`Value:OtherPrice`: `TSM_API.GetCustomPriceValue
("DBRecent", "i:<id>")`, then `Auctionator.API.v1.GetAuctionPriceByItemID
("Blackthornes_Farmer", id)`, in a pcall, kept 60 s), "TSM and Auctionator"
on the Loot page (`otherPriceAddons`, on unless unticked, never rename it;
`tools/test_otherprices.lua`); with none of them, the vendor price.
"Price Order:" under it (the owner, 2026-10-26) picks TSM First (the
default) or Auctionator First (`priceOrder`, "tsm" or "auctionator", nil
reads as TSM; account wide, never rename it; `Value:PriceOrder`,
`SetPriceOrder` forgets the kept answers). Tradeskills has the same choice
for its own order. "TSM Price Source:" under that (a player asked, the
owner said build it, 2026-11-13) names the TSM price `FromTSM` reads:
DBMarket, DBMinBuyout or the player's own TSM custom price
(`tsmPriceSource`, account wide, nil or empty reads DBRecent, the owner's
pick the same day; never rename it; `Value:TSMSource`, `SetTSMSource`
clears `otherCache`). A source `TSM_API.IsCustomPriceValid` refuses, or
one with no price for an item, falls back to DBRecent, and the note under
the box says so; an item DBRecent has no price for reads DBMarket quietly
(`TSM_FALLBACK_SOURCE`), so a price never goes blank. Greyed while
`otherPriceAddons` is off. Tradeskills has the same box and key. Tested in
`tools/test_otherprices.lua`.
"TSM BoE Price Source:" under it (a player asked, the owner said build it,
2026-11-14) names a second TSM price for gear that binds when worn
(`Value.IsBoEGear`: item class 2 or 4, bind type 2; `tsmGearPriceSource`,
account wide, nil or empty reads the TSM Price Source; never rename it;
`Value:TSMGearSource`, `SetTSMGearSource` clears `otherCache`). A gear
source TSM refuses, or one with no price for an item, falls back to the TSM
Price Source; gear whose bind type the client hasn't loaded yet reads the
TSM Price Source and isn't kept. Tradeskills has the same box and key. Tradeskills'
`CLAUDE.md` asks its side to keep that global, `Prices` and `GetValue(itemID)`
stable; if Farmer needs more from it, change both repos together.

CurseForge project IDs: Farmer **1710618**, Tradeskills **1710638**. Both
release the same way (a `vX.Y.Z` tag on `main`, checked clear to post before
upload; see the README under Releasing). v0.2.0 of both is on CurseForge.

## What Tradeskills calls here

Tradeskills' Gather tab has a **Set goal** button that makes a goal here for a
material its craft queue needs. It shows only when Farmer is loaded and
calls, inside a pcall:

```lua
_G.BlackthornesFarmer.Goals:Find(name)            -- optional
_G.BlackthornesFarmer.Goals:Set(name, amount[, itemID]) -- goal table, or nil and why; the ID (2026-12-06) is kept as goal.id for the icon and count
_G.BlackthornesFarmer.GoalsUI:Show()
_G.BlackthornesFarmer.Goals:Remove(name)          -- true when there was one
```

Since 2026-10-11 a goal Set goal made follows Tradeskills' queue: when the
queue changes, Tradeskills calls `Goals:Set` again with the new amount, or
`Goals:Remove` when nothing queued needs it, but only while the goal's
`target` is still the one it set (a goal the player changed here is left
alone). Keep the `_G.BlackthornesFarmer` global, `Goals:Find`, `Goals:Set`
(returning the goal with `item`, `target`, `have` and `done`, or nil and a
reason), `Goals:Remove` and `GoalsUI:Show` stable.
If one has to change, change Tradeskills' `Logic/FarmerGoals.lua` too.

Goals belong to the character that set them (`goal.owner`, its GUID since
2026-10-11; "Name-Realm" before, still read as that character's by
`Goals:IsOwner` and given the GUID when it gathers toward it or changes
it), since a goal counts one character's bags, so `Find` and `Set` act on
the character playing. A goal saved before owners existed shows on every
character until one gathers toward it or changes it.

## Craft or farm (Tradeskills' Your time view)

The owner said yes (2026-10-15, from a mockup) to weighing a craft's
materials farmed against sold as they are and against bought. Tradeskills
works it out (its `Logic/CraftOrFarm.lua`, the Profit tab's YOUR TIME
view) and asks Farmer how long you take to farm one of a material, inside
a pcall, read only:

```lua
_G.BlackthornesFarmer.Pace:ForItem(item)   -- item ID or name
  -- { seconds, kind ("kill", "skin", "gather"), source, zone, samples,
  --   perAction }, or nil and { samples } while too little is behind it
```

`Logic/Pace.lua` reads only the player's own play: kills at the mob's own
pace (`Stats:SecondsPerKill`, never the average over every mob), skins
(`skinLog`) at that pace, and gathers (`gathering.pace`), each source only
once `MIN_SAMPLE` (20) are behind it; the fastest wins. Never a database
rate and never guild data. Hidden items and sources are left out. Laid
out once as a lookup by name, kept `KEEP` seconds. Tested in
`tools/test_pace.lua`. Keep the call and fields stable; if one changes,
change Tradeskills' `Logic/CraftOrFarm.lua` too.

Back the other way, the material tooltip (`UI/ItemTooltip.lua`) adds
"Sold as it is" and "As CRAFT", each gold an hour, under the farming line
when Tradeskills names a craft that pays more for your time:

```lua
_G.BlackthornesTS.CraftOrFarm:ForMaterial(itemID)
  -- { name, recipeID, perHour, rawPerHour }, or nil
```

"Craft or sell" under Tooltips on the Map & goals page
(`itemTooltipCraft`, on unless unticked, never rename it) and `/farm
tooltip craft [on|off]`. Tested in `tools/test_itemtooltip.lua`.


## Find a material (Tradeskills' Disenchanting tab)

The owner said build it (2026-10-16): Tradeskills' Find a material view
lists, for one enchanting material, the mobs whose drops break into it,
from the player's own kills only. `Logic/DisenchantFarm.lua` answers,
inside a pcall, read only:

```lua
_G.BlackthornesFarmer.DisenchantFarm:Best(gives, max)
  -- gives(itemID): how many breaking one gives on average, asked once each
  -- { { mob, zone, shownZone (Spots.Show), kills, perKill, seconds, perHour,
  --     items = { { id, name, corpses } } } }, best a kill first
_G.BlackthornesFarmer.DisenchantFarm:DroppedBy(itemID)  -- mob that dropped it most, or nil
_G.BlackthornesFarmer.DisenchantFarm:Show(mob)          -- opens the loot table; true when it did
```

Only `Harvest.records` (never shipped or guild data), a mob by name and
zone once `MIN_SAMPLE` (20) corpses are behind it, suffixes grouped
(`GroupedItems`), hidden mobs and items left out, an hour only at the
mob's own pace (`Stats:SecondsPerKill`). Nothing is written. Tested in
`tools/test_disenchantfarm.lua`. Keep the calls and fields stable; if one
changes, change Tradeskills' `Logic/MaterialFinder.lua` too.

## Farmed (Tradeskills' Profit by method)

The owner said build it (2026-10-16): an auction sale Tradeskills knows
no cost for goes under "Farmed" when you got the item yourself, not
"Other sales". `Logic/Looted.lua` answers, inside a pcall, read only:

```lua
_G.BlackthornesFarmer.Looted:Has(item)   -- item ID or name; true or false
```

Only the player's own `Harvest.records`, `gathering.nodes` and
`fishing.spots` (never shipped or guild data), laid out once as a lookup
by name and ID and again when a corpse, gather or cast is recorded, at
most every `GAP` seconds. Nothing is saved. Tested in
`tools/test_looted.lua`. Tradeskills' Sell list (its
`Logic/SisterKeeps.lua`, the same day) also reads `Butler:Advise` and
`Value:Contents(name)`, so keep those as they are too. If one changes,
change Tradeskills' `Logic/MethodProfit.lua` and `Logic/SisterKeeps.lua`.

## Goblin Gold (Tradeskills' gold bar)

The owner said build it (2026-10-20, from a mockup): Goblin Gold's hover
card shows this week's gold from mobs beside how many you killed and what
their loot was worth. Tradeskills asks, inside a pcall, read only:

```lua
_G.BlackthornesFarmer.Stats:KillsAndLoot(7)   -- { kills, loot, coin } over the last 7 days, today in
```

From `farmStats.days` only (the player's own play, account wide): `loot`
is `drops` plus `grey` as priced when looted, never gathering or fishing.
Tested in `tools/test_stats.lua`. Keep it stable; if it changes, change
Tradeskills' `GoldGoal:Sources` too.

## Kill goal

A player asked, the owner said build it from a mockup (2026-10-20): a goal
of a number of kills, of any mob or one, and a summary when it is done.
`Logic/KillGoal.lua` keeps one per character by GUID in
`killGoals[guid] = { goal, last }` (account wide, never rename it): the
goal counts only kills from the moment Start is pressed
(`KillGoal:Corpse`, from `Tracker:Record`, never skinning windows), each
corpse once (a later window on it adds its new items, `corpse[3]`), its
coin, items by mob, farming time (gaps under `BREAK`) and XP
(`GainedXP`, from `XP:Update`). It lives apart from `ns.db.goals`, so
Butler, Tradeskills and the arrow never see it. It shows first in the
Goals panel (`GoalsUI:List`, a sword, "N to go" and time left at your
pace) with the usual 25%, halfway and 75% tags; it never names or hints
at the kill milestones. Done, `last` keeps the summary and
`UI/KillGoal.lua` opens Goal Done! (Time, Gold, Gold an Hour, XP Gained,
WHAT EACH MOB DROPPED, best drop); Got It takes it off the panel. The New
Goal box (Item or Kills, How Many:, Which Mobs:) opens from the panel's
Set another and `/farm killgoal`; `/farm killgoal 1000 [mob]`, `stop`,
`summary`; Settings, Map & goals, "Kill Goal:" Open and Summary; a Kill
Goal button on the Stats tab once one is done. Its windows share
`killGoalScale` (never rename it). Tested in `tools/test_killgoal.lua`.


## What Butler calls here

Blackthornes Butler (`Blackthornes/Blackthornes_Butler`, 2026-10-10) tells
the player what to do with each bag item, and asks whether a goal here
needs it. It calls, inside a pcall, read only, with no TOC dependency:

```lua
_G.BlackthornesFarmer.Butler:Advise(itemID)   -- a table, or nil; never raises
```

`Logic/Butler.lua` answers for the goals of the character playing (a goal
saved before owners counts, as `Goals:Find` has it), or nil when none is
for that item:

- `goal`: the goal's item name.
- `have`: how many the character has toward it (`Goals:Have`, bank
  included when goals count it; the saved `have` if the client will not say).
- `target`: the goal's number.
- `need`: `target - have`, never below 0 (0 once the goal is reached).

Goals are kept by name, so an item ID is matched by the ID the database
gives the goal's name, else by the name the client gives the ID (kept per
ID once given). Butler asks once per bag item in a burst, so the goals are
laid out as a lookup once and built again only when `Goals.version` moves
(`Set`, `Remove`, `ClearDone`) or the character's name comes in; only an
item with a goal reads its count. Keep the global, `Butler:Advise(itemID)`
and these four fields stable; if one has to change, change Butler's
`Logic/Sisters.lua` too.

## Sharing with the player's other account

The owner agreed (2026-10-11, a viewer's question on stream: can Farmer track
across characters and accounts?). Farmer's saved data was already shared by
every character on one account (`BlackthornesFarmerDB`; only goals are per
character, by `owner`), but WoW keeps accounts apart, so `Logic/Share.lua`
passes it over addon whispers the way Tradeskills' account link does
(`Logic/AccountLink.lua`, setting `linkNames`, both sides name each other).
Farmer has its own pairing, `shareNames`, rather than reading Tradeskills',
since neither addon depends on the other.

`Core/Comm.lua` and `Core/Serialize.lua` are Tradeskills' files brought over
(the prefix is `BFRshare`, so the two never read each other's messages; the
test command is gone and `Comm:Start`/`Stop` listen only while sharing is on,
since every addon's messages come through in a raid). A fix to the wire or
the serializer belongs in both repos.

What is shared is counts only: the loot harvest (`ns.Harvest.records`), the
kill tally (`tracker.mobs`), `gathering.nodes` and `fishing.spots`. Never
goals, settings or positions. How it never counts one twice: a side sends
only its own (its totals less what it has taken, `Share.Export`), and the
other adds only the rise over the most it has ever taken from that partner
(`Share.Merge`, kept in `shareIn[partner].credit`; a partner whose counts
fell, a reset, adds nothing until they pass it). So nothing goes round a
loop and nothing is relayed to a third account. Saved, never renamed:
`shareData` (off by default), `shareNames` (full names, comma apart) and
`shareIn` (`[partner] = { name, hashes, credit }`). Taken counts are merged
into the ordinary tables and cannot be taken back out; nothing is deleted. A
kill tally is made through `Tracker:GetMob`, which sets a pre-coin tally
aside first. Records are whitelisted and type-checked (`Share.CleanRecord`),
and a record whose key is not what its own fields make is refused. Lists are
built a slice a frame (`Share.SLICE`), never in combat, and sent a batch at a
time as the pacing frees up. Tested in `tools/test_share.lua`, which plays two
accounts over a pretend chat.

Naming several characters (2026-10-11): a partner is the account, not the
name. The manifest carries `i`, the sender's Farmer id (`Transfer:SourceId`,
`exportId`), and `Share:Identify` keeps it in `shareIn[partner].account`; a
second character with an id already held, or this account's own, is a
duplicate (`state.duplicate`) and nothing is taken from it. First heard
holds the ledger. Tested in `tools/test_share.lua`.

## Sharing with the guild

The owner asked (2026-10-13) for Farmer to share with the guild too, off by
default, and then that a guildmate's data must never raise the player's own
counts (the "3/20" the player has killed): only the drop data goes in.
`Logic/GuildShare.lua` reuses `Share`'s whispered conversation (manifest,
want, records) through hooks on the partner state (`sections`, `store`,
`book`); only how partners are found and where counts go differ.

- Finding guildmates: each side says hello on the GUILD addon channel
  (`G<farmer id>:<hash of its drop records>`) 30 s after login and every
  quarter hour (2026-10-22, a player's report), and a hello back to
  someone new or quiet a while (`AnswerSoon`, at most one a minute; one
  asked for sooner waits for the minute and covers everyone heard
  meanwhile, never dropped). A copy that just loaded (login, reload, the
  check) also says `N<id>:<hash>` right after its `G` (2026-11-05, the
  owner's guild saw nothing: he reloads often, and an answer held by the
  minute rule was dropped, so after a reload nobody answered him); every
  copy answers an `N` whatever it heard before, an older copy ignores it,
  and a `G` heard within `HEARD_US` seconds of our own hello is taken as
  the answer to it, not asked back. A hello whose
  hash is not the one last taken in full (`guildIn[...].top`) queues that
  guildmate; one is synced at a time, each at most every ten minutes, waited
  on while its records keep coming (`STILL_COMING`), and a
  guildmate's whispers are heard only after their hello
  (`GuildShare:PartnerFor`, which `Share:PartnerFor` falls back to).
- Only drop records ("h") go, only the sender's own, and they never join
  the player's: they are kept in `guildDrops` (Harvest's record shape) with
  ledgers by Farmer id in `guildIn["guild:<id>"]` (account wide; never rename
  `shareGuild`, `guildDrops` or `guildIn`). Kill tallies, session loot,
  Rankings, the tooltip kill count, the rank-up pop-up and every kill
  milestone read only the player's own data and never see the guild's.
- What shows: records from `MIN_SAMPLE` (20) corpses become database rows
  with provenance "guild" (`DB.RANK`: forever beats guild beats classic; a
  guild row keeps the Classic row it replaced in `replaced`, and
  `DB:RemoveSource` puts it back), a few records
  a frame and only the changed ones (`GuildShare:Publish`). A mob's loot
  table shows no rate before the player's own (the owner, 2026-10-15), the
  guild's included. From the player's own `Tracker.MIN_KILLS` on (the
  owner, 2026-11-04), the loot table's Drop Rate and Per Kill blend the
  guild's corpses in, counted the same as the player's with no cap, for
  the items already on the player's table only (`GuildShare:LootFor`, a
  lookup by mob laid out once `dropsVersion` moves; `LootTableUI.Blend`):
  rate = (own + guild corpses with it) / (own + guild kills), Per Kill =
  that rate times the blended amount a drop times `Value:WorthOf`, and the
  worth a kill at the top follows the rows. A zone's line takes that
  zone's guild records only; suffixes group as the player's do. Kills,
  "12 of 40", "x57", which rows show, the kills panel, Rankings, tooltips
  and every saved count are untouched; no new rows. Nothing in the windows says "guild" (the owner, 2026-10-13): no tag, no note; only Settings
  and `/farm share` name it. Turned off, the rows leave and the data stays.
- Safety: records must pass `GuildShare.Plausible`, at most `MAX_GUILDMATES`
  (20) are kept, the other account named in Settings is left to account
  sharing, and `/farm share guild forget confirm` deletes `guildDrops` and
  `guildIn` and turns it off; there is no Settings button for it, since
  Settings never deletes data.

A tick box under YOUR GUILD on the Sharing page, "Guild Status:" under it
(`GuildShare:Status`, from the save; the names box shows `Share:Status`
the same way), and `/farm share guild on|off`. Tested in `tools/test_guildshare.lua` (three accounts and an alt
over a pretend chat).

## Sending drops to Blackthornes

The owner asked (2026-10-15): players can opt in to send their drop
records to his characters, for the shipped data. Off by default
(`shareDrops`, never rename it), never announced: one tick box on the
About page of Settings (2026-10-17) and `/farm share drops on|off`. Only
North American clients send or see the box (`Contribute:InRegion`,
`GetCurrentRegion` 1, or 110 on the Forever test client, else `GetCurrentRegionName` "US"; unknown sends
nothing). `Logic/Contribute.lua` is guild
sharing's conversation one way: the sender whispers a hello (`Q<id>:<hash>`)
to each name in `Contribute.RECIPIENTS` (full names, kept only in code;
never shown in chat or Settings; the game's "No player named" line is
hidden, so a player can't tell whether a name exists on their realm) 30 s
after login and every five minutes (the owner, 2026-10-26). Only those characters answer, by full
name (`Contribute:Receiving`). Share's states carry `giveOnly` (the sender
never asks for anything) and `takeOnly` (the receiver never says what it
has), so nothing comes back to the player. Only the sender's own "h"
records go, checked by `GuildShare.Plausible`, kept apart on the receiver
in `sharedDrops` with ledgers by Farmer id in `sharedIn` (never rename
either; at most `MAX_SENDERS`); they never join the receiver's own counts
or show in the windows. One sender is synced at a time, the next as soon
as one finishes, each at most every five minutes (`SYNC_GAP`), and a chat line says "Got drops for N mobs from NAME."
Each finished share is kept on the receiving account in `sharedLog`
(`{ at, name, mobs }`, the newest `LOG_KEEP`; never rename it) and read
back with `/farm share drops log` (typed only, not in the help line). Only
English clients send (records keep the client's names). At a release,
`tools/harvest_import.py --shared` folds `sharedDrops` into the shipped
data (in memory; the save is never changed, ledger names never read).
Never announce the fold-in. Tested in `tools/test_contribute.lua` and
`tools/test_harvest_import.py`. A recipient whose
first name trips `check_package.py`'s owner's-name check would stop the
release; check before adding names. Three recipients since 2026-10-27
(the owner renamed his characters for Forever's release), four since
2026-11-07 (Blackthornes Farms added), five since 2026-11-11
(Blackthornes Farmera added), six since 2026-11-15
(Blackthornes Grinder added), seven since 2026-11-29 (Blackthornes Fury
added); a recipient on
an account another one shares a save with takes a share while the other
skips it. Tradeskills and Equipment have the same choice (their
`Logic/Contribute.lua`, "Sending data to Blackthornes" and "Sending
vendors and quests to Blackthornes" in their `CLAUDE.md`), with the same
seven names; change all three lists together.

## Giving data to another player

A player asked (2026-10-11, the owner agreed) to export Farmer's data and
have someone else merge it into theirs. `Logic/Transfer.lua`, `UI/Import.lua`
(`/farm give`, `/farm take`, both with Settings buttons on the Sharing page).
It is account sharing by text: `Transfer:Make` builds
`BFR1:<id>:<part>/<parts>:<checksum>:<base 64 of Serialize.Encode>`, one line,
in parts of about 200,000 characters (`PART_RAW`), each complete in itself, and
the Export window hands it out with a Next part button. Nothing in it but
counts (the same sections and `Share.Export` as sharing, so it leaves out
everything taken from anyone: nothing is relayed). `id` is this Farmer's
`exportId`, made once and kept (never rename it). `Transfer:Parse` checks the
line, checksum and `Serialize.Decode` (data only, never run), then every
record through `Share.CleanRecord` and the key check, and refuses a count
over `MAX_COUNT`, a drop record with far more items than corpses
(`MAX_PER_CORPSE`) and more than `MAX_RECORDS` records a section. Nothing
changes before Apply. `Transfer:Apply` merges with `Share.Merge` into the
ledger `shareIn["import:<id>"]` (`kind = "import"`; never rename it), so the
same text twice adds nothing and a newer one adds the rise; `Transfer:Remove`
subtracts exactly the ledger from the records (dropping one that is left
empty) and deletes it. Everything is worked a few records a frame. Tested in
`tools/test_transfer.lua` and `tools/test_importwindow.lua`.
A fix to `Core/Serialize.lua` still belongs in Tradeskills' too.
Remove crosses each record off the ledger as it comes out (2026-12-07): a
removal cut short by a reload or a crash left the whole ledger, and a
second Remove took the records already out again, from the player's own
counts. Guarded by `tools/test_deepaudit.lua`.

Paste without the freeze (the owner said build it, 2026-11-28, from the
mockup `farmer-paste-no-freeze`). Farmer's own reading was never the
freeze (about 60 ms a part, spread over frames); the multi-line box laying
out about 190,000 letters was. Now the box (`UI.importEdit`) is one line.
Its OnChar keeps every letter aside (`UI:ImportCatch`) and the box is emptied
every `UI.CATCH_EVERY` (256) letters (`UI:ImportEmpty`), so it never lays the
long text out. `UI.importCatcher` takes the paste (`UI:ImportCaught`) once a
frame goes by with nothing new.
The box must have no limit of its own (2026-12-23). It held at most 256
letters before, and a game that stops calling OnChar at the limit made a
whole paste look cut: the first one of each session failed, or every one if
OnChar hears one letter past the limit. A paste spread over several frames
failed every time too. Not yet seen in game: which of these Forever does, and
that a paste is still quick when the game fills the box before it calls
OnChar (then the box holds the whole line until the next frame). Note it here
once seen. The same words ("Part of the text got lost in copying") now come
only from the checksum in `Transfer:Parse`, so they mean the text really
differs from what was given.
Every part pasted in a row is taken (`Transfer.Split` cuts at each
"BFR1:", `Transfer.Header` reads id, part and parts from the front): a part
twice counts once, another id (or another part count) is left out with its
line, and each is read one at a time through `Transfer:Parse` with a bar
(Parse and Apply take an optional `progress(share)`). The decode is spread
over frames too (`Serialize.DecodeInSteps`, `Transfer.DECODE_STEP` table
entries a frame, a coroutine; added to Tradeskills' copy as well). The
preview adds the parts up (`Transfer.Combine`, `Describe(plan, head)`, head
`false` for none), a missing part is named, and Apply adds the parts in
order, each through `Transfer:Apply` into the one `import:<id>` ledger, with
their names shared (`Transfer.ShareNames`). A paste while parts go in waits
(`importHeld`) and is read after. Nothing is saved before Apply. Tested in
`tools/test_importwindow.lua` and `tools/test_transfer.lua`.

## Grind: Leather, Ore and Herbs

The owner said yes (2026-10-14, from a mockup) to the Grind tab giving
Leather, Ore and Herbs beside Cloth (`grindGives`: "cloth", "skinning" for
Leather, "ore", "herbs"; never rename it or its values). Leather lists mobs
as Cloth does, with the skill to skin them (Classic's rule,
`Grinding.SkinSkill`, a mob's own `requires` first;)
and what one skin is worth. It is offered while the character knows
Skinning even with "Hide skinning" ticked (`Grinding.OffersLeather`).
Ore and Herbs (`Logic/GrindGather.lua`) list zones and their nodes, not
mobs: the type chips hide, the footer says your skill, and a node your
skill does not reach is greyed with "125, you have 87". A click aims the
arrow at your mapped spots (`GrindGather:NodeCamp`, `Arrow:Grind`).

Two new records, the player's own play only, account wide, never renamed:
`skinLog[mob]` (skins by guid, once each, and their items, for worth a
skin; `GrindGather:NoteSkin` from `Tracker`) and `gathering.pace[zone|node]`
(seconds between gathers in one zone under `GrindGather.BREAK`, gathers and
items, for worth an hour once `MIN_SECONDS` is reached;
`GrindGather:NoteGather` from `Gathering:Record`). Guild data never feeds
any of it. The data rows are kept until `DB.hiddenVersion` or the counts
move (`GrindGather:DataRows`). Tested in `tools/test_grindgather.lua`.


## Camp worth on the Grind tab

The owner said build it (2026-10-31, after trying it in Classic Era): on
the Cloth and Leather views each camp band says "This camp: X an hour",
worked out only from your own play in that camp's subzone
(`Logic/CampWorth.lua`): each mob's `Value:FromTally` (your own rates)
weighted by your kills there, its coin, and the herbs or ore you picked
there (`gathering.nodes`, priced by `GrindGather.Worth`), all at your own
pace (`Stats:SecondsPerKill`, `gathering.pace`). Never shipped or guild
data. Under `Tracker.MIN_KILLS` kills in the camp the band says "Farm here
a while to see" and its mobs' worth reads "--". YOUR KILLS shows "88
(35%)", or "7/20" in red; a herb row "Kingsblood (herb)" sits in its camp;
the band's hover adds AN HOUR HERE (`GrindingUI.HourLines`); the Sort menu
has Best Worth (`grindSort` "worth", not the default). The footer is still
the count only. Nothing is saved: `CampWorth:Index` is laid out once a
stamp (Stats, Harvest, pace and hide versions), and camps are worked out
`BUDGET` a frame while the tab shows (`CampWorth:For`, `Step`). Ore, Herbs
and Fish are unchanged. Tested in `tools/test_campworth.lua`.


## Grind: Fish

The owner said build it (2026-10-24, from a mockup): a **Fish** chip on the
Grind tab beside Cloth, Leather, Ore and Herbs (`grindGives` "fish"; never
rename it). It lists the spots you fished, grouped by zone, from your own
casts alone: the pools you moused over before casting in `Theme.colors.pool`
(a new palette entry) and open water for the rest of each zone. Nothing
shipped and nothing from the guild ever reaches it, and the level boxes are
ignored, since a spot has no level.

Columns SPOT, CASTS, BEST CATCH, PER CAST and AN HOUR, sortable as the other
views are (`GrindingUI:SortedSpots`, the same `grindColumns`). Catch rates
and a cast's worth wait for `Fishing.MIN_CASTS` casts, as a mob's kills do;
before that BEST CATCH counts ("Oily Blackmouth, 12 so far"). The hover card
is WHAT YOU CAUGHT, a click aims the arrow where you fished
(`GrindGather.FishCamp`, `Arrow:Grind`) and a right-click hides the spot
through the usual hide list.

AN HOUR is new: one saved key, account wide, never renamed,
`fishing.pace[spot key]` = `{ seconds, casts, timed, timedSeconds }` (the
last two since 2026-12-25: only the casts that had a gap to time, and their
seconds, which the pace is read from once they reach `MIN_SECONDS`; until then
an older save is read as before). `Fishing:NotePace` counts
the gap between two casts at the same spot only while it is under
`Fishing.BREAK` (300), so a walk away, a flight or a night off never count;
`Fishing:SecondsPerCast` answers nothing until `Fishing.MIN_SECONDS` (600)
are behind it, and the row says "Fish a while longer" until then.
`Fishing:WorthPerHour` is a cast's worth at that pace. `Fishing.paceVersion`
moves with every cast. Sharing carries only `fishing.spots` (Share's
section "f"), so the pace never leaves the account.
`Logic/GrindGather.lua` has `FishSpot`, `FishZones`, `FishCamp` and
`FishLine`; `UI/Grinding.lua` the `fish` layout, `CatchText`, `FishTexts`,
`FishZoneText`, `FishRows`. `/farm grind fish`. Tested in
`tools/test_fishview.lua`.

## Schools told by the game

A player's screenshot (2026-11-16): schools were known only by English name endings
(`Fishing.IsSchool`) and only when moused over just before the cast, so a
German client, a new Forever school name or a cast with no look all went
to open water. Now the loot window decides (`Fishing:SchoolFromLoot`): the
game hands a school's catch out from the school and an open water catch
from the bobber (entry `Fishing.BOBBER_ID`, 35591), both game objects in
`GetLootSourceInfo`. The bobber is new each cast, so one object owning two
different casts' catch is a school; its entry ID is then kept account wide
in `fishingSchools[id] = name` (never rename it), and every school of that
kind counts from its first cast with no look, in every language. The name
is the school moused over, else whatever was under the mouse as the cast
started (not the bobber), else "fishing school" (`Fishing.SCHOOL`, shown
in the client's words) until something names it. A catch off the bobber
is open water even when a recast guessed a school. Learned names count for
`IsSchool`, and `Fishing.IsSchoolObject(guid)` lets the sparkles call a
learned school a school by its guid. A client that names no loot source
keeps the old way. Chests are still told by English endings. Tested in
`tools/test_fishschools.lua`.

The owner (2026-11-20): schools were still missed, even moused over. His save had 31 fishing spots, one school and an
empty `fishingSchools`: on his client a school's catch seems to come off
the bobber too, so "off the bobber is open water" overruled every school he
moused over. Now the bobber means open water only once `fishingSchools`
holds a school, which proves the client hands a school's catch out from the
school; until then the mouse over and the recast guess stand, as before
2026-11-16. `/farm fishing check` (`Fishing:Check`, `ns.KeepCheck`, English
only, in no help line) keeps what the last 8 catches showed
(`Fishing:NoteForCheck`, session only): the school looked at, the thing
under the mouse, the interact target at the cast and at the catch
(`Fishing.InteractTarget`) and each loot source's kind and entry ID. Not
yet seen in game; read the probe before building more on the loot window
or the interact target.

## The Fishing window

The owner said build it (2026-10-26, from a mockup): a small window with
Cast and Add Lure while a fishing pole (item class 2, subclass 20) is in
the main hand. `UI/FishingBar.lua`: Cast is a secure spell button for
Fishing (7620, by the client's name) laid over a dark metal house button;
Add Lure opens YOUR LURES, the lures in the bags best first
(`FishingBar.LURES`; Forever's own "Secret" Bait, 268880, +25, joined
it 2026-11-15), each row a secure macro `/use item:ID` then `/use
16`. A lure whose tooltip asks for more Fishing than you have
(`ITEM_MIN_SKILL`, kept in `FishingBar.needs`) is greyed and does nothing.
Unless that line is not red (`FishingBar:Short`, the game's own word in
every language, read only when the skill read says short): a German
player's Nightcrawlers (Fishing 50) stayed grey after moving up from
"Secret" Bait (fixed 2026-11-17, `tools/test_fishingbar_german.lua`).
`GatherToCap.ReadSkill` skips an empty (0) skill line and takes the
highest line named for the skill.
Under them "Lure:" (`GetWeaponEnchantInfo`: "+75, 8:42 left", "None on"
with Add Lure glowing, or "No lures in your bags"; the bonus by enchant ID
in `LURE_ENCHANTS`) and "Fishing Skill:"
(`GatherToCap.ReadSkill`). Attributes are set only out of combat; at
`PLAYER_REGEN_DISABLED` it hides while it still may, and it hides at a
vendor, bank, mailbox, auction house or trade. The close gem keeps it shut
until the pole comes off. House frame, fold gem, size grip, drag. Off
unless ticked: "Fishing Buttons:" under FISHING on the Loot page
(`fishingBar`), place `fishingBarX`/`fishingBarY`, size `fishingBarScale`,
all account wide, never rename them; `/farm fishbar [on|off]`. Luremaster
(`Logic/Legacy.lua`) is untouched. Tested in `tools/test_fishingbar.lua`.

Lures the skill can't use (fixed 2026-11-28): `GatherToCap.ReadSkill`
read only the first two `GetProfessions` slots, but Fishing is the
fourth, so the Fishing skill came back nil and every lure counted as
usable; Add Lure named Aquadynamic Fish Attractor (Requires Fishing 100)
and the list let it be clicked, and the game said no. Now every slot is
read, the red "Requires Fishing (N)" line wins over the skill read either
way, Add Lure names the best lure the skill reaches (dimmed and no glow
when none), and One Key Fishing picks the same. Tested in
`tools/test_fishingbar.lua` and `tools/test_gathertocap.lua`.



## One key fishing

Brought over from Classic Farmer (the owner said yes, 2026-10-31, on the
rule that it only does what applies on Forever and breaks nothing here):
one key puts on a lure, casts and reels in. `UI/OneKeyFishing.lua`: a
hidden secure button, `BlackthornesFarmerFishKey`, bound in `Bindings.xml`
("Fish" under "Blackthornes Farmer" in the game's Key Bindings; the file
is read by the client and is not in the TOC). Out of combat it is a lure
macro (`OneKeyFishing.LureMacro`: `/use item:ID` then `/use 16`) when
`FishingBar.LureOnPole()` says none is on and `FishingBar:Lures(skill)`
has a usable one, best first, else a cast of `FishingBar.SpellName()`; a
pole must be held (`HoldsPole`). It only reads the Fishing window's
calls, never changes `UI/FishingBar.lua`. While Fishing channels the key
is pointed (`SetOverrideBinding`) at the game's interact action only
while the soft interact target is the bobber (entry 35591 in its guid, or
`NodeSparkle:IsBobber` by name); facing anything else it clicks
`BlackthornesFarmerFishNote`, which opens nothing and shows in the shared
note slot "Face your bobber to reel in." when the key picks something else,
or "Your bobber is too far to reel in. Cast again from closer." when it
picks nothing at all (it reaches all round, so nothing means out of reach;
2026-11-02). Soft interact is raised to 3
(the old value kept in `oneKeyFishingInteract`) and its reach through
`NodeSparkle:RaiseReach(true)`, all put back when the channel ends or a
fight starts; nothing changes in a fight. Off unless ticked: "One Key
Fishing:" under FISHING on the Loot page (`oneKeyFishing`); turned on
with no key set, chat says where to set one. Both keys account wide,
never rename them. Tested in `tools/test_onekeyfishing.lua`.

Camper's Lure (item 291005, +60 for 5 minutes, needs Fishing 50), from a
camp's Fishing Rack or Fishing Hut, joined `FishingBar.LURES` on
2026-11-27 after a player found the key cast without it. Its enchant ID
on the pole is not yet known, so the lure line shows its time left but
no "+60". Any new lure goes in that list; the key and the Fishing window
both read it.


## The fishing panel

A player asked, the owner said build it (2026-11-02, from a mockup whose
words he approved): a slim strip under the Fishing window's Cast and Add
Lure opens a panel with three tabs. This Session (time, catches,
gold, gold an hour, with Pause and Start Over), This Spot (catch rates
once 20 casts are behind them, "Best hour here:") and Fish Log (every
fish ever caught, from `fishing.spots`). The lifts: New Catch ("First one
you've ever caught.", a fish no spot has yet, `FishingPanel:Fresh`, read
before `Fishing:Record` counts it), Best Hour Yet ("Your best here was
X.", once a spot has `BEST_AFTER` seconds of casts close together, gaps
over `Fishing.BREAK` left out, cheered once a session a spot), the Next
Rate Unlock bar, coins counting up and a gold glow on new fish.
`UI/FishingPanel.lua`; `Fishing:Record` calls `FishingPanel:Caught`. The
session is kept in memory only. Off unless ticked: "Fishing Panel:" under
FISHING on the Loot page and `/farm fishpanel [on|off]`. Saved, account
wide, never rename them: `fishingPanel`, `fishingPanelBest` (`[spot key]`
= the best gold an hour seen there, copper) and `fishingPanelScale`.
Never name or copy the addon the player showed. Tested in
`tools/test_fishingpanel.lua`.

The strip and the lure rows light under the mouse on BACKGROUND, shown
on OnEnter (2026-12-03): a solid `glassHover` on HIGHLIGHT drew over the
words and blanked the strip. Tested in `tools/test_fishinghover.lua`.

## The gold plaque

Buttons that sit out on the screen on their own wear the gold plaque (the
owner picked it from a mockup, 2026-10-27, as the Classic addons have it):
a gold rim with a red gem at each end round dark glass, the item's icon in
a small gold frame, a first line saying what the click does and a second
under it, and a soft glow that breathes while it waits (Effects Full;
still on Subtle, none on Off). `UI/Plaque.lua` is the same file in Pets,
Equipment and Farmer (a fix to it belongs in all three):
`Plaque.Create(parent, { name, template, width, height, minWidth })` and
`:SetLines`, `:SetSecondColor`, `:SetIcon`, `:SetGlowing`, `:Flash`. Here
it is the Fishing window's Cast ("Fishing 87 / 150" under it, the skill
row is gone) and Add Lure ("Bright Baubles, 3 left"; it glows while no
lure is on and one is in the bags, `FishingBar:Glow`). Each catch flashes
Cast gold (`FishingBar:Caught`, from `Fishing:OnLoot`). Here the two
plaques hide their red gems and always share one height, the taller one
wants (`FishingBar:Resized`, `FitButtons`; the owner, 2026-11-09). Tested in
`tools/test_fishingbar.lua`.
## Legacy perks (read only)

The owner said build it (2026-10-22): Forever's Legacy trees give
perks that change what a gather or a cast gives, and records made with
them would push the shipped rates up. `Logic/Legacy.lua` reads, inside a
pcall, the ranks the character has set in two of them, Bountiful Harvest
(herbs, ore, skins) and Luremaster (fish, with a lure on). It never
spends a point and never suggests one (the owner). The config is found by a trait system the client calls
Legacy (`GetConfigIDBySystemID`), else by the trees holding nodes in
`NODE_RANGES` (110284 to 110319 and 113506 to 113513, trees 1187 to 1189
in the Forever client's game tables, 2026-10-28; a few trees a frame,
never in a fight); the
perks are told apart by English name, so other clients record as before.
No rank read means nothing changes. A gather, skin or cast made with one
is still counted in its record, and also noted beside it in `boosted`
(the record's own shape: `{ gathers | casts | corpses, items, rank }`;
never rename it); a skinned corpse moves aside whole. What leaves the
save as a rate leaves those out: the export and the shipped data
(`Harvest:ExportRecords`, `Fishing:CountCasts(true)`, `Legacy.Without`)
and every share (Share's `CreditsFor`). `/farm gathering check` has a
Legacy line. Never announced. Tested in `tools/test_legacy.lua`. Not
yet seen in game.

## Gather to cap

The owner approved the mockup (2026-10-20): the Grind tab's Ore, Herbs and
Leather views (Leather while the character knows Skinning) open with a
path from your skill to 300. `Logic/GatherToCap.lua` works it out;
`UI/GatherToCap.lua` draws it above the list (`GrindingUI:PlacePath`
moves the headings and list down by its height). A heading ("MINING 87 /
150", skill and cap from the client, `GatherToCap.ReadSkill`), a meter a
segment a stop, then dark glass rows: the last stop done (dimmed, a
check, "Done"), the one you are on (`glassActive`, gold edge, its item's
icon, "now to N", your mapped spots there and about how many gathers are
left, gold an hour and a primary Show the Way: `NodeCamp`, then
`Arrow:Grind`) and up to three later ones ("Train RANK SKILL at N first."
when they pass your cap, else the zone's mob levels). A footer and Set
Goal (`Goals:Set` for the stop's item, at least `MIN_GOAL` (20) more than
you have, then `GoalsUI:Show`). Stops are Classic's ladders
(`GatherToCap.LADDERS`, the data's skill winning; Skinning by mob level
bands, the camp you skinned most); the gathers left follow Classic's
skill-up chance (`Chance`: sure to 25 over, none past 100, never under
`MIN_CHANCE`); the zone is where you mapped the most (`gathering.spots`),
else the zone you stand in when it has the node and is in reach, else the
data's nearest your level on your side (`SIDE_ZONES`). Worth is your own pace
(`gathering.pace`, `skinLog`) where you have it, else a typical hour.
Nothing saved; it only reads. Laid out again only when the skill, cap,
level, spots, `GrindGather.paceVersion` (moved by `NoteGather` and
`NoteSkin`) or `DB.hiddenVersion` move. Hidden nodes and sources are left
out, and guild data never reaches it. Tested in
`tools/test_gathertocap.lua`.

Each stop's gold an hour follows the prices (bug pass, 2026-12-14): the
kept path's key holds `Value.Stamp()`, which moves when a price source is
picked (`Value.version`) or an auction scan ends (the Zone Board hears
Tradeskills' `WatchScans`, `ZoneBoard.worthVersion`). Grind to 60's
`LevelUp.Prices` uses the same stamp. Any number made from prices and
kept on a key takes it; `tools/test_pricestamp.lua` fails when another
file reads the scan count itself.

## Gather Route

The owner said build it (2026-11-15, from a mockup whose words he
approved): plans a short loop through the player's own herb, ore and
skin spots (`gathering.spots`, only kinds for skills the character knows,
`GatherRoute.Kinds`) in the zone they stand in, once
`GatherRoute.MIN_SPOTS` (5) are known. Spots that should be up
(`Respawn:BackAt`) come first, the rest last; the loop is nearest first,
then untangled (`GatherRoute.Order`). The arrow leads stop to stop
(Start Route, Skip Stop, Redo Route; `Arrow:Grind`). With "Current Zone
Only:" unticked it takes the zone worth most an hour (`ZoneHour`), else it
names it. A stop you reach or gather rests until its grow-back time, else `GatherRoute.COOLDOWN` (`GatherRoute.cooldown`, by place, session only), and the arrow moves to the next (`GatherRoute.PickNext`: the stop that is up and nearest you, a resting one never). "Draw on Maps:" lays a gold line on the world map and minimap
(`UI/RouteMap.lua`: the loop closed, legs into spots still growing back as
grey dashes, the minimap clipped, a dot only where something is up (`RouteMap.ShowsDot`) and looking a few stops ahead), never in
a fight and redrawn only when the plan's key moves. `Logic/GatherRoute.lua`,
`UI/GatherRoute.lua`, `UI/RouteMap.lua`. Settings, Map & goals, GATHER
ROUTE, and `/farm route [on|off]`. Saved, account wide, never rename them:
`gatherRoute` (nil off, true on), `gatherRouteZoneOnly` and
`gatherRouteDraw` (nil on, false off), `gatherRouteKinds` (herbs and ore
on unless false, skins only when true; dropped when empty). Own data only,
never shipped or guild data; nothing shared or announced. Tested in
`tools/test_gatherroute.lua`.

Route Mode (the owner said build it from a mockup whose words he
approved, 2026-11-15, in place of the Route chip, which is gone with
`Grinding.OffersRoute`): a "Route Mode:" tick at the end of the Grind
tab's chip row, on the Herbs, Ore and Leather pages only, shown only
while "Gather Route:" is ticked (`GrindingUI.OffersRouteMode`). Ticked,
that page's list swaps to the route view (`GrindingUI.Layout` gives
"route"), for that page's kind only (`GatherRoute.PAGES`, `SetPage`,
`GatherRoute.page`, which `Kinds` and the map lines follow); unticked,
the list comes back. Kept per page, account wide, in
`grindRouteMode[gives] = true` (off unless ticked; never rename it). An
old saved `grindGives` of "route" reads as the default. Leather's stops
are where you skinned (`skinSpots`, account wide, never rename it;
`GatherRoute:NoteSkin` from `GrindGather:NoteSkin`; a spot within
`SKIN_JOIN` yards of one for the same mob joins it, at most
`MAX_SKIN_SPOTS`). Turning Gather Route off stops the run and clears the
page. Tested in `tools/test_gatherroute.lua`.

The Route Window, Leveling Mode and the train line (a player asked, the
owner said build it from a mockup whose words he approved, 2026-11-15):
`UI/RouteWindow.lua` floats on screen only while Route Mode is on and a
route runs (`RouteWindow:Wanted`), off unless ticked ("Route Window:"
under GATHER ROUTE on the Map & goals page, `routeWindow`). It lists the
next `ROWS` (4) stops (`RouteWindow.Stops`, the next one first and
`glassActive`, wrapping round the loop): icon, name in its skill colour
(`GatherRoute.TierColor`), yards and "Go here next", "Should be up" (green),
"Back in N min" or "No skill here" (`GatherRoute.Status`). Under them
"Leveling Mode:", Skip Stop and Stop, the foot line (`GatherRoute.FootText`:
"Stop 3 of 14. One loop: about 6 min.", with Leveling Mode "Herbalism 72 /
75. Stop 1 of 14.") and the train box. Title "ROUTE <zone>", folded "ROUTE
<next stop>, 40 yd" (`RouteWindow.Title`). Fold gem, close gem (put away
until the next route, `RouteWindow.closed`), size grip
(`routeWindowScale`), spot kept as `windowSpots["farmer.routewindow"]`,
"Route Window Place:" Set Default and `/farm routewindow [on|off|reset]`.
Transparent is "Route Window:" under TRANSPARENT on the General page
(`routeWindowSeeThrough`, `UI/SeeThrough.lua`'s "route"). Redrawn only when
its key moves (`RouteWindow.Key`), never in a fight (`waiting`, then
`PLAYER_REGEN_ENABLED`). Leveling Mode, kept per page in
`grindRouteLeveling[gives] = true` (off unless ticked), puts the spots that
still give skill first (`GatherRoute.Tier`, `ByTier`, `BestTier`; orange,
yellow, green, then grey). The train line (`GatherRoute.TrainText`, from
5 under the cap: "Train Journeyman Herbalism to keep going. Your skill stops
at 75.", at the cap "You've hit 75. Train ... at a trainer to get more
skill.") shows in the window and under the Grind route list. All account
wide, never rename them. Tested in `tools/test_routewindow.lua`.


Herbs stay in sight on the minimap (the owner's screenshot and his Build
it, 2026-11-16, from a mockup): TomTom's green minimap pin and the route's
filled gold dot both sat right on the game's herb blip, which the minimap
draws under every addon frame. While a route runs (`GatherRoute.Running`)
Farmer hands TomTom the place with `minimap = false`
(`TomTomLink.OnRoute`; TomTom's arrow and world map pin stay), and the
route marks each stop that is up with a thin hollow gold ring of line
pieces (`RouteMap.Ring`, `RING_NEXT` 9 px, `RING_AHEAD` 7 px), the line
cut at its edge (`RouteMap.ShortenTo`), so the blip shows in the middle.
The world map keeps its dots. Out of order picks (the owner, same day):
any gather of the route's kind within `GatherRoute.PICK_NEAR` (15) yards
of a stop, since the loop began, marks it picked and rests it, even when
the game names the node another way (a herb spot grows other herbs, which
Gathering saves as a new spot): `GatherRoute:FreshGathers`, `PickedNear`,
read in `Look` only when the spots change. Tested in
`tools/test_gatherroute.lua` and `tools/test_arrow.lua`.


## The session timer

A player asked, the owner said build it from a mockup (2026-11-15), off
unless ticked: a strip under the Kills & Loot panel's Gathered value line
with a clock, a tag (Ready, Timing, Paused) and Start, Pause and Stop
(Start reads Resume while paused; gold for the next thing to do, plain,
or dim and ignored). `Logic/SessionTimer.lua` keeps the clock in memory;
`UI/SessionTimer.lua` draws the strip, placed by `TrackerUI:PlaceTimer`,
which leaves the panel exactly as before while it is off (`Height` and
`Needs` 0). Loot and kills count from Start (`Gained`, from
`Value:Session` and `Tracker:SessionKills`), paused time stays out of the
clock and Per hour, and loot taken while paused still counts. "Pause When
Away:" pauses on a flight, a loading screen or away (`OnEvent`), and only
those pauses resume by themselves; a note says why. Stop opens Your Run
(`RecapUI:Show`, a "Time paused:" row) and goes back to Ready. Clear panel
sets aside what the run gathered (`PanelClearing`, since 2026-12-22) and
starts its loot count again (`Cleared`). With "Between sessions" ticked
the clock is kept through a /reload (`Snapshot`/`Restore` in
`panelSessions[guid].timer`). Settings, Kills page, SESSION TIMER:
"Session Timer:" (`sessionTimer`, nil off) and "Pause When Away:"
(`sessionTimerAutoPause`, nil on, greyed while off); account wide, never
rename them. `/farm timer [on|off|start|pause|stop]`. Tested in
`tools/test_sessiontimer.lua`.

## The panel kept between sessions

The owner asked (2026-10-11) for the kills and loot panel to stop starting
empty after every /reload or relog, per character, with a way to clear it,
then (2026-10-13) for it to start empty each session again, all data kept.
So keeping it is now a choice, off by default: "Between sessions" on the
Kill tally page (`keepPanel`, account wide, never rename it) and `/farm
tracker keep [on|off]`. Unticked, `Session:Restore` reads nothing and
logout writes nothing; a run saved while it was ticked stays in the save
untouched. Ticked, it works as below. `Logic/Session.lua`: at `PLAYER_LOGOUT` (a reload too) Tracker's, Fishing's
and Gathering's session counts, the order last done, coin, best streak,
`ns.lastLoot` and the per-hour clock's play time go in the account save as
`panelSessions[guid]` (never rename it; the GUID from `Goals:Owner`), and
are added back at login, or on the first `PLAYER_ENTERING_WORLD` that reads
the GUID. Nothing is written while playing. A character whose GUID is never
read keeps and gets nothing. Corpses opened (by guid) and the running streak
are not kept. **Clear panel** (`Session:Clear`; the panel's Clear button
beside Sort and Settings > Kill tally, both `TrackerUI.ClearButton`, a
second click within `CLEAR_ARMED` seconds; `/farm tracker clear`) empties
the view only: every tally stays, so it is allowed on the Settings page.
Tested in `tools/test_panelkeep.lua`.

## Search finds your own loot

A player searched "crates" and saw only what the data ships (2026-10-15):
the search read only the database (shipped data, folded in from the owner's
play at each release, and the guild's rows), so anything a player looted,
gathered or fished that the data does not know never showed.
`Search:FoundItems` now adds every item in the player's own harvest,
gathering and fishing records that `DB:GetItem` does not know as a result of
its own ("Your finds", the spots it came from, a rate once
`FOUND_SAMPLE` (20) are behind it, "7 in 12" in the drop column before
that, provenance "forever"). An item the data does know keeps its rows
and gains your spots the data does not list (`Search:WithYourSpots`, a
copy; 2026-10-15, clams off Wrathtail mobs never showed). Nothing is added
to the database, so Rankings, the tooltips and the Grind tab are unchanged;
nothing is saved; guild data never reaches it. Built only when a search
runs and the records moved, at most every `FOUND_GAP` seconds. Found items
have no Goal button (`Goals:Set` knows only database items). A plural
query also matches names by its singular (`Search.Singular`: "crates" finds
Crate), names only, never zones or mobs. Clams and sacks you opened from your
bags count too (2026-10-18, a player saw no Giant Clams and none of the
clams they opened for Iridescent Pearl): what came out shows at the zones
your own kills dropped the clam, "3 in 10" opened, never a guess at a
place (`Containers.changes` moves the search). Tested in
`tools/test_searchfinds.lua` and `tools/test_clamspots.lua`.

Where to farm (`Spots:For`, `MAX` places) keeps the best place of every
clam, chest, node or school by name before any of them takes a second
row, so the clams you opened, found in many zones, no longer push Giant
Clams off. Mobs are ranked as before.

## Quest items in the loot lists

A player asked (2026-10-18, the owner said yes): quest items sell for
nothing, so they read as loot with no price. `Value:IsQuest(name, id)`
(the client's item class 12, else the data's "Quest item" category) marks
them: "Quest" under the count on the Loot tab (`TrackerUI:SessionItems`'
`quest`), "Quest" in the loot table's Per Kill column (`row.quest`) and
"Quest item" on an icon's hover. They stay worth nothing: never a made-up
price, so every total is the same, and `Value:Session` counts them in
`details.quest`, not `unpriced`, so the "no price left out" note leaves
them out. No setting. Tested in `tools/test_questloot.lua`.

## Classic drops in the search

The owner said yes (2026-10-17) to filling the search with Classic's drops
before anyone loots them on Forever. `Data/Data_ClassicDrops.lua` is written
by `tools/make_classic_drops.py <Classic data> <Forever tables folder>`
(never by hand): trade goods
and quest items the Forever client still has (Item.csv class 7 and 12),
and recipes (class 9, at `MIN_RECIPE_CHANCE` or better, 2026-10-17),
up to `MAX_SPOTS` ordinary mobs an item (no rares or bosses, at least
`MIN_SPAWNS` spawns in the zone), one real spawn spot each, gathered items
left to the node files. Every row is `searchOnly` and has no `chance`, so
it feeds the search, the item tooltip and Spots, never worth, Rankings
(`Rankings:Spot`), the Grind tab or Moments. `DB:AddSource`'s `SameMob`
matches it by mob and zone (any location): a generated row never joins
one already there, and a forever or guild row takes its place by
`DB.RANK`. In the search your own records do the same
(`WithYourSpots`, `entry.mine`). Rerun it when the tables are pulled again.
Never announced. Tested in `tools/test_classicdrops.lua`.

Mulgore's spots (2026-11-17, after Tradeskills found Thunder Bluff's
trainers pinned north of the city): Forever's Mulgore map covers more
ground than the one Classic's numbers were measured on, so a Classic spot
read on it landed north and west of the mob. Every other zone matched.
`tools/classic_maps.py` (the same bounds as Tradeskills') moved the 55
Mulgore rows once (the file carries its mark in the header), and
`make_classic_drops.py` calls its `forever_spot` on every spot it writes.
Forever's own rows (`Data/Data_Harvested.lua`) were already right. Tested in
`tools/test_bluffspots.lua`.

## Known drops in the search

Leads for items no other data file has (2026-11-27, the owner asked).
`Data/Data_KnownDrops.lua` is written by `tools/make_known_drops.py <drop
list> <Classic data> <Forever tables folder>` (never by hand): Forever's
items with the mobs that drop them, by mob ID, and no drop rates. Only items
the client has (`Item.csv`) and no other `Data/Data_*.lua` registers, by ID
or by name. A mob stands where our own looted rows put it, else at Classic's
spawns (in the item's zone when known), else at the list's spot; a dungeon
is named by where its other mobs were looted. A mob with no name, zone or
levels is left out; items that share a name are one entry. Every row is
`searchOnly` with no `chance`, like the Classic drops: the search, the item
tooltip and Spots, never worth, Rankings or the Grind tab, and a looted row
takes its place (`DB:AddSource`). In the search, an item someone has
looted comes before one known only from leads at the same score
(`Search.LeadsOnly`). 185 items, 299 spots at first; the rest had no
English name, mob name or place to stand. Never announced. Tested in
`tools/test_knowndrops.lua`. `--prune` (2026-12-08) takes out items another
data file has since gained, with no other input; each fold-in runs it after
the harvest import (`tools/test_make_known_drops.py`).

## Random suffixes count as their item

A player asked (2026-10-15, the owner said build it): gear with a random
suffix drops under its whole name ("Lead Band of the Monkey", "... of the
Owl"), so one green was spread over its suffixes and took far longer to
reach a rate. The saved records are never rewritten (each suffix stays
under its own name); the readers put them together under the item's own
name. `Harvest.RollBase(name, id)` names the item from the client
(`C_Item.GetItemNameByID`), else the data, else Classic's ten two-stat
animal suffixes off the name (for the export tool, which has no client).
`Harvest:GroupedItems(record)` (kept per record until its corpses move) is
read by `ForItem`, `Items` (so the export and the shipped data name the item
once), `Search:FoundItems`; `Tracker:Summary` groups the tally the same way
(the kills panel, the loot table), with a suffix's look standing in
(`Tracker.rollLooks`), and `Value.FoldSuffixes` names the item once in the
best drops. Worth per kill is the same either way. Tested in
`tools/test_suffixdrops.lua`.

## Same name, another zone

The owner asked (2026-10-16): a mob of the same name in another zone gets
its own line. The kill tally keeps, beside each mob's whole tally under
its name (untouched), `tracker.mobs[name].zones[zone]` (never rename it),
each with the tally's own fields. Once a name has kills in two zones it is
split: its lines are keyed `name.."\t"..zone` (`Tracker.ZoneKey`,
`SplitKey`, `NameOf`, shown as "Name (Zone)" by `Tracker.ShowKey`), and
Rankings, the rank-up board, the kills panel, the loot table, worth
(`Value:FromTally`, `FromDatabase` by the key's zone), the mob tooltip and
the nameplates (`Tracker:KeyHere`, the zone you are in) read the line's
tally (`Tracker:Tally`, `Tallies`, `Lines`, `IsSplit`). A plain name is
still the whole. Kills from before were laid out once at login, before any
loot, from the player's own loot records (`Tracker:SeedAllZones`; one zone
is copied whole). The drop rates fanfare plays at the 20th kill of the
line (2026-11-17: a 9th Hillsbrad Miner on its line had played it; tested
in `tools/test_unlockline.lua`). The 100th and later fanfares, goals,
Stats and Moments still count the whole name. Never shared (Share's whitelist). Tested in
`tools/test_zonelines.lua`.

One mob ID, one zone (2026-12-19, a player's report): the zone was the one
the client names where the player stands, so a mob on a zone line, or in a
spot the client names as a zone of its own ("Dalaran" beside Old Dalaran
Ruins, "Azurelode Mine", "Hillsbrad", "Crusader's Outpost"), was split into
two lines. Each mob now keeps `npcZones[npcID] = zone` (never rename): the
zone its ID's first kill was kept in, where every later kill of that ID
goes (`Tracker.KillZone`). An ID first met after kills were kept without
one joins the saved zone with the most kills whose loot records hold its
level (2 levels slack), else the zone you stand in. Mobs that only share a
name have their own IDs and still split. No readable ID means the zone you
stand in, as before. One ID living in two zones keeps every kill in its
first. `places` still holds where you stood; the Zone Board and Grind to
60 hear the zone the kill was kept in. Given the live mob's guid, `Tracker:KeyHere` reads
its ID's line. Lines split before stay as they are. Tested in
`tools/test_zoneedge.lua`.

## Drops only

A player asked (2026-10-11, the owner agreed) for Farmer to leave skinning
out and show only drops, on by default (the owner, 2026-10-11). "Hide
skinning" on the Loot page of Settings (`hideSkinning`, account wide, on
unless unticked; never rename it) and `/farm skinning [on|off]` (on shows
skinning). Ticked, `DB:HidesItem` and `DB:HidesSource`
leave out every `kind = "skinning"` source and every item the data names a
skinning spot for (`item.fromSkinning`: leather, hides, scales), since a
skin opens a loot window and recorded loot has the leather as a drop. The
search is the exception (the owner, 2026-10-15): it lists skinning items and
spots ticked or not and leaves out only the hide list (`DB:IsHiddenItem`),
while its PER KILL worth (`Value:ForMob`) still leaves skinning out.
`DB:ByName` (Rankings, worth estimates), `Value:FromTally`,
`Tracker:Summary` (panel, loot table), the Grind tab and the tooltip line
follow it, and so does the session (the Loot tab, its looted count, a
mob's loot worth, the session's worth and gold per hour, `Value:Session`,
`Tracker.Counts`); recorded data is never changed, and goals and their
arrow still follow a goal for leather. The Grind tab's Leather view is the
one exception: it shows while the character knows Skinning, ticked or not
(see "Grind: Leather, Ore and Herbs"). Every item a skinning window gives
is noted account wide in `skinnedItems` (`DB:NoteSkinned`,
`DB:WasSkinned`; never rename it), so a skin the data lists only as a drop,
or one Forever added, counts as skinning too. `DB:SetShowSkinning` moves `DB.hiddenVersion`
and calls `DB.hideWatchers`, so only the lists that show it redraw.
Tested in `tools/test_showskinning.lua`.

The hide list (the owner asked the same day for a blacklist): a mob, node
or item the player never wants to see, kept account wide in `hiddenItems`
and `hiddenSources` (`[lower case name] = name`; never rename either; an
item is keyed by the data's English name). `DB:Hide`, `DB:Unhide`,
`DB:IsHiddenItem`, `DB:IsHiddenSource`; `DB:HidesItem` and
`DB:HidesSource` answer for both rules, and the same `hiddenVersion` and
watchers redraw. A right-click on a row in the search, Rankings, Grind,
the loot table or the kills panel opens `UI/HideMenu.lua` ("Hide NAME",
nothing hidden until a line is clicked); `UI/HiddenWindow.lua` (`/farm
hidden`, Settings > Loot, `hiddenScale`) lists them with Show again;
`/farm hide <name>` and `/farm unhide <name>`. Rankings, the panel's
mobs (`Tracker:SessionMobs`) and the Loot tab (`TrackerUI:SessionItems`)
leave hidden ones out; recorded data is never changed. Tested in
`tools/test_hidelist.lua`.

The hide list reaches the Gather Route, Gather to cap and a goal's places
too (bug pass, 2026-12-14). The route and the path passed a name to
`DB:HidesSource`, which answered only for a source table; they ask
`DB:IsHiddenSource` now, and `HidesSource` answers for a name as well.
`Spots:Candidates` leaves hidden mobs, nodes and clams out, so a goal's
Where list, its arrow, its card's line and Polestar's goal step never lead
with one; the three kept rankings hang on `Spots.Stamp(player)`, which
holds `DB.hiddenVersion`. Tested in `tools/test_hidelistreach.lua`.
Our own gathered spots on the maps still show a hidden node's pins (left
as is).

## The one window

The owner approved the mockups and said build it (2026-10-30): one
house-look window with a rail down its left side, a button for each
Blackthornes addon loaded (Farmer, Tradeskills, Equipment, Pets, Butler),
and the picked addon's own tabs beside it; one size, one size grip, one
fold gem, one place. It was built first in the Classic Era copies and
copied here by hand for Forever; nothing here reads or changes the Classic
repos. `UI/SharedWindow.lua` is the same file in all five Forever addons
(a fix to it belongs in all five), and so is `tools/test_sharedwindow.lua`;
like the shared minimap button, every copy signs up in
`_G.BlackthornesWindow`, each addon joins with `SharedWindow:Join` (beside
its `SharedMinimap:Join`), and the copy with the highest `FILE_VERSION`
builds the window. Forever counts its own `FILE_VERSION` from 1. An addon
whose pages have moved in gives `host = { enter(area), leave() }`; until
then its rail button opens its own window, so every addon works as before.
On unless unticked ("One Window:" on the General page; nil reads as on,
and a player who ticked or unticked it keeps that). Saved in every loaded
addon's account save, account wide, never rename them: `oneWindow`,
`oneWindowAt` (the newest wins), `oneWindowPick`, `oneWindowLeft`,
`oneWindowTop`, `oneWindowScale`. Floating pieces (Kills & Loot, arrows,
plaques, the loot feed, the XP bar, Feed buttons, the upgrade quest panel
and the like) stay their own.

Docking: while the game's auction house, mailbox, vendor or trainer window
is open and the one window is up, it sits beside it
(`SharedWindow.PLACES`, `Arrived`, `Dock`, by screen position only, never
in a fight), its rail a row of emblems along the top. Moving it there
saves nothing. When the game's window closes it goes back to its own place
(`Undock`) and to the addon open before (`Left`, `hub.back`). Forever's
client can close those windows through the interaction manager without
the old close event, so `PLAYER_INTERACTION_MANAGER_FRAME_HIDE` undocks
too (`SharedWindow.InteractionPlace`: `Enum.PlayerInteractionType`'s
MailInfo, Merchant, Trainer and Auctioneer, else 17, 5, 7 and 21); a later
close event for the same place changes nothing. At the auction house only
Tradeskills is needed (`PLACES.auction.only`). Tested in
`tools/test_sharedwindow.lua`.

Kept beside (2026-10-31, FILE_VERSION 3): while a game window is open, a
watcher on the one window (`SharedWindow.Keep`, every `KEEP_EVERY`
seconds, only while shown, never in a fight) docks it once the game shows
its window late, and places it beside again when the game's window moves
or the one window changes width or scale (`hub.spot`). A window too wide
for the room left was pulled back over the auction house by the screen's
edge, then narrowed to the Auction House tab where it stood. Dragged by
hand while docked, it stays. Tested in `tools/test_sharedwindow.lua`.

Closed by the player (2026-11-01, FILE_VERSION 4): closed while a game
window is open (its close gem, or Escape, which closes the vendor too),
it stays closed when that window goes; it never comes back by itself. Only
an addon closing it on leaving a place, `SharedWindow.Close(true)`, lets it
go back to the addon open before (`hub.byItself`, read in OnHide). Butler
passes it from `UI:LeftVendor` and `LeftPlace` (`ButlerTabs:Closed(frame,
byItself)`). Tested in `tools/test_sharedwindow.lua`. Docked or undocked while folded with the fold gem (2026-11-05, FILE_VERSION 6: a player found it squashed after unfolding), the sizes are worked from the size it opens back up to (`SharedWindow.FullSize`, FoldWindow's `state.width`/`state.full`), never the folded strip's, so it opens at the right size.

Farmer's tabs have moved in (2026-10-30): the host is `FarmerTabs` in
`UI/Main.lua` (`FarmerTabs.host`, given to `SharedWindow:Join`). With One
Window on, opening Search, Rankings, Grind, Stats or Settings opens the one
window on Farmer (`FarmerTabs:Route`, from `UI:Show` and
`SettingsUI:Show`), each laid into its area bare of its own rim and grip,
its tabs hung under the one window. A tab hiding only closes the one
window when it is a Farmer tab in the area and no tab change or swap is
under way (`FarmerTabs:Closed`, `switching`, `leaving`), so picking
another addon on the rail never drops Farmer back to its own window.
Kills & Loot, Goals and the other panels stay their own. "One Window:"
sits on the General page. Tested in `tools/test_onewindow.lua`.


Each addon gets its own height (the owner, 2026-11-16, after Butler's tall
page with gold goals left every addon after it stretched to the screen's
foot with empty room). Every addon's host only grows the window
(`Grow`), so `SharedWindow.Pick` first puts it back to its own size
(`SharedWindow.Settle`, `SharedWindow.BaseSize`: the usual size, or
docked less the rail and plus the row), its top left corner kept, and the
addon shown next grows it only as far as it needs. Butler's gold goals add
at most `UI.GOALS_MAX_EXTRA` (200) and scroll past it, and
`ButlerTabs:Grow` gives room back when they shrink, never below
`BaseSize`. FILE_VERSION 10. Tested in `tools/test_sharedwindow.lua`
(and Butler's `tools/test_onewindow.lua`).

Butler at the vendor (a player's report in #bug-reports, the owner pressed
Start Fix, 2026-11-17; `UI/SharedWindow.lua` FILE_VERSION 13, in all five):
`PLACES.vendor.prefer = "butler"`. Up on another addon as a vendor opens,
`SharedWindow.Arrived` turns the window to Butler (`SharedWindow.Preferred`)
when Butler has moved in and its host's `wants("vendor")` says yes ("Vendors"
ticked, the Butler Bar off; a failing answer counts as no). Unlike `only`, the
row of addon buttons stays. `hub.back` is kept first, so closing the vendor
goes back to the addon open before. Before, the window kept the addon picked
last, and the next vendor after `Left` reopened it came up on that addon.
Butler's own open (`UI:AtVendor`) then finds itself shown and does nothing,
in either order. Without Butler nothing changes. Tested in
`tools/test_sharedwindow.lua` (all five) and Butler's `tools/test_onewindow.lua`.

In the glass look (2026-12-20) `FarmerTabs:LayIn` stops the window
`FarmerTabs.GlassHang(window)` short of the area's foot and hangs its tabs
and version under it, inside the one window, as Tradeskills does
(`TSTabs.GlassHang`); `FarmerTabs:Grow` asks for that much more height.
Hung below the area, the tabs and their glass fell past the one window's
foot. Tested in `tools/test_settingsversion.lua`.


## The window stays on screen (2026-12-01)

The owner saw the one window hang off the bottom of the screen again
(Farmer tab, 1.40.1), after fixes on 2026-11-01 (`SharedWindow.Fit`),
2026-11-16 (`Settle`) and Butler's 2026-11-18 (`ButlerTabs.MostHeight`).
Why each came back: `Fit` only capped the height. A window whose saved
top sat low kept that top, so a page that grew it pushed the bottom off;
the game's clamp to the screen acts only while the window is dragged.
The cap's 60 pixel margin also left out the rim, plate and size grip, a
host that grew the window without calling `Fit` was never held, and a
new UI scale or screen size was never looked at.

Now (`UI/SharedWindow.lua` FILE_VERSION 19, the same in all five):
`SharedWindow.Room` takes the screen less what reaches past the edges
(`SharedWindow.Reach`: Titanforged's rim and plate, `GRIP_ROOM` below);
`Fit` caps the height (folded, the size it opens to) and then calls
`SharedWindow.KeepOnScreen`, which moves the window so all of it is on
screen, top first, never while dragged or folded, and never writes the
saved place. The window calls `Fit` itself on `OnSizeChanged` and
`OnShow`, after `Dock` places it beside a game window, and on
`DISPLAY_SIZE_CHANGED` and `UI_SCALE_CHANGED`, so no host can skip it.
Guard: `tools/test_windowonscreen.lua` (the same in all five) fails if
the size hook, the move, the dock fit, the screen events or the rim's
room is taken out. Never remove those; a host may still call `Fit`.

## The shared minimap button

A player asked, the owner said build it from a mockup (2026-10-28), in all
five addons: one minimap button for every Blackthornes addon loaded, whose
click opens a small menu (the house frame, "BLACKTHORNES" on the plate, a
dark glass row for each addon with its icon and name; since 2026-10-29 no line under the name, and the menu is as wide as its longest name, measured). A
row's left-click opens the addon, right-click its settings; Farmer's
middle-click brings back its panels and Equipment's Shift-click toggles
the upgrade quest. `UI/SharedMinimap.lua` is the same file in all five (a
fix to it belongs in all five), and so is `tools/test_sharedminimap.lua`.
There is no shared core addon: every copy signs up in
`_G.BlackthornesMinimap`, each addon joins with its own button
(`SharedMinimap:Join`), and the copy with the highest `FILE_VERSION` draws
the shared button and menu. It is on by default (the owner, 2026-10-28):
"Combine Addon Buttons:" in each addon's Settings, ticked unless unticked;
unticked, every addon keeps its own button. Only our own buttons are hidden
or shown, never the game's. Saved in every loaded addon's account save,
account wide, never rename them: `minimapButton` ("shared" or "each", nil
reads as shared), `minimapButtonAt` (the newest answer wins) and
`minimapSharedAngle`. Never call it "One for All" (another addon's name).
Every addon's own button also takes left-click to open and right-click for
settings. Its face is the Blackthornes sign, a gold B in a ring of thorns on
a dark round face (the owner picked it over the anvil, 2026-10-28):
`Media/Frame/MinimapBadge.tga`, drawn by `tools/make_minimap_art.py` (the
same tool in all five; rerun it, never edit the TGA).

The launcher for addon bars (asked 2026-11-17, the owner said build it;
`UI/SharedMinimap.lua` FILE_VERSION 4, the same in all five): when another
addon has already loaded LibDataBroker-1.1, the copy that draws signs up one
launcher named "Blackthornes" with it, once (`SharedMinimap.Launcher`,
`hub.launcher`; tried again at each Apply and at PLAYER_LOGIN, since a bar
may load after us). LibStub is read with `rawget` and the library asked for
quietly (`silent = true`) inside a pcall; we never ship LibStub or the
library, so without them nothing changes. Icon `Media/Frame/MinimapBadge`,
label "Blackthornes AddOns". Clicks (`SharedMinimap.LauncherClick`): left
opens the shared menu beside the bar's frame (`ToggleMenu(anchor)`,
`hub.menuAnchor`), right opens the All Addons settings
(`SharedWindow.OpenAllAddons`, else the first addon's settings), middle runs
Farmer's `middle` (brings back its panels). The tooltip reuses the shared
button's lines, no new words. Never name the bar addon that asked. Tested in
`tools/test_sharedminimap.lua` (part 7).

Left where a button drawer puts it (FILE_VERSION 5, 2026-11-27; a player's
button went missing in a minimap button drawer, the owner said build it):
a drawer takes a button by giving it a new parent. `SharedMinimap.TakenAway(button)`
is true once a button's parent is no longer the minimap; then
`SharedMinimap.Reposition` and each addon's own `UpdatePosition` leave it
alone instead of pinning it back on the ring, where it ended up out of
sight. Show and Hide still follow "Combine Addon Buttons:". Tested in
`tools/test_sharedminimap.lua` (and Farmer's `tools/test_minimap.lua`).

Middle-click for Kills & Loot (FILE_VERSION 6, 2026-12-09, the owner said
yes): with Farmer loaded, a middle-click on the shared button runs Farmer's
`middle` (brings back its closed panels) and the hover shows Farmer's own
`middleTip` line ("Middle-click for Kills & Loot.", from Farmer's language
files). Without Farmer, no line, and a middle-click opens the menu. Farmer's
close line now says "Kills & Loot is closed. Middle-click the minimap button
to bring it back."

## The settings pages (from Tradeskills)

The owner asked (2026-10-09) for Tradeskills' Settings upgrade in Pets,
Equipment and Farmer. `UI/SettingsPages.lua` is the same file in all three
(a fix to it belongs in all three): category pages along the top
(`settingsPage`, the one left on), two columns a page, what a setting does
as the row's tooltip ("Show descriptions", `settingsDescriptions`, off by
default, puts it back under the rows), "Find a setting", and Text size
(`textSize` normal/large/larger adds 0/1/2 to `Theme.sizes`, now a lookup
over `Theme.BASE_SIZES`; read once, so it waits for /reload). The window
fits its fullest page, so no page scrolls. Add a setting with
`pages:Row(page, column, label, description)` and
`pages:Section(page, column, "HEADING")` in `UI/Settings.lua`; every
`/farm` command has a button or control there (`tools/test_settings.lua`
checks `ns.commandOrder` against them), but never one that deletes data:
resets stay typed `reset confirm` commands. Commands that only list things
in chat are typed only (the owner, 2026-10-15; the test's `chatOnly`
list); checks and debug are typed only too (the owner, 2026-10-23). The owner's Settings standard
(2026-10-15): labels in Title Case ending with ":" ("Text Size:"),
one-word buttons ("Open", "Show", "On"), a hover only when it adds
something (`pages:Row(..., nil)` shows none), never "Same as /farm ...",
section headings ALL CAPS. The pages are Kills, Loot, Map & goals,
Sharing, General and About (2026-10-29: UI and Advanced became General;
a saved `settingsPage` of "windows" or "advanced" opens General,
`SettingsUI.OLD_PAGES`). The minimap button always shows: no setting,
no `/farm minimap`, and a saved `minimapHidden` is kept but not read.
Settings is the main window's last tab (the owner, 2026-10-27, in every addon): SEARCH,
RANKINGS, GRIND, STATS, then SETTINGS flush right (`right = true` in
`Widgets.CreateTabStrip`, kept flush by `strip:SetRoom` as the window
grows). There is no header Settings button. Settings hangs the same tabs
(`UI.Tabs()`), opens in the window's place and the window steps aside
(`SettingsUI:Show`, `UI:Show`, `SettingsUI:OpenTab`), at the window's
size (`SettingsUI:TakeWindowSize` after each `pages:Fit`; what Settings
needs is `SettingsUI.need`, which `UI:WindowWidth`/`WindowHeight` grow
to), its scale (`windowScale`) and its spot (`point`, `relativePoint`,
`x`, `y`). `settingsScale`, `settingsPoint`, `settingsRelativePoint`,
`settingsX` and `settingsY` stay in the save, unread; never rename them.
The minimap's right-click still opens Settings. Tested in
`tools/test_settingstab.lua`.
Word choices are drop-downs, never < > pickers or word steppers (the
owner, 2026-10-23): `Widgets.CreateChoice` takes a stepper's opts
(min, max, step, value, format, onChange) on Pets' `Widgets.CreateDropdown`
and answers `SetValue(value, silent)`, `GetValue()`, `.text` and
`:Pick(value)` (what a menu click does); only numbers keep a +/- stepper.

## The house frame (Titanforged)

The owner picked this look for all four addons on 2026-10-04 (Tradeskills had it
first). It's the game's own window shape with the light turned up: a gold
metal rim with corner gems, a round portrait with the addon's emblem, the
name on a plate across the top edge, a red close gem, and tabs hanging below
the window. Buttons are raised metal with gold labels; the main action is
solid gold with dark "ink" lettering, and only a gold face gets ink.

`UI/Titanforged.lua` (`Titanforged:Dress(frame, opts)`, `:Opened(frame)`)
is Tradeskills' file with the plate measuring by size, since Farmer's
`Theme.TextWidth(size, text)` differs. The art is `Media/Frame/*.tga`, drawn
by `tools/make_frame_art.py`; rerun it, never edit the
TGAs. Hanging tabs are `Widgets.CreateTabStrip(..., { hanging = true })`,
ported from Tradeskills. Glows and glints follow the Window effects setting
(`Motion.Level()`). The search window wears the whole frame; settings,
export and the loot table the plate and close gem; the goal picker and
Where to farm the rim and close gem (their own titles stay inside). The
kills panel, the goals panel, banners and toasts stay up while playing and
keep their own frame, though their lines are dark glass too (2026-10-12:
`TrackerUI.Stripe` shades each line once a redraw, the open mob is
`glassActive` with a bright gold edge, an open card's lines sit on its
`glassAlt` card; the goal cards and spot rows alternate by index). Anything placed inside a dressed window stays 6 pixels
in from its edge, or it covers the rim.

Every window wears the house size grip (the owner, 2026-10-11, as in
Tradeskills, Equipment's quest panel and Butler): `Widgets.CreateSizeGrip`,
a gold-edged square with six dots outside the bottom right corner. Dragging
changes only the window's scale, from its top left corner, 50% to 150%, so
nothing is laid out again mid-drag and no text is cut; right-click is
normal size. Saved in percent, account wide, never renamed: `windowScale`
(search window, Rankings and Grind), `trackerScale` (kills panel, its own
grip), `settingsScale`, `lootTableScale`, `exportScale`, `goalsScale`,
`goalSpotsScale`, `goalPickerScale`. A new window gets one too
(`tools/test_windowgrips.lua`). The goal arrow is the shared dial, left
as it is.

List rows are dark glass (the owner picked it 2026-10-10 over a gold glow
that lit every row; Tradeskills and Equipment have the same):
`Widgets.CreateRowList` rows alternate `glass`/`glassAlt` with a fine line
under each, and the gold wash lights only the row under the mouse. A
gradient that fades goes through `Theme.LightGradient`, which hides it at
0; faded with SetAlpha alone it stayed lit on Forever.

## The fold gem

A player asked, the owner picked the mockup (2026-10-24), in all five
addons: a small gold gem left of a window's red close gem folds the window
down to its plate and opens it back up. `UI/FoldWindow.lua` is the same
file in all five (a fix to it belongs in all five), and so are
`tools/make_fold_art.py` (draws `Media/Frame/FoldGem.tga`; rerun it, never
edit the TGA) and `tools/test_foldwindow.lua`. `FoldWindow:Add(frame,
{ onToggle, canFold })` after `Titanforged:Dress`; it sits on the trim, so
`Titanforged.lua` and `BlizzardLook.lua` are untouched. Folded, the window
keeps its place and width and is `FoldWindow.HEIGHT` tall: the rim, fill
and halo stay (`FoldWindow.Keeps`, by where each lies), the bottom corners
and everything else on it hide and stay hidden while folded, and it can
still be dragged. The gem again, closing it, or opening it by a command or
the minimap button opens it full (`Unfold`). In a fight it will not fold
over a button the game guards. With the Blizzard style it is the game's
own minimize and maximize art when the client has it. Tooltips "Collapse
this window" and "Expand this window"; nothing is saved. Here: the main window (search, Rankings, Grind and Stats; `UI/Main.lua`).

The round button (the owner tapped Build it on the mockup, 2026-11-22, in
all five): the fold gem now folds a window into a round button, the
addon's `Media/Frame/Portrait.tga` ring with its `Emblem.tga` inside
(`FoldWindow.SIZE` 46), on the window's top right corner where the
fold gem is (`FoldWindow.OUT` 8 past it; the owner, 2026-11-22). Opened
from a dragged button, the window's top right corner meets it. The strip and `FoldWindow.HEIGHT` are gone.
Folded, the window stays shown but empty: every region and child hides
(kept hidden by the same hooks as before), it takes no clicks or wheel,
and its name leaves `UISpecialFrames` so Escape leaves it alone. A click
on the button opens it (`Unfold`), at the same size; dragged, the window
opens where the button is and hears its own `OnDragStop`, so it keeps that
spot. The button stays on screen, and a newer one steps down off an older
one it would cover (`FoldWindow.Unstack`, across all five through
`_G.BlackthornesFoldHub`). Saved account wide as `foldedWindows[key] =
true` and the button's spot as `windowSpots["fold:" .. key]` (screen
pixels, like `KeepSpot`; never rename either), through
`SharedWindow.ReadSave`/`WriteSave` (FILE_VERSION 16). Keys are the
addon's folder name, ":" and the `key` given (else the frame's name); the
one window's is `BlackthornesOneWindow` (shared). After a /reload a window
up at login folds again with its button where it was left (the first show
since login only); one not up comes back as a button `RESTORE_AFTER` (2)
seconds after login when an opener was given with `FoldWindow:Opener(key,
{ open })` at load time, else it opens full next time. Opened by a command
while that button waits, it opens full and the button goes. Closing a
folded window (a `Hide` call) opens it full next time. Panels that stay up
(HouseKit `CreatePanelGems`) pass `round = { frame, key, title, pill,
line, onToggle }` and fold the same way (`FoldWindow:Join`). Tooltip: the
window's name in gold (the plate's words or `title`), its own `line`,
"Click to open it again." and grey "Drag to move it."; `pill` is the small
number under it, `FoldWindow:Refresh(frame)` updates both. The one window
uses `MinimapBadge.tga` and "Opens to %s." (the addon picked last); only
the copy that draws it brings its button back. While it folds,
`state.folding` is true and `SharedWindow.Close` does nothing: hiding the
one window's area made each addon's page ask for a close, so the one
window shut and never came back from its button (2026-11-22). A window
closed anyway as it folds opens full instead. Tested in
`tools/test_foldwindow.lua` (the same in all five).

Folded, the window hears no mouse at all (a player, 2026-11-25: the
game's ping said "Can't ping this." over the whole empty one window).
`Deafen` turns off `EnableMouse`, `SetMouseClickEnabled`,
`SetMouseMotionEnabled` and the wheel, and sets `SetHitRectInsets` so no
part of the frame hears the mouse; `Hear` puts each back as it was when it
opens. SharedWindow went to FILE_VERSION 17 so a fixed copy draws the one
window. Tested in `tools/test_foldwindow.lua` (`Catches`).

Here, Kills & Loot (`round` key `KillsAndLoot`: this session's kills under
it, "This session: N kills, X looted." on the tooltip; folded, its redraw
draws nothing, and a docked Goals panel moves up under the button) and
Goals (`Goals`: "3/5" and "N of M goals done."), with openers for Main,
Settings, the Zone Board (its tooltip names the mob hunted) and the
fishing panel. Tested in `tools/test_roundbutton.lua`.

## The Blizzard window style

The owner asked (2026-10-10) for a choice of the game's own look beside
Titanforged, in all four addons. "Window style" in Settings (`windowStyle`,
`titanforged` or `blizzard`, Titanforged by default; read once at login,
so a change waits for /reload, as Text size does; a drop-down on the Windows
page). `UI/BlizzardLook.lua`
is the same file in all four (a fix to it belongs in all four): picked, it
lays the game's colours over `Theme.colors` (grey metal, the game's gold,
plain rows with a blue bar for the one picked) and puts out the halos;
`Titanforged:Dress` hands the window to `BlizzardLook.Dress` (silver rim,
a title tab where the plate sits, a silver-ringed portrait and the game's
`UIPanelCloseButton`, with the same trim fields); and the widgets call
`BlizzardLook.Button`, `.Checkbox`, `.Tab`/`.SelectTab` (hanging tabs) and
`.Thumb`/`.LightThumb` (Farmer's list scrollbars and the export box) to
wear the game's own texture files. It never touches a Blizzard frame. Each
file is checked once (`BlizzardLook.HasArt`); a client without one keeps
that widget in the house look. Farmer has no probe; Tradeskills',
Equipment's and Pets' probes list what is missing.
New widgets should look right in both styles.

## The goal arrow, copied to Equipment and Pets

Equipment's upgrade quest and Pets' compendium have the same dial (asked
2026-10-08): Equipment's `Logic/QuestArrow.lua` and `UI/QuestArrow.lua`
and Pets' `Logic/BeastArrow.lua` and `UI/BeastArrow.lua` copy
`Logic/Arrow.lua` and `UI/Arrow.lua` here, and their
`tools/make_arrow_art.py` is this repo's, drawing the same
`Media/Arrow/*.tga`. None of them calls another for it. A fix to the dial
or its art in one belongs in all three.

The dial lies back like a compass on the ground (the owner picked it
2026-10-13 from `previews/arrow-3d/` in the project files). A tilted view
cannot be turned with SetRotation, so `tools/make_arrow_art.py` (numpy)
draws `Ring.tga` once and the blade with its shadow at 64 headings in
`Blade.tga` (8 a row, frame 0 straight ahead, then anticlockwise), its
glow in `BladeGlow.tga`; the dial shows the nearest frame with
SetTexCoord (`ArrowUI.FrameFor`), only when the frame changes. The blade
carries its own gold, so only its glow is tinted.

The slim pill (the owner picked "A. Slim Pill" 2026-11-25 from
`Docs/mockups/arrow-redesign/index.html` in the project files, in place of
the dial above, in all five addons): one thin dark glass pill, 26 tall at
100% Arrow Size and 140 to 300 wide by its words (taller only when a long
name wraps), a gold hairline edge, a round dark well at the left end, the
red close gem inside the right end. The name on top in gilt, the distance
under it in white; the place and note lines are gone. The chevron is flat,
so it turns with SetRotation in 180 steps (`ArrowUI.FrameFor`, `TURNS`),
touched only on a new step. There: a green check in the well, the edge and
rim green, "You're there". Can't point (a boat, a Hearthstone, far away):
a gold dot that pulses on Full only, and the second line says "Step N of
M" (`ArrowUI.StepText`) on a trip. `make_arrow_art.py` now draws
`Pill`/`PillEdge` (white, three slices), `Well`, `WellEdge` (white),
`Chevron`, `ChevronGlow` (white), `Dot` (white) and `Check`; Ring, Blade
and BladeGlow are gone, and the step box's small dial (`UI/TravelCard.lua`)
uses the same Well, Chevron and Dot. `ArrowUI.dial` is the pill itself, so
the step box hangs under it. No clicks, no hover card, as before. The
build code is the same in all five arrow files apart from names.

TomTom (a player asked, the owner agreed 2026-10-09, then asked for it in
every addon with an arrow): with TomTom installed, each arrow hands its
place to TomTom (`Logic/TomTom.lua` in Farmer, Equipment and Pets, read
through `_G.TomTom:AddWaypoint`/`RemoveWaypoint` inside a pcall, waypoints
never persistent). "Use TomTom" (`useTomTom`, account wide, on unless
unticked; `arrow tomtom` on each addon's command) hides the dial while
TomTom shows the way, and the waypoint goes whenever the dial would hide,
so the one-arrow rule holds. The files are the same apart from names
(Farmer's reads the goal arrow's `x`/`y`, the others `mx`/`my`); a fix to
one belongs in all three.

Farmer's arrow can also follow a camp from the Grind tab (a player asked,
the owner agreed 2026-10-09; `Arrow:Grind`, `Logic/Grinding.lua`). That is
Farmer's own feature, not part of the shared dial.

The arrow moves on past empty spots (the owner said yes, 2026-10-26,
from the cross-game check): a node spot you come within
`Arrow.ARRIVED_NODE` (12 yards) of, gathered or not, counts as checked
for `Arrow.CHECKED` (3 minutes) and sorts after the rest, as a spot just
picked does (`Arrow:NoteArrivals`, looked at every `Arrow.SWEEP` seconds
over the listed spots only; `WasChecked`; session only, nothing saved).
Passing one on the way checks it too; reaching a right-click pick lets
the pick go. Grind tab and Gather to cap spots are nodes
(`GrindGather.NodeCamp`'s `kind = "node"`), so they arrive at 12 yards
too. Farmer's own; the other dials are untouched. Tested in
`tools/test_arrow.lua`. The harvest file now ends
with the creature types seen in game, as `if DB.CreatureTypes then ... end`
so Equipment's and Pets' readers of `Data/Data_Harvested.lua`, whose `DB`
has only `RegisterItem`, keep working.

The dial takes no clicks and shows no hover text (the owner,
2026-10-23: the clicks confused players): drag moves it, the red gem
closes it, and nothing else. Never add a click or tooltip to it again
unasked; the same in every addon with an arrow.

Arrow Size (the owner, 2026-10-26, in every addon with an arrow): "Arrow
Size:" under "Guide Me:" picks 50%, 75% or 100% for the whole dial,
plate and words (`ArrowUI.SIZES`, `Scale`, `Size`, `SetSize`; `arrowSize`,
account wide, nil for 100, never rename it). The saved spot is kept in
the screen's own units (stored times the scale), so a new size keeps the
arrow where it was. No hover. Tested in `tools/test_arrowsize.lua`. A fix
belongs in all five.

Only one Blackthornes arrow is on screen at a time (the owner asked
2026-10-08): Farmer's goal arrow, Equipment's quest arrow and Pets' beast
arrow agree through one global table, `_G.BlackthornesArrows`
(`wants[addon]` while that arrow has something to show, `claims[addon]` the
`GetTime()` it was last turned on or aimed). The one wanting to show with
the latest claim is drawn; the others wait hidden. The lines are the same
in each dial's file (`ArrowUI:Claim`, `ArrowUI.Wins`); a change to them
belongs in all three.

The dial rests while you stand still (the owner saw memory climb while idle
in town, 2026-11-23). Each read of the dial makes new tables, 33 a second.
While `IsPlayerMoving()` says no, `GetPlayerFacing()` is the same as at the
last read and that read changed nothing on the dial (`ArrowUI:Quiet`,
`settled`, `aimFrame` for a swing still under way), it is read only every
`REST_STEP` (0.5 s). A client that won't say keeps up every step. In
Farmer's `UI/Arrow.lua`, Equipment's `UI/QuestArrow.lua`, Pets'
`UI/BeastArrow.lua` and Tradeskills' `UI/WayArrow.lua`; a fix to one
belongs in all four. Strings cost nothing here: Lua 5.1 keeps one copy of
each, so text that comes out the same each tick makes no garbage.

## Our own map marker

A German player found nothing at the Crossroads; the owner said do all
six fixes (2026-10-29, in every addon): Forever turns the game's map pin
down without a word, so a click on a Where to farm place in the zone you
stand in (`Spots:Share`, `Spots:Mark(spot, name)`) lays our own gold
marker on it (`UI/SpotMarker.lua`, the same file in Pets, Tradeskills,
Butler and Farmer; Equipment's `MapPins:Spotlight` is the same look, a
fix to one belongs in all): a gold ring with the name under it, two waves
for `WAVE_FOR` seconds then a breathing glow (Effects Subtle a still
glow, Off still). The game's pin is still tried and counts only when
`C_Map.HasUserWaypoint` says it stuck; with it the marker goes with the
pin, without it when you stand within `Arrow.ARRIVED_NODE` of the spot.
"(pinned on your map)" is said only when one of them shows. Listed in
the TOC. Tested in `tools/test_spots.lua`. Not
yet seen in game.

## The way there (arrows across zones and the sea)

The owner said build it (2026-10-21, from a mockup): an arrow aimed at a
place in another zone or on the other continent leads the way step by
step instead of pointing straight over mountains and sea. On unless
unticked: "Guide Me:" under GOAL ARROW on the Map & goals page
(`arrowRoute`, account wide, never rename it) and `/farm arrow route
[on|off]`. `Logic/Travel.lua` plans it: a shortest-time search over the
flight masters this character knows (read when a flight master's map
opens, `TAXIMAP_OPENED`, kept by GUID in `travelFlights[guid]`), the boats
and zeppelins of its side, its Hearthstone once the landing spot has been
seen (`travelHearth[bind]`) and walking. A walk through other zones aims at
the spot you crossed that border before (`travelCrossings["From|To"]`,
learned as you walk, averaged), else the nearest edge of the next zone,
"toward NAME"; never a made up spot. Never rename any of these. Planned
again on a new place, zone change, landing or flight learned, else every
`REPLAN` seconds; held still on a flight (`UnitOnTaxi`) and in a fight.
`Data/Travel.lua` (flight masters, flights, docks, rides) is written by
`tools/make_travel.py <tables> <build>` from the Forever client's game
tables (TaxiNodes, TaxiPath, TaxiPathNode, GameObjects); never by hand,
and each dock spot is a real row (`DOCKS`). A flight's time is its real
length along its TaxiPathNode points (`lengths`, one a pair in `paths`'
order, 2026-10-28) over `FLIGHT_SPEED`; only a 0 falls back to the
straight line times `FLIGHT_DETOUR`. The arrow's state carries `trip`
(`Arrow:TripState`: "Step 2 of 3", the step's words); TomTom gets the next
stop (`TomTomLink.Point`). `UI/TravelCard.lua` is "Your Way There"
(`travelCardX`, `travelCardY`, `travelCardScale`), `UI/TravelMap.lua` the
gold line on the world map (dotted flights, dashed boats, solid walks,
never in a fight, its dot `Media/Frame/TravelDot.tga`).

The same files in every addon (a fix to one belongs in all):
`Logic/Travel.lua`, `Data/Travel.lua`, `Data/TravelZones.lua` (the zones'
map IDs, which border which, the capitals inside a zone and the flight
masters' short zone names, written by `tools/make_travel_zones.py <Farmer
folder>` from Farmer's zone data; never by hand) and, where an arrow takes
trips, `UI/TravelCard.lua` and `UI/TravelMap.lua`. They never name an
addon: what differs comes through `ns.TravelHost` (DB, Owner, ZoneOf,
Show, Here, InInstance, Key, Changed, Refresh, State, Print; Farmer's is at
the end of `Logic/Arrow.lua`), each left out falling back to
`Travel.Defaults`. Each copy plans for its own arrow, keeps its own save,
and signs up in `_G.BlackthornesTravel.copies`, so the flights, crossings
and Hearthstone spot one addon learned count in all (`Travel:AllFlights`,
`Travel:Kept`). An addon without a dial (Tradeskills, Butler) asks
`Travel:Guide(target)` for its Show the Way: the steps as lines and the
next stop as `{ map, x, y, name }` to pin. `/farm arrow check` has a "way there" line. Tested in
`tools/test_travel.lua`.

## Reading the probe

The owner asked (2026-10-10) for check results without screenshots, in all
four addons. `ns.KeepCheck(name, fn)` in `Core/Init.lua` runs a check that
prints to chat, keeps every line it prints (colours and links taken out, a
secret value kept as "(secret)") and saves them in the account save as
`lastProbe = { check, at, version, lines }`, replacing the last one; chat
adds "Saved. /reload to write it." It wraps `/bts probe`
(Tradeskills, saved under `BlackthornesTSDB.global`), `/beq probe` and
`/beq arrow check` (Equipment), `/bpet probe` and `/bpet arrow check`
(Pets), and `/farm arrow check`, `/farm gathering check` and `/farm harvest
check` (Farmer, which has no probe; the harvest check readies itself and
runs on the next loot window, to see what a dungeon lets it read). None has a Settings button (the owner, 2026-10-23: checks and debug are typed only, so players never see them; `RegisterHiddenCommand` keeps them out of help, Tradeskills' short help leaves them out). Never rename `lastProbe`; a new
check that players run for a report goes through `ns.KeepCheck` too, and a
fix to it belongs in all four.

When the owner says "read the probe": he has run the check and typed
`/reload` (or logged out). Read the addon's account save, read only, from
`WTF\Account\<account>\SavedVariables\` (`Blackthornes_TS.lua`,
`Blackthornes_Farmer.lua`, `Blackthornes_Equipment.lua` or
`Blackthornes_Pets.lua`), read only. Read its `lastProbe`: `check` says
which one ran and `at` when; one older than his message means the save was
not written yet, so ask him to `/reload`. Use only the probe lines; never
commit the save or copy anything else out of it.

## Discord

The addons share a Discord server, Blackthornes AddOns (public invite
https://discord.gg/f2geDecrw2, set up 2026-10-05). After a release uploads,
`release.yml` runs `tools/announce_discord.py`, which posts the version's
CHANGELOG section to the server's #announcements through a channel webhook
kept in the `DISCORD_WEBHOOK_URL` repository secret. The owner sets that secret
himself; never ask him to paste the webhook address anywhere. Without it the
step does nothing, and a failed post never undoes the upload. The tool is the
same in all four repos; a fix to it belongs in all four.

Release notes go only to #announcements (the owner, 2026-10-30): the
release workflow no longer posts in #general. `tools/post_general.py` stays
in the repo unused, and the #general paragraph below is history.

The owner asked (2026-10-09) for one post in #general per release too,
and (2026-10-10) for it to be short: a few bullets in plain words, a
sixth-grade reading level, warm, in his voice (short, contractions, no
jargon, no file or setting names, never his name), saying what players will
notice. Each release PR writes the new version's section in `NEWS.md`
(`## X.Y.Z`, like CHANGELOG.md; it never ships) next to the CHANGELOG
section: the bullets, then one line of thanks. After the upload
`tools/post_general.py` scans it with `check_package.py`'s PRIVATE list and
posts it through the `DISCORD_GENERAL_WEBHOOK_URL` secret, which the owner
sets himself, under a line with the addon's name and version (so each
addon's bullets are their own group) and "(full list of changes in
#announcements)". It carries no CurseForge link and no card (link previews
are turned off). No section or no secret means no post.
A player's name never goes in a report (the owner, 2026-10-09): no
CHANGELOG, #announcements post, commit or PR text names a player, and
`check_release.py` refuses a CHANGELOG section that credits one
(`names_a_player` in `post_general.py`). The #general post is the one
exception: its last line thanks, by their Discord name, everyone who asked
for or reported the changes, each name once ("Thanks Ana and Bob for the
ideas and reports!"); leave it out when nobody asked.
The thanks line no longer goes out with the webhook post (the owner,
2026-10-13: thank each player with a real @mention, so they get a
notification): `post_general.py` leaves out the paragraph that starts
"Thanks" (`without_thanks`), and it is posted under the release post
with the mentions once the owner approves the wording. Discord IDs never go in a repo. NEWS.md keeps
the thanks line, by Discord name, as before; ask the owner for any name
that isn't known.
This tool is also the same in all four repos.
Changes to the release posting tools
(like this one) never go in a CHANGELOG, #announcements or #general
section (the owner, 2026-10-10): they are not changes to the addon.

The language is "Deutsch" in every post (the owner, 2026-10-11): a
CHANGELOG.md or NEWS.md section about the German translation or German
clients says "Deutsch", or "Deutsch (German)" where English readers need
the hint, never "German" alone. `tools/check_release.py` warns (it does
not refuse) when this version's CHANGELOG.md or NEWS.md section says
German without Deutsch. This rule is in every addon's notes; keep them
the same.

## The rank-up pop-up

The owner asked (2026-10-13, after a mockup in
`previews/farmer-rank-up/` in the project files) for a lift while farming:
when a kill moves a mob up the measured board's top 15, or onto it, the top
15 pops up beside the kills panel and shows the move, with a short sound,
then fades. `Logic/RankUp.lua` keeps the order as it last stood (laid out a
few mobs a frame after login, `RankUp.SLICE`; nothing saved): a kill only
marks its mob (`RankUp:Killed`, from `Tracker:Record`), a second later
(`SETTLE`) and never in a fight (it waits for `PLAYER_REGEN_ENABLED`)
`RankUp:Compare` values again only mobs whose kill count moved, through
`Rankings:Entry`, so the numbers are Rankings' own. One pop-up a look, for
the mob that moved most. `UI/RankUp.lua` draws it: dark glass stripes by
place, the rows sliding over them (`RankUpUI.Items`, `Step`), the climb or
NEW chip, the glow, a hold of `HOLD` seconds while the mouse is away, then a
fade; Window effects Subtle or Off show the new order at once. The sound is
`Media/Sounds/rank-up.ogg` (`tools/make_sounds.py`), never on the 20th kill,
whose fanfare plays instead. "Rank-up pop-up" (`rankUpPopup`) and "Rank-up
sound" (`rankUpSound`), both on unless unticked, and `rankUpScale` (its size
grip) are account wide; never rename them. `/farm rankup [on|off|sound
on|off|show|reset]`. It can be dragged anywhere (2026-11-06, the owner):
its top left is kept in `rankUpX`/`rankUpY` (account wide, nil for its usual
place beside the kills panel; never rename them, `RankUpUI:SavePlace`), and
"Top 15 Position:" Set Default on the Kills page (`/farm rankup reset`,
`ResetPlace`) puts it back. Tested in `tools/test_rankup.lua`.

## Rankings outside dungeons only

The owner asked (2026-10-14) for a tick box on the Rankings tab that leaves out
mobs found only in dungeons. "Outside dungeons only" sits after the chips
(`RankingsUI.outside`), with a row on the Windows page of Settings and
`/farm rankings outside [on|off]`; off unless ticked, `rankingsOutside`,
account wide, never rename it. `Rankings:InDungeon` says by where your
kills were (the zone part of each `tracker.mobs[mob].places` key, which
inside an instance is the instance), else by the database's rows (a
Classic row's subzone naming a dungeon, or any row's zone), else outside.
A mob killed inside and out stays. `Spots.IsInstance` knows Forever's own
instances from `ns.ZONE_DATA.instances` (written by `tools/make_zones.py`;
a name that is also an open world zone, such as Deadwind Pass, is left
out) and the dungeons of `Spots.INSIDE`; capitals are no dungeon.
`Rankings:LeftOut` (hidden, or a dungeon's while ticked) is what
`Rankings:Build` and the rank-up order (`RankUp`'s `Measured`) both ask, so
the rank-up pop-up and the top farm alert follow the tick box; `RankUp.Stamp`
lays the order out again when it moves (`Rankings.outsideVersion`). Tested
in `tools/test_rankingsoutside.lua`.

## Rankings without Uncommon and better

The owner asked (2026-10-18) for a tick box on the Rankings tab that leaves
Uncommon, Rare and Epic drops out of worth per kill. "Skip Uncommon and
better" sits after "Outside dungeons only", with "Skip Uncommon Drops:" on
the UI page of Settings and `/farm rankings uncommon [on|off]`; off unless
ticked, `rankingsSkipUncommon`, account wide, never rename it.
`Rankings:Entry` takes the drops out (`Rankings.WithoutUncommon`, quality
from the loot link's colour, else the client, `WorldDrops.QualityOf`; a
quality not known stays in), so the order, the best drop, the row's hover
and the rank-up order follow (it moves `outsideVersion`). `Value:ForMob` is
untouched, so tooltips and the loot table still count every drop. Tested in
`tools/test_rankingsuncommon.lua`.

Exclude Rarity (a player asked, the owner said build it 2026-11-18, from a
mockup): the tick box became a drop-down, "Exclude Rarity:" on the tab (in
`RankingsUI.ticks`, `RankingsUI.exclude`) and in Settings
(`controls.rankingsExclude`), with "Nothing" (the default, every drop),
"Epic and Above", "Rare and Above" and "Uncommon and Above" (the old box
ticked), each in its rarity's colour. Saved as `rankingsExclude` ("none",
"epic", "rare", "uncommon"; account wide, never rename it).
`Rankings.Exclude()` reads it, else an old save's `rankingsSkipUncommon =
true` as "uncommon"; `Rankings:SetExclude` keeps `rankingsSkipUncommon` in
step and never deletes it. `Rankings.WithoutQuality(value, details, from)`
takes out drops of quality `from` and better (`EXCLUDE_FROM`).
`/farm rankings exclude none|epic|rare|uncommon`; the old `/farm rankings
uncommon [on|off]` still works.

A rarity the game hasn't sent yet (fixed 2026-11-24, the owner's report:
greens and blues stayed as Best Drop until the drop-down was changed once):
`Rankings.QualityOf` falls back to `Util.ItemQuality`, which asks the game,
and the Rankings `Util.OnRarity` watcher builds the board again (and moves
`outsideVersion`) when a choice is set, not only recolours. Tested in
`tools/test_rankingsuncommon.lua`.

## Rankings at vendor prices

A player asked, the owner said build it (2026-11-15): a tick box on the
Rankings tab that prices every drop at what a vendor pays. "Vendor prices
only" sits after "Skip Uncommon and better" (the three tick boxes now sit
on a row of their own under the chips, `RankingsUI.ticks`, so the window
never grows wider for them), with "Vendor Prices Only:" under "Skip
Uncommon Drops:" on the General page of Settings and `/farm rankings
vendor [on|off]`; off unless ticked, `rankingsVendorOnly`, account wide,
never rename it. `Rankings:Entry` reprices the drops
(`Rankings.WithVendorPrices`, `Rankings.VendorOf` through
`Value:VendorPrice`); a drop a vendor won't buy counts as 0, so the
order, the best drop, the row's hover, the price note ("vendor prices")
and the rank-up order follow (it moves `outsideVersion`). `Value:ForMob`
is untouched, so tooltips and the loot table still use the usual prices.
Tested in `tools/test_rankingsvendor.lua`.

## Your top 15 after an auction scan

The owner asked (2026-10-14): an alert after an auction scan when there is
a new top farm, based on your verified kills only, and the board shuffling
when other places change too. `Logic/TopFarm.lua` asks Tradeskills to say
when a scan finishes (`_G.BlackthornesTS.Prices:WatchScans(fn)`, in a
pcall; Tradeskills' `Prices:ScanFinished` calls it after a scan that wrote
prices); without that call it looks when the auction house closes.
`SETTLE` seconds later, never in a fight, `RankUp:Build(true, done)`
values the measured board again a few mobs a frame, keeping the old order
readable until the new one is done, and `TopFarm.Moves(old, new)` says
what moved. A different mob first, worth `LEAD` (10%) more a kill than the
old leader at the new prices and not called the top farm in `QUIET` (a
day; `topFarmTold[mob]`, account wide, never rename it), is NEW TOP FARM
with TOP on it and `Media/Sounds/top-farm.ogg` (`tools/make_sounds.py
top-farm.ogg`); any other change in the top 15 is a shuffle with the
rank-up chime. Either way `UI/RankUp.lua` draws it: every row slides from
its old place, every worth counts (`RankUpUI.counting`), climbers show
"+N". It waits, sound and all, until the auction house and the game's
own panels (`GetUIPanel`) are closed and no fight is on (`TopFarm:Busy`,
the owner 2026-10-14: the sound played behind the auction house); a scan
before then folds into the one held. Only mobs with `MIN_KILLS` kills of your own; guild data never
reaches it. "After an auction scan" on the Kill tally page (`topFarmAlert`,
on unless unticked, never rename it) with Try it, and `/farm topfarm
[on|off|test]`; the sound follows "Rank-up sound". Tested in
`tools/test_topfarm.lua`.

## The trash can when bags are full

The owner asked (2026-10-13) for a small can on the item worth the least
when the bags are full, in Butler and Farmer both. `UI/Trash.lua`: while a
bag window is open and the bags that take anything have no free slot
(`Trash.FREE`, 0), a gold can (`Media/Trash/TrashCan.tga`, drawn
by `tools/make_trash_art.py`, the same tool and art as Butler's; rerun it,
never edit the TGA) sits on the top right of the stack worth least by
`Value:UnitPrice` times the stack. A trade good counts as
`Trash.MATERIAL_LEAN` (1.5) times its worth, so close calls go to junk;
and two short stacks of one item that fit in one slot come first: the can
says "Stack these to make room" and a click joins them (`Trash:Merge`,
the owner 2026-10-16). Never a goal's item (`Goals:Find`), a
quest item, anything soulbound above grey, gear that could be worn (only
grey gear), a locked slot or an unpriced item. A red glow lies round that
slot too, pulsing slowly (the owner, 2026-10-19; `Trash:Glow`,
`Media/Trash/PickGlow.tga` from the same tool, `Trash.GLOW_REACH`), our own
frame with no mouse, shown and hidden with the can. Farmer never deletes: a
click picks the item up and says to drop it outside the bags, where the
game's own box asks first. Its own button on UIParent anchored to the
game's item button; the bag windows are only hooked. Hidden in combat, at
a vendor, while the cursor holds something, and while Butler is loaded
(`_G.BlackthornesButler.Trash`): only Butler's can shows then, so keep
that name in Butler, or change `Trash.ButlerHasIt` here. Bags read only
while open and nearly full, `Trash.BUDGET` slots a frame. "Trash can when
full" on the Loot page (`trashCan`, on unless unticked, never rename it)
and `/farm trash`. Tested in `tools/test_trash.lua`.

## Bags full notice

The owner asked (2026-10-15) for a notice on screen when the bags are
full. `UI/BagsFull.lua` shows "Your bags are full." near the top of the
screen once each time the bags that take anything (`Trash.Space`) go from
room to none, then fades; it comes back only after a slot frees. The bags
as they are at login are only noted; a fill in a fight waits for
`PLAYER_REGEN_ENABLED` (nothing if a slot freed); a fill at a vendor, the
bank, a mailbox, the auction house or a trade shows nothing. Its own frame
on UIParent, no mouse, no sound, independent of Butler. "Bags full
notice" on the Loot page (`bagsFullNotice`, on unless unticked, never
rename it) with Try it, and `/farm bagsfull [on|off|test]`. Tested in
`tools/test_bagsfull.lua`.

## The loot feed

A player asked (2026-10-19, the owner said build it from a mockup he
approved word for word): a small feed of what you loot, off unless ticked.
`UI/LootFeed.lua`: a dark glass row a thing (icon, name in its rarity
colour, "x3"), newest on top with a gold edge; the same thing again adds
to its count, moves to the top and holds again; rows fade after Show For
(`lootFeedHold`, 2 to 10 seconds, nil for `HOLD` 5; the owner, the same day:
3 went too fast; a 3 the first build saved is read as 5 until
`lootFeedHoldPicked` says one was picked); nothing fades while the mouse is
over it (`IsMouseOver`, the feed still takes no mouse); at most `MAX_ROWS` (6). A warm glass
foot under a gold rule says "Coin: X" and, with Show Worth on
(`lootFeedWorth`), "Loot worth: X" (`Value:WorthOf` for each row's count,
greys at vendor). It reads each loot window once through `ns.OnLootWindow`
(ahead of fast-loot addons) and shows a slot when `LOOT_SLOT_CLEARED` says
it was taken (a client without the event shows the window as read);
locked slots, hidden items and secret values never go in. Its own frame on
UIParent that never takes a click, except in Move, which shows a sample
row, the gold edge and the house size grip (`lootFeedScale`); its top left
is kept in `lootFeedX`/`lootFeedY` (nil for the first place). Transparent
is `lootFeedSeeThrough` (`UI/SeeThrough.lua`'s "lootfeed", Some unless
picked). All account wide; never rename them. Settings > Loot > LOOT FEED
("Loot Feed:", "Show For:", "Show Worth:", "Feed Place:" Move and Reset),
"Loot Feed:" under TRANSPARENT, and `/farm lootfeed on|off|move|reset`.
Its rows hear only the mouse moving (`SetMouseMotionEnabled` on,
`SetMouseClickEnabled` off), so hovering one shows the item's own tooltip
from the loot link kept on the row (`LootFeed.ShowTip`, `HideTip`; a
player's idea, 2026-11-15), while clicks still go through to the world.
Tested in `tools/test_lootfeed.lua`.

## Clams and sacks worth what's inside

The owner asked (2026-10-15) for what comes out of a clam, sack or lockbox
a mob drops to count toward the mob. `Logic/Containers.lua` keeps each
opening by the item's name (`containers.opened`, account wide, never rename
it); not by mob, since clams stack and give the same whoever dropped them.
`Value:Contents(name)` is one opening's average worth once `MIN_OPENS` (10; 20 until the owner picked 10, 2026-10-15)
are behind it (hidden items left out), and `Value:WorthOf(name, id)` takes
it over `UnitPrice` when it pays more, so `FromTally`, `FromDatabase`
(Rankings, the tooltip, rank-up) and the loot table's per kill follow; the
loot table's item tooltip lists what it opens to
(`LootTableUI:ContentsLines`). The session haul follows it too (the
owner, 2026-10-15: `Value:Session`, the Loot tab, a mob's loot worth and
the panel's slot tooltip use `WorthOf`); opened loot never joins
`Tracker.sessionLoot`, so nothing counts twice. Stats still prices the
clam when looted. An opening is caught by the item the game locks while
its window is open (`Containers:OnItemLock`, `ITEM_LOCK_CHANGED`, with
nothing on the cursor; a slot freed before any window opened was only
moved), else by the loot window's `Item-` source guid matched to a bag slot
(`Containers:FromSource`, `C_Item.GetItemGUID`). The game's bag-use call
(`C_Container.UseContainerItem`) is never hooked: every bag click runs
through it, and a hook there gets the addon named when the game blocks an
item used from the bags (taken out 2026-12-12; `tools/test_baguse_notaint.lua`
fails if any file hooks or writes it). A disenchant opens a window that names the broken item
too, so it is told apart (2026-10-17, the owner saw greens counted as
opened): gear (`Containers.IsGear`, `WorldDrops.IsGear`) is never a
container, and a window just after the player's own Disenchant
(`Containers.IsBreakSpell`, `BREAK_SECONDS`) is the spell's
(`Containers:IsBreaking`). That window is still kept off the targeted
corpse (`Claims`) and nothing is counted. Gear counted before is left in
the save and skipped by every reader (`Containers:Entry`, `Holding`).
Tested in `tools/test_containerworth.lua` and
`tools/test_containers.lua`.

Fished trunks and crates count the same way (a player's report, the
owner asked 2026-12-02: trunks from schools are most of fishing gold). A
window that names a bag item as its source and no game object or creature
is never a catch (`Fishing.FromBagItem`, asked by `Fishing:IsCatch`), even
where the client still calls it fishing loot, so it is an opening and not a
second cast. Once 10 are opened, `Fishing:WorthPerCast` (the Grind tab's
Fish view and the panel's Worth per cast) and the Fishing Panel's gold use
`WorthOf`, as session gold already did. The contents still never join the
loot list as their own items. Tested in `tools/test_fishedtrunks.lua`.

Each counted opening shows a small note near the top of the screen
(`UI/OpenNote.lua`, the owner asked 2026-10-15): "3 of 10 opened", then
what one is worth; "Clams and sacks" on the Loot page (`openNote`, on
unless unticked, never rename it) and `/farm opennote`. Tested in
`tools/test_opennote.lua`.

## The Open button

The owner asked (2026-10-15) for one click to open clams, sacks and
lockboxes, in Farmer. `UI/OpenButton.lua`: a secure icon button
(`BlackthornesFarmerOpen`, the next item's icon, how many in its corner,
"Open" on hover) on the Kills & Loot panel's title bar, left of its X.
Each click aims a `/use bag slot` macro at the next slot with `hasLoot`,
read again first, and empties it after. Left shut: a goal's item (Farmer's
own `Butler:Advise`), what Tradeskills' queue needs (its `Butler:Advise`
`need` or `mailCount`), what Butler keeps (`_G.BlackthornesButler.Verdicts:Choice`
keep, bank or mail, `Quests:Reason`), quest items and a lockbox whose
tooltip says `LOCKED`; each sister read in a pcall, none required. In a
fight it hides and goes back to UIParent, so the panel can still move;
hidden at a vendor, bank, mailbox, auction house or trade. "Open Automatically" (once "Open after
loot" (`autoOpen`, off unless ticked) opens the next one each
`LOOT_CLOSED`, out of combat, with a free slot, until the game refuses
the call (no Test button since the owner, 2026-10-23: the first opening
is the check, `OpenButton:Learned`, kept in `openTest` with `quiet`;
`/farm openbutton test` still runs it by hand); one the game refuses (its "internal loot error", with no loot window) is tried again, and left for the session only after `OpenButton.STRIKES` (3) tries in a row stay shut (`OpenButton.tried`, counted; a click on the button or one that opens starts it again). It waits for the bags to take the last loot (`BAG_UPDATE_DELAYED`, at most `BAG_WAIT`) before the next, since using one sooner gives the game's internal bag error, and with the game's Auto Loot on it loots a window it opened itself (`TakeLoot`, `LootSlot` a frame after Farmer reads it), which the game does not when an addon opens it. A try is judged only once the bags show it (`Settle` in `BagsTook`), and when the next clam's slot is still locked from the last opening it looks again (`RETRIES`, `lockedLoot`) rather than stop.
Automatically also opens one already in the bags with no loot window to wait for (2026-12-06: it used to wait for the next loot window, so picking it with clams in the bags did nothing): `KickIfWaiting` runs as it is picked, after each settled bag change, as a fight ends and as a vendor, bank or mailbox closes; `Kick` sends one try at a time and waits while a loot window is open, the bags are taking loot or the last try is not judged yet. Picking Automatically clears a `blocked` check so the next opening checks again, and keeps the button. `openButton` (on unless
unticked), `autoOpen` and `openTest` are account wide; never rename them.
Loot page; `/farm openbutton [on|off|test|auto on|off]`. Tested in
`tools/test_openbutton.lua`.

## The see-through panel

The owner said build it (2026-10-16, from a mockup in
`previews/kills-loot-transparent/` in the project files): the Kills & Loot
panel's dark glass thins out so the world shows through, every word gets
a black shadow (`SeeThrough.ShadeAll`) so it reads over a busy scene, and
the glass comes back while the mouse is on the panel (a watcher looks
every `SEE_THROUGH_LOOK` seconds, only while ticked and shown). Only the
panel's own fills are faded (`TrackerUI:AddGlass`, texture SetAlpha,
which the colours each redraw sets are multiplied by); the open card's
gold keeps at least `LIVE_GLASS_FLOOR`; gold edges, icons, bars and glows
stay; the cut-edge fades are left out while it is on. Saved as
`trackerSeeThrough` (off unless ticked) and `trackerSeeThroughLevel`
(Some, More, Most: `SEE_THROUGH_LEVELS`, 2 by default), account wide,
never rename either; `/farm tracker transparent [on|off|some|more|most]`. Tested in
`tools/test_seethrough.lua`.

The other panels that stay on screen have it too (the owner asked the same
day): the goals panel, Where to farm,
the rank-up board, the run recap and the XP bar (the whole bar since
2026-10-17, the well alone hardly showed: its gold keeps at least
`XPBarUI.GOLD_FLOOR` and its rim `RIM_FLOOR`). `UI/SeeThrough.lua`
does it the same way for each (`SeeThrough:AddGlass(id, texture, floor)`,
`:Grew(id, row)` for rows made later, `:Attach(id, frame)`, `:Set`), and a
word's own shadow comes back when it is turned off. One stepper each, Off,
Some, More or Most, saved 0 to 3, off by default, account wide, never
rename them: `goalsSeeThrough`, `goalSpotsSeeThrough`, `rankUpSeeThrough`,
`recapSeeThrough` and `xpBarSeeThrough`; `/farm transparent
goals|places|rankup|recap|xpbar [off|some|more|most]`. The main window
and the loot table are left out, since the mouse is on them while they are
used. The Kills & Loot panel keeps its own code above. Tested in
`tools/test_seethroughpanels.lua`.

All six sit in one TRANSPARENT section on the UI page of Settings (the
owner, 2026-10-17), a row a panel named for it ("Kills & Loot:",
"Goals:", "Where to Farm:", "Top 15:", "Run Recap:", "XP Bar:"), each a
stepper Off, Some, More or Most; Kills & Loot's sets both its keys, and
Off keeps its level. Players read "Transparent" (the owner, 2026-10-16):
the commands are `/farm transparent ...` and `/farm tracker transparent ...`.
`seethrough` still works as the old word and is left out of the help
list; the code, the module and the saved keys keep their see-through
names. Never announce the wording change.

Brighter words, thin outline (the owner picked it, 2026-12-04): while a
panel is see-through and the mouse is off it (or always, under Borderless), every word gets the font's OUTLINE flag and the greys (`muted`,
`dim`) turn `mutedSeeThrough` (#EFE6CF). `Theme.WordsOverWorld(frame, on)`
in `UI/Theme.lua` does it and keeps each word's own flags and color; it
wraps that word's `SetTextColor` and `SetFont` once, so a redraw while
see-through keeps the look and still updates what comes back. Words that
already have OUTLINE or THICKOUTLINE are left alone. SeeThrough's `Fade`
and `Apply` and TrackerUI's `FadeGlass` and `ApplySeeThrough` call it;
the shadow keeps its old rule. The step box (`UI/TravelCard.lua`) colors
its grey lines parchment as it makes them. Tested in
`tools/test_seethroughwords.lua` and `tools/test_stepbox.lua`.

Dark words on bright marks (2026-12-05): the Your Top 15 pop-up's dark
numbers on the gold, silver and bronze medals looked smudged under the
outline and shadow until the mouse came on. `Theme.KeepOwnLook(label,
keep)` marks a word that keeps its own font, color and shadow while
see-through; RankUp's `DrawRow` sets it for a number on a medal and clears
it off one. SeeThrough's shadow skips a marked word (`Theme.HasOwnLook`).
Use it for any dark word on a bright fill.
The Loot tab of Kills & Loot had the same smudge (2026-12-05). Every
ranked list (Your Top 15, the Loot tab, the Rankings tab) now draws its
numbers through `Theme.MedalNumber(label, onMedal)`: on a medal it is dark
ink that keeps its own look; off one it takes the see-through look and the
caller sets its color. A new ranked list uses it too.

## Kill heat map (a test feature)

The owner asked (2026-10-17, from a mockup in `previews/mob-heatmap/` in the
project files) for a heat map of where you kill, on the world map and the
minimap, and said he may or may not keep it. `Logic/Heat.lua` keeps
`killHeat[mapID][mob][cell] = count` on a 100 by 100 grid (a mob keeps at
most `MAX_CELLS` cells, a map `MAX_MOBS` mobs), only while a switch is on,
from `Tracker:Record`'s new kill (`Harvest:PlayerMapPosition`; a spot the
client will not give adds nothing). Older kills have no spot. Own kills
only; guild and shipped data never reach it. `UI/Heat.lua` draws soft dots
(`Media/Frame/HeatDot.tga`, `tools/make_heat_art.py`) blue to red, a slice
a frame, redone only when the cells, map, mob or strength change. The world
map is never drawn in combat and sits over the map's art and under the
gathered-node markers (`HeatUI.WORLD_ABOVE` 2 levels over the canvas,
`MapMarkers.WORLD_ABOVE` 3, Grind pins 4; at the canvas's own level it was
drawn under the art and never showed, 2026-10-18). On a zone map the
parts you have explored are pins over the art, so all three count up from
`MapMarkers.BaseLevel` (those pins' level, else the level the map keeps
for them, else the canvas; the glow showed on Kalimdor, not Ashenvale,
2026-10-18); the minimap is fainter
(`MINIMAP_ABOVE`, 1 for the glow, 2 for the markers). Hidden mobs are left out. Saved, never renamed:
`killHeat`, `heatWorld`, `heatMinimap` (both off unless ticked), `heatLevel`
(Some, More, Most) and `heatMob`. KILL HEAT on the Map & goals page and
`/farm heat [on|off|map|minimap|strength|mob <name>|all|clear confirm]`;
`clear confirm` is typed only. A kill is kept under the map the game
names where you stood, which can be a smaller map, the continent or a
map beside the one shown (it glowed on Kalimdor, not Ashenvale,
2026-10-18), so `Heat:Cells` reads every map kept, moved over by where
both maps' corners lie in the world (`C_Map.GetWorldPosFromMapPos`, one
continent only), else `C_Map.GetMapRectOnMap` (`Heat.MapRect`,
`Heat.Carry`; the minimap reads the same; `BestMap` still counts each
map's own kills). `/farm heat check`
(`ns.KeepCheck`, typed only) prints where you stand, the map shown, each
map kills are kept on and the world layer. Tested in `tools/test_heat.lua`.


Show on Map (the owner, 2026-10-18, from a mockup; he approved the words):
while the heat map is on the world map, search rows get a **Map** button,
mob rows in a slot of their own (`UI.MapsMob`, the `map` column, no room
taken otherwise) and the item heading left of Goal (`UI.MapTarget`). It
aims the glow at that mob (`heatMob`) or item (`Heat:SetItem`, kept for the
session only: the mobs your own `Harvest.records` say drop it, each
weighted by its rate, `Heat:ItemMobs`) and opens the world map where it is
brightest (`Heat:BestMap`, `OpenWorldMap`, never in a fight). The same row
again, or **Stop Tracking** on the map's card (`HeatUI:UpdateCard`, our own
frame on the map in the house frame, the owner's pick of 2026-10-18: a
Kill Heat plate, the item's icon and its name in rarity colour under
SHOWING, an item's mobs in dark glass rows with "N% a kill" on the right,
the colour key and a solid gold button; `HeatUI.CardText` gives `{ name,
item, id, rows }`), stops tracking. Dim with "Kill a few first and it will
show here." until a spot is kept (`Heat:HasSpots`, `ItemHasSpots`), and
the card says the same (`HeatUI.HasGlow`): kills from before the heat map
was on have no spot. The card can be dragged and stays where it was left,
inside the map, plate and corners too (`heatCardX`, `heatCardY`, never
rename them; `HeatUI:PlaceCard`, `KeepCardPlace`). The loot table has the same **Map**
button at the top right, beside its numbers, for its mob by name
(`LootTableUI:MapName`, `DressMap`; the owner asked 2026-10-18), shown only
while the heat map is on the world map.
The maps glow only while a mob or item is tracked (the owner, 2026-10-18;
`HeatUI.Tracking`): with nothing picked, neither map draws. The glow's
outer edge has a gold line over a dark one (the owner asked the same day,
so where you have killed reads at a glance): `HeatUI.Outline` grows the
cells by one all round and traces their edge by marching squares, laid on
the world map a slice a frame after the dots and on the minimap through
`MinimapOffset` (`MAX_WORLD_EDGES`, `MAX_MINIMAP_EDGES`).

The card on the world map starts smaller and can be sized (the owner,
2026-11-18: too big on the small map, no way to resize it; he tapped Build
it on a mockup). It starts at `HeatUI.CARD_SIZE` (70%) and wears the house
size grip beside its bottom right corner (`Widgets.CreateSizeGrip`, 50% to
150%, right-click back to 70% through the grip's new `default` option),
saved as `heatCardScale` (never rename it). `PlaceCard` and `CardRoom`
turn the saved spot (in the map's lengths) into the card's own by the ratio
of the two effective scales, so it stays inside the map at any size. Window
Spots' Set Default runs `HeatUI:ResetCard` (signed up as `farmer.heatcard`):
spot and size go back. Tested in `tools/test_heat.lua`.

### Painted Wash (2026-12-15)

The owner picked a new look from a mockup (Painted Wash) and tapped Build
it; an art panel (one Fable, one Opus reviewer) passed the build against
the mockup before merge. It replaces the soft dots and the marching-squares
outline above (`HeatUI.Outline` is gone; `Heat.Colour` in Logic/Heat.lua is
no longer drawn; the Zone Board still uses `HeatDot.tga`). Only the drawing
changed: `killHeat`, the grid and every saved key are the same.

`HeatUI.Shape(list, highest, cw, ch)` turns the kill cells into a gold wash
that hugs them, never grown by a cell: three steps (`HeatUI.STEPS`, by
`MORE_FROM` of the busiest; a lone spot takes the middle step) with a dark
layer under each (`DARK_SHARE`), drawn so each step's total is one colour
(`HeatUI.StepColours`). Outer corners round by `ROUND` of a cell (less where
a side is short, `Rounding`), inside corners sweep round (`SWEEP`), a set of
one cell is a round-cornered oval (`LONE`). Corner pieces are
`HeatCorner.tga`, sweeps `HeatFillet.tga`, and where the middle step fades
into the faint one (`SOFT`) the joins are `HeatSoft.tga` and gradient
strips (`tools/make_heat_art.py`). The deepest step and its pale edge sit
`INSET` of a cell in. `HeatUI.Edges` traces each step's edge as merged
straight runs and quarter arcs; `HeatUI.STROKES` lays the dark halo, the
pooled gold band, the 1 px edge and the pale busiest edge as Lines, in 4K
screen pixels, placed again when the zoom changes the scale by `RESCALE`
(`HeatUI.PixelUnits`), and `HeatUI.Lines` drops the faint ones first when a
map has more than the cap. The minimap draws the same, fainter
(`MINIMAP_SHARE`), cut to its round or square rim (`ClipToMinimap`). The
card's colour key is three gold parts at `KEY_ALPHAS`, the last with the
pale edge. Tested in `tools/test_heat.lua`.

## Kills on the mob tooltip

The owner asked (2026-10-13) for a mob's tooltip to say how many you have
killed. `UI/KillTooltip.lua` adds one line, through the same hooks as the
material line (`TooltipDataProcessor` for units, `OnTooltipSetUnit` too):
below `Tracker.MIN_KILLS` "Kills: 7/20" in red, from 0/20 on a mob never
killed; from 20 "Kills: 134, worth 1s 20c each" from `Value:ForMob` (the
count alone when nothing it drops has a price). It reads
`tracker.mobs[name].kills` only, never `Tracker:GetMob`, so a hover makes no
tally. A mob you cannot attack, players, pets and critters get nothing until
killed; a hidden mob gets nothing. Inside a dungeon the name falls back to
the guid's mob ID (`Harvest.KnownNpcName`, else "Creature #ID"), as the
harvest keys it. "Kill count" under Tooltips on the Map & goals page
(`killTooltip`, on unless unticked, never rename it) and `/farm killcount`.
Under it, "Best drops" (the owner asked 2026-10-14): the three drops that
add most to a kill, chance times price, straight from `Value:ForMob`'s
sorted `priced` list (each entry carries `chance`), kept with the worth in
`KillTooltip:Read`, so a hover adds no work; only from the player's own
rates, never the database's (below). A drop under half a copper a kill is left out. "Best drops" on the
Map & goals page (`killTooltipDrops`, on unless unticked, never rename it)
and `/farm killcount drops [on|off]`.
Tested in `tools/test_killtooltip.lua`.

## Off, Shift or Always on tooltip lines

The owner said yes (2026-10-18): each tooltip line Farmer adds can be Off,
Shift (only while Shift is held) or Always. The four TOOLTIPS rows on the
Map & goals page are steppers (`TooltipShiftStepper` in `UI/Settings.lua`):
"Where to Farm:" (`whereToFarm`, `itemTooltip`), "Craft or Sell:"
(`craftOrSell`, `itemTooltipCraft`), "Kill Count:" (`killCount`,
`killTooltip`; its marks and the greens line go with it) and "Best Drops:"
(`bestDrops`, `killTooltipDrops`). Whether a line is on stays in its own
key, so nobody's settings moved: on reads as Always, off as Off. Shift is
kept account wide in `tooltipShift[key] = true` (never rename it; only a
true is ever written). `UI/TooltipShift.lua` is the same file in all five
addons (a fix to it belongs in all five): `Shows(key)` is asked each time
the tooltip is built, after the kept lines (`ItemTooltip`'s and
`KillTooltip`'s caches never hold the Shift answer), `Held(tooltip)` adds
"Hold Shift for more." once per tooltip across the addons, and one shared
frame redraws GameTooltip when Shift goes down or up, only while a line is
on Shift. The slash commands still turn lines on and off as before. Tested
in `tools/test_tooltipshift.lua`.

## Rates are the player's to find

The owner (2026-10-15): learning what a mob drops is most of the fun, so
before a mob has `Tracker.MIN_KILLS` of the player's own kills, no drop
rate for it shows on its tooltip ("Best drops") or its loot table: not the
shipped data's, the guild's or Classic's. Always on, no setting, never
announced (no CHANGELOG, NEWS or What's New line). The player's own
records are never touched; at 20 kills their own rates show. The search
(where an item drops), Rankings' estimates, worth per kill "(est.)" and
the other addons still read the shipped data. From 20 kills the loot
table's rates also take the guild's corpses in (see "Sharing with the
guild"), silently. Tested in
`tools/test_killtooltip.lua` and `tools/test_guildshare.lua`.

## World drops

The owner asked (2026-10-13) how often green, blue, purple and orange gear
drops and whether it changes with the mob's level, then for it in four
places. `Logic/WorldDrops.lua` counts it from the harvest only: gear is the
client's item class 2 or 4 (`IsGear`, `GetItemInfoInstant`), quality the
loot link's colour in `tracker.looks` else the client's, mobs grouped five
levels a band (`Band`), a record in a dungeon, raid or city left out
(`Inside`, `Spots.INSIDE`). A band says nothing under `MIN_KILLS` (200).
The import writes the counts after the creature types
(`if DB.WorldDrops then DB:WorldDrops(...) end`, `ExportBlock`;
`tools/harvest_import.py` passes the save's `tracker` for the colours), and
a band uses whichever has more kills, the player's own or those, never the
two added. How the sums are kept is under "World drops on a kill
(2026-12-29)".

It shows as "World drops, level N" and "You've had here" under the open
mob in the kills panel (`WorldDrops:CardLines`), a WORLD DROPS chip and
rows on Rankings (`RankingsUI:WorldRows`; under ALL only once there are
kills; the chip's own view, `WorldViewRows`, has four quality tiles, a
band a row with kills, greens, a bar, a percent and 1 in, BEST and YOUR
LEVEL tags and its own sorting, `rankingsWorldSort`, never rename it), "Greens: 1 in N kills" on the mob tooltip (`KillTooltip:GreensLine`)
and a search for "greens" or "world drops" (`WorldDrops.IsQuery`,
`SearchItem`: a result with no Goal button or hide choice). "World drops"
on the Loot page (`worldDrops`, account wide, on unless unticked, never
rename it) and `/farm worlddrops [on|off]`. Tested in
`tools/test_worlddrops.lua`.

## Sparkles on the node you face

The owner asked (2026-10-13) for gatherable nodes to sparkle in the world.
The client tells addons nothing about the nodes around you, so only the one
the interact key would pick ("softinteract", in front of you and close)
can sparkle. `UI/NodeSparkle.lua` anchors gold sparkles (its own frame,
never parented, the star `Media/Frame/Sparkle.tga` from
`tools/make_sparkle_art.py` over a soft glow, twinkling by an animation
group) to the game's nameplate for that object
(`C_NamePlate.GetNamePlateForUnit("softinteract")`). The nameplate only
exists with `SoftTargetInteract` at 3 and `SoftTargetNameplateInteract` on,
and `SoftTargetInteractRange` 15 (30 at first, then 100; about 15 is all Forever allows, the owner saw in game, so a save left at 100 is brought down) and `SoftTargetInteractArc` 2 (all round)
let it pick a node farther off (2026-10-13). The probe found no nameplate
for a node with those alone (Peacebloom, 2026-10-13), so the game's own
icon over the object is turned on too (`SoftTargetIconGameObject`,
`SoftTargetIconInteract`; the owner picked it), and the sparkles gather
round that icon (`NodeSparkle.Icon`, the plate's `UnitFrame.SoftTargetFrame`,
read only) when the plate lets us read it. So while "Sparkle on nodes" (`nodeSparkle`, on unless unticked, Map & goals
page, `/farm sparkle`) is ticked Farmer raises them out of combat, keeping
the old values in `nodeSparkleCVars` (never rename either) and putting them
back when unticked. A setting the player turns back after Farmer set it
(the game's Interact Key unticked, a player's report, 2026-11-05) is
theirs: the next `ApplySettings` (every loading screen) notes it in
`nodeSparkleCVarsLeft` (never rename it) and never sets it again, and with
the interact key off the nameplate setting goes back too; only ticking the
sparkles box again clears it. `SoftTargetNameplateInteract` (`moves`) is
never judged, since Farmer turns it down itself. When that plate was already on
before Farmer came to it (2026-11-05, a player's NPCs kept a bar with
friendly NPC nameplates off), its value is kept to put back too, and
while the player shows no friendly NPC nameplates
(`nameplateShowFriendlyNPCs`) `FitPlateToTarget` takes it off NPCs. A node is a herb or vein the data knows, the client's
herb name, or a node the player gathered; a hidden source gets nothing.
`/farm sparkle check` (`ns.KeepCheck`) reports what the client gives.
Seen in game 2026-10-13 round the icon. Since then (the owner asked the
same day): the sparkles sit `NodeSparkle.DROP` below the icon, on the
node, scaled by the plate's size (`NodeSparkle:Drop`); fishing schools
(`Fishing.IsSchool`), chests (`CHEST_PATTERNS`), the player's bobber
(`BOBBERS`; a cast lands past the 15 yards the interact target reaches, so while the Fishing channel runs `NodeSparkle:RaiseReach` sets `SoftTargetInteractRange` to `FISHING_RANGE` and `LowerReach` puts it back when it ends, keeping the old value in `nodeSparkleFishingRange`, never rename it, put back at login if the game closed mid-cast) and objects an unfinished quest objective names
(`NodeSparkle:QuestText`, read again after `QUEST_LOG_UPDATE`, or
`C_QuestLog.UnitIsRelatedToActiveQuest`; a pickup named apart from its
objective, such as Raw Windstone for Windstone Cluster, by an objective
on its tooltip, `NodeSparkle:QuestInTooltip`, or by what it gave when
looted before, `QuestByLoot`) count too (`NodeSparkle:Kind`);
and the look can be a beacon instead, a beam of light rising off the spot
(`Media/Frame/Beacon.tga`, same tool; "Sparkle look" in Settings,
`nodeSparkleStyle` "sparkles" or "beacon", the beacon by default (the owner,
the same day), account wide, never rename it, nor `nodeSparkleStylePicked`,
which turns the first default's "sparkles" into the beacon until picked;
`/farm sparkle beacon|sparkles`). The row is "Sparkles in the world".
Without a controller (`C_GamePad.IsEnabled`, else `GamePadEnable`) the
game's icon is kept out of sight (the owner, the same day), only while
Farmer is the one that turned its CVars on: `NodeSparkle:VeilIcon` sets its
alpha to 0 from Farmer's own table (never Hide), never in a fight, and puts
it back when a controller comes on or the box is unticked. "Game's
interact icon" (`nodeSparkleHideIcon`, on unless unticked, never rename
it) and `/farm sparkle icon [show|hide]`.
The plates are Farmer's doing too: with them on, the game draws a name,
bars and a level over every NPC and object the interact key picks (the
owner saw them on a vendor, 2026-10-13). While Farmer turned those CVars on
(`NodeSparkle:OwnsPlates`), the plate's pieces other than the icon
(`NodeSparkle.PlatePieces`) are see-through the same way, whatever the icon
setting, unless the player would see that plate anyway (a creature they
could attack, or friendly nameplates on: `PlateShownAnyway`). A creature's
plate keeps its name (`NodeSparkle.IsPlateName`): the game takes the name
off a creature's head while it has a plate, so veiling it left NPCs
nameless up close (2026-10-14). That name is white and cut short, though,
so while the interact key picks a creature `NodeSparkle:FitPlateToTarget`
puts `SoftTargetNameplateInteract` back to the player's own value (kept in
`nodeSparkleCVars`), and an object or nothing turns it on again; never in a
fight. Looked at
again `VEIL_AGAIN` after each event, since the game sets a plate up after
telling us.
Colours (the owner said build it, 2026-10-24, from a mockup): herbs and
ore take the player's skill colour against the node's least `requires`
in the data (`NodeSparkle:NodeNeeds`, `SkillColor`: orange under
`ORANGE_TO` (25) over, yellow under `YELLOW_TO` (50), then green, never
grey; grey when the skill is short or missing, and it still sparkles),
quest objects blue, chests, schools and the bobber white, gold when no
skill is read or "Sparkle Colors:" is unticked (`nodeSparkleColors`, on
unless unticked, never rename it; `/farm sparkle colors [on|off]`). The
beacon and the sparkles are tinted the same (`NodeSparkle:Tint`). "Skinnable
Corpses:" (`nodeSparkleCorpses`, off unless ticked, never rename it;
`/farm sparkle corpses [on|off]`) sparkles a dead creature the interact
key picks while the player knows Skinning, whose tooltip says it can be
skinned (`UNIT_SKINNABLE_LEATHER`) or whose kind the player has skinned
before (`skinLog`), until `GrindGather.skinned` has it
(`NodeSparkle:SkinnableCorpse`, `Skinned`), in the Skinning colour for
its level (`Grinding.SkinSkill`); its plate stays on
(`FitPlateToTarget`). Both rows sit under Sparkles on the Map & goals
page.
"Bobber Beam:" under them (a player found the beam hid the bob, the owner
said add it, 2026-11-07): `nodeSparkleBobber`, on unless unticked, account
wide, never rename it; `/farm sparkle bobber [on|off]`. Unticked,
`NodeSparkle:Kind` gives the bobber nothing, so no beam or sparkles;
`IsBobber`, the reach and one key fishing are untouched.
Tested in `tools/test_nodesparkle.lua`.
Other languages (a player's report, 2026-11-07: German veins had no beam
while herbs did): veins were known only by the data's English names, herbs
also by the client's item names. When the name alone says nothing, a game
object's tooltip line under the name that holds the client's word for
Herbalism or Mining (`Gathering.ClientNames`, the Professions book by skill
line, `NodeSparkle.BOOK_LINES`) makes it a node, and the number on that
line sets the colour (`NodeSparkle:TooltipGathers`, kept a second a guid,
`tipSkill`, `tipNeed`). A hidden name still gets nothing. Skinnable
corpses already read the client's own `UNIT_SKINNABLE_LEATHER`.
"My Professions Only:" under Bobber Beam (the owner picked a box of its
own, 2026-11-07): `nodeSparkleMine`, off unless ticked, account wide,
never rename it; `/farm sparkle mine [on|off]`. Unticked, every herb, vein
and school lights up for any character, as before. Ticked, a herb needs
Herbalism, a vein Mining and a school Fishing (`NodeSparkle:NodeSkill`,
`ForMyProfessions`, skills from `MapMarkers.ReadKnown` kept
`KNOWN_EVERY` seconds); chests, quest objects and the bobber never wait,
and a character whose skills the client won't give sees everything. The
map markers' own box is untouched. Tested in `tools/test_germanveins.lua`.

Node Sound (players liked Classic Farmer's peon line, the owner said
build it, 2026-11-09): a sound when the interact key picks a node that
lights up (`NodeSparkle:SayFound`, from `Refresh` after `ShowSparkle`;
never the bobber, never in a fight, once a node, at most every
`VOICE_GAP` (20) seconds). Game files by ID, nothing shipped: Character
is your race's "Follow me!" (`FOLLOW_ME`, by `UnitRace` and `UnitSex`;
Skyborne and other races Classic lacks use Human), Peon is "Ready to
work!" (`PEON_READY`, 558137), Ping the map's ping (`PING_KIT`, 3175).
A file the game won't play (`willPlay` false) counts as not said.
"Node Sound:" under the Sparkles rows on the Map & goals page, Off,
Character, Peon or Ping (`nodeVoice`, off unless picked, account wide,
never rename it); `/farm sparkle sound [off|character|peon|ping|try]`.
Copied from Classic Farmer. Tested in `tools/test_nodesound.lua`. Not
yet heard in game.
Loot beacons (a player asked on Discord, the owner said build it from a
mockup, 2026-11-09): a beam over the body the interact key picks while it
still has loot, with settings of its own. `NodeSparkle:LootableCorpse`: a
dead `Creature-` guid, not hidden, `CanLootUnit` read in a pcall (a
secret answer tested in a pcall too), else not opened yet
(`Harvest.opened`, `Tracker.corpses`). It beats the skinnable sparkle;
once looted, the skinnable sparkle takes over, and the body is looked at
again `LOOT_AGAIN` after `LOOT_CLOSED` (looting does not move the soft
target). Its plate stays on (`FitPlateToTarget`). The CVars follow
`Active()` (sparkles or loot beacons on), so it works with sparkles off;
the fishing reach still follows the sparkles box. LOOT BEACONS on the
Loot page: "Loot Beacons:" (`lootBeacon`, off unless ticked), "Beacon
Color:" (`lootBeaconColor`, nil for gold; Gold, White, Green, Blue,
Purple, Red, `LOOT_COLORS`, the words in `LOOT_COLOR_WORDS` by client),
"Beacon Height:" and "Beacon Width:" (`lootBeaconHeight`,
`lootBeaconWidth`, 50 to 200 in steps of 25, nil for 100). All account
wide, never rename them. `/farm lootbeacon [on|off|color <name>|height
<n>|width <n>]`; `/farm sparkle check` has a loot beacon line. Tested in
`tools/test_lootbeacon.lua`.

Settings put back at logout (the owner's report, 2026-11-26): with Farmer
turned off for a test, the interact nameplate Farmer had turned on stayed
on, so friendly NPCs up close showed a name, a health bar and a level
instead of their title. Now `NodeSparkle:RestoreForLogout` (PLAYER_LOGOUT,
not in a fight) puts every kept setting back as the player had it, after
noting any the player turned back this session in `nodeSparkleCVarsLeft`.
The box stays ticked and PLAYER_ENTERING_WORLD turns them on again. Tested
in `tools/test_nodesparkle.lua`.

Settings set again once the game loads its own (players' reports,
2026-11-28, 1.37.0): sparkles stayed off after login until the box was
ticked off and on. At login the game loads its own copy of its settings,
and that can come after PLAYER_ENTERING_WORLD (VARIABLES_LOADED). Since
logout now puts them back, that copy holds the player's own values, so it
undid what Farmer had just set; the next zone change or logout then took
the low value as the player's choice and noted it in
`nodeSparkleCVarsLeft`. Now `NodeSparkle:SettingsLoaded` runs
`ApplySettings(true)` on VARIABLES_LOADED and once `LOGIN_AGAIN` (5)
seconds after login; `true` means a low value is the game's copy, so it is
set again, not noted. Saves from 1.36.0 and 1.37.0 have their
`nodeSparkleCVarsLeft` cleared once (`NodeSparkle:ClearOldLeft`,
`nodeSparkleLeftCleared`, never rename it). Tested in
`tools/test_nodesparkle.lua`.

## The map gem

A player found the Grind tab's swords left on the world map all session,
and asked for one button to hide the map marks; the owner said build it
from a mockup (2026-11-10). Camps now show only while the Grind tab is
open, plus the camp the arrow follows (`GrindPins.TabOpen`, `Followed`,
`Shown`; `Draw`'s key carries both). `UI/MapToggle.lua` puts a small gold
gem (FoldGem art) at the top right of the world map, our own button, a
child of `WorldMapFrame`; nothing on the game's map is touched. A click
turns off every Farmer mark that is on (camps `grindPins`, gathered nodes
`markersWorld`, kill heat `heatWorld`) and keeps which in `mapMarksKept`
(`{ [key] = true }`); the next click puts back only those (with nothing
kept, camps and nodes). It only flips those keys through their own
setters, so Settings agrees. Right-click opens FARMER MAP MARKS (the
RowMenu) with a tick for each. Grey and unlit while all are off. "Map
Button:" on the Map & goals page (`mapButton`, on unless unticked) and
`/farm markers button on|off` hide the gem. Account wide; never rename
`mapButton` or `mapMarksKept`. Tested in `tools/test_maptoggle.lua` and
`tools/test_grinding.lua`.

## Gathered spots on the maps

The world map marker where you gathered shows the item you got there (the
owner said build it, 2026-10-24, from a mockup): `spot.item` is kept by
`Gathering:AddSpot` from the loot (`Gathering.TopItem`), and a spot saved
before then finds it by its node's name from your own records, else the
data (`MapMarkers:SpotItem`, `IconFor`; the plain herb, ore or fish icon
when nothing is known). The icon stays grey until `Respawn:BackAt` says the
node should be back, then shows in full colour at full strength; a once a
second look (`MapMarkers:WakeWorld`) recolours pins already placed and
places nothing again. Fishing schools you moused over before casting are
marked too (`kind = "fish"`, from `Fishing:OnLoot`), with the fish, "Fished"
on the hover, never a grow-back time and never coloured in. The minimap
keeps its hollow corners. Nothing new is saved beyond `item` on a spot.
Tested in `tools/test_markers.lua`.
Round and joined (the owner said build it, 2026-10-26, from a mockup, as
Retail's): an icon is cut round with a mask texture
(`MapMarkers.RoundIcon`, also for the Grind pins; `SetMask` only where the
client has no mask textures). World map pins of one kind closer than
`JOIN_PIXELS` on screen at the zoom shown draw as one with a count
(`MapMarkers.Group`, `GroupItems`, `GroupIcon`, `GroupNode`; drawing only,
the save is unchanged; a herb and an ore never join), in color once any of
its spots is back; its hover says how many spots and `Respawn:GroupLines`
(how many are back, when the next is). A pin is `farmerMarker`, and
`Respawn:OnTooltipShown` adds no second grow-back line to its card. Tested
in `tools/test_mapicons.lua`.
My Professions Only (a player asked on Discord, the owner said it is the
default, 2026-11-01: other characters' nodes are of no use): the world map
and minimap markers show only herb, ore and fish spots for the gathering
skills the character playing knows (`MapMarkers.MineOnly`, `ShownKinds`,
`ReadKnown` from `GetProfessions` by skill line, else the skill lines;
read again on `SKILL_LINES_CHANGED` or after `KNOWN_EVERY` seconds). When
the client won't say, every spot shows. Nothing saved changes. "My
Professions Only:" under the markers on the Map & goals page
(`markersMyProfessions`, on unless unticked, account wide, never rename
it) and `/farm markers mine [on|off]`. Tested in
`tools/test_myprofessions.lua`.

Over another addon's map layer (a #bug-reports post, 2026-11-17: ore on
the minimap but none on the world map while a map addon was on; never name
that addon anywhere). `MapMarkers.BaseLevel` also counts up from
`MapMarkers.CoverLevel(canvas)`: the top frame level of a shown frame at
least `COVER_SHARE` (0.9) of the canvas, or of its scroll frame, laid over
the whole map. The game's own pins (they carry `owningMap`) and our own
frames (`MapMarkers.Own`: marker pins, the heat and route layers, Grind
pins, TravelMap's layer) are left out, so game pins still draw over a spot
and a redraw never climbs over itself. Heat, Grind pins, Travel and Route
all count from `BaseLevel`, so they rise with it. Strata is not changed.
Tested in `tools/test_markers.lua`.

Marker Size (a player asked, the owner said build it, 2026-11-17, from a
mockup): "Marker Size:" on the Map page under GATHERED NODE MARKERS, with
Small, Normal and Large (`MapMarkers.SIZES`, scales 0.6, 1, 1.4), and
`/farm markers size small|normal|large`. It scales both the world map and
minimap pins (`MapMarkers.SizeScale()`; offsets are given in the pin's own
units), and world pins join at `JOIN_PIXELS` times the size. Saved account
wide as `markerSize` (never rename); Normal saves nothing, so nobody's maps
change until another size is picked. Tested in `tools/test_markers.lua` and
`tools/test_settings.lua`.

Veins whose cast was lost (the owner's report, 2026-12-21: iron just mined
had no marker). A vein takes several strikes. A second click whose cast
failed, or another spell sent before the loot, made Gathering forget the
strike that went through, so `Containers:OnLoot` counted the vein as
something opened: the node's gathers went up, but no spot, pace or grow-back
time was kept. `Gathering:IsGathering` now asks the window itself while one
is being read (`FromWindow`, once a window), when its source is an object
in the world and no creature. The interact key's object says what it is,
but only when its guid is the window's own source (`WindowNode`; a chest
opened beside a vein is no vein); a vein or herb by `NodeSparkle:NodeSkill`
is a gather. With no such object, or one it does not know that is no chest,
the strike that went through in the last 2 seconds says (`struck`). A
strike that lost only its name ("Mineral vein") takes the object's, or the
one its cast was sent on (`sentNames`). Old records are left as they are.
Tested in `tools/test_lostcast.lua`.

## Quest count over quest mobs

The owner picked it (2026-10-13, from a mockup of three light touches):
"3/8" in gold just right of the name over a mob an unfinished quest
objective still needs. `UI/QuestMobs.lua` reads the count from the mob's
tooltip lines (`C_TooltipInfo.GetUnit`), else from a quest log objective
that names it, when a nameplate appears and again for every plate 0.3 s
after quest log events. Its own frames on UIParent, anchored to the
plate's name, never parented; only where the game lets addons read the
plate (not in dungeons). "Quest count" on the Map & goals page
(`questMobCount`, on unless unticked, never rename it) and `/farm
questcount`. "Quest Count Position:" under it (a player's report, the
owner said build it 2026-11-11: it lay over the mob's level) picks Above,
Below, Left or Right of the name (`questMobCountSide`, "right" unless
picked, account wide, never rename it; `QuestMobs.SIDES`, `Side`,
`SetSide`, `Spot`; `/farm questcount above|below|left|right`). The frame
keeps one LEFT point, only ever replaced, never cleared, and is tied only
to the name (else the plate): the level and bars can be guarded in a
fight, so their edges are only read, in a pcall (`BelowRoom`, a set
`BELOW_ROOM` when they won't say). A side picked in a fight waits for
`PLAYER_REGEN_ENABLED`. The count is bright gold, a size up and outlined
(`QuestMobs.COLOR`, `SIZE_UP`), as the kill count is. In a group the tooltip lists what each
member's quest still wants after a line naming them (type 18, else a
group member's name); by default those show, and "Only My Quests:" under
it (a player asked, the owner said build it 2026-11-14;
`questMobCountMine`, off unless ticked, account wide, never rename it;
`/farm questcount mine [on|off]`) counts only the player's own (a quest
title line starts over as the player's). On the kill count's
side the two never share a spot: the kill count goes past the quest count
(`KillPlates:Place`, `QuestMoved`). Tested in `tools/test_questmobs.lua`
and `tools/test_killplates.lua`.
Look-alike names (a player's report, 2026-11-27): a quest log objective
counts only when it names the mob itself (`QuestMobs.NamesMob`: whole
words, no capital word joined on), so "Frenzied Plaguehound slain" never
speaks for a Plaguehound. A tooltip whose only counts are met means the
mob is done: the quest log is not read then.

## Kill count beside mobs' nameplates

A player asked, the owner said build it (2026-10-15): the tooltip's kill
count to the left of a mob's nameplate. `UI/KillPlates.lua` shows "7/20"
in bright gold, a size up and outlined (the owner, 2026-10-26: red got
lost on red ground), under `Tracker.MIN_KILLS`, then the whole count, and with "Worth
on nameplates" ticked what a kill is worth after it, only from your own
kills (`KillTooltip:Read`'s kept answer, never an estimate). The same
mobs as the tooltip (`KillTooltip:Attackable`, `MobName`, hidden ones
left out). Its own frames on UIParent anchored to the left of the plate's
name, never parented, as `UI/QuestMobs.lua` does on the right; only where
the game lets addons read the plate. A plate is read when it appears and
again when a mob of that name is killed (`KillPlates:Killed`, from
`Tracker:Record`), a setting changes or the hide list moves. "Kill count
on nameplates" (`killPlates`, on unless unticked) and "Worth on
nameplates" (`killPlatesWorth`, off unless ticked) on the Map & goals
page, account wide, never rename either; `/farm plates [on|off|worth
on|off]`. "Counter Position:" under it (a player asked, the owner said
yes 2026-10-18: it covered another nameplate addon's text) picks Above
(over the name), Below (under the cast bar, else the health bar), Left
or Right (past the quest count when one shows, `QuestMobs:LabelFor`):
`killPlatesSide`, "left" unless picked, account wide, never rename it.
"Hide Count After 20 Kills:" under it (a player asked, the owner said yes
2026-12-31; `killPlatesHideDone`, off to start, account wide, never rename
it) takes the count and its crown off a mob from `Tracker.MIN_KILLS` kills,
by the same count the plate shows: all the account's characters, all time.
Kill Worth stays when it is on, with no pop as it moves, and the quest count
and the tooltip are left alone.
"Move Count Left or Right:" and "Move Count Up or Down:" under Kill Count
(a player asked, the owner said yes 2027-01-02; `killPlatesX`,
`killPlatesY`, 0 to start, right and up above 0, account wide, never rename
either) move the count, its worth and its crown from the side picked, up to
`KillPlates.MOVE_MAX` each way, past the quest count too. In a fight a count
already placed waits for its end. The sliders are Farmer's own
(`Widgets.CreateSlider`), hand drawn like the scrollbar, in the switches'
look.
A kill that moves the count pops it, a grow and settle with a gold glow
(`KillPlates:Cheer`, the game's own animations, Window effects Full only);
nothing floats off it (the owner, 2026-10-26: no "+1").
In a fight the game can refuse to move a frame onto a plate without a
word: the count stands on one point, its middle (`KillPlates:Spot`),
never cleared, keeps its spot in a fight and when hidden, and a refused
spot is tried again when the fight ends (`KillPlates:FightOver`, on
PLAYER_REGEN_ENABLED), as the quest count does. Before this (a player's
report, 2026-11-30) plates that showed up mid-fight, most of all in a
group, kept their count hidden though the kills still counted.
Below also clears the spell's name and icon, which Forever draws on
their own line under the cast bar (`KillPlates.CastTextRoom`, read off
the plate, else `CAST_TEXT_ROOM` when the name is tied under the bar);
the quest count below reads them as the bottom too (a player's report,
2026-12-21).
Tested in `tools/test_killplates.lua`.
The crown the kills panel puts after a mob's name (`TrackerUI.MarkFor`,
through `KillTooltip.Crown`) follows the count on its plate and on the
tooltip's kill line too (the owner asked 2026-10-15); no setting of its
own, and like the other kill marks it is never announced.

## Damage numbers (taken out)

The owner had big damage numbers built (2026-10-19) and took them out
again (2026-10-20); never add
them back unasked. While ticked they had set the game's own numbers to 0,
so `Logic/GameNumbers.lua` puts back any value kept in
`damageNumbersCVars` at login, never in a fight. `damageNumbers`,
`damageNumbersSize`, `damageNumbersCombo` and `damageNumbersCVars` stay
in the save, unread; never rename them. Tested in
`tools/test_gamenumbers.lua`.

## The XP bar

The owner asked (2026-10-13) for an XP bar in the house style that does
more than show a number, picked the mockup (`previews/xp-bar/` in the
project files) with its small rewards, and said leveling goes to 60 at
release. `Logic/XP.lua` works it out; `UI/XPBar.lua` draws it.

- The cap is the client's (`GetMaxLevelForPlayerExpansion`, then
  `GetMaxPlayerLevel`, then `MAX_PLAYER_LEVEL`), else `XP.CAP` (60). Never
  hard-code Forever's beta cap of 30. The bar hides at the cap and while XP
  is turned off (`XP.Earning`). Levels past the one you are on are
  Classic's (`XP.TABLE`) scaled by this client's number for your level.
- What it reads: XP from `PLAYER_XP_UPDATE` (gains counted across a
  level-up), a kill's XP from the game's own chat format
  (`COMBATLOG_XPGAIN_FIRSTPERSON` through `XP.Pattern`, so a German line
  in another order reads too), quest XP from `QUEST_TURNED_IN`, and the
  quest log (`C_QuestLog`, `GetQuestLogRewardXP`) only after it moved
  (`XP.SETTLE`). Mob XP is kept for the session only.
- Saved per character by GUID in `xpProgress[guid]` (never rename it):
  played time and time on this level as last read, how long each level
  took (`levels[n]`), past sessions' XP and time (`paceXP`,
  `paceSeconds`, for "your usual pace") and the session at logout, picked
  up again within `XP.RESUME` (a /reload). The game is asked for played
  time (`RequestTimePlayed`, which prints in chat) only when nothing is
  kept for this level.
- The bar: played and level time, finished quests' XP and rested above;
  level, XP and percent on it, with this session, the quests and rested as
  their own bands; time to level and XP an hour below (gold "(up N%)" when
  `XP.AHEAD` faster than usual); a kill streak of 3 or more. The hover card
  says how to finish the level (hand in, kills of the last mob, quests
  under way, rested, the cap at your usual pace).
- Small rewards (Window effects Full only for motion): XP floats off the
  tip, a light runs along it for a quest, each tenth chimes
  (`Media/Sounds/xp-tick.ogg`, `tools/make_sounds.py`), a green glow while
  finished quests would level you, and the level-up cheer (`Cheer`: the
  time it took, fastest since, coins on every tenth level and the cap). The
  cheer looks through the bags a few slots a frame for gear Equipment
  calls an upgrade, inside a pcall, read only:
  `_G.BlackthornesEquipment.Compare:IsUpgrade(link)`.
- The game's XP bar is never hidden: "Game's XP bar" makes it see-through
  through `ns.Veil` (`UI/Veil.lua`, Equipment's file; a fix to it belongs
  in both) and puts it back; a fight makes it wait.
- Settings, Kill tally page, XP BAR: "XP bar" (`xpBar`, off unless ticked
  since 2026-10-15; the cheer waits for it too), "Level-up cheer"
  (`xpBarCheer`) with Try it, "Chime every tenth" (`xpBarChime`), on
  unless unticked; "Game's XP bar" (`xpBarHideGame`, off unless ticked);
  "Put it back". Place and size: `xpBarPoint`, `xpBarRelPoint`, `xpBarX`,
  `xpBarY`, `xpBarScale`. All account wide; never rename them. `/farm
  xpbar [on|off|cheer on|off|chime on|off|game show|hide|reset|try]`.
- Class spells to train: Farmer has no spell list, so the cheer asks
  Butler, else Equipment, `TRAIN_DELAY` seconds after the level, inside a
  pcall and read only: `_G.BlackthornesButler.ClassTraining:IsOn()` and
  `:Plan()` (`ready`, `cost`, `unknown`; their `Logic/ClassTraining.lua`,
  the same file in both, which learns prices the first time a class
  trainer is opened). "New spells at your trainer", with the cost only
  when every spell is priced. Neither loaded, or nothing to train, no row.
  If `Plan` changes there, change `XPBarUI.Training` here.

Tested in `tools/test_xpbar.lua`.

## The Stats tab

The owner asked (2026-10-13) for a tab that is only charts, and picked the
mockup (`previews/farmer-data-tab/` in the project files). `Logic/Stats.lua`
keeps the log as you play, account wide in `farmStats` (never rename it):
`days["YYYY-MM-DD"]` (copper by source: `drops`, `coin`, `gather`, `fish`,
`grey`; kills, farming seconds, kills by mob), `sessions` (one a login,
kept from the first loot) and `pace[mob]` (seconds a kill). Loot is priced
when looted (`Value:UnitPrice`, greys at vendor); an unpriced item waits in
`Stats.pending` and `Stats:Settle` prices it later. Only farming time
counts: a gap over `Stats.BREAK` is a break. Hidden items stay out, and
guild data never reaches it (it is fed only by `Tracker:Record`,
`AddHaul`, Fishing and Gathering). Days past `KEEP_DAYS` and sessions past
`KEEP_SESSIONS` are let go. `UI/Stats.lua` draws the tab (the window grows
to `StatsUI.WIDTH` by `StatsUI.HEIGHT` on it only): four numbers on top,
then gold an hour by session against your usual pace, where the gold came
from, best mobs at your kill speed (a click opens the loot table), luck
since login, ten weeks of days and how long each level took (the XP bar's
`xpProgress`). Drawn only while the tab shows, again `REDRAW` seconds after
something moved (`Stats.version`). A best gold an hour yet is cheered once
("Best session cheer", `statsBestCheer`, on unless unticked, never rename
it). A switch beside Settings picks This session or Overall (the owner
asked the same day; `statsView`, account wide, "session" by default, never
rename it; `/farm charts session|overall`): This session draws this
login's numbers, how its gold grew (`Stats:Curve`, kept in memory),
its sources (each session's `sources`), the mobs killed in it and its
luck; Overall every session, every day kept, and the whole kill tally
(kills, luck by `Stats:Luck("overall")`, kept `LUCK_KEEP` seconds). Days
and levels are the same in both and say so. `/farm charts [cheer on|off]`.
Tested in `tools/test_stats.lua`.

A player (2026-11-28) did both `/farm harvest reset confirm` and `/farm
tracker reset confirm` and still saw an 8000g spike: neither touches
`farmStats`, and one wild auction price (a herb read at 70s) was baked in
at loot time. The owner picked both fixes. `/farm charts reset confirm`
(`Stats:Reset`, after a warning from `/farm charts reset`) clears
`farmStats` whole (days, sessions, pace, `units`) and this login's numbers;
kill tallies and drop records stay. `Stats:SaneUnit` guards auction prices
only: over `WILD_TIMES` (10) the item's last counted price, kept in
`farmStats.units[id]` (never rename it), the item counts at that price;
with none kept, no more than `WILD_VENDOR` (50) times its vendor price. A
wild price is never kept. An item with neither counts as it is. Tested in
`tools/test_stats.lua`.

A real price was held down for good (bug pass, 2026-12-01): a 100g item
with a 5s vendor price counted as 2g 50s every time, and a price that rose
over 10 times and stayed kept the old one. So the first wild price is
noted with its day in `farmStats.odd[id] = { unit, day }` (never rename
it), and one within `WILD_TIMES` of it on a later day becomes the item's
worth (`units[id]`). The day it is first seen it still counts low. A sane
price in between forgets the note.

## Loot inside dungeons

Inside a dungeon the client hides the corpse's name and guid from addons,
so until 2026-10-11 nothing looted there was recorded. The loot window
still names its source by guid (`GetLootSourceInfo`, readable in Ragefire
Chasm), and that guid carries the mob's ID, so `Harvest:Corpse` falls back
to the first creature the window names (`Harvest.NpcID`). Its name comes
from the game's unit link (`Harvest.NameFromLink`), kept account wide in
`npcNames[id]` (never rename it). Inside a dungeon the game gives none
(Ragefire Chasm, 2026-10-11), so Classic's name from `Data/NpcNames.lua`
stands in (`ns.NPC_NAMES`, generated by `tools/make_npc_names.py` from
the spawn database; never edit it by hand). A mob neither knows (one Forever added)
is kept as "Creature #ID" with `record.npc`, never exported
(`Harvest.Unnamed`), and renamed on load once a name is known
(`Harvest:NameUnnamed`, harvest and kill tally both). A partner's or an
import's "Creature #ID" record goes under the name this side knows
(`Share.Canonical`, not for the guild), and a partner with a ledger under
both keys keeps the larger while what was taken twice comes off
(`Share.Combine`, `Share.Subtract`; `tools/test_unnamedshare.lua`). This works the same in every dungeon and raid.
Names for mobs Forever added (a player's Ruins of Lordaeron kills showed
as numbers, 2026-10-14): whenever the client lets a creature's name and
guid both be read (target and mouse, also off their tooltip, nameplates,
the soft targets, any unit tooltip), `Harvest:KeepName` keeps it in
`npcNames`, only for an ID neither Classic's list nor an earlier answer
names, so no record already named changes key (`Harvest:LearnName`,
`NoteUnit`, `KillTooltip:Learn`). The kills panel shows the name at once
(`Harvest.ShowName`, for showing only) and `NameUnnamed` moves the kept
data at the next login. If the game hides every name in that dungeon too,
it stays a number until the mob is met where it does not; `/farm harvest
check` now says whether the tooltip gives a name and how many names were
learned. Tested in `tools/test_learnnames.lua`.
Inside Ruins of Lordaeron the probe (2026-10-14) found every name, guid
and tooltip line hidden, alive or dead, and the client's tables have no
names for Forever's new mobs, so there a player names them by hand: the
kills panel's right-click on a "Creature #ID" mob offers "Name this mob"
(`UI/NamePrompt.lua`, `namePromptScale`, never rename it), and
`Harvest:NameByHand` keeps the name in `npcNames` (only for an ID nothing
names; `Harvest.CleanName` refuses numbers and junk). Names everyone gets
are `Data/ForeverNpcNames.lua` (`ns.FOREVER_NPC_NAMES`, read by
`KnownNpcName` after `npcNames`, before Classic's), written by
`tools/forever_npc_names.py <Farmer save> [creaturecache.wdb]` from the
owner's `npcNames` and the game's English creature cache on his PC
(`Cache\WDB\enUS\creaturecache.wdb` beside `WTF`, read only, only IDs and
names; it holds every creature name the game has shown, Ruins mobs too,
2026-10-14), at each release with the other fold-ins, never by hand and
never announced. Never commit the cache or name it in public. `/farm
harvest check` also says whether the kill line in chat names the mob
(`Harvest:NoteKillLine`). Tested in `tools/test_namemob.lua` and
`tools/test_forever_npc_names.py`.
Forever's own dungeons (Blackmaw Hold, Krol'dok Stronghold, Alcaz
Prison) hide names so well that even the cache never holds them. Those
are looked up by hand and kept in `tools/forever_npc_names_by_hand.txt`
("ID = Name" a line, never shipped), which the same tool folds in, never
over a shipped name (the owner asked 2026-11-26; 42 added then, every
"Creature #ID" in his save). To find what is still a number: every
`Creature #ID` in his save whose ID is in none of `npcNames`,
`ForeverNpcNames.lua` or `NpcNames.lua`.
`/farm harvest check` reports what a dungeon lets the addon read.

## Loot icons

A streamer's loot showed a "?" for some greens (2026-11-13, the owner said
build it): the loot window gives no icon for an item the client has not
loaded yet (random suffix gear mostly), and the look kept at loot
(`tracker.looks[name]`) was never asked for again. `Tracker:LookOf` now
fills a look with an ID and no icon from the item ID (`Tracker:FillIcon`,
`Tracker.IconByID`: `C_Item.GetItemIconByID`, else `GetItemInfoInstant`,
in a pcall), kept in the same `icon` field, so older "?" items mend too.
One still not given is asked again only after `Tracker.ICON_RETRY`
seconds (`Tracker.iconAsked`, memory only), so a redraw adds no work. In
`Tracker:Summary` a suffix with an icon stands in for the item's own name
(`Tracker.rollLooks`) ahead of one without. Nothing new saved, no setting,
no new words. Tested in `tools/test_looticons.lua`.

## Party loot

A player found Farmer counted loot other players won (2026-11-13, the
owner said build it): in a party or raid the loot window shows what
dropped, not what you got. While `Tracker.InGroup()` (`IsInGroup` in a
pcall, only a plain true), each item a loot window shows is noted
(`Tracker:Pend`, also rolled slots off other corpses, `haul.lockedOther`)
and the session's loot, `sessionFrom` and Stats' "drops" gold take it only
when the game's own "You receive loot" chat line names it
(`CHAT_MSG_LOOT`, `Tracker:OnLootChat`; patterns built from
`LOOT_ITEM_SELF_MULTIPLE` and `LOOT_ITEM_SELF`, numbered word orders read,
`Tracker.ParseLootLine`), within `PEND_FOR` (300) seconds, so a roll won
counts; a line that comes first waits `LINE_WAIT` seconds for its window.
Drop rates, kill tallies, coin and the kill goal still read the window, and
solo play is unchanged (`Tracker:GiveYou`). Nothing saved, no setting, no
new words. Tested in `tools/test_partyloot.lua`.

Coin too (bug pass, 2026-11-28): the window shows the whole coin drop,
which the game splits. While grouped, the session's gold and Stats' coin
skip the window's coin (`Tracker:CoinYours`) and take the game's own money
line instead (`CHAT_MSG_MONEY`, `Tracker:OnMoneyChat`; patterns from
`LOOT_MONEY_SPLIT`, `LOOT_MONEY_SPLIT_GUILD`, `YOU_LOOT_MONEY` and
`YOU_LOOT_MONEY_GUILD`, coin words from `Harvest.ReadCoins`,
`Tracker.ParseMoneyLine`). A share line with no window of yours counts
too: it is coin in your bags. The mob's own copper tally still reads the
window. Not yet seen in game.

The loot feed and the kill goal too (a player's report, 2026-11-28: a
boss's rolled greens and blues showed as theirs the moment they looted the
boss for a coin). The game does not always mark a rolled slot locked when
the window is read, and the slot leaves the window (LOOT_SLOT_CLEARED) as
the roll starts, so the feed showed it as taken. While grouped the feed
keeps each item a window shows (`LootFeed.seen`, locked or not, for
`LootFeed.WAIT_FOR` seconds) and shows it only on your own "You receive
loot" line (`LootFeed:OnLootLine`), coin only from your share line
(`LootFeed:OnMoneyLine`). The kill goal takes no window items, coin or
haul while grouped: `Tracker:Pend` keeps the corpse, and a matched line
adds the item to that corpse's goal (`Tracker:Received`); your share line
adds to the goal counting the last corpse looted (`KillGoal:Coin`). Solo
is unchanged. Tested in `tools/test_rollloot.lua`. Not yet seen in game.

## What's New

The owner asked (2026-10-12) for the Discord #general post to show in game,
the first time it loads after an update, in one window for every addon.
`UI/WhatsNew.lua` is the same file in all five (a fix to it belongs in all
five), and so are `tools/test_whatsnew.lua`, `tools/make_whatsnew.py` and
`tools/test_make_whatsnew.py`. There is no shared core addon: every copy
signs up in `_G.BlackthornesWhatsNew` as it loads, the first to reach
PLAYER_LOGIN starts the only timer (`WhatsNew.DELAY`, 5 s, never in a
fight), and that one check gathers what is new in all of them. The copy
with the highest `FILE_VERSION` draws the window (first in
`WhatsNew.ADDONS` on a tie); raise it when a change needs the newer copy.

The words are NEWS.md's: it never ships, so `tools/make_whatsnew.py` writes
its newest three sections, bullets only (the thanks line names players and
never ships), into `Core/WhatsNewText.lua` (`ns.WHATS_NEW`; never edit it by
hand). The window shows new features only (the owner,
2026-10-13): a section's
fixes and other changes go under a "Fixes and changes:" line, which go to
Discord but not the window, and every line is plain words with no hype,
no questions to the reader, no exclamation marks and no dashes as
punctuation (the tool notes one that trips `STYLE`). **Every release PR that writes a NEWS.md section runs
`python tools/make_whatsnew.py` too**; `check_release.py` refuses a tag
while the file is behind, and `tools/test_make_whatsnew.py` fails on every
push. The bullets stay in English, also on a German client.

Shown once a version: each addon keeps the newest version shown in its own
account save (`whatsNewSeen`); after an update the sections newer than that
(at most three) show, and an addon that never kept one shows its newest.
"After an update" (`whatsNewPopup`) and "What's New motion"
(`whatsNewMotion`) are on unless unticked, off in all when off in any;
`whatsNewScale` is the size grip's, where the addon has one. Never rename
them. The `whatsnew` command and a Settings button open it any time, with
each addon's newest. It rises in, its divider draws out, each addon's card
slides up with its icon popping and a light crossing it, and the Got it
button glows (one looping animation the game plays, only while it shows);
Motion off lands it all at once.


FILE_VERSION 8 (2026-12-04, the owner's less-clutter pass): no kicker, line
or divider at the top (built but hidden, so older calls still land); the
version is plain grey words after the name, no pill; no glow behind the
icon; the two check boxes are switches after "Show After Updates:" and
"Motion:" labels. The About page (`UI/About.lua`, same in all five):
headings in Title Case one size up, the Ctrl+C help on the Discord box's
hover, each sister's line on its name's hover.

## The About page and the note

The owner asked (2026-10-13) for a note on how the addons are made, once at
the top of What's New and kept on an About page in every addon's Settings.
`UI/About.lua` is the same file in all five (a fix to it belongs in all
five): `About.NOTE` is the owner's wording, a paragraph a key; change it
only when he asks, in all five, with each `Locale/deDE.lua`. `About:Note`
and `About:Info` build the page's two columns (the version, the Discord in
a box to copy, how to report a bug, a thank-you that names no player, a
What's New button and the other Blackthornes addons from
`SisterNote.ADDONS`); each addon's Settings places them on its "about"
page. `UI/WhatsNew.lua` (FILE_VERSION 3) puts the note at the top of the
next window that comes up by itself, alone when nothing is new, then sets
`aboutNoteSeen` in every sister's account save (never rename it); with the
window turned off it waits. Tested in `tools/test_whatsnew.lua`.

One-time cards (the owner, 2026-10-13): an addon can put cards in
`ns.WHATS_NEW_TIPS`, each `{ key, title, icon, paragraphs, hint, button,
run, due }`. The next window that comes up by itself shows each one after
the note, only when `due()` says so (in a pcall), with a button that calls
`run()` and closes the window. Looked at once either way: the key goes in
that addon's account save as `whatsNewTipsSeen[key]` (never rename it), so
a card never comes back; with the window turned off it waits.
`UI/WhatsNew.lua` is at FILE_VERSION 4 for it. Equipment's
`Logic/UpgradeQuest.lua` has the first, for the upgrade quest, due while
it is off.

## The sister note

The owner asked (2026-10-11) for the addons to say, once, which of the
others a player does not have. `Core/SisterNote.lua` is the same file in
all five (a fix to it belongs in all five), and so is
`tools/test_sisternote.lua`. Every copy signs up in `_G.BlackthornesSisterNote`
as it loads; the first to reach PLAYER_LOGIN starts the only timer
(`SisterNote.DELAY`, 8 s, no ticker), and that one check prints one line for
all of them: the sisters not installed (`C_AddOns.DoesAddOnExist`, else
`GetAddOnInfo`'s "MISSING"), each with what it adds. One installed but
turned off is never named. Once per account: what it named is kept in every
loaded addon's account save as `sisterNoteTold[folder] = true`, so only a
sister never named before (one released later) brings it back. "Sister
addons" in Settings (`sisterNote`, on unless unticked) and the `sisters`
command on each addon: off in any is off in all, and changing it writes all.
Never rename `sisterNote` or `sisterNoteTold`. A new addon goes in
`SisterNote.ADDONS` in all the copies. It names only our own addons.

## German and other language clients

The data names items, zones, skills and creature types in English; a
German client names them in German. Nothing is translated: each check
also knows the client's own word, by ID, and only when
`Util.EnglishClient()` (`GetLocale`) says the client is not English, so
an English client runs exactly as before. Items: `DB:GetItem` falls back
to the name the client gives each ID (`DB:ByClientName`, read a few items
a frame and on `GET_ITEM_INFO_RECEIVED`), the search matches it too, and a
goal set by the client's name keeps that name (`Goals:ResolveItem`;
`Goals:Find` matches either name). Skills: `Gathering.ClientNames` and
`SkillOf` (spell names by ID, skill line names through
`C_TradeSkillUI.GetProfessionInfoBySkillLineID`). Zones: see "Zone names from
the client" below. Creature types are kept in English (`Grinding.EnglishType`,
`C_CreatureInfo.GetCreatureTypeInfo`), and coin words come from
`COPPER_AMOUNT` and the like (`Harvest.ReadCoins`
reads a coin text by plain match, since Lua's `%a` knows only A to Z and
Russian and Chinese coin words were never read, bug pass 2026-12-01: a
word may hold a dot or a space, follow its number with no space, or come
in the game's "|4one:few:many;" form; `tools/test_coinwords.lua`, with
stand-in words, the real client's not yet seen). Loot records stay keyed
by the client's mob name, and fishing schools are still told by English
name endings. Tested in `tools/test_german.lua`.
One mob ID, two names (2026-12-09): a German client names some mobs by
gender ("Defias-Schurke", "Defias-Schurkin" share one ID), which split
their kills and loot into two lines. On a client that is not English,
`Harvest:Corpse` keeps each corpse whose ID it reads under the first
name kept for that ID (`Harvest:OneName`, saved as
`npcOneName[locale][npcID]`, never rename), and `Harvest:OneNamePerMob`
at login moves a mob already split under its name with the most kills
(records through `Harvest:MoveRecord`, tallies through
`Harvest.MoveTally`, the same moves `NameUnnamed` makes). Left alone: a
name two IDs share, and the shipped English name of an ID (kept from an
English client, or standing in inside a dungeon). Tested in
`tools/test_onename.lua`.
Dungeon mobs in the client's language (2026-12-28): a dungeon hides its
mobs' names, so the shipped English name stood in for good. Outside, 15
seconds after a loading screen, `Harvest:AskNames` asks the client for each
such mob by ID (the unit link `UI/MobFaces.lua` uses; not yet seen to answer
on a German client for a dungeon mob), and `Harvest:KeepName` takes the
name when one is met where it can be read. It is kept in `npcOneName`, and
`Harvest:NameStandIns` moves the records and the tally at the next login
(the English name goes in `npcOtherNames`, and a hide list entry is added
for the new name). Until then the English line goes on. Left alone: a name
two IDs share, a name another ID already goes by, and a mob with any record
outside a dungeon (an English client's, `Harvest.leftAlone`). A partner's
record under the English name follows the move (`MobHere` in
`Logic/Share.lua`), and `skinLog`, `farmStats`,
`bestCorpses` and `dropWaits` move too. The shipped rows take the new name
in memory each login (`DB:NameMobs`), so a mob is listed once. The export and guildmates still
get the English name (`Harvest.ExportName`, `Harvest.GuildName`,
`dataNames` on a guild state), and a guildmate's record is read under this
client's name (`Harvest:NameHere`). Tested in `tools/test_dungeonnames.lua`.
A live mob's other name (bug pass 2026-12-10): the tooltip and nameplate
said "Kills: 0/20" over the second name, a kill goal New Goal started on
it never counted, Kill Time and the XP line kept it apart and the Zone
Board's click to target never found it. Every place the client names a
live mob reads it through `Harvest:KeptName(npcID, name)` (read only):
`KillTooltip:MobName` (and so KillPlates), KillGoal's `TargetMob`,
`KillTime:Target` and `Harvest:PocketLoot`. Where no ID comes with the
name, `Harvest:KeptNameOf(name)` maps it: `KillGoal.Counts` (a goal
already set on the other name) and `XP:Killed` (the chat line). The other
names each ID was seen under are kept as
`npcOtherNames[locale][npcID][name] = true` (never rename, at most
`Harvest.OTHER_NAMES`), noted by `OneName` and `OneNamePerMob`;
`ZoneTarget.Macro` adds `/targetexact [noexists] <other name>` for each
(`Harvest:OtherNamesOf`). A name another ID keeps as its own, or that two
IDs share as another name, is never mapped. Tested in
`tools/test_onenamelive.lua`.
Item names start coming in `DB.NAMES_START` seconds after login
(`DB:OnEnable`), not at the first search; an item the client does not know
is asked for (`DB.AskForItem`, `RequestLoadItemDataByID`) and asked again
every `NAMES_RETRY` seconds, `NAMES_PASSES` passes in all, since the server
drops some of a burst (2026-11-09, a German player's "Wollstoff",
"Mittleres Leder" and "Zinnerz" found nothing). When names come in,
`DB.namesWatchers` are told once a burst settles, and the Search tab runs
again (`UI:NamesArrived`); its item heading shows the client's name.
An item you found somewhere the data does not list is shown as a copy
(`Search:WithYourSpots`), and `DB:ClientName` gives a copy (same name and
ID) the data item's client name (2026-11-20: "Wollstoff" found nothing
for a German player who had looted wool off a mob the data never named).
Tested in `tools/test_germansearch.lua`.

The translation (the owner said yes, 2026-10-11, after Pets' pilot):
Farmer's own words are in German on a German client. Players are told
the language as "Deutsch"; the code names stay `deDE` and
`Locale/deDE.lua`.

- **English is the key and the fallback.** `Locale/Locale.lua` (first in
  the TOC, Pets' file) makes `ns.L`, whose missing keys answer the key
  itself. `L.Format(key, ...)` is `string.format` on the translation and
  puts values named by place (`%2$s ... %1$d`) in order.
- **Adding a string:** write it as `L["English text"]` or
  `L.Format("English %s", value)`, a literal where it is written, one
  whole sentence a key (never pieces joined with `..`), both forms for a
  plural (`Util.Plural(n, L["kill"], L["kills"])`); add its line to
  `Locale/deDE.lua` (informal "du" and the game's words: Beute, Ziel,
  Gegner, Vorkommen, Fundort, Kürschnerei, Fischschwarm, Stufe, Gebiet,
  Meter) and run `python tools/check_locale.py` (warns only; keep it at 0
  missing). `tools/test_locale.lua` loads the addon as a German client.
- **Left in English on purpose:** slash command words, saved and internal
  keys, anything compared against data or the client (zone names, coin
  words, skill names, creature types: `Grinding.TypeLabel` only shows
  one), data names (items, mobs; zones are kept English and only shown
  in German, `Spots.Show`), "Creature #ID", the harvest and
  fishing export text, debug lines, and the checks players run for a
  report (`/farm arrow check`, `gathering check`, `harvest check`).
  `Spots.Hops`' `travel` stays English; only `Spots.DistanceText` says it.
- German runs about 30% longer: buttons grow to fit, settings rows wrap,
  and a new fixed width must wrap or grow, never end in "...".
- `Locale/Locale.lua` and `tools/check_locale.py` are the same as Pets';
  a fix to either belongs in every addon that has them.

## Simplified Chinese, French, Spanish and Russian

The owner asked (2026-10-18) for Simplified Chinese, French, Spanish and
Russian in every addon, after a player asked for Chinese. They work like
German: written by us from the English keys, never from a player's or
anyone else's file (the owner turned down a player's zip for safety).
`Locale/zhCN.lua`, `Locale/frFR.lua` ("tu"), `Locale/esES.lua` (one
Spanish for both Spanish clients: it loads on "esES" and "esMX", neutral
words, "tú") and `Locale/ruRU.lua` ("ты"), each in the game's own words,
listed in the TOC after deDE. Yards
show as metres as in German, except Chinese keeps 码. Talk to the owner
about "Simplified Chinese", "French" and so on, never the codes. Every new
string gets a line in all five files; `tools/check_locale.py` checks them
all. Tested in `tools/test_locale.lua`.

## Zone names from the client

The owner said "do it all" (2026-10-12) to using the Forever client's game
tables in every addon. Farmer's part is `Data/Zones.lua`, written by
`tools/make_zones.py` from the tables' AreaTable, Map and UiMap (English
plus deDE, frFR, esES, esMX, ruRU and zhCN exports since 2026-12-08, build
named in the file; never edit it by hand, and never commit the tables). It
holds names and map IDs only, no drop rates or spawns. A rerun keeps any
read-back name an older build gave, so records kept under it stay readable.

- `ns.ZONE_DATA.maps`: each zone's map ID, Forever's own (they match
  Classic's, and Forever's new zones are there). `Spots.ZONE_MAPS` is
  built from it; `Spots:Player` names the zone by the map when the name
  alone does not say.
- `ns.ZONE_DATA.english.deDE`: the English name of every German zone,
  dungeon and raid name the client gives. `Spots.English` reads it on a
  German client (after the names seen this session), so a record kept
  under "Wald von Elwynn" counts as Elwynn Forest anywhere.
- `ns.ZONE_DATA.names.deDE`: the German name of each, for showing.
  `Spots.Show(zone)` gives it on a German client (`Spots.ZoneLocale`, read
  once) and the zone as it is otherwise. The search rows and zone
  headings, Where to farm, the Grind tab and its pins, the item tooltip,
  Rankings, fishing and gathering places and the arrow show zones through
  it, and the search matches the German name too. Everything kept or
  compared stays English. A new place that shows a zone calls it too.

Tested in `tools/test_zones.lua`.

Every client language (2026-12-08): only German was shipped, so a French
client's "Les Tarides" taken on an English client stayed its own zone
beside The Barrens (English to French looked fine). `names` and `english`
now hold all six client languages; the Lua was already written for any
locale (`Spots.ZoneLocale`, `Share.EnglishZone`). Spanish ships both esES
and esMX, since `Locale/esES.lua` loads on both and their zone names can
differ. Imports taken before this stay split until removed and taken again.
Tested in `tools/test_import_any_language.lua`.

## One look across the addons (the house kit)

The owner said build all of it (2026-10-29), from the unified look's
mockups (22 cards and 9 fixes, `reviews/unified-ui/` in the project
files). These files are the same in all five addons; a fix to one
belongs in all five:

- `UI/HouseKit.lua`: `Widgets.CreateViewTabs(parent, tabs, onSelect,
  opts)` (small tabs on top of a list, one a view: Tradeskills' My Crafts
  and Your Time, Farmer's This Session and Overall; each as wide as its
  words, never cut), `Widgets.CreateChip` (the filter chip),
  `Widgets.CreateEmpty` (the emblem faint, one short line, a gold button
  when there is a next step: "Clear Search", "Show All") and
  `Widgets.CreatePanelGems(header, { onFold, onClose })` (the gold fold
  gem and red close gem for panels that stay up while you play; folded,
  only the header shows; nothing saved).
- `UI/RowMenu.lua`: a right-click on any row opens its menu, what a click
  does first, then the rest. Shift-click and Alt-click still work; what
  the game guards (a craft, a cast, a sale) stays a button.
- `UI/Notice.lua`: one note slot under the top of the screen for every
  addon (`ns.Notice:Show(text, { icon, hold, key })`, signed up in
  `_G.BlackthornesNotice`), so two notes never land on each other.
- `UI/SharedChoices.lua`: Text Size, Window Style, Effects, Use TomTom,
  Guide Me and Arrow Size, changed in one addon, are written to every
  loaded addon (`_G.BlackthornesSharedChoices`); each keeps its own saved
  key and name, and nothing moves until the player changes one.

The rules that came with it:

- A list's footer is a count or a result on the left and the version on
  the right, nothing else. What a click does is the last line, dim, of
  the row's hover. Settings' footer reads "Changes save as you make them."
- Settings: the General page holds the look (Window Style, Text Size,
  Effects, Combine Addon Buttons), TRANSPARENT and ADDONS; Settings is
  the last tab, flush right.
- Rows are one line: a second line under a name moves to the hover.
- A sort picked by a column heading lasts the session; nothing is saved.
- Buttons are Title Case ("Show the Way", "Queue It", "Got It"), and
  "Show the Way" is our map marker and the arrow (TomTom when picked).
- Buttons out on the screen on their own wear the gold plaque
  (`UI/Plaque.lua`).

Farmer's part (2026-10-29): Snap Panels (`UI/PanelSnap.lua`, "Snap
Panels:" on the General page, on unless unticked, `snapPanels`; never in a
fight): drop the goals panel near Kills & Loot's bottom edge, or Kills &
Loot over a loose goals panel, and the goals panel hangs under it again
(`GoalsUI:Dock`); drop Where to Farm near the goals panel's bottom and it
opens under it from then on (`goalSpotsUnder`). Never rename either. Kills
& Loot and Goals wear the panel gems (Goals with a count chip; folded,
only the header), Kills & Loot's tabs are dark metal with a gold top edge
on the one picked, Sort opens a menu (`TrackerUI:OpenSort`), the gathered
value's name is its hover, Stats' This Session and Overall are view tabs,
the bags-full and clam notes go in the shared note slot, a right-click
puts the row's own action first in the hide menu (`HideMenu`'s `action`
lines: Open Loot Table, Show the Way), and the Search, Rankings and Grind
footers keep only a count or your skill, their hints on the rows' hovers.
Tested in `tools/test_panelsnap.lua`, `test_panellook.lua`,
`test_hidelist.lua`, `test_bagsfull.lua` and `test_opennote.lua`.

## One key per character

The owner asked (2026-10-11) that a character can never be mistaken for
another again. Old records had sent errands to the character playing:
Butler filled a mail to itself and told a player to mail Medium Leather to,
and log out for, the character they were on (an old "Name-Realm" record of
Tradeskills' beside the GUID one), and a reload wiped alts' saved gear in
Equipment. The rule, in every addon:

- **A character is its GUID** (`UnitGUID("player")`) in saved data and in
  every call between the addons. Never a first name, "Name-Realm" or a
  short name: Forever lets characters share a first name. Names are for
  showing and for a mail's To line only, always first and last.
- **A GUID the client won't read (a dungeon) means "not sure who's
  playing":** write nothing under another key, and offer nothing for an
  alt. Tradeskills remembers each character's GUID in its own file
  (`BlackthornesTSCharDB.guid`) for that case.
- **Old records stay readable and count as the same character; nothing is
  deleted.** Tradeskills folds an old "Name-Realm" record into the GUID one
  at login, once (`Config:AdoptLegacyCharacter`): it is kept whole in
  `formerCharacters[old key]` with `retiredInto` (never rename either), what
  the GUID record lacks is filled from it when it carries that GUID, and
  the queue's references to the old key follow. Farmer reads a goal tagged
  "Name-Realm" as the character's and tags it with the GUID once the
  character gathers toward it or changes it.
- **One test per addon answers "the same character?" and "the one
  playing?"; never compare keys or names by hand.** Tradeskills:
  `Characters:Same`, `:IsPlaying` and `:Canonical` (`Core/Characters.lua`),
  and `playing` on each `Butler:Holdings()` entry. Butler:
  `Errands:IsMe(name)` (full name, first name alone, any old record's name,
  any case, with or without a realm). Farmer: `Goals:IsOwner`. Equipment:
  `Alts.PlayerGUID()`.
- **Every errand that targets a character asks that test right before it
  acts and refuses the character playing:** a mail, a gold top-up, a Log
  out, an alt's upgrade, a learned habit, the disenchanter.
- Tested in Tradeskills' `tools/test_onecharacter.lua`, Butler's
  `tools/test_notme.lua`, Farmer's `tools/test_goals.lua` and Equipment's
  `tools/test_alts.lua`. This rule is in every addon's notes; keep them the
  same.

## Mute All Sounds

A player asked, the owner said build it (2026-11-12), in all five addons:
one box quiets every sound every Blackthornes addon plays. "Mute All
Sounds:" on the General page under Effects and `/farm mute [on|off]`; off unless ticked. It lives on
the shared choices board (`UI/SharedChoices.lua`, the same file in all
five): `SharedChoices:SetMute(on)` sets it and tells the others,
`ns.Muted()` answers every play call, and each addon keeps it in its own
account save as `muteSounds` and `muteSoundsAt` (never rename them). Each
joins with a reader of those two (`Join(name, write, readMute)`), read at
the first sound after its save loads, the newest winning, so an addon that
was off when the box was ticked still goes quiet. Every `PlaySound` and
`PlaySoundFile` asks `ns.Muted()` first, fallbacks too; a new sound must
as well. Warnings still show on screen and in chat. Tested in
`tools/test_housekit.lua`.

## Fold in fresh data at each release

Every release of this addon starts with a fold-in of fresh data from the
live game (the owner, 2026-11-07), even when nothing else about the data
changed: the release stages the owner's account save and the game's
English caches, read only, from his live Forever folder (the path is in the
project's release steps), runs the tools below, runs the tests and commits
the data in the release PR as "Refresh shipped data". Never announced (no
CHANGELOG, NEWS, What's New or post), never the save or caches committed,
nothing else copied out of them. A release whose only change is new data
does not ship on its own. If his PC can't be reached, the release asks him
once (Try again or Skip it); it never skips without saying. If the game
patched since the client tables were last pulled, those are refreshed
first.

Farmer goes first, before Equipment or Pets ship, since their boss drops
and beasts read `Data/Data_Harvested.lua`:

- `tools/make_known_drops.py --prune` right after the import (2026-12-08):
  an item just looted moves into `Data/Data_Harvested.lua`, and this takes
  it out of `Data/Data_KnownDrops.lua` so `tools/test_knowndrops.lua` passes.
  It needs none of the full build's inputs.
- `tools/harvest_import.py --shared --keep-published --sv <Blackthornes_Farmer.lua>`
  (`Data/Data_Harvested.lua`, with the drops players sent in). Read only the
  Forever release save, never the beta backup (the owner, 2026-11-07: the beta
  drops were merged in once and that is not repeated). The shipped file still
  holds them, so it is bigger than the save; `--keep-published` lets each mob
  at each spot keep the larger of the two, so a release never loses drops.
  Every record is put under its mob's name before the two are compared, and
  what one player sent both as "Creature #<id>" and by name counts once
  (2026-12-23). Until then 88 dungeon spots grew on every run; they were
  counted again from the save. The same save can be folded in twice safely.
  The "-- N of M corpses" notes under each row live beside the data in
  `tools/Data_Harvested_corpses.txt` (written by the import, never shipped,
  2026-11-14), so the game reads a smaller file; `--keep-published` reads
  them from there, or inline from an older file. Commit both together.
- `tools/forever_npc_names.py <save> <creaturecache.wdb>`
  (`Data/ForeverNpcNames.lua`).
- `tools/make_travel_paths.py <save> [<save> ...]` (`Data/TravelPaths.lua`,
  the walking paths, since 2026-12-01). Pass every Blackthornes account
  save in the folder: only one addon at a time keeps paths. Reads only
  `travelPaths`; shipped paths stay unless a save has a straighter one.
  Then copy `Data/TravelPaths.lua` to the other four addons (same md5).

## Window spots

A player asked, the owner said build it (2026-11-12), in all five
addons: windows remember where they were dragged. `UI/SharedWindow.lua`
(FILE_VERSION 8; `UI/WhatsNew.lua` FILE_VERSION 7) keeps the one
window's spot beside each game window it docks to, once the player drags
it there (`SharedWindow.Dropped`, account wide in every save as
`oneWindowDockSpots[place]`), and small windows signed up with
`SharedWindow.KeepSpot(frame, key)` keep their top left in
`windowSpots[key] = { x, y }`, kept on screen when placed again. Never
rename either. Tradeskills' sell list drawer can be dragged too
(`PostPanel:MakeDraggable`, `SaveSpot`, `ns.db.postPanelSpot`). "Window
Spots:" Set Default on the General page (Tradeskills: its look page) and
`windows reset` on each addon's command run `SharedWindow.ResetAllSpots`,
which clears both keys and calls each addon's own reset
(`SharedWindow.AddSpotReset(name, fn)`); sizes, settings and data stay.
Chat says "Every window is back in its first spot." Tested in
`tools/test_sharedwindow.lua` and each addon's settings test
(Tradeskills: `tools/test_resetwindows.lua`).

## Standing rules in full

The full wording of the rules CLAUDE.md gives in short. The same in every
addon's notes; keep them the same.

### No red gems on a rim's ends

The owner (2026-11-22, on the Farmer unlock placard mockup): no red circles on a window's left and right ends, in any addon. The gold plaque (`UI/Plaque.lua`, the same file in Farmer,
Pets, Equipment and Tradeskills) lost its two end gems that day; its
`button.gems` stays as an empty list. The red close gem (the X) and the
house frame's corner gems are not end gems and stay. Tested in
`tools/test_housekit.lua`. This rule is in every addon's notes; keep them
the same.

### No title plate across a window's top

The owner (2026-12-02, on the Zone Board): the diamond title plate was not needed; the Kills & Loot panel looks better without one, and the same for every window
with that bar. He picked "Take it off everywhere". `Titanforged:Dress`
(`UI/Titanforged.lua`) no longer draws the pointed plate: `title` is now
plain gold words in the top left corner, as Kills & Loot names itself,
kept as `trim.plate` (`.label`, `:SetTitle`) so callers and the folded bar
read it as before. With the portrait, or `unnamed = true` for a window
whose own contents fill the top, the name is kept unseen for the folded
bar only. `tools/test_titanforged.lua` refuses the plate art coming back.
This rule is in every addon's notes; keep them the same.

### Writing for players

Every word a player reads (labels, buttons, tooltips, Settings rows and
their descriptions, empty lists, chat lines, slash command help) reads the
way a friend who plays would say it: plain, warm and human. Write it at a sixth grade reading level. Short
sentences in everyday words, contractions welcome. Say what the player
sees or does, not how the addon works inside. No hype or sales words
("seamlessly", "effortlessly", "now you can", "powerful"), no filler, no
em-dashes, and no questions to the reader. The German in
`Locale/deDE.lua` changes with the English, in the same informal "du"
voice. Farmer's play cheers keep their "!" (drop-quality cheers, goal
marks, streaks, "Up to #N!", "Goal done: X!"), and `About.NOTE` is the
owner's own wording. This rule is in every addon's notes; keep them the
same.

### The owner's standing rules (all the addons)

- **Every list is dark glass** (the owner, 2026-10-12, after Farmer's Kills & Loot
  panel was given the look of Tradeskills' queue). Rows or lines take
  `glass` and `glassAlt` in turn, by place, with a 1 px `border` line
  (alpha 0.6) under each; under the mouse `glassHover` and a gold edge,
  only on that row; the row picked or open is `glassActive` with a bright
  gold edge down its left. Never the older `row`/`rowAlt` bands for a
  list, a panel's lines or cards. A gradient fades through
  `Theme.LightGradient` or is hidden, never with SetAlpha alone (it stayed
  lit on Forever). This rule is in every addon's notes; keep them the same.
- **Check that it's clear to post.** Anything public is checked for
  private or unexpected content first, and nothing is published or uploaded
  without the owner's go-ahead. Merging a release PR tags and
  uploads it, so it waits for his word.
- **Changelogs come from git history,** never from asking the owner. Claude drafts
  the CHANGELOG section in a PR; on the owner's word the PR merges, and GitHub tags and uploads it.
- **A checkout shows the real version number** (the owner,
  2026-10-12). `ns.RELEASED_VERSION` in `Core/Init.lua` is the newest
  `## X.Y.Z` in CHANGELOG.md, shown when the packager has not filled in the
  TOC's `@project-version@` (he plays from a clone). The release PR that
  writes the CHANGELOG section changes it too; `tools/check_release.py`
  refuses a tag it does not match, and `tools/test_check_release.py` fails
  while the two disagree. This rule is in every addon's notes.
- **Every reply that ships code says the PR is ready and whether the game
  needs `/reload` or a full restart** (a full restart when a file is added,
  removed or renamed, or the TOC changes). Merging, pulling and tagging go
  through the project's own steps, never by hand on github.com or in
  GitHub Desktop.
- **Grey (poor quality) items are priced at vendor only;** everything else is
  max(auction, vendor).
- **CurseForge descriptions are features only:** no privacy notes and no
  explanation of public emotes or their switches.
- **Smooth play comes first, but never at the cost of looks** (the owner,
  2026-10-09, after a hitch while crafting). Nothing on a timer or
  OnUpdate rebuilds or re-places a whole list, map or set of markers when
  only one thing moved: keep what is drawn, and redo only rows or pins
  whose inputs changed (a per-row key, a version number). Bag, loot,
  cast, skill and profession-list events arrive in bursts, several per
  craft or loot: coalesce them, read only what they changed, and skip
  work for windows that are hidden. Work over hundreds of items (recipes,
  sources, saved spots) is spread over frames (a worker with a small
  per-frame budget) rather than done in one frame, and shown when done.
  Clicks and typing still answer at once. The two causes found: Farmer's
  minimap markers gathered, sorted and re-placed every saved spot once a
  second because the clock second was in their redraw key (now only the
  fade moves, `MapMarkers:FadeMinimap`); and on every craft Tradeskills
  re-read every recipe in the profession window and repriced the whole
  craft pane in one frame (now `Recipes:NothingNewMidCraft` skips the
  re-read mid-run and `CraftPanel:RefreshInSlices` spreads the pane over
  frames). Visuals and usability are never traded away for speed. This
  rule is in every addon's notes; keep them the same.
- **The client is WoW: Forever, a retail engine** (`## Interface: 16001`,
  modern Lua), not 1.12. Read client values inside a pcall; instances hand out
  secret values that raise when touched.

### Plain prose everywhere (the owner, 2026-11-21)

The owner shared these six rules for writing and asked that they be kept
from now on, in every addon's notes. They cover every piece of prose:
player words, notes, commits, PR text, release notes, Discord drafts and
replies to him.

1. Say plainly what you mean, without stock metaphors, similes or other
   figures of speech.
2. Use a short word wherever a short one will do.
3. Cut every word you can, but keep the context the reader needs.
4. Use the active voice wherever you can: say who did what.
5. Use an everyday English word, or the reader's own term, instead of a
   foreign phrase, a scientific word, jargon, or a word or abbreviation
   you made up during the work.
6. These are defaults, not hard limits. Break any of them sooner than say
   anything outright barbarous.

Review every prose output against these rules before delivering. They sit
beside "Writing for players" (sixth grade, warm, no em-dashes), which still
holds for every word a player reads.


## Where to Farm on the map's edge

The owner said build it from a mockup (2026-11-16, the UI cleanup). While
the world map is open, Where to Farm sits on the map's right edge
(`UI/MapDock.lua`, `MapDock:Place`, `Spot`, `MapEdge`), and goes back to
its own spot when the map closes (`GoalsUI:PlaceSpots`, which every
placing of the panel now goes through). Off unless ticked: "Dock to the
Map:" under GOALS on the Map & Goals page, saved account wide as
`goalSpotsDockMap` (never rename it). The game's map is never hidden,
moved or anchored to: its edges are read and the panel is placed against
the screen, and `WorldMapFrame:HookScript` only listens for it opening
and closing. Never in a fight; with no room right of the map it does not
dock; dragged away it stays put until the map opens again
(`MapDock:Dragged`). Tested in `tools/test_mapdock.lua`.


In the same pass the Fishing Panel and Where to Farm moved from the
DIALOG layer to LOW, so the bags and the map open over them (panels that
stay up while you play: LOW; windows opened on purpose: DIALOG), and the
bag helpers on the Loot page (Trash Can, Opening Note, Bags Full Notice,
Open Button, Open Automatically) got their own BAGS heading; they sat
under SKINNING.

Where to Farm went back to DIALOG the same day (the owner). It is opened on purpose, by Places or `/farm where`, and on
LOW it opened behind Farmer's own window at the middle of the screen, or
under the goals panel when the screen's edge pushed it back. Keep it on
DIALOG; `GoalsUI:OpenSpots` raises it too. Tested in
`tools/test_panelsnap.lua`.


## Shelves, dock places and the All Addons page (2026-11-16)

The owner said "build them all" for the UI cleanup ideas (2026-11-16). What
landed in `UI/SharedWindow.lua` (FILE_VERSION 8, the same file in all five;
`UI/WhatsNew.lua` stays FILE_VERSION 7):

- **More dock places.** `PLACES` adds `bank`, `stable`, `character` (the
  character sheet, hooked once by `SharedWindow.HookPlaces`) and
  `profession`. The newest place open wins; closing it falls back to the
  one still open. Never Hide/Show a game frame: they are only read.
- **The free side.** `SharedWindow.PickSide` measures room right and left
  of the game's window (bags count) and picks the side that fits; if
  neither does, the one window shrinks to the gap, never below its
  smallest size. A spot dragged by hand (`oneWindowDockSpots`) still wins.
- **Shelves.** One board for floating pieces, `_G.BlackthornesShelves`,
  so no two start on the same spot. `top` runs down the screen's top
  middle (gold bar, arrows, XP bar, shards, sell marked, mail tally, gold
  goal, upgrade banner, notes last); `right` runs down the right side, left
  of the quest list (auctions, Guide Me, Upgrade Tracker, upgrade quest).
  Order is `SHELF_ORDER` by kind; an unknown kind gets 80. Call
  `SharedWindow.ShelfPlace(frame, shelf, piece)` only when the piece has
  no saved spot: a dragged piece keeps its spot and leaves the shelf.
  Re-laid after a fight, never on a timer.
  Pieces: Farmer arrow, recap, rank-up; Equipment quest arrow, banner,
  Upgrade Done, Upgrade Tracker, quest panel; Pets arrow, Pet XP bar,
  Shard Tracker; Tradeskills gold bar, auctions, mail tally, arrow;
  Butler arrow; the shared Guide Me card and `UI/Notice.lua`.
- **The gear on the rail** opens the All Addons settings page of the
  addon showing (each joins with `allAddons = function() ... end`).
- **All Addons page.** The rows every General page repeated moved to one
  page, `all`, first in the switch: Window Style, Text Size, Effects, Mute
  All Sounds, Combine Addon Buttons, One Window, Window Spots, Sister
  Addons, and What's New with one "After Updates:" drop-down (Show With
  Motion, Show, Off; `SettingsPages.AfterUpdatesControl`) in place of its
  two boxes. Same saved keys, nothing renamed, no saved choice changed.
  Window Size stays on General: it is per addon. The page hides from the
  switch while One Window is on (the gear reaches it). Farmer's page is
  left to the Farmer settings work.
- **SettingsPages** (Farmer, Equipment, Pets, Butler): the page switch
  wraps to a second line, and `opts.barCap` caps `BarWidth` (Farmer
  passes 724). `Page:SetHidden(key, hidden)` hides a page from the switch.
- **Tradeskills only:** at the profession window the craft pane is the
  one window's Crafting tab (`UI.DOCK_TABS`, `TSTabs:AtDock`,
  `CraftPanel:IntoOne/OutOfOne/BackBeside`), with Queue, Profit, Prices
  and Settings beside it. At the mailbox the mail list is its Mail tab
  while it has something on it (`QueueMailPanel:HasWork`). Off One
  Window, or in a fight, both hang beside the game's window as before.
- The new words (All Addons, ALL BLACKTHORNES ADDONS, WHAT'S NEW, After
  Updates:, Show With Motion, Show, Off, Crafting, Mail) wait for the
  owner's yes; change them in all six languages if he picks others.
- Tested in `tools/test_sharedwindow.lua` (sections 13 to 16),
  `tools/test_settingsscroll.lua`, each addon's settings test and
  Tradeskills' `tools/test_onewindow.lua` (section 7).

## Ten Settings pages and the Windows table

**The shared layout (the owner said build it, 2026-11-17, all five
addons):** own pages first, then TOOLTIPS, SOUNDS, WINDOWS, SHARING, ALL
ADDONS, ABOUT, the same names and order in every addon. General joined
Windows (`panels`): Window Size under the table, then FARMER UI, all in
column 1. `SettingsUI.OLD_PAGES` sends a saved `general`, `windows` or
`advanced` to `panels`. Mute All Sounds shows on top of Sounds too
(`controls.muteSoundsHere`), the same switch as on All Addons. Now ten
pages; the notes below describe the step before.

The owner said build it from mockups (2026-11-16, the UI cleanup). Rows
moved; every saved key, control name in `SettingsUI.controls` and chat
command is the one it was.

- **Pages** (`PAGES` in `UI/Settings.lua`): `tally` KILLS, `loot` LOOT,
  `map` MAP, `goals` GOALS, `tooltips` TOOLTIPS, `panels` WINDOWS,
  `sounds` SOUNDS, `sharing`, `all` All Addons, `general`, `about`. The Windows page's key is
  `panels`, not `windows`: `SettingsUI.OLD_PAGES` still sends a saved
  `windows` or `advanced` to General. `SettingsUI.BAR_CAP` (724) is passed
  to the shared pages as `barCap`, so the page names wrap to a second line
  rather than widen the window.
- **The Windows table** (`SettingsUI:BuildPanelsPage`, built first): one
  line a window, as wide as both columns (`SettingsUI.tableLines[id]`,
  `tableX`), with Show at the usual control spot, Transparent after
  `SHOW_ROOM`, and a Reset Spot button. Lines: Kills & Loot, Goals, Where
  to Farm ("With Goals", no Show of its own), Top 15, Run Recap
  (Transparent only), XP Bar, Loot Feed, Route Window, Fishing Panel.
  Reset Spot moves that window only and keeps its size:
  `SettingsUI:ResetTrackerSpot`, `goals dock`, `SettingsUI:ResetSpotsSpot`,
  `rankup reset`, `xpbar reset`, `lootfeed reset`, `routewindow reset`,
  `FishingPanel:ResetPlace`. Kills and Loot Size and Snap Panels sit
  under the table. The Loot Feed's Move button stayed on the
  Loot page ("Feed Place:").
- **Sounds:** the Kills & Loot sounds, the XP bar's two and Node Sound
  are on the Sounds page. A new sound's row goes there.
- **All Addons** (the same page in all five, from the shared build):
  Window Style, Text Size, Effects, Mute All Sounds, Combine Addon
  Buttons, One Window, Window Spots and Sister Addons, and What's New with
  one "After Updates:" box (`SettingsPages.AfterUpdatesControl`,
  `controls.whatsNewAfter`) where two boxes were. Hidden from the switch
  while One Window is on; the one window's gear opens it
  (`SettingsUI:ShowAllAddons`, `allAddons` in the `SharedWindow:Join`
  entry). Window Size stays on General.
- **Map** keeps markers, grinding, kill heat and the gather route in
  column 1 and a SPARKLES heading in column 2, which tells the two "My
  Professions Only:" rows apart. Goals and the arrow are the Goals page;
  tooltip lines and the NAMEPLATES rows are the Tooltips page.
- Not built, on purpose: the joined rows of the mockup (two ticks or two
  drop-downs on one row). A row has about 140 px for its control, so they
  did not fit in every language. The Session Timer tick stayed on Kills
  beside Pause When Away.
- Tested in `tools/test_windowspage.lua`.


## Saved Farms

A player asked on Discord, the owner said build it from a mockup whose
words he approved (2026-11-16, `previews/farmer-saved-farms/` in the
project files). On unless unticked (the owner asked 2026-11-16, first
shipped off): "Saved Farms:" (`savedFarms`, nil on, false once unticked,
so a player who unticked it stays off) and "Last Farm on Search:"
(`lastFarmOnSearch`, nil on, greyed while off)
under SAVED FARMS on the Goals page (the mockup said Map & Goals; that page
was split into Map and Goals the same day). `/farm farms [on|off]`,
`/farm repeat`.

- `Logic/SavedFarms.lua` keeps, account wide (never rename any):
  `farmList` (at most `MAX` 20: `{ id, name, item, zone, mob, amount, how,
  page, daily }`, `how` is spot, route, kills or goal, `page` the Grind
  page a route runs on, from the item's category), `farmRuns[guid]` (the
  newest `KEEP_RUNS` 10 runs, newest first: `{ id, name, at, seconds, got,
  copper, itemsCopper, items, kills }`) and `farmToday[guid]` (`{ day,
  done, added }`, fresh each day). One key per character through
  `Goals:Owner()`; an unread GUID starts nothing and writes nothing.
  Removing a farm keeps its runs; ids only go up (`NextID`).
- Start: `Goals:Set(item, have + amount)` (a run farms the amount more),
  or `KillGoal:Start(amount, mob)` for a kill farm; spot farms aim the
  arrow at the saved mob and zone (`Arrow:Aim`), route farms open the
  Grind tab on their page with Route Mode on and the route walked when the
  Gather Route is on (`StartRoute`; never turns that setting on); the
  session timer starts when "Session Timer:" is on and it was Ready. The
  run under way is `SavedFarms.run`, in memory.
- Got (`run.got`, since 2026-12-22) adds up what the item gains in the bags
  (`CountBags`, on `BAG_UPDATE_DELAYED` and at the end), so mailing, selling
  or banking takes nothing off. A rise while the bank, mail, a vendor, the
  auction house or a trade is open (`Goals:Holding`), or while the bags
  fill in after a loading screen, is not loot.
- A run ends on its goal done (`Goals.Finished` and `KillGoal.Finished`
  wrapped, called through first), the timer's Stop (wrapped, the run ends
  before the timer resets), Stop on the tab, starting another farm,
  unticking, or `PLAYER_LOGOUT`. A /reload carries it on (2026-12-22): the
  client says "logout" for both, so the run is kept as ended and what it
  takes to go on is saved in `farmRunning[guid]` (never rename it: `{ id,
  at, timed, got, last, bank, kills, banked, timer, kept, oldest }`). When
  `PLAYER_ENTERING_WORLD` says it was a /reload, `CarryOn` takes the kept
  run off the list, puts back the one it pushed off the end (`oldest`) and
  goes on, with the session timer (`SessionTimer:Carry`) and the arrow's
  mob and zone (`Arrow:Repick`, only while the arrow is still out). After a
  real login the run stays ended. Gold is the panel's value
  since Start (`Value:Session`), never under what the item got is worth.
  A run under `MIN_SECONDS` with nothing got is not kept. Done today when
  its goal was reached, its amount got, or a route ran a minute.
- An Hour (`SavedFarms:AnHour`): every character's runs of the farm, the
  item repriced at today's `Value:UnitPrice` (`WorthNow`: the rest of the
  run's gold as it was), once `RATE_SECONDS` are behind it; before that
  `Pace:ForItem` seconds times the price; a kill farm only from its runs.
  Cached `CACHE` seconds or until anything moves (`SavedFarms.version`).
- `UI/SavedFarms.lua`: the Farms tab (between Grind and Stats, in the tab
  list with `shown`, so `Widgets.CreateTabStrip` lays it out only while
  ticked; `strip:Relayout()`, `UI:RefreshTabs()` for both strips): LAST
  FARM with Repeat, TODAY with "N of M done today.", SAVED FARMS with New
  Farm, RECENT RUNS, each a dark glass `CreateRowList` with sortable
  columns (`COLUMNS`, `Sort`); right-click a farm for Start, Edit, Add to
  Today, Remove. A running farm's Start reads Stop. Drawn only while the
  tab shows. The Save Farm box (`OpenBox`, `farmer.savefarm` window spot)
  fills from a Search item (Save Farm beside Goal, `UI.SAVE_FARM_WIDTH`),
  from Your Run (Save This Farm, only when the run was no saved farm, via
  a wrap of `RecapUI.Show`) or from Route Mode (Save Farm in the route's
  foot). The Last Farm strip sits under the Search chips and moves the
  results panel down `STRIP` while it shows (`PlaceSearchStrip`).
- Kill farms show gold only, never a kill reward or milestone.
- The box's Item: searches (fixed 2026-11-16 after the owner's screenshot:
  it only took an exact name and Where: stayed "--"). Typing lists up to
  `SUGGEST` (6) name matches under it, ranked by `Search:Run`
  (`SavedFarmsUI.Suggestions`, dark glass rows); a click or Enter
  (`PickItem`, `PickTop`) fills Item: (and Name: while empty) and Zone:
  lists that item's zones, your own spots too (through
  `Search:WithYourSpots`). Zone: keeps the data's zone name, not the shown one.
- Zone: and Mob: (the owner said build it from a mockup, 2026-11-16,
  `previews/farmer-save-farm-zone-mob/`): Where: became two picks.
  Zone: (`SavedFarmsUI.ZoneOptions`) lists every zone the item drops in,
  each with its best mob's chance and the zone's level range, best chance
  first, zones with none last, lowest level first ("--"); colours as the
  Search tab (`UI.DropColor`, `UI.DifficultyColor`). Mob: (`MobOptions`)
  starts on Any Mob, then that zone's mobs (kind mob or skinning) best
  first; greyed (`dropdown:SetEnabled`) for a zone with no mob and for
  Route Mode, and then no mob is saved. From Search the box opens on the
  best spot's zone with Any Mob. The save is unchanged: `zone` and `mob`;
  an old farm's zone or mob the data no longer lists is added so it opens
  as saved. Start with a zone and no mob calls `Arrow:AimZone(item,
  zone)`: `Arrow.pinnedZone` (session only, cleared by `Follow` and
  `Grind`) keeps the dial's places to that zone while it has any (own
  spots by map, `Arrow:InZone`), nearest first, so moving on stays there.
  `Widgets.CreateDropdown` took `opts.glass` (dark glass menu lines) and
  `option.columns` (small right columns in the line and the box).
  Tested in `tools/test_savedfarms.lua` and `tools/test_arrow.lua`.
- Start with a mob (the owner's report, 2026-11-16: the goal line and the
  way there named Farmer's own best place instead): `Arrow:Aim(item, spot,
  keepZone)` with `keepZone` sets `pinnedZone` too, so the places after the
  mob stay in its zone. `Arrow:Targets` finds the pinned place before the
  list is cut to `MAX_TARGETS` (a place on another continent was cut, so
  the pin did nothing), matches zones through `Spots.ZoneOf`, and points at
  the zone for a mob with no place known. The goal card's grey line
  (`SpotText` in `UI/Goals.lua`) names the pinned mob, or the best place in
  `pinnedZone`, while the arrow follows that goal, so it agrees with the
  dial and the way there. Pins are session only; a /reload in a run picks them
  again.
- Tested in `tools/test_savedfarms.lua`.

## Checking a change

The owner said yes (2026-11-16) to five ideas from the Claude Code team's
writeup on verification, in all five addons, after fixes kept passing the
tests and then needing a fix in game (the one window snapping back mid-drag,
TSM Sold a Day). The same in every addon; keep them the same.

- **The verify recipe** (`.claude/skills/verify/SKILL.md`), followed before
  every PR. A bug fix starts with a test that fails the way the game failed,
  then passes with the fix. The steps are acted out in the fake game
  (`tools/testenv.lua`, or Tradeskills' module stubs), and when the fake game
  allowed something Forever does not, it is fixed in the same PR.
- **The change checklist** (`Docs/change-checklist.md`,
  `tools/checklist_for_change.py`). Past misses, each with a trigger read
  from the diff (`Files:` a path pattern, `Lines:` a pattern on changed
  lines), a `Check:` and a `Why:`. The tool prints only the items a change
  touches. A miss a diff could have shown gets an item in its fix's PR; an
  item goes when the code it guards does. `tools/test_checklist_for_change.py`
  checks every item is whole.
- **How it was checked.** Every PR body ends with `Checked: tests | fake
  game | in game | none yet` (each that is true) and `Not checked:` (what
  only the real game shows). "in game" only after the owner saw it.
- **House rules** (`tools/check_house_rules.py`, tested by
  `tools/test_check_house_rules.py`). Looks at lines a change adds, against
  origin/main: em-dashes, hype words and questions in `L["..."]` and
  `L.Format("...")`, and the old `row`/`rowAlt` list bands. A line kept on
  purpose ends with `-- house-ok`. `--all` reports the whole addon (older
  lines still use the old bands in a few places) and never fails. CI runs it
  on each change as warn only.
- **Stray colors** (the owner said yes, 2026-12-02, from the design review):
  the same check flags color numbers written outside `UI/Theme.lua` in
  added lines: `SetColorTexture`, `SetTextColor`, `SetVertexColor`,
  `SetBackdropColor`, `SetBackdropBorderColor`, `SetStatusBarColor`,
  `SetShadowColor` or `CreateColor` given three plain numbers, and a
  `|cffRRGGBB` or `"#RRGGBB"` in a string. Take the color from a Theme key,
  or add a key to Theme.lua. Colors the game sets pass (`STOCK_COLORS`:
  white, black, item quality colors, gold, silver and copper coin colors,
  the game's yellow `1, 0.82, 0`). Older lines are left as they are; `--all`
  lists them.
- **Always-true tests** (property tests): `tools/test_properties_window.lua`
  (the same in all five: a window's spot comes back at any UI scale, the
  size setting stays in range), `tools/test_properties_serialize.lua`
  (Farmer and Tradeskills: shared data comes back the same, broken text
  never raises), and `tools/test_properties.lua` (Tradeskills: Characters:Same;
  Butler: Errands:IsMe). Fixed seeds, so a failure repeats. The window test
  found that `SharedWindow.Clamp` let not-a-number through (2026-11-17); the
  owner said fix it, and a bad size in a save now reads as 100
  (`UI/SharedWindow.lua` FILE_VERSION 12, in all five).
- **Three tries, then ask.** A check still failing after three rounds stops
  the work. Never skip, loosen or rerun a test to get green.

## Chat Notice for guild drops

The owner said build it (2026-11-18, from a mockup with the words): "Chat Notice:"
on the SHARING page under Share With Guild, saved `sharedChatNotice` (off
unless ticked; never rename it). `GuildShare:NoteHeard` (from `Received`)
adds up a guildmate's records and says one line once they stop
(`NOTICE_QUIET`), naming them in full. Tradeskills has the same switch for
guild and realm prices. Never announced in release notes. Tested in
`tools/test_guildshare.lua`.

## Guild drops in the loot window

The owner said build it (2026-11-18, from two mockups): with Share With Guild on,
a mob's loot window lists items only the guild found from the player's first
kill, with the player's own "0 of N" and "x0" and no rate. From MIN_KILLS on
those rows get a rate blended like the rest (`LootTableUI.Blend`). Kills,
Total and Dropped stay the player's own; nothing says "guild" in the window.
Rows from the guild that appear while the window is open on the same mob
play an arrival once (`LootTableUI.PlayArrival`: slide and fade in, a gold
left edge and glow that fade, a light across the name; the status line pops
gold). Opening fresh plays the usual arrival instead, a redraw plays
nothing, "subtle" effects keep only the edge, "off" none. Tested in
`tools/test_guildshare.lua` and `tools/test_loottable.lua`.


## The Zone Board

The owner said build it (2026-11-18) from a mockup whose words he
approved (`previews/farmer-zone-board/` in the project files), option A:
own mobs only, no coin hint. Off unless ticked: "Zone Board:" under ZONE
BOARD on the Map page (`zoneBoard`, nil off, true on), with "Zone Done
Banner:" (`zoneBoardBanner`, nil on, false off) and a "Left Out:" line.
(`zoneBoardHunt`, the old "Hunt Window:" box, is left in saves, unread.) A Windows table line (Show, Reset Spot)
runs `/farm zone` and `/farm zone reset`. Opens from `/farm zone [on|off|reset]`,
Shift-click on Farmer's minimap button or its row in the shared menu (the
entry's `shift`; the shared file is unchanged) and a Zone Board button on
the Kills & Loot toolbar, shown only while ticked.

- `Logic/ZoneBoard.lua`: the zone's list is the Grind tab's mob spots
  (`Grinding:Mobs`) in the zone you stand in, one entry a name, laid out
  `BUDGET` spots a frame and kept by a stamp (Grinding's stamp, hides,
  skips, what was learned). Left out (`ZoneBoard.LeftOut`): seed groups,
  dungeon spots, rares and bosses and Alliance or Horde mobs read in game
  (`ZoneBoard:Learn` from `Harvest:NoteUnit`, `UnitClassification` and
  `UnitFactionGroup` in a pcall, only while on, kept in
  `zoneBoardLeftOut[name]`; a mob `UnitCanAttack` says you can fight is
  never a guard, since Forever gives some wild camps a side (Dalaran's
  mobs at Ambermill read as Alliance, the owner's report 2026-11-24), and
  an old "faction" entry for one is dropped when it is seen again), town
  guards by name (`IsGuardName`),
  critters (`Grinding.TypeOf`), level -1. Kills are your own on the
  zone's line (`ZoneBoard.Kills`: every `tracker.mobs[name].zones` key whose
  English name is the zone; the key for Rankings is the zone's once split).
  Skip keeps `zoneBoardSkips[zone][name]`. BEST ranks only mobs with 20 or
  more of those kills, by `Rankings:Entry(key)` with group "measured";
  every other mob is a mystery with kills to go, never a worth. It is kept
  until a scan (`Prices:WatchScans`, as TopFarm), a 20th kill or the list
  moves. Near Me First (`zoneBoardNear`, nil on), Show Finished
  (`zoneBoardShowDone`), the tab (`zoneBoardTab`). Never rename any of them.
- The hunt (session only): Take Me There starts it; `Arrow:Grind` gets a
  camp marked `zoneBoard` with the target's spots and those of mobs still
  to finish at the same place. A 20th kill moves on by itself (after the
  fight: `hunt.moveOn`, then `PLAYER_REGEN_ENABLED`); Next Mob passes one
  to the back; Stop, leaving the zone, turning it off or the zone done end it.
- `Tracker:Record` calls `ZoneBoard:Killed` on each new kill (not a
  skinning window): one row's count moves (`ZoneBoardUI:Killed`). A 20th kill with no list yet lays it out once, so the
  moments come without the window opened. Redraws wait out a fight.
- `UI/ZoneBoard.lua`: the window, spot `windowSpots["farmer.zoneboard"]`,
  size `zoneBoardScale`. A ring of gold dots, rows in dark glass, the
  picked row glassActive with a gold edge, levels well above you orange
  (`ZoneBoard.HIGH`), ALMOST from 15. Yards once a second for rows on
  screen, a re-sort every `RESORT` seconds out of a fight only.
- One window (the owner asked 2026-11-18, mockup
  `previews/farmer-zone-board-one-window/`, he tapped Build it): the hunt
  shows in the board, not a window of its own (`UI/ZoneHunt.lua` was
  taken out). While a hunt runs in the zone shown, FINISH pins the mob
  hunted first (`role = "target"`, the gold arrow where the level sits)
  and the one after it second ("Then: %s", "Same camp" when they share
  one) (`ZoneBoardUI:HuntPair`), and the pick follows each new target to
  the top. With the hunted mob picked, Take Me There and Skip turn into
  Next Mob and Stop; picking another row brings them back, to switch mobs.
  The board has the fold gem: folded during a hunt its title is "FINISH
  Dustwind Harpy 17/20" (`ZoneBoardUI.FoldTitle`), redrawn on the hunted
  mob's kills. No new words. `zoneHuntScale`, `zoneHuntSeeThrough` and
  `windowSpots["farmer.zonehunt"]` stay in saves, unread.
- `UI/ZoneBoardFX.lua`: one gold plaque placard (the owner said build it,
  2026-11-22, from `farmer-unlock-placard` mockup; the card skipped the
  queue and the New Best banner landed on top of it). `FX:Card(entry,
  ranked, zone, beaten)` queues the unlock after `CARD_DELAY`: the
  "Unlocked!" ribbon, the mob, the best drop with its icon, turned over from
  "?". When the mob also tops BEST, the crown line ("New Best in %s!",
  "Beats %s.") joins the same placard with the rank-up sound (and BEST's
  row slide). With /farm celebrate off only that crown placard shows.
  `FX:ZoneDone` ("Zone Done" ribbon, "%s Done!", `zone-done.ogg`) queues
  behind any mob placard (`kind = "done"` goes last). Every moment goes
  through `FX:Queue`/`Next`, one frame (`FX.placard`), one at a time; a
  click or the red X closes it (`FX:Close`) and the next shows. Plaque
  colours from `UI/Plaque.lua`, no gems on the ends. No coins on the
  placard: kill worth stays on the board and the Grind tab. Effects Off:
  no turn, fade or glow. Sounds through `Tracker.PlayFile` (Mute All
  Sounds). The zone is stamped once in `zoneBoardDone[zone]` with one chat
  line.
- Not built yet: the STAMPS tab (the mockup's optional third tab); the
  stamps are already saved for it.
- Tested in `tools/test_zoneboard.lua`. Not yet seen in game.

Transparent (the owner asked 2026-11-18): the Zone Board takes the same
Off, Some, More or Most as the other panels (`UI/SeeThrough.lua`'s
"zoneboard", saved as `zoneBoardSeeThrough`, never rename it, off unless
picked). On the Windows page: the Zone Board line's Transparent.
`/farm transparent zoneboard` works too (left out of the help line). The
window's glass and each row's stripe and line thin out; gold edges stay.
The hunt window's "hunt" panel went with the window (one window,
2026-11-18). Tested in `tools/test_seethroughpanels.lua` and
`tools/test_windowspage.lua`.

Heat map eyes (the owner said build it, 2026-11-18, from a mockup whose
words he approved, `previews/farmer-zone-board-heat/` in the project
files): every FINISH and BEST row has an eye on its right
(`ZoneBoardUI.Eye`, `FillEye`, art `Media/Frame/Eye.tga` from
`tools/make_eye_art.py`), shown only while Kill Heat is on
(`Heat.Recording()`). A tap turns that mob's glow on or off
(`Heat:TogglePicked`, `SetPicked`), kept across a reload in `heatMobs`
(`[name] = true`, nil when none; never rename it). Several at once add up
into one glow (`Heat:MobNames`, `MobWeights`; the glow is heatMob plus the
picks), and the map card reads "%d mobs" with a row for each (up to
`HeatUI.KEY_MOST`). Hover says "Show on Map" or "Hide from Map", plus
"Kill a few first and it will show here." for a mob with no spot (its eye
dim). A pick goes by itself at the mob's 20th kill on the board
(`ZoneBoard:Unlocked`, the owner asked); heatMob from the Map button stays.
The Map button and an item clear the picks; an eye turned on stops an item;
the Map button pressed again stops only its own mob; Stop Tracking clears
all. A tap sets only the eyes on the rows showing (`ZoneBoardUI:Eyes`, from
Heat's `Changed`), and the heat redraws in slices as before; nothing runs
every frame. Tested in `tools/test_zoneboardheat.lua`. Not yet seen in game.

Right-click to hide (the owner said build it, 2026-11-22, from a mockup
whose words he approved, `previews/farmer-zone-board-hide/`): a right-click
on a FINISH or BEST row opens `ns.HideMenu` with "Take Me There" (picks the
row, then `ZoneBoardUI:Go`) and "Hide from Zone Board"
(`ZoneBoardUI:HideMob`, which calls `ZoneBoard:Skip` and says in chat "%s is
off the Zone Board here. Show Again at the bottom of the board brings it
back."). It is the Skip button's list, this zone only (`zoneBoardSkips`),
never the global hide list (`hiddenSources`), so the mob stays in search,
the Grind tab and loot tables. The foot adds "%d hidden here."
(`ZoneBoard.SkipCount`) and a gold "Show Again" link
(`ZoneBoardUI.ShowAgainLink`) that runs `ZoneBoard:Unskip(zone)`; before
this a skipped mob had no way back. Skip and Unskip now forget BEST's kept
list (`self.worth`), which had kept a skipped mob on BEST until a kill or
scan. Tested in `tools/test_zoneboardhide.lua`. Not yet seen in game.

A mob whose name starts with a quote ("Squealer" Thornmantle, "Pretty
Boy" Duncan) was left off the board as a group row: `Grinding.IsGroup`
read the quote as a small first letter. It now reads the first letter
after any marks (a CurseForge report, 2026-11-25). The Grind tab counts
such a mob as unknown type again too. Tested in `tools/test_zoneboard.lua`
and `tools/test_grinding.lua`.

## Picked pockets on the card

The owner said build it (2026-11-18, from a mockup, after a rogue's pocketed
Forest Mushroom Cap showed only on the Loot tab). Pocket loot still goes to
the Loot tab and session gold (`Tracker:PickedPocket`, `AddHaul`), and now
also onto its mob's open card: `Tracker:NotePocket` counts pockets, coin and
items per mob in `sessionPockets`, `sessionPocketCopper` and
`sessionPocketFrom[item][mob]` (session only, kept by "Keep between
sessions" through `Session.FIELDS`; never rename them). `TrackerUI:PocketLines`
draws "Picked Pockets:" with "N picks, coin" and the items as icons with
plain counts, hover "N from M pockets picked". Never a kill, never a rate,
no loot table click. The drops' icons line carries `more = true` so the card
goes on past it (`DrawCards`). A mob with pockets but no kills has no card;
its pocket loot is on the Loot tab. Tested in `tools/test_pockets.lua`. Not
yet seen in game.

## Gather Route moves on from a distance

The owner asked (2026-11-19): you shouldn't have to stand on a node for the route
to move on, since the minimap shows whether it is up from well away. The stop
the arrow points at (`run.aimed`) now counts as reached within
`GatherRoute.REACH` (30 yards, 50 then 90 since the owner asked 2026-11-26: a node is easy to see that far), once you were farther than that from it since
it was aimed (`run.cameFrom`, `GatherRoute.Reach`), so a stop that comes next
while you already stand near it still needs `ARRIVED` (12). Other stops keep
`ARRIVED`, so passing one on the way doesn't check it. Picking a node of the
same kind within `REACH` of the aimed stop moves it on too
(`PickedNear(spot, fresh, within)`), counted as checked, not picked. No new
settings or words. Tested in `tools/test_gatherroute.lua`.

The arrow follows the plan's pick (the owner's screenshot, 2026-11-26): `Plan`
picks the next stop again as you move (`PickNext`), so the Route list and
minimap could move on while the arrow and the Farm HUD kept `run.aimed`.
`Look` now re-aims when `Plan().nextStop` is not `run.aimed`, and the HUD
reads the plan's stop. Tested in `tools/test_gatherroute.lua` and
`tools/test_farmhud.lua`.

## Gather Route, Route Window and Zone Board on by default

The owner asked (2026-11-18) that Gather Route, Route Window and Zone Board be on for every player, existing ones too. Each now reads on unless saved `false` (`gatherRoute`, `routeWindow`, `zoneBoard`; never rename); ticking clears the key, unticking saves `false`. Players who had ticked one (`true`) keep it; the rest start on. The Route Window still shows only while a route runs, and the Zone Board shows its button on the Kills & Loot bar and its banner at a zone line's 20th kill. Tests that measure chip or bar layout switch the feature off first.

## The swap gem (One Window toggle, 2026-11-19)

The owner asked for a toggle on each window to swap between the one window
and each addon's own windows, and said build it from the mockup
(2026-11-19). A gold gem sits left of the fold gem on every real
Blackthornes window, so the gems run swap, fold, close. On the one window it
shows two panes and splits ("Split Into Own Windows"); on an own window it
shows one pane with a rail line and joins ("Join Into One Window"). Floating
arrows, bars, trackers, the Zone Board and similar pieces get none.

- `UI/SharedWindow.lua` (FILE_VERSION 17 since the fold stopped catching the mouse, the same in all five):
  `SharedWindow.AddSwap(frame, key)` puts the gem on a dressed window's
  trim (so it hides with the trim inside the one window); `key` nil is the
  one window. `SharedWindow.Swap(key, join)` is its click. Split: the
  addon showing is asked its tab, `SetOn(false)` closes the one window,
  then the addon opens on its own on that tab. Join: every addon closes its
  own windows, `SetOn(true)`, then the clicked addon opens in the one
  window on the same tab. In a fight nothing moves; it runs at
  PLAYER_REGEN_ENABLED (`hub.swapAfterFight`).
- Same `oneWindow` / `oneWindowAt` keys, no new setting or key. The "One
  Window:" box reads `On()` as Settings refreshes, so it follows.
- Each host gives three optional calls beside `enter` and `leave`:
  `tab()`, `show(tab)` (opens in the one window or its own as the choice
  now stands, through its Route) and `hide()`. Without them a split falls
  back to `open` and a join to `SharedWindow.Open(key)`, so an older
  copy still works.
- Here: the main window and Settings (`FarmerTabs` in `UI/Main.lua`) carry the join gem.
- Words: the six tooltip strings in every locale (deDE from the mockup).
- Tested in `tools/test_swapgem.lua` (the same in all five) and
  `tools/test_swapwindows.lua` (this addon's windows in the fake game).
  Not yet seen in game.

## Scrambled GUIDs (Forever 1.60.1)

Forever 1.60.1 (a hotfix, announced 2026-11-20) makes GetRealmName, GetRealmID and the C_BattleNet realm fields hand back "" or 0, and scrambles the realm, server and spawn parts of Creature, Vehicle, Pet and GameObject GUIDs (player GUIDs are not named). Every reader of a mob, vendor or trainer ID from a GUID takes any text in parts 2 to 5 (`[^%-]+`), never `%d+`; a new one must too. `Harvest.NpcID` is the one reader here. Old "Name-Realm" goals (`Goals:OldOwner`) can no longer be matched once the realm is blank; nearly all were retagged by GUID long ago. Tested in `tools/test_dungeonloot.lua`.

A respawned mob can carry the guid its last corpse had (a player, 2026-11-22: the kill count stopped on one mob). Opened and area looted corpses are kept by guid for half an hour (`Harvest.opened`, `shown`, `Tracker.corpses`, `areaLooted`), so every later kill of that mob was taken for the old corpse opened again. Now `Harvest:NoteUnit` lets a remembered guid go when the client says that unit is alive (`Harvest.AliveNow`, `Harvest:Reborn`, `Tracker:Remembers`, `Tracker:Reborn`): a corpse is never alive, so the next opening is a new kill. Session memory only. Tested in `tools/test_respawnguid.lua`.

## The tooltip block (shared item tooltip lines)

The owner said build it (2026-11-21, from the UI pass mockup), in Farmer, Tradeskills, Equipment and Butler. Every Blackthornes line on an item tooltip goes on in one block: a blank row with a thin gold line of our own on it (a texture, hidden when the tooltip clears), then each line as a yellow name ending ":" on the left and a white answer on the right, no blank rows between addons, "Hold Shift for more." last and once. `UI/TooltipBlock.lua` is the same file in the four (FILE_VERSION 2; a fix belongs in all four). `_G.BlackthornesTooltipBlock` holds the parts and the one hook (the item post call, else OnTooltipSetItem on GameTooltip, ItemRefTooltip and the shopping tooltips); the newest copy's writer wins. Each addon works out its own lines and hands them over with `TooltipBlock:Provide(part, section, order, fn)`, `fn(tooltip, data)` returning lines and whether one was held for Shift; it no longer writes item lines itself.

Order: price (Tradeskills `Tradeskills:price` 1, Butler vendor prices `Butler:price` 2), source (Farmer `Farmer:source` 1 "Farm At:", Equipment `Equipment:source` 2 "Drops From:"), advice (Equipment `Equipment:advice` 1 "For <spec>:", "For <alt>:", "Best Enchant:", "Weapon Master:", the suffix name or "Random Roll:", "Crafting:"; Butler `Butler:advice` 2 "Butler Says:"), holders (Butler `Butler:holders` 1 "You Have:", "Your Characters:"). Tradeskills maps its line names to the block's at write time (`ItemTooltip.BLOCK_LABELS`), so other windows keep "Demand" and the like; the stack count is read from the tooltip owner's bag slot. Pets' taming lines, Farmer's kill lines and Tradeskills' enchant spell lines are not item tooltips and are left alone. Tested in each addon's `tools/test_tooltipblock.lua`.

Shift lines open at the bottom (the owner said build it, 2026-11-26, Tradeskills idea 8, a player asked). A line that shows only because Shift is held carries `shift = true`; the board writes every other line first, then a second blank row with its own thin gold line (`shared.shiftRules`, hidden on clear and at each write), then the Shift lines, each group in the block's order. Holding Shift adds to the bottom and nothing above moves. Each line keeps its Off, Shift or Always choice; a line on Always never gets `shift`. Detail lines that show only while Shift is held whatever the choice (Tradeskills' crate extras, Average Paid, Used In recipes) are always `shift`. The hook on OnTooltipCleared calls the newest copy's `Forget` (`shared.handlers.Forget`). No setting of its own: the hint shows only while a line is on Shift, so setting every line to Off or Always on the Tooltips page takes it away.
## Panel Style (Borderless)

The owner said build it (2026-11-21, from the mockup
`Docs/mockups/ui-pass-3-quest-list-look.html` in the project files, Farmer
first; Equipment's and Pets' trackers only after he tries this) and
approved the words: "Panel Style:" on the WINDOWS page under Snap Panels,
Boxed (the default) or Borderless, with the line "Kills & Loot and
Goals as plain text under the game's quest list." Saved account wide as
`panelStyle` ("boxed" or "quest"; nil reads as boxed), never rename it.
`UI/PanelStyle.lua` (a new file in the TOC).

Borderless, for Kills & Loot and the goals panel:

- The box goes: every piece of glass is clear (`TrackerUI.glassBare`,
  `SeeThrough` state `bare` for "goals"; floors such as the open card's
  gold are ignored), and the rim, the header's fill, stripe, glow and
  sheen, the rule and the tabs' edges are hidden (`PanelStyle.Chrome`
  takes the header's textures right after `Theme.HouseHeader`, before its
  words; only what was showing comes back). Cards lose their edges and
  glow; the live row keeps its gold left edge. The edge glow's rest is set
  to false, so `Motion:Open`, `TrackerFX:Flare` and `GoalsUI:Flare` skip
  it, and is put back on Boxed.
- Every word keeps a black shadow; lines made later too.
- The heading is the game's yellow (`PanelStyle.YELLOW`) with a thin
  yellow line under it.
- The fold and close gems, Sort, Clear and Zone Board (and the goals
  count chip and Set another) show only while the mouse is on the panel
  (SetAlpha, a 0.1 second look while the panel shows). The Open button is
  a secure button and is left alone.
- Icons, bars, glows on rows and cheers are unchanged.
- Transparent (see "The see-through panel") does nothing while it is on;
  its saved levels stay and come back with Boxed.

Where they sit: Kills & Loot still at its first spot (`TrackerUI:AtFirstSpot`,
the defaults 8, -190 from TOPLEFT, never dragged or put back with Reset
Spot) and with no spot picked for groups goes under the game's quest list,
its right edge on the list's (`PanelStyle:PlaceUnderQuestList`). The goals
panel docks under it as before; with Kills & Loot hidden and the goals
panel never dragged, it takes that spot instead, so the column closes up.
A dragged panel keeps its own spot. The quest list
(`ObjectiveTrackerFrame`, `QuestWatchFrame`, `WatchFrame`) is only read
inside a pcall, never moved, hidden, hooked or changed:
`PanelStyle.QuestListEdge` takes the lowest frame showing inside it (three
levels down), else its top while it shows nothing. A follower reads it
once a second while the style is on and a panel shows, and places the
panels again only when it moved; nothing is placed mid-drag. Boxed puts
every piece back. Tested in `tools/test_panelstyle.lua`. Not yet seen in
game.

### Borderless Zone Board and mini panel (2026-12-08)

The owner said build it as the new default, from the mockup
`Docs/mockups/farmer-borderless-panels/` in the project files. The Zone
Board and the Grind to 60 mini panel are bare unless the player picked
Boxed: `PanelStyle.BARE_FIRST` and `PanelStyle:IsBare(id)`, where nil or
"quest" means bare for those two and only a saved "boxed" keeps the box.
Kills & Loot and Goals keep nil as boxed. Nothing writes `panelStyle`.
No new words, no new saved keys. The Panel Style menu still reads Boxed
while nothing is saved (it shows Kills & Loot's look).

- Both register with `PanelStyle:Register` ("zoneboard", "levelup") and
  are in `COVERS`, so `SeeThrough:Bare` clears all their glass and gives
  the words the over-the-world look. Button faces are added with
  `SeeThrough:AddGlass(id, texture, floor, true)` (`keepBare`): whole while
  bare, as they show only under the mouse then.
- Zone Board chrome: the frame's regions right after `Titanforged:Dress`
  (or the Blizzard style's), the trim's corners and glint, the plate and
  the Show More strip's gold line. Tabs drawn bare by
  `ZoneBoardUI:PaintTabs` (no fills, no gold line, sized to their words,
  picked one `PanelStyle.YELLOW`, the other `mutedSeeThrough`), again
  after every `Draw`; Boxed runs `strip:Relayout()`. The yellow line sits
  under the tab strip (`lineAnchor`, `lineY`). Rings get a dark
  `HudDisc` track (`ZoneBoardUI.Track`, `TRACK_ALPHA`).
- Mini panel chrome: the frame's fill, edge and glow, the header's
  textures. The lead loses its glass and gold edge, "Kill Now:" turns
  yellow and its bar's track goes dark (`LevelUpMini:PaintLead`).
- Under the mouse (PanelStyle's 0.1 s look): close and fold gems, the
  buttons, the ticks, Show Again, Show More, eyes and the size grip on the
  Zone Board; Grind Style, See-Through, the fold gem, the switch, the two
  buttons, eyes and both grips on the mini panel. `reach = true` makes a
  button past the edge (a grip) count as the panel. Only the row under the
  mouse gets glass (`Stripe` reads `rawget(row, "hover")`).
- `PanelStyle:Apply` touches the edge glow only for a panel that has one
  (`rawget(frame, "haloTextures")`).

Tested in `tools/test_borderlesspanels.lua`; the older suites for the boxed
look pick "boxed" first.

A pick on the See-Through row (Settings > Panels) of a panel bare by
default gives that panel its box back at the level picked (a player's
report, 2026-12-10: the Zone Board's row did nothing).
`SeeThrough:Set` calls `PanelStyle:KeepBox(id)`, saved account wide as
`panelBoxed` (a table of ids, nil when empty; never rename it). A later
Panel Style pick clears it, so the last pick wins. Set Default clears it
too. Tested in `tools/test_zoneboardseethroughrow.lua`.

The Panel Style menu reads Blackthornes or Transparent (the owner,
2026-12-10: "Quest List" was confusing). Settings takes the words from
`PanelStyle.Names()`, so they live in one place; guarded by
`tools/test_panelstylewords.lua`.

### Borderless route window (2026-12-08)

The owner asked the same day for the Gather Route window
(`UI/RouteWindow.lua`, see-through id "route") to match. It is in
`BARE_FIRST` and `COVERS` and registers as "route". Chrome is the frame's
regions after the dress, the trim's and its plate, as on the Zone Board.
It has no heading, so `Register` takes `noLine = true` and draws no
yellow line. Row stripes, lines and the gold edge are see-through glass,
so `SeeThrough:Bare` clears them and a redraw keeps them clear. Under the
mouse: the close, fold and lock gems, the size grip, Leveling Mode, Skip
Stop and Stop. No new words or saved keys. Tested in
`tools/test_borderlessroute.lua`.

## The window key (2026-11-21)

The owner said build it (UI pass, keys and Options line): every addon has
one entry on the game's Key Bindings page, "Open or close the window", under
its own header. It is the first binding in `Bindings.xml`
(`<ADDON>_TOGGLE`, the header moved onto it) and runs `UI:Toggle()`, the
same call as the slash command on its own, so with the one window on it
opens or closes this addon's tab. No key is set for the player. The words
are Tradeskills' (`BLACKTHORNESTS_TOGGLE`), the same in six languages.
Tested in `tools/test_windowkey.lua`.
## Warm glass (2026-11-21)

The owner said build it from the UI pass mockup (ui-pass-1-warm-glass): the
house palette moved from blue-black to warm brown-black in every addon's
`UI/Theme.lua`, the same values in all five. `panel` #1A1611, `glass`
#17130E, `glassAlt` and `well` #0F0C08, `glassHover` #201A12, `border`
#4A3C24 (row lines at 0.6), `borderLit` #6B5A3A, `window`, `header` and
the old `row` keys warmed to match; `glassActive` #241F14 is unchanged.
Plain text (`text`) is white, `muted` #9B927C and `dim` #7A715E, and
`ns.COLORS.muted` and `text` follow. A new key, `heading` (#FFD100, the
game's yellow), colours column headings; the heading that sorts the list
is `text` (white) with its arrow. Gold rim, buttons and gems are untouched,
and so are the Blizzard window style (`UI/BlizzardLook.lua`) and the shared
files' fallback palettes. New lists use these keys, never numbers.
## Item rows answer the game's clicks

The owner said build it (2026-11-21, from the UI pass mockup 5): every item
row answers the clicks the game's bags do. `Widgets.ItemClick(itemID, link)`
in `UI/Widgets.lua` (the same helper in all five addons): Shift-click
(`IsModifiedClick("CHATLINK")`) puts the link in the chat box only while one
is open (`Widgets.ChatBoxOpen`), so a row's own Shift job still runs when it
is shut; Ctrl-click (`DRESSUP`) tries gear on, by `item:ID` while the item
loads. The game's `HandleModifiedItemClick` does the work where it is there,
else `ChatEdit_InsertLink` / `DressUpItemLink`, all in pcall.
`Widgets.ItemLink` and `Widgets.ItemTooltip(owner, id, link)` go with it.
`CreateRowList` takes `itemOf(data) -> itemID, link`, checked on a left click
before `onClick`. Here: the search window's item bands (with the game's
tooltip on hover), the Loot Table, the Kills & Loot panel's Loot tab lines
and loot icons (game tooltip on both), goal cards (Shift with the chat box
shut still aims the arrow) and the hidden list. The loot feed is left alone:
its rows let clicks through to the world. Tested in `tools/test_itemclicks.lua`.

## Grind to 60 (taken out)

A test feature built 2026-11-22: a path of grind camps from level 1 to 60
on the Grind tab, ticked on from an EXPERIMENTAL Settings page. The owner
said remove it (2026-11-27). Gone with it: `Logic/GrindTo60.lua`,
`UI/GrindTo60.lua`, the GRIND TO 60 chip and its tag, the EXPERIMENTAL
page (ten pages again; a save left on it opens the first page through
`SettingsUI.OLD_PAGES`), Home's Level Up card, the elite hook in
`Harvest:NoteUnit` and the extra lines `HideMenu:Open` could take.

Saves may still hold `grindTo60`, `grindTo60View`, `grindTo60Pick`,
`grindTo60Areas`, `grindTo60Mobs` and `grindElites`. Nothing reads them
and nothing deletes them; never reuse those names for something else. A
mob hidden from the path is still on Farmer's hide list, and `/farm hidden`
shows it again. Do not build it again unless the owner asks.

The owner asked for it again in a new form (2026-12-01): see "Grind to 60
on the Zone Board". That one has its own keys (`grindPlan*`); the old ones
above are still never read.

## Near my level on Rankings

The owner said build it (2026-11-23, from a mockup): a "Near my level" tick
box on the Rankings tab, after "Vendor prices only", and "Near My Level:" on
Settings' Farmer UI page. Ticked, the tab's board (`Rankings:Build`) keeps only
mobs from `Rankings.NEAR_BELOW` (3) levels under the character to
`NEAR_ABOVE` (2) over: Your Kills, Estimates and Not Ranked Yet alike, ranks
counted from #1 inside the band. A mob stays when any level it was met at is
in the band (`entry.minLevel`, `entry.maxLevel` from `Rankings:LevelFor`); one
with no level is left out. A level the client won't read filters nothing.
`PLAYER_LEVEL_UP` redraws the tab. Off unless ticked, kept in
`rankingsNearLevel` (account wide, never rename it). `/farm rankings level
[on|off]`. The rank-up pop-up and the top 15 after a scan rank every level, so
`outsideVersion` does not move. Tested in `tools/test_rankingslevel.lua`.

## The Farm HUD

A player asked, the owner said build it (2026-11-26, from the mockup
`farmer-improve-5-farm-hud`, whose words he approved): a see-through ring
in the middle of the screen with your own saved herb, ore and fishing spots
around you. `UI/FarmHUD.lua`, art from `tools/make_hud_art.py`
(`Media/Frame/Hud*.tga`; rerun the script, never edit the TGAs).

- A flat picture on the screen (strata BACKGROUND, so windows draw over
  it). Nothing is drawn in the world. North is up; the gold arrow turns
  with `GetPlayerFacing`. The rim is `FarmHUD.REACH` (250) yards.
- Spots come from `MapMarkers:SpotsOn`, so My Professions Only counts. The
  nearest `MAX_DOTS` (60).
- Hollow until seen up (the owner, 2026-11-26): a dot fills only when the node
  you face (`softinteract`, a GameObject, `PLAYER_SOFT_INTERACT_CHANGED`)
  has the name of a saved spot within `SEEN_YARDS` (40) of you
  (`FarmHUD:NoteFacing`, `FarmHUD.seen[spot]`, this session only). It
  stays filled until you gather it (`spot.last` newer) or `SEEN_FOR` (15
  minutes) passes (`FarmHUD.IsUp`). A grow-back time alone never fills it.
  The game picks the node you face only when soft targeting is on, which
  Sparkles turns on.
- The Gather Route's next stop (`GatherRoute:Plan().nextStop`, the one the
  Route list and minimap show; `run.aimed` only if the plan has none; the
  plan can move on by itself before the aimed stop is reached) gets a gold dotted
  line and "Name, N yards", held to the rim when it is past it.
- Turn With You (the owner, 2026-11-26): `farmHudTurn` (true only when on; never
  rename), the Map page row "Farm HUD Turns With You:" and `/farm hud turn
  on|off`. On, `FarmHUD.Offset` turns each spot by `GetPlayerFacing` as the
  turning minimap does, the arrow stays up and N moves round the rim
  (`PlaceNorth`). Off, north stays up. The turn goes on every frame
  (`FarmHUD:Spin`, only past `TURN_MOVE`), moving the dots `Draw` kept
  unturned in `FarmHUD.placed` and `.route`; finding spots stays at `STEP`
  (the owner: at 5 looks a second it jumped as you turned).
- Off unless turned on: `farmHud` (true only when on) and `farmHudSize`
  (nil is Medium; Small 300, Medium 420, Large 560 pixels). Never rename
  either. Map page rows "Farm HUD:" and "Farm HUD Size:", `/farm hud
  [on|off|size small|medium|large]`, and the key
  `BLACKTHORNESFARMER_HUD` in `Bindings.xml` ("Show or Hide Farm HUD").
- Clicks go through it; only its red close gem on the rim takes a click,
  and turns it off. It hides in a fight (`PLAYER_REGEN_DISABLED`) and inside
  dungeons and raids (`IsInInstance`).
- Speed: nothing is built or run while it is off or hidden (its OnUpdate is
  on its own frame). Each 0.2 second step builds a key from where you stand
  and face, the spots version, the kinds shown, the aimed stop and a 5
  second clock tick; a step with the same key does nothing. The list of
  near spots is made again only after a 40 yard move or a change to the
  spots.
- Restore Defaults puts both keys back (`SettingsUI.SETTING_KEYS`).
- Tested in `tools/test_farmhud.lua`. Not yet seen in game.

## Restore Defaults (Farmer Settings: Set Default)

The owner said build it, 2026-11-23 (a player asked how to reset settings),
in all five addons, from `Docs/mockups/restore-defaults.html` in the project
files. A row on the ALL ADDONS page under Window Locations (renamed from
Window Spots the same day): "Farmer Settings:" with Set Default. The first
click turns the words red and says Confirm; a second within
`SettingsUI.CONFIRM_WAIT` (4 s) runs `SettingsUI:RestoreDefaults()`.

It puts back every key in `SettingsUI.SETTING_KEYS` (to `ns.DEFAULTS[key]`,
else nil), turns the loot beacon and Count Bank off through their own code
first (the beacon changes game values), sets `settingsRestored` and reloads
the interface; `SettingsUI:SayRestored()` at login prints "Every Farmer
setting is back to how it started." once and clears it. Never touched: any
data, window spots and sizes' spots, and the ALL ADDONS choices (text size,
window style, effects, mute, combined buttons, One Window, sister note),
since those are shared by all five. `tools/test_restoredefaults.lua` clicks
every Settings control twice and fails if one writes a key that is neither
in `SETTING_KEYS` nor in its kept list: a new setting must join the list.

The "Arrow:" pick (`arrowBy`) is on the list (bug pass, 2026-12-14): it
shows only with TomTom or Polestar installed, so the sweep never clicked
it, and Set Default put `useTomTom` back while the pick kept Blackthornes'
arrow. The test fakes TomTom and Polestar and clicks the ALL ADDONS rows
too; a row there that Farmer keeps in its own save is a Farmer setting
unless it is one of the shared choices (What's New's two switches join
the kept list).

## The step box (Your Way There, 2026-11-24)

The owner said build it, from the mockup `Docs/mockups/way-there-step-box.html`
(project files). `UI/TravelCard.lua` (the same file in all five) is no longer
a window of every step: it is one small row with the step you are on, its
small line with how far (the arrow's `state.note`), and "Step 2 of 4 · About
10 minutes". A small dial at the row's end uses the arrow's own art
(`Media/Arrow/Blade`, frame by `state.turn`); with no way to point (mode
`trip`: a Hearthstone or a ride) it shows a still gold dot. Stop and Show on
Map show while the mouse is on it.

It hangs under `Travel.Host.Hang()` when that frame shows (Equipment's small
panel, as wide as it, no gem of its own), else under `Travel.Host.Dial()`'s
`dial` (the arrow module: `frame` and `dial`), else where it was dragged
(`travelCardX`/`travelCardY`, never rename) or on the right shelf; the red
close gem sits in its corner whenever it is not under a panel (the owner
asked). The gem hides it for this place only. Always see-through (the owner
asked): glass at `GLASS_CLEAR`, solid on the mouse, every word outlined and
shadowed. While it shows, each arrow's `ArrowUI.Words` asks
`TravelCard:Words(state)` and keeps only its name. `travelCardScale` is no
longer read (left in saves). Tested in `tools/test_stepbox.lua` (the same in
all five). Not yet seen in game.

## Tab switch speed (2026-11-25)

The owner felt a hitch on each tab switch. Measured in the fake game with the
shipped drop data: Rankings priced 11,417 drops a draw for 2,029 items, the
Grind tab sorted all 4,269 mob spots again, and the empty Search tab walked
every spot for its "Good at level" picks. Now:

- `UI:ShowTab` and `Rankings:Build` each hold a `Value:BeginPass`, always
  ended (pcall). Inside a pass `Value:UnitPrice` and `Value:WorthOf` work
  each item out once. Nothing is kept past the pass, so a new price shows
  at the next draw.
- Kept for each layout of `DB:ByName` (a source added or the hide list
  moved lays it out again): `Value:RatedRows(mob)` (the rows
  `FromDatabase` prices) and `Rankings:Spot`.
- `Grinding:SortedMobs()` is kept with the `Grinding:Mobs()` list it came
  from; `DB:CountSources()` with `DB.changes`.
- `Search:ForLevel` is kept until the level, `DB.changes`,
  `DB.hiddenVersion`, Hide skinning or the `Spots.Skills` table moves.

Tested in `tools/test_tabswitch.lua`.

## Smoother kills and the hand-drawn scroll bar (2026-11-26)

The owner said yes to both mockups (farmer-improve-6 and -7). No new
words, settings or saved keys.

- **Each mob's line is kept** (`Tracker:KeptSummary`, `summaryKept`, in
  memory only). `SessionMobs` keeps each line's summary with what it was
  worked out from: the tally table, kills, this session's kills, how many
  drops and places and their counts, `DB.hiddenVersion` with Hide
  Skinning, `looksVersion` and `iconsVersion` (bumped in `FillIcon` when an
  icon arrives, since it decides which suffix stands in). Any of them
  changing works the line out again; drops and places only add up, so a
  kill or a late drop is always seen. The summaries it hands out are
  shared: read them, never change them (`LootTable` builds its own).
  `Reset` clears them. Fake game, 60 kinds of mob: about 268 KB and 3.1 ms
  a kill down to 6 KB and 1.4 ms. Tested in `tools/test_perf.lua`.
- **A pack of nameplates** (`NodeSparkle:OnPlateAdded`): the first plate in
  a frame looks at once, so nothing flashes; the rest share one more look
  on the next frame. With no `C_Timer` every plate looks for itself.
  Tested in `tools/test_nodesparkle.lua`.
- **The minimap key is numbers** (`MapMarkers:MinimapKey(into)` fills a
  kept table, `MapMarkers.SameMinimapKey` compares it): standing still
  builds no text and no table. Tested in `tools/test_markers.lua`.
- **The hand-drawn scroll bar**: `UI/Widgets.lua`'s `CreateScrollbar` is
  Butler's, word for word (a Frame, not the game's Slider, which runs
  backward on Forever), and `Widgets.CreateScrollbar` is public. The lists
  hear the player's moves through `scrollbar.onValueChanged`; `SetValue`
  from code says nothing. The Export box wears it too (`UI/Export.lua`),
  hidden when the text fits. Tested in `tools/test_scrollbar.lua`.

## Look choices (Font, Colors, Fold Gem, 2026-11-26)

The owner said build it (Equipment improvement idea 9, words from its
mockup). Three rows on the All Addons page of every addon, picked once for
all five: "Font:" House (the game's own, as before), Game (the game's plain
chat font) or Clear (Liberation Sans, SIL Open Font License 1.1, shipped
unchanged in `Media/Fonts` with its license; Chinese and Korean clients
draw the house font for it, since it has no such letters); "Colors:" Warm
(as before) or Darker (the warm tint taken out of the glass, gold kept);
"Fold Gem:" Round Button (as before) or Small Bar (badge, title and the
window's small number, along the window's top right corner).

The logic is in `UI/SharedChoices.lua` (the same in all five): `Look`,
`SetLook`, `Drawn`, `NeedsReload`, `FontPath`, `Recolor`. Picks are kept in
every loaded addon's save as `lookChoices = { font, colors, fold, at }`
(never rename it), the newest `at` winning, and Restore Defaults leaves it.
Font and Colors are read once, the first time the addon draws after its
save is in, so they wait for /reload (Settings shows Reload). `Theme.FONT`
is looked up as read (`Theme.Font()`), and `Theme.Unpack`/`Theme.Font` put
Darker into the palette in place, once. The fold pick counts from the next
fold (`FoldWindow.Style`, `FoldWindow.Bar`, `FoldWindow.FitBar`). Font names
use the keys `House##font`, `Game##font`, `Clear##font`, since "Clear" is a
button's word elsewhere. Tested in `tools/test_housekit.lua` and
`tools/test_foldwindow.lua`. Not yet seen in game.

Blue (2026-11-28): a player asked for the old blue look back, and the owner
said build it from `Docs/mockups/blue-colors-choice.html` in the project
files, with its words. "Colors:" now steps Warm, Darker, Blue; Warm stays
the default. `Shared.BLUE` is the cool blue grey every addon drew before
the warm look went in on 2026-11-21 (read from Theme.lua's history), and it
also recolors `border`, `borderLit`, `muted` and `dim`; the gold, white
text and yellow headings stay. `Shared.PALETTES` maps each pick to its
palette for `Recolor`. The pick's name uses the key `Blue##colors`, since
"Blue" is a word elsewhere. No new save key. Tested in
`tools/test_housekit.lua`. Not yet seen in game.

## Slim Bar for Kills & Loot (2026-11-26)

The owner said build it from the mockup
`Docs/mockups/farmer-improve-1-slim-bar.html` in the project files, and
approved its words. Under "Kills and Loot Size:" on the WINDOWS page, a
choice of Full Panel (the default) or Slim Bar, with the line "One line
with your gold per hour. Put your mouse on it to see the whole list."
Saved account wide as `trackerSlimBar` (true, or nil for Full Panel),
never rename it; it is in `SettingsUI.SETTING_KEYS`. `UI/SlimBar.lua`
(a new file in the TOC, after `UI/Tracker.lua`).

- Slim Bar is the panel's own frame folded to its title line
  (`SlimBar.HEIGHT`, 28): the gold coin, "%s an hour" (once
  `TrackerUI:PerHour` has one), "%s this run", kills and the clock. So it
  keeps the panel's spot, drags, group dodge, Snap Panels, the goals
  docked under it, Transparent and Panel Style with no code of its own.
  `TrackerUI:Redraw` asks `SlimBar:Folded()` after the round-button
  check and calls `SlimBar:Draw`; open, `SlimBar:Open` puts the bar's
  words on the title line before the panel draws, and Full Panel runs
  `SlimBar:Restore`.
- The numbers are read only when the panel redraws (`ReadNumbers`, inside
  `Value:BeginPass`). A watcher on the panel (only while Slim Bar is on and
  the panel shows) writes the clock once a second (`SlimBar:Tick`, only
  the title's words, never a price) and looks for the mouse every 0.1
  second (`SlimBar:Look`): on the panel the list opens, off it for
  `CLOSE_WAIT` (0.4 s) it folds, never mid-drag or while the right-click
  menu is open. The bar only grows wider during a session (`wide`), so the
  clock never makes it jump.
- A left click on the title line keeps the list open until the next
  (`pinned`); while only the mouse holds it, the second line says "Click
  the bar to keep the list open." A drag is not a click. A right-click
  opens Sort's orders, then Zone Board while it is ticked (`RowMenu`).
  Clear stays on the toolbar, with its Confirm.
- A green or better drop (`TrackerFX.QualityOf`) shows on the bar for
  `FLASH` (5) seconds: icon, name in its colour, worth of one, "from %s".
  Drops made while the list is open are not shown after.
- Farmer's own minimap button now says "Middle-click for Kills & Loot."
  With nothing to bring back and Slim Bar on, middle-click keeps the list
  open or lets it fold (`UI:BringBackPanels`). The shared button's
  tooltip is the shared file's and was left alone.
- The fake game's frames have `HookScript` now, as the game's do.
- Tested in `tools/test_slimbar.lua`. Not yet seen in game.
- With the session timer started, "this run" and the kills are the timer's
  (`SessionTimer:Gained`), as the clock and the gold an hour already were
  (bug pass, 2026-12-14; `tools/test_runnumbers.lua`).

## The run graph and a Run Recap that stays (2026-11-26)

The owner said build it from the mockup
`Docs/mockups/farmer-improve-4-run-graph-and-recap.html` in the project
files, and approved its words.

- **The run graph** (`UI/RunGraph.lua`, a new file in the TOC after
  `UI/SlimBar.lua`): a strip under the title bar (under the session
  timer's strip), `RunGraph.HEIGHT` tall, with gold an hour as the big
  number ("%s an hour"), "%d%% over your usual here" or "under", and a
  small graph: the line is gold an hour over the last `WINDOW` (10
  minutes) at each point, a gold wash under it, a dashed line for your
  usual here, a green dot for each green or better drop
  (`SlimBar.BestNew`), and "Start", "- - your usual here" and "%d min"
  under it. `TrackerUI:PlaceTimer` lays it out and `Top()` counts
  `graphHeight`. Shown only while "Run Graph:" (Kills page, under Pause
  When Away) is ticked (`runGraph`, false when off, never rename it), the
  panel knows its gold an hour, and not in Slim Bar, Borderless or
  while folded.
- Points come from the panel's own numbers (`RunGraph.Read`: the panel's
  value and clock, or the session timer's run while it is on), taken in
  `TrackerUI:Redraw` at most once a minute, never on a timer. A drop in
  value or clock (a Clear) starts the run again. The lines move only when
  a point is added or the width changes (`RunGraph.drawn`).
- **Your usual here:** each minute between points (gaps over `GAP`, 10
  minutes, left out) adds its seconds and copper to the zone
  (`GetRealZoneText`, in a pcall), account wide in `zonePace[zone] = { s,
  c }` (never rename it). This session's share is kept apart in memory, so
  the usual is the play before it, shown after `USUAL_AFTER` (20 minutes)
  there.
- **The Run Recap** (`UI/Recap.lua`): how long and where on top ("%s in
  %s", with "(up %d%%)" or "(usual %s)"), then made, an hour and kills as
  three big numbers, then the run's best drop first and the next by what
  they came to (`Moments.TopItems`, `RECAP_ITEMS` 3, with "x46"), "Coin
  and everything else" for the rest, Time paused, the lucky line, and a
  Close button with Save This Farm left of it while Saved Farms is on.
  The fold gem is hidden; the close gem closes it. `Moments` keeps
  `run.items` and `run.zones` for it; a recap saved before them shows
  its best drop.
- "Run Recap Stays:" (Kills page) is on unless unticked (`recapStays`,
  false when off, never rename it): no countdown, it stays until closed.
  Unticked, it fades after `HOLD` as before. A saved spot for the recap is
  left to the Move Windows work.
- Tested in `tools/test_rungraph.lua` and `tools/test_moments.lua`. Not
  yet seen in game.

## Move Windows (2026-11-26)

The owner said yes to the mockup (`Docs/mockups/farmer-improve-3-move-windows.html`
in the project files) on 2026-11-26. `UI/MoveWindows.lua` shows a stand-in box
for each Farmer piece at once (Goal Arrow, Notes, Run Recap, Rank Up, Kills &
Loot, Goals, Loot Feed, Fishing Panel, Zone Board, XP Bar), even ones hidden
now. Opened by "Move Windows:" Move at the top of the WINDOWS page and by
`/farm move`; Escape or Done closes it, it won't open in a fight and a fight
closes it.

- Each drop saves at once in the key the piece already uses when dragged by
  itself (`lootFeedX/Y`, `rankUpX/Y`, `goalsX/Y`, `arrowX/Y` (its middle),
  `xpBarPoint/RelPoint/X/Y`, Kills & Loot through `TrackerUI:SavePosition`,
  `windowSpots["farmer.fishingpanel"]` and the Zone Board's `SPOT_KEY`).
  Boxes never dropped save nothing.
- New spots, never rename: `windowSpots["farmer.recap"]` (Run Recap's top
  left, read first by `RecapUI:Place`) and `windowSpots["shared.notice"]`
  (the middle of the note stack's top, read by `Notice.Spot` in
  `UI/Notice.lua`; while set, the stack leaves the top shelf). Both are
  screen pixels like every window spot and go with Window Locations: Set
  Default.
- Boxes snap to the screen's middle lines and each other's edges within
  `MoveWindows.SNAP` (12) and stay on screen (`MoveWindows.Snap`).
- Put Everything Back is a Confirm button that runs
  `SettingsUI:ResetAllWindows`, then lays the boxes again.
- `UI/Notice.lua` is shared by all five addons. The other four still need
  the `Notice.Spot` change; until then a note from them lays the stack out
  on the top shelf again. `UI/SharedWindow.lua` is not changed.
- Tested in `tools/test_movewindows.lua`.
## The Home tab (taken out)

Taken out 2026-11-27: the owner didn't care for it. `UI/Home.lua`,
`tools/test_home.lua`, its strings in five languages and
`Rankings.nearForNow` are gone. The window opens on Search again (the
default `lastTab` is "search"); a save left on "home" opens on Search, and
nothing saved is changed. The notes below are how it worked.

The owner said build it from a mockup whose words he approved
(`Docs/mockups/farmer-improve-2-home-tab` in the project files).
`UI/Home.lua` (`ns.HomeUI`) is the first tab (`key = "home"` in Main's
`TABS`): a search box ("Type an item, a mob or a zone", Enter or Search runs
`UI:Search`), up to six cards and two boxes.

- Cards (`HomeUI.Cards`, `HomeUI.GO`): Find an Item (Search, box focused),
  Best Mobs for Me (Rankings with Near My Level ticked for this session
  only: `Rankings.nearForNow`, never saved; the box or `/farm rankings
  level` takes it back), Gather (Grind on your best of Herbalism, Mining,
  Skinning; hidden when the client says you have none), Fish (Grind's Fish
  page; only with Fishing), Repeat a Farm (Farms tab; only with Saved Farms
  on). Level Up went with Grind to 60 (2026-11-27).
  Picking a page writes `grindGives`, as the chips do.
- HERE (`HomeUI.Here`): the Zone Board's list for the zone you stand in
  (`ZoneBoard:List`, `:Rows`, `:Best`; read even with the Zone Board off):
  Best mob with worth a kill, mobs under 20 kills (Zone Board button only
  while it is on), and your herb and vein spots on this map (Show Route
  only while the Gather Route is on: opens Grind on the page you have most
  spots for and starts the route; Route Mode is left as it is). While the
  list is still being laid out Home looks again `WAIT` seconds later, at
  most `WAIT_TRIES` times.
- LAST RUN (`HomeUI.LastRun`): the newer of your newest saved farm run
  (`SavedFarms:LastFarm`, with Best drop, Where and Do It Again, which runs
  `SavedFarms:Start`) and your newest finished Stats session of at least
  `Stats.SESSION_MIN` (gold and gold an hour only).
- New saves start on Home: the default `lastTab` is "home" (Core/Init.lua).
  A save from before keeps the tab it had, so existing players open as
  before. Home draws when it opens; nothing on it runs on a timer.
- Tested in `tools/test_home.lua`. Not yet seen in game.

## Names as you type (2026-11-26)

The owner said build it (Farmer improvement #8, "search in your
language", mockup Docs/mockups/farmer-improve-8 in the project files). The
search already matched the client's item and zone names (see "German and
other language clients"); what was missing was a way to see that. Under
the Search tab's box (and Home's, until it was taken out), the best eight items, mobs and zones
that match what you typed show as you type, tagged "Item", "Mob, <zone>"
or "Zone", with "Arrow keys pick a line, Enter opens it." under them.

- `Search:Suggest(query, max)` (Logic/Search.lua) finds them from
  `Search:SuggestIndex()`, every item, mob and zone name in the data and
  your own finds, built once a data version (`FoundVersion` plus
  `DB.hiddenVersion`) and kept for the session; nothing is saved. An item
  answers to the client's name (shown), the English name and its aliases;
  a zone to its shown and English names. A hidden item or mob is never
  offered. Two letters start it (`SUGGEST_LEAST`); a name that starts
  with the word comes first, then a word inside it, then anywhere.
- `UI/SearchSuggest.lua` draws it (`SuggestUI:Attach(holder, onPick)`):
  dark glass lines, item icons in their rarity colour. Arrow keys pick,
  Enter or a click opens (the box takes the name and searches it); Enter
  with none picked does what it did before. It closes on a pick, Escape,
  an empty box, focus lost (unless the mouse is on it) or its view
  hiding. Drawn only when the typed word changes; nothing on a timer.
- "Names As You Type:" on the Panels page under FARMER UI,
  `searchNames` (false when off, nil on; never rename it), in
  `SETTING_KEYS` for Set Default.
- Mob names stay as the data has them (English) plus the names your own
  loot records keep (the client's).
- Tested in `tools/test_searchsuggest.lua`. Not yet seen in game.

## The Rankings board over a few frames (2026-11-26)

The owner: the game still stood still for a moment when the Rankings tab
opened. The board prices every drop of every rated mob (about 3,000 mobs
with the shipped data), and the first asking of a session reads each
item's tooltip for its vendor price. In the fake game with the shipped
data, opening the tab held one frame for about 76 ms; now about 10 ms,
and no frame of the build runs past about 14 ms.

- `Rankings:BuildSoon(done, each)` (`Logic/Rankings.lua`) builds the same
  board as `Rankings:Build` a slice a frame: `SLICE_MS` (5) by
  `debugprofilestop`, or `SLICE_MOBS` (60) a slice with no clock. The
  first slice runs at once, so a short board is ready before it returns.
  Asking again drops the build under way. With no `C_Timer.After` it is
  `Build`, at once. `Build` is split into `Names`, `AddTo` and `Finish`
  and gives what it always gave.
- `RankingsUI:Render` draws the board kept from last time at once when the
  tab opens or a chip is picked, then asks for a new one. When the new
  rows would draw the same (`RankingsUI.SameRows`) nothing is drawn again,
  so the bars finish growing; the columns are still fitted, since the
  screen may have changed. A board that lands while another tab is up is
  kept, not drawn. The first opening of a session has no board to show
  and fills in a few frames later.
- Text widths: `RankingsUI.Measure` measures each mob as the build adds
  it (`each`), kept by board in `self.fitted`, and `SmallWidth` keeps
  every measured text for the session. A draw measures no mob twice.
- Not sliced: `DB:ByName()` lays out its index the first time anything
  asks in a session (about 37 ms in the fake game), here or in the search.
- Tested in `tools/test_rankingssoon.lua`, with timers that wait for the
  test to let a frame pass.
- Each item is priced once a build, not once a slice (2026-12-05). A
  player said the tab took about 10 seconds to fill the first time, and as
  long again after ticking My Data Only. Each slice opened a new
  `Value:BeginPass`, so its price list was thrown away every frame: with
  the owner's save a sliced build asked Tradeskills for a price about
  12,000 times against 2,300 in one go. The job now keeps `units` and
  `worth` and hands them to each slice's pass. The slice stays 5 ms, so no
  frame holds longer. My Data Only only rebuilds the board; it never cost
  more than any other build.
- A build under way for the same choices now runs on, and the last mob is
  no longer the last step: see "The loading bar (2026-12-28)".

## Rares and Treasures (2026-11-27)

The owner said build it from a mockup (2026-11-27). `Data/Data_Rares.lua`
is written by `tools/make_rares.py <rare list> <Classic data> <Forever
tables folder>` (never by hand): Forever's rare mobs (mob ID, name, levels,
spots as map ID, x, y, the items they can drop) and treasure chests (object
ID, name, spots, items), plus English item names. Only rows with a name and
a spot on a zone map in `Data/Zones.lua`. Levels come from our looted rows,
else Classic's. Each named drop of a rare with levels also gets a
`searchOnly` row with `rare = true` and no `chance`, so the search names
the rare; any other row for that mob in that zone wins (`DB:AddSource`).
354 rares, 68 chests, 150 search rows at first.

What a treasure holds has `searchOnly` rows too (2026-12-31, a player searched
Blood of Heroes, picked up off the ground, and found nothing: only the rares'
drops had been given rows). One row a zone, `kind = "container"`, with the
zone's levels from `Data/TravelZones.lua` (a city has those of the zone it sits in) and no `chance`. A
treasure with no name is called "Treasure" (`DB:SourceName`).
They sit at the end of the file under `CHEST_ROWS`; `make_rares.py --chests
<Forever tables folder>` writes them again from the treasures in the file, with
no other input. `make_known_drops.py` does not count them as another file's
items, so an item a mob drops too keeps its mob. Tested in
`tools/test_rares.lua`.

`Logic/Rares.lua` reads it (`Rares:Entries`, `List`, `SeenText`,
`ShowWay`). Last seen and Killed are your own play only, account wide in
`rareLog` (never rename): `seen[mob ID]` from target, mouseover and
nameplates, `killed[mob ID]` from `Tracker:Record` on a looted kill,
`opened[object ID]` from the loot window's sources. Days are calendar days
from `Util.Noon`. No drop rate ever shows.

The Grind tab has two more chips, Rares and Treasures (`grindGives`
"rares", "treasures"; `Grinding.IsRareView`). `UI/RaresView.lua` draws over
the list the way the Gather Route does: your zone's rares near your level
first (every rare when the zone has none), chests nearest first, dark glass
rows with Show Way; the one the arrow follows is lit. `UI/RarePins.lua`
puts a skull or chest on the world map. Three Map settings, all off unless
ticked: Rares on the Map (`rarePins`), Treasures on the Map
(`treasurePins`), Rare Seen Sound (`rareSound`, once in
`Rares.SOUND_GAP` for each rare, asks `ns.Muted()`). The world map gem
switches the pins too. Tested in `tools/test_rares.lua`.


## Data from another language's client (2026-11-28)

A German player imported data and saw English and German rows side by
side ("Copper Vein" beside "Kupfervorkommen", "Brachland" as its own
zone). Every record is kept under the names the client shows, and imports
and account sharing took a record in as it came. The owner said build the
full fix. `Share.NamesHere` (called first in `Share.Canonical`, so by
`Transfer:Measure` and `Share:Accept`; guild drops kept apart are left
alone) names each record the way this client names things before it is
merged:

- zones through `ZONE_DATA.english` of any language, then `Spots.Show`
  (`Share.EnglishZone`, `Share.ZoneHere`); kill tally places too;
- items by ID (`Share.ItemHere`: the data's name on an English client,
  `DB.ClientItemName` on others). A kill tally's items have no ID, so the
  IDs are learned from the drop and gathering records read before it;
- veins and herbs: a herb by its renamed item, else this side's own node
  that gives the same top item (same zone first), else on an English
  client the data's one node for that item (`DataNode`);
- mobs by `npc`: this side's own record of that mob, else on English
  `Harvest.KnownNpcName`; a kill tally by the ID its drop record carried;
- fishing schools: this side's own school in that zone with that catch.

Subzones have no table and stay as they came; the lists join by zone.
Nothing this side kept is renamed. Each choice is remembered in the
ledger as `shareIn[key].names` (never rename it; at most
`Share.MAX_NAMES`), so a newer text or the next sync names the same
record the same way and only the rise is added. `Transfer:Measure` copies
it into the plan and `Apply` saves it. An import taken before this fix
stays split until it is removed and taken again. `Share:OwnNames` reads
this side's names once per `Share.OWN_NAMES_FOR` seconds. Tested in
`tools/test_import_language.lua`.

## Vendor pop-ups on top (2026-11-28)

Two players saw the one window cover the game's stack split pop-up
(shift-click an item at a vendor) and another addon's buy pop-up. The owner
picked plan A from the mockup: no new words, no setting, no saved key
changed. `UI/SharedWindow.lua` is FILE_VERSION 18, the same in all five.
The window is still built at `HIGH` with toplevel. Docked at a place marked
`below` (only the vendor), `SharedWindow.Strata()` gives the vendor
window's own layer, read in a pcall: `MEDIUM` when it won't say or says one
not under `HIGH` (the stack split pop-up is `HIGH`). A local `Stack` sets it
from `Dock` and `Undock`, only when it changed (`frame.blackthornesStrata`),
so leaving the vendor, or moving beside the mailbox or the character sheet,
puts it back at `HIGH`. Clicking still brings it to the front of its layer.
Tested in `tools/test_sharedwindow.lua` (18). Not yet seen in game.

Forever check (Farmer has no findings file):
- Not read from the client yet. Blizzard's own UI files for retail and
  Classic both build `StackSplitFrame` at strata `HIGH`, toplevel, and
  leave `MerchantFrame` at the default, `MEDIUM`. Forever runs a retail
  engine, so it most likely matches.
- So the one window, `HIGH` and toplevel too, covered the pop-up whenever
  it was raised last. Docked at the vendor it now takes the vendor
  window's layer (read in a pcall; `MEDIUM` when that fails or is not under
  `HIGH`). See "Vendor pop-ups on top" above.
- To check in game at a vendor: `/dump StackSplitFrame:GetFrameStrata()`
  and `/dump MerchantFrame:GetFrameStrata()`.

## Settings switches (2026-11-29)

The owner said yes to the Settings makeover (mockups
`settings-improve-1` to `5` in the project files); this is step 1, in all
five addons. Every check box on the Settings pages is a switch
(`Widgets.CreateSwitch`, the same calls as `CreateCheckbox`: SetChecked,
GetChecked, SetDisabled, `.checked`, onToggle). Settings passes no word
beside it (the old "On" and "Show" went). A settings row flips the first
switch made on it when clicked anywhere (`row.flipsSwitch`, `rowSwitch`,
OnMouseUp; right click does nothing). Rows that pick several things are
chips (`Widgets.CreateToggleChip`, same calls; `Widgets.PlaceChips`).
Two to four short choices show side by side in a pick bar:
`Widgets.CreatePickBar` takes CreateChoice's opts and calls,
`Widgets.CreatePickDropdown` takes CreateDropdown's; both keep the
drop-down for more choices, headers, a multi pick or words wider than
`Widgets.PICK_BAR_MAX` (150). A pick bar is as wide as its words and
ignores SetWidth, so even-width checks skip `isPickBar`. The art is the
goal arrow's `Media/Arrow/Pill*.tga` and the game's round mask; no file
was added. The widget block is the same in all five `UI/Widgets.lua`
files ("Switch, pick bar and toggle chips"); a fix to one belongs in all.
Steps 2 to 5 (page list, one switch a group, changed marks, fewer words)
build on these. Tested in `tools/test_switches.lua` (Tradeskills:
`tools/test_uifit.lua`).

## Click to target on the Zone Board (2026-11-29)

The owner said build it from a mockup whose words he approved
(`Docs/mockups/farmer-zone-board-click-target.*` in the project files).
A left-click on a Zone Board row targets that mob, puts a skull on it and
picks the row; double-click still goes there, right-click still opens the
row's menu. `UI/ZoneBoardTarget.lua`.

- Targeting is protected, so one secure action button
  (`BlackthornesFarmerZoneTarget`, `SecureActionButtonTemplate`) lies over
  the row under the mouse, set to `/cleartarget`, `/targetexact <name>`
  and, with Ping It ticked and the game's ping there (`C_Ping` or
  `SLASH_PING1`), `/ping [@target,exists] attack`. `/cleartarget` first so
  a miss leaves no target and the chat line "No %s close enough to
  target." can tell; `/cleartarget [dead]` after it lets a corpse go.
- The skull is a macro line too: `/tm [@target,harm,nodead] !8` (the
  client's word, `SLASH_TARGET_MARKER1`). "!8" sets it and never takes it
  off; a party member who is not the leader gets "~8" (only a mob with no
  mark); a raid member without lead or assist gets no line
  (`ZoneTarget.MarkRight`). Fixed 2026-11-29: the first build called
  `SetRaidTarget` from PostClick, and the game blocked the addon ("blocked
  from an action only available to the Blizzard UI"). **No protected
  function is ever called from our Lua after the click;** PostClick only
  reads `UnitExists("target")`, picks the row and prints. The test fakes
  `SetRaidTarget`, `TargetUnit`, `ClearTarget` and `TargetByName` and fails
  if any is called.
- The button takes press and release (`RegisterForClicks("AnyUp",
  "AnyDown")`, `useOnKeyDown` false): the macro runs once, on the release,
  whatever the key down setting; PostClick skips the press. The chat line
  goes by "no target" (not by comparing names, which once said "not close
  enough" with the mob targeted), skips a Shift, Ctrl or Alt click (no
  macro ran), and shows once per mob in `ZoneTarget.QUIET` (2) seconds.
- The button hangs from UIParent and is placed by screen spot, never
  anchored to the row (as Tradeskills' `UI/ProfessionOpener.lua`): a
  secure frame makes its parent and anchor protected, and the board could
  not hide, fold or scroll in a fight. It stops short of the heat map eye,
  passes the wheel on to the board, follows the row's mob after a redraw
  (`ZoneTarget:Follow`, called at the end of `ZoneBoardUI:Draw`), and goes
  away on leave, on the board's OnHide and on PLAYER_REGEN_DISABLED. It is
  never touched in a fight; there a row click just picks, as before.
- Settings, Map page, ZONE BOARD: "Click to Target:" (`zoneBoardTarget`,
  on unless false), "Mark With a Skull:" (`zoneBoardSkull`, on unless
  false), "Ping It:" (`zoneBoardPing`, true only; greyed with no ping).
  Never rename the keys. Set Default clears them.
- The macro uses the name the row shows. Own kills carry the client's
  name, so it works in every language; a shipped English name on another
  client finds nothing and says so.
- Tested in `tools/test_zoneboardtarget.lua` (the fake secure frame there
  refuses changes in a fight). Not yet seen in game: `/tm` with "!8" and
  `/ping` from the addon's button on Forever.

## Mob faces on the Zone Board (2026-11-29)

The owner said build it from a mockup whose words he approved
(`Docs/mockups/farmer-zone-board-faces.*` in the project files). Each
Zone Board row, on FINISH and BEST, gets a round face of its mob left of
the level: the game's own 3D model of the creature, zoomed in on the
head. `UI/MobFaces.lua` (a new file in the TOC, before `UI/ZoneBoard.lua`).

- One `PlayerModel` per row, made the first time it is needed and reused
  as the board scrolls: `SetCreature(npcID)`, `SetPortraitZoom(1)`,
  `SetKeepModelOnHide(true)`. A redraw of the same mob sets nothing again.
  The face's state lives in `face.s` (name, look, waiting, since, drawn,
  model), apart from the frame's own keys.
- The model is set only once the client knows the creature:
  `C_TooltipInfo.GetHyperlink("unit:Creature-0-0-0-0-<id>-0000000000")`
  names it on its first line (not empty, not `RETRIEVING_DATA`). Asking
  also makes the client fetch it. Until then the face is the flat portrait
  of one close by (`SetPortraitTexture` on target, mouseover, focus or
  nameplate1 to 40 with that name), else the empty ring with a "?"
  (`Media/Frame/Portrait`).
- No timer of its own: the board's once a second `Tick` calls
  `MobFaces:Tick(rows, frame)`, which asks again only for faces waiting,
  for `WAIT` (30) seconds, longer while one is close. Never while the board
  is hidden or folded; only rows on screen are filled.
- Mob IDs: `MobFaces:Note(name, id)` from `Harvest:NoteUnit` (the mob
  seen), then an index made once from `Harvest.records[].npc`, `npcNames`,
  `FOREVER_NPC_NAMES` and `NPC_NAMES`.
- While a game window with its own model (`MobFaces.COVERS`: DressUpFrame,
  CharacterFrame and the like) lies over the board, faces show the still
  picture or ring, so two models never draw on each other; the model is
  back once it goes.
- Rows are `FACE_ROW_H` (40) with faces on, else `ROW_H` (36)
  (`ZoneBoardUI:RowH()`). On BEST the face takes the drop icon's place.
  The click to target button reads the row's size from the row itself, so
  it still covers the taller rows.
- Settings, Map page, ZONE BOARD: "Mob Faces:" with "Shows a small moving
  face for each mob on the Zone Board." (`zoneBoardFaces`, on unless
  false; never rename). A switch, greyed while the Zone Board is off. Set
  Default clears it. Six languages.
- Tested in `tools/test_mobfaces.lua`. Not yet seen in game: the model's
  look at this size, and whether Forever answers the creature link.

### On the Rares list too (2026-12-01)

The owner asked if the Grind tab's Rares list could show the same faces,
saw a mockup over his own screenshot and said build it (and leave the
Levels boxes as they are). `UI/RaresView.lua` fills each rare's row with
`MobFaces:Fill` in the icon's place (`RaresView.FACE_X`, the name moves
right of it, `row.nameLeft`), noting the rare's own mob ID first
(`MobFaces:Note`). Chests get none. Faces still waiting on the client ask
again once a second from the view's own OnUpdate (`RaresView:LookAgain`
calls `MobFaces:Tick`), so nothing runs while the view is hidden. The
same "Mob Faces:" switch turns them off (`MobFaces:SetOn` redraws the view
too); it is no longer greyed with the Zone Board off, and its line now
reads "...on the Zone Board and the Rares list." in all six languages.
Tested at the end of `tools/test_rares.lua`. Not yet seen in game.

## Kill rings on the Zone Board (2026-11-29)

The owner asked (2026-11-29) after Mob Faces made the rows tighter and names
showed "...": each FINISH row's long kill bar became a small ring of 20 dots,
one a kill, with "11/20" inside (`ZoneBoardUI.KillRing`, `row.ring`,
`row.count` is its text; `KILL_RING` 34 px). It runs red, yellow, green as
it fills (`ZoneBoardUI.RingColor(share)`). The name gets about 50 px more.
A name still too long for its room (`ZoneBoardUI:NameRoom`) wraps to two
lines and the place line and ALMOST tag step aside (`PlaceName`, `row.long`),
on FINISH and BEST, never cut with "...". No new words. Mockup
Docs/mockups/farmer-zone-board-rings in the project files. Tested in
`tools/test_zoneboard.lua`. Not yet seen in game.

## Zone Board click alert (2026-11-29)

The owner said build it from a mockup whose words he approved
(`Docs/mockups/farmer-zone-board-click-alert.*` in the project files).
When a Zone Board click (see "Click to target on the Zone Board") really
targets the mob, a short sound plays and a "Next target:" line names it.
`UI/ZoneBoardTarget.lua`, `ZoneTarget:Alert`.

- Only from the secure button's PostClick, only on a plain left-click
  release, and only when `HasTarget()` is true after the macro ran. A miss
  keeps "No %s close enough to target." with no sound. Shift, Ctrl and Alt
  clicks and right-clicks send nothing. Once per mob in `ZoneTarget.QUIET`
  (2) seconds (`alertName`, `alertAt`, apart from the miss line's hold).
  Never in a fight (`InCombatLockdown`), though the button is put away
  then anyway.
- The sound is `ZoneTarget.SOUND` (3175, the map ping's) on "Master",
  after `ns.Muted()`.
- The line: "Only Me" prints through `ns.Print` with the skull icon
  (`SKULL_ICON`, a texture escape). "My Group" sends to "RAID", else
  "PARTY", else prints (`ZoneTarget.Channel`). "Say" sends to "SAY". A sent
  line starts with `{rt8}`, the skull tag every client reads. Bars and new
  lines are cut from the name first. `SendChatMessage` (or
  `C_ChatInfo.SendChatMessage` when the global is missing) inside a pcall.
  This is Farmer's first chat send; Forever blocked a send from a loot
  event before (see `tools/test_celebrate.lua`), so it only ever runs from
  the player's own click.
- Settings, Map page, ZONE BOARD, after Ping It: "Alert Sound:"
  (`zoneBoardAlertSound`, on unless false) and "Alert in Chat:"
  (`zoneBoardAlertChat`: nil is Only Me, else "off", "group" or "say"; a
  pick bar of Off, Only Me, My Group, Say). Both grey out when Zone Board
  or Click to Target is off. Never rename the keys. Set Default clears them.
- Tested in `tools/test_zoneboardtarget.lua` (part 7). Not yet seen in
  game: the sound, and a party, raid or /say send from the click on Forever.

## Every arrow can be put away

The owner, 2026-11-29, after a player clicked Butler's Show the Way and could
not make the arrow go away: every arrow must always have a way to go away.
Butler was fixed first (its PR 414); this is the same fix. With TomTom,
taking our waypoint off TomTom more than `TomTomLink.ARRIVED` (40) yards from
it puts the arrow away (`Take` returns a second true and `ArrowUI:Draw` calls
`ArrowUI:Close`, as the close gem does), where before the pill came back in its
place. Closer than that, TomTom cleared it on arrival and the pill still
shows the last steps. And putting the arrow away takes off the gold world map marker laid with it (`SpotMarker.current.arrow`), which before stayed until you stood on it; a marker laid by something else stays. Never bring back an arrow the player put away.
Files: `Logic/TomTom.lua`, `UI/Arrow.lua`, `Logic/Arrow.lua`. Tested in `tools/test_arrow.lua`.

More of the same rule (2026-11-30, from Butler's PR 416). TomTom's "Clear
waypoint from crazy arrow" leaves our waypoint on its list, so it came back
at a reload or dungeon: `TomTomLink:Listen` hears TomTom's public
`ArrowTargetChanged` callback inside a pcall, `ArrowMoved` marks when its
arrow goes from our waypoint to nothing, and `Take` then forgets the arrow.
Another waypoint taking TomTom's arrow is not a clearing. This arrow walks a list of places (`TomTomLink.LIST = true`), so a waypoint TomTom clears on arrival within `ARRIVED` moves the arrow on to the next place.
The close gem cancels what the arrow tracked, not only hides it (the owner,
2026-11-30): it turns the arrow off and forgets the picked spot, zone, Grind camp and which goal to follow (`Arrow:SetOn(false)`); your goals stay, and a new goal does not turn it on again (`arrowTurnedOff`). Nothing brings it back but the player.

A newer Blackthornes arrow takes over for good (the owner, 2026-11-30, same
as Butler's PR 417): once this arrow has shown (`ArrowUI.shown`), another
arrow aimed later puts it away and cancels what it tracked, in the "not
Wins" branch of `ArrowUI:Draw`, where before it waited hidden and came back
when the newer one went. One that never showed yet (another arrow already
up at login) still waits, hidden.

Put away on arrival (the owner, 2026-12-05). `ArrowUI:PutAwayOnArrival` times how long the pill has said
"You're there" at the same place (`ArrowUI.ARRIVED_HOLD`, 3 seconds; a gap
of over a second between draws starts the count again) and then calls
`Arrow:Arrived(target)`. A node spot is one stop of a gathering walk: the
list is worked out again and the next spot comes up. Anywhere else it
calls `Arrow:SetOn(false, true)`: the same as the close gem (tracking and
map marker forgotten, goals kept) except `arrowTurnedOff` stays unset, so
a new goal can still turn the arrow on. It works with TomTom's arrow too.
No setting and no chat line. Tested in `tools/test_arrow.lua`.

Bug pass 2026-12-06: with TomTom or Polestar showing the way the pill is
hidden and its driver draws it a little over a second apart, so the moment
there started over on every draw and the arrow never put itself away.
`ArrowUI.ARRIVED_GAP` (2.5 s) is the longest wait between draws that still
counts as one moment. And `TomTomLink.IsOn()` falls back to `useTomTom`
when Polestar is picked but not installed, as `Polestar.ArrowBy()` does;
before, the setting read TomTom while our pill showed. Both are in each
addon's own arrow files, not in the shared `Logic/Polestar.lua`. Tested in
`tools/test_arrowhidden.lua`.

A Zone Board hunt borrows the arrow (2026-12-07). The hunt ends
(`EndHunt` in `Logic/Arrow.lua`, which calls `ZoneBoard:StopHunt`) when the
player puts the arrow away (`Arrow:SetOn(false)` without `arrived`), when a
goal is followed (`Arrow:Follow`) or when a camp that is not the board's own
takes the arrow (`Arrow:Grind` with no `zoneBoard`: Rankings, Grind to 60,
Rares, the Grind tab). Before, the hunted mob's 20th kill turned a closed
arrow on again, or took it back from the newer one. An arrow that put itself
away on arrival leaves the hunt running, and the 20th kill aims at the next
mob. `Arrow:Following` names a camp's zone once when its label is the zone
(a mob with no place of its own): "Grind: Westfall", not "Grind: Westfall,
Westfall". Tested in `tools/test_zoneboardarrow.lua`.

## Grow Upward on Kills & Loot (2026-11-30)

The owner said build it as an option. Settings, Kills page, "Grow Upward:" (`trackerGrowUp`, off). On, Kills & Loot keeps its bottom edge (`trackerBottom`, written by `TrackerUI:SavePosition`) and its top moves as lines come and go (`TrackerUI:KeepBottom`, called after the height is set and after `RestorePosition`). The frame stays anchored by its top left, so the rest of the panel code is unchanged. A group spot, a drag and a grip drag leave it alone. Tested in `tools/test_tracker.lua`.

Window Locations: Set Default and Kills & Loot's own Set Default clear
`trackerBottom` too (`SettingsUI:ResetPositions`, `ResetTrackerSpot`), and
`KeepBottom` with none kept takes the bottom the panel has now. Before,
the panel went back to its old height on screen (bug pass, 2026-12-01).

With Slim Bar on too, the bar folds to the list's bottom edge (1.64.1). A list
at the top of the screen (its kept top within 48) has no room to open up, so
there the bar folds to the top edge and the list opens down
(`TrackerUI:BarTop`, 2026-12-26). The exception is a list the player let go of
with the mouse on its lower half: `trackerBarLow` (true or nil, never rename)
keeps that bar at the bottom. Sizing never moves the bar to its other end.
Both Set Defaults clear the key. Tested in `tools/test_slimbar.lua`.

## Work kept out of one frame (2026-12-01)

The owner asked for a look at hitches, then said build all six fixes.
Timed in the fake game against a real-sized save (33,000 drop rows, 1,000
mobs killed, 1,600 harvest records); the fake game's empty save hides all
of this. No words, settings or saved keys changed, and nothing looks or
works differently. Tested in `tools/test_hitches.lua`.

- **The mob spots over frames.** `Grinding:Mobs()` lays every mob spot out
  and is stale after each looted corpse (its stamp holds
  `Harvest:CountCorpses`). The Zone Board asked for it on
  `ZONE_CHANGED_NEW_AREA` and on a mob's 20th kill with the board put
  away: 110 to 145 ms in one frame. Now `Grinding:MobsSoon(done)` lays it
  out `Grinding.SLICE` (600) rows a frame in a coroutine and calls `done`
  (quicker while the player waits: "Grind to 60 comes sooner (2026-12-29)");
  `Grinding:Kept()` is the last list however old, and
  `Grinding:KeptFits()` says whether it is only kills behind (false once
  the data, the hide list, the mob types or Skinning moved).
  `ZoneBoard:Build` and `List(zone, true)` read the kept list;
  `ZoneBoard:Freshen` asks for a new one on a new zone, the board opening,
  `ZoneBoard.WARM` (5) seconds after login, and when the kept one no
  longer fits, never on a plain redraw (killing would keep it being laid
  out). `ZoneBoard.OnMobs` draws the board again when it is ready.
  `Grinding:Mobs()` still answers at once for the Grind tab and a click.
  The harvest record keys are read before the walk: a kill between two
  frames may add a record.
- **The index by name kept in step.** `DB:ByName()` was laid out again
  after every `DB.changes` (35 to 42 ms), and the guild's drops arriving
  move it. `AddSource`, `RemoveSource`, `RegisterItem` and `RemoveItem`
  now put the one row in or lift it out when the index stands
  (`IndexAdd`, `IndexRemove` in Data/Database.lua), in the place laying it
  all out would give (`item.rank`, each item's place in the order). What it
  cannot follow drops the index and it is laid out again when read, as
  before: an item's first skinning row, an ID that could put an item on
  the hide list, a row standing in for one of another name. The table
  `ByName` hands back stays the same one, so what is kept from it by mob
  (`Rankings:Spot`, `Value:RatedRows`) asks `DB:RowsMoved(name)` and works
  only that mob out again. `DB:ByID()` follows `idChanges` (an item added,
  taken out or given its ID), not `changes`.
- **After login.** `DB:ByNameSoon(done)` lays the index out
  `DB.INDEX_SLICE` (1,500) rows a frame; the rank order waits for it
  (`RankUp:OnEnable`), where its first slice took 50 ms. If the data moves
  under it, it starts over `DB.INDEX_TRIES` (3) times, then lays it out in
  one go. `GuildShare.PUBLISH_SLICE` is 12 records a frame (100 took 9 to
  12 ms a frame), and the first waits a frame.
- **The rank-up look.** `RankUp:Compare` built `Tracker:Tallies()`,
  copied the order and sorted it all a second after kills. It now walks
  the lines with `Tracker:EachLine(fn)` (no table), stops when nothing on
  the board moved, and lifts each changed mob out of the order and puts it
  back by `ByValue` (no two entries compare the same, so it is the order a
  full sort gives). The order is changed in place; while an auction scan
  holds it to compare with (`building.old`), a copy takes the change.
- **The shipped world drops.** `WorldDrops:Shipped` summed 1,500 rows on
  every kill (`Harvest.changes` moves each kill): about 2.8 ms once the
  client names the items. Kept for `KEEP_FOR` (`shippedKept`), and not at
  all while the client has yet to say what an item is.

Measured after: a new zone after a kill 3 to 4 ms in its frame (the spots
follow over about 75 frames at 2 ms); the worst frame in the first 15
seconds after login 7 ms, down from 54. Still as it was: the Kills & Loot
panel builds every card's lines on each kill (about 2.5 ms with 12 kinds
of mob this session, 7 with 60), and the Grind tab open on a zone line
still lays the spots out at once. The timing rig is in the project folder
(Docs/handoff/farmer-hitches).

## Looting kept light (2026-12-05)

The owner still felt hitches while looting. Timed in the fake game against
a real-sized save set up as his: the Loot tab up, see-through, 11 items on
the hide list (rig in the project folder, Docs/handoff/farmer-hitches,
`s9.lua`). Each kill drew the Kills & Loot panel twice, made about 9,200
calls to the game and 560 KB of garbage, and both grew with the session,
since the Loot tab lists every item looted. No words, settings or saved
keys changed. Tested in `tools/test_loothitches.lua`.

- **Each line measured once.** `TrackerUI:Render` drew every line on the
  spare row to see how wide the panel must be. `TrackerUI:Needs` now keeps
  the answer by what the width hangs on (style, the words, the count of
  small icons) in `needsKept`, dropped on a new font or past
  `NEEDS_KEPT_MAX` (1,500). A new field that changes a line's width goes
  in that key. `TrackerUI.linesMeasured` counts for the tests.
- **Each text laid out once.** `Theme.TextWidth` keeps widths by size and
  text for one font (`MEASURED_MAX` 4,000, then it starts over). A width
  of 0 (a font not loaded yet) is never kept. `Theme.measuredTexts` counts.
- **The hide list by name.** `DB:IsHiddenItem` keeps its answer for a name
  while `hiddenVersion`, `idChanges`, `namesVersion` and the count of
  items stand, and only once it can no longer change: the name is on the
  list, or its suffix is settled (`Harvest.rollBase`). `DB.hiddenLooks`
  counts the looks that were worked out.
- **No second redraw when no rank moved.** `RankUp:Changed` drew the whole
  panel a second after every kill. `TrackerUI:Lines` notes the ranks the
  cards show (`rankDrawn`; none on the Loot tab) and
  `TrackerUI:RanksStand` says whether the board still gives them.

Measured after, Loot tab, 200 kills of 25 kinds of mob: about 1,100 calls
to the game a kill (from 9,200), 230 KB of garbage (from 560), 2.5 ms of
Lua (from 5.5). The slow frames the rig showed (15 to 27 ms) were the
garbage collector catching up; with it held off no frame passed 5 ms
before or after. Still as it was: on the Farm tab every card's worth is
worked out again each kill (`Value:FromTally`, about 0.14 ms a card here)
and the rank check draws the panel again when a card's rank moved, which
it does on most kills; `RankUp:Compare` still looks at every tally a
second after a kill (about 1 ms with 1,100 mobs). Keeping a mob's worth
between redraws needs a way to know a price moved, which nothing gives yet.

The Search tab's Goal buttons (bug pass, 2026-12-14): a goal's count that
moves calls `GoalsUI:RedrawSearch(true)`, which draws the rows on screen
again from the results they hold (`UI.list:Refresh`). Before, it ran the
whole search again, and every corpse moves what the search is kept on, so
each loot of a goal item with the Search tab up cost 130 ms on a big save.
A list made stale by anything else is still drawn in full. Tested in
`tools/test_goalsearchredraw.lua`.

## Kills kept cheap with many mobs (2026-12-24)

The Farm tab worked out every mob's worth and rank on each kill, folded
cards too, and drew the panel again a second later when any rank had moved.
No words, looks, settings or saved keys changed. Tested in
`tools/test_playcost.lua`.

- **Only open cards are priced.** `TrackerUI:Lines` gives a folded card its
  name and kills. It is priced once when first folded, so the client loads
  its items, and when it is opened. Its data hangs on the summary table
  (`foldKept`, weak keys), which `Tracker:KeptSummary` replaces when the
  tally or a hide changes. `foldsMade` counts for the tests.
- **An open card's worth adds up without lists.** `Value:KillWorth` gives the
  same sum as `Value:ForMob` with no detail tables. It keeps nothing past
  one value pass, so a price that moves is seen at once.
  The kill's chat line reads the kept summary the cards use.
- **A moved rank is written on its own line.** `RankUp:Changed` tries
  `TrackerUI:RewriteRanks` first. The panel is still drawn when a rank
  comes or goes, the new words have another width, a price was still on
  its way (`pricesDue`) or the "+N" chip is due to change
  (`TrackerFX:ChipDue`).
- **The rank check reads only mobs whose kills moved.**
  `RankUp:ChangedLines` walks every line again for a new order, another
  store, or a mob gone. `RankUp:KeepFresh` has the
  order built again after a hide, since folded cards no longer ask for it.
- **Icons and bars.** A row hides and places only those that change
  (`minisOut`, `slotsOut`, `barShown`).
- **An item's places** on the Loot tab keep their words until a count
  moves (`KeptSourcesText`).
- **Tables used again.** `TrackerFX` swaps two sets each redraw. The loot
  feed makes no table a frame and sets a row's fade only when it changes.

Measured in the fake game on a real-sized save, 200 kills, garbage
collector held off, Lua time and garbage per kill:

| | Before | After |
|---|---|---|
| Farm tab, 25 kinds of mob: redraw | 4.6 to 5.0 ms, 601 KB | 2.4 ms, 140 KB |
| Farm tab, 25 kinds: rank check | 4.6 to 4.9 ms, 393 KB | 0.9 ms, 32 KB |
| Farm tab, 51 kinds: redraw | 6.8 ms, 986 KB | 3.2 ms, 165 KB |
| Farm tab, 51 kinds: rank check | 6.3 ms, 683 KB | 1.1 ms, 41 KB |
| Loot tab, 51 kinds: redraw | 2.1 to 2.2 ms, 234 KB | 1.7 to 1.8 ms, 164 KB |
| Loot tab, 51 kinds: rank check | 2.0 to 2.1 ms, 37 KB | 0.8 to 0.9 ms, 37 KB |

Two small differences in timing. The "+N" chip can come back after a card
is folded or a tab is picked, where it stayed away until a rank moved.
After two hides within about a second, a Rank line can be missing for about
a second at another moment than before.

Still as it was: the rank check reads one number for every mob, and
`Rankings:Entry` runs about twice a kill (about 0.55 ms).

## Grind to 60 on the Zone Board (taken out 2026-12-01)

Taken out the same day, before any release (the owner, 2026-12-01: FINISH
on the Zone Board does the same job). Gone: `Logic/GrindPlan.lua`,
`UI/GrindPlanView.lua`, `tools/test_grindplan.lua`, the GRIND TO 60 tab and
its hooks in `Logic/ZoneBoard.lua` and `UI/ZoneBoard.lua`, `/farm zone
grind`, the GRIND TO 60 rows on the Map page, and its words in every
language. A save left on the tab (`zoneBoardTab = "grind"`) opens on FINISH.
Saves may still hold `grindPlan`, `grindPlanOrder`, `grindPlanMoveOn`,
`grindPlanAsk`, `grindPlanElites` and `grindPlanKeep`: nothing reads them,
nothing wipes them, and the names are never reused. Restore Defaults no
longer lists them. `tools/test_nogrindto60.lua` guards that it stays gone
and the board still works. Do not bring it back without the owner asking.
The notes below are how it was built.

The owner said build it from in-game mockups whose words he approved
(`Docs/mockups/farmer-grind-to-60-ingame-*` and `farmer-grind-to-60-v2.html`
in the project files; brief `Docs/handoff/farmer-grind-to-60-v2.md`). A
third Zone Board tab, GRIND TO 60, beside FINISH and BEST, that walks you
through every mob near your level. Not the old Grind to 60 (see "Grind to 60
(taken out)"): nothing of it came back. `Logic/GrindPlan.lua` and
`UI/GrindPlanView.lua` (new files in the TOC, after `Logic/ZoneBoard.lua`
and `UI/ZoneBoardTarget.lua`).

- The band: `Rankings.NEAR_BELOW` (3) levels under you to `NEAR_ABOVE` (2)
  over (`GrindPlan.Band`). A mob counts when its levels meet the band; a
  boss (-1) or a mob with no level never does. At `PLAYER_LEVEL_UP` the
  event's level wins (`GrindPlan.toldLevel`), the plan is laid out again
  and a cheer says "Level %d! Mobs from %d to %d count now." with "%d new
  mobs joined the plan." when any did. A mob aimed at that went grey moves
  the run on.
- Measured: 20 or more of your own kills on that zone's line
  (`ZoneBoard.Kills`), so the tab and FINISH never disagree.
- Left out (`GrindPlan.LeftOut`): all the Zone Board leaves out, the shipped
  rares (`ns.RareData`), elites the game marks (`ZoneBoard:Learn` calls
  `GrindPlan:NoteElite`; kept in `grindPlanElites`, and they stay on the
  Zone Board), the other side's own zones (`GatherToCap.SIDE_ZONES`, except
  the zone you stand in) and named mobs. The name test (`GrindPlan.IsNamed`
  over an index of every mob spot, `IndexSpot`): seen at one place only,
  and " the ", a title word (`GrindPlan.TITLES`), or two or more words whose
  first word no other name starts with and whose last at most one other
  ends with. On the shipped Forever outdoor mobs it marks 266 of 2,210.
  Misses go both ways: right-click hides a row (the Zone Board's skip,
  this zone only), and Show Again brings back the zone's skips and named
  mobs (`grindPlanKeep[zone][mob]`). The foot counts what is left out here.
- Grind Order: (`grindPlanOrder`, nil is New Mobs First), `GrindPlan:Sequence`:
  `new` = new mobs here by camp, nearest first; new mobs in other zones,
  nearest zone first; then your best. `zone` = new here, your best here,
  other zones only when this zone has nothing in the band. `best` = your
  best; new mobs only until one is measured. `near` = every camp in the
  band, nearest first. "Your best" ranks measured mobs by `Rankings:Entry`
  worth (kept in `GrindPlan.worth` until a scan or a new measured mob),
  ties to the nearer camp. No gold, rate or XP is ever shown.
- The plan (`GrindPlan:Plan`) is laid out from Grinding's kept mob spots,
  `BUDGET` a frame (the index pass, then the band pass), and kept by a
  stamp: level, zone, Grinding's `cacheShape`, learned elites and keeps,
  the Zone Board's version (skips, learned), hides and your side. Kills
  are read fresh when the order is worked out. Camp distances use each
  camp's world points, worked out once (`GrindPlan.CampWay`).
- The run (`GrindPlan.run`, session only): Take Me There aims
  `Arrow:Grind` at the mob's camp, marked `grindPlan`, with the others to
  measure there. The Zone Board's hunt stops first. A 20th kill on the mob
  aimed at moves on after the fight (`MoveOn`, Move On by Itself:
  `grindPlanMoveOn`, nil on): same camp "%s is measured. On to %s, same
  camp.", a new camp "%s is done. Next camp: %s, %d yards %s.", a new zone
  the note (Ask Before a New Zone: `grindPlanAsk`, nil on), every mob
  measured the "You've measured them all" note. The note
  (`ZoneBoardUI:ShowNote`, spot `farmer.grindnote`) has Take Me There and
  Not Now. Next Mob and Stop on the tab drive the run.
- Every arrow can be put away: before any move the run asks
  `GrindPlan:StillAimed()` (the arrow on, and still on our camp). Put away
  by its close gem, TomTom or another arrow, the run is forgotten for good
  (`Forget`); only Take Me There aims it again. Tested.
- The tab (`ZoneBoardUI:DrawGrind`): the ring and head ("Level %d" only,
  wrapping, nothing under it: the owner, 2026-12-01, said the lines under
  it weren't needed and the title showed cut as "Level 15...."; their
  strings and `GrindPlan.OrderLine` are gone), Grind Order: menu, the steps strip (NEW HERE, NEW
  ELSEWHERE, YOUR BEST, in the order's order, the NOW camp's step lit),
  NOW, NEXT and THEN camps (`GRIND_ROWS` 4, 3, 3 rows) with the board's own
  rows (face, level, name, a kill bar `row.killBar` with "11/20" or
  "Done", yards, eye), "%d more camps here: %s." and the foot. A kill
  moves one bar (`GrindKilled`); yards once a second; the camps put in
  order again every `RESORT` seconds out of a fight, redrawn only when the
  three camps shown changed. The tab shows only while on (the tab strip's
  `shown`, `ZoneBoardUI:Retab`); `zoneBoardTab` may hold "grind".
- Settings, Map page, GRIND TO 60 (column 2): "Grind to 60:" (`grindPlan`,
  nil off, true on), "Grind Order:", "Move On by Itself:", "Ask Before a
  New Zone:". Greyed while the Zone Board or Grind to 60 is off. In
  `SETTING_KEYS`. `/farm zone grind [on|off]`; plain `/farm zone grind`
  opens the board on the tab. Never rename the keys.
- Six languages. Tested in `tools/test_grindplan.lua`. Not yet seen in
  game.
- Fixed 2026-12-01 (the owner's screenshots): a mob left out at one spot
  in your zone (a dungeon spot) but seen in the open at another left
  `plan.entries` and stayed on its camp, with no kills read. Sorting NOW's
  rows raised inside the board's quiet redraw, so the tab stayed on
  "Reading this zone.", and on a tab click it raised half way and kept
  BEST's rows. `Finish` now takes it off `byKey` and its camps, and drops
  a camp left empty.

## Steady routes (2026-12-01)

Guided travel step 1 (the owner said build it, 2026-12-01, from the guided
travel mockup). `Logic/Travel.lua` FILE_VERSION 3, the same file in all
five. A plan worked out on the clock (every `REPLAN` seconds) keeps the way
you are on unless the new one saves a tenth of the trip or 30 seconds
(`Travel.SWITCH_SHARE`, `Travel.SWITCH_SECONDS`, `Travel.ClearlyFaster`).
The kept way is costed from where you stand (`Travel.FromHere`: its first
walk or the Hearthstone starts here, the rest as it was; each leg from
`Search` carries its `cost`, and the plan keeps `legs`). A zone change, a
landing, a new place or the first plan still plan fresh (`Travel.due`). No
new words, no new saved keys. Tested in `tools/test_travelsteady.lua`, the
same file in all five, which loads `Logic/Travel.lua` by itself.

## Compact Zone Board with Show More (2026-12-01)

The owner said build it from a mockup drawn over his own screen, words
approved ("Show More", "Show Less"; `Docs/mockups/farmer-zone-board-compact/`
in the project files, brief `Docs/handoff/farmer-zone-board-compact.md`).
The board fits between Kills & Loot and the XP bar.

- Compact (the default): the tab strip, the head (ring and two lines) with
  its two buttons on the head's right (Take Me There and Skip, or Next Mob
  and Stop on the hunted mob; `ZoneBoardUI:PlaceButtons`), then the first
  `COMPACT_ROWS` (2) rows. The head lines keep room for the wider pair
  (`ButtonRoom`, `LayHead`), so they don't move when the pair swaps. The
  wheel steps one row. During a hunt row 1 is the target, row 2 "Then:".
  BEST has no head: its two buttons sit under its two rows. GRIND TO 60
  compact: the head with its buttons, the NOW camp's heading and its first
  two mobs; the wheel steps through that camp (`grindOffset`,
  `grindNowCount`). No order menu, steps strip, more line or foot.
- The strip across the foot (`ZoneBoardUI:MakeStrip`, `FillStrip`):
  "Show More" with the gold sort arrow down opens the whole board downward
  (ticks, six rows, the button line, the foot, Show Again, GRIND TO 60's
  order, steps and three camps); "Show Less" with it up closes it. Saved as
  `zoneBoardOpen` (nil compact, true open; never rename). `SetOpen` redraws
  once.
- Default spot: `ZoneBoardUI.HOME` (TOP of the screen, 450 left of centre,
  40 down, left of the XP bar), only for a board with no saved
  `windowSpots["farmer.zoneboard"]`; a saved spot wins, Reset Spot goes back
  to HOME. `WIDTH` stays 340.
- Size and Transparent: the corner size grip (`zoneBoardScale`) hangs under
  the strip in both states. Transparent thins the strip's fill and the five
  buttons' backgrounds (down to `BUTTON_FLOOR`, 0.4) with the glass.
- Six languages. Tested in `tools/test_zoneboardcompact.lua` and the compact
  part of `tools/test_grindplan.lua`; the older Zone Board tests set
  `zoneBoardOpen = true`. Not yet seen in game.

## The tram and teleports on a trip (2026-12-01)

Guided travel step 2 (the owner said build it, 2026-12-01, from the guided
travel mockup and its words). `Logic/Travel.lua` FILE_VERSION 4, the same
file in all five, with `Data/Travel.lua`, `UI/TravelCard.lua` and
`UI/TravelMap.lua` (a teleport, like the Hearthstone, draws no line).

- The Deeprun Tram: `tools/make_travel.py` writes `tram = { map, ends }`.
  The Stormwind door is the tram map's corpse spot in the Map table (where
  a ghost who died on the tram is put, the door you go in by). The tables
  place no Ironforge door, so where you come out of the tram is kept,
  account wide, in `travelTram[end]` (never rename), and the tram joins
  trips once both doors are placed (`Travel:TramEnds`). Coming off it is
  never a crossing on foot. A plan holds while you ride (`Travel.OnTram`).
  `TRAM_COST` 150 seconds. Words "Take the tram to NAME", "Get on at the
  NAME station".
- Mage and Druid teleports: `teleports[spell] = { town, side, continent,
  north, west, zone }`, the "Teleport:" spells on the Arcane and Balance
  lines (SpellName, SkillLineAbility), side from the race mask, spot the
  town's flight master until the landing is seen (Darnassus has none and
  waits). Only spells known (`IsPlayerSpell`/`IsSpellKnown`) and castable
  now (usable, so the rune is in the bags, no cooldown), the side's own,
  read in a pcall. Where one really lands is kept in
  `travelTeleports[spell]` (never rename), seen after
  UNIT_SPELLCAST_SUCCEEDED like the Hearthstone. `TELEPORT_COST` 40. A
  kept plan that starts with a Hearthstone or teleport the new search no
  longer offers gives way at once (`Travel.StillOffered`). Words "Cast
  SPELL" (the client's spell name), "It takes you to NAME".
- Use Teleports: (`arrowTeleports`, on unless switched off, never rename)
  on the Map page under Guide Me, shared through `UI/SharedChoices.lua`
  (`Travel:SetTeleports`).
- Lifts are not in yet: the client tables place no lift, only road signs
  near some.

Tested in `tools/test_travelways.lua`, the same file in all five.

Where a Hearthstone or teleport lands (bug pass, 2026-12-10,
`Logic/Travel.lua` FILE_VERSION 9): the next zone change within
`LAND_WAIT` (15 s) of the cast, or of the end of the loading screen it
brought (`Travel:LoadingDone` on PLAYER_ENTERING_WORLD, for a screen up to
`LOAD_LONGEST`, 60 s, after the cast). A Hearthstone into the zone it was
cast in brings no zone change; before, the next one (a ride into the next
zone up to a minute later) was kept as where it lands. Tested in
`tools/test_travelhearth.lua`, the same file in all five.

## Walking around danger (2026-12-01)

Guided travel step 3 (the owner said build it, 2026-12-01, from the guided
travel mockup and its words). `Logic/Travel.lua` FILE_VERSION 5, the same
file in all five, with `Data/TravelZones.lua`, `UI/TravelCard.lua` and
`UI/SharedChoices.lua`.

- Zone levels: `tools/make_travel_zones.py` writes `levels[zone] = { low,
  high }` from the mobs in Farmer's `Data/Data_Harvested.lua` and
  `Data/Data_ClassicDrops.lua` (a tenth of the mobs at or under the low
  end, a tenth at or over the high end; zones with fewer than 4 mobs and
  the capitals get none), and `sides[city]` for the six capitals.
- A zone whose low level is 5 or more above yours counts twice as slow to
  walk through, 6 times at 10 above (`DANGER_LEVELS`, `DANGER_FULL`,
  `DANGER_MOST`). The zone path is a cheapest-path search over the borders,
  zone middle to zone middle (`ZONE_HOP` yards when the client won't place
  them); the zone you start in and the zone you walk to never count. A walk
  between two zones costs its straight line times how much longer the safe
  way is than the plain one (`Travel.ZoneWalk`: `ratio`, `path`, `around`),
  so with no way round a flight or boat wins. The arrow follows the safe
  path (`Travel:Toward`).
- The other side's towns: its flight masters (`TOWN_YARDS` round) and its
  capitals (round to the nearer edge of their map, the flight master inside
  left out). The part of a walk inside one counts `TOWN_COST` times
  (`Travel.TownsOnWalk`), and the arrow aims `PAST_TOWN` times its size
  past its edge, on the side nearer the straight line (`Travel.PastTown`).
  One you start or end in never counts.
- Worked out per level and side (`Travel:Danger`, kept in
  `Travel.dangerNow`), one zone's routes at a time; walks between flight
  masters and docks are kept until your level changes. Nothing new on a
  timer.
- The step box's grey line, between the small line and the step count
  (`trip.around`): "Goes around NAME (level X to Y)" when the safe path
  left out a zone the plain one crossed and is really longer, "Goes around
  NAME (other side's town)" while the arrow aims past a town.
- Walk Around Danger: (`arrowDanger`, on unless switched off, never rename)
  on the Map page under Guide Me in all five, shared through
  `UI/SharedChoices.lua` (`Travel:SetDanger`).

Tested in `tools/test_traveldanger.lua` (the same file in all five, loads
`Logic/Travel.lua` by itself) and `tools/test_stepbox.lua`.

## The corpse run and the minimap trail (2026-12-01)

Guided travel step 4 (the owner approved the plan and mockup 2026-12-01:
`Docs/handoff/guided-travel-plan.md`, `Docs/mockups/guided-travel-steps-1-6.html`).
Shared files: `Logic/Travel.lua` (FILE_VERSION 6), `UI/TravelCard.lua`,
new `UI/TravelTrail.lua` (in the TOC after `UI\TravelMap.lua`), test
`tools/test_travelcorpse.lua`, the same in all five.

- **Lead Me to My Body:** (`arrowCorpse`, on unless switched off, never
  rename). As a ghost, `Travel:Use` returns a trip with `corpse = true`,
  `line = "Your body"`, aimed at the body and with no `plan`, before
  anything else, even with Guide Me: off. Each addon's arrow `TripState`
  shows how far as the second line, and its pill takes the title "Your
  body" with a ghostly blue edge and rim (`COLORS.edgeGhost`, `rimGhost`).
  The step box hides (no plan). The body's spot: `C_DeathInfo.GetCorpseMapPosition`
  in a pcall, else the older `GetCorpseMapPosition`, on the continent's map
  then the map you stand on (`Travel.Corpse`). Nothing given, 0,0, or the
  other continent: no corpse run, the arrow carries on. `PLAYER_UNGHOST`
  and the corpse run itself set `due`, so the trip is worked out fresh the
  moment you are alive. `Travel:Guide` gives nothing for a corpse run.
  Not yet seen in game: the arrow check (`/farm arrow check`, `/beq arrow
  check` and the like) prints a "body's spot:" line from
  `Travel.CorpseCheck` to probe it.
- **Trail on Minimap:** (`arrowTrail`, on unless switched off, never
  rename). Pale gold dots with a dark ring on the minimap, every 25 yards
  (`TravelTrail.GAP`) for 200 yards ahead (`AHEAD`), while the arrow points
  (`state.mode == "point"`): at a trip's stop, else from `state.yards` and
  `state.bearing`. The dots lie on a line laid from where you stood to the
  aim, laid again when the aim moves 20 yards, you stray 40 off it or pass
  its end. Dots behind you fade over 30 yards; none within 6 yards of you.
  Placed again only when where you stand, the minimap's turn, zoom or
  shape changed (10 looks a second, at most 11 dots made once). Only one
  copy draws: `_G.BlackthornesTravel.trail = { by, at }`, held 0.5 s. No
  dots on a flight, in a dungeon, or while the addon's pill (or Equipment's
  small panel) is hidden.
- Settings rows on the Map page under Guide Me, after Walk Around Danger:,
  as switches; both in `SETTING_KEYS` and on the shared choices board
  (`UI/SharedChoices.lua`).

## Boat and zeppelin waits (2026-12-01, new timetable 2026-12-23)

Shared, the same in all five: `Logic/Travel.lua` (FILE_VERSION 11),
`Data/Travel.lua`, `tools/make_travel.py`, `tools/test_travelboats.lua`.

What was wrong: the loop was guessed from one ride (both rides plus a
minute at each dock) and never put right. A real save had 270 seconds after 11
rides for a loop of 356, so an hour after a ride the wait was random. The
search believed it and sent a player from Orgrimmar to Undercity by way of
Grom'gol. The docks were signs and flight masters, up to 320 yards from the
ship, so most boats could not be learned at all.

- **The loop comes from the client's tables.** `make_travel.py` works out
  each ship's loop from its path in TaxiPathNode: 30 yards a second, gaining
  1 yard a second each second (the game's own object cache gives these for
  both Orgrimmar zeppelins), along the smooth curve through the points, plus
  its waits. A path is cut at each jump or change of continent, and
  the first and last point of a piece only bend the curve. In
  `Data/Travel.lua` a ride is `{ a, b, kind, side, loop, there, back, turn }`:
  on board each way, and from leaving a until it leaves b.
- **Each ride has a dock of its own at each end**, where the ship stops
  (`undercity` and `undercitygromgol`), so the arrow leads to the right
  platform. A harbor's docks share its name.
- **A ride only says where in its loop the ship is.** Dock to dock must take
  what the tables say, within 20 seconds (`RIDE_SLACK`), or it was another way
  there. Kept in `travelBoats["a>b@realm"]` (never rename; realm is the number
  in your GUID): `leave`, `ride`, `loop`, `seen`, `at`. Read for 6 hours
  (`RIDE_FRESH`), since a server restart starts every ship anew. Rows with no
  realm are from older versions: never read, never deleted.
- With no fresh ride the step gives no time ("Wait times show after your
  first ride" only before the first), and a trip counts half a loop.
- **Never two ships in a row to a harbor one ship sails to**
  (`Travel.OneShip` in `Search`), even when the clock says it is sooner.
- **On board** (`Travel:RideTick`): carried with no speed of your own soon
  after standing at a dock. The trip holds, the step gives no time,
  no walk or border crossing is learned, and the trip is worked out
  afresh when it docks.
- Out at sea the client may name no zone. The trip used to be dropped there
  and its steps counted from 1 again; it is kept for 2 minutes
  (`NO_ZONE_KEEP`).
- **The newer ships** (FILE_VERSION 11): boats Stormwind Harbor to Auberdine,
  Feathermoon to the Forgotten Coast (Alliance) and Steamwheedle Port to
  Powderfuse Port (both sides), and a skycutter for each side to Zephras Isle
  (from Dalaran, and from Mulgore). A skycutter is a ship like the rest
  (`Travel.SHIPS`), with the words "Fly to ...".
- **One boat, three stops:** Menethil Harbor, Southshore, Auberdine and
  straight back to Menethil Harbor (path 11167), so it is three rides. The tables
  also hold its old path, 295, without Southshore; 11167 was made for this
  game and has the same two docks, so that is the one used.
  Its minute at the stop in between does not end the ride (`AtStopBetween`).
- **An island on its own continent** (`DATA.islands`, `ISLANDS` in the tool):
  a walk on or off costs `SWIM_COST` more, or the straight line over the
  water beats Feathermoon's boat every time.
- The newer ships, their docks and who may ride them come from the tables. None
  has been ridden to check yet.
- Not yet seen in game: whether `GetUnitSpeed` is 0 on a moving ship, and
  whether all layers of a realm share one loop. The arrow check prints "boat
  and zeppelin times known: N of 14".

## Learned paths (2026-12-01)

Guided travel step 6, the last approved one (plan and mockup as for step 5).
Shared: `Logic/Travel.lua` (FILE_VERSION 8), new `Data/TravelPaths.lua`
(in every TOC after `Data\TravelZones.lua`; full restart), test
`tools/test_travelpaths.lua` and tool `tools/make_travel_paths.py`, the
same in all five. No switch.

- Kept: `Travel:WalkTick` runs on the dock ticker's beat (2 s). While you
  walk (not on a flight, the tram, as a ghost or in a dungeon) it keeps a
  spot every 20 yards, the last 30; crossing into a bordering zone starts
  `overLine`, which takes 8 spots more. A move faster than 40 yards a
  second, a Hearthstone or a teleport ends the walk. `Travel:NotePath`
  thins each side of the line (6 yards), and keeps it account wide in
  `travelPaths["From|To"]` (never rename): `c`, `x` (first spot past the
  line), `t` (tunnel: the subzone name when 2 or more spots were
  `IsIndoors`), `r` (length against straight), `w` (walks), `a`, `p`
  (north, west, ...). Only 150+ yards end to end and at most 1.6 times
  straight; a straighter walk takes the place of the one kept.
- Only one copy keeps paths (`Travel.KeepsPaths`: newest FILE_VERSION,
  then first addon by name); the others read it through `Travel:Kept`.
- Followed: `Travel:Path(from, to)` reads that way or the other way back,
  the straightest of the saves and `ns.TRAVEL_PATHS`. `Travel:FollowPath`
  (from `Toward`) takes a path within 300 yards when going by it costs at
  most 1.5 times the straight way, and aims 40 yards ahead along it. Just
  past a line, the end of the path that brought you is followed too.
  Lookups are cached 5 s (`PathTries`).
- A walk into the next zone used to get no trip at all; now
  `WorthATrip` gives it one when a path is near and on the way, so the
  step box shows "Walk to NAME".
- Words: "Through the tunnel at NAME" (the subzone name as the client
  wrote it, so a shipped name is English) or "Along the road to NAME"
  (no second "toward NAME"). The arrow check prints "walking paths known".
- `UI/TravelMap.lua` was left alone: the world map line stays straight.
- Not yet seen in game: whether `IsIndoors` is true in Forever's tunnels.

## Mobs pulled over a zone line (2026-12-01)

The owner saw Worg, a Silverpine Forest mob, on the Zone Board's Grind to 60
tab in Tirisfal Glades: one had been logged just over the line. A zone where
a mob was seen only a little, while another zone holds most of its
sightings, is no camp for it. `Grinding.Strays` (called in `BuildMobs`)
weighs each mob's Forever spots outside dungeons by zone: your own corpses
there, or `WELL_SEEN` (20) for a shipped row with a rate, else 1. A zone
under `WELL_SEEN` and under `STRAY_SHARE` (a quarter) of the mob's best zone
is dropped from the mob spots, so the Grind tab, the Zone Board (Finish,
Best) and Grind to 60 all leave it out. Classic rows neither count nor go.
The search is unchanged. With the shipped data it drops 28 spots. Tested in
`tools/test_strayzone.lua`.

## Tags from a merged release PR (2026-12-02)

The owner asked for a release to take one go-ahead. A merged release PR is
now the release: `.github/workflows/tag-release.yml` runs when a pull
request from this repository titled exactly "Changelog for X.Y.Z" merges
into main. It names the tag with `tools/release_tag.py` (the title matched
whole, anything else refused), runs `tools/check_release.py` (CHANGELOG.md
and `ns.RELEASED_VERSION` must say that version) and
`tools/check_private_files.py`, tags the merge commit `vX.Y.Z` and starts
`release.yml` for that tag (`workflow_dispatch`, since a tag pushed from a
workflow starts nothing by itself). `release.yml` is otherwise unchanged
and runs only for a `v` tag: the tests and the clear-to-post check still
come before any upload. A tag that exists is never moved. A tag pushed by
hand still works. So never title a PR "Changelog for X.Y.Z", or merge
one, before the owner's go-ahead. The same files are in all five addons; a
fix belongs in all. Tested in `tools/test_release_tag.py`.

## No Forever labels (2026-12-02)

The owner, 2026-12-02: the addons are made for Forever, so nothing is
tagged, labeled or sorted apart as "Forever" or "Forever's own". The search
rows and the Grind tab no longer show the green "Forever" badge, `/farm`
search lines lose "[Forever]", a rare whose drops have no name yet reads
"a new drop", and `/farm data` calls looted rows "seen by players". Rows
players have seen still rank first (`DB.RANK`, the Grind sort); that is not
shown as a label. `tools/test_noforeverlabel.lua` fails on any quoted
string in Core, UI or Logic that holds "Forever", outside comments, the
About note and the export header. The same rule and test are in every addon.

## Run Recap: Card, Chat Line or Off (2026-12-03)

A player asked to turn the Your Run card off or have a chat line instead;
the owner said build it from the mockup farmer-run-recap-choice. "Run
Recap:" on the Kills page of Farmer Settings picks Card (the default),
Chat Line or Off, saved as `recapShow` ("card", "chat", "off"; never
rename it). Unset, it reads Off for a player who turned Milestone Fanfare
off (`trackerCelebrate == false`), since that switch used to hide the card,
else Card. Every recap goes through `RecapUI:Deliver(summary, title, last)`:
the quiet-run recap and the "Last time" one at login (Logic/Moments.lua)
and Stop on the session timer. Chat Line prints `RecapUI.ChatLine` through
`ns.Print`: time and zone, gold made, gold an hour, kills, and the best
drop as an item link once the game told us its ID. Run Recap Stays greys
out unless Card is picked. Tested in `tools/test_recapchoice.lua`.

Stop on the session timer passes `asked` to `RecapUI:Deliver` (2026-12-04): with no pick made (`recapShow` unset) it shows the card even with Milestone Fanfare off, as it did before the choice. A run that ends by itself still follows the fanfare then. Tested in `tools/test_recapchoice.lua`.

"Last Time:" is kept by character (bug pass, 2026-12-14): `Moments:Logout`
keeps the run in `lastRecaps[guid]` (never rename it), writes nothing when
the GUID can't be read, and lets go of runs older than `RECAP_KEEP`.
`Moments:ShowLast` shows only the playing character's; an old save's single
`lastRecap` is still shown once to whoever logs in first. Before, the next
character in was shown another's run. A run also starts before its first
corpse's coin is counted (`Tracker:Record` calls `Moments:Run` before
`CoinYours`), so the recap's gold no longer leaves that coin out. Tested in
`tools/test_runnumbers.lua`, which logs one character out and another in
on the same save.

## My data only on Rankings (2026-12-03)

The owner said build it, from a mockup: a fourth tick on the Rankings tick
row, "My data only", after "Near my level", and a "My Data Only:" switch
under "Near My Level:" in Settings. Off unless ticked, saved account wide as
`rankingsMineOnly` (never rename it; on the Restore Defaults list).

Ticked, the tab's board (`Rankings:Entry`, so `Build` and `BuildSoon`) runs
inside `Tracker:MineOnly(fn, ...)`. There `Tracker:Tally` reads a mob's
whole tally less every pasted-in ledger's counts (`shareIn["import:<id>"]`,
kind "import", `credit.k[name]`: kills, copper, coinKills and the items,
qty, stacks and places maps), as a copy kept for that one call
(`Tracker:Mine`, `Tracker.PastedIn`). Saved counts never change. A zone's
line holds no pasted counts, so it reads as is. Only pastes are left out:
the player's other account and the guild stay counted (ask the owner before
changing that). A mob that falls under `MIN_KILLS` goes to Not Ranked Yet.
Estimates, World Drops, the rank-up pop-up and the top 15 are unchanged.

`RankingsUI:HeadWidth` now sizes the chips row (chips and price note) and
the tick row apart, since the ticks have a row of their own; before, the
tick row's width was added to the price note's and a fourth tick pushed the
window past the one size every tab shares. Tested in
`tools/test_rankingsmine.lua`.

`Rankings:Entry` follows the tick wherever it is asked, so `SetMineOnly` moves `Rankings.outsideVersion` like the other ticks (2026-12-04): the rank-up order (the cards' ranks, the pop-up) is laid out again. Before, it kept the old order until login. Tested in `tools/test_rankingsmine.lua`.

## Kill Time (2026-12-03)

The owner said build it, from a mockup, and may take it back out. How long
this character takes to kill a mob: "Kill Time: 14 sec" (or "1 min 12 sec")
on the mob's tooltip under the kill count, grey "Kill Time: 2 of 5 fights"
before 5 clean fights, nothing before the first. Rankings has a sortable
KILL TIME column after FROM, blank under 5 fights (fastest first, blanks
last). Map & Goals page, under Tooltips: "Kill Time:" Off, Shift or Always
(`killTimeTooltip`, default on, Shift key `killTime`; never rename). No
master switch.

All in `Logic/KillTime.lua`, so it comes out with that file, its TOC line,
its block in `KillTooltip:Decorate`, the `killTime` column in
`UI/Rankings.lua` and its Settings row. A fight runs from
PLAYER_REGEN_DISABLED to the target's death: `UNIT_HEALTH` on its own frame
through `RegisterUnitEvent(..., "target")`, only during a fight, asking
`UnitIsDead` only (Forever makes health secret, see Pets'
FOREVER_API_FINDINGS); without unit filtering, PLAYER_REGEN_ENABLED times
it. Left out: a group or raid, `IsInInstance`, an unreadable GUID, a switch
to a second live mob, still in combat `GRACE` (2) seconds after the death,
a tap-denied mob, the player dead, over 10 minutes. Saved account wide as
`killTime[character GUID][tally key] = { n, avg }` (never rename), a running
mean over the last `KEEP` (20) fights. The Stats pace (time between kills)
is untouched. Not yet seen in game: whether UNIT_HEALTH fires for the target
on Forever. Tested in `tools/test_killtime.lua`.

Per mob, not per combat (2026-12-05): the owner saw a blank column after
days of play. His save showed a few fights for solo alts and none for his
main, who levels in a party and chains pulls. Now a party counts (a raid
or instance does not), and each mob has its own clock: it starts at combat
start for the mob that started it (picked within `GRACE`, 1 second), or
when a mob picked out of combat joins (`UnitAffectingCombat("target")`
turns true); it stops when that target is seen dead. A mob already in
combat when picked later, or left alive for another mob, is skipped. A
0.2 second `C_Timer` ticker looks at the target only during combat;
UNIT_HEALTH still helps where the client sends it. The paragraph above
gives the first rules.

A mob killed in a second zone changes key from its name to the zone's (`Tracker:IsSplit`). A zone's line with no fights of its own reads the name's record, and its first fight carries on from a copy of it (2026-12-04), so the time does not start over. The name's record is left as it was. Tested in `tools/test_killtime.lua`.

## Bronze Plate buttons (2026-12-04)

The owner picked style 4 of the button mockups for every button in all five
addons. `Widgets.CreateButton` draws it; the colors and painting live in
`UI/Theme.lua` (`bronzeTop`, `bronzeBottom`, `bronzeLitTop`,
`bronzeLitBottom`, `plateTop`, `plateBottom`, `plateShadow`;
`Theme.PaintPlate`, `Theme.PlateLabel`, `Theme.PlateSheen`), the same in
every addon.

- Main button (`opts.primary`): face fades from `bronzeTop` to
  `bronzeBottom`, 1 px `metal` edge with an `accent` top edge, a faint
  `accentHi` line inside the top, words `accentHi` with a black shadow.
  Under the mouse the face goes to `bronzeLit*`, the edge to `accent` and
  the top edge to `accentHi`. No glow, at rest or under the mouse.
- Other buttons: face `plateTop` to `plateBottom`, `border` edge, `accent`
  words; under the mouse the edge goes `accent` and the words `accentHi`.
- Held: the face drops a step darker (`Theme.PLATE_PRESSED`) and the words
  move down 1 px. Disabled words stay in their dim key.
- Danger buttons keep `loss` words and edge on the plain plate.
- The Blizzard window style still dresses buttons in the game's red with a
  gold label; nothing there changed.
- A button's words keep their own look on a see-through panel
  (`Theme.KeepOwnLook`, set in `Widgets.CreateButton`): the outline made
  them look smudged until the mouse came on (2026-12-10). A face handed to
  `SeeThrough:AddGlass` (the Zone Board's buttons) takes the outline again.
- One bronze button a card: the Your Run card's Close is a plain plate
  beside the bronze Save This Farm.
- The old solid gold face with dark "ink" words, the bevel and the halo are
  gone from buttons. Switches and picked segments still use gold and ink:
  they are not buttons.

## One Settings window (2026-12-04)

The owner said build it (2026-12-04), from the one-settings mockups and
word tables. One window for every Blackthornes addon, 940 by 580, in the
house look: the name "Settings" in the top left corner (no plate), Find a
Setting in the title row, the minimize and close gems. Three columns:
All Addons and each loaded addon on the left, with the owner's emblem
under them; the picked addon's pages in the middle; that page's rows on
the right, one setting a row on dark glass, the control at the row's
right end, with the hand-drawn scroll bar.

- `UI/OneSettings.lua`, FILE_VERSION 1, is the same file in all five (a
  fix to it belongs in all five). Every copy signs up in
  `_G.BlackthornesOneSettings`; the highest FILE_VERSION builds the window
  (the first loaded on a tie). `ns.OneSettings:Join(key, entry)`,
  `:Open(addonKey, pageKey)`, `:Toggle()`, `:IsShown()`. The entry fields
  are listed at the top of the file.
- A page's rows are built by the addon that owns them, with its own
  widgets and words, the first time the page shows, through a kit:
  `kit:Section`, `:Row`, `:Switch`, `:Pick` (a pick bar for two to four
  short words, else a drop-down; `control.choose(value)` picks one),
  `:Button`, `:Confirm`, `:Stepper`, `:Box`, `:Note`, `:Custom`,
  `:Reload`. Each control reads its value again every time its page shows
  (`kit:OnSync`), so no Refresh list is needed.
- All Addons pages: Visual Styles, Panels, Arrows, Tooltips, Sounds,
  Sharing, What's New, About. A page with nothing on it is left out. The
  shared rows set every addon at once: each addon's `write` (the quiet
  writer it gives UI/SharedChoices.lua) and `set` (windowScale,
  oneWindow, resetWindows), the look choices through
  `SharedChoices:SetLook`, Mute All Sounds through `SharedChoices:SetMute`.
  One Window and Window Locations are written once
  (`OneSettings.ONCE`). Each addon adds its own section to Tooltips,
  Sounds and Sharing (`entry.parts`) and its "<Addon> Settings:" Set
  Default on Panels (`entry.restore`).
- Rows that fold two settings into one choice keep both saved keys: Quest
  Count and Kill Count (Off, Above, Below, Left, Right) write the old
  switch and the old side. No saved key changed name.
- The emblem: `Media/OneSettings/Disc.tga`, `Ring.tga` and `Center.tga`,
  made by `tools/make_emblem_art.py` from the owner's two pictures
  (never redrawn, only scaled). The ring turns once about every 50
  seconds by the game's Rotation animation, only while the window shows
  and Motion is Full (`OneSettings.MayTurn`).
- The one window's gear opens the All Addons pages here. Until an addon's
  own pages move in (steps 2 to 4 of the build), its entry in the left
  column holds one row that opens its old Settings. Step 5 takes the old
  pages out.
- Tested in `tools/test_onesettings.lua`, which also checks that every row
  of the old Tooltips, Sounds and Sharing pages has a place on the new
  ones.

### The old pages out (step 5, 2026-12-04)

The old Settings window and its pages are gone: `UI/SettingsPages.lua`
(and its TOC line), `tools/test_settingsscroll.lua` and the page code in
`UI/Settings.lua`. What stays in `UI/Settings.lua`: window sizes and
spots (`ApplyWindowScale`, `ApplyTrackerScale`, `ResetPositions`,
`ResetTrackerSpot`, `ResetSpotsSpot`), `SETTING_KEYS` and
`RestoreDefaults` (the "Farmer Settings:" Set Default on All Addons,
Panels), `ConfirmButton`, the game's AddOns options entry, the slash
commands, Farmer's pages (`SettingsUI.OnePage`), `WriteShared` and the
Join.

- `SettingsUI:Show(pageKey)` opens the one window on Farmer's pages. Old
  page names map through `SettingsUI.OLD_PAGES`: `windows`, `general` and
  `advanced` are Panels, `experimental` is Kills & Loot, and `tooltips`,
  `sounds`, `sharing`, `all` and `about` open All Addons. `Hide`,
  `IsShown`, `Toggle` and `ShowAllAddons` ask the one window, and
  `Refresh` calls `OneSettings:Refresh()`.
- Settings is no longer a tab window of Farmer's. The Settings tab
  (`UI:ShowTab("settings")`, `FarmerTabs:Open("settings")`) opens the one
  window and keeps the tab showing lit; the main window stays up. The XP
  bar's Settings opens Kills & Loot. `UI.SettingsNeed` is gone.
- `Widgets.FitStepper` (the See-Through pick on the Panels table) moved
  from the old pages into `UI/Widgets.lua`.
- `UI/OneSettings.lua` is FILE_VERSION 3, the same as in the other four.
- Tests reach rows through `env.SettingsRows`, `env.SettingsControl`
  (with an `nth` for a label used twice on a page), `env.Descendants`,
  `env.Click` and `env.SettingsFind`. The fake game's `SetParent` keeps
  children, so a row's controls are found under it.

## Screens with less clutter (2026-12-04)

The owner approved before/after mockups for each Farmer screen on
2026-12-04 and asked for them built. Rules: section names in Title Case one
size up (column headings stay caps, as on Rankings); no helper or second
lines a hover or the layout can carry; no "A · B" or "|" joiners;
Label: Value; one number leads. Built in batches:

- Kills & Loot (`UI/Tracker.lua`): headings This Session, Fishing,
  Gathering at `normal` size; the toolbar no longer says This session; the
  This session / All time line shows once (`TrackerUI.columnsShown`); a
  card's "N more kills for drop rates" is the bar line's `tip`, shown on its
  hover (the row takes the mouse but never lights).
- Slim Bar (`UI/SlimBar.lua`): wide spaces instead of "|"; "Click the bar
  to keep the list open." is a tooltip as the list opens (`SlimBar:Tip`).
  The timer's Pause hover is one sentence.
- Run Recap (`UI/Recap.lua`): title "Your Run: 42m in Zone" (or "Last
  Time:"), what you made leads (`RecapUI.made`) with "+N%" beside it, the
  usual on its hover, then "An Hour: / Kills:" (`RecapUI.stats`).
- XP bar (`UI/XPBar.lua`): one line over the bar ("Level 12 in about 1h
  43m" left, hand-in right), "Level 11: x / y (z%)" on it, nothing under
  it. Played, This Level, the pace and This Session are the hover card's
  first row (`XPBarUI.StatusLine`).
- Rankings (`UI/Rankings.lua`): chips and band names in Title Case; a
  band's note is its hover (`RankingsUI.HeadingTip`), Not Ranked Yet adding
  "Ranked after 20 kills."; the price source is the Per Kill heading's hover
  (`Widgets.SortableHeadings` takes `opts.more[key]`, a string or function);
  no footer, the list runs to just over the version.
- Stats (`UI/Stats.lua`): the four tiles are one line (`StatsUI:PlaceTiles`):
  "Gold an Hour:" big with an arrow and % against your usual, then three
  Label: Value pairs; each old note is its hover, plus the break note on
  Gold an Hour. Card names in Title Case; the line under each name and the
  "same in both views" tag are the card head's hover. No footer.
- Loot table (`UI/LootTable.lua`): Worth per kill leads big and green with
  "per kill" beside it, "Kills: / Coin:" under it; the status is the Rate
  heading's hover (`LootTableUI.rateNote`), "Killed at" the Map button's,
  the price note the Per Kill heading's. The places never push the list
  down now. The search's By Zone chip is Title Case.
- Rares and Treasures (`UI/RaresView.lua`): the top line is the zone's name
  where you are; rows are one line (the spot and drops are on the hover);
  no Settings footer.
- Zone Board (`UI/ZoneBoard.lua`): tabs read Finish and Best; no "N to go"
  line; a Finish row's place is its hover (`ZoneBoardUI.RowPlace`), and the
  target tip adds it too. The footer keeps only "N hidden here. Show Again".
- Goals (`UI/Goals.lua`): no milestone pill (the bar's ticks mark them and
  the cheer still plays), no "N left" line. The Places list has no "Nearest
  first" line and no hint; the row hover says what a click and a
  Shift-click do.
- Saved Farms (`UI/SavedFarms.lua`): section names Title Case, one size up.
  Last Farm is one lit row (time and gold on the right, when and how many
  on its hover, no glow). "Done: 2 of 3". The right-click help is each
  row's hover, not a footer.
- Fishing panel: Caught: and Total: on one Label: Value line, on the strip
  too. The lure list heading reads Your Lures.
- Gather Route: "Gather Route: zone", "Best Zone: zone" with gold an hour
  and spots on its hover (`GatherRouteUI.BestTip`), no stops footer. Gather
  to Cap: "Mining: 87 / 150"; the gold note is the row's hover. STOP, AWAY
  and STATUS stay caps (column headings).

## The Polestar tab (2026-12-05)

The owner asked for it and said build it (2026-12-05). `Logic/Polestar.lua`
is the same file in all five addons (FILE_VERSION 1); a fix to one belongs
in all.

- Settings: All Addons > Every Arrow > "Arrow:" (deDE "Pfeil:") replaced
  "Use TomTom:". It lists Blackthornes and whichever of TomTom and Polestar
  are installed, and is hidden when neither is. Saved as `arrowBy`
  ("ours", "tomtom", "polestar"; shared through `UI/SharedChoices.lua`,
  written by each addon's WriteShared through `ns.Polestar:SetBy`). Unset
  keeps the old rule: TomTom when installed and `useTomTom` is not false.
  Polestar is never picked by default. `useTomTom` stays (never rename) and
  in step: `TomTomLink.IsOn` reads `arrowBy` once it is set, and
  `TomTom:SetOn` (the slash command) moves `arrowBy` too.
- With Polestar picked, each arrow driver calls `ns.Polestar:Take(state)`
  in place of `ns.TomTom:Take(state)` (same returns: shown, put away) and
  `ns.Polestar:Clear()` in place of `ns.TomTom:Clear()`. The place goes to
  one shared "Blackthornes" tab in Polestar's guide panel, one `goto` step
  per addon's place, newest first. Polestar plans the trip, draws its own
  arrow, and follows our tab only while it is the open tab.
- The arrow state skips our trip while Polestar wants the place
  (`ns.Polestar.Wants(target)` before `ns.Travel:Use`), so our step box,
  world map line and minimap trail stay away. `UI/TravelMap.lua` and
  `Logic/Travel.lua` did not change.
- Put away: the player closing our tab forgets the arrow (seen through
  `Polestar.Engine.TabIds()`). Our arrow put away (X, arrival, a newer
  Blackthornes arrow, a dungeon) takes its step out; the last step out
  closes the tab. A tab Polestar will not open (six tabs, logging in)
  leaves our pill and trip, and is asked again after 10 seconds.
- Polestar calls (GPL, nothing copied, all inside a pcall):
  `Polestar.Lookup.RegisterPlanner("blackthornes", build)`,
  `Polestar.Lookup.Guide("blackthornes", "1")` (opens tab
  `lookup/blackthornes/1`), `Polestar.API.ReplaceSteps` (API.version 1;
  another version counts as not installed), and `Polestar.Engine.TabIds`,
  `GetTabs`, `CloseTab`. Step coordinates are 0 to 100.
- The five copies share `_G.BlackthornesPolestar` (sources by addon folder
  name, `putAway`, `open`); the highest FILE_VERSION's functions run it.
- Read against Polestar 0.4.3.1. Tested with a fake Polestar in
  `tools/test_polestar.lua` (the same file in all five).
- Each place gets its own step key (FILE_VERSION 2, 2026-12-15). Polestar
  knows a step by its goals' verbs and ids: a goto's `location`, else its
  map. With the map alone, every place in one zone was the same step, so a
  place reached left the next one there checked off at once (Take Me There
  showed Polestar's check mark and 100%). `Board.Offer` names each new
  place (`source.place`: key, `time()`, count) and `Board.Steps` passes it
  as the goal's `location`. Read against Polestar 0.5.0.2
  (`Own.stepParts`, `Engine.ReplaceSteps` in Core/Engine.lua). Farmer's own
  Goals, Grind to 60 and Gather Route tabs do the same (2026-12-15):
  `PolestarGoals.NewStamp()` names the tab each time it is opened, and
  `PolestarGoals.Place(kind, stamp, part)` is each goto's `location` (part:
  the goal's item, the mob and zone, or the stop's map and spot). Guarded in
  `tools/test_polestargoals.lua`, `test_polestargrindsteps.lua` and
  `test_polestarroute.lua` (its fake Polestar keeps done marks by key, as
  Polestar's save does).

No doubled minimap line (the owner, 2026-12-08): while `arrowBy` is "polestar", `UI/TravelTrail.lua` (shared) lays no trail dots (`TravelTrail.PolestarGuides`), since Polestar draws its own minimap line. Another pick brings them back. Tested in `tools/test_travelcorpse.lua`. Farmer's Gather Route minimap (`UI/RouteMap.lua`) also leaves its lines out then and keeps the stop rings; the world map keeps the whole loop (`tools/test_gatherroute.lua`).

## Level Up tab (2026-12-05)

The owner said "build it" from mockups whose words he approved (handoff
brief farmer-level-up-tab.md in the project files). This is the third try at
"grind 1 to 60"; nothing of "Grind to 60 (taken out)" comes back. It lives in
the Grind tab, covers the zone you stand in only, and ranks by gold per kill.

- `Logic/LevelUp.lua`: the band (`Rankings.NEAR_BELOW` under to `NEAR_ABOVE`
  over, through `Rankings.PlayerLevel`), the rows (from `ZoneBoard:List`, so
  rares, bosses, guards, critters, strays and dungeon mobs stay out; elites
  seen in game go to `levelUpLeftOut`, kept apart so the Zone Board keeps
  them), the order (still to measure first, nearest first; then measured by
  Per Kill, Rankings' own number, cached by key and kills), the lead line and
  Move On (current mob measured and a better one leads, or a level up brings
  a new mob in; Stay Here keeps the pair; a kill of the new mob or standing
  within 35 yd makes it Kill Now), the chat line and sound (`ns.Muted()`
  first), Skip and Stay Here (this session only), Take Me There, the arrow
  (a `ZoneBoard:Camp` with `levelUp = name`; it waits for Show the Way, then
  Move On turns it).
- `UI/LevelUpView.lua`: drawn over the Grind tab's list like RaresView. The
  lead line pieces (`MakeLead`, `FillLead`) are shared with the mini panel.
  Headings sort (`levelUpSort`; none clicked is the lead order).
- `UI/LevelUpMini.lua`: the mini panel. Gold words "Level Up", round
  See-Through button, fold gem, gold switch that turns it off (no red X).
  Spot `farmer.levelupmini`, fold key `LevelUpMini`, see-through id
  `levelup` (`levelUpMiniSeeThrough`; the button flips Off and
  `levelUpMiniLast`, More by default).
- `UI/ZoneBoardTarget.lua` now takes a host: `Watch(row, host, armOnly)`.
  A host has `frame` and may have Pick, Go, RowMenu, Stripe, RowPlace and
  Wheel. The Zone Board passes none and works as before.
- Saved keys: `levelUpTab` (nil off), `levelUpMoveOnAlert` (nil on),
  `levelUpMini`, `levelUpMiniSeeThrough`, `levelUpMiniLast`, `levelUpSort`,
  `levelUpLeftOut`. Never `grindTo60*`, `grindElites` or `grindPlan*`.
- `grindGives = "levelup"` is the chip, first in its own group, read only
  while the switch is on. Route Mode, Current Zone Only, Draw on Maps and
  Leveling Mode became switches at the same time.
- Arrival put-away comes from the all-arrows change ("Goal arrow puts
  itself away a moment after you arrive"), which covers this arrow too.
- Tests: `tools/test_levelup.lua`, `tools/test_seethroughpanels.lua`.

### Go To and the Grind to 60 name (2026-12-06)

- The owner asked: when no mobs in the zone you stand in meet the band,
  look for the closest zone whose mobs do, let the player pick any zone
  that fits, and give a Take Me There for the recommended one and the
  others. Mockup: farmer-level-up-away in the project's mockups.
- `LevelUp:Away` walks the Grind tab's mob spots (`Grinding:Kept`) once per
  stamp, with the same left-out rules (`ZoneBoard.LeftOut`, elites seen in
  game, skips) and groups them by zone. Each zone row is its first mob by
  `LevelUp.Order`, with `away`, `count` and the levels of all its mobs.
  Zones the arrow can measure come first, nearest first; other continents
  after, most mobs first. View state "away", lead mode "go".
- The lead says "Go To:", the zone, its levels and the mob to kill first,
  "Mobs:" and Distance, with Take Me There (Forget Arrow once it points)
  and Skip. Skip on a zone sets `LevelUp.zoneSkips` (this session). The
  table switches to ZONE, LEVEL, MOBS, KILL FIRST, DISTANCE with a Take Me
  There button on every row (sort kept this session only,
  `LevelUpView.zoneSort`). Click to target is off for zone rows. On the mini
  panel a left-click on a zone row is Take Me There.
- No chat line or sound in Go To. Walking into the zone clears `goZone`
  and the normal Kill Now takes over; an arrow you asked for turns to the
  first mob.
- The owner renamed the feature "Grind to 60" (chip, mini panel title,
  Settings "Grind to 60 Tab:") and made the tab on by default
  (`levelUpTab`: nil on, false off). Saved keys keep their levelUp names;
  the old `grindTo60*`, `grindElites` and `grindPlan*` keys stay unread.
  `tools/test_nogrindto60.lua` still refuses the old `L["GRIND TO 60"]` and
  `L["Grind to 60:"]` keys; the new ones are `L["Grind to 60"]` and
  `L["Grind to 60 Tab:"]`.
- Tested in `tools/test_levelupaway.lua`.
- Bug pass 2026-12-06: Per Kill and the rows' stamp also hang on
  `Rankings.outsideVersion` (`LevelUp.Prices()`), so Vendor Prices, Exclude
  Rarity and My Data Only reach the view at once; `LevelUp:Tick()` lays the
  rows out again when it moved. When Tick moves the lead line it draws the
  view and the mini panel itself (both ask it; the second heard nothing).
  Tested in `tools/test_levelupsync.lua`.
- Mini panel size, eye and edge (the owner, 2026-12-06): a corner grip
  drags its width (`StartSizing("RIGHT")`, saved `levelUpMiniWidth`,
  230 to 600; the height follows the rows), and the gold grip beside the
  corner scales it as Kills & Loot's does (`levelUpMiniScale`, percent,
  right-click Normal). Both go back with the window spots
  (`LevelUpMini:ResetPlace`, also from `SettingsUI:ResetPositions`). Rows
  and the lead line grow to fit wrapped names (`RowHeight`, `LeadHeight`).
  Each mob row and the lead line wear the Zone Board's heat map eye
  (`ZoneBoardUI.Eye`, shown while Kill Heat is on; `Logic/Heat.lua`'s
  Changed calls `LevelUpMini:Eyes`). The gold rim gave way to Kills &
  Loot's plain edge, halo and header. Tested in
  `tools/test_levelupminisize.lua`.
- Skips kept (the owner, 2026-12-06): Skip on a mob, and on a Go To
  zone, is saved per character as `levelUpSkips[GUID] = { mobs = {
  [zone] = { [name] = true } }, zones = { [zone] = true } }`
  (`LevelUp:SkipStore(make)`; reading never writes). A GUID that can't be
  read keeps the skip in `LevelUp.session` only. Not part of Set Default.
  Stay Here still lasts the session. Tested in
  `tools/test_levelupkeepskips.lua`.

### Grind styles (2026-12-07)

- The owner tapped "Build all four" on the grind styles mockup, words as
  drawn (farmer-grind-styles in the project's mockups). One choice,
  "Grind Style:", saved per account as `levelUpStyle` (nil = New Mobs
  First, "gold", "xp", "easy"; part of Set Default). The tab's top row
  has it left of "Mini Panel:" (`GrindingUI.styleMenu`, `PaintStyle`), the
  mini panel's header has a small one left of the round button
  (`LevelUpMini.style`, as wide as the header leaves room). Both call
  `LevelUp:SetStyle`, which starts the lead line over as Kill Now (no Move
  On alert) and redraws once. The style is part of the stamp.
- `LevelUp:Context` (once a layout) and `LevelUp:Score(row, ctx)` fill
  each row: `killTime` (Logic/KillTime.lua) or `killTimeGuess`, `seconds`
  (Stats:SecondsPerKill own pace, else Kill Time plus `LevelUp.Gap`, else
  pace on mobs within 2 levels from `LevelUp:ByLevel`, else pace overall,
  else 30 s), and `value`: Most Gold `perHour` (Per Kill at 20 kills, else
  `CachedEstimate` from Rankings:Entry plus coin by level, `perKillGuess`),
  Fastest Leveling `xpHour` (`XP.mobs[name].base / baseKills` from 3
  kills this session, the bonus in the chat line taken off by `XP.Bonus`;
  else `LevelUp.XPGuess`, the usual level formula with grey mobs at 0).
  `ByLevel` is kept a minute. A guess shows "~" in the muted color.
- `LevelUp.Order(rows, style)`: gold and xp by value, easy by Kill Time,
  then nearest; every ranked row gets its number. Easy Kills' band tops
  out at your level. Move On: gold and xp only for 15% better
  (`LevelUp.Beats`, `BEAT`), easy only on a level up
  (`LevelUp.MoveOnWanted`). Most Gold with no row priced is state
  "noprices": "No prices yet. Open the auction house once."
- Columns per style (`LevelUpView.STYLE_COLUMNS`): KILL TIME, PER HOUR,
  XP PER KILL and XP PER HOUR are new and do not sort (no hover words were
  approved for them); a saved sort on a column the style lacks reads as
  the style's own order (`SortFor`). PER HOUR and XP PER HOUR carry a short
  bar, the row's share of the best (`view.best`). Dropdown options may
  carry `tip`, a one-line hover (UI/Widgets.lua).
- Gold Per Hour and Gold Per Kill (the owner asked, 2026-12-07): Most Gold
  became Gold Per Hour and keeps the saved value "gold", so an old save
  needs no move. Gold Per Kill is "goldkill": Score works out Per Kill as
  Gold Per Hour does, then `value = perKill`. Its columns are New Mobs
  First's (no KILL TIME or PER HOUR); the lead says "Per Kill:"; Move On
  waits for 15% better; no price known is "noprices" too.
- Tested in `tools/test_levelupstyles.lua`.

### All Zones (2026-12-07)

- The owner asked for it, so the list isn't tied to the zone you are in; words "All Zones:" and the hover "Adds mobs from
  every zone to the list." Saved per account as `levelUpAllZones` (nil
  off, true on; part of Set Default). Off by default.
- On, `LevelUp:View` adds `LevelUp:Others` to the rows here: every other
  zone's mobs in the band from `Grinding:Kept` (the same gathering Go To
  uses, `LevelUp:Gather`, filled by `LevelUp:Fill`), left out the same
  way. They carry `other = true` and sort in the same `LevelUp.Order`, so
  the Grind Style ranks across zones; rows with no yards (another
  continent) come after. WHERE shows the zone for an `other` row
  (`LevelUpView.WhereText`). The flag is part of the stamp; while the
  spots are still laid out the view waits ("wait"), like Go To.
- The tick measures rows here every second and `other` rows
  `LevelUp.FAR_SLICE` (20) a tick in turn (the lead and the Move On mob
  always), so a long list costs the same each second.
- The tab's top row has an "All Zones:" switch left of "Grind Style:"
  (`GrindingUI.allZonesSwitch`, `PaintAllZones`). The mini panel's header
  had no room: its right-click menu (`LevelUp:HeadMenu`) has "All Zones:"
  with On or Off after Show Skipped. Both call `LevelUp:SetAllZones`,
  which starts the lead over as Kill Now.
- Tested in `tools/test_levelupallzones.lua`.
- The lead follows a mob by name and zone (`LevelUp.currentZone`, the
  Move On's `toZone` and `fromZone`; 2026-12-07). With All Zones on, a
  name in two zones (Crushridge Ogre in Hillsbrad and Alterac) made Kill
  Now jump to the other zone's row and stay, and Skip on that row let go
  of the lead here. Guarded by `tools/test_deepaudit.lua`.
- The mini panel shows only the lead at first (the owner asked,
  2026-12-08): `MakeLead(frame, true, host, true)` gives it a bigger face
  (`LevelUpView.BIG_FACE_SCALE`), a "title" name and a "normal" tag, with
  the words at `BIG_NAME_LEFT` (`lead.nameLeft`, read by `FillLead`). A
  "Show More" / "Show Less" strip at the foot, as on the Zone Board, opens
  the next mobs; kept as `levelUpMiniOpen` (nil the lead only, true open;
  never rename). No strip when nothing follows the lead. Borderless, the
  strip shows only under the mouse with yellow words. Tested in
  `tools/test_levelupminimore.lua`; older suites open it first.

## Goal places and Polestar (2026-12-06)

- A goal leads with the best drop chance among places you can farm now:
  no more than `Spots.GOAL_LEVELS` (2) over your level, and your skill
  takes it (the owner's ask). `Spots.GoalPick`, the third return of
  `Spots:For`, picks from every place, not only the best six. The Goals
  card's place line shows it, and the goal arrow leads with it when it is
  a mob and nothing is pinned; a node walk keeps going to the nearest
  node. Tested in `tools/test_goalpick.lua`.
- Polestar picked under "Arrow:" and a place with no spot ("any capital
  city", mode far or here): our pill stays hidden
  (`ArrowUI.NowhereForPolestar`). Tested in `tools/test_arrowhidden.lua`.
- `Goals:Set(name, amount, itemID)`: Tradeskills' Gather tab hands the ID;
  kept as `goal.id`, so a vendor item never looted shows its icon and is
  counted by ID. Tested in `tools/test_goalicons.lua`.
- Goals tab in Polestar (the owner said build it as mocked up,
  2026-12-06): `Logic/PolestarGoals.lua`, Farmer only. With Polestar
  picked and a goal followed (not a camp or pinned place), every open goal
  is a step in one tab "Goals" (`lookup/blackthornesgoals/1`): a goto to
  the GoalPick place, a note with the count, a note "24% drop chance,
  level 40 to 42". The followed goal first, goals with nowhere to point
  last. Counts moving swap the steps (ReplaceSteps, only when `Key()`
  changed); Arrow:Follow (a card clicked) closes and opens the tab on that
  goal; the player closing the tab turns the goal arrow off; another arrow
  picked or the arrow off closes it. Polestar moves on by itself at a
  place, so our arrival hold is skipped. A tab turned down is asked again
  after 10 seconds. Tested in `tools/test_polestargoals.lua`.

## Grind to 60 with Polestar, and no rares (2026-12-06)

- With Polestar picked, a Grind to 60 lead stays in Polestar's tab when
  you reach it (`ArrowUI.KeptOnArrival`); Grind to 60 moves it on to the
  next mob or zone. It goes only on Forget Arrow, the red X or the tab
  closed. Every other arrow keeps the arrival rule. Our pill and TomTom
  still put a Grind to 60 arrow away on arrival, as asked 12-05.
  Tested in `tools/test_polestargrind.lua`.
- Grind to 60 leaves out every shipped rare (`ns.RareData`), named mobs
  (one word then "the", or a title first word, `LevelUp.TITLES`) and
  elites, rares and bosses seen in game, with or without the Zone Board,
  in the rows, the lead and the Go To list (`LevelUp.LeftOut`). Tested in
  `tools/test_levelupnorares.lua`.
- Grind to 60 tab in Polestar (the owner, 2026-12-06: at the mob Polestar
  said "Guide complete"): `Logic/PolestarGrind.lua`, Farmer only. A
  Grind to 60 lead goes to its own tab `lookup/blackthornesgrind/1`
  ("Grind to 60"), not the shared Blackthornes tab. Step 1 is the lead: a
  goto, `{ t = "kill", target = name }` (no quest, so Polestar keeps the
  step open until the player ticks it; a step of only gotos ends on
  arrival) and a note `Kills: %d/%d` (or `Kills: N` once measured). Up to
  `NEXT` (4) steps after it: the rows Grind to 60 lists next (or Go To
  zones). A kill swaps the steps (ReplaceSteps when `Key()` changed); a
  new lead closes and opens the tab on it. Closing the tab is Forget
  Arrow; the arrow off closes it. Polestar read at 0.4.4.2. Tested in
  `tools/test_polestargrindsteps.lua`; `tools/test_polestargrind.lua`
  takes either tab.
- Bring Back (the owner said build it as mocked up, 2026-12-06; mockup in
  the project's Docs/mockups/farmer-grind-bring-back): a right-click on a
  Grind to 60 row (`LevelUp:RowMenu`) lists, under a grey "Skipped:", the
  mobs skipped in the zone you stand in, then the zones skipped on the Go
  To list (`LevelUp:SkippedHere`), each with a gold "Bring Back" at the
  right; a click runs `LevelUp:BringBack(name, zone, isZone)`, which takes
  the saved skip off. `HideMenu:Open(choices, most)` takes a `head` kind
  (grey, no click) and an action's `back` word; old menus still stop at
  four lines, a long one at `HideMenu.LONGEST` (9). Words copied from
  Butler. Tested in `tools/test_levelupbringback.lua`.
- The Skipped window (the owner said build it as mocked up, 2026-12-06;
  mockup in the project's Docs/mockups/farmer-grind-skipped-window.png)
  replaced the list inside the menu. A row's right-click is Take Me There,
  Skip and "Show Skipped"; a right-click on the mini panel's top bar is
  "Show Skipped" alone (`LevelUp:HeadMenu`), so it opens when every row is
  skipped; `/farm skipped` toggles it. `UI/LevelUpSkipped.lua` lists every
  skipped mob in any zone (name, zone in muted, Bring Back) under "Mobs:",
  then skipped zones under "Zones:" (`LevelUp:SkippedAll`), in the mini
  panel's plain edge and "levelup" glass with the close gem; up to 8 rows,
  then it scrolls. LevelUp's Redraw draws it while open. Spot key
  `farmer.levelupskipped`. `SkippedHere` and the "Skipped:" word are gone;
  HideMenu keeps its `head` and `back` kinds. Same test file.

## Take Me There on Rankings (2026-12-07)

The owner asked for it. Right-click a mob on the Rankings board: Open
Loot Table, Take Me There, then the hide line. `Rankings:Camp(entry)`
builds a one-mob camp from the mob's database spot (the Where column's
zone, place and coords), else from the zone of the first place you farmed
it in; with neither, the menu leaves Take Me There out.
`Rankings:TakeMeThere` hands the camp to `Arrow:Grind`, so the arrow
follows the "Arrow:" choice (ours, TomTom or Polestar) and puts itself
away on arrival like the other camps. No new words: "Take Me There" was
already in all six languages. Tested in `tools/test_rankingstakeme.lua`.

## Lock Panels (2026-12-08)

From a player's ask, built on the owner's yes. A round gold lock gem sits on
Kills & Loot (left of the fold gem), the Zone Board (left of its fold gem)
and the Grind to 60 mini panel (between the Grind Style menu and
See-Through). It shows with the panel's other hover controls when
borderless. A click locks or frees that panel; the shackle shuts when
locked. "Lock Panels:" under Snap Panels on the Settings Windows page locks
or frees all three and shows on only when all three are locked.

- Code: `ns.PanelLock` at the end of `UI/PanelSnap.lua` (kept out of a new
  file so the update needs only `/reload`). Each panel's `OnDragStart` asks
  `ns.PanelLock.IsLocked(id)`; Kills & Loot's rows and total line pass their
  drags to the panel's, so one check holds them.
- Saved, account wide, never renamed: `lockedPanels` = { tracker,
  zoneboard, levelupmini = true }. Nil means free; nothing is locked by
  default. In `SETTING_KEYS`, so Set Default frees all.
- The size grips and Move Windows still place a locked panel. The folded
  round button keeps its own drag.
- The route window joined on 2026-12-08 as "routewindow" (in
  `PanelLock.IDS`, so the switch covers all four); its gem sits left of its
  fold gem.
- Tested in `tools/test_panellock.lua`.

## Gather Route by the walk (2026-12-08)

The owner asked: the nearest node by yards isn't always the shortest trip.
With Polestar picked under "Arrow:" (`Polestar.ArrowBy()` is "polestar"),
its walking router loaded (`_G.Polestar_NavEngine`, from Polestar_Nav's
API.lua; not in Polestar's numbered API, so every call is type-checked and
inside a pcall) and its walking routes not switched off
(`Polestar.Get("nav.navRouting")`), Gather Route prices walks with
`FindMany(instance, from, targets, callback)`, which answers yards along the
walk (`job.yards`, else the cost) and does its work under the router's own
frame budget. `GatherRoute.PickNext` takes the walk from you
(`GatherRoute.WalkFrom`) and `Order`, the loop's legs and its minutes take
the walks between stops (`GatherRoute.WalkDist`). Only while a route runs,
from `Look`: one batch at a time (`GatherRoute.walks.job`), never in a
fight, `WALK_GAP` seconds apart; the walk from you (the nearest
`WALK_FROM_HERE` stops, again after `WALK_MOVED` yards), then each stop to
its nearest `WALK_NEIGHBOURS`, the two taking turns while you move. A batch
silent past `WALK_WAIT` is cancelled and not asked again; Stop cancels the
batch out. Unpriced legs count straight yards times `WALK_ESTIMATE`, legs
with no walk times `WALK_BLOCKED`. Prices are kept for the session, keyed by
`SpotKey`; once every stop is priced the loop is laid out again, once
(`walks.version` in `Kept`'s key, `walks.settled` by layout). Without
Polestar it is straight yards exactly as before. No settings, no player
words, nothing saved. Tested in `tools/test_gatherwalks.lua`.

## Gather Route in its own Polestar tab (2026-12-08)

With Polestar picked under "Arrow:", reaching the first stop of a Gather
Route left Polestar on "Guide complete" with no next stop. Cause: Polestar
keys a step by its goals' kinds and maps (`goto:<map>`), so every stop on
one map is the same step to it. The shared Blackthornes tab handed each new
stop in with `API.ReplaceSteps`, which carried the done mark of the stop
before over to it, and the guide stayed complete.

`Logic/PolestarRoute.lua` (in the TOC after PolestarGrind) gives a running
route its own "Gather Route" tab (`lookup/blackthornesroute/1`): the stop
the arrow points at, then up to four stops still to do after it in loop
order. Each time `GatherRoute.run.aimed` changes the tab is opened again
with `Lookup.Guide`, which Polestar rebuilds in its own place with nothing
done, never `ReplaceSteps`. The player closing the tab stops the route;
Stop or another arrow closes it. `UI/Arrow.lua` asks it after
PolestarGrind. Test: `tools/test_polestarroute.lua` (its fake Polestar
carries done marks by `goto:<map>` as the real one does).

The same `ReplaceSteps` trap can hit the shared tab (Logic/Polestar.lua,
all five addons) whenever one addon's place moves to another spot on the
same map after Polestar marked the first done. Not changed here.

## Rankings search box (2026-12-09)

A search box on the right of the Rankings chips' row (`RankingsUI.search`,
`UI/Rankings.lua`). Words match a mob's name, where it is, or any drop in
its worth details (`RankingsUI.Match`); a whole number keeps mobs whose
level range holds it. A matched drop that is not the best shows in the Best
Drop cell (`row.drop`). World Drops bands match by level or best item name
(`RankingsUI.BandMatch`). Rows are filtered from the board already built,
never a new build; a board of `TYPING_ROWS` mobs or more waits
`TYPING_WAIT` seconds after the last key. Columns are fitted on the whole
board, so they don't move while typing. No saved key: the words clear when
the main window hides. The box is as wide as the hint in the client's own
language. Tested in `tools/test_rankingssearch.lua`.

## Fishing options (2026-12-09)

A player's ask; the owner said build it from the mockup
`Docs/mockups/farmer-fishing-options/` in the project files, words and all.

- The Cast plaque's second line shows what the game adds on top of the
  Fishing skill: "Fishing 150 +100 / 300" (`FishingBar.SkillLine`, key
  "Fishing %d +%d / %d"). `GatherToCap.ReadBonus` reads the skill line's
  bonus (`GetSkillLineInfo`'s sixth value: lure, pole, gloves, food);
  when the client won't say, `FishingBar.Bonus` counts the lure on the
  pole only. No bonus, the line stays "Fishing 150 / 300". The bonus read
  is not yet seen in game; if Forever gives nothing there, only the lure
  shows.
- "See-Through Window:" under Fishing on the Loot page
  (`fishingBarBare`, off unless ticked, never rename): the Fishing window
  is handed to Panel Style as "fishing", but follows its own switch
  (`PanelStyle.OWN_SWITCH`), never `panelStyle`. No box, the name in the
  game's yellow over a thin line, words outlined
  (`Theme.WordsOverWorld`), the close and fold gems and size grip only
  under the mouse. The plaques and the Fishing panel strip keep their look.
- "Key Skips Lures:" under One Key Fishing (`oneKeyFishingNoLure`, off
  unless ticked, never rename): the Fish key only casts and reels in.
  Add Lure still works.

Tested in `tools/test_fishingoptions.lua` and `tools/test_onekeyfishing.lua`.

### Use Lure: on the Fishing window (2026-12-11)

The owner asked for a "Use Lure:" On and Off switch on the Fishing window.
It is a pick bar on its own row under the Lure: line, and it is the same
saved choice as Settings' "Key Skips Lures:" (`oneKeyFishingNoLure`),
turned around: no new key. Off: the Fish key casts without a lure and Add
Lure stops glowing; a click on Add Lure still works. `OneKeyFishing:
SetSkipsLures` calls `FishingBar:ShowUseLure()`, so either place shows the
other's change. The window grew 24 (HEIGHT 148) and the fishing panel's
strip moved down with it. Tested in `tools/test_fishingbar.lua`.

## The glass look with Blackthornes UI (2026-12-10)

Blackthornes UI is the sixth addon (its own repo): a glass bar along the
top of the screen and its own auction house. When it is loaded, or on and
loadable (it loads after the five), this addon draws in its smoked glass
look. Without it, nothing changes. The owner asked for this to be easy to
undo. It merged to main on his word (2026-12-11); to take it out, revert
that merge in each of the five.

- Round See-Through buttons (Farmer's `SeeThrough.Round`, Tradeskills'
  `GoldGoalUI.MakeRound`; the owner, 2026-12-10) turn into glass gems
  (`Glass.RestyleRound`): a grey disc in a thin ring, with a small ring
  whose left half is the house gold. A no-op in an addon without one.
- `UI/GlassLook.lua` (FILE_VERSION 9, the same in all five) loads right
  after `UI/HouseKit.lua`. `Glass.On()` decides once
  per session, the first time it is asked after the saved data loads. The
  player's pick of the Blizzard window style wins over glass.
- It works like `UI/BlizzardLook.lua`: it changes `Theme.colors` in place
  to the glass values (each with its own alpha, which `Theme.Unpack`
  multiplies into the caller's) and wraps the house pieces (`Titanforged`
  `Dress`, `Reach`, `Opened`, `StartGlint`; `Theme` `PaintPlate`,
  `PlateSheen`, `SetHalo`, `HeaderGlow`, `Bevel`, `HouseHeader`, `Recess`,
  `Fill`; `Widgets` `CreateTabStrip`; later `SharedWindow.AddSwap` and
  `FoldWindow.Add`).
  Each wrapper asks `Glass.On()` as it runs, so with the look off the house
  function runs as before.
- A window or panel on its own on the screen (parented to UIParent) gets
  its glass body when its flat `window` fill is made. The fill stays in the
  house code but paints nothing; its alpha and shown state go to the body
  (`Glass.Follow`), so Kills & Loot's See-Through still fades it. Its square
  `Theme.Border` lines go out. Panel gems (`Widgets.CreatePanelGems`) and
  Farmer's lock gem turn into glass gems.
- See-through palette keys (rows, hovers, borders, button faces) are mixed
  toward the glass body's middle with a raised alpha (`Tint`), so house code
  that paints a key's red, green and blue solid gets a dark grey, never
  solid white.
- Buttons are Bronze Plate in glass (the owner, 2026-12-10; follow the Bronze Plate pattern): a solid
  face, lighter at the top, smoked glass for plain buttons and bronze for
  the main one and for anything painted "on" through `PaintPlate` (a
  switch, a picked chip), lit under the mouse, a step darker held
  (`Glass.COLORS` `plateTop`, `plateBottom`, `bronze*`, laid over the same
  palette keys). The house paints the edges and the gold words with their
  black shadow (`plateShadow`). Never solid gold with dark words. Picked
  pick bar segments call `Glass.PaintPicked`.
- Below the bar (2026-12-10: the Your Run card sat over it): a window or
  panel on its own (any `Theme.Fill` on a frame parented to UIParent, and
  `Titanforged:Dress`) goes through `Glass.KeepBelowBar`. It adds
  `Glass.BarDrop(frame)` (how far Blackthornes UI's `BlackthornesUIBar`
  reaches down, plus `BAR_GAP`, 0 while it is hidden) to the top of the
  frame's clamp insets, now and on each show, keeping the house's own
  insets (it wraps the frame's `SetClampRectInsets`). Only frames clamped
  to the screen are held; anchors and saved spots are untouched.
  The frame's `GetClampRectInsets` answers the house's own insets, the
  ones `SetClampRectInsets` takes, and what the house asked for is kept on
  the frame (`frame.glassBelowBar`), shared by the five copies, so a frame
  two of them keep counts the bar once (FILE_VERSION 5, 2026-12-10).
  Before, it answered the game's insets with the bar in them, and Butler's
  tabs (`ButlerTabs:HoldTabsOnScreen` reads the one window's insets,
  `LetTabsGo` sets them back) added the bar once more on every visit:
  after seven the one window stopped a third of the way down the screen.
  Tested in `tools/test_glasslook.lua` (section 8b).
- The bar built after a panel (FILE_VERSION 6, 2026-12-12): a panel open
  at login (Kills & Loot, Goblin Gold) is built and shown before
  Blackthornes UI builds its bar, because that addon loads after the
  five. Read only as a frame showed, the bar was never counted for such a
  panel until it was closed and opened again. Each copy now keeps its
  frames in a weak list. `Glass.BarCame` runs once on
  `PLAYER_ENTERING_WORLD` (`Glass.barWatcher`): it hooks the bar's OnShow,
  OnHide and OnSizeChanged (`Glass.WatchBar`) and holds every kept frame
  again (`Glass.BarMoved`, which does nothing while the bar is where it
  was). Nothing is hooked without the glass look. The watcher is its own
  frame, as the file's `ADDON_LOADED` one is, because `ns.RegisterEvent`
  takes different arguments in the five addons.
- The bar moved (FILE_VERSION 7, 2026-12-14): Blackthornes UI's Unlock
  Bar lets the player drag the bar anywhere and leave it there. Only a bar
  whose top is at the screen's top (within `Glass.BAR_TOP_SLACK`, 2 units)
  counts in `Glass.BarDrop`: one left lower down holds no window under it.
  A drag fires no OnSizeChanged, so `Glass.WatchBar` also hears the bar's
  SetPoint (`hooksecurefunc`; Blackthornes UI sets it again at each drop),
  reads it then and once more on the next frame, and `BarAt` counts the
  bar's top too. Tested in `tools/test_glasslook.lua` (Unlock Bar section).
- In a fight (FILE_VERSION 8, 2026-12-15, from the speed and save
  check): a window holding a secure button (Pets' Feed button and Pet
  Strip, Butler's Bags, Farmer's fishing bars) is protected, and the game
  blocks an addon changing it in a fight. The bar can move in a fight
  (Blackthornes UI fits it again on UNIT_AURA), so `Glass.BarMoved`, a
  kept frame's OnShow and the house's own `SetClampRectInsets` skip a
  frame whose `IsProtected` answers true while `InCombatLockdown` does,
  and keep it in a weak list. `Glass.fightWatcher` (its own frame)
  listens for PLAYER_REGEN_ENABLED only while something waits;
  `Glass.FightOver` then holds each one below the bar as it is. A frame
  that isn't protected follows at once, as before. Tested in
  `tools/test_glasslook.lua` (in a fight). Not seen in game: whether
  Forever blocks SetClampRectInsets on a protected frame at all.
- The gems sit inside the window's top right corner (close at `GEM_X` in,
  middle at `GEM_Y` down; fold and swap left of it), where the house frame
  has them on its rim (2026-12-10: they sat over Butler's Bags button and
  Equipment's Settings tab). A window with a button or tab up there asks
  `Glass.GemRoom(frame)`: how far in from the right edge a button beside
  the gems starts, clear of all three plus `BESIDE_GAP`; 0 with the look
  off. Butler's Bags (`UI:PlaceBagsButton`) moves up beside the gems, in
  line with them, as mockup 11's Scan button sits; inside the one window
  the gems are put away, so `ButlerTabs` Bare calls `window:OnBare(bare)`
  and Bags goes back to the header row. Equipment's tab bar (`Gear:Lay`)
  stops its tabs `GemRoom` short of the right edge. Tradeskills' Scan
  Auctions (`UI:PlaceScanButton`) starts at least `GemRoom` in, at `GEM_Y`.
- A hanging tab strip's picked tab (2026-12-10: Your Bags looked
  see-through): the house paints it `header`, a faint tint meant to lie on
  a window, but a hanging tab is out over the world. `Glass.PaintTabs`
  runs after each `Select` and gives it the `window` glass the tabs at rest
  have, with a gold tint brighter at the top. Tabs inside a window keep the
  house paint.
- Corner, shadow and gem pictures are read from Blackthornes UI's own
  `Media` folder by path (`corner_fill`, `corner_edge10`, `shadow_corner`,
  `disc`, `ring`, `close_x`, `cross`). Without them the frame falls back to
  square corners and no shadow.
- The close gem (the owner's pick, 2026-12-10): a bold X from Blackthornes
  UI's `close_x` picture, drawn at `Glass.CLOSE_MARK` (0.66) of the gem so
  it spans 46% of it, on a calm red (`closeFill` 168, 62, 54 at 0.92) with
  no edge at rest and a gold edge under the mouse. With an older
  Blackthornes UI that has no `close_x`, its `cross` is drawn at 1.05 of
  the gem instead. Blackthornes UI's own close gem matches.
- The new look (2026-12-15, FILE_VERSION 9, with Blackthornes UI's new
  kit): buttons are square Bronze Plate in a thin gold edge with a bevel
  lit from above. `PaintPlate` gives a plain face a step lighter under the
  mouse and sinks it while held (darker at the top); the `PlateSheen` is
  the bevel's light line (warm on the main button); the
  `Widgets.CreateButton` wrap adds a dark line along the foot
  (`glassBevel`, faded with the face) and `Glass.OwnEdges` takes over the
  edges' `SetColorTexture`, so whenever the house paints them they come
  out gold at rest, brighter under the mouse (as far as the house's
  hover has got, `Motion:Value`), bronze's own round a bronze face and
  faded on a button that can't be pressed. A danger button, one waiting
  for its second click, one with an outline and one with a face of its
  own keep the house's edges. The `Widgets.CreateSwitch` wrap
  (`Glass.Switch`) puts out the pill and draws a groove with a diamond
  knob (Blackthornes UI's `knob_off` and `knob_on`), gold up to the knob
  when on; the house still moves the knob and says when it changes. With
  an older Blackthornes UI that has no knob art the house switch stays.
  The switch keeps Blackthornes UI's proportions: the groove a third of
  the track's height (a shade fading down inside its top), the gold a
  fifth, the diamond's art four thirds.
- A button that can't be pressed (the house's `disabled` or the game's
  `IsEnabled`, `Glass.Off`) fades its face, edge, top light line and gold
  words together to `Glass.DIM` (0.42), as Blackthornes UI's: `PaintPlate` keeps the
  main one bronze (`glassBronze` on the face), `Glass.DimWords` takes
  over the label's `SetTextColor` (the house would grey it), and the
  game's own Disable and Enable repaint through `Glass.Repaint`.
- The gems, with Blackthornes UI's `gem_light` and `gem_shine` art: a
  disc in the rim's color with the light in its body over it, a light
  inside the top, round the red one a thin dark ring two pixels out, and
  round a glass one its ring, two pixels wide, just outside it. Gems sit
  `Glass.GEM_GAP` (S(16)) apart, as the mockups', and `Glass.GemRoom`
  follows it.
  Without that art the disc is one flat color, as before.
- No new player words. No saved keys.
- Tested in `tools/test_glasslook.lua` (the same in all five): without
  Blackthornes UI nothing changes; loaded or loadable turns glass on; off,
  not loadable or missing leaves it off; the Blizzard style wins; the
  choice is read once; buttons are Bronze Plate; frames on their own keep
  below the bar; the picked hanging tab is solid; `GemRoom` clears all
  three gems. Butler's `tools/test_glassbags.lua` and Equipment's
  `tools/test_glasssettings.lua` check their windows.

## Lockboxes on the Grind tab (2026-12-10)

The owner asked for rogue lockbox tracking like ore and herbs, then said
build it over the mockup (words approved). A
**Lockboxes** chip on the Grind tab (`grindGives` "lockbox"), shown only
while the character knows Lockpicking. `Logic/Lockboxes.lua` builds the
rows, `UI/LockboxView.lua` draws them over the list (as RaresView does).

- Skill: `Lockboxes.Skill()` reads the skill lines for Lockpicking (by
  every name: English, `L["Lockpicking"]`, the client's name for skill line
  633), then the profession list, then Pick Lock (1804) alone (known, no
  number). Spots.ReadSkills skips the skill lines once professions answer,
  so Lockpicking is read on its own. Not yet probed on Forever:
  `/farm lockbox check` (hidden, through ns.KeepCheck) prints what the
  client says.
- Saved keys (never rename): `pocketLog[npcID] = { picks, items =
  { [itemID] = n }, name, zone, location, coords, minLevel, maxLevel }`,
  account wide, own play only, never shared or exported, written from
  `Tracker:PickedPocket` only when `Harvest:PocketLoot`'s third answer
  (the mob ID) is readable. `lockSkill[itemID or chest name] = N`, read
  off "Requires Lockpicking (N)" in item and world object tooltips; 0 for a
  chest you cast Pick Lock on before its number was read.
  `lockboxColumns` keeps the MOB or LEVEL heading sort.
- Rows: picked pockets ("%d in %d picks"), boxes in your drop records
  ("%d in %d kills") and the data's sources of boxes ("--"), and chests in
  the gathering record ("container" nodes) that need Lockpicking ("%d
  opened"). One row per source and box, grouped by camp, nearest your skill
  first (`Lockboxes.Nearness`). Chests have no level and show at any band.
  `Lockboxes.BOXES` holds Classic's numbers for boxes not seen yet.
- Colors: the gathering rule (orange to +25, yellow to +50, green to +100,
  then grey), Theme keys `skillOrange`, `skillYellow`, `skillGreen`,
  `skillGrey`. A box above you reads "125, you have 95", row greyed.
- Chest pins: `Containers:OnLoot` hands an opened world chest to
  `Lockboxes:ChestOpened`, which adds a `Gathering:AddSpot` of kind "chest"
  while you know Lockpicking. MapMarkers shows kind "chest" with a box icon,
  `KIND_SKILL.chest = "Lockpicking"` (My Professions Only), and a pin hover
  "%d opened". Only chests opened from now on get pins.

- The row the arrow follows has a gold edge (`LockboxView.Followed`). The
  Lockboxes and Rares views ask `Arrow:WatchCamp(fn)` to be told when the
  camp the arrow follows changes (`Arrow:Changed`), so the edge goes the
  moment the arrow is put away (2026-12-12; before, it stayed until the
  list was drawn again).
- On the Farm HUD a chest's dot is the Theme's pale gold
  (`FarmHUD.COLORS.chest`, 2026-12-12; it had no color and took the herbs'
  green). Tested in `tools/test_farmhudchest.lua`.

Tested in `tools/test_lockboxes.lua`.

## Round See-Through buttons on the panels (2026-12-10)

The owner asked for the round See-Through button that Grind to 60's mini
panel has on the other panels used out in the world: Kills & Loot and the
Zone Board (and Tradeskills' Goblin Gold). Not on Blackthornes UI's bar or
auction house.

- `SeeThrough.Round(parent, opts)` in `UI/SeeThrough.lua` draws it: a dark
  disc with its left half gold, brighter while see-through, hover
  "See-Through:". `opts.id` (a panel in `SeeThrough.PANELS`) flips that
  panel with `SeeThrough:Flip(id)` and repaints whenever `SeeThrough:Set`
  changes its level (the command, the Settings page). Otherwise `opts.on`
  and `opts.flip`.
- A click is Off, or back to the last level picked: the panel's `last` key
  (`levelUpMiniLast`, `zoneBoardSeeThroughLast`; never rename), More until
  one is picked.
- Kills & Loot keeps its own switch (`trackerSeeThrough`) and level
  (`trackerSeeThroughLevel`), so its button flips the switch
  (`TrackerUI:FlipSeeThrough`) and the level stays. It sits left of the
  lock gem, at the gems' size; the Open button anchors left of it
  (`openAnchor`).
- The Zone Board's sits left of its lock gem (`ZoneBoardUI.seeRound`) and is
  one of its borderless hover buttons.
- On a panel with no box by default (the Zone Board, the mini panel), the
  button's first click brings the box back so the level shows, and its
  Off takes that box away again (2026-12-12; before, Off left a solid box
  and no click on the button brought the bare look back). The box the
  button brought is kept as `panelBoxed[id] = "round"`
  (`PanelStyle:KeepBox(id, "round")`, `PanelStyle:FreeBox(id)`,
  `SeeThrough:Set(id, level, "round")`). A level picked on the panel's own
  Settings row or by the command writes `true` there, and that box stays:
  the row's Off is still a solid box (the owner's pick, 2026-12-10).

Tested in `tools/test_seethrough.lua`, `tools/test_seethroughpanels.lua` and
`tools/test_roundseethroughbare.lua`.

## A running route stays light (2026-12-11)

A player on Farmer 1.55.0 saw high CPU with a gather route on. Timed in the
fake game with 711 spots over 12 zones (180 where you stand): every look,
once a second, `GatherRoute:Plan()` laid everything out again, and
`Zones()` priced every zone's gathers (`ZoneHour`, then `WorthEach` for each
stop): about 880 item prices, 100 ms and 29 MB of garbage a second.

Now `GatherRoute:Layout()` keeps the zones, the route's zone, the loop's
colours (Leveling Mode) and its worth, inside one `Value` pass. It is worked
out again only when `Stamp()` (spots, gathers, settings, hide list), the map
you stand on, the kinds, the page, Current Zone Only or Leveling Mode move,
when `Kept` hands back a new loop, or after `LAYOUT_KEEP` (300 s, so moved
prices still show). `Plan()` each second only works out done, back,
resting, yards, the loop's length and the next stop: about 0.3 ms. Stop
keys (`KeyOf`) are kept by spot table, so the look builds no strings.
Test: `tools/test_routework.lua` counts prices, zone layouts and sorts
over ten still looks (1,600 prices before), and checks the map lines are
not drawn again while you stand still.

## World Drops colour pick and open bands (2026-12-14)

The owner asked for a World Drops view (Rankings) where something can be
clicked and the rarer colours show. Built from the approved mockup:

- The four tiles pick the colour the list counts. Saved per account as
  `rankingsWorldQuality` (2 to 5, green when unset; never rename). The
  count and chance headings, bars, percent, 1 in, BEST and the worth line
  follow it. The picked tile grows down to meet the list and drops its
  bottom line (`RankingsUI:PaintTile`). Under ALL the rows stay about
  greens (`WorldData(2)`).
- The sorted heading shows in `heading` yellow with its arrow, the rest
  `dim`. With no sort saved, the chance heading shows the arrow (the list's
  own order is best chance first): `Widgets.SortableHeadings` opts
  `usual`, `activeColor`, `idleColor`.
- A band row opens in place (one at a time, `RankingsUI.openBand`, not
  saved) to `witems` rows: the item icons of the picked colour that
  dropped there, most first, wrapped to the list's width. Hover shows the
  game's tooltip, Shift-click links it. No mobs, no Take Me There (the
  owner's word).
- `WorldDrops` bands now keep `items[quality][id]` (corpses) and
  `values`/`pricedBy` per colour beside the old green `value`/`priced`.
  `WorldDrops.Items(entry, quality)` sorts once and keeps the list on the
  band, which is summed again after a kill. `WorldDrops.Worth(entry, q)`.
- "RARE" was already the Rares tab's word for a rare mob (German keeps
  "RARE"), so the drops heading's key is `L["RARE (drops)"]`, cut back to
  "RARE" in English.
- The heading hovers still say "uncommon" when another colour is picked:
  new words for them wait on the owner.
- Tests: `tools/test_worlddrops.lua` (items, worth, the pick, open bands,
  wrapping, and the tab on screen).

## Shared drops, skins and creature types kept small (2026-12-15)

From the speed and save check.
- Shared drops (`sharedIn`, MAX_SENDERS 200) and guild sharing (`guildIn`,
  MAX_GUILDMATES 20): when full, `Share.MakeRoom` drops the ledger heard
  from longest ago (its `at`), as Tradeskills and Equipment do. Its drops
  stay in `sharedDrops`/`guildDrops`. Anyone heard this session is kept;
  if all are, the new one waits as before. A dropped sender who comes back
  has their counts taken again from zero. Tests in `test_contribute.lua`
  and `test_guildshare.lua`.
- `GrindGather.skinned[guid]` is cleared in `Harvest:Reborn` and ages out
  after `Harvest.OPENED_KEEP` like opened corpses (`test_grindgather.lua`).
- `Grinding:Learn` saves a new creature type only for a mob Farmer knows
  (`Grinding.KnownMob`: saved before, shipped types, killed, or on the kept
  Grind list) or one the player can attack. Types saved before stay.
  `zoneBoardLeftOut` "faction" guards are still saved for any name
  (`test_grinding.lua`). The Zone Board needs those.

## Key Bindings sections (2026-12-16)

The game's Key Bindings page (a retail engine) makes one titled section per
binding `category`, titled with `_G[category]`, and draws a `header="..."`
line as a blank spacer, never as words. So with every addon on
`category="ADDONS"`, five rows read "Open or close the window" with no name
over them (a player's report). Each Blackthornes addon's Bindings.xml now puts
every key in `category="BINDING_CATEGORY_BLACKTHORNESFARMER"`, with no `header`, and the
Lua sets `_G.BINDING_CATEGORY_BLACKTHORNESFARMER` to the addon's name beside
`BINDING_HEADER_BLACKTHORNESFARMER` (kept). A new key takes the same category.
`tools/test_keysections.lua` builds the page as the client does and checks
it. The same in all five addons; Blackthornes UI has no keys.

### The Kills & Loot key (2026-12-23)

`BLACKTHORNESFARMER_KILLSLOOT`, "Open or Close Kills & Loot", runs
`TrackerUI:TogglePanel()` and writes `trackerHidden`, as the close gem does,
with no chat line. A panel folded into its round button counts as closed, so
the key opens it. It works in a fight because nothing protected is on the
panel then (`UI/OpenButton.lua`). `tools/test_killslootkey.lua`.

## Stays shut after a close on leaving (2026-12-17)

A player's video: the one window up on Butler, a vendor opened, Tradeskills
("Open By Itself At: Vendors") turned the window to itself, and when the
vendor closed the window came back on Butler. `SharedWindow.Left` kept
"go back to Butler" and Tradeskills' close came after it, so the go-back
ran anyway. Now any close that is not an addon's own close on leaving
(`Close(true)`) counts up `hub.closes`, and the go-back does nothing when
the count moved since `Left`. `UI/SharedWindow.lua` FILE_VERSION 20, the
same in all five; section 19 of `tools/test_sharedwindow.lua`. In
Tradeskills, `UI:OpenWithShop` also leaves the one window alone when it is
already up (`tools/test_stayclosed.lua`).

## Lockpicking Route on the Lockboxes page (2026-12-17)

The owner said build it over the mockup (words approved). Route Mode on
the Lockboxes page walks a loop of **world footlockers and chests only**,
picked like herb nodes. Never mob lockboxes, never Pick Pocket: those stay
on the list view.

- `GatherRoute.PAGES.lockbox = "chest"`, `KINDS.chest` (`pageOnly`: the
  Herbs, Ore and Skins ticks never take chests; done word "Opened"). Shown
  only while you know Lockpicking (`GrindingUI.OffersRouteMode`,
  `GatherRoute.Kinds`). A chest zone needs `CHEST_MIN_SPOTS` (2) stops.
- Stops (`GatherRoute:ChestSpots`): your chest pins plus the shipped
  spawns in `Data/Data_Footlockers.lua` (`Lockboxes.ShippedSpots`, made
  once, names in the client's language). A pin within `CHEST_JOIN` yards of
  a spawn of that name replaces it and takes its Lockpicking
  (`GatherRoute.chestNeeds`). Chests above your skill and chests inside an
  instance are left out; the hide list applies.
- A chest's need: the spawn's own number (`spot.need`), else the joined
  spawn's, else the name's (`Lockboxes:Need`: tooltip, then the lowest
  shipped number for that name). Same-named spawns can need different
  numbers (Battered Footlocker is 70, 110 or 150 by spawn).
- Tiers use the Lockboxes colors (`GatherRoute.ChestTier`). Lockpicking
  stops at five a level (300 at most): `Lockboxes.Cap()` reads the skill
  line's top, else level x 5; at the cap every chest is grey ("No skill
  here") until you level. No trainer line for chests. The best zone is the
  one with the most chests that still give skill. The loop line is time
  only.
- The Lockboxes list also shows unopened shipped chests (one row a chest
  and zone, "--" level and yours) while they give you skill; a chest you
  opened in that zone wins. Its click points at the spawns
  (`Lockboxes.ChestSpots` falls back to them).
- `Data/Data_Footlockers.lua` is written by `tools/make_footlockers.py
  <world database> <Classic data> <Forever tables folder>`: chests (type 3)
  whose lock in Forever's own `Lock.csv` asks for Lockpicking, coming back
  on a timer of 300 s or more, not named for someone (no "'s"), on Forever's
  zone maps. Rerun it, never edit by hand.

Also fixed the same day: `Lockboxes:Camps` kept mob rows with no level
(instance drops) in every level band; it now uses `Grinding.InRange`.

Tested in `tools/test_lockpickingroute.lua` and `tools/test_lockboxes.lua`.

## Glass as the default look (2026-12-17)

The owner approved the mockups and the new words. Shared files copied word for word from Tradeskills' main: `UI/GlassLook.lua` FILE_VERSION 12 (gold rim with cut corners, the one-time card for every old save), `UI/OneSettings.lua` FILE_VERSION 6, `UI/SharedChoices.lua` (a `glass` look kind) and the art in `Media/Glass` (16 files, never rename). Window Style is Glass (`"glass"`, the default for a new save), Gold Frame (`"titanforged"`) or Game (`"blizzard"`); a saved pick is never changed, and the card's answer is `lookChoices.glass`. Set Default keeps `windowStyle`. The suites run in Gold Frame unless `env.Load({ glass = true })`.

Farmer's own parts, all only while `Theme.Glass()` is true:
- **Title Case:** `Util.TitleCase` / `Util.Heading` (Core/Util.lua) turn ALL CAPS into each language's heading case (English and German every word but small ones, French, Spanish and Russian the first word, Chinese as is; XP and the like stay). `Theme.TitleWords(label)` wraps a label's SetText once; every `"heading"` label, every chip and every sortable heading gets it. Mixed-case words are never touched.
- **Main window:** `cornerName = "Farmer"`, tabs inside the glass (`Glass.TabsInside`, one short gold line), the version in the foot left of the grip (`UI.VERSION_ROOM` is 0 so footers use the whole width), the size grip bare dots.
- **Chips:** picked is the dark face with a 16% gold tint, never the bright gold face.
- **Money:** `Value.Coins` shows coin pictures (`Glass.Coin`); `Value.Money` keeps letters for chat.
- **Kills & Loot:** Farm and Loot are plain words (`TrackerUI.tabsPlain`), one short sliding gold line, no glow; body solid (See-Through still fades it). Run Recap solid.
- **Words:** "My Level" (Grind), "Outside Dungeons Only", "Vendor Prices Only", "Near My Level", "My Data Only" (Rankings), in all six languages.
- Tested in `tools/test_farmerglass.lua` and `tools/test_glassdefault.lua`.

## Big files map (moved from CLAUDE.md, 2026-12-17)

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
## Settings polish in glass (2026-12-17)

GlassLook FILE_VERSION 14 and OneSettings FILE_VERSION 7, the same in all
five addons, from the approved glass mockups:

- The Settings window's three columns are wells of their own (`wellDeep`,
  a color only the glass look has, added by `Glass.Apply`). Rows are a
  shade lighter than the well; a picked row has the warm `glassActive`
  fill and its gold edge. A small B (the emblem's `Center` art) sits
  before "Settings", level with the name.
- A pick bar's picked choice has a thin gold line along its foot
  (`Glass.MarkPicked`, wrapped over `CreatePickDropdown` and
  `CreatePickBar`). Hidden when greyed out or when nothing is picked.
- The gold line under an open tab is as wide as its words plus
  `Glass.TAB_LINE_PAD` each side (`Glass.LineUnder`). A strip's gliding
  line (`Glass.ShortLine`) blends the gap it takes off from the old tab's
  to the new one's as the slide goes, so a slide never jumps at its start.
- `Glass.EMBLEM` is 20 (was 26), centred on `Glass.GEM_Y`.
- `Glass.TuckGrip` hides every BACKGROUND and BORDER region of a grip, so
  only its dots stay (the grip's `Theme.TopSheen` line read as a dash).
  Words at a window's foot keep `Glass.GripRoom()` clear of the right
  edge (Pets' version text).

## Easier to read glass (2026-12-18)

`UI/GlassLook.lua` FILE_VERSION 17, the same file in all five, with
Blackthornes UI's `UI/Theme.lua` to match. Every word in glass reads at
4.5 to 1 or more against what is behind it; `tools/test_glassread.lua`
holds that (its first part is the same in all five).

- Darker smoke (`bodyMid` 15,16,18), lighter greys (`muted` 190,183,170,
  `dim` 164,158,147, `mutedSeeThrough` 206,199,186), lighter red (`loss`
  255,124,110), a clearer stripe (`glassAlt` 0.06) and a softer picked
  fill (`glassActive` 0.12).
- The row under the mouse is one near-solid shade (`glassHover` and
  `rowHover` 43,44,46 at 0.95). Its gold wash is `Glass.HOVER_WASH` (0.05)
  in glass, 0.10 in the other looks. A picked row gets no hover light.
  A tint drawn under a row's hover is covered while the mouse is on it.
- Poor, rare and epic item names take a lighter shade (`Glass.QUALITY`)
  only on labels made by `Theme.CreateLabel` in glass: `Glass.LiftLabel`
  wraps SetText (color codes, Forever's named link colors `|cnIQ3:`, and
  the grey codes in `Glass.GREY_CODE`) and SetTextColor (the game's poor,
  rare and epic colors). GetText and GetTextColor answer what was given.
  A label made with CreateFontString directly does not lift. Icon rings,
  game tooltips and chat keep the game's colors.

## Clearer glass: word shadows, lit layers, rim light (2026-12-19)

`UI/GlassLook.lua` FILE_VERSION 18, the same file in all five, with
Blackthornes UI's `UI/Glass.lua` to match. Nothing changes without the
glass look. No new file, so `/reload` is enough.

- Every word from `Theme.CreateLabel` gets a soft black shadow 1 px down
  and right (`Glass.WORD_SHADOW` 0.6; the window's name and gold words
  `Glass.WORD_SHADOW_GOLD` 0.7). Words an addon makes its own way (an edit
  box, a hint) take it through `Glass.ShadeWords(label)`, which does
  nothing outside glass.
- Three steps of glass. `Glass.Sink(frame, opts)` sinks a list or well a
  step (`sunk` black 0.27, a soft shadow inside its top, a faint light at
  its foot unless `opts.lip = false`); every `Theme.Recess` and (where it
  exists) `Widgets.CreateScrollList` sinks; a scroll list's well is drawn
  on its parent (`opts.host`; it shows, hides and moves with the list, and
  sits on the list itself while the list is on a window's own glass), so
  words the parent shows over an empty list stay on top. Rows in a sunk scroll list take
  `sunkAlt`, `sunkHover` and `sunkActive` (`Glass.SinkRows`), and the well
  ends at the last row shown (`Glass.FitWell`). `Glass.Raise(frame, opts)`
  lifts a filter row or a heading row a step (`raised` white 0.036, a light
  line on top, a dark one at its foot unless `opts.foot = false`;
  `opts.to` runs it down to a list's top, `opts.rules` puts out the lines it
  stands in for). `Glass.Bands(toolbar, headings, list, rule, tight)` does
  both for a tab. `Glass.RaiseShown` puts a band out and back (a filter row
  that wrapped beside a pane). A tab strip's hairline is put out while a
  band shows right under it (`Glass.TidyRules`).
- The glass between is a shade darker (`bodyUpper` 17,18,21) under a short
  top fade (`Glass.BODY_FADE`, at most a fifth of the window).
- The gold rim lights the glass just inside it (`rimGlow`, `rimGlowSide`,
  `rimGlowFoot`); at a cut corner the two lights meet on the slant.
- Every new piece joins the window's body (`Glass.Follow2`), so See-Through
  fades it with the glass, and the rim light goes out with the rim inside
  the one window. Each walk up a frame's parents stops after 16 steps. A
  frame's own SetScript drops hooks on it, so the top fade and the bands
  hook through `KeepHook`, which hooks again after each SetScript.
- `tools/test_glassread.lua` holds every word at 4.5 to 1 inside a sunk
  list and on a band too, the sunk stripe at 1.14 and the picked row at
  1.2 against both neighbours. `tools/test_glasslook.lua` checks the new
  pieces, their fade and the tab line.
- Here: the Search and Rankings headings sit on a 20 px band inside their sunk panel (`Glass.Raise(panel, { height = 20, sublevel = 4, foot = false })`, down to the rule under them); the search box shades its words. The Grind tab's headings move with its path line, so they have no band yet.

## Gem marks (2026-12-21)

One family of marks on every small round gem, the same in all five
addons and in Blackthornes UI. Each mark is a white picture over the whole
gem, drawn on a grid of 24 squares with one stroke (the close X's weight,
3 squares) and round ends, and tinted by the code: the gem's own dark ink
in the house look, the close X's white (`gemMark`) in the glass look.

- **The art** is written by `tools/make_gem_marks.py` (the same file in
  all five) into `Media/Frame/`: `MarkFold` (the fold bar; stood on its
  end with `HouseKit.Upright` it is the plus's upright), `MarkRing` (the
  See-Through ring), `MarkLockOpen` and `MarkLockShut` (Farmer's panel
  lock: one body, keyhole cut clear, the open shackle lifted with its right
  leg free). Blackthornes UI's `tools/make_glass_art.py` draws its own
  copies from the same numbers. Never draw them by hand, and never give an
  old file name a new meaning: a new state gets a new file.
- **Gaps were measured** at the gem's smallest size: the shut shackle's
  hole stays clear down to a gem 14 px across (`LEG` 3.25), and the open
  lock's gap is clear at every size. Change a number there only after
  measuring again.
- **`HouseKit.HasArt(name)`** asks once whether the client has a file. A
  client not restarted since the art came lacks it, and every caller then
  draws the mark it drew before (the plain bar, the padlock of blocks, the
  half that brightens, the one eye). `HouseKit.Mark(button, name, r, g, b)`
  draws a mark or answers nil.
- **State, not the click.** The lock shows how it is now (shut while
  locked). The See-Through button is an empty ring while off and the ring
  with its left half in `accent` (never `accentHi`; dark ink on the gold
  gem, see the next section) while on
  (`HouseKit.SeeMark` and `HouseKit.PaintSee`; the ring is
  `round.seeRing`, never `round.ring`, which is the glass gem's own edge).
- **In glass** (`UI/GlassLook.lua` FILE_VERSION 19 on) every grey gem gets a
  smoky dark disc just under it (`foldBacking`, black at 0.45, 1 px wider
  each side) so it reads over bright ground; the red close gem has none.
  Old See-Through buttons without `seeRing` keep the thin glass ring.
- **Tests:** `tools/test_gemmarks.lua` (with the art, without it, and in
  glass). The test runner shares one Lua state: a suite that stops halfway
  leaves its fakes behind and others fail after it.
- **Farmer's eye** (the Zone Board and Grind to 60 rows) is drawn by
  `tools/make_eye_art.py`: `EyeOn` (filled gold, pupil cut clear, a dot),
  `EyeOff` (outline in grey with its dot) and `EyeEmpty` (outline only,
  dim: no spot kept yet). `ZoneBoardUI.PaintEye(eye, on, spots)` picks one;
  the old `Eye.tga` is written as before for a client not restarted.

## The next marks in the family (2026-12-21)

Look only: every mark keeps its box, its spot, its clicks and its colors,
unless a line here says otherwise. The art is written by
`tools/make_gem_marks.py` (the same file in all five) into `Media/Frame/`.
Every caller asks `HouseKit.HasArt` and draws the old mark on a client not
restarted since the art came.

- **`ChevronDown`, `ChevronRight`:** an open V at the family's stroke. The
  down one is every drop-down's arrow (`Widgets.CreateDropdown`, 12 across,
  its middle where the four bars' middle was). Sort and trend triangles stay
  triangles.
- **`MarkSwapJoin`, `MarkSwapSplit`:** the swap gem (`UI/SharedWindow.lua`
  FILE_VERSION 21): one window with its rail filled in, two tall windows.
  Their edges are 2 squares, not 3: at 3 the insides close up at the
  smallest size and the pair reads as 00. No corner is more than 8.5 squares
  from the middle: the mark is 22 across, and the glass gem under it only
  16.3.
- **`MarkLockShutSmall`, `MarkLockOpenSmall`:** the padlock with no keyhole,
  for a gem 17 across or less (Farmer's `PanelLock.SMALL`): the gold gem 16
  across, and every glass gem, 16.3 across. `UI/GlassLook.lua` (FILE_VERSION
  20) asks for the padlock again after it sizes the gem.
- **`UpgradeArrow`:** better gear, or a gain. Never use it for a sorted
  column, and never use the sort triangle for a gain.
- **Open and shut** is one mark in all five: the family's bar in gold while
  open, the same bar stood across it while shut (`HouseKit.FoldMark(parent,
  colorKey)`: a 14 across frame with `:SetFolded(folded)`, nil without the
  art). Every heading or row that folds uses it. A side panel's or a strip's
  arrow, which slides something out, is a chevron, not this.
- **A typed "+", "-" or "x" on a button** is drawn by `HouseKit.Sign`, which
  `Widgets.CreateButton` and the search box's clear x call. The label stays
  and holds the spot and color; give it another word and the word shows. So a
  new button still types the sign, and never measures the label for one.
- **`MarkSearch`** is every search box's glass (`HouseKit.SearchArt`), from
  the same numbers as Blackthornes UI's. **`MarkCheck`** marks a picked line
  in the right-click menu (`UI/RowMenu.lua`). A done check in words is the
  travel arrow's `Media/Arrow/Check`, never the game's.
- **`UpgradeBadge`** is `UpgradeArrow` in a dark edge, for an item's icon
  (`HouseKit.UpgradeBadge(texture, colorKey)`; false without the art).
- **See-Through in the gold look:** a button beside the gold lock and fold
  gems is a gold gem too (`HouseKit.SeeMark(round, size, { gem = true })`,
  `HouseKit.LightSee` for the mouse), its ring and half in their dark ink.
  The half reaches a little under the ring so no light line shows between
  them. The glass look draws its own gem and quiets this one
  (`round.seeGem`).
- **Tests:** `tools/test_iconfixes.lua` pins the new pictures, the old names
  and each fallback; `tools/test_gemmarks.lua` the gems.
- Here `FoldMark` is on the search headings and the World Drops band
  (`wFold`), and the strip under the Zone Board and the Grind to 60 panel has
  the drop-down's `ChevronDown` (`ZoneBoardUI.DressStripArrow`), turned over
  for Show Less. The pointer beside the mob being hunted is still the game's.
- **Farmer's eye** has a small version for 17 across or less
  (`ZoneBoardUI.SMALL_EYE`; `EyeOnSmall`, `EyeOffSmall`, `EyeEmptySmall` from
  `tools/make_eye_art.py`): a thicker outline, a wider clear ring round the
  gold eye's pupil, and a faint black edge outside the eye, so it shows on a
  See-Through panel over sand or snow. The edge is in the picture; the tint
  leaves black alone.

## Look fixes from the review (2026-12-21)

- **Search** lists an item's spots by `Search:NearSources`: the nearest
  level to yours first, your own zone ahead of others at the same distance,
  then the best drop rate; no known level goes last. While your level
  can't be read it falls back to `Search:SortedSources` (lowest level first,
  unknown last), which `Goals:BestSpot` also reads. A clicked heading still
  sorts.
- **Grind to 60:** with no heading clicked `LevelUpView.SortFor` is nil and
  the arrow stands where New Mobs First's own order goes
  (`LevelUpView.UsualFor`: Distance, nearest first, while a mob is still to
  measure; then Per Kill). A click on Per Kill sorts by worth.
  `Widgets.SortableHeadings` takes `usual` as a function (key, ascending).
- **Grind chips:** the pages come first and never move, then Route Mode,
  then the mob types, which show only on the pages that use them.
- **Farms:** only Repeat is the bright button. Saved Farms takes the rows it
  has, Recent Runs the rest (`SavedFarmsUI.Heights`). When and Last Run are
  as wide as their longest words in the player's language (`WhenWidth`).
- **Kills & Loot:** while the run graph shows, the toolbar leaves the hourly
  number to it, but still asks `Moments:Pace`. The graph has a piece of line
  for each of its MAX points, and its last dash is cut at the edge.
- **Tests:** `tools/test_reviewlooks.lua`.

## Faster Search and Grind tab (2026-12-22)

- **Grind tab after a kill:** the pages that list mobs draw the last camps
  at once (`Grinding:Camps({ soon = fn })`, kept while only kills are behind:
  `KeptFits`) and draw once more when `MobsSoon` has laid the new ones out
  over frames (`GrindingUI.OnMobs`). A change to the hide list, the data or
  the mob types still lays them out at once. Pages with no mobs of their own
  (`GrindingUI.ListsCamps`) never ask for camps.
- **Laying the spots out** puts a spot's key together once, not once for
  each of the dozens of rows that name it.
- **Search** matches each zone, place and mob name once a search.
- Timed in the fake game with the shipped data: Cloth after a kill 281 ms to
  17 ms and one 30 ms redraw; Fish 279 ms to 1 ms; a letter in Search 49 to
  74 ms, now 29 to 44 ms, with the same results in the same order.
- **Tests:** `tools/test_hitches.lua`.

## Windows and tabs made when first opened (2026-12-24)

- **The main window** is made the first time it is shown (`UI:Build`), not at
  login, and each tab's page the first time it is picked (`UI:TabView`). Code
  outside a tab must bear with its page not being there: `GrindingUI.view`,
  `StatsUI.view` and `UI.frame` are nil until then. A window kept folded
  comes back as its round button after a /reload without being made; before,
  making it at login lost the button.
- **Search** asks each mob spot once (`Search:SpotList`), then the items. The
  next letter looks only through what the last one matched
  (`lastRun.from`), dropped when the data, the hide list, your finds or the
  names moved. A result's `sources` are picked when first read, so read the
  field and never walk a result with `pairs`.
- **Names as you type** keeps the names in a few flat lists; a kill does not
  lay them out again, the data and the hide list do.
- **The Stats tab** draws once when it opens. Your pace over every mob
  (`Stats.sharedPace`) is added up once and dropped by the next timed kill.
- **The Level Up page** checks a mob's levels before the skip and hide lists.
- **Search, Stats and Level Up** each draw in one `Value:BeginPass`, always
  ended, so a drop shared by many mobs is priced once.
- Timed in the fake game with a large save: the window at login 9.5 ms and
  2.7 MB, now 0.1 ms; its first opening 61 to 33 ms; searching "s" 219 to
  81 ms, "linen" 41 to 18 ms and 0 ms when typed on from "line"; the names
  85 to 54 ms the first time, 12 to 4 ms a letter, and 5.5 to 1.4 MB kept;
  Stats' first opening about 270 to 120 ms; Level Up with All Zones 106 to
  68 ms. Every screen and search was written out before and after and came
  out the same.
- **Tried and left alone:** one list of items by ID for the item tooltip (the
  names that share an ID need a walk through all items on each new hover).
  The mob tooltip and the map pins cost too little to change.
- **Tests:** `tools/test_windowspeed.lua`.

## The packed drop list (2026-12-22)

`Data/Data_Harvested.lua` named each mob's zone, place, spot and levels in
every one of the dozens of items it drops: 60,000 rows for 6,900 spots. Now
the file lists each spot once and an item names its spots by number, with
the chance after a colon (`DB:HarvestItem("Linen Cloth", 2589, "1:4 2:29 3")`).

- **In the game** (`Data/Database.lua`: `HarvestSpots`, `HarvestItem`,
  `HarvestDone`): a harvested row is a table with only its `chance`; the rest
  is read from its spot through a metatable. Read a row's fields by name.
  Never walk a row with `pairs`, copy it that way, save it, set one of its
  fields to nil to clear it, or write into its `coords`: every row of the
  spot shares them. `DB.SpotOf(source)` is the same table for every row of
  one spot, so a walk through all rows works each spot out once (Search and
  the Grind tab do).
- **The file** is written by `tools/harvest_import.py` through
  `tools/harvest_pack.py`, which checks that it reads back to the letter.
  `python tools/harvest_pack.py --plain` prints it with whole rows, and
  `harvest_pack.read_plain(path)` gives a tool that text. Fishing rows stay
  whole.
- **Other addons' tools** need no change: with a `DB` that has only
  `RegisterItem` the file hands out whole rows (Equipment's and Pets'
  readers), and `tools/make_travel_zones.py` finds each mob's levels in the
  list of spots, which stand in the order they are last named so that it
  picks the same ones as before.
- Timed in the fake game: the file loads in 0.15 s, was 1.07 s; it keeps
  18 MB of memory, was 34 MB; it is 2.2 MB on disk, was 10.8 MB. Every item
  and row was dumped before and after and came out the same.
- **Tests:** `tools/test_harvestpack.lua`, `tools/test_harvest_pack.py`.

## Spots another gathering addon saved, in Gather Route (2026-12-23)

`Logic/SavedSpots.lua` (Settings, Map, "Spots From Other Addons:", on unless
switched off, `gatherRouteOtherSpots` saved false; never rename it). The
switch shows only while that addon runs (`SavedSpots.Present`). Player words,
commits and PRs never name it; the code names only its globals.

- **Its data:** one table a kind, then by the game's map ID, then packed
  place = node ID. Its addon object unpacks a place (`DecodeLoc`), names a
  node in the client's language (`GetNameForNode`) and finds each table
  (`gmdbs`); the saved globals are the fallback. Nothing of its code or data
  is copied here, and a missing or changed piece gives no spots.
- **Kept apart:** read while the game runs and held for the session only.
  Never in `gathering.spots`, the map marks, counts, worth an hour, the save
  or anything shared.
- **Which spots:** herb and ore on the map you stand on and the one the
  route is for, at nodes your skill can gather now. A node whose need
  Farmer's data doesn't know counts once you gathered one. Your own spot wins
  within `JOIN` yards. Zones are ranked before these spots join, so a route
  to your best zone stays put as you cross another.
- **Spot tables stay the same** for the same place (`SavedSpots.kept`): a run
  knows its stops by table. The read list holds until the skills, the hide
  list or the number of places change.
- **Dense stops:** with saved spots in the loop, a gather that stands at a stop of its own never checks off
  the next one (`GatherRoute.Strays`, `SavedSpots.stoodHere`), and forty stops picked from another
  map are picked again on arrival (`order.near`).
- **Test:** `tools/test_savedspots.lua`.

## An off switch for every window that opens by itself (2026-12-23)

Anything that comes up by itself has a switch in Settings, on to start with
so nothing changed for players. A new pop-up needs one too.

- `killGoalWindow` (nil on, false off): the Goal Done! window after a kill
  goal. Off, the chat line and the sound still come, and the Summary button
  and `/farm killgoal summary` still open it.
- `zoneBoardUnlocked` (nil on, false off): Zone Board's Unlocked! banner,
  the new best line and its sound with it. Off, the BEST rows still slide.
- The one-time "A New Look" card has no switch: any answer ends it for good.

## Sharing a slice at a time (2026-12-25)

`Core/Serialize.lua` and `Comm.Hash` are the same work in Farmer,
Tradeskills and Equipment; a fix belongs in all three. The text and the
checksum must never change, since other players' copies compare them.
`tools/test_shareslices.lua` (the same file in all three) holds both against
a plain version.

- The encoder makes no function a table and needs no pcall for a plain whole
  number. `Comm.Hash` takes four bytes a round, the same sum.
- `Serialize.InSteps(work, per, wait, done)` runs work over frames;
  `DecodeInSteps` (Farmer, Tradeskills) uses it. Nothing inside the work may
  encode, decode, hash or `Rest` inside a pcall: Lua 5.1 can't stop there.
- Tradeskills and Equipment build the table they offer with
  `Contribute:WithBuilt(done)`: a copy in the first slice, then the encoding
  and the checksum over the next frames. A hello or an ask that comes
  meanwhile waits for the same build. Farmer's records were spread over
  frames already (`Share:Build`).

## Shared speed savings (2026-12-25)

Shared, the same in all five: `Logic/Travel.lua` (FILE_VERSION 13),
`UI/TravelTrail.lua`, `UI/GlassLook.lua` (FILE_VERSION 21) and
`tools/test_sharedspeed.lua`.

- **One copy of the travel tables.** Each addon ships the same
  `TRAVEL_DATA`, `TRAVEL_ZONES` and `TRAVEL_PATHS`. As `Logic/Travel.lua`
  loads, `OneCopy` compares its own with the first loaded addon's (kept in
  `_G.BlackthornesTravel.data`) and takes that one when every value is the
  same, which frees about 77 KB in each addon after the first. An addon with
  other values keeps its own. Read these tables, never write to them.
- **The minimap trail makes nothing to throw away at rest.** It looks ten
  times a second. `TravelTrail:Step` reads the clock only once there is an
  arrow to draw for. `Read` in both travel files passes on the answers of
  pcall without a table, and `Travel.Number` and `Travel.Readable` run
  functions made once. A minute with no arrow up went from 108 KB to clean up
  to none in each addon (fake game).
- **No throwaway functions in glass labels.** Every label in the glass look
  passes through `Glass.LiftColor` and `Glass.LiftText`. The small functions
  they run inside a pcall are now made once, when the file loads. One redraw
  of Pets' Pet tab leaves 90 KB to clean up instead of 142 KB (fake game).

## The drop list in less memory (2026-12-25)

Measured in the fake game with a real-sized save: 18 MB less at rest, and
login's own frame 17 ms to 10 ms.

- **Rows are shared.** Harvested items with the same chance at a spot hold
  the same row (`HarvestItem`): 63,000 rows are 20,000 tables. A row cannot
  say which item it is on. Ask `DB:ItemAt(name, index)`, the item of
  `ByName()[name][index]` (`byNameItems` runs beside `byName`). There is no
  `sourceItem` or `ItemOf` any more; a test uses `env.ItemOf`.
- **Plain items are small.** `category` "Misc" and an empty `aliases` come
  from a metatable (`PLAIN_ITEM`). Never write into `item.aliases` when it is
  the shared empty list, and a copy made with `pairs(item)` sets both itself
  (`Search:WithYourSpots`).
- **The mob list** (`BuildMobs`) no longer keeps each mob's drops, which
  nothing read, and holds each mob in a table of its own size. `leathers` is
  nil when a mob gives none.
- **Rankings** keeps the names of the rated mobs (`Rankings.rated`) until
  the drop list moves; reading every row took 20 ms each time the tab opened.

## Drops players sent, kept as text (2026-12-25)

The owner said yes. `sharedDrops` and `sharedIn` were 66 MB of a 154 MB
Farmer on the receiving account. `Logic/DropPack.lua` keeps each record, and
each sender's hash list, as a line of text: 54 MB less memory, the save file
32 MB to 17 MB. The keys are the same.

- **A record is a table or a line.** Read one through `DropPack.Open`, never
  straight. `Share:Accept` and `Share:Held` open what they touch;
  `Contribute:PackSoon` packs again when a sync ends and 20 seconds after
  login, 2 ms a frame, never in a fight. It runs beside a sync and leaves
  only that sender's ledger for the end: waiting for a quiet moment, it never
  ran on an account whose senders follow one another. `sharedPacked` in the
  save says how the last run went.
- **Nothing is lost by guess.** `Pack` opens its own line and compares; a
  table the line can't hold stays a table. A line that can't be read is left
  as it is and takes no new counts.
- **A new field** in a drop record or an item (Share's "h" spec) needs a place in the line,
  or every record with it stays a table.
- **An older Farmer can't read the lines.** `/farm share drops unpack` (typed
  only) puts the tables back and keeps them (`sharedUnpacked`, never rename);
  `/farm share drops pack` packs again.
- `tools/harvest_import.py --shared` opens both forms (`open_shared`). A real
  save folded both ways writes the same file, byte for byte. For that the
  world drop rows are now sorted by count and quality too, so the first fold
  after this moves about 60 of those lines without changing them.

## The loading bar (2026-12-28)

The first Rankings list of a session took about 8 seconds over a blank
window, and Grind to 60 about 3. Now a bar shows how far each is (approved
from a mockup), and Rankings is faster by two fixes. Times are from the fake game with a
real-sized save, 60 frames a second and 0.3 ms for each item's tooltip (a
guess): Near My Level on, 7.9 s before and 0.7 after; off, 7.9 and 3.6.
The rows and their order are the same.

- **Two causes.** The game sends item rarities late, and each batch dropped
  the half-done build and began again (12 builds for one list). And
  `AddTo` priced every mob before it asked whether the mob was near.
- **A build runs on.** `Rankings:Choices()` is a text of all that decides
  what the board holds (the tab's choices, the level with Near My Level on,
  hidden mobs, skinning). `RankingsUI:Render` leaves a build with the same
  text alone, sets `self.again` and asks once more after it lands. A new
  switch that changes the board must be in `Choices()`, or the player sees
  the old list first. Each slice reads it again: a switch flipped on and off
  within the 0.2 s `Refresh` waits would leave a mixed board, so that job
  is marked and the next `Render` starts over.
- **Near first, price after.** `Rankings:Home(name)` gives a mob's spot and
  level without a price. `AddTo` asks it before `Entry`.
- **`last(tick)`** is `BuildSoon`'s third argument: work after the last mob,
  in slices (`WorldDrops:Bands(tick)`), so the frame that draws the list
  is no longer than before. A failure there goes to `ns.Debug` and the
  board still lands.
- **The first list may move once.** Rarities that came in while it was
  built are read in the second build, about a second later. In the save
  tried, no line of the top 25 moved.
- **The bar** is `Widgets.CreateLoadingBar(parent, share)`. `share()` gives 0 to
  1, nil for "can't say", false for "nothing is being built". It stays away
  for a quarter second, comes only when half a second or more is left, never goes
  back, and stops at 99% until the list is there. Rankings counts mobs
  (`Rankings:Share`); Grind to 60 counts source rows, then the zone's spots
  (`Grinding:Share`, `ZoneBoard:Share`), and has no bar while a fight holds
  the zone's list back.
- Rankings puts it on the list's first line, pinned by both top corners.
  `list:Arrive(true)` then keeps the first row at full strength.
- Tested in `tools/test_loadingbar.lua`.

## Grind to 60 comes sooner (2026-12-29)

The first opening after login waited 3.2 seconds (194 frames) for about
0.15 seconds of work: 600 rows a frame, then 150 spots a frame. It now
takes 0.5 seconds (32 frames), with the same mobs in the same order. Times
are from the fake game with a real-sized save, 60 frames a second. The
longest frame is still the one that draws the list, no longer than before.

- `Grinding.Pace(steps)` says when a frame's slice is over: after `steps`
  steps, or by the clock (`SLICE_MS`, 5) while `LevelUpView.Waiting()`. It
  asks each frame, so opening the tab speeds up a job begun at login.
- **Only while the player waits at the empty view.** The same work runs in
  play (after login, on a new zone, behind a list that shows). With spots
  kept from before, only the zone's own list is hurried, so two quick jobs
  never share a frame. Elsewhere it stays
  at `SLICE` rows and `BUDGET` spots a frame: "Work kept out of one frame
  (2026-12-01)".
- After a slice by the clock, the list is handed over or drawn in the next
  frame, so no frame holds both.
- The fake game has no `IsVisible`: a test gives the bar one, or the quick
  slices never run.
- Tested in `tools/test_loadingbar.lua`.

## World drops on a kill (2026-12-29)

A player's game froze on some loots. An open card on the Farm tab, and the
mob tooltip's "Greens" line, asked `WorldDrops:Bands`, which added up the
whole drop history again after every kill. A record holding one item the
client had not named was never kept, so it was read in full each time, and
each world drop was priced again. It is not proven that this was that
player's freeze. No words, settings or saved keys changed.

- **Only what moved is read.** `FindMoved` compares each record's corpses
  with its sum (no question to the client), and `CountRecord` swaps the old
  sum for the new one in the live bands (`own.bands`). `Own` hands back the
  live tables: never change them.
- **An item named late.** `own.waiting[id]` holds the records it is in.
  `GET_ITEM_INFO_RECEIVED`, a loot link that teaches a colour
  (`Tracker:NoteLook`), or asking again once a minute has those records read
  again (`WorldDrops:ItemArrived`).
- **The first read is over frames,** `WorldDrops.LOOKS` (300) items a
  frame, begun `WARM` (6) seconds after login. Until it is done a card and
  the tooltip leave their line out, then the panel is drawn once.
  `Bands(nil, true)` is that way of asking. Rankings, the search and
  `/farm worlddrops` still read it all at once if they come first.
- **Prices only where they show.** `WorldDrops.Price(entry, quality)` prices
  a band for the Rankings line, kept until the band moves or `KEEP_FOR`.

Fake game, 4,071 records, 5% of items unnamed, garbage collector held off:

| | Before | After |
|---|---|---|
| Longest frame of a kill, average | 77 ms | 6 ms |
| The session's first loot | 127 ms | 8 ms |
| Item qualities asked for on a kill | about 60,000 | almost none |

Tested in `tools/test_lootfreeze.lua`, which also checks the kept bands
against a fresh read after 400 kills.

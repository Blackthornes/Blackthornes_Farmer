-- Grind to 60 (the owner said build it, 2026-12-01, from in-game mockups
-- whose words he approved): a GRIND TO 60 tab on the Zone Board that walks
-- you through every mob near your level.
--
-- What matters: it is off until switched on and its tab and command stay
-- away while off; the band runs from 3 levels under you to 2 over and moves
-- when you level, with a cheer; named mobs, rares, elites, bosses, guards,
-- critters, dungeon mobs and the other side's zones are left out, and Show
-- Again brings named ones back; each Grind Order puts the camps in its own
-- order; a run aims the shared arrow, moves on at the 20th kill (after a
-- fight), asks before a new zone and says when every mob is measured; an
-- arrow put away is never brought back; the tab draws its head, steps,
-- camps and foot; Settings and the old saved keys.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("grindplan")
local check = suite.check

local ns = env.Load({ ui = true })
-- The whole board (Show More); the compact board is tested in test_zoneboardcompact.lua.
ns.db.zoneBoardOpen = true
local L = ns.L
local Plan, Board, UI = ns.GrindPlan, ns.ZoneBoard, ns.ZoneBoardUI
local Tracker = ns.Tracker

check("the module loads", Plan and UI.DrawGrind and UI.ShowNote)
-- The fake game skips PLAYER_LOGIN: its events are signed up here.
Plan:OnEnable()

local HERE, NEAR, FAR, ENEMY = "Testwood Vale", "Testmoor", "Farfield Test", "Durotar"
env.world.zone = HERE
local LEVEL = 12
_G.UnitLevel = function(unit)
    if unit == "target" then return env.world.target and env.world.target.level or 0 end
    return LEVEL
end
_G.UnitFactionGroup = function(unit) if unit == "player" then return "Alliance" end return nil end

-- The mob spots: Grinding's kept list, only these.
local SPOTS = {}
local function Spot(name, zone, location, low, high, coords)
    SPOTS[#SPOTS + 1] = { name = name, zone = zone, location = location, minLevel = low, maxLevel = high or low,
        coords = coords or { 50, 50 } }
end
-- Here: two camps near your level, one far above and one far below.
Spot("Wandering Spirit", HERE, "Balnir Farmstead", 11, 12)
Spot("Bleeding Horror", HERE, "Balnir Farmstead", 10, 11)
Spot("Night Web Spider", HERE, "Venomweb Vale", 10, 10)
Spot("Ravenous Darkhound", HERE, "Venomweb Vale", 10, 11)
Spot("Ravenous Darkhound", HERE, "Balnir Farmstead", 10, 11)
Spot("Old Grey Bear", HERE, "Old Hill", 30, 31)
Spot("Tiny Grey Moth", HERE, "Old Hill", 3, 4)
-- Left out here.
Spot("Samuel Fipps", HERE, "Fipps Farm", 12, 12)
Spot("Gorehoof the Black", HERE, "Black Hill", 12, 12)
Spot("Captain Testbeard", HERE, "Black Hill", 12, 12)
Spot("Araga", HERE, "Black Hill", 12, 12)            -- a shipped rare
Spot("Big Elite Ogre", HERE, "Black Hill", 12, 12)   -- the game says elite
Spot("Test Rabbit", HERE, "Balnir Farmstead", 11, 11) -- a critter
Spot("Deathguard Testman", HERE, "The Sepulcher", 12, 12)
Spot("Test Ghoul", HERE, "Shadowfang Keep", 12, 12)  -- a dungeon
-- Other zones.
Spot("Moonrage Glutton", NEAR, "North Tide's Hollow", 13, 14)
Spot("Moonrage Darksoul", NEAR, "North Tide's Hollow", 13, 14)
Spot("Moonrage Whitescalp", NEAR, "Valgan's Field", 10, 11)
Spot("Moonrage Whitescalp", NEAR, "Fenris Isle", 10, 11)
Spot("Dustwind Testharpy", FAR, "Dry Hills", 12, 13)
Spot("Dustwind Testharpy", FAR, "Wet Hills", 12, 13)
Spot("Durotar Test Boar", ENEMY, "Razor Test", 12, 12)
-- Far above your level, so the name test sees these first words used twice.
for _, word in ipairs({ "Wandering", "Bleeding", "Night", "Ravenous", "Fresh" }) do
    Spot(word .. " Filler", FAR, "High Peak", 50, 51)
end
ns.db.creatureTypes = { ["Test Rabbit"] = "Critter" }
ns.Grinding.Kept = function() return { all = SPOTS } end
ns.Grinding.cacheShape = "test"
ns.RareData = { rares = { { 14222, "Araga", 12, 12, {}, {} } }, treasures = {} }
Plan.rares = nil

-- Yards by camp, so "nearest" is something the test chooses.
local YARDS = {
    [HERE .. "|Balnir Farmstead"] = 120, [HERE .. "|Venomweb Vale"] = 610,
    [NEAR .. "|North Tide's Hollow"] = 2400, [NEAR .. "|Valgan's Field"] = 2650, [NEAR .. "|Fenris Isle"] = 2700,
    [FAR .. "|Dry Hills"] = 5000, [FAR .. "|Wet Hills"] = 5200,
}
Plan.CampWay = function(camp) return YARDS[camp.key], 0 end

local function SetKills(name, zone, kills)
    local store = Tracker:Store()
    store[name] = store[name] or { kills = 0, zones = {} }
    store[name].zones = store[name].zones or {}
    store[name].zones[zone] = { kills = kills }
    store[name].kills = kills
end

-- Off until switched on ---------------------------------------------------------
check("off by default", ns.db.grindPlan == nil and not Plan.IsOn())
Board:SetTab("grind")
check("the tab can't be picked while off", Board.Tab() == "finish" and ns.db.zoneBoardTab == nil)
UI:Show()
local grindTab
for _, tab in ipairs(UI.tabs.tabs) do if tab.key == "grind" then grindTab = tab end end
check("the GRIND TO 60 tab is hidden while off", grindTab and not grindTab:IsShown())
env.chat = {}
ns.commands.zone.fn("grind")
check("/farm zone grind says to turn it on", (env.chat[#env.chat] or ""):find(L["Turn on Grind to 60 in Settings first."], 1, true) ~= nil)
check("old saved keys are never used", (function()
    for _, key in ipairs({ "grindTo60", "grindTo60View", "grindTo60Pick", "grindTo60Areas", "grindTo60Mobs", "grindElites" }) do
        if ns.db[key] ~= nil then return false end
    end
    return true
end)())
check("the new keys are in Set Default's list", (function()
    local keys = {}
    for _, key in ipairs(ns.SettingsUI.SETTING_KEYS) do keys[key] = true end
    return keys.grindPlan and keys.grindPlanOrder and keys.grindPlanMoveOn and keys.grindPlanAsk
end)())
_G.UnitClassification = function() return "elite" end
Board:Learn("target", "Big Elite Ogre")
check("nothing is learned for it while off", ns.db.grindPlanElites == nil)

env.chat = {}
ns.commands.zone.fn("grind on")
check("/farm zone grind on switches it on", Plan.IsOn() and ns.db.grindPlan == true
    and (env.chat[#env.chat] or ""):find(L["Grind to 60 is on."], 1, true) ~= nil)
check("the tab shows once on", grindTab:IsShown())
Board:Learn("target", "Big Elite Ogre")
_G.UnitClassification = nil
check("an elite the game marks is kept for Grind to 60", ns.db.grindPlanElites["Big Elite Ogre"] == true)
check("and stays on the Zone Board", ns.db.zoneBoardLeftOut == nil or ns.db.zoneBoardLeftOut["Big Elite Ogre"] == nil)
check("the defaults: New Mobs First, move on, ask", Plan.Order() == "new" and Plan.MoveOnOn() and Plan.AskOn()
    and ns.db.grindPlanOrder == nil and ns.db.grindPlanMoveOn == nil and ns.db.grindPlanAsk == nil)

-- The band ----------------------------------------------------------------------
local low, high = Plan.Band(12)
check("the band is 3 under to 2 over", low == 9 and high == 14)
check("a band never starts under 1", select(1, Plan.Band(2)) == 1)
check("a mob meeting the band counts", Plan.InBand(13, 15, 9, 14) and Plan.InBand(6, 9, 9, 14))
check("a mob outside it does not", not Plan.InBand(15, 16, 9, 14) and not Plan.InBand(3, 8, 9, 14))
check("a boss (-1) or no level never does", not Plan.InBand(-1, -1, 9, 14) and not Plan.InBand(nil, nil, 9, 14))

-- The name test -------------------------------------------------------------------
local index = Plan.NewIndex()
for _, mob in ipairs({
    { name = "Samuel Fipps", zone = HERE, location = "A" },
    { name = "Gorehoof the Black", zone = HERE, location = "A" },
    { name = "Captain Testbeard", zone = HERE, location = "A" },
    { name = "Mottled Boar", zone = HERE, location = "A" },
    { name = "Mottled Raptor", zone = HERE, location = "B" },
    { name = "Dustwind Testharpy", zone = HERE, location = "A" },
    { name = "Dustwind Testharpy", zone = HERE, location = "B" },
    { name = "Kobold Worker", zone = HERE, location = "A" },
    { name = "Kobold Miner", zone = HERE, location = "B" },
    { name = "Scarred Worker", zone = HERE, location = "A" },
    { name = "Gnoll Worker", zone = HERE, location = "A" },
    { name = "Wolf", zone = HERE, location = "A" },
    { name = "hyenas and raptors", zone = HERE, location = "A" },
}) do Plan.IndexSpot(index, mob) end
check("a proper name no other mob shares is named", Plan.IsNamed("Samuel Fipps", index))
check("\" the \" makes a name named", Plan.IsNamed("Gorehoof the Black", index))
check("a title word makes a name named", Plan.IsNamed("Captain Testbeard", index))
check("a first word others share is not named", not Plan.IsNamed("Mottled Boar", index)
    and not Plan.IsNamed("Kobold Worker", index))
check("a last word two others share is not named", not Plan.IsNamed("Scarred Worker", index))
check("a mob seen at two places is never named", not Plan.IsNamed("Dustwind Testharpy", index))
check("one word is not named", not Plan.IsNamed("Wolf", index))
check("a group row is not counted", index.places["hyenas and raptors"] == nil)

-- The plan ------------------------------------------------------------------------
local plan = Plan:Plan(true)
local function Has(name, zone)
    return plan.byKey[(zone or HERE) .. "|" .. name] ~= nil
end
check("the plan is for your level", plan and plan.ready and plan.level == 12 and plan.low == 9 and plan.high == 14)
check("mobs near your level are on it", Has("Wandering Spirit") and Has("Night Web Spider") and Has("Moonrage Glutton", NEAR))
check("mobs far above or below are not", not Has("Old Grey Bear") and not Has("Tiny Grey Moth"))
check("a named mob is left out", not Has("Samuel Fipps") and plan.leftHere["Samuel Fipps"] == "named")
check("one with \" the \" and a title too", not Has("Gorehoof the Black") and not Has("Captain Testbeard"))
check("a shipped rare is left out", not Has("Araga") and plan.leftHere["Araga"] == "rare")
check("an elite is left out", not Has("Big Elite Ogre") and plan.leftHere["Big Elite Ogre"] == "elite")
check("critters, guards and dungeon mobs are left out", not Has("Test Rabbit") and not Has("Deathguard Testman")
    and not Has("Test Ghoul"))
check("the other side's zone is left out", not Has("Durotar Test Boar", ENEMY))
check("camps are by place", plan.byCamp[HERE .. "|Balnir Farmstead"] ~= nil
    and #plan.byCamp[HERE .. "|Balnir Farmstead"].entries == 3)
check("the plan is kept", Plan:Plan() == plan)

-- New Mobs First ------------------------------------------------------------------
SetKills("Bleeding Horror", HERE, 20)
SetKills("Wandering Spirit", HERE, 11)
local function Order(order)
    local seq = Plan:Sequence(plan, nil, order)
    local out = {}
    for _, item in ipairs(seq.items) do out[#out + 1] = item.step .. ":" .. item.camp.key end
    return seq, out
end
-- The best is the measured mob with the most worth from your own kills.
local WORTH = {}
local realEntry = ns.Rankings.Entry
ns.Rankings.Entry = function(_, key)
    if WORTH[key] then return { group = "measured", value = WORTH[key] } end
    return realEntry(ns.Rankings, key)
end
WORTH["Bleeding Horror"] = 50
Plan.worth = nil
local seq, out = Order("new")
check("new here, nearest camp first", out[1] == "here:" .. HERE .. "|Balnir Farmstead"
    and out[2] == "here:" .. HERE .. "|Venomweb Vale", table.concat(out, ", "))
check("then other zones, nearest zone first", out[3] == "elsewhere:" .. NEAR .. "|North Tide's Hollow"
    and out[4] == "elsewhere:" .. NEAR .. "|Valgan's Field", table.concat(out, ", "))
check("the far zone after the near one", out[6] == "elsewhere:" .. FAR .. "|Dry Hills", table.concat(out, ", "))
check("your best last", out[#out] == "best:" .. HERE .. "|Balnir Farmstead")
check("a measured mob is not a new one", (function()
    for _, entry in ipairs(seq.items[1].entries) do
        if entry.name == "Bleeding Horror" then return false end
    end
    return true
end)())
check("the closest to 20 comes first in its camp", seq.items[1].entries[1].name == "Wandering Spirit")
check("counts for the steps", seq.here == 3 and seq.elsewhere == 4 and seq.elseZone == NEAR and seq.elseCount == 3,
    ("%d %d %s %s"):format(seq.here, seq.elsewhere, tostring(seq.elseZone), tostring(seq.elseCount)))
check("measured of all near your level", seq.measured == 1 and seq.total == 8, seq.measured .. "/" .. seq.total)

-- This Zone First, Best Mob First, Nearest First.
seq, out = Order("zone")
check("This Zone First: new here, then your best here, no other zones", #out == 3
    and out[3] == "best:" .. HERE .. "|Balnir Farmstead", table.concat(out, ", "))
seq, out = Order("best")
check("Best Mob First: your best", #out == 1 and out[1] == "best:" .. HERE .. "|Balnir Farmstead")
WORTH["Bleeding Horror"] = nil
Plan.worth = nil
SetKills("Bleeding Horror", HERE, 5)
seq, out = Order("best")
check("Best Mob First with none measured: new mobs", out[1] == "here:" .. HERE .. "|Balnir Farmstead")
seq, out = Order("near")
check("Nearest First: the closest camp, new or done, any zone", out[1] == "near:" .. HERE .. "|Balnir Farmstead"
    and out[3] == "near:" .. NEAR .. "|North Tide's Hollow", table.concat(out, ", "))
check("the steps follow the order", table.concat(Plan.Steps("zone"), ",") == "here,best,elsewhere"
    and table.concat(Plan.Steps("best"), ",") == "best,here,elsewhere"
    and table.concat(Plan.Steps("new"), ",") == "here,elsewhere,best")
Plan:SetOrder("near")
check("an order is saved", ns.db.grindPlanOrder == "near")
Plan:SetOrder("new")
check("the default saves nothing", ns.db.grindPlanOrder == nil)

-- The tab -------------------------------------------------------------------------
Board:SetTab("grind")
check("the tab is picked and saved", Board.Tab() == "grind" and ns.db.zoneBoardTab == "grind")
UI:Draw()
-- The owner, 2026-12-01: the ring and "Level 12", no lines under it, and
-- the title wraps (it showed "Level 15...." beside the buttons).
check("the head says only the level", UI.headline:GetText() == L.Format("Level %d", 12), UI.headline:GetText())
check("no lines under the head", (UI.headsub:GetText() or "") == "", UI.headsub:GetText())
check("the head's title wraps, never cut", UI.headline:GetWordWrap() == true)
check("the ring is still there", UI.ring ~= nil)
check("Grind Order: shows the order", UI.grind.order:IsShown() and UI.grind.order:GetValue() == "new")
check("the steps strip, NEW HERE lit", UI.grind.step[1].title:GetText() == L["NEW HERE"]
    and UI.grind.step[1].sub:GetText() == L.Format("%d left", 4)
    and UI.grind.step[2].sub:GetText() == L.Format("%d in %s", 3, NEAR)
    and UI.grind.step[3].sub:GetText() == L["after that"], UI.grind.step[1].sub:GetText())
check("NOW, NEXT, THEN headings with the place", (UI.grind.heads[1].label:GetText() or ""):find("Balnir Farmstead", 1, true)
    and (UI.grind.heads[1].label:GetText() or ""):find(L["NOW"], 1, true)
    and (UI.grind.heads[3].label:GetText() or ""):find(NEAR, 1, true))
local first = UI.rows[1]
check("rows have a kill bar with 11/20", first:IsShown() and first.data.name == "Wandering Spirit"
    and first.killBar and first.killBar:IsShown() and first.killBar.text:GetText() == "11/20")
check("no FINISH ring or place line on its rows", not first.ring:IsShown() and not first.sub:IsShown())
check("the yards are the camp's", first.right:GetText() == ns.Arrow.Yards(120))
check("the foot says what is left out here", (UI.foot:GetText() or "") == L.Format(
    "Named mobs, rares, bosses and town guards are left out. %d here.", 8), UI.foot:GetText())
check("Show Again shows for the named ones", UI.grind.showAgain:IsShown())
check("Take Me There and Skip", UI.go:IsShown() and UI.skip:IsShown() and not UI.save:IsShown())
UI:Scroll(1)
check("FINISH's ticks hide", not UI.ticks:IsShown())

-- Compact (Show Less): the NOW camp's heading and its first two mobs, the
-- buttons on the head, the wheel stepping through that camp.
UI:SetOpen(false)
local function GrindRows()
    local names = {}
    for _, row in ipairs(UI.rows) do if row:IsShown() and row.data then names[#names + 1] = row.data.name end end
    return names
end
local compact = GrindRows()
check("compact: the NOW camp's first two mobs", #compact == 2 and compact[1] == "Wandering Spirit", table.concat(compact, ","))
check("compact: NOW only", UI.grind.heads[1]:IsShown() and not UI.grind.heads[2]:IsShown())
check("compact: no order, steps, more line or foot", not UI.grind.order:IsShown() and not UI.grind.steps:IsShown()
    and not UI.grind.more:IsShown() and not UI.foot:IsShown() and not UI.grind.showAgain:IsShown())
check("compact: Take Me There and Skip on the head", select(2, UI.skip:GetPoint()) == UI.head
    and select(2, UI.go:GetPoint()) == UI.skip)
check("compact: the strip reads Show More", UI.strip:IsShown() and UI.strip.label:GetText() == L["Show More"])
UI:Scroll(1)
compact = GrindRows()
check("compact: the wheel steps through the NOW camp", #compact == 2 and compact[1] ~= "Wandering Spirit"
    and UI.grindOffset == 1, table.concat(compact, ","))
UI:Scroll(9)
check("compact: and stops at its last mob", UI.grindOffset == UI.grindNowCount - 2)
UI:SetOpen(true)
check("open again: the order, steps and three camps come back", UI.grind.order:IsShown() and UI.grind.steps:IsShown()
    and UI.grind.heads[3]:IsShown() and UI.foot:IsShown() and UI.strip.label:GetText() == L["Show Less"])

-- A run -------------------------------------------------------------------------------
UI:Pick("Wandering Spirit")
UI:Go()
check("Take Me There starts a run at the mob picked", Plan.run and Plan.run.target == "Wandering Spirit")
check("the arrow points at its camp", ns.Arrow.grind and ns.Arrow.grind.grindPlan
    and ns.Arrow.grind.location == "Balnir Farmstead")
check("the mob aimed at gets the gold arrow", UI.rows[1].pointer:IsShown() and UI.rows[1].picked)
check("Next Mob and Stop on it", UI.nextMob:IsShown() and UI.stop:IsShown() and not UI.go:IsShown())

-- The 20th kill: on to the next mob in the same camp, with a line.
env.chat = {}
SetKills("Wandering Spirit", HERE, 20)
Plan:Killed("Wandering Spirit", HERE)
check("the 20th kill moves on in the same camp", Plan.run and Plan.run.target == "Bleeding Horror", Plan.run and Plan.run.target)
check("with a chat line", (env.chat[#env.chat] or ""):find(L.Format("%s is measured. On to %s, same camp.",
    ns.Util.Colored("accent", "Wandering Spirit"), ns.Util.Colored("accent", "Bleeding Horror")), 1, true) ~= nil, env.chat[#env.chat])
-- In a fight it waits.
_G.InCombatLockdown = function() return true end
SetKills("Bleeding Horror", HERE, 20)
Plan:Killed("Bleeding Horror", HERE)
check("in a fight it waits", Plan.run.target == "Bleeding Horror" and Plan.run.moveOn)
_G.InCombatLockdown = function() return false end
ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "PLAYER_REGEN_ENABLED")
check("after the fight it moves on", Plan.run and Plan.run.target == "Ravenous Darkhound", Plan.run and Plan.run.target)
env.chat = {}
SetKills("Ravenous Darkhound", HERE, 20)
Plan:Killed("Ravenous Darkhound", HERE)
check("a camp done: on to the next camp", Plan.run and Plan.run.target == "Night Web Spider"
    and Plan.run.camp == HERE .. "|Venomweb Vale", Plan.run and Plan.run.camp)
check("the chat line names it, with yards and a way", (env.chat[#env.chat] or ""):find(L.Format("%s is done. Next camp: %s, %d yards %s.",
    ns.Util.Colored("accent", "Balnir Farmstead"), ns.Util.Colored("accent", "Venomweb Vale"), 610, L["north"]), 1, true) ~= nil,
    env.chat[#env.chat])

-- The last one here: a note before a new zone.
env.chat = {}
SetKills("Night Web Spider", HERE, 20)
Plan:Killed("Night Web Spider", HERE)
check("before a new zone a note asks", UI.noteFrame and UI.noteFrame:IsShown()
    and UI.noteFrame.title:GetText() == L.Format("%s is done", HERE), UI.noteFrame and UI.noteFrame.title:GetText())
check("it names the next zone", (UI.noteFrame.text:GetText() or ""):find(NEAR, 1, true) ~= nil)
check("the arrow waits on the old camp", Plan.run.zone == HERE)
Plan:TakeNote()
check("Take Me There goes on to the next zone", Plan.run and Plan.run.zone == NEAR and not UI.noteFrame:IsShown()
    and ns.Arrow.grind and ns.Arrow.grind.zone == NEAR)

-- The arrow put away: the run is forgotten, nothing brings it back.
ns.Arrow:SetOn(false)
SetKills(Plan.run.target, NEAR, 20)
Plan:Killed(Plan.run.target, NEAR)
check("an arrow put away is never brought back", Plan.run == nil and not ns.Arrow.IsOn() and ns.Arrow.grind == nil)

-- Ask Before a New Zone off: no note.
Plan:SetAsk(false)
check("Ask off saves false", ns.db.grindPlanAsk == false)
for _, name in ipairs({ "Moonrage Glutton", "Moonrage Darksoul", "Moonrage Whitescalp" }) do SetKills(name, NEAR, 0) end
SetKills("Night Web Spider", HERE, 0)
local started = Plan:Start("Night Web Spider", HERE)
check("Take Me There brings the arrow back on", started and ns.Arrow.IsOn() and ns.Arrow.grind.grindPlan)
env.chat = {}
SetKills("Night Web Spider", HERE, 20)
Plan:Killed("Night Web Spider", HERE)
check("with Ask off it goes straight on", Plan.run and Plan.run.zone == NEAR and not (UI.noteFrame and UI.noteFrame:IsShown()))
check("and says the next camp", (env.chat[#env.chat] or ""):find("Next camp", 1, true) ~= nil, env.chat[#env.chat])
Plan:SetAsk(true)

-- Move On off: the arrow stays.
Plan:SetMoveOn(false)
local was = Plan.run.target
SetKills(was, NEAR, 20)
Plan:Killed(was, NEAR)
check("with Move On off the arrow stays", Plan.run.target == was)
Plan:SetMoveOn(true)
Plan:Stop()
check("Stop ends the run and lets the camp go", Plan.run == nil and ns.Arrow.grind == nil)

-- Every mob measured: the note says so.
for _, entry in ipairs(plan.entries) do SetKills(entry.name, entry.zone, 20) end
SetKills("Moonrage Glutton", NEAR, 19)
WORTH["Bleeding Horror"] = 90
Plan.worth = nil
Plan:Start("Moonrage Glutton", NEAR)
SetKills("Moonrage Glutton", NEAR, 20)
Plan:Killed("Moonrage Glutton", NEAR)
check("every mob measured: the note says so", UI.noteFrame:IsShown()
    and UI.noteFrame.title:GetText() == L["You've measured them all"])
check("it names your best", (UI.noteFrame.text:GetText() or ""):find("Bleeding Horror", 1, true) ~= nil)
Plan:NotNow()
check("Not Now ends the run", Plan.run == nil and not UI.noteFrame:IsShown())

-- A level: the band moves and a cheer says how many joined.
for _, entry in ipairs(plan.entries) do SetKills(entry.name, entry.zone, 0) end
Spot("Fresh Test Gorilla", HERE, "Balnir Farmstead", 17, 17)
ns.Grinding.cacheShape = "test2"
LEVEL = 15
env.chat = {}
Plan:LevelUp(15)
check("the level cheer says the band", (env.chat[#env.chat] or ""):find(L.Format("Level %d! Mobs from %d to %d count now.", 15, 12, 17), 1, true) ~= nil,
    env.chat[#env.chat])
check("and how many joined", (env.chat[#env.chat] or ""):find(L.Format("%d new mobs joined the plan.", 1), 1, true) ~= nil,
    env.chat[#env.chat])
check("mobs that went grey drop off", not Plan.plan.byKey[HERE .. "|Bleeding Horror"])
LEVEL = 14 -- the client still says the old level for a moment
check("the event's level wins over the client's old one", Plan.Level() == 15 and Plan:Plan().level == 15)

-- Show Again: the named ones come back here.
LEVEL = 12
Plan.toldLevel = nil
Plan:LevelUp(12)
Plan:ShowAgain(HERE)
plan = Plan:Plan(true)
check("Show Again brings back a named mob here", plan.byKey[HERE .. "|Samuel Fipps"] ~= nil
    and ns.db.grindPlanKeep[HERE]["Samuel Fipps"])
check("but not a rare or an elite", plan.byKey[HERE .. "|Araga"] == nil and plan.byKey[HERE .. "|Big Elite Ogre"] == nil)
-- Right-click hides it again (the Zone Board's skip, this zone only).
UI:HideMob(HERE, "Samuel Fipps")
plan = Plan:Plan(true)
check("a right-click hide takes it off", plan.byKey[HERE .. "|Samuel Fipps"] == nil)

-- A mob left out at one spot here and seen in the open at another (the
-- owner's Tirisfal Glades, 2026-12-01): it leaves the plan and its camp
-- both. Kept on the camp, it was never counted, the sort of NOW's rows
-- raised, and the tab stayed on "Reading this zone." or kept BEST's rows.
SPOTS[#SPOTS + 1] = { name = "Test Ghoul", zone = HERE, location = "Ghoul Field", minLevel = 12, maxLevel = 12,
    coords = { 40, 40 } }
ns.Grinding.cacheShape = "test-ghoul"
plan = Plan:Plan(true)
check("a mob left out at one spot here is off the plan", plan.byKey[HERE .. "|Test Ghoul"] == nil)
check("and off its camp", (function()
    for _, camp in ipairs(plan.camps) do
        for _, entry in ipairs(camp.entries) do
            if entry.name == "Test Ghoul" then return false end
        end
    end
    return true
end)())
local seqOk, seqErr = pcall(Plan.Sequence, Plan, plan, nil, "new")
check("the order is worked out", seqOk, seqErr)
Board:SetTab("grind")
local drawOk, drawErr = pcall(UI.Draw, UI)
check("the tab draws", drawOk, drawErr)
check("with its own rows, not BEST's", UI.foot:GetText() == UI.GrindFoot((function()
    local count = 0
    for _, why in pairs(plan.leftHere) do if why then count = count + 1 end end
    return count
end)()) and not UI.empty:IsShown())
table.remove(SPOTS)
ns.Grinding.cacheShape = "test"

-- Settings ------------------------------------------------------------------------
ns.HandleSlash("settings")
local controls = ns.SettingsUI.controls
ns.SettingsUI:Refresh()
check("the Settings switch reads on", controls.grindPlan and controls.grindPlan:GetChecked() == true)
controls.grindPlan:GetScript("OnClick")(controls.grindPlan)
check("the switch turns it off", ns.db.grindPlan == nil and not Plan.IsOn())
check("off, the tab goes back to FINISH", Board.Tab() == "finish")
check("the rows under it grey out", controls.grindPlanMoveOn.disabled and controls.grindPlanAsk.disabled)

-- In German.
local de = env.Load({ ui = true, locale = "deDE" })
check("the words are in German", de.L["Grind Order:"] ~= "Grind Order:"
    and de.L["You've measured them all"] ~= "You've measured them all")

suite.done()

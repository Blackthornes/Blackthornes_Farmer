-- Polestar's Grind to 60 tab tracks the kills and lists what comes next
-- (the owner, 2026-12-06: at the crocolisk Polestar said "Guide complete"
-- in place of the kill count).
--
-- Polestar ends a step whose goals are all gotos once you get there. The
-- lead went to the shared Blackthornes tab as one goto, so reaching the mob
-- ended the guide.
--
-- What must hold:
--   1. At the mob, the tab's first step still has a goal left: a kill goal
--      for the lead, with the count "Kills: 10/20".
--   2. The steps after it are the mobs Grind to 60 lists next, in order.
--   3. A kill moves the count in place: the tab is not opened again.
--   4. A new lead (Skip) opens the tab again with that mob first.
--   5. Closing the tab is Forget Arrow; Forget Arrow closes the tab.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("polestargrindsteps")
local check = suite.check

local clock, wall = 100, 1000000

_G.TomTom, _G.BlackthornesPolestar = nil, nil
local ns = env.Load({ ui = true })
local L = ns.L
local Arrow, ArrowUI = ns.Arrow, ns.ArrowUI

_G.GetTime = function() return clock end
_G.time = function() return wall end
_G.C_Item = { GetItemCount = function() return 12 end }
_G.IsInInstance = function() return false, "none" end

local facing = 0
_G.GetPlayerFacing = function() return facing end

env.InstallMaps()

env.Enable(ns)

local function near(a, b) return a and b and math.abs(a - b) < 0.01 end

ArrowUI:Build()
local frame = ArrowUI.frame

local polestar = env.FakePolestar()
local GUIDE = ns.PolestarGrind.GUIDE
local function TabOpen() return polestar.tabs[GUIDE] == true end

--- What Polestar does with a step: done when every goal but a note is done,
--- a goto by being there, any other goal by the player's tick.
local function StepDoneOnArrival(step)
    for _, goal in ipairs(step.goals) do
        if goal.t ~= "note" and goal.t ~= "goto" then return false end
    end
    return true
end
local function Goal(step, t)
    for _, goal in ipairs(step and step.goals or {}) do
        if goal.t == t then return goal end
    end
    return nil
end
local function KeyOf(title)
    for _, step in ipairs(polestar.steps or {}) do
        if step.title == title then return env.StepKey(step) end
    end
end
local function Titles()
    local out = {}
    for _, step in ipairs(polestar.steps or {}) do out[#out + 1] = step.title end
    return table.concat(out, ",")
end

-- Grind to 60 in Elwynn Forest at level 20.
local LEVEL = 20
_G.UnitLevel = function(unit)
    if unit == "target" then return env.world.target and env.world.target.level or 0 end
    return LEVEL
end
local ZONE = "Elwynn Forest"
local function Mob(item, id, name, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = ZONE, location = "Camp " .. name, minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end
Mob("Ps Hide", 99601, "Ps Crocolisk", 19, 20, { 50, 50 })
Mob("Ps Fang", 99602, "Ps Wolf", 20, 21, { 60, 40 })
Mob("Ps Silk", 99603, "Ps Spider", 21, 22, { 40, 60 })
local YARDS = { ["Ps Crocolisk"] = 10, ["Ps Wolf"] = 300, ["Ps Spider"] = 500 }
ns.LevelUp.Measure = function(row) return YARDS[row.name], YARDS[row.name] and 0 or nil end

local serial = 0
local function Kill(mob, count)
    for _ = 1, count do
        serial = serial + 1
        env.world.zone = ZONE
        env.world.target = { name = mob, level = LEVEL, dead = true, guid = "PS-" .. serial }
        env.world.loot = { { name = "12 Copper", money = true } }
        ns.Tracker:OnLoot()
    end
    env.world.target = nil
end

ns.db.arrowBy = "polestar"
ns.db.arrowTurnedOff = nil
ns.ZoneBoard:List(ZONE, true)
Kill("Ps Crocolisk", 10)
ns.LevelUp.kept = nil
local view = ns.LevelUp:View(true)
check("Grind to 60 leads with the crocolisk", view.lead and view.lead.name == "Ps Crocolisk",
    view.lead and view.lead.name)
env.world.position = { 0.50, 0.50 }
Arrow:SetOn(true)
ns.LevelUp:ShowWay(view.lead)
clock = clock + 10
ArrowUI:Draw(true)

-- 1. At the mob ---------------------------------------------------------------
check("the Grind to 60 tab is open", TabOpen())
check("and the shared tab is not", not polestar.tabs[ns.Polestar.GUIDE])
local first = polestar.steps and polestar.steps[1]
check("the first step is the lead", first and first.title == "Ps Crocolisk", first and first.title)
check("it goes there", Goal(first, "goto") ~= nil)
check("a kill goal for the mob", Goal(first, "kill") and Goal(first, "kill").target == "Ps Crocolisk")
check("so reaching it does not end the step", first and not StepDoneOnArrival(first))
check("the count", Goal(first, "note") and Goal(first, "note").text == L.Format("Kills: %d/%d", 10, 20),
    Goal(first, "note") and Goal(first, "note").text)
check("the tab is called Grind to 60", polestar.planners.blackthornesgrind and polestar.planners.blackthornesgrind().title == L["Grind to 60"])

-- 2. The steps after it -------------------------------------------------------
check("then the mobs Grind to 60 lists next", Titles() == "Ps Crocolisk,Ps Wolf,Ps Spider", Titles())
check("each a kill too", Goal(polestar.steps[2], "kill") and Goal(polestar.steps[2], "kill").target == "Ps Wolf")
check("with its own spot", Goal(polestar.steps[2], "goto") and math.abs(Goal(polestar.steps[2], "goto").x - 60) < 0.01)
local crocKey, wolfKey = KeyOf("Ps Crocolisk"), KeyOf("Ps Wolf")
check("two mobs in one zone are two steps to Polestar", crocKey and wolfKey and crocKey ~= wolfKey,
    tostring(crocKey) .. " / " .. tostring(wolfKey))

-- 3. A kill moves the count in place -------------------------------------------
local before = polestar.opened
Kill("Ps Crocolisk", 1)
ns.LevelUp:View(true)
clock = clock + 1
ArrowUI:Draw(true)
check("a kill moves the count", Goal(polestar.steps[1], "note").text == L.Format("Kills: %d/%d", 11, 20),
    Goal(polestar.steps[1], "note").text)
check("without opening the tab again", polestar.opened == before and TabOpen())
check("still on the crocolisk", polestar.steps[1].title == "Ps Crocolisk")
check("a kill keeps each mob's step", KeyOf("Ps Crocolisk") == crocKey and KeyOf("Ps Wolf") == wolfKey)

-- 4. A new lead ----------------------------------------------------------------
ns.LevelUp:Skip("Ps Crocolisk", ZONE)
clock = clock + 1
ArrowUI:Draw(true)
check("Skip moves the tab to the next mob", TabOpen() and polestar.steps[1].title == "Ps Wolf", Titles())
check("opened again on it", polestar.opened == before + 1)
check("the tab opened again is new steps to Polestar", KeyOf("Ps Wolf") ~= wolfKey)
check("the crocolisk is gone from the list", not Titles():find("Ps Crocolisk", 1, true), Titles())

-- 5. Put away -------------------------------------------------------------------
polestar.tabs[GUIDE] = nil
clock = clock + 1
ArrowUI:Draw(true)
check("closing the tab is Forget Arrow", not ns.LevelUp.Asked())
ArrowUI:Draw(true)
check("and it stays closed", not TabOpen())

Arrow:SetOn(true)
ns.LevelUp:ShowWay(ns.LevelUp:View(true).lead)
clock = clock + 1
ArrowUI:Draw(true)
check("back in its tab", TabOpen())
ns.LevelUp:ForgetArrow()
ArrowUI:Draw(true)
check("Forget Arrow closes the tab", not TabOpen())

-- 6. A mob on the other continent ------------------------------------------------
-- Take Me There from Kalimdor on a mob in the Eastern Kingdoms: our own arrow
-- can't measure a zone across the sea, so the step had no goto and Polestar
-- drew no path, arrow or line (found 2026-12-21). Polestar plans the trip
-- itself: it gets the zone's own map and the mob's spot.
local wolfRow
for _, row in ipairs(ns.LevelUp:View(true).rows or {}) do
    if row.name == "Ps Wolf" then wolfRow = row end
end
check("the wolf is listed", wolfRow ~= nil)
env.world.zone, env.world.mapID, env.world.position = "Durotar", 1, { 0.5, 0.5 }
ns.LevelUp.kept = nil
Arrow:SetOn(true)
ns.LevelUp:TakeMeThere(wolfRow)
clock = clock + 1
ArrowUI:Draw(true)
local far = polestar.steps and polestar.steps[1]
check("across the sea, the tab is on the wolf", TabOpen() and far and far.title == "Ps Wolf", Titles())
local go = Goal(far, "goto")
check("with a place for Polestar to plan the trip to", go ~= nil)
check("on Elwynn Forest's own map", go and go.map == ns.Spots.ZONE_MAPS["Elwynn Forest"], go and go.map)
check("at the wolf's spot", go and near(go.x, 60) and near(go.y, 40), go and (tostring(go.x) .. "," .. tostring(go.y)))
ns.LevelUp:ForgetArrow()
ArrowUI:Draw(true)
env.world.zone, env.world.mapID = ZONE, 37

-- Left as found: later suites share these globals.
_G.Polestar, _G.TomTom = nil, nil
ns.db.arrowBy = nil

suite.done()

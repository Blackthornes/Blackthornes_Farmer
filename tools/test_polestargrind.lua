-- Polestar keeps a Grind to 60 lead (the owner, 2026-12-06).
--
-- With Polestar picked under "Arrow:", the Grind to 60 lead went away from
-- Polestar's Blackthornes tab a moment after the player reached the camp:
-- the arrival rule (stay a moment, then put away) turned the arrow off, so
-- Grind to 60 had nothing left to move on to the next mob or zone.
--
-- What must hold:
--   1. Polestar picked, a Grind to 60 camp reached: the step stays in the
--      tab and the arrow stays on, however long the player stays.
--   2. Grind to 60 moves on: the tab's step moves to the new mob.
--   3. Forget Arrow and the red X still put it away.
--   4. Any other camp still puts itself away on arrival.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("polestargrind")

local clock, wall = 100, 1000000

_G.TomTom, _G.BlackthornesPolestar = nil, nil
local ns = env.Load({ ui = true })
local Arrow, ArrowUI = ns.Arrow, ns.ArrowUI

_G.GetTime = function() return clock end
_G.time = function() return wall end
_G.C_Item = { GetItemCount = function() return 12 end }
_G.IsInInstance = function() return false, "none" end

local facing = 0
_G.GetPlayerFacing = function() return facing end

-- Two zones of the Eastern Kingdoms side by side, and Durotar across the sea.
-- World coordinates: north runs up the map, west runs left.
local MAPS = {
    [37] = { name = "Elwynn Forest", mapType = 3, parentMapID = 13, continent = 0,
        top = 0, left = 0, width = 3000, height = 2000 },
    [52] = { name = "Westfall", mapType = 3, parentMapID = 13, continent = 0,
        top = -1500, left = 2600, width = 2500, height = 1700 },
    [13] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
    [1] = { name = "Durotar", mapType = 3, parentMapID = 12, continent = 1,
        top = 0, left = 0, width = 2000, height = 2000 },
    [12] = { name = "Kalimdor", mapType = 2, parentMapID = 947 },
    [947] = { name = "Azeroth", mapType = 1 },
}

_G.CreateVector2D = function(x, y) return { x = x, y = y } end

local function WorldPos(mapID, vector)
    local map = MAPS[mapID]
    if not (map and map.width) then return nil end
    local north = map.top - vector.y * map.height
    local west = map.left - vector.x * map.width
    return map.continent, { GetXY = function() return north, west end }
end

local C_Map = _G.C_Map
C_Map.GetMapInfo = function(mapID)
    local map = MAPS[mapID]
    if not map then return nil end
    return { name = map.name, mapType = map.mapType, parentMapID = map.parentMapID, mapID = mapID }
end
C_Map.GetMapChildrenInfo = function(mapID)
    local children = {}
    for id, map in pairs(MAPS) do
        if map.parentMapID == mapID then
            children[#children + 1] = { name = map.name, mapType = map.mapType, mapID = id }
        end
    end
    return children
end
C_Map.GetWorldPosFromMapPos = WorldPos
C_Map.GetMapWorldSize = function(mapID)
    local map = MAPS[mapID]
    if map and map.width then return map.width, map.height end
    return nil
end

env.world.zone = "Elwynn Forest"
env.world.subZone = ""
env.world.mapID = 37
env.world.position = { 0.45, 0.50 }

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local function near(a, b) return a and b and math.abs(a - b) < 0.01 end

ArrowUI:Build()
local frame = ArrowUI.frame
frame.IsShown = function(self) return self._shown end

-- A Polestar keeping tabs and steps, as its kept calls take them.
local tabs, steps, registered, planners = {}, nil, {}, {}
local Engine = {}
function Engine.TabIds() return tabs end
function Engine.GetTabs()
    local out = {}
    for id in pairs(tabs) do out[#out + 1] = { guideId = id } end
    return out
end
function Engine.CloseTab(index)
    local tab = Engine.GetTabs()[index]
    if tab then tabs[tab.guideId] = nil end
end
_G.Polestar = { API = { version = 1 }, Lookup = {}, Engine = Engine }
function _G.Polestar.API.ReplaceSteps(id, list)
    if not registered[id] or #list == 0 then return false end
    steps = list
    return true
end
function _G.Polestar.Lookup.RegisterPlanner(kind, fn) planners[kind] = fn end
function _G.Polestar.Lookup.Guide(kind, id)
    if not planners[kind] then return nil end
    local def = planners[kind](id)
    if not def then return nil end
    local gid = "lookup/" .. kind .. "/" .. tostring(id)
    registered[gid], tabs[gid] = true, true
    steps = def.steps
    return gid
end
-- A Grind to 60 lead has its own tab (Logic/PolestarGrind.lua); any
-- other camp goes in the shared Blackthornes tab.
local function TabOpen() return tabs[ns.PolestarGrind.GUIDE] == true or tabs[ns.Polestar.GUIDE] == true end
local function StepX()
    local goal = steps and steps[1] and steps[1].goals[1]
    return goal and goal.x
end

ArrowUI:Build()
local frame = ArrowUI.frame
frame.IsShown = function(self) return self._shown end
ns.db.arrowBy = "polestar"

local function Camp(x, levelUp)
    env.world.position = { 0.50, 0.50 }
    local camp = { zone = "Elwynn Forest", label = "Test Camp", count = 1, levelUp = levelUp, mobs = {
        { name = levelUp or "Near Bandit", zone = "Elwynn Forest", coords = { x, 50 }, minLevel = 5, maxLevel = 6 } } }
    Arrow:Grind(camp)
    clock = clock + 10
    ArrowUI:Draw(true)
end
local function Stay(seconds)
    for _ = 1, seconds do
        clock = clock + 1.02
        ArrowUI:Refresh()
    end
end

suite.check("Polestar is the arrow", ns.Polestar.ArrowBy() == "polestar", ns.Polestar.ArrowBy())

--------------------------------------------------------------------------------
-- 1. A Grind to 60 camp reached
--------------------------------------------------------------------------------

ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Camp(50, "Near Bandit")
suite.check("there, our tab holds the camp", ArrowUI.state.mode == "arrived" and TabOpen()
    and near(StepX(), 50) and not frame:IsShown(), ArrowUI.state.mode)
Stay(10)
suite.check("it stays on after the moment there", Arrow.IsOn() and ns.LevelUp.Asked())
suite.check("and stays in Polestar's tab", TabOpen() and near(StepX(), 50), tostring(StepX()))

--------------------------------------------------------------------------------
-- 2. Grind to 60 moves on
--------------------------------------------------------------------------------

Camp(60, "Far Wolf")
suite.check("the tab's step moves to the next mob", TabOpen() and near(StepX(), 60), tostring(StepX()))
Stay(10)
suite.check("and stays there too", Arrow.IsOn() and TabOpen() and near(StepX(), 60))

--------------------------------------------------------------------------------
-- 3. Forget Arrow and the red X
--------------------------------------------------------------------------------

ns.LevelUp:ForgetArrow()
ArrowUI:Draw(true)
suite.check("Forget Arrow takes it out of Polestar", not ns.LevelUp.Asked() and not TabOpen())

Arrow:SetOn(true)
Camp(50, "Near Bandit")
suite.check("back in the tab", TabOpen())
ArrowUI:Close()
ArrowUI:Draw(true)
suite.check("the red X puts it away", not Arrow.IsOn() and not TabOpen())

--------------------------------------------------------------------------------
-- 4. Any other camp still puts itself away
--------------------------------------------------------------------------------

ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Camp(50, nil)
suite.check("a plain camp there is in the tab", TabOpen())
Stay(5)
suite.check("then puts itself away", not Arrow.IsOn() and not TabOpen())

-- Left as found: later suites share these globals.
_G.Polestar, _G.TomTom = nil, nil
ns.db.arrowBy = nil

suite.done()

-- Polestar keeps a Gather Route going (the owner, 2026-12-08).
--
-- With Polestar picked under "Arrow:", the route's first stop went to the
-- shared Blackthornes tab. Reaching it ended that one step guide ("Guide
-- complete"), and the next stop, handed in with ReplaceSteps, took the done
-- mark of the stop before (Polestar knows a goto step by its map alone), so
-- Polestar showed no next stop while the route window listed more.
--
-- What must hold:
--   1. A route started: Polestar shows the stop the arrow points at, then
--      the stops after it.
--   2. A stop reached: Polestar shows the next stop as live, not complete.
--   3. Skip Stop does the same.
--   4. Stop closes the tab; the player closing the tab stops the route.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("polestarroute")

local clock, wall = 100, 1000000

_G.TomTom, _G.BlackthornesPolestar = nil, nil
local ns = env.Load({ ui = true })
local Arrow, ArrowUI, GatherRoute = ns.Arrow, ns.ArrowUI, ns.GatherRoute

_G.GetTime = function() return clock end
_G.time = function() return wall end
_G.C_Item = { GetItemCount = function() return 12 end }
_G.IsInInstance = function() return false, "none" end
_G.GetPlayerFacing = function() return 0 end

local MAPS = {
    [37] = { name = "Elwynn Forest", mapType = 3, parentMapID = 13, continent = 0,
        top = 0, left = 0, width = 3000, height = 2000 },
    [13] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
    [947] = { name = "Azeroth", mapType = 1 },
}
_G.CreateVector2D = function(x, y) return { x = x, y = y } end
local C_Map = _G.C_Map
C_Map.GetMapInfo = function(mapID)
    local map = MAPS[mapID]
    if not map then return nil end
    return { name = map.name, mapType = map.mapType, parentMapID = map.parentMapID, mapID = mapID }
end
C_Map.GetMapChildrenInfo = function(mapID)
    local children = {}
    for id, map in pairs(MAPS) do
        if map.parentMapID == mapID then children[#children + 1] = { name = map.name, mapType = map.mapType, mapID = id } end
    end
    return children
end
C_Map.GetWorldPosFromMapPos = function(mapID, vector)
    local map = MAPS[mapID]
    if not (map and map.width) then return nil end
    local north, west = map.top - vector.y * map.height, map.left - vector.x * map.width
    return map.continent, { GetXY = function() return north, west end }
end
C_Map.GetMapWorldSize = function(mapID)
    local map = MAPS[mapID]
    if map and map.width then return map.width, map.height end
end

env.world.zone, env.world.subZone, env.world.mapID = "Elwynn Forest", "", 37
local function Stand(x, y) env.world.position = { x, y } end
Stand(0.10, 0.10)

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

-- The route's own reads, on the same world.
ns.Spots.Skills = function() return { Mining = 100 } end
ns.Harvest.PlayerMapPosition = function() return 37, env.world.position[1], env.world.position[2] end
ns.Gathering.MapSize = function() return 3000, 2000 end
ns.Gathering.Clock = function() return wall end
ns.Respawn.BackAt = function() return nil end
ns.Spots.MAP_ZONES = ns.Spots.MAP_ZONES or {}
ns.Spots.MAP_ZONES[37] = "Elwynn Forest"
GatherRoute.WorthEach = function() return 10 end
local spots = {}
ns.Gathering.Spots = function() return spots end
for _, x in ipairs({ 0.2, 0.3, 0.4, 0.5, 0.6, 0.7 }) do
    spots[#spots + 1] = { kind = "ore", map = 37, x = x, y = 0.5, node = "Copper Vein" }
end
GatherRoute.Watch = function() end   -- the test looks by hand

ArrowUI:Build()
ArrowUI.frame.IsShown = function(self) return self._shown end

-- A Polestar as its kept calls behave. It knows a step by its goals' verbs
-- and ids, the first of quest, npc, item, spell, object, faction,
-- achievement, level, location or map: ReplaceSteps carries a done mark over
-- to a new step with the same key, and its save keeps every done mark, so a
-- guide opened again starts past the steps it already knows as done (found
-- 2026-12-15: the next stop in the same zone showed its check mark at once).
local tabs, planners, saved = {}, {}, {}
local Engine = {}
function Engine.TabIds()
    local out = {}
    for id in pairs(tabs) do out[id] = true end
    return out
end
function Engine.GetTabs()
    local out = {}
    for id in pairs(tabs) do out[#out + 1] = { guideId = id } end
    return out
end
function Engine.CloseTab(index)
    local tab = Engine.GetTabs()[index]
    if tab then tabs[tab.guideId] = nil end
end
local function Key(step)
    local ids = {}
    for i, goal in ipairs(step.goals) do
        ids[i] = goal.t .. ":" .. tostring(goal.quest or goal.npc or goal.item or goal.spell or goal.object
            or goal.faction or goal.achievement or goal.level or goal.location or goal.map or "")
    end
    return table.concat(ids, ",")
end
local function Opened(steps)
    local done = 0
    for _, step in ipairs(steps) do
        if saved[Key(step)] then done = done + 1 else break end
    end
    return done
end
_G.Polestar = { API = { version = 1 }, Lookup = {}, Engine = Engine }
function _G.Polestar.API.ReplaceSteps(id, list)
    local tab = tabs[id]
    if not tab or #list == 0 then return false end
    local doneKeys = {}
    for i = 1, tab.done do doneKeys[Key(tab.steps[i])] = true end
    local done = 0
    for _, step in ipairs(list) do
        if doneKeys[Key(step)] then done = done + 1 else break end
    end
    tab.steps, tab.done = list, done
    return true
end
function _G.Polestar.Lookup.RegisterPlanner(kind, fn) planners[kind] = fn end
function _G.Polestar.Lookup.Guide(kind, id)
    if not planners[kind] then return nil end
    local def = planners[kind](id)
    if not def then return nil end
    local gid = "lookup/" .. kind .. "/" .. tostring(id)
    tabs[gid] = { steps = def.steps, done = Opened(def.steps) }
    return gid
end

-- The tab that holds the route, its live step's x (0 to 1), and whether
-- Polestar calls it complete.
local function Tab()
    for _, tab in pairs(tabs) do return tab end
end
local function Live()
    local tab = Tab()
    local step = tab and tab.steps[tab.done + 1]
    return step and step.goals[1].x / 100 or nil
end
local function Complete()
    local tab = Tab()
    return tab ~= nil and tab.done >= #tab.steps
end
-- Polestar marks its live goto done when you stand on it.
local function PolestarReaches()
    local tab = Tab()
    if tab and tab.done < #tab.steps then
        tab.done = tab.done + 1
        saved[Key(tab.steps[tab.done])] = true
    end
end
local function near(a, b) return a and b and math.abs(a - b) < 0.001 end
local function Draw()
    clock = clock + 1
    ArrowUI:Draw(true)
end

ns.db.arrowBy = "polestar"
ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
suite.check("Polestar is the arrow", ns.Polestar.ArrowBy() == "polestar")

--------------------------------------------------------------------------------
-- 1. Start Route
--------------------------------------------------------------------------------

GatherRoute:Changed()
GatherRoute:Start()
Draw()
local first = GatherRoute.run and GatherRoute.run.aimed
suite.check("the route runs", first ~= nil)
suite.check("Polestar shows the first stop", near(Live(), first and first.x), tostring(Live()))
suite.check("and the stops after it", Tab() and #Tab().steps > 1, tostring(Tab() and #Tab().steps))

--------------------------------------------------------------------------------
-- 2. A stop reached
--------------------------------------------------------------------------------

for round = 1, 3 do
    local aimed = GatherRoute.run.aimed
    Stand(aimed.x, aimed.y)
    PolestarReaches()
    GatherRoute:Look()
    Draw()
    local nextStop = GatherRoute.run.aimed
    suite.check("stop " .. round .. " reached: the route moves on", nextStop ~= aimed)
    suite.check("stop " .. round .. " reached: Polestar is not complete", not Complete())
    suite.check("stop " .. round .. " reached: Polestar shows the next stop",
        near(Live(), nextStop.x), tostring(Live()) .. " vs " .. tostring(nextStop.x))
end

local tab = Tab()
local keys, apart = {}, true
for _, step in ipairs(tab and tab.steps or {}) do
    if keys[Key(step)] then apart = false end
    keys[Key(step)] = true
end
suite.check("every stop in the tab is its own step to Polestar", apart)

--------------------------------------------------------------------------------
-- 3. Skip Stop
--------------------------------------------------------------------------------

local before = GatherRoute.run.aimed
GatherRoute:Skip()
Draw()
suite.check("Skip Stop moves Polestar on too", GatherRoute.run.aimed ~= before
    and near(Live(), GatherRoute.run.aimed.x) and not Complete())

--------------------------------------------------------------------------------
-- 4. Put away
--------------------------------------------------------------------------------

GatherRoute:Stop()
Draw()
suite.check("Stop closes the tab", Tab() == nil)

GatherRoute:Start()
Draw()
suite.check("started again, the tab is back", Tab() ~= nil)
tabs = {}
Draw()
suite.check("the player closing the tab stops the route", not GatherRoute.Running())

suite.done()

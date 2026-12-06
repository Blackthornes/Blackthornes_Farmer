-- The goal arrow beside TomTom or Polestar, and the "Arrow:" pick once
-- Polestar is gone (bug pass, 2026-12-06).
--
-- What must hold:
--   1. While TomTom shows the way our pill is hidden and is drawn only
--      once a second. There a moment, the arrow still puts itself away
--      and takes its waypoint off TomTom (the owner, 2026-12-05). It
--      never did: each draw came more than a second after the last, so
--      the moment there started over every time.
--   2. A long gap (a dungeon, a loading screen) still starts the moment
--      over.
--   3. Polestar picked under "Arrow:", then Polestar turned off, with
--      TomTom installed: the setting reads TomTom, so TomTom gets the
--      waypoint. Our pill showed and TomTom got nothing.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("arrowhidden")

local clock, wall = 100, 1000000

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

local points = {}
local function Count()
    local count = 0
    for _ in pairs(points) do count = count + 1 end
    return count
end
local function FakeTomTom()
    points = {}
    _G.TomTom = {
        AddWaypoint = function(self, map, x, y, opts)
            local uid = { map, x, y }
            points[uid] = opts
            return uid
        end,
        RemoveWaypoint = function(self, uid) points[uid] = nil end,
        IsValidWaypoint = function(self, uid) return points[uid] ~= nil end,
    }
end
local function Camp(x)
    ns.db.arrowTurnedOff = nil
    env.world.position = { x, 0.50 }
    Arrow:SetOn(true)
    Arrow:Grind({ zone = "Elwynn Forest", label = "Test Camp", count = 1, mobs = {
        { name = "Near Bandit", zone = "Elwynn Forest", coords = { 50, 50 }, minLevel = 5, maxLevel = 6 } } })
    clock = clock + 10
    ArrowUI:Draw(true)
end

--------------------------------------------------------------------------------
-- 1. There, with TomTom showing the way
--------------------------------------------------------------------------------

FakeTomTom()
Camp(0.50)
suite.check("there, TomTom has the waypoint and our pill is hidden",
    ArrowUI.state.mode == "arrived" and not frame:IsShown() and Count() == 1, ArrowUI.state.mode)
-- The hidden pill's driver: a little over a second between draws.
clock = clock + 1.02
ArrowUI:Refresh()
suite.check("it stays a moment", Arrow.IsOn() and Count() == 1)
for _ = 1, 4 do
    clock = clock + 1.02
    ArrowUI:Refresh()
end
suite.check("then the arrow puts itself away", not Arrow.IsOn())
suite.check("and takes its waypoint off TomTom", Count() == 0, Count())
suite.check("a new goal may still turn it on", ns.db.arrowTurnedOff ~= true)

--------------------------------------------------------------------------------
-- 2. A long gap starts the moment over
--------------------------------------------------------------------------------

Camp(0.50)
clock = clock + 1.02
ArrowUI:Refresh()
clock = clock + 30
ArrowUI:Refresh()
suite.check("not drawn for a long while, it does not go at once", Arrow.IsOn())
clock = clock + 1.02
ArrowUI:Refresh()
suite.check("and stays a moment again", Arrow.IsOn())
for _ = 1, 3 do
    clock = clock + 1.02
    ArrowUI:Refresh()
end
suite.check("then goes", not Arrow.IsOn())

--------------------------------------------------------------------------------
-- 3. Polestar picked, then turned off, TomTom installed
--------------------------------------------------------------------------------

FakeTomTom()
ns.db.useTomTom = nil
ns.db.arrowBy = "polestar"
suite.check("Polestar is not installed", not ns.Polestar.Installed())
suite.check("the setting reads TomTom", ns.Polestar.ArrowBy() == "tomtom", ns.Polestar.ArrowBy())
suite.check("and TomTom's switch agrees", ns.TomTom.IsOn() == true)
Camp(0.45)
suite.check("TomTom gets the waypoint and our pill hides",
    ArrowUI.state.mode == "point" and Count() == 1 and not frame:IsShown(), Count())
suite.check("the pick is kept for when Polestar is back", ns.db.arrowBy == "polestar")
ns.db.useTomTom = false
suite.check("TomTom switched off before Polestar was picked stays off",
    ns.TomTom.IsOn() == false and ns.Polestar.ArrowBy() == "ours")
ns.db.useTomTom = nil
ns.db.arrowBy = "ours"
suite.check("Ours picked keeps TomTom out", ns.TomTom.IsOn() == false)
ns.db.arrowBy = "tomtom"
suite.check("TomTom picked keeps it in", ns.TomTom.IsOn() == true)

--------------------------------------------------------------------------------
-- 4. Polestar picked, a place with nowhere to point (Gather tab, 2026-12-06)
--
-- A goal bought from "trade goods vendors" in "any capital city" has no
-- spot. Polestar can't take it, and our pill came up beside Polestar's
-- arrow with nothing to point at. Polestar is the arrow the player picked,
-- so our pill stays hidden.
--------------------------------------------------------------------------------

ns.db.arrowBy = "polestar"
local installed = ns.Polestar.Installed
ns.Polestar.Installed = function() return true end
ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Arrow:Grind({ zone = "Elwynn Forest", label = "Vendor", count = 1, mobs = {
    { name = "trade goods vendors", zone = "any capital city", kind = "vendor" } } })
clock = clock + 10
ArrowUI:Draw(true)
suite.check("nowhere to point, Polestar picked: our pill stays hidden",
    ArrowUI.state.mode == "far" and not frame:IsShown(), ArrowUI.state.mode)
ns.db.arrowBy = "ours"
ArrowUI:Draw(true)
suite.check("with our arrow picked the pill still shows the place", frame:IsShown())
ns.Polestar.Installed = installed

-- Left as found: later suites share these globals.
_G.TomTom = nil

suite.done()

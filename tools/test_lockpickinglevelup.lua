-- Lockpicking Route after a level up (bug pass, 2026-12-19).
--
-- At the most your Lockpicking can reach now (five a level) every chest
-- stop is grey, "No skill here". A level up raises that top, so the same
-- chests give skill again. The route's kept layout knew your skill but not
-- its top, so the stops stayed grey for up to five minutes.
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("lockpickinglevelup")
local check = suite.check

-- The suites share one Lua: every global and stub set here is put back.
local SET = { "GetNumSkillLines", "GetSkillLineInfo", "UnitLevel" }
local kept = {}
for _, name in ipairs(SET) do kept[name] = _G[name] end

local ns = env.Load({ ui = true })
local Route, Box = ns.GatherRoute, ns.Lockboxes
local stubs = {
    { ns.Harvest, "PlayerMapPosition" }, { ns.Gathering, "MapSize" }, { ns.Gathering, "Clock" },
    { ns.Respawn, "BackAt" }, { ns.Gathering, "Spots" },
}
for _, stub in ipairs(stubs) do stub[3] = stub[1][stub[2]] end
local keptData, keptZone = ns.FootlockerData, ns.Spots.MAP_ZONES[1440]

local lines = { { "Lockpicking", 150, 150 } }
_G.GetNumSkillLines = function() return #lines end
_G.GetSkillLineInfo = function(index)
    local line = lines[index]
    if not line then return nil end
    return line[1], false, nil, line[2], 0, 0, line[3]
end
local level = 30
_G.UnitLevel = function() return level end

local ASH = 1440
ns.Harvest.PlayerMapPosition = function() return ASH, 0.10, 0.20 end
ns.Gathering.MapSize = function() return 1000, 1000 end
local clock = 1000
ns.Gathering.Clock = function() return clock end
ns.Respawn.BackAt = function() return nil end
ns.Spots.MAP_ZONES[ASH] = "Ashenvale"
ns.Gathering.Spots = function() return {} end
ns.FootlockerData = { chests = { { "Battered Footlocker", 110, ASH, { 20.0, 30.0, 22.0, 32.0, 24, 30 } } }, names = {} }
Box.shippedSpots, Box.shippedNeeds = nil, nil
ns.db.gatherRoute = nil
ns.db.grindGives = "lockbox"
Box.ForgetSkill()
Route:SetRouteMode("lockbox", true)
Route:SetPage("chest")
Route:SetLeveling("lockbox", true)

local function Grey(plan)
    local grey = 0
    for _, stop in ipairs(plan.stops) do if stop.tier == 4 then grey = grey + 1 end end
    return grey
end

local plan = Route:Plan()
check("at the top of Lockpicking every chest is grey", #plan.stops == 3 and Grey(plan) == 3,
    #plan.stops .. " stops, " .. Grey(plan) .. " grey")

-- A level up: the top goes to 155 and the game says the skill lines changed.
clock = clock + 20
level = 31
lines = { { "Lockpicking", 150, 155 } }
Box.ForgetSkill()
check("Lockpicking sees the new top", Box.Cap() == 155 and not Box.AtCap())
plan = Route:Plan()
check("after a level up the chests give skill again", Grey(plan) == 0,
    Grey(plan) .. " of " .. #plan.stops .. " still grey")

Route:SetRouteMode("lockbox", false)
ns.db.grindGives = nil
ns.db.gatherRoute = nil
ns.FootlockerData, ns.Spots.MAP_ZONES[ASH] = keptData, keptZone
Box.shippedSpots, Box.shippedNeeds = nil, nil
for _, stub in ipairs(stubs) do stub[1][stub[2]] = stub[3] end
for _, name in ipairs(SET) do _G[name] = kept[name] end
Box.ForgetSkill()
Route:Changed()

suite.done()

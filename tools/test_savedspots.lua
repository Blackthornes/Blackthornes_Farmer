-- Gather Route with the spots another gathering addon saved (2026-12-23).
--
-- What matters: on by default once that addon runs, nothing at all without
-- it; its herb and ore spots join the loop only where you stand and where
-- the route goes; only nodes you can gather now; your own spot wins where
-- both stand; none of it reaches your save, your counts or its data; and a
-- new or broken shape gives no spots and no error.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("savedspots")
local check = suite.check

local function Setup(opts)
    _G.GatherMate2, _G.GatherMate2HerbDB, _G.GatherMate2MineDB, _G.LibStub = nil, nil, nil, nil
    local ns = env.Load(opts or { ui = true })
    local t = { ns = ns, skills = { Herbalism = 75, Mining = 1 }, here = { 1, 0.5, 0.5 }, spots = {}, clock = 1000 }
    ns.Spots.Skills = function() return t.skills end
    ns.Harvest.PlayerMapPosition = function() return t.here[1], t.here[2], t.here[3] end
    ns.Gathering.MapSize = function() return 1000, 1000 end
    ns.Gathering.Clock = function() return t.clock end
    ns.Gathering.Spots = function() return t.spots end
    ns.Spots.MAP_ZONES[1], ns.Spots.MAP_ZONES[2], ns.Spots.MAP_ZONES[3] = "Test Vale", "Test Hills", "Test Marsh"
    ns.GatherRoute.ZoneHour = function(zone) return zone == "Test Hills" and 5000 or nil end
    return t
end

-- A stand-in with the same calls, and a packing of its own: Farmer must ask
-- the addon to unpack a place, never do it by hand.
local NAMES = {
    ["Herb Gathering"] = { [1] = "Peacebloom", [2] = "Silverleaf", [3] = "Black Lotus", [4] = "Strange Fern", [5] = "Wilted Peacebloom" },
    Mining = { [1] = "Copper Vein", [2] = "Rich Thorium Vein" },
}
local function Pack(x, y) return math.floor(x * 10000 + 0.5) * 100000 + math.floor(y * 10000 + 0.5) end
local function Install(herbs, ores)
    _G.GatherMate2HerbDB, _G.GatherMate2MineDB = herbs, ores or {}
    _G.GatherMate2 = {
        gmdbs = { ["Herb Gathering"] = herbs, Mining = ores or {} },
        DecodeLoc = function(_, id) return math.floor(id / 100000) / 10000, id % 100000 / 10000 end,
        GetNameForNode = function(_, kind, id) return NAMES[kind][id] end,
    }
end
local function Herbs()
    local list = {}
    for i = 1, 6 do list[Pack(0.1 * i, 0.2)] = 1 end
    list[Pack(0.2, 0.8)] = 3 -- far over your skill
    list[Pack(0.4, 0.8)] = 4 -- nobody knows its need
    return list
end
local function Count(plan)
    local n = 0
    for _, stop in ipairs(plan.stops) do if stop.spot.saved then n = n + 1 end end
    return n
end

-- Without the addon -----------------------------------------------------------
local t = Setup()
local ns = t.ns
local Route, Saved = ns.GatherRoute, ns.SavedSpots
check("not there without the addon", Saved.Present() == false)
check("nothing asked, no route", Route:Plan().needs == 5)
local function HasRow(ns)
    local _, rows = env.SettingsRows(ns, "farmer", "map")
    for _, row in ipairs(rows) do if row.label == "Spots From Other Addons:" then return true end end
    return false
end
check("no switch without the addon", not HasRow(ns))

-- With it ---------------------------------------------------------------------
local herbs = { [1] = Herbs(), [2] = { [Pack(0.7, 0.7)] = 1 }, [3] = Herbs() }
local ores = { [1] = { [Pack(0.9, 0.9)] = 1, [Pack(0.8, 0.9)] = 2 } }
Install(herbs, ores)
check("on by default, nothing saved", Saved.IsOn() and ns.db.gatherRouteOtherSpots == nil)
Route:Changed()
local plan = Route:Plan()
check("a route with no gathers of your own", plan.needs == nil and plan.nextStop ~= nil and plan.map == 1)
check("herbs and ore you can gather, no more", #plan.stops == 7 and Count(plan) == 7, #plan.stops)
for _, stop in ipairs(plan.stops) do
    check("only nodes in reach: " .. stop.spot.node, stop.spot.node == "Peacebloom" or stop.spot.node == "Copper Vein")
end
check("other zones aren't judged by them", plan.best == nil)
check("your own list stays empty", #t.spots == 0)

-- A page takes one kind, and Skinning none.
Route:SetPage("ore")
check("the Ore page has too few", Route:Plan().needs == 5)
Route:SetPage("skin")
t.skills.Skinning = 50
check("Leather takes none", Route:Plan().needs == 5 and #Route:Plan().stops == 0)
Route:SetPage(nil)

-- A skill up opens a node, and the kept loop takes it in.
check("Black Lotus is out of reach", Route.Need({ saved = true, need = 300 }) == 300)
t.skills.Herbalism = 300
t.clock = t.clock + 2
plan = Route:Plan()
check("a skill up adds what you can gather now", #plan.stops == 8, #plan.stops)
t.skills.Herbalism = 75
t.clock = t.clock + 2
check("and the loop follows back down", #Route:Plan().stops == 7)

-- The hide list.
ns.DB.IsHiddenSource = (function(was)
    return function(db, name) if name == "Copper Vein" then return true end return was(db, name) end
end)(ns.DB.IsHiddenSource)
ns.DB.hiddenVersion = (ns.DB.hiddenVersion or 0) + 1
Route:Changed()
check("a hidden node stays out", #Route:Plan().stops == 6)

-- Your own spots win ----------------------------------------------------------
local own = { kind = "herb", map = 1, x = 0.105, y = 0.2, node = "Silverleaf", last = 10, gathers = 3 }
t.spots[1] = own
Route:Changed()
plan = Route:Plan()
local mine = 0
for _, stop in ipairs(plan.stops) do if stop.spot == own then mine = mine + 1 end end
check("your spot takes the place of the saved one", mine == 1 and #plan.stops == 6 and Count(plan) == 5)
t.spots[2] = { kind = "herb", map = 9, x = 0.1, y = 0.1, node = "Strange Fern" }
Route:Changed()
check("a node with no known need counts once you gathered one", #Route:Plan().stops == 7)
t.spots[2] = nil

-- Two saved at one place are one stop.
herbs[1][Pack(0.605, 0.2)] = 2
Route:Changed()
check("two saved at one place are one stop", #Route:Plan().stops == 6)
herbs[1][Pack(0.605, 0.2)] = nil

-- Walking it: a gather at a saved stop marks it picked and moves on.
Route:Changed()
ns.Arrow.Grind = function(arrow, camp) arrow.grind = camp; return true end
check("the route starts", Route:Start() == true)
local first = Route.run.aimed
check("the arrow points at a saved spot", first and first.saved == true)
Route:Look()
t.clock = t.clock + 400
Route:Look()
check("the same place is the same stop after the layout is made again", (function()
    for _, stop in ipairs(Route:Plan().stops) do if stop.spot == first then return true end end
end)())
t.clock = t.clock + 1
t.spots[#t.spots + 1] = { kind = "herb", map = 1, x = first.x, y = first.y, node = "Silverleaf", last = t.clock, gathers = 1 }
ns.Gathering.spotsVersion = (ns.Gathering.spotsVersion or 0) + 1
Route:Look()
check("a gather there moves the route on", Route.run.aimed ~= first and Route.run.aimed ~= t.spots[#t.spots])
Route:Stop()
t.spots[#t.spots] = nil

-- Current Zone Only off: the best zone by your own gathers takes them too.
for i = 1, 5 do t.spots[#t.spots + 1] = { kind = "herb", map = 2, x = 0.1 * i, y = 0.5, node = "Peacebloom" } end
Route:SetZoneOnly(false)
plan = Route:Plan()
check("the best zone's saved spots join in", plan.map == 2 and #plan.stops == 6 and Count(plan) == 1, #plan.stops)
Route:SetZoneOnly(true)

-- The empty page counts only what you gathered.
herbs[3] = { [Pack(0.1, 0.1)] = 1 }
t.here[1] = 3
Route:Changed()
plan = Route:Plan()
check("too few: the count is your own gathers", plan.needs == 5 and plan.spotsZone == 0)
t.here[1] = 1

-- Off -------------------------------------------------------------------------
Saved:SetOn(false)
check("off saves false", ns.db.gatherRouteOtherSpots == false and Count(Route:Plan()) == 0)
Saved:SetOn(true)
check("on saves nothing", ns.db.gatherRouteOtherSpots == nil)
Route:Plan()
check("its data is left as it was", herbs[1][Pack(0.1, 0.2)] == 1 and next(ores[2] or {}) == nil and herbs[9] == nil)
local function Holds(value, seen)
    if type(value) ~= "table" or seen[value] then return false end
    seen[value] = true
    if rawget(value, "saved") == true and value.kind then return true end
    for _, inner in pairs(value) do if Holds(inner, seen) then return true end end
    return false
end
check("none of it is in your save", not Holds(ns.db, {}))

-- Missing, broken or changed ----------------------------------------------------
local function Survives(what)
    Route:Changed()
    local ok, got = pcall(Route.Plan, Route)
    check(what .. ": no error, no saved spots", ok and Count(got) == 0, tostring(got))
end
local good = _G.GatherMate2
_G.GatherMate2 = "text"; Survives("not a table")
_G.GatherMate2 = {}; Survives("no calls")
_G.GatherMate2 = { DecodeLoc = good.DecodeLoc, GetNameForNode = good.GetNameForNode }
_G.GatherMate2HerbDB, _G.GatherMate2MineDB = nil, nil
Survives("no lists")
_G.GatherMate2HerbDB = { [1] = 5 }; Survives("a list that is a number")
_G.GatherMate2HerbDB = { [1] = { a = {}, [2] = "x", [Pack(0.1, 0.1)] = { 1 } } }; Survives("entries in a new shape")
_G.GatherMate2 = { gmdbs = good.gmdbs, DecodeLoc = function() error("changed") end, GetNameForNode = good.GetNameForNode }
Survives("unpacking fails")
_G.GatherMate2.DecodeLoc = function() return 44, -3 end; Survives("places off the map")
_G.GatherMate2.DecodeLoc = good.DecodeLoc
_G.GatherMate2.GetNameForNode = function() error("changed") end; Survives("naming fails")
_G.GatherMate2.GetNameForNode = function() return nil end; Survives("no names")
_G.GatherMate2 = { DecodeLoc = good.DecodeLoc, GetNameForNode = good.GetNameForNode }
_G.GatherMate2HerbDB = { [1] = Herbs() }
Route:Changed()
check("its saved list alone is enough", Count(Route:Plan()) > 0)
t.skills = nil
Survives("skills not read yet")

-- A big imported map stays quick: each place is held against its neighbours.
t.skills = { Herbalism = 75 }
local many = {}
for i = 0, 1999 do many[Pack(0.01 + (i % 50) * 0.019, 0.01 + math.floor(i / 50) * 0.024)] = 1 end
_G.GatherMate2HerbDB = { [1] = many }
local yards, was = 0, Route.Yards
Route.Yards = function(...) yards = yards + 1; return was(...) end
local all = Saved:For(1, { herb = true }, {})
Route.Yards = was
check("2,000 places, few looked at twice", #all == 2000 and yards < 20000, #all .. " spots, " .. yards)

-- Crossing another zone: the route stays with your best zone. ---------------
do
    local g = Setup()
    local R = g.ns.GatherRoute
    g.ns.GatherRoute.ZoneHour = function() return nil end
    Install({ [1] = Herbs() })
    for i = 1, 5 do g.spots[i] = { kind = "herb", map = 2, x = 0.1 * i, y = 0.5, node = "Peacebloom" } end
    R:SetZoneOnly(false)
    g.here[1] = 3
    check("the route is for your best zone", R:Plan().map == 2)
    g.here[1] = 1
    check("and stays so in a zone full of saved spots", R:Plan().map == 2)
end

-- A long list picked from afar is picked again, by what is near, on arrival.
do
    local g = Setup()
    local R = g.ns.GatherRoute
    local wide = {}
    for i = 0, 299 do wide[Pack(0.02 + (i % 30) * 0.032, 0.05 + math.floor(i / 30) * 0.09)] = 1 end
    Install({ [2] = wide, [3] = { [Pack(0.5, 0.5)] = 1 } })
    for i = 1, 5 do g.spots[i] = { kind = "herb", map = 2, x = 0.9, y = 0.15 * i, node = "Peacebloom" } end
    R:SetZoneOnly(false)
    g.here[1] = 3
    check("forty stops from afar", R:Plan().map == 2 and #R:Plan().stops == R.MAX_STOPS)
    g.here[1], g.here[2], g.here[3] = 2, 0.9, 0.5
    g.clock = g.clock + 2
    local furthest = 0
    for _, stop in ipairs(R:Plan().stops) do furthest = math.max(furthest, stop.yards) end
    check("near ones on arrival", furthest < 400, furthest)
    local kept = R.order.list
    g.here[1] = 4
    g.ns.Spots.MAP_ZONES[4] = "Test Shore"
    _G.GatherMate2HerbDB[4] = { [Pack(0.5, 0.5)] = 1 }
    g.clock = g.clock + 2
    R:Plan()
    check("a step over the border keeps them", R.order.list == kept)
end

-- Stops close together: a gather at one never checks off the next. ----------
do
    local g = Setup()
    local R = g.ns.GatherRoute
    local row = {}
    for i = 0, 5 do row[Pack(0.2 + i * 0.06, 0.5)] = 1 end
    Install({ [1] = row })
    g.ns.Arrow.Grind = function(arrow, camp) arrow.grind = camp; return true end
    g.here[2] = 0.05
    R:Start()
    local gathered = R.run.aimed
    R:Look()
    -- Within reach of it, it is checked and the next is aimed at.
    g.here[2] = gathered.x - 0.05
    g.clock = g.clock + 5
    R:Look()
    local after = R.run.aimed
    check("the next is aimed at", after ~= gathered and math.abs(after.x - 0.26) < 0.001, after.x)
    -- Then you gather the first one.
    g.here[2] = gathered.x
    g.clock = g.clock + 5
    g.spots[1] = { kind = "herb", map = 1, x = gathered.x, y = 0.5, node = "Peacebloom", first = g.clock, last = g.clock, gathers = 1 }
    g.ns.Gathering.spotsVersion = (g.ns.Gathering.spotsVersion or 0) + 1
    R:Plan()
    R:Look()
    check("a gather leaves the next stop alone, and the arrow on it", R.run.aimed == after and not R.run.visited[after])
end

-- A node the route didn't know, picked near the next stop: that one was taken
-- or gone, whoever lays the route out first.
for _, planFirst in ipairs({ true, false }) do
    local g = Setup()
    _G.GatherMate2 = nil
    local R = g.ns.GatherRoute
    for i = 1, 6 do g.spots[i] = { kind = "herb", map = 1, x = 0.15 * i, y = 0.8, node = "Peacebloom", first = 1, last = 1 } end
    g.ns.Arrow.Grind = function(arrow, camp) arrow.grind = camp; return true end
    g.here[2], g.here[3] = 0.1, 0.5
    R:Start()
    R:Look()
    local aimed = R.run.aimed
    g.clock = g.clock + 5
    g.spots[7] = { kind = "herb", map = 1, x = aimed.x, y = aimed.y - 0.05, node = "Silverleaf", first = g.clock, last = g.clock }
    g.ns.Gathering.spotsVersion = (g.ns.Gathering.spotsVersion or 0) + 1
    if planFirst then R:Plan() end
    R:Look()
    check("an unknown node near the stop moves on, " .. tostring(planFirst), R.run.visited[aimed] == true)
end

-- Without saved spots, a known node picked near the next stop still moves on.
do
    local g = Setup()
    local R = g.ns.GatherRoute
    for i = 1, 6 do g.spots[i] = { kind = "herb", map = 1, x = 0.07 * i, y = 0.5, node = "Peacebloom", first = 1, last = 1 } end
    g.ns.Arrow.Grind = function(arrow, camp) arrow.grind = camp; return true end
    g.here[2] = 0.07
    R:Start()
    g.clock = g.clock + 5
    R:Look()
    local aimed = R.run.aimed
    check("the second stop is next", aimed == g.spots[2])
    g.clock = g.clock + 5
    g.spots[1].last = g.clock
    g.ns.Gathering.spotsVersion = (g.ns.Gathering.spotsVersion or 0) + 1
    R:Look()
    check("a known node near it moves on, as before", R.run.visited[aimed] == true)
end

-- The switch, on a page built while the addon runs.
do
    local g = Setup()
    Install({ [1] = Herbs() })
    check("the switch shows with the addon", HasRow(g.ns))
    local control = env.SettingsControl(g.ns, "farmer", "map", "Spots From Other Addons:")
    env.Click(control)
    check("a click turns it off", g.ns.db.gatherRouteOtherSpots == false and Count(g.ns.GatherRoute:Plan()) == 0)
end

-- A German client: ore needs are known through the addon's own words. --------
do
    local g = Setup({ ui = true, locale = "deDE" })
    local words = { ["Copper Vein"] = "Kupfervorkommen", ["Rich Thorium Vein"] = "Reiches Thoriumvorkommen" }
    Install({}, { [1] = {} })
    for i = 1, 5 do _G.GatherMate2MineDB[1][Pack(0.1 * i, 0.3)] = 1 end
    _G.GatherMate2MineDB[1][Pack(0.9, 0.3)] = 2
    _G.GatherMate2.GetNameForNode = function(_, kind, id) return words[NAMES[kind][id]] end
    _G.LibStub = setmetatable({}, { __call = function()
        return { GetLocale = function(_, app) return app == "GatherMate2Nodes" and words or nil end }
    end })
    g.ns.GatherRoute:Changed()
    local got = g.ns.GatherRoute:Plan()
    check("German ore in reach only", #got.stops == 5 and got.stops[1].spot.node == "Kupfervorkommen", #got.stops)
    _G.LibStub = nil
end

_G.GatherMate2, _G.GatherMate2HerbDB, _G.GatherMate2MineDB = nil, nil, nil
suite.done()

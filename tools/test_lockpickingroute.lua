-- Route Mode on the Lockboxes page (the owner said build it, 2026-12-17,
-- from a mockup whose words he approved).
--
-- What matters: Route Mode shows on Lockboxes only for a character that
-- knows Lockpicking; its stops are world footlockers and chests only (your
-- own chest pins and the shipped spawns, never mob lockboxes or Pick
-- Pocket); your own pin wins over the spawn it stands on and takes that
-- spawn's Lockpicking; chests above your skill are left out; grey ones go
-- last with "No skill here" in Leveling Mode; at the most your Lockpicking
-- can reach now (five a level) no chest gives skill; chests inside an
-- instance stay out; opening a chest marks its stop "Opened"; the words
-- read as the mockup; and the shipped list is sound.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("lockpickingroute")
local check = suite.check

-- The suites share one Lua: every global this one sets is put back at the end.
local SET = { "GetNumSkillLines", "GetSkillLineInfo", "UnitLevel" }
local kept = {}
for _, name in ipairs(SET) do kept[name] = _G[name] end

local ns = env.Load({ ui = true })
local Route, Box, GrindingUI, L = ns.GatherRoute, ns.Lockboxes, ns.GrindingUI, ns.L

-- The skill lines: a warrior, or a rogue with Lockpicking `rank` of `most`.
local lines = { { "Defense", 100 } }
_G.GetNumSkillLines = function() return #lines end
_G.GetSkillLineInfo = function(index)
    local line = lines[index]
    if not line then return nil end
    return line[1], false, nil, line[2], 0, 0, line[3]
end
local level = 30
_G.UnitLevel = function() return level end

local function Rogue(rank, most)
    lines = { { "Defense", 100 }, { "Lockpicking", rank, most } }
    Box.ForgetSkill()
    Route:Changed()
    Route.order, Route.layout, Route.chestSpots = nil, nil, nil
end
local function Warrior()
    lines = { { "Defense", 100 } }
    Box.ForgetSkill()
    Route:Changed()
end

-- Where you stand and the map.
local ASH, BFD = 1440, 9999
local here = { ASH, 0.10, 0.20 }
ns.Harvest.PlayerMapPosition = function() return here[1], here[2], here[3] end
ns.Gathering.MapSize = function() return 1000, 1000 end
local clock = 1000
ns.Gathering.Clock = function() return clock end
ns.Respawn.BackAt = function() return nil end
ns.Spots.MAP_ZONES[ASH] = "Ashenvale"
ns.Spots.MAP_ZONES[BFD] = "Blackfathom Deeps"

-- Your own spots: an herb, and later a chest pin or two.
local spots = {}
ns.Gathering.Spots = function() return spots end
local function Pin(kind, map, x, y, node)
    local spot = { kind = kind, map = map, x = x, y = y, node = node, gathers = 1, last = clock - 5000 }
    spots[#spots + 1] = spot
    ns.Gathering.spotsVersion = (ns.Gathering.spotsVersion or 0) + 1
    return spot
end
Pin("herb", ASH, 0.5, 0.5, "Peacebloom")

-- The shipped spawns: a known set, so the counts are sure.
local shipped = ns.FootlockerData
ns.FootlockerData = {
    chests = {
        { "Waterlogged Footlocker", 70, ASH, { 10.0, 30.0, 12.0, 32.0, 14.0, 30.0 } },
        { "Battered Footlocker", 110, ASH, { 20.0, 30.0, 22.0, 32.0 } },
        { "Mossy Footlocker", 225, ASH, { 30.0, 30.0 } },
        { "Battered Footlocker", 70, BFD, { 50.0, 50.0, 52.0, 52.0 } },
    },
    names = { deDE = { ["Battered Footlocker"] = "Ramponierte Schließkiste" } },
}
Box.shippedSpots, Box.shippedNeeds = nil, nil

-- A lockbox from a mob and a pocket you picked: never route stops.
ns.db.pocketLog = { [1234] = { name = "Shadethicket Raincaller", zone = "Ashenvale", picks = 3,
    items = { [4632] = 1 }, coords = { 30, 30 }, minLevel = 25, maxLevel = 26 } }

--------------------------------------------------------------------------------
-- Who gets Route Mode on Lockboxes
--------------------------------------------------------------------------------

ns.db.gatherRoute = nil
Warrior()
check("no Route Mode on Lockboxes without Lockpicking", GrindingUI.OffersRouteMode("lockbox") == false)
Rogue(102, 150)
check("Route Mode on Lockboxes for a rogue", GrindingUI.OffersRouteMode("lockbox") == true)
check("its hover", GrindingUI.ROUTE_TIPS.lockbox == "Plan a loop through the footlockers and chests here.")
check("off unless ticked", Route.RouteMode("lockbox") == false)
ns.db.grindGives = "lockbox"
check("unticked, Lockboxes shows its list", GrindingUI.Layout() == "lockbox")
Route:SetRouteMode("lockbox", true)
check("ticked, Lockboxes shows the route", GrindingUI.Layout() == "route" and Route.page == "chest")
check("the page keeps to chests", (function()
    local kinds = Route.Kinds()
    return kinds.chest == true and not kinds.herb and not kinds.ore and not kinds.skin
end)())
check("the Herbs, Ore and Skins ticks never take chests", (function()
    local page = Route.page
    Route.page = nil
    local kinds = Route.Kinds()
    Route.page = page
    return kinds.chest == nil
end)())

--------------------------------------------------------------------------------
-- The stops
--------------------------------------------------------------------------------

-- At 130: the 70s and 110s open, the 225 does not.
Rogue(130, 150)
local plan = Route:Plan()
local function Names(p)
    local out = {}
    for _, stop in ipairs(p.stops) do out[#out + 1] = stop.spot.node end
    return out
end
check("a route here", plan.needs == nil and plan.zone == "Ashenvale", plan.needs)
check("shipped spawns are stops, too-high ones left out", #plan.stops == 5, #plan.stops)
check("only chests: no herb, no lockbox, no pocket", (function()
    for _, stop in ipairs(plan.stops) do
        if stop.spot.kind ~= "chest" then return false end
        if stop.spot.node == "Shadethicket Raincaller" or stop.spot.node == "Ornate Bronze Lockbox" then
            return false
        end
    end
    return true
end)(), table.concat(Names(plan), ", "))
check("never the chest above your skill", (function()
    for _, name in ipairs(Names(plan)) do if name == "Mossy Footlocker" then return false end end
    return true
end)())
check("the loop line is time only", plan.loopWorth == nil
    and ns.GatherRouteUI.LoopText(plan):find("^One loop: about ") ~= nil, ns.GatherRouteUI.LoopText(plan))

-- A chest on the hide list stays off the route.
ns.DB:Hide("node", "Waterlogged Footlocker")
plan = Route:Plan()
check("a hidden chest stays off the route", (function()
    for _, name in ipairs(Names(plan)) do if name == "Waterlogged Footlocker" then return false end end
    return #plan.stops == 2
end)(), #plan.stops)
ns.DB:Unhide("node", "Waterlogged Footlocker")
plan = Route:Plan()
check("back on the route once shown again", #plan.stops == 5, #plan.stops)

-- Your own pin on a spawn wins and takes its Lockpicking.
local mine = Pin("chest", ASH, 0.201, 0.301, "Battered Footlocker")
Route.order = nil
Route:Changed()
plan = Route:Plan()
local ownStop, nearSpawns = nil, 0
for _, stop in ipairs(plan.stops) do
    if stop.spot == mine then ownStop = stop end
    if stop.spot.shipped and stop.spot.node == "Battered Footlocker"
        and math.abs(stop.spot.x - 0.2) < 0.001 and math.abs(stop.spot.y - 0.3) < 0.001 then
        nearSpawns = nearSpawns + 1
    end
end
check("your own pin is a stop", ownStop ~= nil)
check("the spawn it stands on goes", nearSpawns == 0)
check("still five stops", #plan.stops == 5, #plan.stops)
check("your pin takes the spawn's Lockpicking", Route.Need(mine) == 110, Route.Need(mine))

-- A chest you opened far from any spawn: what its tooltip said.
local far = Pin("chest", ASH, 0.8, 0.8, "Waterlogged Footlocker")
ns.db.lockSkill = ns.db.lockSkill or {}
check("a pin far from a spawn takes the name's number", Route.Need(far) == 70, Route.Need(far))

--------------------------------------------------------------------------------
-- Leveling Mode
--------------------------------------------------------------------------------

Route:SetLeveling("lockbox", true)
Route.order = nil
Route:Changed()
plan = Route:Plan()
check("Leveling Mode colors the stops", plan.leveling == true)
-- At 130: the 110s are orange (20 past), the 70s green (60 past).
plan = Route:Plan()
local tiers = {}
for _, stop in ipairs(plan.stops) do tiers[#tiers + 1] = stop.tier end
check("orange first, then green", tiers[1] == 1 and tiers[#tiers] == 3, table.concat(tiers, ","))
check("the colour is the chest's skill colour", Route.TierColor(plan.stops[1]) ~= nil)

-- 25 to 50 past a chest's number: yellow.
Rogue(102, 150)
plan = Route:Plan()
check("a chest 32 past your skill is yellow", plan.stops[1] and plan.stops[1].tier == 2,
    plan.stops[1] and plan.stops[1].tier)

-- Far past a chest's number: grey, last, "No skill here".
Rogue(200, 250)
plan = Route:Plan()
local last = plan.stops[#plan.stops]
check("grey chests go last", last.tier == 4)
check("and say No skill here", (Route.Status(last, clock)) == "No skill here")

-- At the most it can reach now (five a level), nothing gives skill.
Rogue(150, 150)
plan = Route:Plan()
local allGrey = true
for _, stop in ipairs(plan.stops) do if stop.tier ~= 4 then allGrey = false end end
check("at the skill's top, every chest is grey", allGrey and Box.AtCap())
-- A client that says no top: five a level.
level = 30
Rogue(150, nil)
check("five a level when the client says no top", Box.Cap() == 150 and Box.AtCap())
level = 31
Box.ForgetSkill()
check("one level more lifts it", Box.Cap() == 155 and not Box.AtCap())
Rogue(102, 150)

--------------------------------------------------------------------------------
-- Instances, opening a chest, the empty view
--------------------------------------------------------------------------------

-- Standing in a dungeon: its chests stay out.
ns.ZONE_DATA.instances["Blackfathom Deeps"] = ns.ZONE_DATA.instances["Blackfathom Deeps"] or "dungeon"
here = { BFD, 0.5, 0.5 }
Route.order = nil
Route:Changed()
plan = Route:Plan()
check("no stops inside an instance", plan.needs ~= nil and #plan.stops == 0)
check("the empty view names a better zone", plan.best and plan.best.zone == "Ashenvale")
local view = ns.GatherRouteUI
local title, counts = view.EmptyTitle()
check("its words", title == "No chests here that you can open yet." and counts == false, title)
here = { ASH, 0.10, 0.20 }

-- Opening a chest: it is known by name before any tooltip, gets a pin and
-- its stop reads "Opened".
Route.order = nil
Route:Changed()
plan = Route:Plan()
check("a shipped name is a chest before any tooltip", Box:IsChest("Waterlogged Footlocker"))
local target = plan.stops[1].spot
Route:Start()
clock = clock + 10
local realAdd = ns.Gathering.AddSpot
ns.Gathering.AddSpot = function(_, map, x, y, node, kind)
    return Pin(kind, map, x, y, node)
end
Box:ChestOpened(target.node, target.map, target.x + 0.002, target.y)
ns.Gathering.AddSpot = realAdd
spots[#spots].last = clock
-- Two looks, a second apart in game: the spawn's stop is done, then your
-- new pin that took its place.
Route:Look()
Route:Look()
plan = Route:Plan()
local opened = false
for _, stop in ipairs(plan.stops) do
    if stop.done and stop.picked then opened = (Route.Status(stop, clock)) == "Opened" end
end
check("the stop you opened reads Opened", opened)
Route:Stop()

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

check("the heading", view.HeadText(plan) == "Lockpicking Route: Ashenvale", view.HeadText(plan))
check("the skill line", Route.SkillLine() == "Lockpicking 102", Route.SkillLine())
check("no trainer line", Route.TrainText() == nil)
check("the Route Window's foot in Leveling Mode", (function()
    local text = Route.FootText({ leveling = true, nextStop = { n = 1 }, stops = { {}, {} } })
    return text == "Lockpicking 102 / 150. Stop 1 of 2."
end)(), Route.FootText({ leveling = true, nextStop = { n = 1 }, stops = { {}, {} } }))

-- The view draws: a row a stop, a chest icon, the empty words hidden.
do
    ns.UI:Show()
    ns.UI:ShowTab("grind")
    ns.GrindingUI:Render()
    local realIcon, asked = ns.MapMarkers.IconFor, 0
    ns.MapMarkers.IconFor = function(self, spot)
        if spot.kind == "chest" then asked = asked + 1 end
        return realIcon(self, spot)
    end
    view.key = nil
    view:Update()
    ns.MapMarkers.IconFor = realIcon
    local row = view.rows[1]
    check("rows draw", row and row:IsShown() and row.name:GetText() ~= nil)
    check("a chest row shows a chest, as its pin does", asked > 0 and row.icon:IsShown())
    check("the head reads", view.head:GetText() == "Lockpicking Route: Ashenvale", view.head:GetText())
    check("the skill reads", view.skills:GetText() == "Lockpicking 102")
end

check("new words in every language", (function()
    for _, file in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
        local handle = io.open(lfs_cwd .. "/Locale/" .. file .. ".lua")
        local text = handle:read("*a")
        handle:close()
        for _, key in ipairs({ "Lockpicking Route: %s", "Plan a loop through the footlockers and chests here.",
            "No chests here that you can open yet.", "Opened" }) do
            if not text:find('L["' .. key .. '"]', 1, true) then return false, file .. ": " .. key end
        end
    end
    return true
end)())

-- A German client names the spawns as its chests do.
do
    local realLocale = _G.GetLocale
    _G.GetLocale = function() return "deDE" end
    Box.shippedSpots, Box.shippedNeeds = nil, nil
    local named = false
    for _, spot in ipairs(Box.ShippedSpots()) do
        if spot.node == "Ramponierte Schließkiste" then named = true end
    end
    check("a German client gets German chest names", named and Box.ShippedNeed("Ramponierte Schließkiste") == 70)
    _G.GetLocale = realLocale
    Box.shippedSpots, Box.shippedNeeds = nil, nil
end

-- The Lockboxes list shows chests you haven't opened yet, while they give
-- you skill, with "--" for the level and for yours.
do
    local found, high = nil, false
    for _, camp in ipairs(Box:Camps(23, 27, 102)) do
        for _, row in ipairs(camp.rows) do
            if row.shipped and row.mob == "Waterlogged Footlocker" and row.zone == "Ashenvale" then found = row end
            if row.shipped and row.mob == "Mossy Footlocker" then high = true end
        end
    end
    check("an unopened footlocker is on the list", found and found.how == "chest" and found.need == 70
        and Box.LevelText(found) == "--" and Box.YoursText(found) == "--")
    check("one above your skill is not", not high)
    local spots = found and Box.ChestSpots(found.mob, found.zone) or {}
    check("its click points at where it spawns", #spots >= 1)
end

--------------------------------------------------------------------------------
-- The shipped list
--------------------------------------------------------------------------------

ns.FootlockerData = shipped
Box.shippedSpots, Box.shippedNeeds = nil, nil
check("the shipped list has chests", #shipped.chests > 10, #shipped.chests)
check("every spawn is on a zone map, never inside", (function()
    local inside = ns.ZONE_DATA.instances
    for _, entry in ipairs(shipped.chests) do
        local zone = ns.Spots.MAP_ZONES[entry[3]]
        if not zone or inside[zone] then return false, entry[1] end
        if type(entry[2]) ~= "number" or entry[2] < 1 or entry[2] > 300 then return false, entry[1] end
        for index = 1, #entry[4] do
            local value = entry[4][index]
            if value <= 0 or value >= 100 then return false, entry[1] end
        end
    end
    return true
end)())
check("no lockboxes in the shipped list", (function()
    for _, entry in ipairs(shipped.chests) do
        if entry[1]:find("Lockbox") or entry[1]:find("Junkbox") then return false, entry[1] end
    end
    return true
end)())

Route:SetRouteMode("lockbox", false)
ns.db.grindGives = nil
for _, name in ipairs(SET) do _G[name] = kept[name] end
Box.ForgetSkill()

suite.done()

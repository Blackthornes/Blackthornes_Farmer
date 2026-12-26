-- The look fixes from the review of 2026-12-21.
--
-- What matters: Search lists the spots worth going to first, and never a
-- spot with no known level ahead of one at your level; Grind to 60's arrow
-- stands on the heading the list follows, and a click on Per Kill sorts by
-- it; the pages on the Grind tab never move, and the mob types show only
-- where they work; the Farms tab has one bright button, room for its dates
-- in every language, and gives its spare rows to Recent Runs; and the run
-- graph stays inside its edge and isn't said twice.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("reviewlooks")

local function Login(opts)
    opts = opts or {}
    opts.ui = true
    local ns = env.Load(opts)
    _G.BlackthornesFarmerDB = {}
    ns.LoadSavedVariables()
    ns.db.oneWindow = false
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then pcall(module.OnEnable, module) end
    end
    return ns
end

local ns = Login()
local Search = ns.Search

--------------------------------------------------------------------------------
-- 1. Search
--------------------------------------------------------------------------------

local function S(zone, low, high, chance)
    return { zone = zone, minLevel = low, maxLevel = high, chance = chance }
end
local item = { name = "Test Cloth", sources = {
    S("Westfall", nil, nil, 90),
    S("Duskwood", 10, 12, 80),
    S("Duskwood", 25, 28, 20),
    S("Westfall", 26, 27, 10),
    S("Duskwood", 24, 29, 40),
    S("Badlands", 38, 40, 70),
    S("Badlands", 30, 31, nil),
    S("Westfall", 10, 11, 95),
} }
local level, zone = 27, "Westfall"
Search.Here = function() return level, zone end

local function Order(sources)
    local out = {}
    for _, source in ipairs(sources) do
        for index, own in ipairs(item.sources) do if own == source then out[#out + 1] = index end end
    end
    return table.concat(out, " ")
end
-- Your level (your own zone, then best drop), then nearest level, unknown last.
-- A low spot in your own zone waits behind nearer levels elsewhere.
suite.check("spots at your level first, unknown levels last",
    Order(Search:NearSources(item)) == "4 5 3 7 6 2 8 1", Order(Search:NearSources(item)))
suite.check("the stored order is left alone", item.sources[1].chance == 90)
level = nil
suite.check("without your level, lowest first and unknown last",
    Order(Search:NearSources(item)) == "8 2 5 3 4 7 6 1", Order(Search:NearSources(item)))
level = 27
item.keepOrder = true
suite.check("a list already in order stays in it", Order(Search:NearSources(item)) == "1 2 3 4 5 6 7 8")
item.keepOrder = nil

-- The game's own list: no unknown level ahead of a known one.
for _, name in ipairs({ "Silk Cloth", "Copper Ore" }) do
    local seen, ok = false, true
    for _, source in ipairs(Search:NearSources(ns.DB:GetItem(name))) do
        if not source.minLevel then seen = true elseif seen then ok = false end
    end
    suite.check(name .. ": unknown levels at the end", ok)
end

-- A goal's spot is one whose level is known.
do
    local GetItem = ns.DB.GetItem
    _G.UnitLevel = function() return 27 end
    ns.DB.GetItem = function(self, name)
        if name ~= "Test Ore" then return GetItem(self, name) end
        return { name = name, sources = { S("Westfall"), S("Duskwood", 20, 22), S("Badlands", 38, 40) } }
    end
    local spot = ns.Goals:BestSpot("Test Ore")
    suite.check("a goal goes to the spot nearest your level", spot and spot.minLevel == 20, spot and spot.zone)
    ns.DB.GetItem = function() return { name = "x", sources = { S("Westfall"), S("Badlands", 38, 40) } } end
    spot = ns.Goals:BestSpot("x")
    suite.check("a high one beats an unknown one", spot and spot.minLevel == 38, spot and spot.zone)
    ns.DB.GetItem = GetItem
end

--------------------------------------------------------------------------------
-- 2. Grind to 60
--------------------------------------------------------------------------------

local View = ns.LevelUpView
local rows = { { name = "Near", perKill = 5, yards = 10 }, { name = "Best", perKill = 50, yards = 900, measured = true },
    { name = "Some", perKill = 20, yards = 300, measured = true } }
suite.check("New Mobs First has an order of its own", View.SortFor("newmobs") == nil)
suite.check("which is not changed", View.Sorted(rows, nil, false, "newmobs")[1].name == "Near")
suite.check("a click on Per Kill puts the best on top",
    View.Sorted(rows, "perkill", false, "newmobs")[1].name == "Best", View.Sorted(rows, "perkill", false, "newmobs")[1].name)
suite.check("and sorting leaves no name behind in the game's own", rawget(_G, "style") == nil)
suite.check("and a second click the worst", View.Sorted(rows, "perkill", true, "newmobs")[1].name ~= "Best")
local key, ascending = View.UsualFor("newmobs", rows)
suite.check("the arrow is on Distance, nearest first, while mobs are unmeasured", key == "distance" and ascending == true)
key, ascending = View.UsualFor("newmobs", { rows[2], rows[3] })
suite.check("and on Per Kill, best first, when all are", key == "perkill" and ascending == false)
for _, style in ipairs(View.STYLES or { "zones" }) do
    local name = type(style) == "table" and style.key or style
    if name ~= "newmobs" then suite.check("no arrow for " .. tostring(name), View.UsualFor(name, rows) == nil) end
end
for _, width in ipairs({ 724, 900, 1100 }) do
    local columns = View.Columns(width, "newmobs")
    suite.check("Distance clears the scroll bar", columns.distance.x + columns.distance.w <= width - 14,
        columns.distance.x + columns.distance.w)
    suite.check("and the place clears Distance", columns.where.x + columns.where.w <= columns.distance.x)
end

--------------------------------------------------------------------------------
-- 3. The Grind tab's chips
--------------------------------------------------------------------------------

ns.UI:Show()
ns.UI:ShowTab("grind")
local G = ns.GrindingUI
local function Spots()
    local out = {}
    for _, chip in ipairs(G.givesChips) do
        if chip:IsShown() then out[#out + 1] = tostring(chip._point[4]) .. "," .. tostring(chip._point[5]) end
    end
    return table.concat(out, " ")
end
local first
for _, page in ipairs({ "cloth", "ore", "herbs", "fish", "cloth" }) do
    ns.HandleSlash("grind " .. page)
    first = first or Spots()
    suite.check(page .. ": the pages stay where they are", Spots() == first, Spots())
    local types = 0
    for _, chip in ipairs(G.typeChips) do if chip:IsShown() then types = types + 1 end end
    suite.check(page .. ": the mob types show only where they work",
        types == (page == "cloth" and #G.typeChips or 0), types)
end

--------------------------------------------------------------------------------
-- 4. The Farms tab
--------------------------------------------------------------------------------

local Farms = ns.SavedFarmsUI
local today, saved, runs = Farms.Heights(500, 2, 40, 4)
suite.check("saved farms take the rows they have", saved == 4, saved)
local _, manySaved, fewRuns = Farms.Heights(500, 2, 40, 60)
suite.check("the runs take the rest", runs > fewRuns and manySaved > 4, runs .. " " .. fewRuns)
suite.check("and never more than there are", select(3, Farms.Heights(500, 2, 3, 4)) == 3)
suite.check("few farms keep room for three", select(2, Farms.Heights(500, 0, 0, 0)) == 3)
suite.check("today shows", today == 2, today)

for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local game = Login({ locale = locale })
    local L, UI = game.L, game.SavedFarmsUI
    UI.Place(UI.COLUMNS.saved, 800)
    local width
    for _, column in ipairs(UI.COLUMNS.saved) do if column.key == "last" then width = column.w end end
    for _, text in ipairs({ L["Last week"], L["Over a year ago"], L.Format("%d months ago", 11), L.Format("%d weeks ago", 8) }) do
        local need = game.Theme.TextWidth("small", text)
        suite.check(locale .. ": room for " .. text, width and width >= need, tostring(width) .. " " .. need)
    end
end

--------------------------------------------------------------------------------
-- 5. The run graph
--------------------------------------------------------------------------------

ns = Login()
local Panel, Graph = ns.TrackerUI, ns.RunGraph
Panel:Build()
Panel.PerHour = function() return 100000 end
Graph.UsualIn = function() return 80000 end
Graph.points = { { s = 0, c = 0 }, { s = 600, c = 20000 }, { s = 1200, c = 36000 } }
for _, width in ipairs({ 260, 263, 266, 269, 341 }) do
    Graph.drawn = nil
    Graph:Draw(Panel, width)
    local edge, right = width - 28, 0
    local shown = 0
    for _, dash in ipairs(Graph.strip.dashes) do
        if dash:IsShown() then
            shown = shown + 1
            right = math.max(right, dash._point[4] + dash:GetWidth())
        end
    end
    suite.check("the dashes end inside the graph at " .. width, shown > 5 and right <= edge, right .. " " .. edge)
end

-- A long run's line goes all the way to the edge too.
Graph.points = {}
for i = 0, 90 do Graph.points[i + 1] = { s = i * 60, c = i * 1700 } end
Graph.drawn = nil
Graph:Draw(Panel, 302)
local reach = 0
for _, wash in ipairs(Graph.strip.wash) do
    if wash:IsShown() then reach = math.max(reach, wash._point[4] + wash:GetWidth()) end
end
suite.check("a long run's line reaches the edge", math.abs(reach - 274) < 1, reach)

-- The hourly number stands once, and the cheer for a good pace still comes.
local paced, from = 0, nil
ns.Moments.Pace = function(self) paced = paced + 1 self.paceFloat = true return 40 end
ns.TrackerFX.Level = function() return "full" end
ns.TrackerFX.FloatText = function(_, _, anchor) from = anchor end
Panel.frame:Show()
Panel:SetTab("farm")
Panel:DrawToolbar()
suite.check("the toolbar leaves the hourly number to the graph", Panel.toolbar.left:GetText() == "",
    Panel.toolbar.left:GetText())
suite.check("your pace is still watched", paced > 0)
suite.check("and its cheer comes off the graph", from == Graph.strip.big)
ns.db.runGraph = false
Panel:DrawToolbar()
suite.check("with the graph off the toolbar says it", Panel.toolbar.left:GetText():find("(up 40%)", 1, true) ~= nil,
    Panel.toolbar.left:GetText())

suite.done()

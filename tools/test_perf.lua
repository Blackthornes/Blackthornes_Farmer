-- The shortcuts that keep Farmer cheap give the same answers as the long way.
--
-- The database index by name finds what walking every item finds, and is
-- built again when a source is added; a vendor price still on its way is
-- asked for again; one loot window's sources are read once; the minimap
-- markers are left alone while nothing they show has changed; and a
-- player-only event is lifted to every unit when another handler wants them.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("perf")

local ns = env.Load({ ui = true })
local DB, Value = ns.DB, ns.Value

--------------------------------------------------------------------------------
-- The index by name
--------------------------------------------------------------------------------

local walked, indexed = 0, 0
local mismatch
for item in DB:Iterate() do
    for _, source in ipairs(item.sources) do
        if type(source.name) == "string" then
            walked = walked + 1
            local found = false
            for _, indexed in ipairs(DB:ByName()[source.name] or {}) do
                if indexed == source and env.ItemOf(DB, indexed) == item then found = true end
            end
            if not found then mismatch = mismatch or (item.name .. " / " .. source.name) end
        end
    end
end
for _, entries in pairs(DB:ByName()) do indexed = indexed + #entries end
suite.check("every named source is in the index", mismatch == nil, mismatch)
suite.check("and nothing else is", walked == indexed, walked .. " vs " .. indexed)
suite.check("the index is kept between calls", DB:ByName() == DB:ByName())

-- The items stand beside the rows in lists of the same shape, with no map
-- from every row to its item (5 MB on the shipped data).
local uneven
for name, entries in pairs(DB:ByName()) do
    for index, source in ipairs(entries) do
        if DB:ItemAt(name, index) ~= env.ItemOf(DB, source) then uneven = uneven or name end
    end
    if #entries ~= #DB.byNameItems[name] then uneven = uneven or name end
end
suite.check("each row's item is at its place", uneven == nil, uneven)
suite.check("no map of every row is kept", DB.sourceItem == nil)
suite.check("a place past the end has no item", DB:ItemAt("Nobody At All", 1) == nil)

-- A row left out of the index still knows its item.
local someItem = DB:GetItem("Linen Cloth")
DB:Hide("item", "Linen Cloth")
suite.check("a hidden item's row is in no list", env.ItemOf(DB, someItem.sources[1]) == someItem)
DB:Unhide("item", "Linen Cloth")

-- Items with no other names share one empty table, never written to.
local plain = DB:RegisterItem({ name = "Perf Test Plain" })
local other = DB:RegisterItem({ name = "Perf Test Other" })
suite.check("no other names: one table", plain.aliases == other.aliases and next(plain.aliases) == nil)
DB:RegisterItem({ name = "Perf Test Plain", aliases = { "perfy" } })
suite.check("a name given later is that item's own", plain.aliases[1] == "perfy" and next(other.aliases) == nil)
DB:RemoveItem(plain)
DB:RemoveItem(other)

DB:RegisterItem({ name = "Perf Test Fang", id = 990001, category = "Leather",
    sources = { { kind = "mob", name = "Perf Test Wolf", zone = "Elwynn Forest", minLevel = 5, chance = 40 } } })
local wolf = DB:ByName()["Perf Test Wolf"]
suite.check("a source added later is indexed", wolf and #wolf == 1 and env.ItemOf(DB, wolf[1]).name == "Perf Test Fang")

_G.C_Item = {
    GetItemInfo = function(id)
        if id == 990001 then return "Perf Test Fang", nil, 1, 1, 1, "", "", 1, "", "", 25 end
        return nil
    end,
}
local value, details = Value:FromDatabase("Perf Test Wolf")
suite.check("the database value reads the index", value == 10 and details.priced[1].name == "Perf Test Fang", value)
suite.check("a mob the database does not know has no value", Value:FromDatabase("Nobody At All") == nil)
suite.check("rankings find the mob through the index", ns.Rankings:Spot("Perf Test Wolf") ~= nil)

--------------------------------------------------------------------------------
-- Vendor prices kept only once known
--------------------------------------------------------------------------------

local sell = nil
_G.C_Item = {
    GetItemInfo = function(id)
        if id ~= 990002 or sell == nil then return nil end
        return "Perf Test Hide", nil, 1, 1, 1, "", "", 1, "", "", sell
    end,
    IsItemDataCachedByID = function() return sell ~= nil end,
}
local tooltipAsks = 0
_G.C_TooltipInfo = { GetItemByID = function() tooltipAsks = tooltipAsks + 1; return { lines = { { type = 0 } } } end }
suite.check("not loaded yet: no price", Value:VendorPrice(990002) == nil)
-- The tooltip is not asked again until the client says the item arrived: a
-- board that prices hundreds of items a draw asked for every unloaded one
-- on every kill.
Value:VendorPrice(990002)
suite.check("still waiting, the tooltip is not asked again", tooltipAsks == 1, tooltipAsks)
sell = 7
Value:ItemArrived(990002)  -- what GET_ITEM_INFO_RECEIVED calls
suite.check("loaded later: the price is read", Value:VendorPrice(990002) == 7, Value:VendorPrice(990002))
suite.check("and the tooltip was asked once more", tooltipAsks == 2, tooltipAsks)
sell = 9
suite.check("and kept for the session", Value:VendorPrice(990002) == 7)
_G.C_TooltipInfo = nil

--------------------------------------------------------------------------------
-- One loot window's sources read once
--------------------------------------------------------------------------------

local asked = 0
_G.GetNumLootItems = function() return 3 end
_G.GetLootSourceInfo = function(slot)
    asked = asked + 1
    return "Creature-0-0-0-0-100-0000000001", 1
end
ns.Harvest:LootSources()
ns.Harvest:LootSources()
suite.check("outside a loot read every call asks", asked == 6, asked)
asked = 0
ns.Harvest.lootReading = {}
local first = ns.Harvest:LootSources()
local second = ns.Harvest:LootSources()
ns.Harvest.lootReading = nil
suite.check("inside one it asks once", asked == 3 and first == second, asked)
suite.check("and reads the corpse", #first == 1)

--------------------------------------------------------------------------------
-- Player-only events
--------------------------------------------------------------------------------

local unitAsked, allAsked = 0, 0
local frame = ns.eventFrame
local plainRegister, unitRegister = frame.RegisterEvent, frame.RegisterUnitEvent
frame.RegisterUnitEvent = function(_, _, unit) if unit == "player" then unitAsked = unitAsked + 1 end end
frame.RegisterEvent = function() allAsked = allAsked + 1 end
local owner = {}
ns.RegisterPlayerEvent(owner, "UNIT_PERF_TEST", function() end)
suite.check("a player-only event asks for the player", unitAsked == 1 and allAsked == 1, unitAsked .. "/" .. allAsked)
ns.RegisterPlayerEvent(owner, "UNIT_PERF_TEST", function() end)
suite.check("a second player-only handler changes nothing", unitAsked == 1 and allAsked == 1)
ns.RegisterEvent(owner, "UNIT_PERF_TEST", function() end)
suite.check("a handler for every unit lifts the filter", allAsked == 2, allAsked)
ns.UnregisterEvent(owner, "UNIT_PERF_TEST")
frame.RegisterEvent, frame.RegisterUnitEvent = plainRegister, unitRegister

--------------------------------------------------------------------------------
-- One redraw works the session's value out once
--------------------------------------------------------------------------------

do
    local Value, TrackerUI = ns.Value, ns.TrackerUI
    ns.db.trackerHidden = false
    ns.Tracker:Record("Perf Test Boar", "Creature-0-0-0-0-1-1", { "Perf Test Tusk" },
        { ["Perf Test Tusk"] = 1 }, 25)

    local worked = 0
    local now = Value.SessionNow
    Value.SessionNow = function(...) worked = worked + 1; return now(...) end

    worked = 0
    TrackerUI:Refresh(true)
    suite.check("a redraw works the session's value out once", worked == 1, worked)
    suite.check("and lets go of it after", Value.pass == nil)

    worked = 0
    local a = Value:Session()
    ns.Tracker.sessionCopper = (ns.Tracker.sessionCopper or 0) + 100
    local b = Value:Session()
    suite.check("outside a redraw every ask is fresh", worked == 2 and b == a + 100, worked)

    -- A redraw that fails still lets go.
    local render = TrackerUI.Render
    TrackerUI.Render = function() error("perf test") end
    local ok = pcall(TrackerUI.Refresh, TrackerUI, true)
    TrackerUI.Render = render
    suite.check("a failed redraw lets go too", not ok and Value.pass == nil)

    suite.check("a pass inside a pass is the outer one's",
        Value:BeginPass() == true and Value:BeginPass() == false)
    Value:EndPass()
    Value.SessionNow = now
end

--------------------------------------------------------------------------------
-- A kill works out only that mob's line again
--
-- With 60 kinds of mob this session, every kill built all 60 summaries
-- again, though one mob changed: the biggest hitch left at kill time.
--------------------------------------------------------------------------------

do
    local Tracker = ns.Tracker
    for index = 1, 60 do
        Tracker:Record("Perf Mob " .. index, "Creature-0-0-0-0-" .. index .. "-1", { "Perf Hide " .. index },
            { ["Perf Hide " .. index] = 1 }, 5)
    end
    local built = 0
    local summary = Tracker.Summary
    Tracker.Summary = function(...) built = built + 1; return summary(...) end

    Tracker:SessionMobs()
    built = 0
    local before = Tracker:SessionMobs()
    suite.check("nothing new, nothing worked out again", built == 0, built)

    local function Line(mobs, name)
        for _, line in ipairs(mobs) do if line.mob == name then return line end end
    end
    local untouched = Line(before, "Perf Mob 2")

    built = 0
    Tracker:Record("Perf Mob 7", "Creature-0-0-0-0-7-2", { "Perf Hide 7", "Perf Tooth" },
        { ["Perf Hide 7"] = 1, ["Perf Tooth"] = 1 }, 5)
    local after = Tracker:SessionMobs()
    suite.check("a kill works out one line again", built == 1, built)
    local seven = Line(after, "Perf Mob 7")
    suite.check("and that line is new", seven.kills == 2 and #seven.items == 2 and seven.session == 2,
        seven.kills .. "/" .. #seven.items)
    suite.check("the rest are the same lines", Line(after, "Perf Mob 2") == untouched)
    suite.check("the newest kill is still on top", after[1].mob == "Perf Mob 7", after[1].mob)

    -- Loot from a corpse already counted: no new kill, a new drop.
    built = 0
    Tracker:Record("Perf Mob 7", "Creature-0-0-0-0-7-2", { "Perf Claw" }, { ["Perf Claw"] = 1 }, 0)
    seven = Line(Tracker:SessionMobs(), "Perf Mob 7")
    suite.check("a late drop is seen too", built == 1 and #seven.items == 3, built)

    -- Hiding an item changes every line that could hold it.
    built = 0
    DB:Hide("item", "Perf Tooth")
    seven = Line(Tracker:SessionMobs(), "Perf Mob 7")
    suite.check("a hide works every line out again", built >= 60, built)
    suite.check("and the hidden item is gone", #seven.items == 2, #seven.items)
    DB:Unhide("item", "Perf Tooth")

    -- An item's ID learned later (it decides what a suffix counts as).
    Tracker:SessionMobs()
    built = 0
    Tracker.looksVersion = (Tracker.looksVersion or 0) + 1
    Tracker:SessionMobs()
    suite.check("a look learned works every line out again", built >= 60, built)

    -- A new session starts clean.
    Tracker:Reset()
    suite.check("a reset leaves no lines", #Tracker:SessionMobs() == 0)
    Tracker.Summary = summary
end

suite.done()

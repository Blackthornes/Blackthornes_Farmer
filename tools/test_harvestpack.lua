-- The packed drop list (Data/Data_Harvested.lua, tools/harvest_pack.py).
--
-- What matters: packed rows land on an item just as whole ones do, also
-- where Classic, the guild or an earlier file already has the spot; a row
-- holds only its own drop chance and reads the rest from its spot; a bad
-- rate or bad coordinates are dropped; and a tool that knows only
-- RegisterItem gets whole rows out of the shipped file.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("harvestpack")
local check = suite.check

local SPOTS = {
    { name = "Pack Wolf", zone = "Elwynn Forest", location = "North Tide", coords = { 40, 30 },
        minLevel = 5, maxLevel = 6, provenance = "forever" },
    { name = "Pack Wolf", zone = "Westfall", provenance = "forever" },
    { name = "pack bear", zone = "Westfall", location = "Hill", coords = { 10, 20 }, provenance = "forever" },
    { name = "Pack Boar", zone = "Duskwood", coords = { 140, 20 }, minLevel = 20, provenance = "forever" },
}
local ROWS = "1:4 2 3:12.5 4:33 1:4 2:250"

--- The rows an item may have before the harvest loads.
local function Before(DB)
    DB:RegisterItem({ name = "Pack Pelt", category = "Leather", sources = {
        { name = "Pack Wolf", zone = "Elwynn Forest", location = "north tide", minLevel = 7, chance = 9 },
        { name = "Pack Owl", zone = "Westfall", minLevel = 9 },
        { name = "Pack Bear", zone = "Westfall", minLevel = 11, searchOnly = true },
        { name = "Pack Bear", zone = "Westfall", location = "Dale", minLevel = 12, searchOnly = true },
        { name = "Pack Wolf", zone = "Westfall", minLevel = 8, provenance = "guild" },
        { name = "Pack Boar", zone = "Duskwood", minLevel = 21, provenance = "forever" },
    } })
end

local FIELDS = { "name", "zone", "location", "kind", "minLevel", "maxLevel", "chance", "provenance", "searchOnly" }
local function Dump(item)
    local out = { tostring(item.id), item.category }
    for _, row in ipairs(item.sources) do
        local said = {}
        for _, field in ipairs(FIELDS) do said[#said + 1] = tostring(row[field]) end
        said[#said + 1] = row.coords and row.coords[1] .. "," .. row.coords[2] or "-"
        out[#out + 1] = table.concat(said, "|")
    end
    return table.concat(out, "\n")
end

local function Copy(spot)
    local row = {}
    for key, value in pairs(spot) do row[key] = value end
    return row
end

--- The same rows given whole, one at a time.
local function Whole(name)
    local ns = env.Load()
    Before(ns.DB)
    local item = ns.DB:RegisterItem({ name = name, id = 98700 })
    for spot, chance in ROWS:gmatch("(%d+):?(%S*)") do
        local row = Copy(SPOTS[tonumber(spot)])
        row.chance = tonumber(chance)
        ns.DB:AddSource(item, row)
    end
    return Dump(item)
end

local function Packed(name)
    local ns = env.Load()
    Before(ns.DB)
    local spots = {}
    for index, spot in ipairs(SPOTS) do spots[index] = Copy(spot) end
    ns.DB:HarvestSpots(spots)
    local item = ns.DB:HarvestItem(name, 98700, ROWS)
    ns.DB:HarvestDone()
    return Dump(item), item, ns
end

for _, name in ipairs({ "Pack Pelt", "Pack New Thing" }) do
    local whole, packed = Whole(name), Packed(name)
    check(name .. ": packed rows land as whole ones do", packed == whole, "\n" .. packed .. "\nwhole\n" .. whole)
end

local _, item, ns = Packed("Pack New Thing")
local first, last = item.sources[1], item.sources[6]
local held = 0
for key in pairs(first) do held = held + 1 check("a row holds only its chance", key == "chance", key) end
check("and reads the rest from its spot", held == 1 and first.name == "Pack Wolf" and first.coords[1] == 40)
check("a bad rate is dropped", last.name == "Pack Wolf" and last.chance == nil)
check("bad coordinates are dropped", item.sources[4].coords == nil and item.sources[4].maxLevel == 20)
check("rows of one spot say so", ns.DB.SpotOf(first) == ns.DB.SpotOf(item.sources[5])
    and ns.DB.SpotOf(first) ~= ns.DB.SpotOf(item.sources[2]))
check("the mob's name finds them", #(ns.DB:ByName()["Pack Wolf"] or {}) >= 4)

-- The index by name laid out before the rows came is laid out again.
ns.DB:ByName()
ns.DB:HarvestSpots({ Copy(SPOTS[3]) })
ns.DB:HarvestItem("Pack Late Thing", 98701, "1:5")
check("rows that come later are found too", ns.DB:ByName()["pack bear"] ~= nil)

-- Items with the same chance at a spot share one row; the index still says
-- whose each is, and taking it off one item leaves the other's.
do
    local DB = env.Load().DB
    DB:HarvestSpots({ Copy(SPOTS[1]) })
    DB:HarvestItem("Pack Tooth", 98711, "1:25")
    DB:HarvestItem("Pack Claw", 98712, "1:25")
    DB:HarvestItem("Pack Hide", 98713, "1:30")
    local tooth, claw, hide = DB:GetItem("Pack Tooth"), DB:GetItem("Pack Claw"), DB:GetItem("Pack Hide")
    check("the same chance at a spot is one row", tooth.sources[1] == claw.sources[1])
    check("another chance is a row of its own", hide.sources[1] ~= tooth.sources[1] and hide.sources[1].chance == 30)
    local function Owners()
        local names = {}
        for index in ipairs(DB:ByName()["Pack Wolf"] or {}) do names[index] = DB:ItemAt("Pack Wolf", index).name end
        return table.concat(names, ",")
    end
    check("the index tells whose each is", Owners() == "Pack Tooth,Pack Claw,Pack Hide", Owners())
    DB:RemoveSource(tooth, tooth.sources[1])
    check("taking it off one leaves the other's", Owners() == "Pack Claw,Pack Hide" and #claw.sources == 1, Owners())
    check("a plain item has a category and aliases", claw.category == "Misc" and #claw.aliases == 0)
    DB:RegisterItem({ name = "Pack Claw", aliases = { "talon" } })
    check("an alias goes on its own item only", claw.aliases[1] == "talon" and #hide.aliases == 0)

    -- The items by ID follow items added, without laying them out again.
    local byID = DB:ByID()
    local late = DB:RegisterItem({ name = "Pack Late ID", id = 98714 })
    check("an item added later is found by ID", DB:ByID()[98714] == late and DB:ByID() == byID)
    DB:RegisterItem({ name = "Pack Twin ID", id = 98714 })
    check("the first with an ID keeps it", DB:ByID()[98714] == late)
end

--------------------------------------------------------------------------------
-- The shipped file, in the game and in a tool
--------------------------------------------------------------------------------

if env.HasHarvested() then
    local shipped = env.Load({ harvested = true }).DB
    local game, shared = 0, 0
    for _, key in ipairs(shipped.order) do
        for _, row in ipairs(shipped.items[key].sources) do
            if shipped.SpotOf(row) ~= row then
                shared = shared + 1
                if type(row.name) == "string" and type(row.zone) == "string" and row.provenance == "forever" then
                    game = game + 1
                end
            end
        end
    end
    check("the shipped rows share their spots", shared > 0, shared)
    check("and every one has a name and a zone", game == shared, shared - game)

    local rows, whole = 0, 0
    local plain = { RegisterItem = function(_, def)
        for _, row in ipairs(def.sources) do
            rows = rows + 1
            if rawget(row, "name") and rawget(row, "zone") and rawget(row, "provenance") then whole = whole + 1 end
        end
    end }
    assert(loadfile(lfs_cwd .. "/Data/Data_Harvested.lua"))("Blackthornes_Farmer", { DB = plain })
    check("a tool with only RegisterItem gets whole rows", rows >= shared and whole == rows, rows .. " " .. whole)
end

suite.done()

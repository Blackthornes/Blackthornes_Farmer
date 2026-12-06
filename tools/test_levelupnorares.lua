-- Grind to 60 never sends you after rares or named mobs (the owner,
-- 2026-12-06: "grind to 60 should ignore rares").
--
-- A rare was only left out once someone had looked at it with the Zone
-- Board on, so Grind to 60 (on by default, the Zone Board off) led to rares
-- and named mobs from the shipped data.
--
-- What must hold:
--   1. A shipped rare never seen in game is left out of the rows and the
--      Kill Now lead.
--   2. Named mobs ("Grek the Mauler", "Captain Grek") are left out; a camp
--      like "Druid of the Fang" stays.
--   3. A rare seen in game leaves with the Zone Board off.
--   4. The Go To list skips a zone whose only mobs in the band are rares
--      or named.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupnorares")
local check = suite.check

local ns = env.Load({ ui = true })
local LevelUp, Board = ns.LevelUp, ns.ZoneBoard

local ZONE = "Testwood Vale"
env.world.zone = ZONE
_G.UnitLevel = function() return 20 end

local function Mob(item, id, name, zone, location, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = zone, location = location, minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end
Mob("Nr Pelt", 99401, "Nr Wolf", ZONE, "North Tide", 19, 20, { 40, 30 })
Mob("Nr Tooth", 99402, "Nr Snaggle", ZONE, "Fenris Isle", 20, 20, { 60, 70 })
Mob("Nr Belt", 99403, "Grek the Mauler", ZONE, "Fenris Isle", 20, 20, { 61, 71 })
Mob("Nr Hat", 99404, "Captain Nrgrek", ZONE, "North Tide", 20, 20, { 41, 31 })
Mob("Nr Leaf", 99405, "Druid of the Nr", ZONE, "North Tide", 20, 21, { 42, 32 })
Mob("Nr Fang", 99406, "Nr Prowler", ZONE, "North Tide", 20, 20, { 43, 33 })
-- Another zone with only a rare and a named mob in the band.
Mob("Nr Scale", 99407, "Nr Old Scaly", "Rarewood", "Hollow", 20, 20, { 50, 50 })
Mob("Nr Crown", 99408, "King Nrgor", "Rarewood", "Hollow", 20, 20, { 52, 52 })

ns.RareData = { rares = { { 99990, "Nr Snaggle", 20, 20, {}, {} }, { 99991, "Nr Old Scaly", 20, 20, {}, {} } } }
LevelUp.rares = nil
ns.db.zoneBoard = nil

local YARDS = { ["Nr Snaggle"] = 10, ["Grek the Mauler"] = 20, ["Captain Nrgrek"] = 30,
    ["Nr Wolf"] = 300, ["Druid of the Nr"] = 400, ["Nr Prowler"] = 50 }
LevelUp.Measure = function(row) return YARDS[row.name], 0 end

local function Names(rows)
    local out = {}
    for _, row in ipairs(rows or {}) do out[#out + 1] = row.name end
    return "," .. table.concat(out, ",") .. ","
end

Board:List(ZONE, true)
local view = LevelUp:View(true)
local names = Names(view.rows)
check("a shipped rare never seen is left out", not names:find(",Nr Snaggle,", 1, true), names)
check("named mobs are left out", not names:find("Grek the Mauler", 1, true)
    and not names:find("Captain Nrgrek", 1, true), names)
check("a camp of druids stays", names:find(",Druid of the Nr,", 1, true) ~= nil, names)
check("the lead is a mob to grind, not the nearer rare", view.lead and view.lead.name == "Nr Prowler",
    view.lead and view.lead.name)

-- 3. A rare seen in game, Zone Board off.
_G.UnitClassification = function() return "rare" end
LevelUp:Learn("target", "Nr Prowler")
_G.UnitClassification = nil
view = LevelUp:View(true)
check("a rare seen in game leaves", not Names(view.rows):find(",Nr Prowler,", 1, true), Names(view.rows))

-- 4. The Go To list.
local away = LevelUp:Away("Elsewhere", 17, 22, nil, true) or {}
local zones = {}
for _, row in ipairs(away) do zones[#zones + 1] = row.zone end
zones = "," .. table.concat(zones, ",") .. ","
check("Go To skips a zone of rares and named mobs", not zones:find(",Rarewood,", 1, true), zones)
check("and still lists a zone with mobs to grind", zones:find("," .. ZONE .. ",", 1, true) ~= nil, zones)

suite.done()

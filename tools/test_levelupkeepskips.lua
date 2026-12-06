-- Grind to 60 remembers what you skip (the owner, 2026-12-06: "If a mob is
-- skipped in Grind to 60 that needs to be remembered between reloads or
-- logouts"). Before this, Skip lasted only the session.
--
-- What must hold:
--   1. A skipped mob stays skipped after a /reload.
--   2. A skipped zone on the Go To list stays skipped too.
--   3. Skips are per character: another character still sees the mob.
--   4. A GUID the client won't read writes nothing to the save.
--   5. Saved under the new key levelUpSkips, never an old Grind to 60 key.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupkeepskips")
local check = suite.check

local ZONE = "Ks Vale"
local LEVEL = 20

local function Mob(ns, item, id, name, zone, location, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = zone, location = location, minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end

--- One session: the addon loaded with `saved` as the account save, logged
--- in as `name`.
local function Login(saved, name)
    local ns = env.Load({ ui = true })
    _G.UnitName = function(unit)
        if unit ~= "target" then return name end
        return env.world.target and env.world.target.name or nil
    end
    _G.UnitLevel = function(unit)
        if unit == "target" then return env.world.target and env.world.target.level or 0 end
        return LEVEL
    end
    _G.BlackthornesFarmerDB = saved
    ns.LoadSavedVariables()
    env.world.zone = ZONE
    Mob(ns, "Ks Pelt", 99501, "Ks Wolf", ZONE, "North", 19, 20, { 40, 30 })
    Mob(ns, "Ks Silk", 99502, "Ks Spider", ZONE, "South", 20, 21, { 60, 70 })
    local YARDS = { ["Ks Wolf"] = 100, ["Ks Spider"] = 200 }
    ns.LevelUp.Measure = function(row) return YARDS[row.name], YARDS[row.name] and 0 or nil end
    ns.ZoneBoard:List(ZONE, true)
    return ns
end

local function Names(rows)
    local out = {}
    for _, row in ipairs(rows or {}) do out[#out + 1] = row.name end
    return table.concat(out, ",")
end

-- 1. A skipped mob stays skipped after a reload ------------------------------
local save = {}
local ns = Login(save, "Kstester")
local view = ns.LevelUp:View(true)
check("both mobs show at first", Names(view.rows):find("Ks Wolf", 1, true)
    and Names(view.rows):find("Ks Spider", 1, true), Names(view.rows))
ns.LevelUp:Skip("Ks Wolf", ZONE)
check("Skip takes it off", not Names(ns.LevelUp:View(true).rows):find("Ks Wolf", 1, true))

save = _G.BlackthornesFarmerDB
ns = Login(save, "Kstester")
view = ns.LevelUp:View(true)
check("after a reload the skipped mob is still off", not Names(view.rows):find("Ks Wolf", 1, true), Names(view.rows))
check("and the other mob still shows", Names(view.rows):find("Ks Spider", 1, true), Names(view.rows))

-- 5. The key ----------------------------------------------------------------
local me = "Player-1-Kstester"
check("saved under levelUpSkips by GUID", type(save.levelUpSkips) == "table"
    and save.levelUpSkips[me] and save.levelUpSkips[me].mobs[ZONE]["Ks Wolf"] == true)
for key in pairs(save) do
    check("no old Grind to 60 key: " .. key, not key:find("^grindTo60") and not key:find("^grindPlan")
        and key ~= "grindElites")
end

-- 2. A skipped zone stays skipped -------------------------------------------
ns.LevelUp.kept = { state = "away", zone = "Somewhere Else" }
ns.LevelUp:Skip("Ks Hawk", "Ks Far Hills")
check("a zone skip is saved", save.levelUpSkips[me].zones["Ks Far Hills"] == true)
ns = Login(save, "Kstester")
check("and is still skipped after a reload", ns.LevelUp.ZoneSkipped("Ks Far Hills") == true)
check("a zone never skipped is not", ns.LevelUp.ZoneSkipped(ZONE) == false)

-- 3. Per character ------------------------------------------------------------
ns = Login(save, "Ksalt")
view = ns.LevelUp:View(true)
check("another character still sees the mob", Names(view.rows):find("Ks Wolf", 1, true), Names(view.rows))
check("and reading wrote nothing for it", save.levelUpSkips["Player-1-Ksalt"] == nil)
check("nor the zone skip", ns.LevelUp.ZoneSkipped("Ks Far Hills") == false)

-- 4. No GUID: write nothing ---------------------------------------------------
ns = Login(save, "Ksnoguid")
local realGUID = _G.UnitGUID
_G.UnitGUID = function(unit) if unit == "player" then return nil end return realGUID(unit) end
ns.Goals.me = nil
local before = 0
for _ in pairs(save.levelUpSkips) do before = before + 1 end
ns.LevelUp:Skip("Ks Spider", ZONE)
local after = 0
for _ in pairs(save.levelUpSkips) do after = after + 1 end
check("without a GUID nothing is saved", after == before)
check("but the skip holds for the session", not Names(ns.LevelUp:View(true).rows):find("Ks Spider", 1, true))
check("and the first character's skips are untouched", save.levelUpSkips[me].mobs[ZONE]["Ks Spider"] == nil)
_G.UnitGUID = realGUID

suite.done()

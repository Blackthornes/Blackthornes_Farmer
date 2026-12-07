-- All Zones on Grind to 60 (the owner, 2026-12-07: "There needs to be an
-- option to include All Zones, not just your current in the list").
--
-- What must hold:
--   1. Off by default: the list holds the zone you stand in only.
--   2. On: every other zone's mobs in your band join the rows, left out
--      the same way (rares, critters, dungeon mobs, elites, out of band).
--   3. They follow the Grind Style: New Mobs First nearest first, another
--      continent last; Gold Per Hour best first whatever the zone.
--   4. WHERE shows the zone for a mob from another zone, the place for
--      one here.
--   5. Skip on a mob from another zone takes it off.
--   6. The tick measures rows here every second and other zones' rows a
--      slice at a time, so a long list costs the same each second.
--   7. The "All Zones:" switch on the tab's top row and the mini panel's
--      top bar menu set the same choice; the key is a new name, cleared
--      by Set Default.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupallzones")
local check = suite.check

local ns = env.Load({ ui = true })
local L = ns.L
local LevelUp, Board = ns.LevelUp, ns.ZoneBoard

local TOWN = "Az Home Vale"
env.world.zone = TOWN
local LEVEL = 30
_G.UnitLevel = function(unit)
    if unit == "target" then return env.world.target and env.world.target.level or 0 end
    return LEVEL
end

local function Mob(item, id, name, zone, location, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = zone, location = location, minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end
-- Here: two mobs that fit.
Mob("Az Fang", 99501, "Az Vale Wolf", TOWN, "Wolf Run", 29, 30, { 40, 40 })
Mob("Az Hide", 99502, "Az Vale Boar", TOWN, "Boar Field", 30, 31, { 60, 60 })
-- Near Hills: one fits, one too high.
Mob("Az Talon", 99503, "Az Hill Hawk", "Az Near Hills", "Hawk Rock", 31, 32, { 60, 30 })
Mob("Az Club", 99504, "Az Hill Giant", "Az Near Hills", "Giant Steps", 40, 41, { 70, 70 })
-- Other Isle: fits, but the arrow can't measure it (another continent).
Mob("Az Shell", 99505, "Az Isle Crab", "Az Other Isle", "Shore", 30, 30, { 20, 20 })
-- Left out: a rare, a critter, a dungeon mob and an elite seen in game.
Mob("Az Rare Hide", 99506, "Az Old Grimmaw", "Az Rare Glen", "Den", 30, 30, { 50, 50 })
Mob("Az Fur", 99507, "Az Rabbit", "Az Bunny Fields", "Meadow", 30, 30, { 50, 50 })
Mob("Az Rag", 99508, "Az Ghoul", "Shadowfang Keep", "Shadowfang Keep", 30, 30, { 50, 50 })
Mob("Az Plate", 99509, "Az Elite Brute", "Az Brute Camp", "Camp", 30, 30, { 50, 50 })
ns.db.creatureTypes = { ["Az Rabbit"] = "Critter" }
ns.db.zoneBoardLeftOut = { ["Az Old Grimmaw"] = "rare" }
ns.db.levelUpLeftOut = { ["Az Elite Brute"] = "elite" }

local YARDS = { ["Az Vale Wolf"] = 300, ["Az Vale Boar"] = 500, ["Az Hill Hawk"] = 1200 }
local measured = {}
LevelUp.Measure = function(row)
    measured[row.name] = (measured[row.name] or 0) + 1
    return YARDS[row.name], YARDS[row.name] and 0 or nil
end

-- Only this test's mobs: the shipped data adds real ones.
local function Names(rows)
    local out = {}
    for _, row in ipairs(rows or {}) do
        if row.name:find("^Az ") then out[#out + 1] = row.name end
    end
    return table.concat(out, ",")
end
local function Find(rows, name)
    for _, row in ipairs(rows or {}) do
        if row.name == name then return row end
    end
end

LevelUp:SetOn(true)
Board:List(TOWN, true)

-- 1. Off by default ------------------------------------------------------------
check("All Zones is off by default", LevelUp.AllZones() == false and ns.db.levelUpAllZones == nil)
local view = LevelUp:View(true)
check("off: the zone you stand in only", Names(view.rows) == "Az Vale Wolf,Az Vale Boar", Names(view.rows))

-- 2 and 3. On: every zone, nearest first -----------------------------------------
LevelUp:SetAllZones(true)
check("the choice is saved under a new key", ns.db.levelUpAllZones == true)
check("the key is a new name", not ("levelUpAllZones"):find("^grind"))
view = LevelUp:View(true)
check("on: other zones' mobs join, nearest first, another continent last",
    Names(view.rows) == "Az Vale Wolf,Az Vale Boar,Az Hill Hawk,Az Isle Crab", Names(view.rows))
check("too high, rares, critters, dungeon mobs and elites stay out",
    not Find(view.rows, "Az Hill Giant") and not Find(view.rows, "Az Old Grimmaw")
    and not Find(view.rows, "Az Rabbit") and not Find(view.rows, "Az Ghoul") and not Find(view.rows, "Az Elite Brute"))
local hawk = Find(view.rows, "Az Hill Hawk")
check("a row from another zone keeps its zone", hawk.zone == "Az Near Hills" and hawk.other == true)
check("and its yards", hawk.yards == 1200)
check("the lead is still the first row here", view.mode == "kill" and view.lead.name == "Az Vale Wolf")

-- Gold Per Hour: best first, whatever the zone.
local VALUE = { ["Az Vale Wolf"] = 100, ["Az Vale Boar"] = 200, ["Az Hill Hawk"] = 900, ["Az Isle Crab"] = 50 }
local scoreWas = LevelUp.Score
LevelUp.Score = function(_, row) row.value, row.priced = VALUE[row.name], VALUE[row.name] ~= nil end
LevelUp:SetStyle("gold")
view = LevelUp:View(true)
check("Gold Per Hour ranks across zones", Names(view.rows) == "Az Hill Hawk,Az Vale Boar,Az Vale Wolf,Az Isle Crab",
    Names(view.rows))
check("and leads with the best, even in another zone", view.lead.name == "Az Hill Hawk")
LevelUp:SetStyle("newmobs")
LevelUp.Score = scoreWas
view = LevelUp:View(true)

-- 4. WHERE
local View = ns.LevelUpView
check("WHERE shows the place for a mob here", View.WhereText(Find(view.rows, "Az Vale Wolf")) == "Wolf Run")
check("and the zone for a mob from another zone",
    View.WhereText(Find(view.rows, "Az Hill Hawk")) == ns.Spots.Show("Az Near Hills"))

-- 5. Skip a mob from another zone
LevelUp:Skip("Az Hill Hawk", "Az Near Hills")
view = LevelUp:View(true)
check("Skip takes a mob from another zone off", not Find(view.rows, "Az Hill Hawk"), Names(view.rows))
ns.db.levelUpSkips = nil; LevelUp.session = { mobs = {}, zones = {} }
LevelUp.kept = nil
view = LevelUp:View(true)

-- 6. The tick: rows here every time, other zones a slice at a time
local others = 0
for _, row in ipairs(view.rows) do
    if row.other then others = others + 1 end
end
local sliceWas = LevelUp.FAR_SLICE
LevelUp.FAR_SLICE = 1
measured = {}
LevelUp:Tick()
LevelUp:Tick()
check("the tick measures each row here every second",
    measured["Az Vale Wolf"] == 2 and measured["Az Vale Boar"] == 2)
local far = 0
for name, count in pairs(measured) do
    if not (name == "Az Vale Wolf" or name == "Az Vale Boar") then far = far + count end
end
check("and other zones' rows a slice at a time", far == 2 and others > 2, far .. " of " .. others)
LevelUp.FAR_SLICE = sliceWas

-- 7. The switch, the mini panel menu and Set Default ---------------------------------
LevelUp:SetAllZones(false)
check("off clears the key", ns.db.levelUpAllZones == nil)
local Grinding = ns.GrindingUI
ns.UI:ShowTab("grind")
ns.Grinding:SetGives("levelup")
local ok, err = pcall(function() Grinding:Render(true) end)
check("the Grind tab draws", ok, err)
local switch = Grinding.allZonesSwitch
check("the top row has the All Zones switch", switch and switch:IsShown() and switch.label:GetText() == L["All Zones:"])
check("it shows off", switch:GetChecked() == false)
switch:Click()
check("a click turns All Zones on", LevelUp.AllZones() == true)
ok, err = pcall(function() View:Draw() end)
check("the view draws every zone", ok and Find(View.list.data or {}, "Az Hill Hawk") ~= nil
    or ok and Find(LevelUp.kept.rows, "Az Hill Hawk") ~= nil, err)
ok, err = pcall(function() View:Look() end)
check("the once a second look runs", ok, err)

local opened
local openWas = ns.HideMenu.Open
ns.HideMenu.Open = function(_, items) opened = items return true end
LevelUp:HeadMenu()
check("the mini panel's top bar menu has All Zones, on", opened and opened[2].text == L["All Zones:"]
    and opened[2].back == L["On"])
opened[2].run()
check("and turns it off", LevelUp.AllZones() == false)
check("the tab's switch follows", switch:GetChecked() == false)
LevelUp:HeadMenu()
check("then the menu says off", opened[2].back == L["Off"])
ns.HideMenu.Open = openWas

LevelUp:SetAllZones(true)
local listed = false
for _, key in ipairs(ns.SettingsUI.SETTING_KEYS) do
    if key == "levelUpAllZones" then listed = true end
end
check("Set Default knows the key", listed)

ns.Grinding:SetGives(nil)
ok = pcall(function() Grinding:Render(true) end)
check("the switch leaves with the Grind to 60 view", ok and not switch:IsShown())

suite.done()

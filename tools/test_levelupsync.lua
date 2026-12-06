-- Grind to 60 keeps in step with Rankings and with its own two windows
-- (bug pass, 2026-12-06).
--
-- What must hold:
--   1. Per Kill is the number Rankings shows. A Rankings choice (Vendor
--      Prices, Exclude Rarity, My Data Only) changes that number, so Grind
--      to 60 asks again at once. It kept the old number, and the old order,
--      until that mob was killed again or the auction house was scanned.
--   2. With the Grind tab's view and the mini panel both open, walking up
--      to a Move On mob turns both to Kill Now. Only the first to look
--      changed; the other still said Move On and its Stay Here did nothing.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupsync")
local check = suite.check

local ns = env.Load({ ui = true })
local L = ns.L
local LevelUp, Board, Tracker = ns.LevelUp, ns.ZoneBoard, ns.Tracker

check("the module loads", LevelUp and ns.LevelUpView and ns.LevelUpMini)

local ZONE = "Testwood Vale"
env.world.zone = ZONE
local LEVEL = 20
_G.UnitLevel = function(unit)
    if unit == "target" then return env.world.target and env.world.target.level or 0 end
    return LEVEL
end

local function Mob(item, id, name, zone, location, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = zone, location = location, minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end
Mob("Lu Pelt", 99301, "Lu Wolf", ZONE, "North Tide", 18, 19, { 40, 30 })
Mob("Lu Silk", 99302, "Lu Spider", ZONE, "Fenris Isle", 20, 21, { 60, 70 })
Mob("Lu Claw", 99303, "Lu Bear", ZONE, "Olsen's Farthing", 21, 22, { 50, 50 })
Mob("Lu Low", 99304, "Lu Kobold", ZONE, "The Mine", 10, 11, { 30, 30 })
Mob("Lu High", 99305, "Lu Ogre", ZONE, "Ogre Hill", 23, 24, { 70, 20 })
Mob("Lu Rabbit", 99306, "Lu Rabbit", ZONE, "North Tide", 19, 19, { 41, 31 })
Mob("Lu Rare", 99307, "Lu Gorefang", ZONE, "Fenris Isle", 20, 20, { 61, 71 })
Mob("Lu Badge", 99308, "Deathguard Lutester", ZONE, "The Sepulcher", 20, 20, { 45, 42 })
Mob("Lu Rag", 99309, "Lu Ghoul", ZONE, "Shadowfang Keep", 20, 20, { 44, 67 })
Mob("Lu Boar", 99310, "Lu Boar", "Elwynn Forest", "Goldshire", 20, 20, { 40, 60 })
Mob("Lu Hide", 99311, "Lu Elite Brute", ZONE, "North Tide", 20, 20, { 42, 32 })
ns.db.creatureTypes = { ["Lu Rabbit"] = "Critter" }
ns.db.zoneBoardLeftOut = { ["Lu Gorefang"] = "rare" }

-- Yards and the way, as the arrow would measure them.
local YARDS = { ["Lu Wolf"] = 300, ["Lu Spider"] = 120, ["Lu Bear"] = 500, ["Lu Ogre"] = 90 }
local EAST = math.pi * 1.5
LevelUp.Measure = function(row) return YARDS[row.name], YARDS[row.name] and EAST or nil end

local serial = 0
local function Kill(mob, count)
    for _ = 1, count do
        serial = serial + 1
        env.world.zone = ZONE
        env.world.target = { name = mob, level = LEVEL, dead = true, guid = "LU-" .. serial }
        env.world.loot = { { name = "12 Copper", money = true } }
        Tracker:OnLoot()
    end
end

local function Names(rows)
    local out = {}
    for _, row in ipairs(rows or {}) do out[#out + 1] = row.name end
    return table.concat(out, ",")
end

Board:List(ZONE, true)
_G.UnitClassification = function() return "elite" end
LevelUp:Learn("target", "Lu Elite Brute")
_G.UnitClassification = nil
_G.PlaySound = function() end

local function Row(name)
    for _, row in ipairs(LevelUp:View().rows or {}) do
        if row.name == name then return row end
    end
end

-- 1. A Rankings choice reaches Per Kill at once ---------------------------------
-- What Rankings says a kill is worth under each choice: vendor prices pay
-- less, and leaving rarities out less again.
local Rankings = ns.Rankings
local realEntry = Rankings.Entry
local WORTH = { ["Lu Spider"] = 300, ["Lu Wolf"] = 200 }
local asked = 0
Rankings.Entry = function(self, key)
    asked = asked + 1
    local name = key:find("Spider", 1, true) and "Lu Spider" or key:find("Wolf", 1, true) and "Lu Wolf" or nil
    if not name then return nil end
    local value = WORTH[name]
    -- Under vendor prices the wolf pays best.
    if self.VendorOnly() then value = name == "Lu Wolf" and 90 or 10 end
    if self.Exclude() ~= "none" then value = value - 5 end
    if self.MineOnly() then value = value - 1 end
    return { group = "measured", value = value }
end

Kill("Lu Spider", 20)
Kill("Lu Wolf", 20)
check("Per Kill is what Rankings says", Row("Lu Spider").perKill == 300 and Row("Lu Wolf").perKill == 200)
check("the spider pays best and leads the measured", Row("Lu Spider").rank == 1 and Row("Lu Wolf").rank == 2)

Rankings:SetVendorOnly(true)
check("Vendor Prices ticked: Per Kill follows at once", Row("Lu Spider").perKill == 10 and Row("Lu Wolf").perKill == 90,
    tostring(Row("Lu Spider").perKill))
check("and so does the order", Row("Lu Wolf").rank == 1 and Row("Lu Spider").rank == 2)
Rankings:SetExclude("uncommon")
check("Exclude Rarity: follows at once", Row("Lu Spider").perKill == 5, tostring(Row("Lu Spider").perKill))
Rankings:SetMineOnly(true)
check("My Data Only: follows at once", Row("Lu Spider").perKill == 4, tostring(Row("Lu Spider").perKill))
Rankings:SetMineOnly(false)
Rankings:SetExclude("none")
Rankings:SetVendorOnly(false)
check("all unticked: back to the first numbers", Row("Lu Spider").perKill == 300 and Row("Lu Wolf").perKill == 200)

-- Nothing changed: Rankings is not asked again (smooth play).
asked = 0
LevelUp:View()
LevelUp.kept = nil
LevelUp:View()
check("with no choice moved, the kept numbers do", asked == 0, asked)
Rankings.Entry = realEntry

-- 2. Both windows turn to Kill Now together --------------------------------------
LevelUp.PerKill = function(key) return key:find("Spider", 1, true) and 300 or 200 end
local Grinding = ns.GrindingUI
ns.UI:ShowTab("grind")
ns.Grinding:SetGives("levelup")
Grinding:Render(true)
LevelUp:SetMini(true)
local Big, Mini = ns.LevelUpView, ns.LevelUpMini
check("the view and the mini panel are both open", Big.frame:IsShown() and Mini.frame:IsShown())

-- On the measured spider, the bear still to measure leads: Move On.
LevelUp.current, LevelUp.moveOn, LevelUp.kept = "Lu Spider", nil, nil
LevelUp.Redraw()
local view = LevelUp:View()
check("Move On to the bear", view.mode == "move" and view.lead.name == "Lu Bear",
    tostring(view.mode) .. " " .. tostring(view.lead and view.lead.name))
check("both say Move On", Big.lead.tag:GetText() == L["Move On:"] and Mini.lead.tag:GetText() == L["Move On:"])

-- You walk up to the bear; each window looks once a second, the mini first.
YARDS["Lu Bear"] = 20
Mini:Look()
Big:Look()
check("it is Kill Now", LevelUp.kept.mode == "kill" and LevelUp.current == "Lu Bear")
check("the mini panel says Kill Now", Mini.lead.tag:GetText() == L["Kill Now:"], Mini.lead.tag:GetText())
check("and so does the view", Big.lead.tag:GetText() == L["Kill Now:"], Big.lead.tag:GetText())
check("the second button is Skip again", Big.lead.mode == "kill" and Mini.lead.mode == "kill", tostring(Big.lead.mode) .. " " .. tostring(Mini.lead.mode) .. " " .. tostring(Mini.second:GetText()))

-- The other way round: the view looks first.
YARDS["Lu Bear"] = 500
LevelUp.current, LevelUp.moveOn, LevelUp.kept = "Lu Spider", nil, nil
LevelUp.Redraw()
check("Move On again", LevelUp:View().mode == "move")
YARDS["Lu Bear"] = 20
Big:Look()
Mini:Look()
check("the view looks first: both say Kill Now",
    Big.lead.tag:GetText() == L["Kill Now:"] and Mini.lead.tag:GetText() == L["Kill Now:"], Mini.lead.tag:GetText())

suite.done()

-- The Grind tab's Level Up view and its mini panel (the owner said build
-- it, 2026-12-05, from mockups whose words he approved).
--
-- What must hold:
--   1. Off until switched on: no chip, and a saved "levelup" reads as no
--      pick. Its keys are new names, never the old Grind to 60 ones.
--   2. The band: this zone's mobs from 3 under your level to 2 over,
--      moving as you level.
--   3. Left out: rares, bosses, guards, critters, dungeon mobs, other
--      zones, and elites seen in game.
--   4. The order: still to measure first, nearest first; then measured by
--      Per Kill, the same number Rankings shows. Medals on the top three.
--   5. Move On: when the mob you are on is measured and a better one leads,
--      or a level up brings a new mob in. A chat line with the way, a sound
--      that asks Mute All Sounds first, and its own switch. Stay Here keeps
--      you on; a kill of the new mob or standing near it makes it Kill Now.
--   6. The arrow waits for Show the Way; once asked, Move On turns it; Forget
--      Arrow puts it away. Skip and Take Me There.
--   7. In a dungeon it waits; with nothing near your level it says so.
--   8. The view and the mini panel draw, the mini panel's switch puts it
--      away, and clicks reach the right host.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelup")
local check = suite.check

local ns = env.Load({ ui = true })
-- Show More open: these checks are of the mini panel's rows
-- (only the lead shows until then, tools/test_levelupminimore.lua).
ns.db.levelUpMiniOpen = true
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

-- 1. On by default (the owner, 2026-12-06), off when switched off ----------
check("on by default", LevelUp.IsOn() == true and ns.db.levelUpTab == nil)
LevelUp:SetOn(false)
check("switched off is saved as false", LevelUp.IsOn() == false and ns.db.levelUpTab == false)
ns.db.grindGives = "levelup"
check("a saved levelup reads as no pick while off", ns.Grinding:Gives() == nil)
ns.db.grindGives = nil
check("the Mini Panel is off too", LevelUp.MiniOn() == false)
check("Move On Alert is on unless switched off", LevelUp.AlertOn() == true)
local chip
ns.UI:ShowTab("grind")
for _, each in ipairs(ns.GrindingUI.givesChips) do
    if each.givesKey == "levelup" then chip = each end
end
check("the chip is there and first", chip ~= nil and ns.GrindingUI.givesChips[1] == chip)
check("and hidden while off", chip and not chip:IsShown())
LevelUp:SetOn(true)
check("the switch turns it back on", LevelUp.IsOn() and ns.db.levelUpTab == nil)
check("the chip shows once on", chip and chip:IsShown())
for _, key in ipairs({ "levelUpTab", "levelUpMoveOnAlert", "levelUpMini", "levelUpMiniSeeThrough" }) do
    check(key .. " is not an old Grind to 60 name", not key:find("^grindTo60") and not key:find("^grindPlan")
        and key ~= "grindElites")
end

-- 2 and 3. The band and what is left out -------------------------------------
Board:List(ZONE, true)
local view = LevelUp:View(true)
check("the view is ready", view.state == "ready", view.state)
check("the band is 17 to 22 at level 20", view.low == 17 and view.high == 22, tostring(view.low) .. "-" .. tostring(view.high))
local names = Names(view.rows)
check("mobs in the band are listed", names:find("Lu Wolf", 1, true) and names:find("Lu Spider", 1, true)
    and names:find("Lu Bear", 1, true), names)
check("too low and too high are left out", not names:find("Lu Kobold", 1, true) and not names:find("Lu Ogre", 1, true), names)
check("critters, rares, guards, dungeon mobs and other zones are left out",
    not names:find("Lu Rabbit", 1, true) and not names:find("Gorefang", 1, true)
    and not names:find("Deathguard", 1, true) and not names:find("Lu Ghoul", 1, true)
    and not names:find("Lu Boar", 1, true), names)
check("an elite not seen yet is listed", names:find("Lu Elite Brute", 1, true) ~= nil, names)
_G.UnitClassification = function() return "elite" end
LevelUp:Learn("target", "Lu Elite Brute")
_G.UnitClassification = nil
view = LevelUp:View(true)
check("an elite seen in game leaves", not Names(view.rows):find("Lu Elite Brute", 1, true), Names(view.rows))
check("and is kept apart from the Zone Board's list", ns.db.zoneBoardLeftOut["Lu Elite Brute"] == nil
    and ns.db.levelUpLeftOut["Lu Elite Brute"] == "elite")

-- 4. The order -----------------------------------------------------------------
check("nearest first while nothing is measured", Names(view.rows) == "Lu Spider,Lu Wolf,Lu Bear", Names(view.rows))
check("the lead line is the first, Kill Now", view.lead and view.lead.name == "Lu Spider" and view.mode == "kill")

-- Per Kill is Rankings' own number.
do
    local seen
    local real = ns.Rankings.Entry
    ns.Rankings.Entry = function(_, key) seen = key; return { group = "measured", value = 777 } end
    check("Per Kill asks Rankings", LevelUp.PerKill("Lu Wolf") == 777 and seen == "Lu Wolf")
    ns.Rankings.Entry = function() return { group = "estimate", value = 5 } end
    check("an estimate is no Per Kill", LevelUp.PerKill("Lu Wolf") == nil)
    ns.Rankings.Entry = real
end
local WORTH = { ["Lu Wolf"] = 500, ["Lu Spider"] = 300, ["Lu Bear"] = 900 }
LevelUp.PerKill = function(key) return WORTH[key] end

local rows = {
    { name = "A", measured = true, perKill = 100, kills = 30 },
    { name = "B", measured = false, kills = 3, yards = 400 },
    { name = "C", measured = true, perKill = 300, kills = 25 },
    { name = "D", measured = false, kills = 9, yards = 50 },
    { name = "E", measured = true, perKill = 200, kills = 40 },
    { name = "F", measured = true, perKill = 50, kills = 20 },
}
LevelUp.Order(rows)
check("unmeasured nearest first, then measured by Per Kill", Names(rows) == "D,B,C,E,A,F", Names(rows))
check("medals on the top three measured only", rows[1].rank == nil and rows[3].rank == 1 and rows[4].rank == 2
    and rows[5].rank == 3 and rows[6].rank == 4)

-- 5. Move On ------------------------------------------------------------------
-- The arrow waits until you ask.
check("no arrow until you ask", not LevelUp.Asked())
Kill("Lu Spider", 19)
view = LevelUp:View()
check("measuring keeps you on your mob", view.lead.name == "Lu Spider" and view.mode == "kill", Names(view.rows))
check("19 kills is still measuring", view.lead.measured == false and view.lead.kills == 19)
env.chat = {}
local played = 0
_G.PlaySound = function(id) if id == LevelUp.SOUND then played = played + 1 end end
Kill("Lu Spider", 1)
view = LevelUp:View()
check("measured, a mob still to measure leads: Move On", view.mode == "move" and view.lead.name == "Lu Wolf",
    tostring(view.mode) .. " " .. tostring(view.lead and view.lead.name))
local line = env.chat[#env.chat] or ""
check("the chat line names the mob, yards and the way",
    line:find(L.Format("Move on to %s, %s %s.", "Lu Wolf", ns.Arrow.Yards(300), L["east"]), 1, true) ~= nil, line)
check("with a short sound", played == 1, played)
check("no arrow turned: you never asked", not LevelUp.Asked())

-- Stay Here keeps you on the spider for that pair.
LevelUp:StayHere()
view = LevelUp:View()
check("Stay Here keeps you on your mob", view.mode == "kill" and view.lead.name == "Lu Spider")

-- Measure the wolf and the bear: the bear pays best.
LevelUp.stays = {}
LevelUp:TakeMeThere(view.rows[2].name == "Lu Wolf" and view.rows[2] or view.rows[1])
check("Take Me There aims the arrow and makes it your mob", LevelUp.Asked() and LevelUp.current == "Lu Wolf")
check("the arrow's camp is a Level Up one", ns.Arrow.grind.levelUp == "Lu Wolf")
Kill("Lu Wolf", 20)
Kill("Lu Bear", 20)
view = LevelUp:View()
check("all measured: by Per Kill", Names(view.rows) == "Lu Bear,Lu Wolf,Lu Spider", Names(view.rows))
check("the wolf is measured and the bear is better: Move On", view.mode == "move" and view.lead.name == "Lu Bear")
check("the arrow turns to it once you asked", ns.Arrow.grind.levelUp == "Lu Bear")
YARDS["Lu Bear"] = 20
-- The arrow puts itself away on arrival (Arrow:Arrived): it waits for
-- Show the Way again, and Move On does not bring it back.
do
    ns.Arrow:Arrived({ kind = "mob" })
    check("put away on arrival, it counts as not asked", not LevelUp.Asked())
    check("so Aim leaves it away", LevelUp:Aim({ name = "Lu Wolf", zone = ZONE, spots = {} }) == false
        and not ns.Arrow.IsOn())
    LevelUp:ShowWay(LevelUp.kept.lead)
    check("Show the Way brings it back", LevelUp.Asked() and ns.Arrow.IsOn())
end
check("standing near it makes it Kill Now", LevelUp:Tick() == true and LevelUp.kept.mode == "kill"
    and LevelUp.kept.lead.name == "Lu Bear")
YARDS["Lu Bear"] = 500

-- Muted: no sound; switched off: no line and no sound.
ns.SharedChoices:SetMute(true)
LevelUp.current = "Lu Spider"
LevelUp.kept = nil
played = 0
env.chat = {}
view = LevelUp:View()
check("muted: the line, no sound", view.mode == "move" and played == 0 and #env.chat == 1, played)
ns.SharedChoices:SetMute(false)
LevelUp:SetAlert(false)
check("Move On Alert off is saved as false", ns.db.levelUpMoveOnAlert == false)
LevelUp.current, LevelUp.moveOn, LevelUp.kept = "Lu Spider", nil, nil
env.chat = {}
view = LevelUp:View()
check("switched off: still Move On, but no line or sound", view.mode == "move" and #env.chat == 0 and played == 0)
LevelUp:SetAlert(true)
check("back on is nil", ns.db.levelUpMoveOnAlert == nil)

-- A kill of the new mob makes it Kill Now.
Kill("Lu Bear", 1)
view = LevelUp:View()
check("a kill of the Move On mob makes it Kill Now", view.mode == "kill" and view.lead.name == "Lu Bear")

-- A level up brings a new mob into the band: Move On to it.
LEVEL = 22
YARDS["Lu Ogre"] = 90
LevelUp.kept = nil
view = LevelUp:View()
check("the band moves with your level", view.low == 19 and view.high == 24)
check("a new mob in the band leads, Move On", view.mode == "move" and view.lead.name == "Lu Ogre",
    tostring(view.mode) .. " " .. tostring(view.lead and view.lead.name))
LEVEL = 20
LevelUp.kept = nil
LevelUp.current, LevelUp.moveOn = nil, nil
view = LevelUp:View()

-- 6. The arrow and Skip --------------------------------------------------------
check("Forget Arrow puts it away", LevelUp:ForgetArrow() == true and not LevelUp.Asked())
check("and again does nothing", LevelUp:ForgetArrow() == false)
local lead = view.lead.name
LevelUp:Skip(lead)
view = LevelUp:View()
check("Skip takes the mob off", not Names(view.rows):find(lead, 1, true), Names(view.rows))
check("and the next leads", view.lead and view.lead.name ~= lead)
ns.db.levelUpSkips = nil; LevelUp.session = { mobs = {}, zones = {} }
LevelUp.kept = nil

-- The right-click menu.
local opened
local realOpen = ns.HideMenu.Open
ns.HideMenu.Open = function(_, items) opened = items return true end
LevelUp:RowMenu(view.rows[1])
check("right-click: Take Me There, Skip and Show Skipped", opened and #opened == 3
    and opened[1].text == L["Take Me There"] and opened[2].text == L["Skip"] and opened[3].text == L["Show Skipped"])
ns.HideMenu.Open = realOpen

-- 7. Dungeon and empty ---------------------------------------------------------
_G.IsInInstance = function() return true, "party" end
check("in a dungeon it waits", LevelUp:View().state == "dungeon")
check("and says so", ns.LevelUpView.EmptyText(LevelUp:View()) == L["Waits until you leave the dungeon."])
_G.IsInInstance = nil
LEVEL = 99 -- no zone anywhere fits (else Go To lists them: test_levelupaway.lua)
LevelUp.kept = nil
check("nothing near your level", LevelUp:View().state == "empty"
    and ns.LevelUpView.EmptyText(LevelUp:View()) == L["No mobs near your level here."])
LEVEL = 20
LevelUp.kept = nil

-- 8. The view and the mini panel -----------------------------------------------
local Grinding = ns.GrindingUI
ns.Grinding:SetGives("levelup")
local ok, err = pcall(function() Grinding:Render(true) end)
check("the Grind tab draws Level Up", ok, err)
check("the view shows and the list steps aside", ns.LevelUpView.frame:IsShown() and not Grinding.list:IsShown())
check("the level band steps aside for the top line", not Grinding.low:IsShown() and Grinding.levelUpTop:IsShown())
check("the top line names the zone and band",
    (Grinding.levelUpTop:GetText() or ""):find(L["Levels:"], 1, true) ~= nil)
check("the Mini Panel switch is on the top row", Grinding.miniSwitch:IsShown())
check("the type chips grey out", Grinding.typeChips[2].resting == true)
check("Sort steps aside", not Grinding.sortChip:IsShown())
local leadFrame = ns.LevelUpView.lead
check("the lead line says Kill Now", leadFrame:IsShown() and leadFrame.tag:GetText() == L["Kill Now:"])
check("Show the Way while no arrow", leadFrame.first.label:GetText() == L["Take Me There"])
leadFrame.first:Click()
check("Show the Way aims the arrow", LevelUp.Asked())
ns.LevelUpView:Draw()
check("then Forget Arrow", leadFrame.first.label:GetText() == L["Forget Arrow"])
check("lead and rows hand clicks to the view", leadFrame.targetHost == ns.LevelUpView.host)
ok, err = pcall(function()
    ns.LevelUpView:Look()
    ns.LevelUpView.host:Pick("Lu Wolf")
end)
check("the once a second look and a pick run", ok, err)
ns.Grinding:SetGives("cloth")
Grinding:Render(true)
check("leaving Level Up puts the list and band back", not ns.LevelUpView.frame:IsShown()
    and Grinding.list:IsShown() and Grinding.low:IsShown())

Grinding.miniSwitch:Click()
check("the Mini Panel switch turns it on", ns.db.levelUpMini == true and ns.LevelUpMini.frame:IsShown())
check("the mini panel lists the next three at most", (function()
    local shown = 0
    for _, row in ipairs(ns.LevelUpMini.rows) do if row:IsShown() then shown = shown + 1 end end
    return shown >= 1 and shown <= 3
end)())
check("its words are Grind to 60, no title plate", ns.LevelUpMini.trim == nil and ns.LevelUpMini.title:GetText() == L["Grind to 60"])
ns.LevelUpMini.switch:Click()
check("its own switch puts it away", ns.db.levelUpMini == nil and not ns.LevelUpMini.frame:IsShown())
LevelUp:SetMini(true)
LevelUp:SetOn(false)
check("the tab off takes the mini panel with it", not ns.LevelUpMini.frame:IsShown())
check("and the chip", chip and not chip:IsShown())

suite.done()

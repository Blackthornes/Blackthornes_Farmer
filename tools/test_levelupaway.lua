-- Level Up when no mobs in the zone you stand in meet your level (the
-- owner, 2026-12-06: "start looking for the closest zone and mobs that
-- meet the requirement", choose any zone that fits, and a Take Me There for
-- the recommended one and the others).
--
-- What must hold:
--   1. A zone with no mobs in your band lists the zones that have some,
--      nearest first, and leads with the nearest: "Go To:".
--   2. Each zone row names the mob to kill first (the same order rules as
--      in the zone: still to measure first), how many mobs fit and how far.
--   3. Left out the same as in the zone: rares, guards, critters, dungeon
--      mobs, elites seen in game, and mobs out of the band.
--   4. Take Me There on any zone row points the arrow at it and makes it
--      the lead; Skip takes a zone off.
--   5. No zone anywhere fits: "No mobs near your level here." as before.
--   6. Walking into the zone turns it back into Kill Now.
--   7. The view draws the zone list with its own headings and buttons.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupaway")
local check = suite.check

local ns = env.Load({ ui = true })
local L = ns.L
local LevelUp, Board = ns.LevelUp, ns.ZoneBoard

local TOWN = "Lu Town"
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
-- The town: only a low mob.
Mob("Aw Rat Tail", 99401, "Aw Sewer Rat", TOWN, "The Drag", 5, 6, { 50, 50 })
-- Near Hills: two mobs that fit, one too high.
Mob("Aw Fang", 99402, "Aw Hill Wolf", "Aw Near Hills", "Wolf Run", 29, 30, { 40, 40 })
Mob("Aw Talon", 99403, "Aw Hill Hawk", "Aw Near Hills", "Hawk Rock", 31, 32, { 60, 30 })
Mob("Aw Club", 99404, "Aw Hill Giant", "Aw Near Hills", "Giant Steps", 40, 41, { 70, 70 })
-- Far Marsh: one mob that fits.
Mob("Aw Scale", 99405, "Aw Marsh Crawler", "Aw Far Marsh", "Mudflats", 28, 29, { 30, 60 })
-- Other Isle: fits, but the arrow can't measure it (another continent).
Mob("Aw Shell", 99406, "Aw Isle Crab", "Aw Other Isle", "Shore", 30, 30, { 20, 20 })
-- Left out: a rare, a critter, a dungeon mob and an elite seen in game.
Mob("Aw Rare Hide", 99407, "Aw Old Grimmaw", "Aw Rare Vale", "Den", 30, 30, { 50, 50 })
Mob("Aw Fur", 99408, "Aw Rabbit", "Aw Bunny Fields", "Meadow", 30, 30, { 50, 50 })
Mob("Aw Rag", 99409, "Aw Ghoul", "Shadowfang Keep", "Shadowfang Keep", 30, 30, { 50, 50 })
Mob("Aw Plate", 99410, "Aw Elite Brute", "Aw Brute Camp", "Camp", 30, 30, { 50, 50 })
ns.db.creatureTypes = { ["Aw Rabbit"] = "Critter" }
ns.db.zoneBoardLeftOut = { ["Aw Old Grimmaw"] = "rare" }
ns.db.levelUpLeftOut = { ["Aw Elite Brute"] = "elite" }

local YARDS = { ["Aw Hill Wolf"] = 900, ["Aw Hill Hawk"] = 1300, ["Aw Marsh Crawler"] = 4200 }
LevelUp.Measure = function(row) return YARDS[row.name], YARDS[row.name] and 0 or nil end

local function Zones(rows)
    local out = {}
    -- Only this test's zones: the shipped data adds real ones.
    for _, row in ipairs(rows or {}) do
        if row.zone:find("^Aw ") then out[#out + 1] = row.zone end
    end
    return table.concat(out, ",")
end

LevelUp:SetOn(true)
Board:List(TOWN, true)

-- 1 and 3. The zones that fit, nearest first --------------------------------
local view = LevelUp:View(true)
check("no mobs here: Level Up looks in other zones", view.state == "away", view.state)
check("the zones that fit, nearest first, the far continent last",
    Zones(view.zones) == "Aw Near Hills,Aw Far Marsh,Aw Other Isle", Zones(view.zones))
check("the measured zones come before the shipped ones the test can't measure",
    view.zones[1].zone == "Aw Near Hills" and view.zones[2].zone == "Aw Far Marsh")
check("it leads with the nearest: Go To", view.mode == "go" and view.lead and view.lead.zone == "Aw Near Hills")

-- 2. A zone row
local hills = view.zones[1]
check("the row names the mob to kill first", hills.name == "Aw Hill Wolf", hills.name)
check("and how many mobs there fit", hills.count == 2, hills.count)
check("its levels are the fitting mobs' levels", hills.minLevel == 29 and hills.maxLevel == 32)
check("and how far", hills.yards == 900)
check("too high is left out", hills.count == 2)
check("the far continent has no yards", view.zones[3].yards == nil)

-- 4. Take Me There and Skip
check("no arrow until you ask", not LevelUp.Asked())
LevelUp:TakeMeThere(view.zones[2])
check("Take Me There on another zone points the arrow there", LevelUp.Asked()
    and ns.Arrow.grind.zone == "Aw Far Marsh" and ns.Arrow.grind.levelUp == "Aw Marsh Crawler")
view = LevelUp:View(true)
check("and makes it the lead", view.mode == "go" and view.lead.zone == "Aw Far Marsh")
check("the list keeps its order", Zones(view.zones) == "Aw Near Hills,Aw Far Marsh,Aw Other Isle")
check("no chat line for a trip", #(env.chat or {}) == 0 or not tostring(env.chat[#env.chat]):find("Move on", 1, true))
LevelUp:ForgetArrow()
LevelUp:Skip(view.lead.name, view.lead.zone)
view = LevelUp:View(true)
check("Skip takes the zone off", Zones(view.zones) == "Aw Near Hills,Aw Other Isle", Zones(view.zones))
check("and the nearest leads again", view.lead.zone == "Aw Near Hills")
ns.db.levelUpSkips = nil; LevelUp.session = { mobs = {}, zones = {} }
LevelUp.kept = nil

-- 7. The view draws the zone list
local Grinding = ns.GrindingUI
ns.UI:ShowTab("grind")
ns.Grinding:SetGives("levelup")
local ok, err = pcall(function() Grinding:Render(true) end)
check("the Grind tab draws", ok, err)
local lead = ns.LevelUpView.lead
check("the lead line says Go To and names the zone", lead:IsShown() and lead.tag:GetText() == L["Go To:"]
    and lead.name:GetText() == ns.Spots.Show("Aw Near Hills"), lead.tag:GetText())
check("with the mob to kill first under it", lead.sub:IsShown() and lead.sub:GetText() == "Aw Hill Wolf")
check("its stat is Mobs", lead.statKey:GetText() == L["Mobs:"] and lead.value:GetText() == "2")
check("its button is Take Me There", lead.first.label:GetText() == L["Take Me There"])
check("the zone headings show", ns.LevelUpView.zoneHeadings:IsShown() and not ns.LevelUpView.headings:IsShown())
check("the rows are zones", ns.LevelUpView.list:IsShown() and ns.LevelUpView.list.rows[1].data.zone == "Aw Near Hills")
local first = ns.LevelUpView.list.rows[1]
check("each row has its own Take Me There", first.go and first.go:IsShown())
ns.LevelUpView.list.rows[2].go:Click()
check("a row's Take Me There starts the arrow there", LevelUp.Asked() and ns.Arrow.grind.zone == "Aw Far Marsh")
ns.LevelUpView:Draw()
check("then the lead's button is Forget Arrow", lead.first.label:GetText() == L["Forget Arrow"])
ok, err = pcall(function() ns.LevelUpView:Look() end)
check("the once a second look runs", ok, err)
LevelUp:SetMini(true)
ok, err = pcall(function() ns.LevelUpMini:Draw() end)
check("the mini panel draws the zones", ok and ns.LevelUpMini.lead.tag:GetText() == L["Go To:"], err)
-- A redraw under the mouse: the click button and its hover follow the
-- row, or go when the row is now a zone (2026-12-06).
local follows = 0
local Target = ns.ZoneBoardTarget
local followWas = Target.Follow
Target.Follow = function() follows = follows + 1 end
ns.LevelUpMini:Draw()
ns.LevelUpView:Draw()
Target.Follow = followWas
check("both Grind to 60 lists tell the click button to follow a redraw", follows == 2, tostring(follows))
LevelUp:SetMini(false)
LevelUp:ForgetArrow()

-- 5. Nothing fits anywhere
LEVEL = 99
LevelUp.kept = nil
view = LevelUp:View(true)
check("nothing fits anywhere: the old line", view.state == "empty"
    and ns.LevelUpView.EmptyText(view) == L["No mobs near your level here."], view.state)
LEVEL = 30
LevelUp.kept = nil

-- 6. In the zone: Kill Now
env.world.zone = "Aw Near Hills"
Board:List("Aw Near Hills", true)
LevelUp.kept = nil
view = LevelUp:View(true)
check("walking in turns it back into Kill Now", view.state == "ready" and view.mode == "kill"
    and view.lead.name == "Aw Hill Wolf", view.state)

suite.done()

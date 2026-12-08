-- The compact Zone Board with Show More (the owner said build it,
-- 2026-12-01, from a mockup whose words he approved).
--
-- What must hold:
--   1. Compact is the default: the head with its two buttons on its right,
--      the first two rows only, no ticks and no foot; the strip reads
--      "Show More". The wheel steps through the list one row at a time.
--   2. Show More opens the whole board (ticks, six rows, buttons in their
--      own line, the foot) and saves zoneBoardOpen = true; Show Less closes
--      it and saves nil. Each is one redraw.
--   3. During a hunt the compact rows are the target and "Then:", with Next
--      Mob and Stop on the head.
--   4. BEST compact: two rows, its buttons under them.
--   5. A board with no saved spot starts in the gap at the top, left of the
--      XP bar; a saved spot wins; Reset puts it back in the gap.
--   6. The size grip and Transparent work in both: the grip stays, and
--      Transparent thins the strip and the buttons.
--   7. "Show More" and "Show Less" are in every language.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("zoneboardcompact")
local check = suite.check

local ns = env.Load({ ui = true })
-- Boxed picked: these checks are of the boxed look (borderless is
-- the Zone Board's and mini panel's own, tools/test_borderlesspanels.lua).
ns.db.panelStyle = "boxed"
local L = ns.L
local ZoneBoard, UI, Tracker = ns.ZoneBoard, ns.ZoneBoardUI, ns.Tracker

local ZONE = "Testwood Vale"
env.world.zone = ZONE

local function Mob(item, id, name, location, level, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = ZONE, location = location, minLevel = level, maxLevel = level + 1,
            chance = 10, coords = coords, provenance = "forever" } } })
end
Mob("Wolf Pelt Test", 99101, "Test Wolf", "North Tide", 10, { 40, 30 })
Mob("Spider Silk Test", 99102, "Test Spider", "Fenris Isle", 12, { 60, 70 })
Mob("Bear Claw Test", 99103, "Test Bear", "Olsen's Farthing", 14, { 50, 50 })
Mob("Owl Feather Test", 99104, "Test Owl", "North Tide", 11, { 42, 32 })

local serial = 0
local function Loot(mob, kills)
    for _ = 1, kills do
        serial = serial + 1
        env.world.target = { name = mob, level = 10, dead = true, guid = "ZC-" .. serial }
        env.world.loot = { { name = "12 Copper", money = true } }
        Tracker:OnLoot()
    end
end

ZoneBoard:SetOn(true)
ZoneBoard:SetNearFirst(false) -- closest to done first, so the order is known
Loot("Test Spider", 18)
Loot("Test Wolf", 12)
Loot("Test Owl", 6)
Loot("Test Bear", 2)
ZoneBoard:List(ZONE, true)

-- 5. The spot, before it ever shows.
UI:Build()
local p1, rel, p2, x, y = UI.frame:GetPoint()
check("no saved spot: it starts at the top, left of centre", p1 == "TOP" and rel == UIParent and p2 == "TOP"
    and x == UI.HOME[3] and x < 0 and y == UI.HOME[4] and y < 0, tostring(p1) .. " " .. tostring(x))
check("left of the XP bar, never wider than before", -x - UI.WIDTH / 2 > ns.XPBarUI.WIDTH / 2 and UI.WIDTH <= 340)

UI:Show()
ZoneBoard:SetTab("finish")
UI:Draw()

local function ShownRows()
    local names = {}
    for _, row in ipairs(UI.rows) do
        if row:IsShown() and row.data then names[#names + 1] = row.data.name end
    end
    return names
end

local function OnHead(button)
    local _, to = button:GetPoint()
    if to == UI.head then return true end
    -- The first button hangs off the second, which hangs off the head.
    local other = to
    if other and other.GetPoint then
        local _, to2 = other:GetPoint()
        return to2 == UI.head
    end
    return false
end

-- 1.
check("compact by default, nothing saved", ns.db.zoneBoardOpen == nil and not UI.IsOpen())
local names = ShownRows()
check("two rows only", #names == 2 and names[1] == "Test Spider" and names[2] == "Test Wolf", table.concat(names, ","))
check("the head and its ring show", UI.head:IsShown())
check("no ticks and no foot", not UI.ticks:IsShown() and not UI.foot:IsShown())
check("the strip reads Show More", UI.strip:IsShown() and UI.strip.label:GetText() == L["Show More"])
check("Take Me There and Skip sit on the head", UI.go:IsShown() and UI.skip:IsShown()
    and OnHead(UI.skip) and OnHead(UI.go))
check("Save Farm stays away on FINISH", not UI.save:IsShown())
local compactH = UI.frame:GetHeight()

UI:Scroll(1)
names = ShownRows()
check("the wheel steps one row", #names == 2 and names[1] == "Test Wolf" and names[2] == "Test Owl", table.concat(names, ","))
UI:Scroll(5)
names = ShownRows()
check("and stops at the last row", #names == 2 and names[2] == "Test Bear", table.concat(names, ","))
UI:Scroll(-9)

-- 2.
local drew = 0
local realDraw = UI.Draw
UI.Draw = function(self, ...) drew = drew + 1; return realDraw(self, ...) end
UI.strip:Click()
UI.Draw = realDraw
check("Show More saves it open", ns.db.zoneBoardOpen == true and UI.IsOpen())
check("with one redraw", drew == 1, drew)
names = ShownRows()
check("every row shows", #names == 4, #names)
check("the ticks and the foot show", UI.ticks:IsShown() and UI.foot:IsShown()
    and UI.foot:GetText() == "")
check("the buttons take their own line", not OnHead(UI.go) and UI.go._point[1] == "TOPLEFT"
    and type(UI.go._point[2]) == "number")
check("the strip reads Show Less", UI.strip.label:GetText() == L["Show Less"])
check("it opens downward: taller", UI.frame:GetHeight() > compactH)
UI.strip:Click()
check("Show Less saves nil", ns.db.zoneBoardOpen == nil and #ShownRows() == 2)

-- 3. A hunt while compact.
local target = ZoneBoard:StartHunt()
UI:Draw()
local one, two = UI.rows[1], UI.rows[2]
check("row 1 is the mob hunted", one:IsShown() and one.data.name == target.name and one.role == "target")
check("row 2 is the one after it", two:IsShown() and two.role == "then")
check("Next Mob and Stop on the head", UI.nextMob:IsShown() and UI.stop:IsShown()
    and not UI.go:IsShown() and OnHead(UI.stop) and OnHead(UI.nextMob))
ZoneBoard:StopHunt()

-- 4. BEST compact.
ZoneBoard:SetTab("best")
UI:Draw()
check("BEST shows two rows", #ShownRows() == 2)
check("its buttons sit under them", UI.go:IsShown() and UI.save:IsShown() and not OnHead(UI.go))
ZoneBoard:SetTab("finish")
UI:Draw()

-- 6. Size and Transparent in both.
local function GripUnderStrip()
    local grip = UI.frame.sizeGrip
    local point = grip and grip._point
    return point ~= nil and point[1] == "TOPRIGHT" and point[2] == UI.frame and point[3] == "BOTTOMRIGHT"
        and UI.strip._point[2] == UI.frame and UI.strip._point[1]:find("BOTTOM") ~= nil
end
check("compact: the size grip sits under the strip at the corner", GripUnderStrip())
ns.SeeThrough:Set("zoneboard", #ns.SeeThrough.LEVELS)
ns.Motion:FinishAll()
check("Transparent thins the strip", UI.strip.fill:GetAlpha() < 1, UI.strip.fill:GetAlpha())
check("and the head buttons, keeping a little gold", UI.go.background:GetAlpha() < 1
    and UI.go.background:GetAlpha() >= UI.BUTTON_FLOOR and UI.stop.background:GetAlpha() < 1)
UI:SetOpen(true)
check("open, the grip is still under the strip and the glass still thin", GripUnderStrip()
    and UI.strip.fill:GetAlpha() < 1 and UI.go.background:GetAlpha() < 1)
ns.SeeThrough:Set("zoneboard", 0)
ns.Motion:FinishAll()
check("Transparent off: solid again", UI.strip.fill:GetAlpha() == 1 and UI.go.background:GetAlpha() == 1)
UI:SetOpen(false)

-- 5. A saved spot wins, and Reset goes back to the gap.
-- The fake game skips login, where Farmer joins the shared window hub that
-- keeps window spots.
ns.SharedWindow:Join({ key = "FarmerCompactTest", db = function() return ns.db end })
ns.db.windowSpots = ns.db.windowSpots or {}
ns.db.windowSpots[UI.SPOT_KEY] = { x = 100, y = 500 }
UI:Hide()
UI:Show()
UI.frame:GetScript("OnShow")(UI.frame) -- the fake game's Show runs no scripts
p1, rel, p2, x, y = UI.frame:GetPoint()
check("a saved spot wins", p1 == "TOPLEFT" and x == 100 and y == 500, tostring(p1) .. " " .. tostring(x))
UI:ResetPlace()
p1, rel, p2, x = UI.frame:GetPoint()
check("Reset puts it back in the gap", p1 == "TOP" and x == UI.HOME[3] and ns.db.windowSpots[UI.SPOT_KEY] == nil)

-- 7.
for _, locale in ipairs({ "deDE", "esES", "frFR", "ruRU", "zhCN" }) do
    local other = env.Load({ ui = true, locale = locale })
    check("Show More and Show Less in " .. locale, other.L["Show More"] ~= "Show More" and other.L["Show Less"] ~= "Show Less")
end

suite.done()

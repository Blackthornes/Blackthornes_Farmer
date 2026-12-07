-- The Skipped window for Grind to 60 (the owner said build it as mocked
-- up, 2026-12-06). Skips are saved, so each needs a way back. A long
-- "Skipped:" list inside the right-click menu was hard to use, and when
-- every row was skipped no row was left to right-click. Now the menu says
-- Show Skipped, which opens a small window with a Bring Back by each skip.
--
-- What must hold:
--   1. The row menu is Take Me There, Skip and Show Skipped, skipped or not.
--   2. Show Skipped opens the window; with nothing skipped it says so.
--   3. A skipped mob shows under "Mobs:" with its zone and Bring Back, and
--      mobs skipped in other zones show too.
--   4. Bring Back puts the mob back in the rows and off the save, and the
--      open window drops the row.
--   5. A skipped zone shows under "Zones:" and comes back.
--   6. With every row skipped, a right-click on the mini panel's top bar
--      still offers Show Skipped; /farm skipped opens it too.
--   7. Many skips: the window stops growing and scrolls.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupbringback")
local check = suite.check

local ns = env.Load({ ui = true })
local L = ns.L
local LevelUp = ns.LevelUp

local ZONE = "Bb Vale"
env.world.zone = ZONE
_G.UnitLevel = function(unit)
    if unit == "target" then return 0 end
    return 20
end
local function Mob(item, id, name, zone, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = zone, location = "Camp", minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end
Mob("Bb Pelt", 99701, "Bb Wolf", ZONE, 19, 20, { 40, 30 })
Mob("Bb Silk", 99702, "Bb Spider", ZONE, 20, 21, { 60, 70 })
Mob("Bb Claw", 99703, "Bb Bear", ZONE, 21, 22, { 50, 50 })
Mob("Bb Far", 99704, "Bb Elsewhere Boar", "Bb Other Vale", 20, 20, { 50, 50 })
local YARDS = { ["Bb Wolf"] = 100, ["Bb Spider"] = 200, ["Bb Bear"] = 300 }
LevelUp.Measure = function(row) return YARDS[row.name], YARDS[row.name] and 0 or nil end
ns.ZoneBoard:List(ZONE, true)

local realOpen = ns.HideMenu.Open
local opened
ns.HideMenu.Open = function(_, items, most) opened = { items = items, most = most } return true end
local function Texts()
    local out = {}
    for _, item in ipairs(opened.items) do out[#out + 1] = item.text end
    return table.concat(out, ",")
end
local function Names(rows)
    local out = {}
    for _, row in ipairs(rows or {}) do out[#out + 1] = row.name end
    return table.concat(out, ",")
end

local function Shown()
    local out = {}
    for _, data in ipairs(ns.LevelUpSkipped.rows or {}) do
        out[#out + 1] = data.head or (data.entry.isZone and ("zone " .. data.entry.name)
            or (data.entry.name .. "@" .. tostring(data.entry.zone)))
    end
    return table.concat(out, ",")
end
local function Win() return ns.LevelUpSkipped.frame end

-- 1. The row menu ------------------------------------------------------------------
local view = LevelUp:View(true)
local MENU = table.concat({ L["Take Me There"], L["Skip"], L["Show Skipped"] }, ",")
LevelUp:RowMenu(view.rows[1])
check("nothing skipped: the three lines", Texts() == MENU, Texts())
LevelUp:Skip("Bb Wolf", ZONE)
view = LevelUp:View(true)
LevelUp:RowMenu(view.rows[1])
check("a skip does not grow the menu", Texts() == MENU, Texts())
LevelUp:BringBack("Bb Wolf", ZONE)

-- 2. Show Skipped, nothing skipped -------------------------------------------------
view = LevelUp:View(true)
LevelUp:RowMenu(view.rows[1])
opened.items[3].run()
check("Show Skipped opens the window", Win() and Win():IsShown())
check("nothing skipped says so", ns.LevelUpSkipped.empty:IsShown()
    and ns.LevelUpSkipped.empty:GetText() == L["Nothing skipped."])
check("the window's name", ns.LevelUpSkipped.title:GetText() == L["Skipped"])

-- 3. A skipped mob, here and elsewhere ----------------------------------------------
LevelUp:Skip("Bb Wolf", ZONE)
check("the open window takes the skip at once", Shown() == L["Mobs:"] .. ",Bb Wolf@" .. ZONE, Shown())
check("the empty line goes", not ns.LevelUpSkipped.empty:IsShown())
local me = "Player-1-" .. tostring(_G.UnitName("player"))
local mine = ns.db.levelUpSkips and ns.db.levelUpSkips[me]
mine.mobs["Bb Somewhere Else"] = { ["Bb Faraway Cat"] = true }
LevelUp.Redraw()
check("another zone's mob shows too, by name", Shown() == L["Mobs:"] .. ",Bb Faraway Cat@Bb Somewhere Else,Bb Wolf@" .. ZONE, Shown())
local rows = ns.LevelUpSkipped.list.rows
local wolfRow
for _, row in ipairs(rows) do
    if row:IsShown() and row.data and row.data.entry and row.data.entry.name == "Bb Wolf" then wolfRow = row end
end
check("the row shows the name, its zone and Bring Back", wolfRow and wolfRow.name:GetText() == "Bb Wolf"
    and wolfRow.zone:GetText() == ZONE and wolfRow.back:IsShown())
check("the Mobs: line has no button", rows[1].head:GetText() == L["Mobs:"] and not rows[1].back:IsShown())

-- 4. Bring Back ---------------------------------------------------------------------
wolfRow.back:Click()
view = LevelUp:View(true)
check("Bring Back puts it back in the rows", Names(view.rows):find("Bb Wolf", 1, true), Names(view.rows))
check("and off the save", mine.mobs[ZONE] == nil or mine.mobs[ZONE]["Bb Wolf"] == nil)
check("and out of the window", not Shown():find("Bb Wolf", 1, true), Shown())
check("Bring Back on something not skipped does nothing", LevelUp:BringBack("Bb Wolf", ZONE) == false)
LevelUp:BringBack("Bb Faraway Cat", "Bb Somewhere Else")

-- 5. A skipped zone -----------------------------------------------------------------
mine.zones["Bb Other Vale"] = true
LevelUp.Redraw()
check("a skipped zone shows under Zones:", Shown() == L["Zones:"] .. ",zone Bb Other Vale", Shown())
check("a zone row has no second zone", rows[2].zone:GetText() == "" and rows[2].back:IsShown())
rows[2].back:Click()
check("and comes back", LevelUp.ZoneSkipped("Bb Other Vale") == false)
check("the window says nothing is skipped", ns.LevelUpSkipped.empty:IsShown())

-- 6. Every row skipped: the top bar and the command ---------------------------------
ns.LevelUpSkipped:Hide()
LevelUp:HeadMenu()
check("the top bar menu is Show Skipped, then All Zones", Texts() == L["Show Skipped"] .. "," .. L["All Zones:"], Texts())
opened.items[1].run()
check("and opens the window", Win():IsShown())
ns.LevelUpSkipped:Hide()
opened = nil
ns.LevelUpMini:Build()
local up = ns.LevelUpMini.frame:GetScript("OnMouseUp")
up(ns.LevelUpMini.frame, "LeftButton")
check("a left click on the mini panel opens nothing", opened == nil)
up(ns.LevelUpMini.frame, "RightButton")
check("a right-click on the mini panel's top bar opens Show Skipped", opened and Texts() == L["Show Skipped"] .. "," .. L["All Zones:"])
ns.HandleSlash("skipped")
check("/farm skipped opens it", Win():IsShown())
ns.HandleSlash("skipped")
check("and again puts it away", not Win():IsShown())

-- 7. Many skips scroll ---------------------------------------------------------------
mine.mobs[ZONE] = {}
for i = 1, 20 do mine.mobs[ZONE]["Bb Ghost " .. string.format("%02d", i)] = true end
ns.LevelUpSkipped:Show()
local most = ns.LevelUpSkipped.HEAD_H + ns.LevelUpSkipped.ROWS * ns.LevelUpSkipped.ROW_H + ns.LevelUpSkipped.PAD
check("the window stops growing", Win():GetHeight() == most, tostring(Win():GetHeight()))
check("and keeps every row to scroll", #ns.LevelUpSkipped.list.data == 21)

ns.HideMenu.Open = realOpen
suite.done()

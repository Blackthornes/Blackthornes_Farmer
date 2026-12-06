-- Bring Back for Grind to 60 skips (the owner said build it as mocked up,
-- 2026-12-06). Skips are saved now, so each needs a way back: a right-click
-- on a row lists "Skipped:" and each skipped mob or zone with Bring Back.
--
-- What must hold:
--   1. Nothing skipped: the menu is Take Me There and Skip, as before.
--   2. A skipped mob here shows under "Skipped:" with Bring Back; the
--      heading does nothing when clicked.
--   3. Bring Back puts the mob back in the rows and off the save.
--   4. A skipped zone shows too, and comes back to the Go To list.
--   5. Only this zone's mobs; a long list stops at the menu's longest.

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

-- 1. Nothing skipped ----------------------------------------------------------
local view = LevelUp:View(true)
LevelUp:RowMenu(view.rows[1])
check("nothing skipped: Take Me There and Skip", Texts() == L["Take Me There"] .. "," .. L["Skip"], Texts())

-- 2. A skipped mob -------------------------------------------------------------
LevelUp:Skip("Bb Wolf", ZONE)
view = LevelUp:View(true)
LevelUp:RowMenu(view.rows[1])
check("the skipped mob under Skipped:", Texts() == table.concat({ L["Take Me There"], L["Skip"], L["Skipped:"], "Bb Wolf" }, ","), Texts())
check("the heading is grey and no choice", opened.items[3].kind == "head" and opened.items[3].run == nil)
check("the mob line says Bring Back", opened.items[4].back == L["Bring Back"])
check("the menu is as long as its lines", opened.most == 4)

-- 3. Bring Back ------------------------------------------------------------------
opened.items[4].run()
view = LevelUp:View(true)
check("Bring Back puts it back in the rows", Names(view.rows):find("Bb Wolf", 1, true), Names(view.rows))
local me = "Player-1-" .. tostring(_G.UnitName("player"))
local mine = ns.db.levelUpSkips and ns.db.levelUpSkips[me]
check("and off the save", mine and (mine.mobs[ZONE] == nil or mine.mobs[ZONE]["Bb Wolf"] == nil))
check("Bring Back on something not skipped does nothing", LevelUp:BringBack("Bb Wolf", ZONE) == false)

-- 4. A skipped zone ----------------------------------------------------------------
mine.zones["Bb Other Vale"] = true
LevelUp.kept = nil
view = LevelUp:View(true)
LevelUp:RowMenu(view.rows[1])
check("a skipped zone shows too", Texts():find("Bb Other Vale", 1, true) and opened.items[4].back == L["Bring Back"], Texts())
opened.items[4].run()
check("and comes back", LevelUp.ZoneSkipped("Bb Other Vale") == false)

-- 5. Only this zone's mobs, and a long list stops ------------------------------
mine.mobs["Bb Somewhere Else"] = { ["Bb Faraway Cat"] = true }
for i = 1, 12 do
    mine.mobs[ZONE] = mine.mobs[ZONE] or {}
    mine.mobs[ZONE]["Bb Ghost " .. string.format("%02d", i)] = true
end
LevelUp.kept = nil
view = LevelUp:View(true)
LevelUp:RowMenu(view.rows[1])
check("another zone's mob is not listed", not Texts():find("Bb Faraway Cat", 1, true), Texts())
check("a long list stops at the menu's longest", #opened.items == ns.HideMenu.LONGEST and opened.most == ns.HideMenu.LONGEST,
    tostring(#opened.items))

-- The real menu draws them -------------------------------------------------------
ns.HideMenu.Open = realOpen
local brought
check("the menu opens with a heading and a Bring Back line", ns.HideMenu:Open({
    { kind = "action", text = L["Skip"], run = function() end },
    { kind = "head", text = L["Skipped:"] },
    { kind = "action", text = "Bb Wolf", back = L["Bring Back"], run = function() brought = true end },
}, 3) == true)
local lines = ns.HideMenu.frame.lines
check("the heading line", lines[2].label:GetText() == L["Skipped:"])
check("Bring Back at the right", lines[3].back:GetText() == L["Bring Back"] and lines[3].back:IsShown())
check("no Bring Back on a plain line", not lines[1].back:IsShown())
-- The fake game runs timers at once, so show the menu again first.
ns.HideMenu.frame:Show()
ns.HideMenu:Pick(lines[2].choice)
check("clicking the heading keeps the menu", ns.HideMenu.frame:IsShown())
ns.HideMenu:Pick(lines[3].choice)
check("clicking the line brings it back", brought == true)
check("an old menu still stops at four lines", ns.HideMenu:Open({
    { kind = "action", text = "1", run = function() end }, { kind = "action", text = "2", run = function() end },
    { kind = "action", text = "3", run = function() end }, { kind = "action", text = "4", run = function() end },
    { kind = "action", text = "5", run = function() end } }) and not lines[5]:IsShown())

suite.done()

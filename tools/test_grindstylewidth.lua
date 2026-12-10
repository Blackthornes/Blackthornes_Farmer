-- The Grind Style menu's words were cut off on the Grind to 60 mini panel
-- (the owner's report, 2026-12-10): the box showed "New M..." and the open
-- list "New Mo...", "Gold Per...", "Fastest L...".
--
-- What must hold:
--   1. A drop-down's open list is wide enough for its longest option, even
--      when its box is narrower, and keeps the box's left edge.
--   2. Near the screen's right edge it keeps the box's right edge instead.
--   3. A list that fits its box stays the box's width, as before.
--   4. The mini panel's menu is as wide as the longest style's name; on a
--      panel too narrow for both, the title steps aside while the menu shows.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("grindstylewidth")
local check = suite.check

local ns = env.Load({ ui = true })
local Widgets, Theme = ns.Widgets, ns.Theme

-- 1. A list wider than its box ---------------------------------------------------
local parent = CreateFrame("Frame", nil, UIParent)
local long = "Nouveaux monstres d'abord"
local dropdown = Widgets.CreateDropdown(parent, {
    { text = "Short", value = 1 },
    { text = long, value = 2 },
}, function() end, { width = 60 })
dropdown._width, dropdown._left, dropdown._top = 60, 100, 800
UIParent._right = 3840
local need = math.ceil(Theme.TextWidth("small", long)) + 16
dropdown:Toggle()
local menu = dropdown.menu
local function Width(f)
    local w = rawget(f, "_width")
    return type(w) == "number" and w or nil
end
check("the list is wide enough for the longest option",
    (Width(menu) or 0) >= need, tostring(rawget(menu, "_width")) .. " < " .. need)
local point = rawget(menu, "_point") or {}
check("it keeps the box's left edge", point[1] == "TOPLEFT" and point[2] == dropdown and point[3] == "BOTTOMLEFT",
    tostring(point[1]))
dropdown:Toggle()

-- 2. Near the right edge ---------------------------------------------------------
dropdown._left = 3800
dropdown:Toggle()
point = rawget(menu, "_point") or {}
check("near the right edge it keeps the box's right edge", point[1] == "TOPRIGHT" and point[3] == "BOTTOMRIGHT",
    tostring(point[1]))
dropdown:Toggle()

-- 3. A list that fits ------------------------------------------------------------
local roomy = Widgets.CreateDropdown(parent, { { text = "One", value = 1 } }, function() end, { width = 140 })
roomy._width, roomy._left, roomy._top = 140, 100, 800
menu = roomy.menu
roomy:Toggle()
point = rawget(menu, "_point") or {}
check("a list that fits follows the box's width", Width(menu) == nil and point[1] == "TOPRIGHT"
    and point[3] == "BOTTOMRIGHT", tostring(point[1]))
roomy:Toggle()

-- 4. The mini panel --------------------------------------------------------------
local LevelUp, Mini, View = ns.LevelUp, ns.LevelUpMini, ns.LevelUpView
_G.UnitLevel = function() return 20 end
LevelUp:SetMini(true)
Mini:Refresh()
local frame = Mini.frame
frame._left, frame._top = 100, 800
check("the mini panel is open", frame and frame:IsShown())

frame:SetWidth(Mini.WIDTH)
Mini:PaintStyle()
local style = Mini.style
style:Show()
style:SetAlpha(1) -- the mouse on the panel
Mini:PaintStyle()
check("the menu is as wide as the longest style", style:GetWidth() >= View.StyleMenuWidth(),
    style:GetWidth() .. " < " .. View.StyleMenuWidth())
local cramped = Mini.cramped
check("at the first width the title steps aside while the menu shows",
    not cramped or not Mini.title:IsShown(), tostring(cramped))
style:SetAlpha(0)
check("the title comes back when the menu hides", Mini.title:IsShown())
style:SetAlpha(1)

frame:SetWidth(Mini.MAX_WIDTH)
Mini:PaintStyle()
check("a wide panel shows the title and the menu", Mini.title:IsShown() and style:GetWidth() == View.StyleMenuWidth())

suite.done()

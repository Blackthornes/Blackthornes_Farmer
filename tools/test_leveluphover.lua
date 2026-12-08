-- A Grind to 60 row under the mouse keeps its hover light (bug pass,
-- 2026-12-08). Hovering a row on the Grind tab's Grind to 60 view lays the
-- click to target button over it (UI/ZoneBoardTarget.lua). The row then
-- loses the mouse to the button and its glassHover and gold edge faded out,
-- so the row under the mouse looked like every other row. The Zone Board
-- and the mini panel light their row again through their host's Stripe;
-- the Grind tab's view had none.
--
-- What must hold:
--   1. Hover a row: the button lies over it and the row is lit.
--   2. The mouse goes onto the button (the row's OnLeave, then the
--      button's OnEnter): the row stays lit, glassHover and gold edge.
--   3. A redraw while the mouse is on the button keeps it lit.
--   4. The mouse leaves the button: the row goes dark.
--   5. The lead line, handed in the same way, raises nothing.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("leveluphover")
local check = suite.check

local ns = env.Load({ ui = true })
local LevelUp, Motion, Target = ns.LevelUp, ns.Motion, ns.ZoneBoardTarget

local ZONE = "Hover Vale"
env.world.zone = ZONE
_G.UnitLevel = function() return 20 end
for i, name in ipairs({ "Hv Wolf", "Hv Spider", "Hv Bear" }) do
    ns.DB:RegisterItem({ name = name .. " Bit", id = 99600 + i, category = "misc",
        sources = { { name = name, zone = ZONE, location = "Here", minLevel = 19 + i, maxLevel = 20 + i,
            chance = 10, coords = { 30 + i * 10, 40 }, provenance = "forever" } } })
end
LevelUp.Measure = function() return 100, 0 end

ns.UI:ShowTab("grind")
ns.Grinding:SetGives("levelup")
ns.GrindingUI:Render(true)
local View = ns.LevelUpView
local row = View.list.rows[1]
check("the view shows a mob row", row and row.data and row.data.name and not row.data.away)

-- Laid out on screen, as the game would; no eye on these rows.
row._left = 100
row.GetBottom = function() return 300 end
row.GetWidth = function() return 600 end
row.GetHeight = function() return 30 end
row.eye = false

local function Lit()
    return row.highlight:GetAlpha() == 1 and row.edge:GetAlpha() == 1
end
local function Dark()
    return row.highlight:GetAlpha() == 0 and row.edge:GetAlpha() == 0
end

-- 1.
row:GetScript("OnEnter")(row)
Motion:FinishAll()
local button = Target.button
check("hovering a row lays the button over it", button and button:IsShown() and Target.row == row)
check("and lights the row", Lit())

-- 2.
local ok, err = pcall(function()
    row:GetScript("OnLeave")(row)
    button:GetScript("OnEnter")(button)
end)
check("the mouse onto the button raises nothing", ok, tostring(err))
Motion:FinishAll()
check("the row under the button stays lit", Lit(),
    tostring(row.highlight:GetAlpha()) .. " " .. tostring(row.edge:GetAlpha()))

-- 3.
View:Draw()
Motion:FinishAll()
check("a redraw keeps it lit", Lit(), tostring(row.highlight:GetAlpha()))

-- 4.
button:GetScript("OnLeave")(button)
Motion:FinishAll()
check("off the button the row goes dark", Dark(), tostring(row.highlight:GetAlpha()))

-- 5.
local lead = View.lead
ok, err = pcall(function()
    Target.row = lead
    lead.hover = true
    View.host.Stripe(lead)
    lead.hover = nil
    View.host.Stripe(lead)
end)
check("the lead line raises nothing", ok, tostring(err))

suite.done()

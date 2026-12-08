-- The Grind to 60 mini panel's lead line under the mouse (a player's
-- report, 2026-12-07): moving the mouse over the lead line raised
-- "attempt to perform arithmetic on a nil value" in LevelUpMini.Stripe,
-- reached from the click to target hover (UI/ZoneBoardTarget.lua). The
-- lead line has no place in the list (no `index`), only the rows do.
--
-- What must hold:
--   1. Hover on and off the lead line, through the click to target button,
--      raises nothing.
--   2. The lead line keeps its picked look (glassActive, gold edge) after.
--   3. A row still gets glassHover under the mouse and its glass back after.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupminilead")
local check = suite.check

local ns = env.Load({ ui = true })
-- Boxed picked: these checks are of the boxed look (borderless is
-- the Zone Board's and mini panel's own, tools/test_borderlesspanels.lua).
ns.db.panelStyle = "boxed"
local LevelUp, Mini, Target = ns.LevelUp, ns.LevelUpMini, ns.ZoneBoardTarget
check("the mini panel and click to target load", LevelUp and Mini and Target)

_G.UnitLevel = function() return 20 end
LevelUp:SetMini(true)
Mini:Refresh()
local lead = rawget(Mini, "lead")
check("the mini panel has a lead line", lead ~= nil)

-- The fake game hands back a stub for a key it doesn't know; the game
-- hands back nil. Make the lead line's index really missing.
rawset(lead, "index", nil)
local meta = getmetatable(lead)
local stubIndex = meta.__index
meta.__index = function(self, key)
    if key == "index" or key == "hover" then return nil end
    return stubIndex(self, key)
end
check("the lead line has no index", lead.index == nil)

local seen
local stripe = lead.stripe
local setColor = stripe.SetColorTexture
stripe.SetColorTexture = function(self, r, g, b, a)
    seen = { r, g, b, a }
    return setColor(self, r, g, b, a)
end
local function Same(key)
    local r, g, b, a = ns.Theme.Unpack(key)
    return seen and seen[1] == r and seen[2] == g and seen[3] == b and seen[4] == a
end

-- 1. Hover on and off, as the click to target button does ------------------------
check("the lead line hands hover to the mini panel", lead.targetHost == Mini.host)
local ok, err = pcall(function()
    lead.hover = true
    Mini.host.Stripe(lead)
end)
check("hover on the lead line raises nothing", ok, tostring(err))
check("under the mouse the lead keeps its picked glass", Same("glassActive"))
check("and its gold edge", lead.edge:IsShown())

ok, err = pcall(function()
    Target.tipRow = lead
    Target:HideTip()
end)
check("hover off the lead line raises nothing", ok, tostring(err))
check("the lead line keeps its picked glass", Same("glassActive"))
check("and its gold edge", lead.edge:IsShown())

-- 3. Rows still light up -----------------------------------------------------------
local row = Mini.rows and Mini.rows[1]
check("the mini panel has rows", row ~= nil)
if row then
    row.hover = true
    Mini.host.Stripe(row)
    check("a row shows its gold edge under the mouse", row.edge:IsShown())
    row.hover = false -- the fake game turns a nil key into a stub
    Mini.host.Stripe(row)
    check("and hides it after", not row.edge:IsShown())
end

suite.done()

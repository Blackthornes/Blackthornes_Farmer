-- The mouse over the Fishing window must not hide what it shows (a player's
-- report, 2026-12-03: the Caught, Total and Gold an Hour strip went blank
-- under the mouse, leaving an empty bar).
--
-- The game draws a texture on the HIGHLIGHT layer above every other layer,
-- labels too. A solid hover color there covers the words. So:
--   1. Nothing on the strip or a lure row is a solid color on HIGHLIGHT.
--   2. The hover light shows under the mouse and goes when it leaves, drawn
--      below the labels (BACKGROUND or BORDER), with the gold edge kept.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("fishinghover")

local ns = env.Load({ ui = true })

-- Textures that remember their layer and color.
local realCreate = _G.CreateFrame
_G.CreateFrame = function(...)
    local frame = realCreate(...)
    frame._textures = {}
    function frame:CreateTexture(_, layer)
        local tex = env.Stub()
        tex._layer = layer or "ARTWORK"
        tex._shown = true
        function tex:SetColorTexture(r, g, b, a) self._alpha = a or 1 end
        self._textures[#self._textures + 1] = tex
        return tex
    end
    return frame
end

local BELOW_WORDS = { BACKGROUND = true, BORDER = true, ARTWORK = true }

local function Covers(frame)
    for _, tex in ipairs(frame._textures or {}) do
        if tex._layer == "HIGHLIGHT" and (rawget(tex, "_alpha") or 0) > 0.5 then return true end
    end
    return false
end

local function Lit(frame)
    local lit = 0
    for _, tex in ipairs(frame._textures or {}) do
        if rawget(tex, "_shown") and rawget(tex, "_hover") then lit = lit + 1 end
    end
    return lit
end

-- 1 and 2: the strip under Cast and Add Lure.
local Panel = ns.FishingPanel
local parent = CreateFrame("Frame")
local strip = Panel:BuildStrip(parent)
suite.check("the strip has no solid color over its words", not Covers(strip))
suite.check("the strip has a hover light", strip.hoverLight ~= nil)
if strip.hoverLight then
    strip.hoverLight._hover = true
    suite.check("the hover light sits under the words",
        BELOW_WORDS[strip.hoverLight._layer] == true)
    suite.check("no light before the mouse comes", Lit(strip) == 0)
    strip:GetScript("OnEnter")(strip)
    suite.check("the light shows under the mouse", Lit(strip) == 1)
    strip:GetScript("OnLeave")(strip)
    suite.check("the light goes when the mouse leaves", Lit(strip) == 0)
end

-- 1 and 2: a row of the lure list.
local Bar = ns.FishingBar
local row = Bar:Row(1)
rawset(row, "data", false) -- an empty row: no tooltip to show
suite.check("a lure row has no solid color over its words", not Covers(row))
suite.check("a lure row has a hover light", row.hoverLight ~= nil)
if row.hoverLight then
    row.hoverLight._hover = true
    if row.hoverEdge then row.hoverEdge._hover = true end
    suite.check("the row's light sits under the words",
        BELOW_WORDS[row.hoverLight._layer] == true)
    suite.check("no row light before the mouse comes", Lit(row) == 0)
    row:GetScript("OnEnter")(row)
    suite.check("the row lights with its gold edge under the mouse", Lit(row) == 2)
    row:GetScript("OnLeave")(row)
    suite.check("the row light goes when the mouse leaves", Lit(row) == 0)
end

_G.CreateFrame = realCreate
suite.done()

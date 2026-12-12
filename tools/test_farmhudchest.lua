-- A chest on the Farm HUD has a color of its own.
--
-- Chest pins joined the gathered spots with Lockboxes (2026-12-10), but
-- the Farm HUD had no color for them, so a chest's dot was drawn in the
-- herbs' green and read as a herb.
--
-- What must hold:
--   1. A chest's dot is not a herb's, an ore's or a fish's color.
--   2. It is the Theme's pale gold, so no new color is made up here.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("farmhudchest")

local ns = env.Load({ ui = true })
local Gathering, FarmHUD, Theme = ns.Gathering, ns.FarmHUD, ns.Theme

_G.time = function() return 1000000 end
_G.C_Map.GetMapWorldSize = function(mapID)
    if mapID == 37 then return 3000, 2000 end
    return nil
end
_G.IsInInstance = function() return false end
_G.InCombatLockdown = function() return false end
_G.GetPlayerFacing = function() return 0 end

ns.MapMarkers.ReadKnown = function() return { Herbalism = true, Lockpicking = true } end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

env.world.mapID = 37
env.world.position = { 0.45, 0.68 }

-- A chest 100 yards east and a herb 50 yards north.
Gathering:AddSpot(37, 0.45 + 100 / 3000, 0.68, "Battered Footlocker", "chest")
Gathering:AddSpot(37, 0.45, 0.68 - 50 / 2000, "Silverleaf", "herb")

FarmHUD:SetOn(true)
local frame = FarmHUD.frame

-- The fake game keeps no vertex colors, so each dot notes its own and the
-- ring is drawn again.
for _, dot in ipairs(frame.dots) do
    dot.SetVertexColor = function(self, r, g, b) self._vertex = { r, g, b } end
end
FarmHUD.key = nil
FarmHUD:Draw()

local byX = {}
for _, dot in ipairs(frame.dots) do
    if dot:IsShown() then byX[#byX + 1] = dot end
end
table.sort(byX, function(a, b) return a._point[4] < b._point[4] end)
suite.check("both dots are drawn", #byX == 2, #byX)
local herb, chest = byX[1], byX[2]

local function Same(dot, color)
    local r, g, b = dot._vertex[1], dot._vertex[2], dot._vertex[3]
    return math.abs(r - color[1]) < 0.001 and math.abs(g - color[2]) < 0.001
        and math.abs(b - color[3]) < 0.001
end

suite.check("the herb is the herbs' green", Same(herb, FarmHUD.COLORS.herb))
suite.check("the chest is not green", not Same(chest, FarmHUD.COLORS.herb))
suite.check("nor an ore's or a fish's color",
    not Same(chest, FarmHUD.COLORS.ore) and not Same(chest, FarmHUD.COLORS.fish))
suite.check("it is the Theme's pale gold", Same(chest, Theme.colors.gilt))
suite.check("the color table names it", FarmHUD.COLORS.chest == Theme.colors.gilt)

suite.done()

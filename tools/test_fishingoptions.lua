-- Fishing options (a player's ask, 2026-12-09):
--
-- What must hold:
--   1. The Cast plaque shows what the game adds on top of the Fishing
--      skill ("Fishing 150 +100 / 300"), as the skill line's bonus says;
--      when the client won't say, the lure on the pole counts. No bonus,
--      the line stays as it was.
--   2. "See-Through Window:" (`fishingBarBare`) starts off. On, the box
--      goes, the name turns the game's yellow, and the gems and size grip
--      show only under the mouse; off, it all comes back.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("fishingoptions")

local ns = env.Load({ ui = true })
local realCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
    local frame = realCreate(kind, name, parent, template)
    if type(name) == "string" and name:find("^BlackthornesFarmerFishing") then
        frame._attrs = {}
        frame.SetAttribute = function(self, key, value) self._attrs[key] = value end
        frame.GetAttribute = function(self, key) return self._attrs[key] end
    end
    return frame
end

local held = 6256
local lure = { false }
local bonus = 0
local lines = function() return 1 end
_G.GetInventoryItemID = function(_, slot) if slot == 16 then return held end end
_G.C_Item = _G.C_Item or {}
_G.C_Item.GetItemInfoInstant = function(id)
    if id == 6256 then return id, "Weapon", "Fishing Pole", "INVTYPE_2HWEAPON", 132932, 2, 20 end
    return id, "Trade Goods", "Parts", "", 134400, 7, 1
end
_G.C_Item.GetItemCount = function() return 0 end
local unpackAll = table.unpack or unpack
_G.GetWeaponEnchantInfo = function() return unpackAll(lure) end
_G.InCombatLockdown = function() return false end
_G.GetProfessions = nil
_G.GetNumSkillLines = function() return lines() end
_G.GetSkillLineInfo = function(index)
    if index == 1 then return "Fishing", false, false, 150, 0, bonus, 300 end
end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
local handler = _G.BlackthornesFarmerEventFrame:GetScript("OnEvent")
local function Fire(event, ...) handler(_G.BlackthornesFarmerEventFrame, event, ...) end

local Bar = ns.FishingBar
Bar:SetEnabled(true)
Fire("PLAYER_EQUIPMENT_CHANGED")
local function Second()
    Bar:DrawLines()
    local cast = Bar.cast
    return cast and cast.second and cast.second:GetText()
end

-- 1.
suite.check("frame shows", Bar.frame and Bar.frame:IsShown())
suite.check("no bonus: line as before", Second() == "Fishing 150 / 300", tostring(Second()))
bonus = 100
suite.check("bonus from the skill line", Second() == "Fishing 150 +100 / 300", tostring(Second()))
bonus = 125
Fire("SKILL_LINES_CHANGED")
suite.check("lure, pole and food together", Second() == "Fishing 150 +125 / 300", tostring(Second()))
-- The client won't say the bonus: the lure on the pole counts.
bonus = nil
lure = { true, 600000, 0, 265 }
suite.check("no bonus read: the lure counts", Second() == "Fishing 150 +75 / 300", tostring(Second()))
lure = { false }
suite.check("no bonus read, no lure: line as before", Second() == "Fishing 150 / 300", tostring(Second()))
suite.check("SkillLine with no skill is nil", Bar.SkillLine(nil, 300, 50) == nil)

-- 2.
local Style = ns.PanelStyle
local close = Bar.trim and rawget(Bar.trim, "closeButton")
local panel = Style.panels.fishing
local function BoxShown()
    local shown = 0
    for _, texture in ipairs(panel and panel.chrome or {}) do
        if texture:IsShown() then shown = shown + 1 end
    end
    return shown
end
-- The fake frame keeps no regions: stand in a piece of the box, showing
-- as on screen.
if panel then table.insert(panel.chrome, env.Stub({ _shown = true })) end
local boxed = BoxShown()
suite.check("See-Through Window starts off", ns.db.fishingBarBare == nil and not Bar.Bare())
suite.check("boxed: the box shows", boxed > 0, tostring(boxed))
Bar:SetBare(true)
suite.check("on: saved", ns.db.fishingBarBare == true and Bar.Bare())
suite.check("on: the box goes", BoxShown() == 0, tostring(BoxShown()))
suite.check("on: the gems wait for the mouse", close == nil or close:GetAlpha() == 0,
    close and tostring(close:GetAlpha()))
suite.check("on: the yellow line shows", panel and panel.line:IsShown())
suite.check("Panel Style leaves it alone", Style:IsBare("fishing") and (Style:Set("boxed") or true) and Style:IsBare("fishing"))
Bar:SetBare(false)
suite.check("off: the box is back", BoxShown() == boxed)
suite.check("off: gems back", close == nil or close:GetAlpha() == 1)
suite.check("off: line gone", panel and not panel.line:IsShown())
Style:Set("quest")
suite.check("Borderless Panel Style doesn't make it bare", not Bar.Bare())

suite.done()

-- The round See-Through button on Kills & Loot's title bar (the owner
-- asked, 2026-12-06), the same one as on the Grind to 60 mini panel.
--
-- What matters: it sits on the title bar left of the fold gem, with the
-- Open button left of it; a click turns see-through on and off through the
-- same saved key as Settings (`trackerSeeThrough`), keeping the level
-- picked; its half face lights while on; and a change from Settings or the
-- command lights it too.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("seethroughbutton")

local ns = env.Load({ ui = true })
local TUI = ns.TrackerUI

TUI:OnEnable()
TUI:Build()

local round = TUI.seeThroughRound
suite.check("the panel has the round button", round ~= nil)
suite.check("it sits on the title bar", round:GetParent() == TUI.header)
local point, anchor = round:GetPoint(1)
suite.check("left of the fold gem", point == "RIGHT" and anchor == TUI.gems.fold, tostring(point))
suite.check("the Open button goes left of it", TUI.openAnchor == round)
suite.check("off at first, as the panel always was", ns.db.trackerSeeThrough == false and round.on == false)

ns.db.trackerSeeThroughLevel = 3
local refreshed = 0
ns.SettingsUI = ns.SettingsUI or {}
local oldRefresh = ns.SettingsUI.Refresh
ns.SettingsUI.Refresh = function() refreshed = refreshed + 1 end

round:GetScript("OnClick")(round)
suite.check("a click turns see-through on", ns.db.trackerSeeThrough == true and TUI:SeeThroughOn())
suite.check("its half face lights", round.on == true)
suite.check("the level picked stays", ns.db.trackerSeeThroughLevel == 3)
suite.check("an open Settings page follows", refreshed == 1)

round:GetScript("OnClick")(round)
suite.check("a second click turns it off", ns.db.trackerSeeThrough == false and round.on == false)
suite.check("and the level still stays", ns.db.trackerSeeThroughLevel == 3)

TUI:SetSeeThrough(true)
suite.check("Settings or the command lights it too", round.on == true)
TUI:SetSeeThrough(false)
suite.check("and puts it out", round.on == false)

suite.check("Like Quest List shows it with the other buttons under the mouse", (function()
    local gems = TUI.gems
    for _, b in ipairs({ gems.fold, gems.close, round }) do if not b then return false end end
    return true
end)())

local tip = {}
local oldTip = GameTooltip
GameTooltip = { SetOwner = function() end, Show = function() end, Hide = function() end,
    AddLine = function(_, text) tip[#tip + 1] = text end }
round:GetScript("OnEnter")(round)
suite.check("its hover says the same words as Grind to 60's", tip[1] == ns.L["See-Through:"] and #tip == 1, tip[1])
round:GetScript("OnLeave")(round)
GameTooltip = oldTip
ns.SettingsUI.Refresh = oldRefresh

suite.done()

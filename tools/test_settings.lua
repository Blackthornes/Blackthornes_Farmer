-- The settings window.
--
-- What matters is that every way in opens it, that each control changes the
-- same saved value its chat command does, that the page shows what is saved
-- rather than what it last drew, and that nothing on it can delete data.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settings")

local ns = env.Load({ ui = true })
local UI, SettingsUI = ns.UI, ns.SettingsUI

suite.check("the module is loaded", SettingsUI ~= nil)

-- A client with retail's Settings API, recording what is registered.
local registered = {}
_G.Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
        return { panel = panel, name = name }
    end,
    RegisterAddOnCategory = function(category)
        registered[#registered + 1] = category
    end,
}

-- PLAYER_LOGIN, as the client runs it.
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

--------------------------------------------------------------------------------
-- Ways in: every one opens the one Settings window on Farmer's pages
--------------------------------------------------------------------------------

local Window = ns.OneSettings.Window
suite.check("it starts closed", not SettingsUI:IsShown())

ns.HandleSlash("settings")
suite.check("/farm settings opens it", SettingsUI:IsShown() and Window.addon == "farmer")

ns.HandleSlash("settings")
suite.check("typing it again closes it", not SettingsUI:IsShown())

ns.HandleSlash("options")
suite.check("/farm options is the same command", SettingsUI:IsShown())
SettingsUI:Hide()

-- The aliases are not printed as separate lines in /farm help.
local listed = {}
for _, name in ipairs(ns.commandOrder) do listed[name] = true end
suite.check("help lists settings", listed.settings)
suite.check("help does not repeat it as options", not listed.options)

local click = UI.minimapButton:GetScript("OnClick")
click(UI.minimapButton, "RightButton")
suite.check("right-clicking the minimap button opens it", SettingsUI:IsShown())
suite.check("and does not open the search window", not (UI.frame and UI.frame:IsShown()))
click(UI.minimapButton, "RightButton")
suite.check("right-clicking again closes it", not SettingsUI:IsShown())

click(UI.minimapButton, "LeftButton")
suite.check("left-click still opens the search window", UI.frame:IsShown())
UI:Hide()

UI:ShowTab("settings")
suite.check("the window's Settings tab opens it", SettingsUI:IsShown())
SettingsUI:Hide()

suite.check("it is in the game's AddOns options", #registered == 1, #registered)
suite.check("under the addon's name",
    registered[1] and registered[1].name == "Blackthornes Farmer")

--------------------------------------------------------------------------------
-- Controls write what the commands write
--------------------------------------------------------------------------------

local L = ns.L
local function Control(page, label, addon)
    return (env.SettingsControl(ns, addon or "farmer", page, L[label]))
end
local Click = env.Click

-- The minimap button always shows (the owner, 2026-10-15): no row here.
suite.check("the minimap button shows", UI.minimapButton:IsShown())

Click(Control("tally", "Kills in Chat:"))
suite.check("Kills in Chat writes the /farm report setting", ns.db.trackerReport == true)

local show
for _, frame in ipairs(env.Descendants(select(2, env.SettingsControl(ns, "farmer", "panels", L["Kills & Loot"])))) do
    if rawget(frame, "isSwitch") then show = frame end
end
Click(show)
suite.check("the Kills & Loot switch writes the /farm tracker setting", ns.db.trackerHidden == true)
Click(show)
suite.check("and back", ns.db.trackerHidden == false)

-- Mark Size on the Map page (the owner said build it, 2026-11-17).
local mark = Control("map", "Mark Size:")
suite.check("Mark Size shows Normal", mark and mark:GetValue() == "normal", tostring(mark and mark:GetValue()))
mark.choose("small")
suite.check("picking Small writes the /farm markers size setting", ns.db.markerSize == "small")
ns.HandleSlash("markers size large")
suite.check("and the row follows the command", Control("map", "Mark Size:"):GetValue() == "large")
Control("map", "Mark Size:").choose("normal")
suite.check("Normal saves nothing", ns.db.markerSize == nil)

-- Debug and the checks are typed only (the owner, 2026-10-23).
ns.HandleSlash("debug")
suite.check("/farm debug turns debug output on", ns.db.debug == true)
ns.HandleSlash("debug off")
suite.check("and /farm debug off turns it off", ns.db.debug == false)
local helpListsDebug = false
for _, name in ipairs(ns.commandOrder) do
    if name == "debug" then helpListsDebug = true end
end
suite.check("help does not list it", not helpListsDebug)

suite.check("the Sister Addons switch starts on", Control("whatsnew", "Sister Addons:", "all"):GetChecked())
Click(Control("whatsnew", "Sister Addons:", "all"))
suite.check("turning it off turns the note off", ns.db.sisterNote == false)
Click(Control("whatsnew", "Sister Addons:", "all"))
suite.check("and on again turns it back on", ns.db.sisterNote == true)

-- Recording.
suite.check("recording starts on", ns.Harvest.enabled and Control("loot", "Record Drops:"):GetChecked())
Click(Control("loot", "Record Drops:"))
suite.check("turning it off pauses recording", ns.Harvest.enabled == false)
suite.check("and remembers that for next login", ns.db.harvestPaused == true)

env.Loot(ns, { name = "Dalaran Apprentice", level = 22, guid = "paused-1" },
    { { name = "Wool Cloth", id = 2592 } })
suite.check("a paused recorder records nothing", ns.Harvest:CountCorpses() == 0,
    ns.Harvest:CountCorpses())

Click(Control("loot", "Record Drops:"))
suite.check("turning it on resumes", ns.Harvest.enabled and ns.db.harvestPaused == false)

Click(Control("sounds", "Drop Rates Unlocked:", "all"))
suite.check("the fanfare switch writes the /farm celebrate setting", ns.db.trackerCelebrate == false)
Click(Control("sounds", "Drop Rates Unlocked:", "all"))
suite.check("and back", ns.db.trackerCelebrate == true)

Click(Control("goals", "Count the Bank:"))
suite.check("the bank switch writes the /farm goal bank setting", ns.Goals:CountsBank() == true)
Click(Control("goals", "Count the Bank:"))
suite.check("and back", ns.Goals:CountsBank() == false)

-- Each command a player can type is reached from the page: by a button
-- above, a control that writes the same setting, or the window itself.
local covered = {
    settings = true, tracker = true, worlddrops = true, report = true, celebrate = true,
    raresound = true, voice = true, timer = true, effects = true, markers = true, heat = true, tooltip = true, killcount = true, sparkle = true, lootbeacon = true, questcount = true, plates = true, numbers = true,
    seethrough = true, transparent = true, arrow = true, openbutton = true, fishbar = true, fishpanel = true, grind = true, trash = true, opennote = true, bagsfull = true, mute = true, export = true, sisters = true, skinning = true, hide = true, unhide = true, route = true,
    farms = true, ["repeat"] = true, hud = true,
    -- The Skipped window opens from Grind to 60's own menus (Show Skipped).
    skipped = true,
}
-- Run by buttons on the pages.
for _, command in ipairs({ "rankings", "loot", "goals", "arrow", "share", "give", "take", "hidden",
    "whatsnew", "rankup", "xpbar", "topfarm", "lootfeed", "move", "routewindow", "zone", "charts",
    "killgoal", "windows" }) do
    covered[command] = true
end
-- Chat-only commands are typed only (the owner, 2026-10-15): the ones that
-- just list things in chat have no button here.
local chatOnly = {
    kills = true, value = true, fishing = true, where = true, goal = true,
    help = true, chat = true, stats = true, data = true, list = true,
    -- The checks too (the owner, 2026-10-23).
    harvest = true, gathering = true,
}
local missing = {}
for _, name in ipairs(ns.commandOrder) do
    if not covered[name] and not chatOnly[name] then missing[#missing + 1] = name end
end
suite.check("the minimap command is gone", not (function()
    for _, name in ipairs(ns.commandOrder) do
        if name == "minimap" then return true end
    end
end)())
suite.check("every /farm command has a button or control", #missing == 0, table.concat(missing, ", "))

--------------------------------------------------------------------------------
-- Sizes
--------------------------------------------------------------------------------

local scaled
UI:Build()
UI.frame.SetScale = function(_, value) scaled = value end

local function Stepper() return Control("panels", "Window Size:", "all") end
suite.check("the size starts at 100%", Stepper():GetValue() == 100, Stepper():GetValue())

Stepper().plus:GetScript("OnClick")(Stepper().plus)
suite.check("+ steps the size up", ns.db.windowScale == 110, ns.db.windowScale)
suite.check("and resizes the window", scaled and math.abs(scaled - 1.1) < 1e-9, scaled)

for _ = 1, 20 do Stepper().plus:GetScript("OnClick")(Stepper().plus) end
suite.check("it stops at the top of its range", ns.db.windowScale == 150, ns.db.windowScale)
for _ = 1, 20 do Stepper().minus:GetScript("OnClick")(Stepper().minus) end
suite.check("and at the bottom", ns.db.windowScale == (ns.Widgets.SIZE_MIN or 70), ns.db.windowScale)
for _ = 1, 20 do
    if ns.db.windowScale >= 100 then break end
    Stepper().plus:GetScript("OnClick")(Stepper().plus)
end
suite.check("back at 100%", ns.db.windowScale == 100, ns.db.windowScale)

-- The tally's saved spot is in its own, scaled units: a new size converts
-- it, so the panel stays where it is on screen rather than jumping.
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 1e-9 end
ns.db.trackerScale = 100
ns.db.trackerX, ns.db.trackerY = 9, -180
ns.db.trackerGroupX, ns.db.trackerGroupY = 270, 540
SettingsUI:ApplyTrackerScale(90)
suite.check("a bigger tally keeps its spot on screen",
    Near(ns.db.trackerX, 8.1) and Near(ns.db.trackerY, -162),
    tostring(ns.db.trackerX) .. ", " .. tostring(ns.db.trackerY))
suite.check("its spot for groups too",
    Near(ns.db.trackerGroupX, 243) and Near(ns.db.trackerGroupY, 486),
    tostring(ns.db.trackerGroupX) .. ", " .. tostring(ns.db.trackerGroupY))
ns.db.trackerGroupX, ns.db.trackerGroupY = nil, nil

-- At login the saved spot is already in the saved size's units.
ns.db.trackerX = 8
SettingsUI:ApplyTrackerScale()
suite.check("putting the size back at login leaves the spot alone", ns.db.trackerX == 8)

-- The search window the same way.
ns.db.x, ns.db.y = 110, 44
Stepper().plus:GetScript("OnClick")(Stepper().plus)
suite.check("a bigger search window keeps its spot on screen",
    ns.db.windowScale == 110 and Near(ns.db.x, 100) and Near(ns.db.y, 40),
    tostring(ns.db.x) .. ", " .. tostring(ns.db.y))
Stepper().minus:GetScript("OnClick")(Stepper().minus)
suite.check("and back", ns.db.windowScale == 100 and Near(ns.db.x, 110), tostring(ns.db.x))

-- Open, it is drawn again, so its columns fit the screen at the new size.
local render = UI.Render
local drawn = 0
UI.Render = function() drawn = drawn + 1 end
UI.frame:Show()
UI.tab = "search"
Stepper().plus:GetScript("OnClick")(Stepper().plus)
suite.check("an open search window is drawn again at its new size", drawn == 1, drawn)
UI.frame:Hide()
Stepper().minus:GetScript("OnClick")(Stepper().minus)
suite.check("a closed one waits until it opens", drawn == 1, drawn)
UI.Render = render

--------------------------------------------------------------------------------
-- The page follows the saved values
--------------------------------------------------------------------------------

ns.HandleSlash("report off")
suite.check("typing a command updates the page", Control("tally", "Kills in Chat:"):GetChecked() == false)
ns.HandleSlash("harvest off")
suite.check("/farm harvest off turns recording off", Control("loot", "Record Drops:"):GetChecked() == false)
suite.check("and is remembered", ns.db.harvestPaused == true)
ns.HandleSlash("harvest on")
suite.check("/farm harvest on turns it on", Control("loot", "Record Drops:"):GetChecked() == true)

--------------------------------------------------------------------------------
-- Positions
--------------------------------------------------------------------------------

ns.db.point, ns.db.x, ns.db.y = "TOPLEFT", 4000, -4000
ns.db.trackerPoint, ns.db.trackerX = "BOTTOM", 9999

SettingsUI:ResetPositions()

suite.check("the search window goes back", ns.db.point == ns.DEFAULTS.point
    and ns.db.x == ns.DEFAULTS.x and ns.db.y == ns.DEFAULTS.y)
suite.check("so does the tally", ns.db.trackerPoint == ns.DEFAULTS.trackerPoint
    and ns.db.trackerX == ns.DEFAULTS.trackerX)

-- Window Spots: Set Default runs every addon's reset through the shared
-- window, so /farm windows reset puts Farmer's own windows back too.
ns.db.point, ns.db.x, ns.db.y = "TOPLEFT", 4000, -4000
ns.HandleSlash("windows reset")
suite.check("/farm windows reset puts the windows back", ns.db.point == ns.DEFAULTS.point
    and ns.db.x == ns.DEFAULTS.x and ns.db.y == ns.DEFAULTS.y)

--------------------------------------------------------------------------------
-- Nothing here deletes data
--------------------------------------------------------------------------------

env.Loot(ns, { name = "Dalaran Apprentice", level = 22, guid = "kept-1" },
    { { name = "Wool Cloth", id = 2592 } })
local corpses = ns.Harvest:CountCorpses()
suite.check("recording works again", corpses == 1, corpses)

-- Every button and switch on Farmer's pages, pressed.
_G.C_Timer.After = function() end
for _, page in ipairs(ns.OneSettings.hub.entries.farmer.pages) do
    local _, rows = env.SettingsRows(ns, "farmer", page.key)
    for _, row in ipairs(rows) do
        for _, frame in ipairs(env.Descendants(row.frame)) do
            local onClick = frame.GetScript and frame:GetScript("OnClick")
            if onClick then pcall(onClick, frame, "LeftButton") end
        end
    end
end
suite.check("no control on the pages clears recorded loot",
    ns.Harvest:CountCorpses() == corpses, ns.Harvest:CountCorpses())

-- Mute All Sounds (2026-11-12): the switch and /farm mute write the same.
SettingsUI:SetMuteSounds(false)
local function Mute() return Control("sounds", "Mute All Sounds:", "all") end
suite.check("sounds start on", not ns.Muted() and not Mute():GetChecked())
Click(Mute())
suite.check("turning on Mute All Sounds quiets every sound", ns.Muted() and ns.db.muteSounds == true)
suite.check("and keeps when it was set", type(ns.db.muteSoundsAt) == "number")
suite.check("a muted sound is not played", ns.Tracker.PlayFile("x.ogg") == false)
ns.HandleSlash("mute off")
suite.check("/farm mute off brings them back", not ns.Muted() and ns.db.muteSounds == false)
suite.check("and the switch follows", not Mute():GetChecked())
ns.HandleSlash("mute")
suite.check("/farm mute alone flips it", ns.Muted())
ns.HandleSlash("mute off")

--------------------------------------------------------------------------------
-- A client without the options API
--------------------------------------------------------------------------------

_G.Settings = nil
_G.InterfaceOptions_AddCategory = nil
SettingsUI.optionsPanel = nil

local ok, result = pcall(SettingsUI.RegisterGameOptions, SettingsUI)
suite.check("no options API is not an error", ok, result)
suite.check("it just reports it was not registered", result == false)

_G.Settings = { RegisterCanvasLayoutCategory = function() error("nope") end,
    RegisterAddOnCategory = function() end }
SettingsUI.optionsPanel = nil
ok, result = pcall(SettingsUI.RegisterGameOptions, SettingsUI)
suite.check("an options API that raises is not an error either", ok and result == false, result)
_G.Settings = nil

suite.done()

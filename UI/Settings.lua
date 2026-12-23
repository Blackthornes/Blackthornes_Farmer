-- Blackthornes Farmer -- UI/Settings.lua
-- Farmer's settings live in the one Settings window (UI/OneSettings.lua,
-- the owner said build it, 2026-12-04). Farmer's pages are built at the end
-- of this file (OnePage). What else stays here: window sizes and spots,
-- Set Default (SETTING_KEYS), the game's AddOns options entry, the slash
-- commands, the choices every Blackthornes addon shares and the Join.

local _, ns = ...
local L = ns.L

local SettingsUI = ns.NewModule("SettingsUI")

local Theme = ns.Theme
local Widgets = ns.Widgets
local Util = ns.Util

local TITLE = "Blackthornes Farmer"

-- Old page names, and the page each one opens now. A page of its own
-- (tally, loot, map, goals) opens by its own key; the shared pages open
-- All Addons.
SettingsUI.OLD_PAGES = { windows = "panels", advanced = "panels", general = "panels", experimental = "tally",
    tooltips = "all", sounds = "all", sharing = "all", all = "all", about = "all" }

local function Percent(value)
    return ("%d%%"):format(value)
end

--------------------------------------------------------------------------------
-- Applying settings
--
-- Each of these is what one control does, kept apart from the control so the
-- tests can drive them and so a chat command could share them later.
--------------------------------------------------------------------------------

--- Saved spots are offsets in the window's own, scaled units, so a new size
--- would move it on screen. Changed from `from` percent to `to`, the keys
--- named are converted so the window's anchor stays where it is.
function SettingsUI.KeepSpot(keys, from, to)
    local db = ns.db
    if not (type(from) == "number" and type(to) == "number" and from > 0 and to > 0)
        or from == to then
        return
    end

    local ratio = from / to
    for _, key in ipairs(keys) do
        if type(db[key]) == "number" then db[key] = db[key] * ratio end
    end
end

--- `previous` is the size it had, when a player has just changed it; the
--- window then stays where it is on screen. Without it (at login) the saved
--- spot is already in the saved size's units.
function SettingsUI:ApplyWindowScale(previous)
    -- Converted even while the window is not built yet: it opens at the new size.
    if previous then SettingsUI.KeepSpot({ "x", "y" }, previous, ns.db.windowScale or 100) end

    -- Settings is the window's tab and wears its scale too.
    if self.frame then self.frame:SetScale((ns.db.windowScale or 100) / 100) end

    local UI = ns.UI
    if UI and UI.frame then
        UI.frame:SetScale((ns.db.windowScale or 100) / 100)
        if previous and UI.RestorePosition then UI:RestorePosition() end

        -- Its columns are capped to what fits on screen at its size: drawn
        -- again, or a bigger window runs off the edge until the next search.
        if previous and UI.frame:IsShown() then
            if UI.tab == "rankings" and ns.RankingsUI then
                pcall(ns.RankingsUI.Render, ns.RankingsUI)
            elseif UI.Render then
                pcall(UI.Render, UI)
            end
        end
    end
end

--- `previous` is the size it had, when a player has just changed it; the
--- panel then stays where it is on screen. Without it (at login) the saved
--- spot is already in the saved size's units.
function SettingsUI:ApplyTrackerScale(previous)
    local TrackerUI = ns.TrackerUI
    if not TrackerUI then return end

    -- The tally panel is built lazily on some versions of it; building it
    -- early is harmless (it starts hidden) and means the size is right the
    -- first time it appears.
    local frame = TrackerUI.frame or (TrackerUI.Build and TrackerUI:Build())
    if frame then
        -- The saved size, kept on the screen (TrackerUI:DrawnPercent).
        local percent = TrackerUI.DrawnPercent and TrackerUI:DrawnPercent() or (ns.db.trackerScale or 100)
        if previous then
            SettingsUI.KeepSpot({ "trackerX", "trackerY", "trackerGroupX", "trackerGroupY" },
                previous, percent)
        end
        frame:SetScale(percent / 100)
        -- A new size can change whether it overlaps the group frames.
        if TrackerUI.Place then TrackerUI:Place() end
        -- The docked goals panel is as wide as this one is on screen.
        if TrackerUI.FollowGoals then TrackerUI:FollowGoals() end
    end
end

--- Show or put away the kill tally panel, exactly as /farm tracker does.
function SettingsUI:SetTrackerShown(shown)
    ns.db.trackerHidden = not shown

    local TrackerUI = ns.TrackerUI
    if not TrackerUI then return end

    if TrackerUI.Refresh then
        -- The docked panel decides for itself whether it has anything to show.
        TrackerUI:Refresh()
    elseif not shown then
        TrackerUI:Hide()
    elseif ns.Tracker and ns.Tracker.current and TrackerUI.ShowMob then
        TrackerUI:ShowMob(ns.Tracker.current)
    end
end

--- Pause or resume loot recording, and remember the choice across sessions.
function SettingsUI:SetRecording(on)
    ns.db.harvestPaused = not on

    if ns.Harvest:Capabilities().usable then
        ns.Harvest.enabled = on and true or false
    end
end

--- Put the search window and the tally panel back where, and how big, they
--- started.
function SettingsUI:ResetPositions()
    local defaults = ns.DEFAULTS
    local db = ns.db

    for _, key in ipairs({ "point", "relativePoint", "x", "y",
        "trackerPoint", "trackerX", "trackerY" }) do
        db[key] = defaults[key]
    end
    -- Grow Upward's kept bottom edge goes too, or the panel went back to
    -- its old height on screen (UI/Tracker.lua, KeepBottom).
    db.trackerBottom = nil

    -- The search window's kept width goes too; the tabs grow it again from
    -- the next login, as wide as they need (UI:Claim).
    db.windowWidth = nil

    -- The old Settings window's spot, unread since 2026-10-27.
    db.settingsPoint = nil
    db.settingsRelativePoint = nil
    db.settingsX = nil
    db.settingsY = nil

    -- Not in the defaults: the tally anchors to its own point when this is
    -- absent, which is where it started.
    db.trackerRelativePoint = nil

    -- And its size, back to where it started.
    db.trackerWidth = nil
    db.trackerHeight = nil
    -- The Grind to 60 mini panel's spot and size.
    if ns.LevelUpMini and ns.LevelUpMini.ResetPlace then ns.LevelUpMini:ResetPlace() end

    -- A spot picked for groups goes too; it goes back beside the group frames.
    db.trackerGroupX = nil
    db.trackerGroupY = nil

    -- With the search window laid into the one window, it stays
    -- there: placed on UIParent they came loose from its frame (a player's
    -- report, 2026-10-31). The places above are forgotten all the same.
    local hosted = ns.FarmerTabs and ns.FarmerTabs.Hosted and ns.FarmerTabs:Hosted()

    if ns.UI and ns.UI.frame and not hosted then ns.UI:RestorePosition() end

    if ns.TrackerUI and ns.TrackerUI.frame and ns.TrackerUI.RestorePosition then
        ns.TrackerUI:RestorePosition()
        if ns.TrackerUI.Place then ns.TrackerUI:Place() end
        if ns.TrackerUI.Refresh then ns.TrackerUI:Refresh() end
    end

    -- The goals panel goes back under the kills panel, built or not.
    db.goalsX, db.goalsY = nil, nil
    if ns.GoalsUI and ns.GoalsUI.frame then ns.GoalsUI:Dock() end

    -- The rank-up pop-up, the XP bar and the Fishing Buttons go back to
    -- their first places too, built or not.
    db.rankUpX, db.rankUpY = nil, nil
    if ns.RankUpUI and ns.RankUpUI.ResetPlace then pcall(ns.RankUpUI.ResetPlace, ns.RankUpUI) end
    db.xpBarPoint, db.xpBarRelPoint, db.xpBarX, db.xpBarY = nil, nil, nil, nil
    if ns.XPBarUI and ns.XPBarUI.ResetPlace then pcall(ns.XPBarUI.ResetPlace, ns.XPBarUI) end
    db.fishingBarX, db.fishingBarY = nil, nil
    if ns.FishingBar and ns.FishingBar.frame and ns.FishingBar.Place then
        pcall(ns.FishingBar.Place, ns.FishingBar)
    end

    -- The loot feed goes back to its first place and size.
    if ns.LootFeed then ns.LootFeed:ResetPlace() end

    -- The goal arrow goes back to the top middle.
    if ns.ArrowUI then ns.ArrowUI:ResetPosition() end
end

--- Every Blackthornes window back where it started, in every addon loaded
--- (the owner, 2026-11-12): the one window, its docked spots, the small
--- windows and each addon's own. Settings and data stay the same.
function SettingsUI:ResetAllWindows()
    local shared = ns.SharedWindow
    if shared and shared.ResetAllSpots then
        shared.ResetAllSpots()
    else
        SettingsUI:ResetPositions()
    end
    ns.Print(L["Every window is back in its first spot."])
end

if ns.SharedWindow and ns.SharedWindow.AddSpotReset then
    ns.SharedWindow.AddSpotReset("Farmer", function() SettingsUI:ResetPositions() end)
end

--------------------------------------------------------------------------------
-- Farmer Settings: Set Default (the owner said build it, 2026-11-23)
--------------------------------------------------------------------------------

--- Every saved key a Settings control writes, and only those. Kills, loot,
--- farms, goals, gathered spots, window spots and the ALL ADDONS choices the
--- five addons share are left out on purpose. tools/test_restoredefaults.lua
--- clicks every control and fails if one writes a key missing here.
SettingsUI.SETTING_KEYS = {
    "arrowBy", "arrowCorpse", "arrowDanger", "arrowRoute", "arrowShown", "arrowSize", "arrowTeleports", "arrowTrail", "arrowTurnedOff", "autoOpen",
    "bagsFullNotice", "farmHud", "farmHudSize", "farmHudTurn", "fishingBar", "fishingBarBare",
    "fishingPanel", "gatherRoute", "gatherRouteDraw", "gatherRouteOtherSpots", "gatherRouteZoneOnly",
    "goalSpotsDockMap", "goalSpotsSeeThrough", "goalsSeeThrough", "grindPins",
    "harvestPaused", "heatLevel", "heatMinimap", "heatWorld", "hideSkinning",
    "itemTooltip", "itemTooltipCraft", "keepPanel", "killGoalWindow", "killPlates",
    "killPlatesSide", "killPlatesWorth", "killTimeTooltip", "killTooltip", "killTooltipDrops",
    "lastFarmOnSearch", "levelUpAllZones", "levelUpMini", "levelUpMiniSeeThrough", "levelUpMoveOnAlert", "levelUpStyle", "levelUpTab", "lockedPanels", "lootBeacon", "lootBeaconColor", "lootBeaconHeight",
    "lootBeaconWidth", "lootFeed", "lootFeedHold", "lootFeedHoldPicked",
    "lootFeedSeeThrough", "lootFeedWorth", "mapButton", "markerSize",
    "markersMinimap", "markersMyProfessions", "markersWorld", "nodeSparkle",
    "nodeSparkleBobber", "nodeSparkleColors", "nodeSparkleCorpses",
    "nodeSparkleHideIcon", "nodeSparkleMine", "nodeSparkleStyle",
    "nodeSparkleStylePicked", "nodeVoice", "oneKeyFishing", "oneKeyFishingNoLure", "openButton",
    "openNote", "otherPriceAddons", "panelBoxed", "panelStyle", "priceOrder",
    "questMobCount", "questMobCountMine", "questMobCountSide",
    "rankingsExclude", "rankingsMineOnly", "rankingsNearLevel", "rankingsOutside",
    "rankingsSkipUncommon", "rankingsVendorOnly", "rankUpPopup",
    "rankUpSeeThrough", "rankUpSound", "rarePins", "rareSound",
    "recapSeeThrough", "recapShow", "recapStays", "routeWindow", "routeWindowSeeThrough",
    "runGraph", "savedFarms", "searchNames", "sessionTimer",
    "sessionTimerAutoPause", "settingsDescriptions", "shareData",
    "sharedChatNotice", "shareDrops", "shareGuild", "snapPanels",
    "statsBestCheer", "tooltipShift", "topFarmAlert", "trackerAnnounce",
    "trackerCelebrate", "trackerDodgeGroup", "trackerGrowUp", "trackerHidden",
    "trackerRareSound", "trackerReport", "trackerScale", "trackerSeeThrough",
    "trackerSeeThroughLevel", "trackerSlimBar", "trackerVoice", "trashCan",
    "treasurePins", "tsmGearPriceSource", "tsmPriceSource", "useTomTom",
    "windowScale", "worldDrops", "xpBar", "xpBarCheer", "xpBarChime",
    "xpBarHideGame", "xpBarSeeThrough", "zoneBoard", "zoneBoardAlertChat",
    "zoneBoardAlertSound", "zoneBoardBanner", "zoneBoardFaces", "zoneBoardPing", "zoneBoardSeeThrough", "zoneBoardSkull", "zoneBoardTarget", "zoneBoardUnlocked",
    "zoneHuntSeeThrough",
}

--- How long the red Confirm waits for the second click, in seconds.
SettingsUI.CONFIRM_WAIT = 4

--- Puts every Farmer setting back to how it started, then reloads the game's
--- interface so every window and marker reads them again. Saved data stays.
function SettingsUI:RestoreDefaults()
    local db, defaults = ns.db, ns.DEFAULTS or {}
    if type(db) ~= "table" then return false end

    -- Two settings change things outside the save; turned off through
    -- their own code first, so the game's own values come back.
    if db.lootBeacon == true and ns.NodeSparkle and ns.NodeSparkle.SetLoot then
        pcall(ns.NodeSparkle.SetLoot, ns.NodeSparkle, false)
    end
    if ns.Goals and ns.Goals.SetCountsBank then
        pcall(ns.Goals.SetCountsBank, ns.Goals, false)
    end

    for _, key in ipairs(SettingsUI.SETTING_KEYS) do
        db[key] = defaults[key]
    end

    -- Said after the reload, once. The one Settings window's Set Default
    -- reloads (restoreReloads): the game blocks ReloadUI from addon code.
    db.settingsRestored = true
    return true
end

--- The chat line after Set Default, said once.
function SettingsUI:SayRestored()
    if not (ns.db and ns.db.settingsRestored) then return end
    ns.db.settingsRestored = nil
    ns.Print(L["Every Farmer setting is back to how it started."])
end

--- A button that turns red and says Confirm on the first click, and runs
--- `onConfirm` on a second click within CONFIRM_WAIT seconds.
function SettingsUI.ConfirmButton(parent, text, onConfirm, width)
    local button, armedAt
    local function Now()
        if type(GetTime) ~= "function" then return nil end
        local ok, now = pcall(GetTime)
        return ok and type(now) == "number" and now or nil
    end
    local function Arm(on, at)
        button.armed, armedAt = on, at
        button:SetText(on and L["Confirm"] or text)
        -- Red words while it waits for the second click.
        if button.SetLabelColor then button:SetLabelColor(on and "loss" or nil) end
    end
    button = Widgets.CreateButton(parent, text, function()
        local now = Now()
        if button.armed and (not armedAt or not now
            or now - armedAt <= SettingsUI.CONFIRM_WAIT) then
            Arm(false, nil)
            onConfirm()
            return
        end
        Arm(true, now)
        if now and C_Timer and type(C_Timer.After) == "function" then
            pcall(C_Timer.After, SettingsUI.CONFIRM_WAIT, function()
                local later = Now()
                if button.armed and armedAt and later
                    and later - armedAt >= SettingsUI.CONFIRM_WAIT then
                    Arm(false, nil)
                end
            end)
        end
    end, { width = width, height = 20 })
    button.armed = false
    return button
end

--------------------------------------------------------------------------------
-- Construction
--- Kills & Loot back where it started; its size stays.
function SettingsUI:ResetTrackerSpot()
    local db, defaults = ns.db, ns.DEFAULTS
    if not db then return end
    for _, key in ipairs({ "trackerPoint", "trackerX", "trackerY" }) do
        db[key] = defaults[key]
    end
    db.trackerBottom = nil   -- Grow Upward's kept bottom edge
    -- Not in the defaults: the tally anchors to its own point when this is
    -- absent, which is where it started.
    db.trackerRelativePoint = nil
    -- A spot picked for groups goes too; it goes back beside the group frames.
    db.trackerGroupX = nil
    db.trackerGroupY = nil
    local TrackerUI = ns.TrackerUI
    if TrackerUI and TrackerUI.frame and TrackerUI.RestorePosition then
        TrackerUI:RestorePosition()
        if TrackerUI.Place then TrackerUI:Place() end
        if TrackerUI.Refresh then TrackerUI:Refresh() end
    end
end

--- Where to Farm back beside the goals panel (or the map, when docked).
function SettingsUI:ResetSpotsSpot()
    if ns.MapDock then ns.MapDock.loose = nil end
    if ns.GoalsUI and ns.GoalsUI.PlaceSpots then ns.GoalsUI:PlaceSpots() end
end

--- The Windows page (the owner said build it from a mockup, 2026-11-16):
--- one line a window with its Show, its Transparent and its Reset Spot side
--- by side, where they sat on four pages before. Every saved key is as it

--------------------------------------------------------------------------------
-- The one Settings window
--------------------------------------------------------------------------------

--- Records came in: the share status lines catch up, a moment later.
function SettingsUI:ShareStatusChanged()
    if self.statusSoon then return end
    self.statusSoon = true
    C_Timer.After(2, function()
        SettingsUI.statusSoon = nil
        SettingsUI:Refresh()
    end)
end

--- Read the rows showing again, after something changed a setting.
function SettingsUI:Refresh()
    if ns.OneSettings and ns.OneSettings.Refresh then ns.OneSettings:Refresh() end
end

--- Open the one Settings window on Farmer, on `pageKey` when given.
function SettingsUI:Show(pageKey)
    if not ns.OneSettings then return end
    local key = pageKey and (SettingsUI.OLD_PAGES[pageKey] or pageKey) or nil
    if key == "all" then
        ns.OneSettings:Open("all")
    else
        ns.OneSettings:Open("farmer", key)
    end
end

--- The one window's gear: the All Addons pages.
function SettingsUI:ShowAllAddons()
    if ns.OneSettings then ns.OneSettings:Open("all") end
end

function SettingsUI:Hide()
    if ns.OneSettings then ns.OneSettings:Hide() end
end

function SettingsUI:IsShown()
    return ns.OneSettings ~= nil and ns.OneSettings:IsShown()
end

function SettingsUI:Toggle()
    if self:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

--- "All Addons in One Window:" turned on or off: written to every addon's
--- save.
function SettingsUI:SetOneWindow(on)
    local Tabs = ns.FarmerTabs
    local One = Tabs and Tabs.One()
    if One then One.SetOn(on) end
end

--------------------------------------------------------------------------------
-- The game's own AddOns options list
--
-- Forever runs retail's Settings panel, so the addon can have an entry under
-- Options > AddOns. That entry is a small launcher rather than this page
-- squeezed into Blizzard's frame: the page is built for its own dark window,
-- and a button that opens it is one click either way.
--
-- Every call is guarded: nothing documents which of these this client ships,
-- and a missing options entry is no reason for the addon to fail to load.
--------------------------------------------------------------------------------

function SettingsUI:RegisterGameOptions()
    if self.optionsPanel then return end

    local panel = CreateFrame("Frame")
    panel.name = TITLE

    local title = Theme.CreateLabel(panel, "title", "accent")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(TITLE)

    local blurb = Theme.CreateLabel(panel, "normal", "text")
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetText(L["Farmer's settings have a window of their own."])

    local open = Widgets.CreateButton(panel, L["Open Farmer settings"], function()
        -- The game's panel is left as it is: hiding a stock frame runs the
        -- game's own code as this addon and taints it (Equipment's Edit
        -- Mode error, 2026-10-10). Farmer's window is top level in the
        -- dialog layer, so it comes up over the panel.
        SettingsUI:Show()
    end, { width = 170, height = 24 })
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -14)

    local hint = Theme.CreateLabel(panel, "small", "muted")
    hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)
    hint:SetText(L["Or type /farm settings, or right-click the minimap button."])

    self.optionsPanel = panel

    local registered = false

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        registered = pcall(function()
            local category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
            Settings.RegisterAddOnCategory(category)
            SettingsUI.optionsCategory = category
        end)
    end

    -- The older options API, in case this client still has it instead.
    if not registered and type(InterfaceOptions_AddCategory) == "function" then
        registered = pcall(InterfaceOptions_AddCategory, panel)
    end

    if not registered then
        ns.Debug("no game options panel to register with; /farm settings still works")
    end

    return registered
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function SettingsUI:OnEnable()
    -- Sizes are saved, so put them back before anything is seen.
    self:ApplyWindowScale()
    self:ApplyTrackerScale()
    self:SayRestored()

    local ok, err = pcall(self.RegisterGameOptions, self)
    if not ok then
        ns.Debug("could not add Farmer to the game's options:", tostring(err))
    end
end

ns.RegisterCommand("settings", L["open the settings window"], function()
    SettingsUI:Toggle()
end)

-- Common names for the same thing, so a guess works. Kept out of the help
-- list, which would otherwise print the same line three times.
ns.commands.options = ns.commands.settings
ns.commands.config = ns.commands.settings

--------------------------------------------------------------------------------
-- Choices every Blackthornes addon shares (UI/SharedChoices.lua): a change
-- made in a sister is written here the way this addon writes it itself.
--------------------------------------------------------------------------------

--- A choice made in a sister (or on the one Settings window), written here
--- the way this addon writes it itself, without telling the others again.
local function WriteShared(choice, value)
    if not ns.db then return end
    if choice == "textSize" then
        if ns.Theme.TEXT_STEPS and ns.Theme.TEXT_STEPS[value] then ns.db.textSize = value end
    elseif choice == "windowStyle" then
        if value == "glass" or value == "titanforged" or value == "blizzard" then ns.db.windowStyle = value end
    elseif choice == "effects" then
        if value == "full" or value == "subtle" or value == "off" then if ns.TrackerFX then ns.TrackerFX:SetLevel(value) end end
    elseif choice == "useTomTom" then
        if ns.TomTom then ns.TomTom:SetOn(value and true or false) end
    elseif choice == "arrowBy" then
        if ns.Polestar then ns.Polestar:SetBy(value) end
    elseif choice == "arrowRoute" then
        if ns.Travel then ns.Travel:SetOn(value and true or false) end
    elseif choice == "arrowTeleports" then
        if ns.Travel and ns.Travel.SetTeleports then ns.Travel:SetTeleports(value and true or false) end
    elseif choice == "arrowDanger" then
        if ns.Travel and ns.Travel.SetDanger then ns.Travel:SetDanger(value and true or false) end
    elseif choice == "arrowTrail" then
        if ns.Travel and ns.Travel.SetTrail then ns.Travel:SetTrail(value and true or false) end
    elseif choice == "arrowCorpse" then
        if ns.Travel and ns.Travel.SetCorpse then ns.Travel:SetCorpse(value and true or false) end
    elseif choice == "arrowSize" then
        if ns.ArrowUI then ns.ArrowUI:SetSize(value) end
    elseif choice == "muteSounds" then
        ns.db.muteSounds = value == true
        ns.db.muteSoundsAt = ns.SharedChoices.board.mute.at
    end
    if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
end
SettingsUI.WriteShared = WriteShared

if ns.SharedChoices then
    ns.SharedChoices:Join("Farmer", WriteShared, function()
        if not ns.db then return nil end
        return ns.db.muteSounds == true, ns.db.muteSoundsAt
    end)
end

--- Mute All Sounds, ticked or unticked here: every Blackthornes addon goes
--- quiet or plays again, and each keeps it in its own save.
function SettingsUI:SetMuteSounds(on)
    on = on == true
    local at = ns.SharedChoices and ns.SharedChoices:SetMute(on) or nil
    if ns.db then
        ns.db.muteSounds = on
        ns.db.muteSoundsAt = at
    end
    self:Refresh()
end

ns.RegisterCommand("mute", L["turn every Blackthornes sound off or back on (on/off)"], function(rest)
    local argument = Util.Trim(rest or ""):lower()
    local on
    if argument == "on" then on = true
    elseif argument == "off" then on = false
    else on = not (ns.Muted and ns.Muted()) end
    SettingsUI:SetMuteSounds(on)
    ns.Print(on and L["All Blackthornes sounds are off. /farm mute off turns them back on."]
        or L["Blackthornes sounds are back on."])
end)

ns.RegisterCommand("windows", L["put every Blackthornes window back where it started (reset)"], function(rest)
    if Util.Trim(rest or ""):lower() == "reset" then
        SettingsUI:ResetAllWindows()
    else
        ns.Print(L["Type /farm windows reset to put every window back in its first spot."])
    end
end)

ns.RegisterCommand("move", L["show every Farmer piece at once to drag into place"], function()
    if ns.MoveWindows then ns.MoveWindows:Toggle() end
end)

-- Kept folded through a /reload, its round button opens it (UI/FoldWindow.lua).
if ns.FoldWindow and ns.FoldWindow.Opener then
    ns.FoldWindow:Opener("Settings", { open = function() SettingsUI:Show() end })
end

--------------------------------------------------------------------------------
-- The one Settings window (UI/OneSettings.lua, the owner said build it,
-- 2026-12-04): Farmer joins with how it writes the choices every addon
-- shares, its Set Default, and its rows on the All Addons pages Tooltips,
-- Sounds and Sharing. Every row writes the same saved key it always has.
--------------------------------------------------------------------------------

--- Off, Shift or Always for one tooltip line (UI/TooltipShift.lua).
local function ShiftRow(kit, label, hover, key, isOn, setOn)
    local Shift = ns.TooltipShift
    return kit:Pick(label, hover, {
        { text = Shift.NAMES[0], value = 0 }, { text = Shift.NAMES[1], value = 1 }, { text = Shift.NAMES[2], value = 2 },
    }, function() return Shift:Mode(isOn(), key) end,
    function(mode) Shift:Apply(mode, key, isOn(), setOn) end)
end

--- Off, or a side of the nameplate: one choice for a count that can be
--- turned off and placed (`isOn`, `setOn`, `side`, `setSide`).
local function SideRow(kit, label, hover, isOn, setOn, side, setSide, sides)
    local names = { above = L["Above"], below = L["Below"], left = L["Left"], right = L["Right"] }
    local choices = { { text = L["Off"], value = "off" } }
    for _, each in ipairs(sides) do choices[#choices + 1] = { text = names[each] or each, value = each } end
    return kit:Pick(label, hover, choices, function()
        if not isOn() then return "off" end
        return side()
    end, function(value)
        if value == "off" then
            setOn(false)
        else
            setSide(value)
            if not isOn() then setOn(true) end
        end
    end)
end

SettingsUI.OneSettingsParts = {
    tooltips = function(kit)
        ShiftRow(kit, L["Where to Farm:"], L["The best place to farm a material."], "whereToFarm",
            function() return ns.db.itemTooltip ~= false end,
            function(on)
                ns.db.itemTooltip = on
                if ns.ItemTooltip then ns.ItemTooltip.ForgetKept() end
            end)
        ShiftRow(kit, L["Craft or Sell:"], L["What an hour of farming pays, sold or crafted. Needs Tradeskills."], "craftOrSell",
            function() return ns.db.itemTooltipCraft ~= false end,
            function(on) ns.ItemTooltip:SetCraftEnabled(on) end)
        ShiftRow(kit, L["Kill Count:"], nil, "killCount",
            function() return ns.db.killTooltip ~= false end,
            function(on) ns.KillTooltip:SetEnabled(on) end)
        ShiftRow(kit, L["Kill Time:"], nil, "killTime",
            function() return ns.db.killTimeTooltip ~= false end,
            function(on) ns.KillTooltip:SetKillTimeEnabled(on) end)
        ShiftRow(kit, L["Best Drops:"], L["A mob's three best drops."], "bestDrops",
            function() return ns.db.killTooltipDrops ~= false end,
            function(on) ns.KillTooltip:SetDropsEnabled(on) end)

        kit:Section(L["Farmer Nameplates"])
        SideRow(kit, L["Quest Count:"], nil,
            function() return ns.db.questMobCount ~= false end,
            function(on) ns.QuestMobs:SetEnabled(on) end,
            function() return ns.QuestMobs:Side() end,
            function(side) ns.QuestMobs:SetSide(side) end, ns.QuestMobs.SIDES)
        kit:Switch(L["Only My Quests:"], L["Not your group's."],
            function() return ns.db.questMobCountMine == true end,
            function(on) ns.QuestMobs:SetMineOnly(on) end)
        SideRow(kit, L["Kill Count:"], nil,
            function() return ns.db.killPlates ~= false end,
            function(on) ns.KillPlates:SetEnabled(on) end,
            function() return ns.KillPlates:Side() end,
            function(side) ns.KillPlates:SetSide(side) end, ns.KillPlates.SIDES)
        kit:Switch(L["Kill Worth:"], L["Shows once you have 20 kills."],
            function() return ns.db.killPlatesWorth == true end,
            function(on) ns.KillPlates:SetWorthEnabled(on) end)
    end,

    sounds = function(kit)
        kit:Switch(L["Drop Rates Unlocked:"], nil,
            function() return ns.db.trackerCelebrate ~= false end,
            function(on) ns.db.trackerCelebrate = on end)
        kit:Switch(L["Green or Better Drop:"], nil,
            function() return ns.TrackerFX.RareSoundOn() end,
            function(on) ns.db.trackerRareSound = on end)
        kit:Switch(L["Every 10% of a Level:"], nil,
            function() return ns.XPBarUI and ns.XPBarUI.ChimeOn() end,
            function(on) ns.db.xpBarChime = on end)
        local Sparkle = ns.NodeSparkle
        local voiceNames = { off = L["Off"], character = L["Character"], peon = L["Peon"], ping = L["Ping"] }
        local voices = {}
        for _, voice in ipairs(Sparkle.VOICES) do voices[#voices + 1] = { text = voiceNames[voice] or voice, value = voice } end
        kit:Pick(L["Node Found:"], nil, voices,
            function() return Sparkle:Voice() end,
            function(voice)
                Sparkle:SetVoice(voice)
                Sparkle:SayFound(nil, true)
            end)
        kit:Switch(L["Rank-Up Sound:"], L["A chime when a mob moves up your top 15."],
            function() return ns.RankUp and ns.RankUp.SoundOn() end,
            function(on) ns.db.rankUpSound = on end)
        kit:Switch(L["Best Session Cheer:"], L["A cheer when you beat your best gold an hour."],
            function() return ns.db.statsBestCheer ~= false end,
            function(on) ns.db.statsBestCheer = on end)
        kit:Switch(L["Voice Lines:"], L["A voice cheers big drops and finished goals."],
            function() return ns.TrackerFX.VoiceOn() end,
            function(on) ns.db.trackerVoice = on end)
        kit:Switch(L["Rare Seen:"], nil,
            function() return ns.Rares and ns.Rares.SoundOn() end,
            function(on)
                ns.Rares:SetSound(on)
                if on then ns.Rares.PlaySeen(true) end
            end)
        kit:Switch(L["Zone Board Target:"], L["Plays a short sound when a click targets a mob."],
            function() return ns.ZoneBoardTarget and ns.ZoneBoardTarget.SoundOn() end,
            function(on) if ns.ZoneBoardTarget then ns.ZoneBoardTarget:SetSound(on) end end)
    end,

    sharing = function(kit)
        kit:Switch(L["Your Other Account:"],
            L["Swaps your kill counts, drop rates, gathering and fishing with your other account while both are logged in. What comes in merges with your totals and can't be taken back out."],
            function() return ns.db.shareData == true end,
            function(on)
                ns.Share:SetEnabled(on)
                kit:Sync()
            end)
        kit:Box(L["Other Accounts Characters:"],
            L["Type your other account's characters, first and last name, with commas. Name one of yours in Farmer there too."],
            L["Ana Smith, Bob Jones"],
            function() return ns.db.shareNames or "" end,
            function(text)
                ns.Share:SetNames(text)
                kit:Sync()
            end)
        kit:Note(function() return ns.Share:Status() or "" end)
        kit:Button(L["Sync Now:"], L["Swaps anything new right now. It also does this every ten minutes."], L["Sync"],
            function() ns.HandleSlash("share sync") end)
        kit:Button(L["Give My Data:"], L["Turns your counts into text you can send to another player."], L["Export"],
            function() ns.HandleSlash("give") end)
        kit:Button(L["Take Their Data:"], L["Paste what another player gave you. You'll see what it adds before anything changes."], L["Import"],
            function() ns.HandleSlash("take") end)
        kit:Switch(L["Your Guild:"],
            L["Swaps drops with guildmates who use Farmer. Their drop rates fill in until you have your own. Your kills and Rankings stay yours."],
            function() return ns.db.shareGuild == true end,
            function(on)
                ns.GuildShare:SetOn(on)
                kit:Sync()
            end)
        kit:Switch(L["Guild Drops in Chat:"], nil,
            function() return ns.db.sharedChatNotice == true end,
            function(on) ns.db.sharedChatNotice = on == true end)
        kit:Note(function() return ns.GuildShare:Status() or "" end)
    end,
}


--------------------------------------------------------------------------------
-- Farmer's own pages in the one Settings window (step 2, 2026-12-04): Kills
-- & Loot, Loot, Map, Sparkles, Zone Board, Goals and Panels. Every row
-- writes the saved key the old page wrote.
--------------------------------------------------------------------------------

SettingsUI.ONE_PAGES = {
    { key = "tally", text = L["Kills & Loot"] },
    { key = "loot", text = L["Loot"] },
    { key = "map", text = L["Map"] },
    { key = "sparkles", text = L["Sparkles"] },
    { key = "zoneboard", text = L["Zone Board"] },
    { key = "goals", text = L["Goals"] },
    { key = "panels", text = L["Panels"] },
}

local function OneMeasure(text)
    local measure = ns.OneSettings and ns.OneSettings.Measure
    local ok, width = pcall(measure or Theme.TextWidth, "small", text)
    return math.ceil(ok and tonumber(width) or 60)
end

--- A small button left of a row's control (Try, Summary, Next).
local function SideButton(row, text, onClick)
    local button = Widgets.CreateButton(row, text, function()
        if type(onClick) == "function" then onClick() else ns.HandleSlash(onClick) end
    end, { width = math.max(56, OneMeasure(text) + 24), height = 20 })
    button:SetPoint("RIGHT", row.control, "LEFT", -8, 0)
    local ok, width = pcall(button.GetWidth, button)
    width = ok and tonumber(width) or 60
    local ok2, controlWidth = pcall(row.control.GetWidth, row.control)
    controlWidth = ok2 and tonumber(controlWidth) or 60
    row.label:SetPoint("RIGHT", row, "RIGHT", -(26 + controlWidth + 8 + width + 10), 0)
    return button
end

local function Picks(names, first)
    local list = {}
    for index = first or 1, #names do list[#list + 1] = { text = names[index], value = index } end
    return list
end

local function Steps(min, max, step, format)
    local list = {}
    for value = min, max, step do list[#list + 1] = { text = format(value), value = value } end
    return list
end

local OnePage = {}

function OnePage.tally(kit)
    local db = function() return ns.db end
    kit:Section(L["Kills & Loot"])
    local clearRow = kit:Row(L["Clear Panel:"], nil)
    kit:Place(clearRow, ns.TrackerUI.ClearButton(clearRow, 64, 20))
    kit:Switch(L["Keep After Logout:"], L["Keeps the panel's kills and loot until you clear it."],
        function() return db().keepPanel == true end, function(on) db().keepPanel = on end)
    kit:Switch(L["Move Aside in a Group:"], L["Drag it while in a group to pick the spot."],
        function() return db().trackerDodgeGroup ~= false end, function(on) ns.TrackerUI:SetDodgeGroup(on) end)
    kit:Switch(L["Kills in Chat:"], nil,
        function() return db().trackerReport == true end, function(on) db().trackerReport = on end)
    kit:Switch(L["Top 15 Pop-Up:"], L["Shows your top 15 for a moment when a kill moves a mob up."],
        function() return ns.RankUp == nil or ns.RankUp.On() end,
        function(on)
            db().rankUpPopup = on
            if not on and ns.RankUpUI then ns.RankUpUI:Hide() end
        end)
    kit:Button(L["Loot Table:"], L["The full loot table of the mob you last looted."], L["Open"],
        function() ns.HandleSlash("loot") end)

    kit:Section(L["Session Timer"])
    local _, timer = kit:Switch(L["Session Timer:"], nil,
        function() return db().sessionTimer == true end,
        function(on) ns.SessionTimer:SetOn(on); kit:Sync() end)
    local _, away = kit:Switch(L["Pause When Away:"], L["Stops the clock on flights, loading screens and when you're away."],
        function() return db().sessionTimerAutoPause ~= false end,
        function(on) ns.SessionTimer:SetAutoPause(on) end)
    kit:OnSync(function() away:SetDisabled(db().sessionTimer ~= true) end)
    kit:Switch(L["Gold Graph:"], nil,
        function() return db().runGraph ~= false end, function(on) ns.RunGraph:SetOn(on) end)
    -- Card Stays folds Run Recap Stays into the choice; both keys stay.
    kit:Pick(L["Run Recap:"], nil, {
        { text = L["Card"], value = "card" }, { text = L["Card Stays"], value = "stays" },
        { text = L["Chat Line"], value = "chat" }, { text = L["Off"], value = "off" },
    }, function()
        local mode = ns.RecapUI.Mode()
        if mode == "card" and ns.RecapUI.Stays() then return "stays" end
        return mode
    end, function(value)
        if value == "stays" then
            ns.RecapUI:SetMode("card")
            ns.RecapUI:SetStays(true)
        elseif value == "card" then
            ns.RecapUI:SetMode("card")
            ns.RecapUI:SetStays(false)
        else
            ns.RecapUI:SetMode(value)
        end
    end, { maxWidth = 320 })

    kit:Section(L["Rankings"])
    kit:Button(L["Rankings:"], nil, L["Open"], function() ns.HandleSlash("rankings") end)
    local topRow = kit:Switch(L["Update After a Scan:"], L["Uses the new auction prices."],
        function() return ns.TopFarm.On() end, function(on) ns.TopFarm:SetOn(on) end)
    SideButton(topRow, L["Try"], "topfarm test")
    kit:Switch(L["Skip Dungeon Mobs:"], nil,
        function() return db().rankingsOutside == true end, function(on) ns.Rankings:SetOutsideOnly(on) end)
    local excludes = {}
    for _, option in ipairs(ns.Rankings.ExcludeOptions()) do
        excludes[#excludes + 1] = { text = option.text, value = option.value }
    end
    kit:Pick(L["Leave Out Drops:"], L["Worth per kill leaves out drops this rare or better."], excludes,
        function() return ns.Rankings.Exclude() end, function(value) ns.Rankings:SetExclude(value) end)
    kit:Switch(L["Vendor Prices Only:"], L["Counts what a vendor pays instead of the auction house."],
        function() return db().rankingsVendorOnly == true end, function(on) ns.Rankings:SetVendorOnly(on) end)
    kit:Switch(L["Near My Level:"], L.Format("Rankings show only mobs from %d levels below you to %d above.",
            ns.Rankings.NEAR_BELOW, ns.Rankings.NEAR_ABOVE),
        function() return db().rankingsNearLevel == true end, function(on) ns.Rankings:SetNearLevel(on) end)
    kit:Switch(L["My Data Only:"], L["Rankings count only kills you made yourself."],
        function() return db().rankingsMineOnly == true end, function(on) ns.Rankings:SetMineOnly(on) end)

    kit:Section(L["XP Bar"])
    local cheerRow = kit:Switch(L["Level-Up Card:"], nil,
        function() return ns.XPBarUI == nil or ns.XPBarUI.CheerOn() end, function(on) db().xpBarCheer = on end)
    SideButton(cheerRow, L["Try"], "xpbar try")
    kit:Switch(L["Hide Game's XP Bar:"], L["Also hides the reputation bar."],
        function() return ns.XPBarUI ~= nil and ns.XPBarUI.HidesGame() end, function(on) ns.XPBarUI:SetHideGame(on) end)
end

function OnePage.loot(kit)
    local db = function() return ns.db end
    kit:Section(L["Drops and Search"])
    local _, record = kit:Switch(L["Record Drops:"], L["Counts what each body drops."],
        function() return not db().harvestPaused end, function(on) SettingsUI:SetRecording(on) end)
    kit:OnSync(function() record:SetDisabled(not ns.Harvest:Capabilities().usable) end)
    local holder = kit:Note(function()
        local corpses = ns.Harvest:CountCorpses()
        if corpses == 0 then return L["Nothing recorded yet."] end
        return L.Format("%s recorded from %s.", Util.Plural(corpses, L["corpse"], L["corpses"]),
            Util.Plural(ns.Harvest:CountMobs(), L["mob"], L["mobs"]))
    end)
    local export = Widgets.CreateButton(holder, L["Export"], function()
        ns.UI:ShowExport(ns.Harvest:ExportAll(), L["Export: everything you looted"])
    end, { width = math.max(80, OneMeasure(L["Export"]) + 28), height = 20 })
    export:SetPoint("RIGHT", holder, "RIGHT", -26, 0)
    kit:Button(L["Spreadsheet (CSV):"], L["Your loot, kills, gathering and fishing counts to paste into a spreadsheet."],
        L["Export"], function() ns.HandleSlash("export csv") end)
    kit:Switch(L["World Drop Rates:"], L["Green or better drops, by mob level."],
        function() return db().worldDrops ~= false end, function(on) ns.WorldDrops:SetEnabled(on) end)
    kit:Switch(L["Skip Skinning Drops:"], L["Leaves leather, hides and scales out of worth, Rankings and Grind."],
        function() return db().hideSkinning ~= false end, function(on) ns.DB:SetShowSkinning(not on) end)
    kit:Button(L["Hidden:"], L["Mobs, nodes and items you hid. Right-click one in a list to hide it."],
        L["Show"], function() ns.HandleSlash("hidden") end)
    kit:Switch(L["Search Suggestions:"], nil,
        function() return db().searchNames ~= false end, function(on) ns.Search.SetSuggestOn(on) end)
    if ns.Contribute and ns.Contribute:InRegion() then
        kit:Switch(L["Share your data with Blackthornes to improve the Farmer AddOn."], nil,
            function() return db().shareDrops == true end, function(on) ns.Contribute:SetOn(on) end)
    end

    kit:Section(L["Prices"])
    -- Off, TSM First or Auctionator First: the old switch and order, one choice.
    kit:Pick(L["Other Price Addons:"], L["Used only when Tradeskills is off."], {
        { text = L["Off"], value = "off" }, { text = L["TSM First"], value = "tsm" },
        { text = L["Auctionator First"], value = "auctionator" },
    }, function()
        if db().otherPriceAddons == false then return "off" end
        return ns.Value:PriceOrder() == "auctionator" and "auctionator" or "tsm"
    end, function(value)
        if value == "off" then
            ns.Value:SetUsesOtherAddons(false)
        else
            ns.Value:SetPriceOrder(value)
            ns.Value:SetUsesOtherAddons(true)
        end
        kit:Sync()
    end, { maxWidth = 320 })
    local _, source = kit:Box(L["TSM Price Source:"], L["Like DBMarket, or one of your own."], "DBRecent",
        function() return db().tsmPriceSource or "" end,
        function(text) ns.Value:SetTSMSource(text); kit:Sync() end)
    kit:Note(function()
        return ns.Value:TSMSourceRefused() and L["TSM doesn't know that price. Using DBRecent."] or ""
    end)
    local _, gear = kit:Box(L["TSM BoE Price Source:"], L["For gear that binds when worn. Leave empty to use the one above."], "DBRecent",
        function() return db().tsmGearPriceSource or "" end,
        function(text) ns.Value:SetTSMGearSource(text); kit:Sync() end)
    kit:Note(function()
        return ns.Value:TSMGearSourceRefused() and L["TSM doesn't know that price. Using your TSM Price Source."] or ""
    end)
    kit:OnSync(function()
        local on = db().otherPriceAddons ~= false
        for _, box in ipairs({ source, gear }) do
            if box.editBox then box.editBox:EnableMouse(on) end
            if box.SetAlpha then box:SetAlpha(on and 1 or 0.4) end
        end
    end)

    kit:Section(L["Loot Feed"])
    local Feed = ns.LootFeed
    kit:Stepper(L["Stays For:"], nil, { min = Feed.HOLD_MIN, max = Feed.HOLD_MAX, step = 1,
        format = function(value) return L.Format("%d seconds", value) end },
        function() return Feed:Hold() end, function(value) Feed:SetHold(value) end)
    kit:Switch(L["Item Worth:"], nil,
        function() return db().lootFeedWorth ~= false end, function(on) Feed:SetShowsWorth(on) end)
    kit:Button(L["Spot on Screen:"], nil, L["Move"], function() ns.HandleSlash("lootfeed move") end)

    kit:Section(L["Fishing"])
    kit:Switch(L["Fishing Buttons:"], L["Cast and Add Lure, while you hold a pole."],
        function() return db().fishingBar == true end, function(on) ns.FishingBar:SetEnabled(on) end)
    kit:Switch(L["See-Through Window:"], L["The Fishing window with no box behind it."],
        function() return db().fishingBarBare == true end, function(on) ns.FishingBar:SetBare(on) end)
    kit:Switch(L["One Key Fishing:"], L["Your Fish key lures, casts and reels in. Set it in Key Bindings."],
        function() return db().oneKeyFishing == true end, function(on) ns.OneKeyFishing:SetEnabled(on) end)
    kit:Switch(L["Key Skips Lures:"], L["Your Fish key casts without putting on a lure."],
        function() return db().oneKeyFishingNoLure == true end, function(on) ns.OneKeyFishing:SetSkipsLures(on) end)

    kit:Section(L["Bags"])
    kit:Switch(L["Trash Can:"], L["When bags are full, a gold can marks your cheapest item."],
        function() return db().trashCan ~= false end, function(on) ns.Trash:SetEnabled(on) end)
    kit:Switch(L["Opening Note:"], L["A note when you open a clam, sack or lockbox."],
        function() return db().openNote ~= false end, function(on) ns.OpenNote:SetEnabled(on) end)
    local fullRow = kit:Switch(L["Bags Full Notice:"], nil,
        function() return db().bagsFullNotice ~= false end, function(on) ns.BagsFull:SetEnabled(on) end)
    SideButton(fullRow, L["Try"], "bagsfull test")
    -- Off, Button or Automatically: the old Open Button and Open
    -- Automatically switches, one choice; both keys stay.
    kit:Pick(L["Open Clams and Sacks:"], nil, {
        { text = L["Off"], value = "off" }, { text = L["Button"], value = "button" },
        { text = L["Automatically"], value = "auto" },
    }, function()
        if db().autoOpen == true then return "auto" end
        return db().openButton ~= false and "button" or "off"
    end, function(value)
        ns.OpenButton:SetAuto(value == "auto")
        ns.OpenButton:SetEnabled(value ~= "off")
    end, { maxWidth = 320 })

    kit:Section(L["Loot Beacons"])
    local Sparkle = ns.NodeSparkle
    kit:Switch(L["Loot Beacons:"], L["A beam of light over bodies you can loot."],
        function() return db().lootBeacon == true end, function(on) Sparkle:SetLoot(on) end)
    local colors = {}
    for _, key in ipairs(Sparkle.LOOT_COLOR_ORDER) do colors[#colors + 1] = { text = Sparkle.LootColorLabel(key), value = key } end
    kit:Pick(L["Color:"], nil, colors, function() return Sparkle:LootColorName() end,
        function(value) Sparkle:SetLootColor(value) end, { maxWidth = 320 })
    kit:Stepper(L["Height:"], nil, { min = Sparkle.LOOT_SIZE_MIN, max = Sparkle.LOOT_SIZE_MAX,
        step = Sparkle.LOOT_SIZE_STEP, format = Percent },
        function() return Sparkle:LootHeight() end, function(value) Sparkle:SetLootHeight(value) end)
    kit:Stepper(L["Width:"], nil, { min = Sparkle.LOOT_SIZE_MIN, max = Sparkle.LOOT_SIZE_MAX,
        step = Sparkle.LOOT_SIZE_STEP, format = Percent },
        function() return Sparkle:LootWidth() end, function(value) Sparkle:SetLootWidth(value) end)
end

function OnePage.map(kit)
    local db = function() return ns.db end
    local Markers = ns.MapMarkers
    kit:Section(L["Gathered Spots"])
    kit:Switch(L["World Map:"], L["Marks where you gathered."],
        function() return db().markersWorld ~= false end, function(on) Markers:SetWorld(on) end)
    kit:Switch(L["Minimap:"], L["Hover a mark to see when you gathered it."],
        function() return db().markersMinimap ~= false end, function(on) Markers:SetMinimap(on) end)
    local sizes = {}
    for _, size in ipairs(Markers.SIZES) do sizes[#sizes + 1] = { text = Markers.SizeName(size), value = size } end
    kit:Pick(L["Mark Size:"], nil, sizes, function() return Markers.Size() end,
        function(value) Markers:SetSize(value) end, { maxWidth = 320 })
    kit:Switch(L["Button on the World Map:"], nil,
        function() return db().mapButton ~= false end,
        function(on) if ns.MapToggle then ns.MapToggle:SetButton(on) end end)
    kit:Switch(L["My Professions Only:"], L["Only spots for skills this character knows."],
        function() return db().markersMyProfessions ~= false end, function(on) Markers:SetMineOnly(on) end)

    local HUD = ns.FarmHUD
    if HUD then
        kit:Section(L["Farm HUD"])
        kit:Switch(L["Farm HUD:"], L["A see-through ring on screen with nearby herbs, ore and fishing spots."],
            function() return HUD.IsOn() end, function(on) HUD:SetOn(on, true) end)
        local hudSizes = {}
        for _, size in ipairs(HUD.SIZES) do hudSizes[#hudSizes + 1] = { text = HUD.SizeName(size), value = size } end
        kit:Pick(L["Size:"], nil, hudSizes, function() return HUD.Size() end,
            function(value) HUD:SetSize(value) end, { maxWidth = 320 })
        kit:Switch(L["Turns With You:"], L["The way you face is up."],
            function() return HUD.TurnsWithYou() end, function(on) HUD:SetTurn(on) end)
    end

    kit:Section(L["Grinding and Rares"])
    local grindRow = kit:Switch(L["Grinding Camps:"], L["Where mobs of one level and type hang out."],
        function() return db().grindPins ~= false end, function(on) ns.GrindPins:SetOn(on) end)
    SideButton(grindRow, L["Open"], function() ns.Grinding:Command("") end)
    if ns.LevelUp then
        kit:Switch(L["Grind to 60 Tab:"], nil,
            function() return ns.LevelUp.IsOn() end, function(on) ns.LevelUp:SetOn(on); kit:Sync() end)
        local _, alert = kit:Switch(L["Move On Alert:"], nil,
            function() return ns.LevelUp.AlertOn() end, function(on) ns.LevelUp:SetAlert(on) end)
        kit:OnSync(function() alert:SetDisabled(not ns.LevelUp.IsOn()) end)
    end
    if ns.Rares then
        kit:Switch(L["Rares on the Map:"], nil,
            function() return ns.Rares.PinsOn("rare") end, function(on) ns.Rares:SetPins("rare", on) end)
        kit:Switch(L["Treasures on the Map:"], nil,
            function() return ns.Rares.PinsOn("treasure") end, function(on) ns.Rares:SetPins("treasure", on) end)
    end

    kit:Section(L["Kill Heat"])
    kit:Switch(L["World Map:"], L["Glows where you kill what you're tracking."],
        function() return db().heatWorld == true end, function(on) ns.Heat:SetWorld(on) end)
    kit:Switch(L["Minimap:"], L["The same glow around you, softer."],
        function() return db().heatMinimap == true end, function(on) ns.Heat:SetMinimap(on) end)
    kit:Pick(L["Strength:"], nil, Picks({ L["Some"], L["More"], L["Most"] }),
        function() return ns.Heat:Level() end, function(value) ns.Heat:SetLevel(value) end)

    local Route = ns.GatherRoute
    if Route then
        kit:Section(L["Gather Route"])
        kit:Switch(L["Gather Route:"], L["Adds Route Mode to the Grind tab's Herbs, Ore and Leather pages."],
            function() return Route.IsOn() end, function(on) Route:SetOn(on); kit:Sync() end)
        local _, zoneOnly = kit:Switch(L["This Zone Only:"], nil,
            function() return Route.ZoneOnly() end, function(on) Route:SetZoneOnly(on) end)
        local _, draw = kit:Switch(L["Draw on Maps:"], L["Gold is ready. Grey dashes are still growing back."],
            function() return Route.DrawsOnMaps() end, function(on) Route:SetDraw(on) end)
        local others
        if ns.SavedSpots.Present() then
            _, others = kit:Switch(L["Spots From Other Addons:"], L["Adds the herb and ore spots your other gathering addon saved."],
                function() return ns.SavedSpots.IsOn() end, function(on) ns.SavedSpots:SetOn(on) end)
        end
        kit:OnSync(function()
            zoneOnly:SetDisabled(not Route.IsOn())
            draw:SetDisabled(not Route.IsOn())
            if others then others:SetDisabled(not Route.IsOn()) end
        end)
    end
end

function OnePage.sparkles(kit)
    local db = function() return ns.db end
    local Sparkle = ns.NodeSparkle
    kit:Section(L["Sparkles"])
    kit:Switch(L["Sparkles:"], L["Lights up the herb, ore, fishing school, chest, quest object or bobber in front of you. Needs the game's Interact Key, which Farmer turns on for you."],
        function() return db().nodeSparkle ~= false end, function(on) Sparkle:SetEnabled(on) end)
    local words = { beacon = L["Beam"], sparkles = L["Twinkle"] }
    local looks = {}
    for _, style in ipairs(Sparkle.STYLES) do looks[#looks + 1] = { text = words[style] or style, value = style } end
    kit:Pick(L["Look:"], nil, looks, function() return Sparkle:Style() end, function(value) Sparkle:SetStyle(value) end)
    kit:Switch(L["Colors:"], L["Herbs and ore use your skill color, quest things blue, the rest white."],
        function() return db().nodeSparkleColors ~= false end, function(on) Sparkle:SetColors(on) end)
    kit:Switch(L["Bodies to Skin:"], nil,
        function() return db().nodeSparkleCorpses == true end, function(on) Sparkle:SetCorpses(on) end)
    kit:Switch(L["My Professions Only:"], nil,
        function() return db().nodeSparkleMine == true end, function(on) Sparkle:SetMine(on) end)
    kit:Switch(L["Bobber Beam:"], nil,
        function() return db().nodeSparkleBobber ~= false end, function(on) Sparkle:SetBobber(on) end)
    kit:Switch(L["Hide Game Icon:"], L["Hides the game's icon over what you face, unless you use a controller."],
        function() return db().nodeSparkleHideIcon ~= false end, function(on) Sparkle:SetHideIcon(on) end)
end

function OnePage.zoneboard(kit)
    local Board, Target = ns.ZoneBoard, ns.ZoneBoardTarget
    kit:Section(L["Zone Board"])
    local _, unlocked = kit:Switch(L["Mob Unlocked Banner:"], nil,
        function() return Board.UnlockedOn() end, function(on) Board:SetUnlocked(on) end)
    local _, banner = kit:Switch(L["Zone Done Banner:"], nil,
        function() return Board.BannerOn() end, function(on) Board:SetBanner(on) end)
    if ns.MobFaces then
        kit:Switch(L["Mob Faces:"], L["Also on the Rares list."],
            function() return ns.MobFaces.IsOn() end, function(on) ns.MobFaces:SetOn(on) end)
    end
    local leftOut = kit:Row(L["Left Out:"], nil)
    local words = Theme.CreateLabel(leftOut, "small", "muted")
    words:SetText(L["Rare mobs, bosses, town guards, critters"])
    kit:Place(leftOut, words)
    kit:OnSync(function()
        banner:SetDisabled(not Board.IsOn())
        unlocked:SetDisabled(not Board.IsOn())
    end)

    if not Target then return end
    kit:Section(L["Clicking a Mob"])
    local _, target = kit:Switch(L["Click to Target:"], L["Only when it's close by."],
        function() return Target.IsOn() end, function(on) Target:SetOn(on); kit:Sync() end)
    local _, skull = kit:Switch(L["Mark With a Skull:"], nil,
        function() return Target.SkullOn() end, function(on) Target:SetSkull(on) end)
    local _, ping = kit:Switch(L["Ping It:"], L["Your party sees it too."],
        function() return Target.PingOn() end, function(on) Target:SetPing(on) end)
    local chats = {}
    for index, text in ipairs(Target.ChatNames()) do chats[#chats + 1] = { text = text, value = index } end
    kit:Pick(L["Target in Chat:"], nil, chats, function() return Target.ChatIndex() end,
        function(value) Target:SetChat(value) end, { maxWidth = 320 })
    kit:OnSync(function()
        local zoneOn = Board.IsOn()
        local targetOn = Target.IsOn()
        target:SetDisabled(not zoneOn)
        skull:SetDisabled(not (zoneOn and targetOn))
        ping:SetDisabled(not (zoneOn and targetOn and Target.CanPing()))
    end)
end

function OnePage.goals(kit)
    local db = function() return ns.db end
    kit:Section(L["Goals"])
    kit:Switch(L["Where to Farm on the Map:"], L["Sits on the map's right edge while it's open."],
        function() return ns.MapDock ~= nil and ns.MapDock:IsOn() end,
        function(on) if ns.MapDock then ns.MapDock:SetOn(on) end end)
    local killRow = kit:Button(L["Kill Goal:"], nil, L["Open"], function() ns.HandleSlash("killgoal") end)
    SideButton(killRow, L["Summary"], "killgoal summary")
    kit:Switch(L["Goal Done Window:"], nil,
        function() return ns.KillGoal.WindowOn() end, function(on) ns.KillGoal:SetWindow(on) end)
    kit:Switch(L["Count the Bank:"], nil,
        function()
            local ok, bank = pcall(function() return ns.Goals:CountsBank() end)
            return ok and bank == true
        end, function(on) if ns.Goals then ns.Goals:SetCountsBank(on) end end)
    local arrowRow = kit:Switch(L["Goal Arrow:"], L["Points to the nearest place to gather a goal."],
        function() return db().arrowShown == true end, function(on) ns.Arrow:SetOn(on) end)
    SideButton(arrowRow, L["Next"], "arrow next")

    kit:Section(L["Saved Farms"])
    kit:Switch(L["Saved Farms:"], L["Adds a Farms tab to save and repeat farms."],
        function() return db().savedFarms ~= false end,
        function(on) if ns.SavedFarms then ns.SavedFarms:SetOn(on) end; kit:Sync() end)
    local _, last = kit:Switch(L["Last Farm on Search:"], L["With a Repeat button."],
        function() return db().lastFarmOnSearch ~= false end,
        function(on) if ns.SavedFarms then ns.SavedFarms:SetLastOnSearch(on) end end)
    kit:OnSync(function() last:SetDisabled(db().savedFarms == false) end)
end

--- One line of the Panels table: the window's name, then Show, See-Through
--- and Reset in columns that line up from the right.
local SHOW_SLOT, GAP = 74, 12
local function TableLine(kit, cols, label, hover, show, seeThrough, reset)
    local row = kit:Row(label, hover)
    local right = 26
    if reset then
        local button = Widgets.CreateButton(row, L["Reset"], function()
            if type(reset) == "function" then reset() else ns.HandleSlash(reset) end
        end, { width = cols.reset, height = 20 })
        button:SetPoint("RIGHT", row, "RIGHT", -right, 0)
    end
    right = right + cols.reset + GAP
    if seeThrough then
        local names = ns.SeeThrough.Names()
        local pick = Widgets.CreatePickBar(row, {
            min = 0, max = #ns.SeeThrough.LEVELS, step = 1, value = 0,
            format = function(index) return names[index] end,
            onChange = function(index) seeThrough.set(index) end,
        })
        Widgets.FitStepper(pick, { names[0], names[1], names[2], names[3] })
        pick:ClearAllPoints()
        pick:SetPoint("RIGHT", row, "RIGHT", -right, 0)
        kit:OnSync(function() pick:SetValue(seeThrough.get(), true) end)
    end
    right = right + cols.see + GAP
    if show then
        show:SetParent(row)
        show:ClearAllPoints()
        show:SetPoint("CENTER", row, "RIGHT", -(right + SHOW_SLOT / 2), 0)
    end
    right = right + SHOW_SLOT + 10
    row.label:SetPoint("RIGHT", row, "RIGHT", -right, 0)
    row.label:SetWordWrap(true)
    return row
end

function OnePage.panels(kit)
    local db = function() return ns.db end
    local names = ns.SeeThrough.Names()
    local seeWidth = 0
    for index = 0, 3 do seeWidth = seeWidth + OneMeasure(names[index]) + 16 end
    local cols = { reset = math.max(70, OneMeasure(L["Reset"]) + 28), see = seeWidth }

    local head = kit:Section(L["Window"])
    for _, column in ipairs({
        { L["Show"], 26 + cols.reset + GAP + cols.see + GAP + SHOW_SLOT / 2, "CENTER" },
        { L["See-Through"], 26 + cols.reset + GAP + cols.see / 2, "CENTER" },
    }) do
        local text = Theme.CreateLabel(head, "small", "heading")
        text:SetPoint(column[3], head, "BOTTOMRIGHT", -column[2], 14)
        text:SetText(column[1])
    end

    local function Switch(get, set)
        local switch = Widgets.CreateSwitch(kit.content, nil, function(on) set(on) end, get())
        kit:OnSync(function() switch:SetChecked(get()) end)
        return switch
    end
    local function ShowButton(command)
        return Widgets.CreateButton(kit.content, L["Show"], function() ns.HandleSlash(command) end,
            { width = math.max(56, OneMeasure(L["Show"]) + 24), height = 20 })
    end
    local function See(id)
        return { get = function() return ns.SeeThrough:Level(id) end,
            set = function(index) ns.SeeThrough:Set(id, index) end }
    end

    TableLine(kit, cols, L["Kills & Loot"], L["Goes dark again while your mouse is on it."],
        Switch(function() return not db().trackerHidden end, function(on) SettingsUI:SetTrackerShown(on) end),
        { get = function() return db().trackerSeeThrough == true and ns.TrackerUI:SeeThroughLevel() or 0 end,
          set = function(index)
              if index > 0 then ns.TrackerUI:SetSeeThroughLevel(index) end
              ns.TrackerUI:SetSeeThrough(index > 0)
          end },
        function() SettingsUI:ResetTrackerSpot() end)
    TableLine(kit, cols, L["Goals"], nil, ShowButton("goals"), See("goals"), "goals dock")
    local with = Theme.CreateLabel(kit.content, "small", "muted")
    with:SetText(L["With Goals"])
    TableLine(kit, cols, L["Where to Farm"], nil, with, See("places"), function() SettingsUI:ResetSpotsSpot() end)
    TableLine(kit, cols, L["Top 15"], nil, ShowButton("rankup show"), See("rankup"), "rankup reset")
    TableLine(kit, cols, L["Run Recap"], nil, nil, See("recap"), nil)
    TableLine(kit, cols, L["XP Bar"], nil,
        Switch(function() return ns.XPBarUI ~= nil and ns.XPBarUI.On() end, function(on) ns.XPBarUI:SetOn(on) end),
        See("xpbar"), "xpbar reset")
    TableLine(kit, cols, L["Loot Feed"], nil,
        Switch(function() return db().lootFeed == true end, function(on) ns.LootFeed:SetEnabled(on) end),
        See("lootfeed"), "lootfeed reset")
    if ns.RouteWindow then
        local route = Switch(function() return ns.RouteWindow.IsOn() end, function(on) ns.RouteWindow:SetOn(on) end)
        kit:OnSync(function() route:SetDisabled(not (ns.GatherRoute and ns.GatherRoute.IsOn())) end)
        TableLine(kit, cols, L["Route"], L["Shows while a route is running."], route, See("route"), "routewindow reset")
    end
    if ns.FishingPanel then
        TableLine(kit, cols, L["Fishing Panel"], nil,
            Switch(function() return db().fishingPanel == true end, function(on) ns.FishingPanel:SetEnabled(on) end),
            nil, function() ns.FishingPanel:ResetPlace() end)
    end
    if ns.ZoneBoard then
        TableLine(kit, cols, L["Zone Board"], nil,
            Switch(function() return ns.ZoneBoard.IsOn() end, function(on) ns.ZoneBoard:SetOn(on); kit:Sync() end),
            See("zoneboard"), "zone reset")
    end
    if ns.LevelUp then
        local mini = Switch(function() return ns.LevelUp.MiniOn() end, function(on) ns.LevelUp:SetMini(on) end)
        kit:OnSync(function() mini:SetDisabled(not ns.LevelUp.IsOn()) end)
        TableLine(kit, cols, L["Grind to 60"], nil, mini, See("levelup"),
            function() if ns.LevelUpMini then ns.LevelUpMini:ResetPlace() end end)
    end

    kit:Section(L["Kills & Loot"])
    kit:Pick(L["Size:"], nil, { { text = L["Full"], value = 1 }, { text = L["Slim Bar"], value = 2 } },
        function() return ns.SlimBar:Index() end, function(value) ns.SlimBar:Set(value) end)
    kit:Switch(L["Grow Upward:"], L["Kills & Loot keeps its bottom edge where you put it and grows up."],
        function() return db().trackerGrowUp == true end, function(on) ns.TrackerUI:SetGrowUp(on) end)

    kit:Section(L["Layout"])
    if ns.PanelStyle then
        local names = ns.PanelStyle.Names()
        kit:Pick(L["Panel Style:"], nil, { { text = names[1], value = 1 }, { text = names[2], value = 2 } },
            function() return ns.PanelStyle:Index() end, function(value) ns.PanelStyle:Set(value) end)
    end
    kit:Switch(L["Snap Panels:"], nil,
        function() return not ns.PanelSnap or ns.PanelSnap:IsOn() end,
        function(on) if ns.PanelSnap then ns.PanelSnap:SetOn(on) end end)
    if ns.PanelLock then
        kit:Switch(L["Lock Panels:"], nil,
            function() return ns.PanelLock.AllLocked() end,
            function(on) ns.PanelLock:SetAll(on) end)
    end
    kit:Button(L["Move Windows:"], L["Shows every Farmer piece at once so you can drag each one into place."],
        L["Move"], function() ns.HandleSlash("move") end)
end

SettingsUI.OnePage = OnePage

if ns.OneSettings then
    ns.OneSettings:Join("farmer", {
        name = "Farmer",
        order = 1,
        icon = [[Interface\Icons\Trade_Mining]],
        db = function() return ns.db end,
        write = WriteShared,
        set = function(choice, value)
            if not ns.db then return end
            if choice == "windowScale" then
                local previous = ns.db.windowScale or 100
                ns.db.windowScale = value
                SettingsUI:ApplyWindowScale(previous)
            elseif choice == "oneWindow" then
                SettingsUI:SetOneWindow(value == true)
            elseif choice == "resetWindows" then
                SettingsUI:ResetAllWindows()
            end
        end,
        restore = function() SettingsUI:RestoreDefaults() end,
        restoreReloads = true,
        restoreLabel = L["Farmer Settings:"],
        restoreHover = L["Puts Farmer's settings back to how they started. Your kills, loot, farms and goals stay."],
        parts = SettingsUI.OneSettingsParts,
        pages = SettingsUI.ONE_PAGES,
        page = function(pageKey, kit)
            local build = OnePage[pageKey]
            if build then build(kit) end
        end,
    })
end

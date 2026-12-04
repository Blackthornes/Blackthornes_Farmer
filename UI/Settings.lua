-- Blackthornes Farmer -- UI/Settings.lua
-- The settings window: every switch the addon has, in one place.
--
-- Built the way Tradeskills' Settings tab is (UI/SettingsPages.lua): pages
-- picked along the top, two columns of rows a page, a row being [label ..
-- control] on one line, and what it does in the row's tooltip or, with Show
-- descriptions ticked, underneath it. "Find a setting" searches every page.
--
-- Open it with /farm settings, right-click on the minimap button, the Settings
-- button in the search window, or from the game's own AddOns options list.
-- Every /farm command that changes something has a control here; the ones
-- that only list things in chat are typed (the owner, 2026-10-15).
--
-- Nothing here deletes anything. Wiping kill tallies, recorded loot, fishing,
-- gathering or map markers stays a typed two-word command, so a stray click
-- on this page can never cost data.

local _, ns = ...
local L = ns.L

local SettingsUI = ns.NewModule("SettingsUI")

local Theme = ns.Theme
local Widgets = ns.Widgets
local Util = ns.Util

local PADDING = 18
local HEADER = 36

local COLUMN_WIDTH = 310
local COLUMN_GAP = 18
-- Where the controls start: room for a label like "Kills and Loot Size:" in the
-- game's font, which runs wider than it looks.
local CONTROL_X = 170
-- As set above; FillBar may widen both to meet the switch along the top.
local BASE_COLUMN_WIDTH, BASE_CONTROL_X = COLUMN_WIDTH, CONTROL_X

-- Window sizes, in percent. Wide enough to matter on a 4K screen or a laptop,
-- narrow enough that neither end breaks the layout.
local SCALE_MIN = 70
local SCALE_MAX = 150
local SCALE_STEP = 10

local TITLE = "Blackthornes Farmer"

-- The pages along the top (UI/SettingsPages.lua), as Tradeskills' Settings
-- tab has them. Every setting kept its saved name; only its place moved.
local PAGES = {
    { key = "tally", text = L["KILLS"],
      tip = L["The kills and loot panel, the session timer, your top 15 and the XP bar"] },
    { key = "loot", text = L["LOOT"],
      tip = L["Recording what drops and its export, prices, fishing, bags and skinning"] },
    { key = "map", text = L["MAP"],
      tip = L["Node markers, sparkles, grinding camps, kill heat and the gather route"] },
    { key = "goals", text = L["GOALS"],
      tip = L["Your goals and the goal arrow"] },
    -- From here on, the pages every Blackthornes addon shares, in the same
    -- order in all five (the owner said build it, 2026-11-17). General
    -- joined Windows then; a saved "general" opens Windows.
    { key = "tooltips", text = L["TOOLTIPS"],
      tip = L["Lines Farmer adds to tooltips, and counts over mobs"] },
    { key = "sounds", text = L["SOUNDS"],
      tip = L["Every sound Farmer plays"] },
    { key = "panels", text = L["WINDOWS"],
      tip = L["Window size, Farmer's windows, and showing and putting back each small window"] },
    { key = "sharing", text = L["SHARING"],
      tip = L["Share kills, drop rates and gathering with your other account"] },
    -- The settings every Blackthornes addon shares; the same page in each.
    { key = "all", text = L["ALL ADDONS"] },
    { key = "about", text = L["ABOUT"],
      tip = L["How these addons are made, the version, the Discord and the other Blackthornes addons"] },
}

-- The switch wraps to a second line rather than grow the window past this.
SettingsUI.BAR_CAP = 724

-- Room for the Show column of the Windows table, tick and word.
SettingsUI.SHOW_ROOM = 110

-- Pages that were folded into others, and where their rows went: Windows
-- and Advanced into General (the owner, 2026-10-29), then General into
-- Windows (2026-11-17). A saved one opens the page its rows are on now.
-- Experimental held only Grind to 60, taken out 2026-11-27; a save that
-- was on it opens the first page.
SettingsUI.OLD_PAGES = { windows = "panels", advanced = "panels", general = "panels", experimental = "tally" }

--------------------------------------------------------------------------------
-- Layout helpers
--------------------------------------------------------------------------------

--- A wrapping line of small text under a row's control, for a status.
local function StatusText(row, y)
    local text = Theme.CreateLabel(row, "tiny", "muted")
    text:SetPoint("TOPLEFT", 0, y)
    text:SetWidth(COLUMN_WIDTH)
    text:SetJustifyH("LEFT")
    if text.SetWordWrap then text:SetWordWrap(true) end
    return text
end

--- Make room in a row for a second line of controls under its first, the
--- description moving down by `by`. Call it before anything changes the
--- row's description.
local function GrowRow(row, by)
    local top = row.compactHeight
    row.hint:ClearAllPoints()
    row.hint:SetPoint("TOPLEFT", 0, -(top + by))
    row.compactHeight = top + by
    row.fullHeight = row.fullHeight + by
    local described = ns.db and ns.db.settingsDescriptions == true
    row.shownHeight = described and row.fullHeight or row.compactHeight
    row:SetHeight(row.shownHeight)
end

--- A button on `row` that runs a /farm command, at `x` (CONTROL_X unless
--- given).
local function CommandButton(row, text, command, width, x)
    local button = Widgets.CreateButton(row, text, function()
        if type(command) == "function" then command() else ns.HandleSlash(command) end
    end, { width = width or 100, height = 20 })
    button:SetPoint("TOPLEFT", x or CONTROL_X, 0)
    return button
end

--- An Off, Shift or Always drop-down for one tooltip line (UI/TooltipShift.lua).
--- `isOn()` reads the line's own setting and `setOn(on)` is its old tick box.
local function TooltipShiftStepper(row, key, isOn, setOn)
    local Shift = ns.TooltipShift
    local names = Shift.NAMES
    local stepper = Widgets.CreatePickBar(row, {
        min = 0, max = 2, step = 1, value = Shift:Mode(isOn(), key),
        format = function(index) return names[index] end,
        onChange = function(index) Shift:Apply(index, key, isOn(), setOn) end,
    })
    ns.SettingsPages.FitStepper(stepper, { names[0], names[1], names[2] })
    stepper:SetPoint("TOPLEFT", CONTROL_X, -2)
    stepper.shiftKey, stepper.isOn = key, isOn
    return stepper
end

local function CommandRow(pages, page, column, label, description, buttonText, command)
    local row = pages:Row(page, column, label, description)
    return row, CommandButton(row, buttonText, command)
end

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

    -- This window too: it goes back to the middle of the screen.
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

    -- A spot picked for groups goes too; it goes back beside the group frames.
    db.trackerGroupX = nil
    db.trackerGroupY = nil

    -- With the search window or Settings laid into the one window, they stay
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

    if not hosted then self:RestorePosition() end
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
    "arrowCorpse", "arrowDanger", "arrowRoute", "arrowShown", "arrowSize", "arrowTeleports", "arrowTrail", "arrowTurnedOff", "autoOpen",
    "bagsFullNotice", "farmHud", "farmHudSize", "farmHudTurn", "fishingBar",
    "fishingPanel", "gatherRoute", "gatherRouteDraw", "gatherRouteZoneOnly",
    "goalSpotsDockMap", "goalSpotsSeeThrough", "goalsSeeThrough", "grindPins",
    "harvestPaused", "heatLevel", "heatMinimap", "heatWorld", "hideSkinning",
    "itemTooltip", "itemTooltipCraft", "keepPanel", "killPlates",
    "killPlatesSide", "killPlatesWorth", "killTimeTooltip", "killTooltip", "killTooltipDrops",
    "lastFarmOnSearch", "lootBeacon", "lootBeaconColor", "lootBeaconHeight",
    "lootBeaconWidth", "lootFeed", "lootFeedHold", "lootFeedHoldPicked",
    "lootFeedSeeThrough", "lootFeedWorth", "mapButton", "markerSize",
    "markersMinimap", "markersMyProfessions", "markersWorld", "nodeSparkle",
    "nodeSparkleBobber", "nodeSparkleColors", "nodeSparkleCorpses",
    "nodeSparkleHideIcon", "nodeSparkleMine", "nodeSparkleStyle",
    "nodeSparkleStylePicked", "nodeVoice", "oneKeyFishing", "openButton",
    "openNote", "otherPriceAddons", "panelStyle", "priceOrder",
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
    "zoneBoardAlertSound", "zoneBoardBanner", "zoneBoardFaces", "zoneBoardPing", "zoneBoardSeeThrough", "zoneBoardSkull", "zoneBoardTarget",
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

    -- Said after the reload, once.
    db.settingsRestored = true
    if type(ReloadUI) == "function" then
        ReloadUI()
    else
        self:SayRestored()
    end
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
--------------------------------------------------------------------------------


--- When the switch along the top is wider than the two columns, the
--- columns grow to meet it, so no empty strip is left down the right
--- (2026-10-22). Half the room goes to the labels, half to the controls.
function SettingsUI:FillBar()
    local pages = self.pages
    if not (pages and pages.BarWidth) then return end
    COLUMN_WIDTH, CONTROL_X = BASE_COLUMN_WIDTH, BASE_CONTROL_X
    local natural = PADDING * 2 + COLUMN_WIDTH * 2 + COLUMN_GAP
    local ok, bar = pcall(pages.BarWidth, pages)
    if not ok or type(bar) ~= "number" then bar = 0 end
    -- Settings is the window's last tab, so it fills the window's width too
    -- (asked before its own need is known, so it never feeds itself).
    local window = SettingsUI.WindowSize()
    local room = math.max(bar, window or 0)
    if room <= natural then return end
    local grow = math.floor((room - natural) / 2)
    COLUMN_WIDTH = COLUMN_WIDTH + grow
    CONTROL_X = CONTROL_X + math.floor(grow / 2)
    pages.opts.columnWidth = COLUMN_WIDTH
    pages.opts.controlX = CONTROL_X
    pages.columnX[2] = PADDING + COLUMN_WIDTH + COLUMN_GAP
end

--- The main window's width and height, or nil before it can say. Settings
--- is its last tab and opens at the same size (the owner, 2026-10-27).
function SettingsUI.WindowSize()
    local UI = ns.UI
    if not (UI and UI.WindowWidth and UI.WindowHeight) then return nil end
    local okW, width = pcall(UI.WindowWidth, UI)
    local okH, height = pcall(UI.WindowHeight, UI)
    if not (okW and okH and type(width) == "number" and type(height) == "number") then return nil end
    return width, height
end

--- After the pages fit themselves: keep what Settings needs (the main
--- window grows to it), then take the shared size, so every tab is one
--- size and Settings opens exactly in the window's place.
function SettingsUI:TakeWindowSize()
    local frame = self.frame
    if not frame then return end
    -- What the pages asked for: laid into the one window the frame fills
    -- the area, so its own size would only say how big the area is now.
    local pages = rawget(self, "pages")
    local need = pages and rawget(pages, "need")
    if type(need) == "table" then
        self.need = { need[1], need[2] }
    else
        self.need = { frame:GetWidth(), frame:GetHeight() }
    end
    local Tabs = ns.FarmerTabs
    if Tabs and Tabs.area then
        -- Inside the one window it fills the area, which grows instead.
        Tabs:Grow()
        return
    end
    local width, height = SettingsUI.WindowSize()
    if not width then return end
    if frame:GetWidth() ~= width then
        frame:SetWidth(width)
        local strip = rawget(self, "tabStrip")
        if strip and strip.SetRoom then strip:SetRoom(width - 2 * (ns.UI.TAB_INSET or 34)) end
    end
    if frame:GetHeight() ~= height then frame:SetHeight(height) end
    if ns.UI and rawget(ns.UI, "frame") and ns.UI.ApplySize then ns.UI:ApplySize() end
end

--- Give every stepper the widest one's width, never past `room`.
function SettingsUI.EvenSteppers(steppers, room)
    local widest = 0
    for _, stepper in ipairs(steppers) do
        local width = stepper.GetWidth and stepper:GetWidth()
        if type(width) == "number" and width > widest then widest = width end
    end
    if widest <= 0 then return end
    if type(room) == "number" and room > 0 then widest = math.min(widest, room) end
    for _, stepper in ipairs(steppers) do
        if stepper.SetWidth then stepper:SetWidth(widest) end
    end
    return widest
end

function SettingsUI:Build()
    if self.frame then return self.frame end

    local frame = CreateFrame("Frame", "BlackthornesFarmerSettings", UIParent)
    frame:SetSize(COLUMN_WIDTH * 2 + COLUMN_GAP + PADDING * 2, 600)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")

    Theme.Fill(frame, "window")
    -- The house frame (UI/Titanforged.lua): the gold rim and corner gems,
    -- the name on a plate across the top and a red close gem.
    if ns.Titanforged then
        self.trim = ns.Titanforged:Dress(frame, {
            -- The plate reads the addon's name on every tab.
            title = "Blackthornes Farmer",
            close = function() SettingsUI:Hide() end,
        })
        local left, right, top, bottom = ns.Titanforged.Reach(self.trim)
        if frame.SetClampRectInsets then
            pcall(frame.SetClampRectInsets, frame, -left, right, top, -bottom)
        end
    else
        Theme.Border(frame, "borderLit")
    end
    Theme.Halo(frame, 8, 0.10)

    -- The fold gem beside the close gem, as on every other tab
    -- (UI/FoldWindow.lua), so the corner never changes between tabs.
    if ns.FoldWindow then
        ns.FoldWindow:Add(frame, { key = "Settings", onToggle = function(folded)
            if not folded then SettingsUI:Refresh() end
        end })
    end
    -- And the swap gem left of it, as on every other tab (UI/SharedWindow.lua).
    if ns.SharedWindow and ns.SharedWindow.AddSwap then ns.SharedWindow.AddSwap(frame, "farmer") end

    frame:SetScript("OnDragStart", function(self)
        -- Land an opening still running, or it would pull the window back.
        ns.Motion:Stop(self, "open", true)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SettingsUI:SavePosition()
    end)

    -- Escape closes it, like the game's own windows (see UI/Main.lua for
    -- why the keyboard is not taken instead).
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BlackthornesFarmerSettings")
    end

    self.frame = frame
    self.controls = {}

    self:BuildHeader()

    self.pages = ns.SettingsPages.New(frame, {
        pages = PAGES,
        barCap = SettingsUI.BAR_CAP,
        top = HEADER + 4,
        bottom = 48,
        padding = PADDING,
        columnWidth = COLUMN_WIDTH,
        columnGap = COLUMN_GAP,
        controlX = CONTROL_X,
        db = function() return ns.db end,
    })
    self:FillBar()
    local fit = self.pages.Fit
    self.pages.Fit = function(pages, ...)
        fit(pages, ...)
        SettingsUI:TakeWindowSize()
    end

    -- Every +/- box and drop-down on every page comes out the same width,
    -- the widest one's, so they line up down the page (2026-10-22).
    local steppers = {}
    local makeStepper, makeChoice = Widgets.CreateStepper, Widgets.CreateChoice
    Widgets.CreateStepper = function(...)
        local stepper = makeStepper(...)
        steppers[#steppers + 1] = stepper
        return stepper
    end
    Widgets.CreateChoice = function(...)
        local choice = makeChoice(...)
        steppers[#steppers + 1] = choice
        return choice
    end
    local built, problem = pcall(function()
        local old = ns.db and SettingsUI.OLD_PAGES[ns.db.settingsPage or ""]
        if old then ns.db.settingsPage = old end
        self:BuildPanelsPage()
        self:BuildWindowsPage()
        self:BuildAdvancedPage()
        self:BuildTallyPage()
        self:BuildLootPage()
        self:BuildMapPage()
        self:BuildSharingPage()
        self:BuildAboutPage()
    end)
    Widgets.CreateStepper, Widgets.CreateChoice = makeStepper, makeChoice
    if not built then error(problem, 0) end
    SettingsUI.EvenSteppers(steppers, COLUMN_WIDTH - CONTROL_X)
    self.pages:Fit()

    -- The window's tabs hang below, Settings last on the right and lit
    -- (the owner, 2026-10-27: "Last tab on bottom right will always be
    -- settings"). Another tab opens the main window in this one's place.
    if ns.UI and ns.UI.Tabs and Widgets.CreateTabStrip then
        local inset = ns.UI.TAB_INSET or 34
        local strip = Widgets.CreateTabStrip(frame, ns.UI.Tabs(), function(key)
            SettingsUI:OpenTab(key)
        end, { width = frame:GetWidth() - 2 * inset, hanging = true })
        strip:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", inset, 0)
        strip:Select("settings")
        self.tabStrip = strip
    end
    if self.trim and ns.Titanforged and ns.Titanforged.Reach and frame.SetClampRectInsets then
        local left, right, top, bottom = ns.Titanforged.Reach(self.trim)
        pcall(frame.SetClampRectInsets, frame, -left, right, top, -math.max(bottom or 0, SettingsUI.TAB_HANG))
    end

    -- The house size grip under the bottom right corner
    -- (Widgets.CreateSizeGrip). It is the window's own scale, `windowScale`,
    -- shared by every tab; `settingsScale` stays in the save, unread.
    local below = 0
    if self.trim and ns.Titanforged and ns.Titanforged.Reach then
        local _, _, _, bottom = ns.Titanforged.Reach(self.trim)
        if type(bottom) == "number" then below = bottom end
    end
    Widgets.ApplySize(frame, ns.db and ns.db.windowScale)
    self.sizeGrip = Widgets.CreateSizeGrip(frame, {
        below = below,
        get = function() return ns.db and ns.db.windowScale end,
        save = function(percent) if ns.db then ns.db.windowScale = percent end end,
        done = function()
            SettingsUI:SavePosition()
            if ns.UI and ns.UI.ApplyScale then ns.UI:ApplyScale() end
        end,
    })

    local footer = Theme.CreateLabel(frame, "tiny", "dim")
    footer:SetPoint("BOTTOMLEFT", PADDING, 10)
    footer:SetPoint("BOTTOMRIGHT", -PADDING - 90, 10)
    -- Two lines if it needs them, rather than cut off.
    footer:SetHeight(26)
    footer:SetWordWrap(true)
    footer:SetJustifyV("BOTTOM")
    footer:SetText(L["Changes save as you make them."])
    self.footer = footer

    -- Inside the one window, closing Settings by itself closes it too.
    frame:HookScript("OnHide", function()
        if ns.FarmerTabs then ns.FarmerTabs:Closed(frame) end
    end)

    frame:Hide()
    return frame
end

function SettingsUI:BuildHeader()
    local frame = self.frame

    -- The window's name is on the plate across the top edge and the close
    -- gem on its corner (UI/Titanforged.lua), so the header keeps only the
    -- version, under the gem, over a gold rule fading from the left. Inside
    -- the rim, which a header out to the edge would cover.
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 8, -8)
    header:SetPoint("TOPRIGHT", -8, -8)
    header:SetHeight(HEADER - 8)

    -- The version sits at the foot, right, as in every addon (2026-10-29).
    local version = Theme.CreateLabel(frame, "tiny", "dim", "RIGHT")
    version:SetPoint("BOTTOMRIGHT", -PADDING, 12)
    version:SetText(ns.VersionLabel())

    local rule = header:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)
    Theme.SetGradientAlpha(rule, "HORIZONTAL", "accent", 0.6, 0.05)
end

--- UI: how the addon looks and where things sit.
--- A "Transparent" drop-down for one panel (UI/SeeThrough.lua) on a line of
--- the Windows table.
local function SeeThroughChoice(row, id, x)
    local names = ns.SeeThrough.Names()
    local stepper = Widgets.CreatePickBar(row, {
        min = 0, max = #ns.SeeThrough.LEVELS, step = 1, value = 0,
        format = function(index) return names[index] end,
        onChange = function(index) ns.SeeThrough:Set(id, index) end,
    })
    ns.SettingsPages.FitStepper(stepper, { names[0], names[1], names[2], names[3] })
    stepper:SetPoint("TOPLEFT", x, -2)
    return stepper
end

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
--- was; only the rows moved. The lines span both columns.
function SettingsUI:BuildPanelsPage()
    local controls = self.controls
    local pages = self.pages

    local wide = COLUMN_WIDTH * 2 + COLUMN_GAP
    local showX = CONTROL_X
    local clearX = showX + SettingsUI.SHOW_ROOM
    local spotX = clearX + (COLUMN_WIDTH - CONTROL_X) + 12
    local resetWidth = math.max(100, math.ceil(Theme.TextWidth("small", L["Reset Spot"])) + 28)
    self.tableX = { show = showX, clear = clearX, spot = spotX, wide = wide }

    -- The heads over the columns.
    local head = pages:Section("panels", 1, L["WINDOW"])
    head:SetWidth(wide)
    for _, column in ipairs({ { showX, L["SHOW"] }, { clearX, L["TRANSPARENT"] } }) do
        local label = Theme.CreateLabel(head, "tiny", "accent")
        label:SetPoint("TOPLEFT", column[1], 0)
        label:SetText(column[2])
    end
    local rule = Theme.CreateDivider(head, "border")
    rule:SetPoint("TOPLEFT", COLUMN_WIDTH, -14)
    rule:SetWidth(wide - COLUMN_WIDTH)

    local function Line(label, description)
        local row = pages:Row("panels", 1, label, description)
        row:SetWidth(wide)
        return row
    end
    local function Reset(row, command)
        return CommandButton(row, L["Reset Spot"], command, resetWidth, spotX)
    end
    local function With(row, text)
        local label = Theme.CreateLabel(row, "small", "muted")
        label:SetPoint("TOPLEFT", showX, -4)
        label:SetText(text)
        return label
    end
    self.tableLines = {}
    local lines = self.tableLines

    -- Kills & Loot. Its Transparent keeps its own saved keys.
    lines.tracker = Line(L["Kills & Loot:"],
        L["Lets the world show through the panel. It goes dark again while your mouse is on it."])
    controls.tracker = Widgets.CreateSwitch(lines.tracker, nil, function(checked)
        SettingsUI:SetTrackerShown(checked)
    end, true)
    controls.tracker:SetPoint("TOPLEFT", showX, -2)
    local names = ns.SeeThrough.Names()
    controls.seeThrough = Widgets.CreatePickBar(lines.tracker, {
        min = 0, max = #ns.TrackerUI.SEE_THROUGH_LEVELS, step = 1, value = 0,
        format = function(index) return names[index] end,
        onChange = function(index)
            if index > 0 then ns.TrackerUI:SetSeeThroughLevel(index) end
            ns.TrackerUI:SetSeeThrough(index > 0)
        end,
    })
    ns.SettingsPages.FitStepper(controls.seeThrough, { names[0], names[1], names[2], names[3] })
    controls.seeThrough:SetPoint("TOPLEFT", clearX, -2)
    controls.trackerReset = Reset(lines.tracker, function() SettingsUI:ResetTrackerSpot() end)

    -- Goals. Reset Spot is the old Dock: back under Kills & Loot.
    lines.goals = Line(L["Goals:"], nil)
    controls.goals = CommandButton(lines.goals, L["Show"], "goals", 64, showX)
    controls.goalsSeeThrough = SeeThroughChoice(lines.goals, "goals", clearX)
    controls.goalsDock = Reset(lines.goals, "goals dock")

    -- Where to Farm opens from a goal, so it has no Show of its own.
    lines.places = Line(L["Where to Farm:"], nil)
    With(lines.places, L["With Goals"])
    controls.goalSpotsSeeThrough = SeeThroughChoice(lines.places, "places", clearX)
    controls.goalSpotsReset = Reset(lines.places, function() SettingsUI:ResetSpotsSpot() end)

    lines.rankup = Line(L["Top 15:"], nil)
    controls.rankUpShow = CommandButton(lines.rankup, L["Show"], "rankup show", 64, showX)
    controls.rankUpSeeThrough = SeeThroughChoice(lines.rankup, "rankup", clearX)
    controls.rankUpReset = Reset(lines.rankup, "rankup reset")

    -- The Run Recap shows by itself beside Kills & Loot.
    lines.recap = Line(L["Run Recap:"], nil)
    controls.recapSeeThrough = SeeThroughChoice(lines.recap, "recap", clearX)

    lines.xpbar = Line(L["XP Bar:"],
        L["Shows your level, quest and rested XP, and about when you'll level. Drag it to move it."])
    controls.xpBar = Widgets.CreateSwitch(lines.xpbar, nil, function(checked)
        ns.XPBarUI:SetOn(checked)
    end, true)
    controls.xpBar:SetPoint("TOPLEFT", showX, -2)
    controls.xpBarSeeThrough = SeeThroughChoice(lines.xpbar, "xpbar", clearX)
    controls.xpBarReset = Reset(lines.xpbar, "xpbar reset")

    lines.lootfeed = Line(L["Loot Feed:"], nil)
    controls.lootFeed = Widgets.CreateSwitch(lines.lootfeed, nil, function(checked)
        ns.LootFeed:SetEnabled(checked)
    end, false)
    controls.lootFeed:SetPoint("TOPLEFT", showX, -2)
    controls.lootFeedSeeThrough = SeeThroughChoice(lines.lootfeed, "lootfeed", clearX)
    controls.lootFeedReset = Reset(lines.lootfeed, "lootfeed reset")

    -- The small route window (UI/RouteWindow.lua). Off unless ticked.
    lines.route = Line(L["Route Window:"],
        L["Shows while a route is running. Turn on Route Mode on the Herbs, Ore or Leather page and press Start Route."])
    controls.routeWindow = Widgets.CreateSwitch(lines.route, nil, function(checked)
        if ns.RouteWindow then ns.RouteWindow:SetOn(checked) end
    end, false)
    controls.routeWindow:SetPoint("TOPLEFT", showX, -2)
    controls.routeWindowSeeThrough = SeeThroughChoice(lines.route, "route", clearX)
    controls.routeWindowReset = Reset(lines.route, "routewindow reset")

    -- What you catch while you fish (UI/FishingPanel.lua).
    do
        lines.fishing = Line(L["Fishing Panel:"], nil)
        controls.fishingPanel = Widgets.CreateSwitch(lines.fishing, nil, function(checked)
            ns.FishingPanel:SetEnabled(checked)
        end, false)
        controls.fishingPanel:SetPoint("TOPLEFT", showX, -2)
        controls.fishingPanelReset = Reset(lines.fishing, function() ns.FishingPanel:ResetPlace() end)
    end

    -- The Zone Board (UI/ZoneBoard.lua). Shows only while it is ticked on
    -- the Map page.
    lines.zoneBoard = Line(L["Zone Board:"], nil)
    controls.zoneBoardShow = CommandButton(lines.zoneBoard, L["Show"], "zone", 64, showX)
    controls.zoneBoardSeeThrough = SeeThroughChoice(lines.zoneBoard, "zoneboard", clearX)
    controls.zoneBoardReset = Reset(lines.zoneBoard, "zone reset")



    -- The kills and loot panel's size, which its gold corner grip and
    -- /farm tracker size set too (the owner asked 2026-10-07): any percent
    -- from 50 to 150 on the stepper, one dragged to shown as it is, and
    -- Small, Normal and Large under it, the one in use lit green.
    local TrackerUI = ns.TrackerUI
    local trackerScaleRow = pages:Row("panels", 1, L["Kills and Loot Size:"],
        L["One line with your gold per hour. Put your mouse on it to see the whole list."])

    controls.trackerScale = Widgets.CreateStepper(trackerScaleRow, {
        min = TrackerUI and TrackerUI.SCALE_MIN or SCALE_MIN,
        max = TrackerUI and TrackerUI.SCALE_MAX or SCALE_MAX,
        step = SCALE_STEP, value = 100, exact = true,
        format = Percent,
        onChange = function(value)
            if TrackerUI and TrackerUI.SetScalePercent then
                TrackerUI:SetScalePercent(value)
            else
                local previous = ns.db.trackerScale or 100
                ns.db.trackerScale = value
                SettingsUI:ApplyTrackerScale(previous)
            end
        end,
    })
    controls.trackerScale:SetPoint("TOPLEFT", CONTROL_X, 0)

    -- The three named sizes, in a line under the stepper, ending where it
    -- ends. The row grows to fit them over its description. No hover: the
    -- names say it (the owner, 2026-10-15).
    controls.trackerSizes = {}
    local after
    for index = #(TrackerUI and TrackerUI.SIZES or {}), 1, -1 do
        local size = TrackerUI.SIZES[index]
        local button = Widgets.CreateButton(trackerScaleRow, size.text, function()
            ns.HandleSlash("tracker size " .. size.key)
        end, { width = 44, height = 18 })
        if after then
            button:SetPoint("RIGHT", after, "LEFT", -4, 0)
        else
            button:SetPoint("TOPRIGHT", controls.trackerScale, "BOTTOMRIGHT", 0, -4)
        end
        button.percent = size.percent
        controls.trackerSizes[index] = button
        after = button
    end
    if after then GrowRow(trackerScaleRow, 24) end

    -- Full Panel or Slim Bar (the owner said build it, 2026-11-26, and
    -- approved the words): the panel folded to one line that opens under
    -- the mouse (UI/SlimBar.lua). Full Panel unless picked.
    local slimNames = ns.SlimBar.Names()
    controls.trackerSlimBar = Widgets.CreatePickBar(trackerScaleRow, {
        min = 1, max = #ns.SlimBar.SIZES, step = 1, value = 1,
        format = function(index) return slimNames[index] end,
        onChange = function(index) ns.SlimBar:Set(index) end,
    })
    ns.SettingsPages.FitStepper(controls.trackerSlimBar, slimNames)
    controls.trackerSlimBar:SetPoint("TOPRIGHT", controls.trackerScale, "BOTTOMRIGHT", 0, -26)
    GrowRow(trackerScaleRow, 26)



    -- The owner, 2026-10-29: Kills & Loot, Goals and Where to Farm snap
    -- under each other into one column. On unless unticked (his call).
    local snapRow = pages:Row("panels", 1, L["Snap Panels:"], nil)
    controls.snapPanels = Widgets.CreateSwitch(snapRow, nil, function(checked)
        if ns.PanelSnap then ns.PanelSnap:SetOn(checked) end
    end, true)
    controls.snapPanels:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Panel Style (the owner said build it, 2026-11-21, and approved the
    -- words): Kills & Loot and Goals boxed, or like the game's quest list
    -- (UI/PanelStyle.lua). Boxed unless picked.
    local styleNames = ns.PanelStyle.Names()
    local panelStyleRow = pages:Row("panels", 1, L["Panel Style:"],
        L["Kills & Loot and Goals as plain text under the game's quest list."])
    controls.panelStyle = Widgets.CreatePickBar(panelStyleRow, {
        min = 1, max = #ns.PanelStyle.STYLES, step = 1, value = 1,
        format = function(index) return styleNames[index] end,
        onChange = function(index) ns.PanelStyle:Set(index) end,
    })
    ns.SettingsPages.FitStepper(controls.panelStyle, styleNames)
    controls.panelStyle:SetPoint("TOPLEFT", CONTROL_X, -2)
end

function SettingsUI:BuildWindowsPage()
    local controls = self.controls
    local pages = self.pages

    pages:Section("all", 1, L["ALL BLACKTHORNES ADDONS"])

    -- Asked 2026-10-10: the game's own look for players who would rather
    -- the windows matched the rest of their screen. Read at login, so it
    -- waits for /reload as Text size does. See UI/BlizzardLook.lua.
    local styleRow = pages:Row("all", 1, L["Window Style:"], nil)
    controls.windowStyle = SettingsUI:WindowStyleControl(styleRow)

    -- Bigger letters in the same windows, as Tradeskills has. Every size
    -- is read as text is drawn, so it waits for /reload.
    local textRow = pages:Row("all", 1, L["Text Size:"], nil)
    controls.textSize = ns.SettingsPages.TextSizeControl(textRow, CONTROL_X, function() return ns.db end)

    -- Look choices (the owner said build it, 2026-11-26): the same three
    -- rows in every Blackthornes addon, picked once for all of them. See
    -- UI/SharedChoices.lua.
    if ns.SharedChoices and ns.SharedChoices.LOOKS then
        local fontRow = pages:Row("all", 1, L["Font:"],
            L["House, Game or Clear. Clear is plain and easy to read, and it has Russian letters."])
        controls.lookFont = ns.SettingsPages.LookControl(fontRow, CONTROL_X, "font")
        local colorsRow = pages:Row("all", 1, L["Colors:"],
            L["Warm is the look today. Darker takes the warm tint out of the glass. Blue is the cool blue look from before."])
        controls.lookColors = ns.SettingsPages.LookControl(colorsRow, CONTROL_X, "colors")
        local foldRow = pages:Row("all", 1, L["Fold Gem:"],
            L["What a folded window turns into: the round button, or a small bar with its title."])
        controls.lookFold = ns.SettingsPages.LookControl(foldRow, CONTROL_X, "fold")
    end

    -- The minimap button always shows (the owner, 2026-10-15), so it has no
    -- row here any more.
    -- General joined Windows (2026-11-17): Window Size sits under the
    -- small windows' table, Farmer UI after it.
    local windowScaleRow = pages:Row("panels", 1, L["Window Size:"], nil)

    -- Any percent the window's grip can drag to, one dragged to shown as it is.
    controls.windowScale = Widgets.CreateStepper(windowScaleRow, {
        min = Widgets.SIZE_MIN or SCALE_MIN, max = Widgets.SIZE_MAX or SCALE_MAX,
        step = SCALE_STEP, value = 100, exact = true,
        format = Percent,
        onChange = function(value)
            local previous = ns.db.windowScale or 100
            ns.db.windowScale = value
            SettingsUI:ApplyWindowScale(previous)
        end,
    })
    controls.windowScale:SetPoint("TOPLEFT", CONTROL_X, 0)

    -- Every window and both panels follow it, so it sits with the windows
    -- rather than under the kill tally. The saved key keeps its old name.
    local effectsRow = pages:Row("all", 1, L["Effects:"], nil)

    local FX = ns.TrackerFX
    controls.effects = Widgets.CreatePickBar(effectsRow, {
        min = 1, max = #FX.LEVELS, step = 1, value = #FX.LEVELS,
        format = function(index) return FX.LEVEL_NAMES[FX.LEVELS[index]] end,
        onChange = function(index) FX:SetLevel(FX.LEVELS[index]) end,
    })
    controls.effects:SetPoint("TOPLEFT", CONTROL_X, 0)

    -- Mute All Sounds (a player asked, the owner said build it, 2026-11-12):
    -- one box quiets every sound every Blackthornes addon plays. Ticked here
    -- is ticked in all of them (UI/SharedChoices.lua).
    local muteRow = pages:Row("all", 1, L["Mute All Sounds:"], nil)
    controls.muteSounds = Widgets.CreateSwitch(muteRow, nil, function(checked)
        SettingsUI:SetMuteSounds(checked)
    end, false)
    controls.muteSounds:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- And again on top of Sounds (the owner said build it, 2026-11-17):
    -- the same switch, so ticking one ticks both.
    local muteHereRow = pages:Row("sounds", 1, L["Mute All Sounds:"], nil)
    controls.muteSoundsHere = Widgets.CreateSwitch(muteHereRow, nil, function(checked)
        SettingsUI:SetMuteSounds(checked)
    end, false)
    controls.muteSoundsHere:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A player asked (2026-10-28): one minimap button for every Blackthornes
    -- addon loaded. Ticked unless unticked; see UI/SharedMinimap.lua.
    local combineRow = pages:Row("all", 1, L["Combine Addon Buttons:"], nil)
    controls.combineButtons = Widgets.CreateSwitch(combineRow, nil, function(checked)
        if ns.SharedMinimap then ns.SharedMinimap.SetCombined(checked) end
    end, true)
    controls.combineButtons:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The one Blackthornes window (UI/SharedWindow.lua, the owner approved
    -- "One Window:", 2026-10-30): every Blackthornes addon in one window
    -- with a rail down its left side. On unless unticked; ticked here is
    -- ticked in every addon.
    local oneRow = pages:Row("all", 1, L["One Window:"], nil)
    controls.oneWindow = Widgets.CreateSwitch(oneRow, nil, function(checked)
        SettingsUI:SetOneWindow(checked)
    end, false)
    controls.oneWindow:SetPoint("TOPLEFT", CONTROL_X, -2)

    local positionRow = pages:Row("all", 1, L["Window Locations:"],
        L["Puts every Blackthornes window back where it started. Your settings and data stay the same."])

    local reset = Widgets.CreateButton(positionRow, L["Set Default"], function()
        ns.HandleSlash("windows reset")
    end, { width = 110, height = 20 })
    reset:SetPoint("TOPLEFT", CONTROL_X, 0)
    controls.resetPositions = reset

    local restoreRow = pages:Row("all", 1, L["Farmer Settings:"],
        L["Puts every Farmer setting back to how it started. Your kills, loot, farms and goals stay. So do your window locations and the choices on this page."])
    controls.restoreDefaults = SettingsUI.ConfirmButton(restoreRow, L["Set Default"], function()
        SettingsUI:RestoreDefaults()
    end, 110)
    controls.restoreDefaults:SetPoint("TOPLEFT", CONTROL_X, 0)

    pages:Section("panels", 1, L["FARMER UI"])

    -- Move Windows (the owner said yes to the mockup, 2026-11-26): every
    -- Farmer piece at once, to drag into place (UI/MoveWindows.lua).
    local _, moveButton = CommandRow(pages, "panels", 1, L["Move Windows:"],
        L["Shows every Farmer piece at once so you can drag each one into place."], L["Move"], "move")
    controls.moveWindows = moveButton

    local _, searchButton = CommandRow(pages, "panels", 1, L["Farmer:"], nil, L["Open"], function()
            -- /farm on its own toggles the window, so with it already open
            -- this closed it. It opens it, on the Search tab.
            ns.UI:Show()
            ns.UI:ShowTab("search")
        end)
    controls.openSearch = searchButton

    -- Names under the search box as you type (the owner said build it,
    -- 2026-11-26). On unless unticked.
    local namesRow = pages:Row("panels", 1, L["Names As You Type:"],
        L["Shows matching items, mobs and zones under the search box as you type."])
    controls.searchNames = Widgets.CreateSwitch(namesRow, nil, function(checked)
        ns.Search.SetSuggestOn(checked)
    end, true)
    controls.searchNames:SetPoint("TOPLEFT", CONTROL_X, -2)

    local _, rankingsButton = CommandRow(pages, "panels", 1, L["Rankings:"], nil, L["Open"], "rankings")
    controls.rankings = rankingsButton

    -- The owner, 2026-10-14: Rankings without the mobs found only in dungeons.
    local outsideRow = pages:Row("panels", 1, L["Skip Dungeon Mobs:"],
        L["Rankings leave out mobs you only found in dungeons and raids."])
    controls.rankingsOutside = Widgets.CreateSwitch(outsideRow, nil, function(checked)
        ns.Rankings:SetOutsideOnly(checked)
    end, false)
    controls.rankingsOutside:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The owner, 2026-10-18: worth per kill without Uncommon and better
    -- drops; 2026-11-18, a drop-down of which rarity and better to leave out.
    local excludeRow = pages:Row("panels", 1, L["Exclude Rarity:"],
        L["Worth per kill leaves out drops of this rarity and better. Pick Rare and Above to count greens but not blues or purples."])
    local excludeOptions = ns.Rankings.ExcludeOptions()
    local excludeWidest = 0
    for _, option in ipairs(excludeOptions) do
        excludeWidest = math.max(excludeWidest, Theme.TextWidth("small", option.plain) or 0)
    end
    controls.rankingsExclude = Widgets.CreatePickDropdown(excludeRow, excludeOptions, function(value)
        ns.Rankings:SetExclude(value)
    end, { width = math.max(140, math.ceil(excludeWidest) + 34) })
    controls.rankingsExclude:SetPoint("TOPLEFT", CONTROL_X, 0)

    -- The owner, 2026-11-15: worth per kill at vendor prices only.
    local vendorRow = pages:Row("panels", 1, L["Vendor Prices Only:"],
        L["Worth per kill counts what a vendor pays, not the auction house. Things a vendor won't buy count as nothing."])
    controls.rankingsVendorOnly = Widgets.CreateSwitch(vendorRow, nil, function(checked)
        ns.Rankings:SetVendorOnly(checked)
    end, false)
    controls.rankingsVendorOnly:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The owner, 2026-11-23: Rankings with only mobs near your level.
    local nearRow = pages:Row("panels", 1, L["Near My Level:"],
        L.Format("Rankings show only mobs from %d levels below you to %d above.",
            ns.Rankings.NEAR_BELOW, ns.Rankings.NEAR_ABOVE))
    controls.rankingsNearLevel = Widgets.CreateSwitch(nearRow, nil, function(checked)
        ns.Rankings:SetNearLevel(checked)
    end, false)
    controls.rankingsNearLevel:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The owner, 2026-12-03: Rankings with only the kills you made.
    local mineRow = pages:Row("panels", 1, L["My Data Only:"],
        L["Rankings count only kills you made yourself."])
    controls.rankingsMineOnly = Widgets.CreateSwitch(mineRow, nil, function(checked)
        ns.Rankings:SetMineOnly(checked)
    end, false)
    controls.rankingsMineOnly:SetPoint("TOPLEFT", CONTROL_X, -2)

    local _, statsButton = CommandRow(pages, "panels", 1, L["Stats:"], nil, L["Open"], "charts")
    controls.statsTab = statsButton
end

-- The window styles in the order the stepper steps through them.
local WINDOW_STYLES = { "titanforged", "blizzard" }
local WINDOW_STYLE_NAMES = { titanforged = "Titanforged", blizzard = "Blizzard" }

--- The Window style row's control: a drop-down of Titanforged and
--- Blizzard, as Text size beside it is, with Reload under it while the
--- pick differs from what is drawn. :Sync() reads the saved pick back.
function SettingsUI:WindowStyleControl(row)
    local Look = ns.BlizzardLook
    local function Drawn() return Look and Look.Style() or "titanforged" end

    local reload
    local stepper = Widgets.CreatePickBar(row, {
        min = 1, max = #WINDOW_STYLES, step = 1,
        format = function(value) return WINDOW_STYLE_NAMES[WINDOW_STYLES[value]] end,
        onChange = function(value)
            ns.db.windowStyle = WINDOW_STYLES[value]
            if ns.SharedChoices then ns.SharedChoices:Changed("windowStyle", WINDOW_STYLES[value]) end
            reload:SetShown(WINDOW_STYLES[value] ~= Drawn())
        end,
    })
    ns.SettingsPages.FitStepper(stepper, WINDOW_STYLE_NAMES)
    stepper:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- ReloadUI is allowed from a click, and saves everything first.
    reload = Widgets.CreateButton(row, L["Reload"], function()
        if ReloadUI then ReloadUI() end
    end, { width = 60, height = 20 })
    ns.SettingsPages.ReloadUnder(row, stepper, reload)
    reload:Hide()
    stepper.reload = reload

    function stepper:Sync()
        local wanted = Look and Look.Wanted() or "titanforged"
        local index = 1
        for i, key in ipairs(WINDOW_STYLES) do
            if key == wanted then index = i end
        end
        self:SetValue(index, true)
        reload:SetShown(wanted ~= Drawn())
    end

    return stepper
end

--- Kills: the kills and loot panel and what it says.
function SettingsUI:BuildTallyPage()
    local controls = self.controls
    local pages = self.pages

    pages:Section("tally", 1, L["KILLS AND LOOT"])


    -- Only what the panel shows: every tally stays, so it is no reset. The
    -- button has its own hover, so the row has none.
    local clearRow = pages:Row("tally", 1, L["Clear Panel:"], nil)

    controls.clearPanel = ns.TrackerUI.ClearButton(clearRow, 64, 20)
    controls.clearPanel:SetPoint("TOPLEFT", CONTROL_X, 0)

    -- Off by default: the panel starts empty at every login and /reload.
    local keepRow = pages:Row("tally", 1, L["Keep After Logout:"],
        L["Keeps the panel's kills and loot until you clear it."])

    controls.keepPanel = Widgets.CreateSwitch(keepRow, nil, function(checked)
        ns.db.keepPanel = checked
    end, false)
    controls.keepPanel:SetPoint("TOPLEFT", CONTROL_X, -2)

    local groupRow = pages:Row("tally", 1, L["Move in a Group:"],
        L["Moves the panel away from party and raid frames. Drag it while in a group to pick the spot."])

    controls.dodgeGroup = Widgets.CreateSwitch(groupRow, nil, function(checked)
        ns.TrackerUI:SetDodgeGroup(checked)
    end, true)
    controls.dodgeGroup:SetPoint("TOPLEFT", CONTROL_X, -2)

    local reportRow = pages:Row("tally", 1, L["Kills in Chat:"],
        L["Adds a line to your chat for each kill."])

    controls.report = Widgets.CreateSwitch(reportRow, nil, function(checked)
        ns.db.trackerReport = checked
    end, false)
    controls.report:SetPoint("TOPLEFT", CONTROL_X, -2)

    pages:Section("sounds", 1, L["KILLS AND LOOT"])

    local celebrateRow = pages:Row("sounds", 1, L["Milestone Fanfare:"],
        L["A cheer when a mob, fishing spot or node hits 20 and its drop rates show."])

    controls.celebrate = Widgets.CreateSwitch(celebrateRow, nil, function(checked)
        ns.db.trackerCelebrate = checked
    end, true)
    controls.celebrate:SetPoint("TOPLEFT", CONTROL_X, -2)

    local rareRow = pages:Row("sounds", 1, L["Rare Drop Sound:"],
        L["A chime when something green or better drops."])

    controls.rareSound = Widgets.CreateSwitch(rareRow, nil, function(checked)
        ns.db.trackerRareSound = checked
    end, true)
    controls.rareSound:SetPoint("TOPLEFT", CONTROL_X, -2)

    local rankUpRow = pages:Row("tally", 1, L["Rank-Up Pop-Up:"],
        L["Shows your top 15 for a moment when a kill moves a mob up."])

    controls.rankUp = Widgets.CreateSwitch(rankUpRow, nil, function(checked)
        ns.db.rankUpPopup = checked
        if not checked and ns.RankUpUI then ns.RankUpUI:Hide() end
    end, true)
    controls.rankUp:SetPoint("TOPLEFT", CONTROL_X, -2)

    local rankUpSoundRow = pages:Row("sounds", 1, L["Rank-Up Sound:"],
        L["A chime when a mob moves up your top 15."])

    controls.rankUpSound = Widgets.CreateSwitch(rankUpSoundRow, nil, function(checked)
        ns.db.rankUpSound = checked
    end, true)
    controls.rankUpSound:SetPoint("TOPLEFT", CONTROL_X, -2)

    local bestRow = pages:Row("sounds", 1, L["Best Session Cheer:"],
        L["A cheer when you beat your best gold an hour."])

    controls.statsBestCheer = Widgets.CreateSwitch(bestRow, nil, function(checked)
        ns.db.statsBestCheer = checked
    end, true)
    controls.statsBestCheer:SetPoint("TOPLEFT", CONTROL_X, -2)

    local voiceRow = pages:Row("sounds", 1, L["Voice Lines:"],
        L["A voice cheers big drops and finished goals."])

    controls.voice = Widgets.CreateSwitch(voiceRow, nil, function(checked)
        ns.db.trackerVoice = checked
    end, true)
    controls.voice:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The session timer (Logic/SessionTimer.lua, the owner said build it
    -- 2026-11-15): off unless ticked, so Kills & Loot is as it was.
    pages:Section("tally", 1, L["SESSION TIMER"])

    local timerRow = pages:Row("tally", 1, L["Session Timer:"], nil)
    controls.sessionTimer = Widgets.CreateSwitch(timerRow, nil, function(checked)
        ns.SessionTimer:SetOn(checked)
        if controls.sessionTimerAutoPause then
            controls.sessionTimerAutoPause:SetDisabled(not checked)
        end
    end, false)
    controls.sessionTimer:SetPoint("TOPLEFT", CONTROL_X, -2)

    local awayRow = pages:Row("tally", 1, L["Pause When Away:"],
        L["Stops the clock on flights, loading screens and when you're away."])
    controls.sessionTimerAutoPause = Widgets.CreateSwitch(awayRow, nil, function(checked)
        ns.SessionTimer:SetAutoPause(checked)
    end, true)
    controls.sessionTimerAutoPause:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The run graph and the Run Recap that stays (the owner said build it,
    -- 2026-11-26, and approved the words). Both on unless unticked.
    local graphRow = pages:Row("tally", 1, L["Run Graph:"],
        L["A small graph of your gold per hour on Kills & Loot."])
    controls.runGraph = Widgets.CreateSwitch(graphRow, nil, function(checked)
        ns.RunGraph:SetOn(checked)
    end, true)
    controls.runGraph:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Grow Upward: the panel keeps its bottom edge and grows up (the owner
    -- said build it as an option, 2026-11-30). Off unless switched on.
    local growRow = pages:Row("tally", 1, L["Grow Upward:"],
        L["Kills & Loot keeps its bottom edge where you put it and grows up."])
    controls.trackerGrowUp = Widgets.CreateSwitch(growRow, nil, function(checked)
        ns.TrackerUI:SetGrowUp(checked)
    end, false)
    controls.trackerGrowUp:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Run Recap: the card, a chat line or nothing (the owner said build it
    -- from the mockup farmer-run-recap-choice, 2026-12-03).
    local recapRow = pages:Row("tally", 1, L["Run Recap:"],
        L["What you see when a run ends."])
    local recapOptions = {
        { text = L["Card"], plain = L["Card"], value = "card" },
        { text = L["Chat Line"], plain = L["Chat Line"], value = "chat" },
        { text = L["Off"], plain = L["Off"], value = "off" },
    }
    local recapWidest = 0
    for _, option in ipairs(recapOptions) do
        recapWidest = math.max(recapWidest, Theme.TextWidth("small", option.plain) or 0)
    end
    controls.recapShow = Widgets.CreatePickDropdown(recapRow, recapOptions, function(value)
        ns.RecapUI:SetMode(value)
        if controls.recapStays then controls.recapStays:SetDisabled(value ~= "card") end
    end, { width = math.max(120, math.ceil(recapWidest) + 34) })
    controls.recapShow:SetPoint("TOPLEFT", CONTROL_X, 0)

    local staysRow = pages:Row("tally", 1, L["Run Recap Stays:"],
        L["The Run Recap stays until you close it."])
    controls.recapStays = Widgets.CreateSwitch(staysRow, nil, function(checked)
        ns.RecapUI:SetStays(checked)
    end, true)
    controls.recapStays:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The mob you last looted, as the commands read it with no name. The
    -- chat-only lists stay typed commands (the owner, 2026-10-15).
    pages:Section("tally", 2, L["LAST MOB"])

    local _, lootButton = CommandRow(pages, "tally", 2, L["Loot Table:"],
        L["The full loot table of the mob you last looted."], L["Open"], "loot")
    controls.lootTable = lootButton

    pages:Section("tally", 2, L["TOP 15"])


    -- After an auction scan (Logic/TopFarm.lua, the owner asked 2026-10-14).
    local topFarmRow = pages:Row("tally", 2, L["After an Auction Scan:"],
        L["Your top 15 updates to the new prices after a scan. Only mobs you've killed 20 times count."])
    controls.topFarm = Widgets.CreateSwitch(topFarmRow, nil, function(checked)
        ns.TopFarm:SetOn(checked)
    end, true)
    controls.topFarm:SetPoint("TOPLEFT", CONTROL_X, -2)
    controls.topFarmTry = CommandButton(topFarmRow, L["Try"], "topfarm test", 60, CONTROL_X + 70)

    -- The XP bar (UI/XPBar.lua, the owner asked 2026-10-13).
    pages:Section("tally", 2, L["XP BAR"])


    pages:Section("sounds", 2, L["XP BAR"])

    local cheerRow = pages:Row("sounds", 2, L["Level-Up Cheer:"],
        L["A card when you level up."])
    controls.xpBarCheer = Widgets.CreateSwitch(cheerRow, nil, function(checked)
        ns.db.xpBarCheer = checked
    end, true)
    controls.xpBarCheer:SetPoint("TOPLEFT", CONTROL_X, -2)
    controls.xpBarTry = CommandButton(cheerRow, L["Try"], "xpbar try", 60, CONTROL_X + 70)

    local chimeRow = pages:Row("sounds", 2, L["Chime Every Tenth:"],
        L["A soft chime at each tenth of a level."])
    controls.xpBarChime = Widgets.CreateSwitch(chimeRow, nil, function(checked)
        ns.db.xpBarChime = checked
    end, true)
    controls.xpBarChime:SetPoint("TOPLEFT", CONTROL_X, -2)

    local gameRow = pages:Row("tally", 2, L["Hide Game's XP Bar:"],
        L["Hides the game's XP and reputation bars while yours shows."])
    controls.xpBarHideGame = Widgets.CreateSwitch(gameRow, nil, function(checked)
        ns.XPBarUI:SetHideGame(checked)
    end, false)
    controls.xpBarHideGame:SetPoint("TOPLEFT", CONTROL_X, -2)

end

--- Loot: recording what drops, its export, fishing and gathering.
function SettingsUI:BuildLootPage()
    local controls = self.controls
    local pages = self.pages

    pages:Section("loot", 1, L["LOOT RECORDING"])

    local recordRow = pages:Row("loot", 1, L["Record Drops:"],
        L["Counts what each corpse drops, so drop rates come from your own play."])

    controls.record = Widgets.CreateSwitch(recordRow, nil, function(checked)
        SettingsUI:SetRecording(checked)
    end, true)
    controls.record:SetPoint("TOPLEFT", CONTROL_X, -2)

    self.recordRow = recordRow

    -- How much is recorded, and the button that hands it back.
    local block = CreateFrame("Frame", nil, pages.pages.loot.content)
    block:SetSize(COLUMN_WIDTH, 44)
    block.fixedHeight = 44
    pages:Place("loot", 1, block, -4)

    local summary = Theme.CreateLabel(block, "small", "text")
    summary:SetPoint("TOPLEFT", 0, 0)
    summary:SetWidth(COLUMN_WIDTH)
    self.harvestSummary = summary

    local export = Widgets.CreateButton(block, L["Export"], function()
        ns.UI:ShowExport(ns.Harvest:ExportAll(), L["Export: everything you looted"])
    end, { width = 80, height = 20 })
    export:SetPoint("TOPLEFT", 0, -22)
    controls.export = export

    -- Kept to the column beside the button, on two lines if the font needs
    -- them: on one it ran past the window's right edge.
    local exportHint = Theme.CreateLabel(block, "tiny", "dim")
    exportHint:SetPoint("LEFT", export, "RIGHT", 8, 0)
    exportHint:SetWidth(COLUMN_WIDTH - export:GetWidth() - 8)
    exportHint:SetWordWrap(true)
    exportHint:SetText(L["Your recorded loot as a data file."])
    self.exportHint = exportHint
    pages:Searchable("loot", block, L["export recorded loot data file"])

    local _, csvButton = CommandRow(pages, "loot", 1, L["Spreadsheet (CSV):"],
        L["Your loot, kills, gathering and fishing counts to paste into a spreadsheet."],
        L["Export"], "export csv")
    controls.exportCsv = csvButton

    -- The checks are typed only, as /farm harvest check (the owner,
    -- 2026-10-23); the chat-only lists are too (2026-10-15).

    -- Without Tradeskills (the owner asked 2026-10-12).
    pages:Section("loot", 1, L["PRICES"])

    local otherRow = pages:Row("loot", 1, L["TSM and Auctionator:"],
        L["Prices your drops with TradeSkillMaster or Auctionator when Tradeskills isn't loaded."])

    controls.otherPriceAddons = Widgets.CreateSwitch(otherRow, nil, function(checked)
        ns.Value:SetUsesOtherAddons(checked)
    end, true)
    controls.otherPriceAddons:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Which of them is asked first (the owner, 2026-10-26).
    local orderRow = pages:Row("loot", 1, L["Price Order:"],
        L["Only used when Tradeskills is off. With Tradeskills on, Farmer uses the same prices Tradeskills shows."])
    local orderNames = { L["TSM First"], L["Auctionator First"] }
    controls.priceOrder = Widgets.CreatePickBar(orderRow, {
        min = 1, max = 2, step = 1, value = 1,
        format = function(index) return orderNames[index] end,
        onChange = function(index) ns.Value:SetPriceOrder(index == 2 and "auctionator" or "tsm") end,
    })
    ns.SettingsPages.FitStepper(controls.priceOrder, orderNames)
    controls.priceOrder:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The TSM price read instead of DBMarket (a player asked, the owner
    -- said build it, 2026-11-13). Saved when the box loses the keyboard.
    local sourceRow = pages:Row("loot", 1, L["TSM Price Source:"],
        L["The TSM price to use, like DBRecent or DBMarket. You can also type one of your own TSM custom prices."])
    GrowRow(sourceRow, 26)
    local source = Widgets.CreateSearchBox(sourceRow, "DBRecent", nil, nil, { plain = true })
    source:SetPoint("TOPLEFT", 0, -26)
    source:SetWidth(COLUMN_WIDTH)
    source:SetHeight(20)
    source.editBox:HookScript("OnEditFocusLost", function(box)
        local text = box:GetText()
        if (text or "") ~= (ns.db and ns.db.tsmPriceSource or "") then
            ns.Value:SetTSMSource(text)
            SettingsUI:Refresh()
        end
    end)
    source.editBox:HookScript("OnEscapePressed", function()
        source:SetText(ns.db and ns.db.tsmPriceSource or "")
    end)
    controls.tsmSourceRow = sourceRow
    controls.tsmPriceSource = source
    -- Says so when TSM doesn't know what was typed.
    GrowRow(sourceRow, 18)
    controls.tsmSourceNote = StatusText(sourceRow, -50)

    -- A second TSM price for gear that binds when worn (a player asked, the
    -- owner said build it, 2026-11-14). Empty reads the box above, whose
    -- source shows dim in it.
    local gearRow = pages:Row("loot", 1, L["TSM BoE Price Source:"],
        L["Used for gear that binds when worn. Leave it empty to use your TSM Price Source."])
    GrowRow(gearRow, 26)
    local gear = Widgets.CreateSearchBox(gearRow, "DBRecent", nil, nil, { plain = true })
    gear:SetPoint("TOPLEFT", 0, -26)
    gear:SetWidth(COLUMN_WIDTH)
    gear:SetHeight(20)
    gear.editBox:HookScript("OnEditFocusLost", function(box)
        local text = box:GetText()
        if (text or "") ~= (ns.db and ns.db.tsmGearPriceSource or "") then
            ns.Value:SetTSMGearSource(text)
            SettingsUI:Refresh()
        end
    end)
    gear.editBox:HookScript("OnEscapePressed", function()
        gear:SetText(ns.db and ns.db.tsmGearPriceSource or "")
    end)
    controls.tsmGearRow = gearRow
    controls.tsmGearPriceSource = gear
    GrowRow(gearRow, 18)
    controls.tsmGearNote = StatusText(gearRow, -50)

    -- How often green gear and better drops, by mob level (2026-10-13).
    pages:Section("loot", 1, L["WORLD DROPS"])

    local worldRow = pages:Row("loot", 1, L["World Drops:"],
        L["How often kills drop green gear or better, by mob level."])
    controls.worldDrops = Widgets.CreateSwitch(worldRow, nil, function(checked)
        ns.WorldDrops:SetEnabled(checked)
    end, true)
    controls.worldDrops:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The loot feed (a player asked, the owner said build it 2026-10-19).
    pages:Section("loot", 1, L["LOOT FEED"])


    local holdRow = pages:Row("loot", 1, L["Show For:"], nil)
    local function Seconds(value) return L.Format("%d seconds", value) end
    controls.lootFeedHold = Widgets.CreateStepper(holdRow, {
        min = ns.LootFeed.HOLD_MIN, max = ns.LootFeed.HOLD_MAX, step = 1, value = ns.LootFeed.HOLD,
        format = Seconds,
        onChange = function(value) ns.LootFeed:SetHold(value) end,
    })
    ns.SettingsPages.FitStepper(controls.lootFeedHold, { Seconds(ns.LootFeed.HOLD_MAX) })
    controls.lootFeedHold:SetPoint("TOPLEFT", CONTROL_X, -2)

    local worthRow = pages:Row("loot", 1, L["Show Worth:"], nil)
    controls.lootFeedWorth = Widgets.CreateSwitch(worthRow, nil, function(checked)
        ns.LootFeed:SetShowsWorth(checked)
    end, true)
    controls.lootFeedWorth:SetPoint("TOPLEFT", CONTROL_X, -2)

    local placeRow = pages:Row("loot", 1, L["Feed Place:"], nil)
    controls.lootFeedMove = CommandButton(placeRow, L["Move"], "lootfeed move", 70)

    -- Cast and Add Lure while a fishing pole is held (the owner said build
    -- it 2026-10-26).
    pages:Section("loot", 1, L["FISHING"])

    local fishBarRow = pages:Row("loot", 1, L["Fishing Buttons:"],
        L["Shows Cast and Add Lure while you hold a fishing pole."])
    controls.fishingBar = Widgets.CreateSwitch(fishBarRow, nil, function(checked)
        ns.FishingBar:SetEnabled(checked)
    end, false)
    controls.fishingBar:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- One key to lure, cast and reel in (from Classic Era Farmer, 2026-10-31).
    local oneKeyRow = pages:Row("loot", 1, L["One Key Fishing:"],
        L["Press your Fish key to put on a lure, cast, and reel in. Set the key in the game's Key Bindings."])
    controls.oneKeyFishing = Widgets.CreateSwitch(oneKeyRow, nil, function(checked)
        ns.OneKeyFishing:SetEnabled(checked)
    end, false)
    controls.oneKeyFishing:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- What you catch while you fish (a player asked, the owner said build it, 2026-11-02).

    -- Drops only (a player asked, the owner agreed 2026-10-11).
    pages:Section("loot", 2, L["SKINNING"])

    local skinningRow = pages:Row("loot", 2, L["Hide Skinning:"],
        L["Leaves leather, hides and scales out of drops, kill worth, Rankings and Grind. You can still search for them."])

    controls.hideSkinning = Widgets.CreateSwitch(skinningRow, nil, function(checked)
        ns.DB:SetShowSkinning(not checked)
    end, true)
    controls.hideSkinning:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The hide list (the owner asked 2026-10-11 for a blacklist).
    local _, hiddenButton = CommandRow(pages, "loot", 2, L["Hidden:"],
        L["Mobs, nodes and items you hid. Right-click one in a list to hide it."], L["Show"], "hidden")
    controls.hidden = hiddenButton

    -- The bag helpers have their own heading; they sat under SKINNING.
    pages:Section("loot", 2, L["BAGS"])

    local trashRow = pages:Row("loot", 2, L["Trash Can:"],
        L["When your bags are full, a gold can marks the item worth the least. Click it to pick the item up."])
    controls.trashCan = Widgets.CreateSwitch(trashRow, nil, function(checked)
        ns.Trash:SetEnabled(checked)
    end, true)
    controls.trashCan:SetPoint("TOPLEFT", CONTROL_X, -2)

    local openRow = pages:Row("loot", 2, L["Opening Note:"],
        L["A note when you open a clam, sack or lockbox. After 10 it shows what one is worth."])
    controls.openNote = Widgets.CreateSwitch(openRow, nil, function(checked)
        ns.OpenNote:SetEnabled(checked)
    end, true)
    controls.openNote:SetPoint("TOPLEFT", CONTROL_X, -2)
    local bagsFullRow = pages:Row("loot", 2, L["Bags Full Notice:"],
        L["A notice on screen when your bags fill up."])
    controls.bagsFull = Widgets.CreateSwitch(bagsFullRow, nil, function(checked)
        ns.BagsFull:SetEnabled(checked)
    end, true)
    controls.bagsFull:SetPoint("TOPLEFT", CONTROL_X, -2)
    controls.bagsFullTry = CommandButton(bagsFullRow, L["Try"], "bagsfull test", 60, CONTROL_X + 70)
    local openButtonRow = pages:Row("loot", 2, L["Open Button:"],
        L["A button on the Kills & Loot panel opens clams, sacks and lockboxes, one per click."])
    controls.openButton = Widgets.CreateSwitch(openButtonRow, nil, function(checked)
        ns.OpenButton:SetEnabled(checked)
    end, true)
    controls.openButton:SetPoint("TOPLEFT", CONTROL_X, -2)
    local autoOpenRow = pages:Row("loot", 2, L["Open Automatically:"],
        L["This setting will open clams and bags you loot automatically."])
    controls.autoOpen = Widgets.CreateSwitch(autoOpenRow, nil, function(checked)
        ns.OpenButton:SetAuto(checked)
    end, false)
    controls.autoOpen:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A beam over the body you can loot (a player asked, the owner said
    -- build it from a mockup, 2026-11-09). UI/NodeSparkle.lua.
    pages:Section("loot", 2, L["LOOT BEACONS"])

    local Sparkle = ns.NodeSparkle
    local beaconRow = pages:Row("loot", 2, L["Loot Beacons:"],
        L["A beam of light rises off a body you can loot. It lights the one in front of you, then the next as you loot."])
    controls.lootBeacon = Widgets.CreateSwitch(beaconRow, nil, function(checked)
        Sparkle:SetLoot(checked)
    end, false)
    controls.lootBeacon:SetPoint("TOPLEFT", CONTROL_X, -2)

    local colorNames = {}
    for i, key in ipairs(Sparkle.LOOT_COLOR_ORDER) do colorNames[i] = Sparkle.LootColorLabel(key) end
    local colorRow = pages:Row("loot", 2, L["Beacon Color:"], nil)
    controls.lootBeaconColor = Widgets.CreatePickBar(colorRow, {
        min = 1, max = #Sparkle.LOOT_COLOR_ORDER, step = 1, value = 1,
        format = function(index) return colorNames[index] end,
        onChange = function(index) Sparkle:SetLootColor(Sparkle.LOOT_COLOR_ORDER[index]) end,
    })
    ns.SettingsPages.FitStepper(controls.lootBeaconColor, colorNames)
    controls.lootBeaconColor:SetPoint("TOPLEFT", CONTROL_X, -2)

    local heightRow = pages:Row("loot", 2, L["Beacon Height:"], nil)
    controls.lootBeaconHeight = Widgets.CreateStepper(heightRow, {
        min = Sparkle.LOOT_SIZE_MIN, max = Sparkle.LOOT_SIZE_MAX, step = Sparkle.LOOT_SIZE_STEP,
        value = 100, format = Percent,
        onChange = function(value) Sparkle:SetLootHeight(value) end,
    })
    ns.SettingsPages.FitStepper(controls.lootBeaconHeight, { Percent(Sparkle.LOOT_SIZE_MAX) })
    controls.lootBeaconHeight:SetPoint("TOPLEFT", CONTROL_X, -2)

    local widthRow = pages:Row("loot", 2, L["Beacon Width:"], nil)
    controls.lootBeaconWidth = Widgets.CreateStepper(widthRow, {
        min = Sparkle.LOOT_SIZE_MIN, max = Sparkle.LOOT_SIZE_MAX, step = Sparkle.LOOT_SIZE_STEP,
        value = 100, format = Percent,
        onChange = function(value) Sparkle:SetLootWidth(value) end,
    })
    ns.SettingsPages.FitStepper(controls.lootBeaconWidth, { Percent(Sparkle.LOOT_SIZE_MAX) })
    controls.lootBeaconWidth:SetPoint("TOPLEFT", CONTROL_X, -2)
end

--- Map and goals: what is drawn on the maps, and the goals and their arrow.
function SettingsUI:BuildMapPage()
    local controls = self.controls
    local pages = self.pages

    pages:Section("map", 1, L["GATHERED NODE MARKERS"])

    local worldRow = pages:Row("map", 1, L["World Map:"],
        L["Marks where you gathered."])

    controls.markersWorld = Widgets.CreateSwitch(worldRow, nil, function(checked)
        ns.MapMarkers:SetWorld(checked)
    end, true)
    controls.markersWorld:SetPoint("TOPLEFT", CONTROL_X, -2)

    local minimapMarkersRow = pages:Row("map", 1, L["Minimap:"],
        L["The same marks around you. Hover one to see when you gathered it."])

    controls.markersMinimap = Widgets.CreateSwitch(minimapMarkersRow, nil, function(checked)
        ns.MapMarkers:SetMinimap(checked)
    end, true)
    controls.markersMinimap:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- How big the marks are on both maps (a player asked, the owner said
    -- build it, 2026-11-17). Normal is the size they always had.
    local markerSizeRow = pages:Row("map", 1, L["Marker Size:"],
        L["How big the marks are on the world map and minimap."])
    local sizes = ns.MapMarkers.SIZES
    controls.markerSize = Widgets.CreatePickBar(markerSizeRow, {
        min = 1, max = #sizes, step = 1, value = 2,
        format = function(index) return ns.MapMarkers.SizeName(sizes[index]) end,
        onChange = function(index) ns.MapMarkers:SetSize(sizes[index]) end,
    })
    controls.markerSize:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The gold gem on the world map that hides every Farmer mark at once
    -- (a player asked, the owner said build it, 2026-11-10).
    local mapButtonRow = pages:Row("map", 1, L["Map Button:"], nil)

    controls.mapButton = Widgets.CreateSwitch(mapButtonRow, nil, function(checked)
        if ns.MapToggle then ns.MapToggle:SetButton(checked) end
    end, true)
    controls.mapButton:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Only the spots this character's gathering skills can use (a player
    -- asked, the owner said on by default, 2026-11-01).
    local mineRow = pages:Row("map", 1, L["My Professions Only:"],
        L["Shows only spots for the gathering skills this character knows."])

    controls.markersMine = Widgets.CreateSwitch(mineRow, nil, function(checked)
        ns.MapMarkers:SetMineOnly(checked)
    end, true)
    controls.markersMine:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The Farm HUD, a see-through ring of your spots in the middle of the
    -- screen (a player asked, the owner said build it, 2026-11-26). Off
    -- unless ticked.
    local hudRow = pages:Row("map", 1, L["Farm HUD:"],
        L["A see-through ring in the middle of your screen. It shows the herbs, ore and fishing spots you found near you."])
    controls.farmHud = Widgets.CreateSwitch(hudRow, nil, function(checked)
        ns.FarmHUD:SetOn(checked, true)
    end, false)
    controls.farmHud:SetPoint("TOPLEFT", CONTROL_X, -2)

    local hudSizeRow = pages:Row("map", 1, L["Farm HUD Size:"], nil)
    local hudSizes = ns.FarmHUD.SIZES
    controls.farmHudSize = Widgets.CreatePickBar(hudSizeRow, {
        min = 1, max = #hudSizes, step = 1, value = 2,
        format = function(index) return ns.FarmHUD.SizeName(hudSizes[index]) end,
        onChange = function(index) ns.FarmHUD:SetSize(hudSizes[index]) end,
    })
    controls.farmHudSize:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The ring turns so the way you face is up (2026-11-26). Off
    -- unless ticked: north stays up.
    local hudTurnRow = pages:Row("map", 1, L["Farm HUD Turns With You:"],
        L["The ring turns so the way you face is up."])
    controls.farmHudTurn = Widgets.CreateSwitch(hudTurnRow, nil, function(checked)
        ns.FarmHUD:SetTurn(checked)
    end, false)
    controls.farmHudTurn:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Sparkles on the node you face (the owner asked 2026-10-13).
    pages:Section("map", 2, L["SPARKLES"])

    local sparkleRow = pages:Row("map", 2, L["Sparkles:"],
        L["Lights up the herb, ore, fishing school, chest, quest object or bobber in front of you. Needs the game's Interact Key, which Farmer turns on for you."])

    controls.nodeSparkle = Widgets.CreateSwitch(sparkleRow, nil, function(checked)
        ns.NodeSparkle:SetEnabled(checked)
    end, true)
    controls.nodeSparkle:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Sparkles or a beacon, a beam of light rising off the spot (the owner
    -- asked 2026-10-13).
    local styleNames = { sparkles = L["Sparkles"], beacon = L["Beacon"] }
    local sparkleStyleRow = pages:Row("map", 2, L["Sparkle Look:"],
        L["Beacon is a beam of light. Sparkles twinkle instead."])
    controls.sparkleStyle = Widgets.CreatePickBar(sparkleStyleRow, {
        min = 1, max = #ns.NodeSparkle.STYLES, step = 1, value = 1,
        format = function(index) return styleNames[ns.NodeSparkle.STYLES[index]] end,
        onChange = function(index) ns.NodeSparkle:SetStyle(ns.NodeSparkle.STYLES[index]) end,
    })
    ns.SettingsPages.FitStepper(controls.sparkleStyle, styleNames)
    controls.sparkleStyle:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Each thing in its own colour, herbs and ore by your skill, and a
    -- corpse to skin (the owner, 2026-10-24).
    local sparkleColorsRow = pages:Row("map", 2, L["Sparkle Colors:"],
        L["Herbs and ore show your skill color. Quest things are blue. Chests, fish and your bobber are white."])
    controls.nodeSparkleColors = Widgets.CreateSwitch(sparkleColorsRow, nil, function(checked)
        ns.NodeSparkle:SetColors(checked)
    end, true)
    controls.nodeSparkleColors:SetPoint("TOPLEFT", CONTROL_X, -2)

    local sparkleCorpsesRow = pages:Row("map", 2, L["Skinnable Corpses:"],
        L["A dead beast you can skin sparkles until you skin it."])
    controls.nodeSparkleCorpses = Widgets.CreateSwitch(sparkleCorpsesRow, nil, function(checked)
        ns.NodeSparkle:SetCorpses(checked)
    end, true)
    controls.nodeSparkleCorpses:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Herbs, ore and fish only for the professions you know, off unless
    -- ticked (a player's report, 2026-11-07).
    local sparkleMineRow = pages:Row("map", 2, L["My Professions Only:"],
        L["Herbs, ore and fish light up only when you know the skill."])
    controls.nodeSparkleMine = Widgets.CreateSwitch(sparkleMineRow, nil, function(checked)
        ns.NodeSparkle:SetMine(checked)
    end, true)
    controls.nodeSparkleMine:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The bobber's own switch (a player found the beam hid the bob,
    -- 2026-11-07).
    local sparkleBobberRow = pages:Row("map", 2, L["Bobber Beam:"], nil)
    controls.nodeSparkleBobber = Widgets.CreateSwitch(sparkleBobberRow, nil, function(checked)
        ns.NodeSparkle:SetBobber(checked)
    end, true)
    controls.nodeSparkleBobber:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The game's interact icon, out of sight without a controller (the
    -- owner asked 2026-10-13).
    local sparkleIconRow = pages:Row("map", 2, L["Hide Game Icon:"],
        L["Hides the game's icon over the thing you face, unless you use a controller."])
    controls.nodeSparkleHideIcon = Widgets.CreateSwitch(sparkleIconRow, nil, function(checked)
        ns.NodeSparkle:SetHideIcon(checked)
    end, true)
    controls.nodeSparkleHideIcon:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A sound when the light finds a node (from Classic Farmer, 2026-11-09).
    local voiceNames = { off = L["Off"], character = L["Character"], peon = L["Peon"], ping = L["Ping"] }
    pages:Section("sounds", 2, L["NODES"])

    local nodeVoiceRow = pages:Row("sounds", 2, L["Node Sound:"],
        L["A sound plays when you find a node. Your character says \"Follow me!\", a peon says \"Ready to work!\", or the map's ping plays."])
    controls.nodeVoice = Widgets.CreatePickBar(nodeVoiceRow, {
        min = 1, max = #ns.NodeSparkle.VOICES, step = 1, value = 1,
        format = function(index) return voiceNames[ns.NodeSparkle.VOICES[index]] end,
        onChange = function(index)
            ns.NodeSparkle:SetVoice(ns.NodeSparkle.VOICES[index])
            ns.NodeSparkle:SayFound(nil, true)
        end,
    })
    ns.SettingsPages.FitStepper(controls.nodeVoice, voiceNames)
    controls.nodeVoice:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The Grind tab (a player asked, the owner agreed 2026-10-09).
    pages:Section("map", 1, L["GRINDING"])

    local grindRow = pages:Row("map", 1, L["Grinding Camps:"],
        L["Where mobs of one level and type hang out."])

    controls.grindPins = Widgets.CreateSwitch(grindRow, nil, function(checked)
        ns.GrindPins:SetOn(checked)
    end, true)
    controls.grindPins:SetPoint("TOPLEFT", CONTROL_X, -2)

    local openGrind = Widgets.CreateButton(grindRow, L["Open"], function()
        ns.Grinding:Command("")
    end, { width = 50, height = 20 })
    openGrind:SetPoint("TOPRIGHT", grindRow, "TOPRIGHT", 0, 0)
    controls.grindOpen = openGrind

    -- Forever's rare mobs and treasure chests (the owner said build it from
    -- a mockup, 2026-11-27). All three off unless ticked.
    local rareRow = pages:Row("map", 1, L["Rares on the Map:"],
        L["Puts a skull on your world map where each rare stands."])
    controls.rarePins = Widgets.CreateSwitch(rareRow, nil, function(checked)
        ns.Rares:SetPins("rare", checked)
    end, false)
    controls.rarePins:SetPoint("TOPLEFT", CONTROL_X, -2)

    local treasureRow = pages:Row("map", 1, L["Treasures on the Map:"],
        L["Puts a chest on your world map where each treasure sits."])
    controls.treasurePins = Widgets.CreateSwitch(treasureRow, nil, function(checked)
        ns.Rares:SetPins("treasure", checked)
    end, false)
    controls.treasurePins:SetPoint("TOPLEFT", CONTROL_X, -2)

    local rareSoundRow = pages:Row("map", 1, L["Rare Seen Sound:"],
        L["A sound plays when a rare comes into view."])
    controls.rareSound = Widgets.CreateSwitch(rareSoundRow, nil, function(checked)
        ns.Rares:SetSound(checked)
        if checked then ns.Rares.PlaySeen(true) end
    end, false)
    controls.rareSound:SetPoint("TOPLEFT", CONTROL_X, -2)

    pages:Section("tooltips", 1, L["TOOLTIPS"])

    local tooltipRow = pages:Row("tooltips", 1, L["Where to Farm:"],
        L["Hover a material to see the best place to farm it."])

    -- Off, Shift or Always (2026-10-18): Shift shows it only while Shift is held.
    controls.itemTooltip = TooltipShiftStepper(tooltipRow, "whereToFarm",
        function() return ns.db.itemTooltip ~= false end,
        function(on)
            ns.db.itemTooltip = on
            if ns.ItemTooltip then ns.ItemTooltip.ForgetKept() end
        end)

    -- What crafting a material pays for your time, from Tradeskills
    -- (the owner said yes, 2026-10-15).
    local craftRow = pages:Row("tooltips", 1, L["Craft or Sell:"],
        L["With Tradeskills, a material shows what an hour of farming it pays, sold or crafted."])
    controls.itemTooltipCraft = TooltipShiftStepper(craftRow, "craftOrSell",
        function() return ns.db.itemTooltipCraft ~= false end,
        function(on) ns.ItemTooltip:SetCraftEnabled(on) end)

    local killRow = pages:Row("tooltips", 1, L["Kill Count:"],
        L["Hover a mob to see how many you've killed."])

    controls.killTooltip = TooltipShiftStepper(killRow, "killCount",
        function() return ns.db.killTooltip ~= false end,
        function(on) ns.KillTooltip:SetEnabled(on) end)

    -- How long this character takes to kill a mob (Logic/KillTime.lua,
    -- 2026-12-03). No switch of its own: the timing is light.
    local timeRow = pages:Row("tooltips", 1, L["Kill Time:"],
        L["Hover a mob to see how long you take to kill it."])
    controls.killTime = TooltipShiftStepper(timeRow, "killTime",
        function() return ns.db.killTimeTooltip ~= false end,
        function(on) ns.KillTooltip:SetKillTimeEnabled(on) end)

    -- The three drops worth most a kill, under the count (2026-10-14).
    local dropsRow = pages:Row("tooltips", 1, L["Best Drops:"],
        L["The three drops worth the most from a mob."])
    controls.killTooltipDrops = TooltipShiftStepper(dropsRow, "bestDrops",
        function() return ns.db.killTooltipDrops ~= false end,
        function(on) ns.KillTooltip:SetDropsEnabled(on) end)

    -- "3/8" beside a quest mob's name (the owner picked it 2026-10-13).
    pages:Section("tooltips", 2, L["NAMEPLATES"])

    local questCountRow = pages:Row("tooltips", 2, L["Quest Count:"],
        L["Shows 3/8 beside a mob your quest still needs."])
    controls.questMobCount = Widgets.CreateSwitch(questCountRow, nil, function(checked)
        ns.QuestMobs:SetEnabled(checked)
    end, true)
    controls.questMobCount:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Where the quest count sits by the plate (a player's report,
    -- 2026-11-11: it lay over the mob's level).
    local sideNames = { above = L["Above"], below = L["Below"], left = L["Left"], right = L["Right"] }
    local questSideRow = pages:Row("tooltips", 2, L["Quest Count Position:"], nil)
    controls.questMobCountSide = Widgets.CreatePickBar(questSideRow, {
        min = 1, max = #ns.QuestMobs.SIDES, step = 1, value = 4,
        format = function(index) return sideNames[ns.QuestMobs.SIDES[index]] end,
        onChange = function(index) ns.QuestMobs:SetSide(ns.QuestMobs.SIDES[index]) end,
    })
    ns.SettingsPages.FitStepper(controls.questMobCountSide, sideNames)
    controls.questMobCountSide:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Only your own quests, not what your group's still want (a player
    -- asked, the owner said build it, 2026-11-14).
    local questMineRow = pages:Row("tooltips", 2, L["Only My Quests:"],
        L["Shows only what your own quests still need, not your group's."])
    controls.questMobCountMine = Widgets.CreateSwitch(questMineRow, nil, function(checked)
        ns.QuestMobs:SetMineOnly(checked)
    end, true)
    controls.questMobCountMine:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Your kills beside a mob's nameplate (2026-10-15).
    local platesRow = pages:Row("tooltips", 2, L["Nameplate Kills:"],
        L["Shows your kill count beside a mob's nameplate."])
    controls.killPlates = Widgets.CreateSwitch(platesRow, nil, function(checked)
        ns.KillPlates:SetEnabled(checked)
    end, true)
    controls.killPlates:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Where the count sits by the plate (a player asked, 2026-10-18).
    local platesSideRow = pages:Row("tooltips", 2, L["Counter Position:"], nil)
    controls.killPlatesSide = Widgets.CreatePickBar(platesSideRow, {
        min = 1, max = #ns.KillPlates.SIDES, step = 1, value = 3,
        format = function(index) return sideNames[ns.KillPlates.SIDES[index]] end,
        onChange = function(index) ns.KillPlates:SetSide(ns.KillPlates.SIDES[index]) end,
    })
    ns.SettingsPages.FitStepper(controls.killPlatesSide, sideNames)
    controls.killPlatesSide:SetPoint("TOPLEFT", CONTROL_X, -2)

    local platesWorthRow = pages:Row("tooltips", 2, L["Nameplate Worth:"],
        L["Adds what one kill is worth once you have 20 kills."])
    controls.killPlatesWorth = Widgets.CreateSwitch(platesWorthRow, nil, function(checked)
        ns.KillPlates:SetWorthEnabled(checked)
    end, true)
    controls.killPlatesWorth:SetPoint("TOPLEFT", CONTROL_X, -2)

    pages:Section("goals", 1, L["GOALS"])


    -- Where to Farm on the world map's edge (UI/MapDock.lua), off unless
    -- ticked.
    local dockMapRow = pages:Row("goals", 1, L["Dock to the Map:"],
        L["While the world map is open, Where to Farm sits on its right edge."])
    controls.dockMap = Widgets.CreateSwitch(dockMapRow, nil, function(checked)
        if ns.MapDock then ns.MapDock:SetOn(checked) end
    end, false)
    controls.dockMap:SetPoint("TOPLEFT", CONTROL_X, -2)

    local killGoalRow = pages:Row("goals", 1, L["Kill Goal:"], nil)
    controls.killGoal = CommandButton(killGoalRow, L["Open"], "killgoal", 64)
    controls.killGoalSummary = CommandButton(killGoalRow, L["Summary"], "killgoal summary", 64, CONTROL_X + 70)

    local bankRow = pages:Row("goals", 1, L["Count the Bank:"],
        L["Goals count your bank as well as your bags."])

    controls.goalsBank = Widgets.CreateSwitch(bankRow, nil, function(checked)
        if ns.Goals then ns.Goals:SetCountsBank(checked) end
    end, false)
    controls.goalsBank:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Saved Farms (Logic/SavedFarms.lua, the owner said build it
    -- 2026-11-16): off unless ticked; it adds the Farms tab.
    pages:Section("goals", 1, L["SAVED FARMS"])

    local farmsRow = pages:Row("goals", 1, L["Saved Farms:"],
        L["Save the farms you like and run them again with one click. Adds a Farms tab."])
    controls.savedFarms = Widgets.CreateSwitch(farmsRow, nil, function(checked)
        if ns.SavedFarms then ns.SavedFarms:SetOn(checked) end
        if controls.lastFarmOnSearch then controls.lastFarmOnSearch:SetDisabled(not checked) end
    end, false)
    controls.savedFarms:SetPoint("TOPLEFT", CONTROL_X, -2)

    local lastFarmRow = pages:Row("goals", 1, L["Last Farm on Search:"],
        L["Shows your last farm at the top of the Search tab, with a Repeat button."])
    controls.lastFarmOnSearch = Widgets.CreateSwitch(lastFarmRow, nil, function(checked)
        if ns.SavedFarms then ns.SavedFarms:SetLastOnSearch(checked) end
    end, true)
    controls.lastFarmOnSearch:SetPoint("TOPLEFT", CONTROL_X, -2)

    pages:Section("goals", 2, L["ARROW"])

    local arrowRow = pages:Row("goals", 2, L["Goal Arrow:"],
        L["Points to the nearest place to gather a goal."])

    controls.arrow = Widgets.CreateSwitch(arrowRow, nil, function(checked)
        ns.Arrow:SetOn(checked)
    end, false)
    controls.arrow:SetPoint("TOPLEFT", CONTROL_X, -2)

    local _, nextButton = CommandRow(pages, "goals", 2, L["Next Place:"],
        L["Points the arrow at the next place for its goal."],
        L["Next"], "arrow next")
    controls.arrowNext = nextButton

    local tomtomRow = pages:Row("goals", 2, L["Use TomTom:"],
        L["With TomTom installed, its arrow shows the way instead."])

    controls.tomtom = Widgets.CreateSwitch(tomtomRow, nil, function(checked)
        ns.TomTom:SetOn(checked)
    end, true)
    controls.tomtom:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A trip step by step to a far place (Logic/Travel.lua), on unless
    -- unticked.
    local routeRow = pages:Row("goals", 2, L["Guide Me:"],
        L["When the place is in another zone or across the sea, the arrow leads you there step by step."])

    controls.arrowRoute = Widgets.CreateSwitch(routeRow, nil, function(checked)
        ns.Travel:SetOn(checked)
    end, true)
    controls.arrowRoute:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Mage and Druid teleports on a trip (Logic/Travel.lua), on unless
    -- switched off.
    local teleportsRow = pages:Row("goals", 2, L["Use Teleports:"],
        L["Trips can start with a Mage or Druid teleport you know."])

    controls.arrowTeleports = Widgets.CreateSwitch(teleportsRow, nil, function(checked)
        ns.Travel:SetTeleports(checked)
    end, true)
    controls.arrowTeleports:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Walks go around zones far above your level and the other side's
    -- towns (Logic/Travel.lua), on unless switched off.
    local dangerRow = pages:Row("goals", 2, L["Walk Around Danger:"],
        L["Walks go around zones far above your level and the other side's towns."])

    controls.arrowDanger = Widgets.CreateSwitch(dangerRow, nil, function(checked)
        ns.Travel:SetDanger(checked)
    end, true)
    controls.arrowDanger:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Gold dots on the minimap show the walk ahead (UI/TravelTrail.lua),
    -- on unless switched off.
    local trailRow = pages:Row("goals", 2, L["Trail on Minimap:"],
        L["Gold dots on the minimap show the walk ahead."])

    controls.arrowTrail = Widgets.CreateSwitch(trailRow, nil, function(checked)
        ns.Travel:SetTrail(checked)
    end, true)
    controls.arrowTrail:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- When you die, the arrow points to your body (Logic/Travel.lua), on
    -- unless switched off.
    local corpseRow = pages:Row("goals", 2, L["Lead Me to My Body:"],
        L["When you die, the arrow points to your body."])

    controls.arrowCorpse = Widgets.CreateSwitch(corpseRow, nil, function(checked)
        ns.Travel:SetCorpse(checked)
    end, true)
    controls.arrowCorpse:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- How big the whole arrow is drawn, 100% unless picked (the owner,
    -- 2026-10-26). The arrow keeps its spot.
    local arrowSizeRow = pages:Row("goals", 2, L["Arrow Size:"], nil)
    controls.arrowSize = Widgets.CreatePickBar(arrowSizeRow, {
        min = 50, max = 100, step = 25, value = 100,
        format = function(percent) return ("%d%%"):format(percent) end,
        onChange = function(percent)
            if ns.ArrowUI then ns.ArrowUI:SetSize(percent) end
        end,
    })
    ns.SettingsPages.FitStepper(controls.arrowSize, { "50%", "75%", "100%" })
    controls.arrowSize:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A glow where you kill the most (Logic/Heat.lua, a test feature).
    pages:Section("map", 1, L["KILL HEAT"])

    local heatWorldRow = pages:Row("map", 1, L["Heat on World Map:"],
        L["Glows where you kill what you're tracking."])

    controls.heatWorld = Widgets.CreateSwitch(heatWorldRow, nil, function(checked)
        ns.Heat:SetWorld(checked)
    end, false)
    controls.heatWorld:SetPoint("TOPLEFT", CONTROL_X, -2)

    local heatMinimapRow = pages:Row("map", 1, L["Heat on Minimap:"],
        L["The same glow around you, softer."])

    controls.heatMinimap = Widgets.CreateSwitch(heatMinimapRow, nil, function(checked)
        ns.Heat:SetMinimap(checked)
    end, false)
    controls.heatMinimap:SetPoint("TOPLEFT", CONTROL_X, -2)

    local heatLevelRow = pages:Row("map", 1, L["Heat Strength:"], nil)
    local heatNames = { L["Some"], L["More"], L["Most"] }
    controls.heatLevel = Widgets.CreatePickBar(heatLevelRow, {
        min = 1, max = #heatNames, step = 1, value = 2,
        format = function(index) return heatNames[index] end,
        onChange = function(index) ns.Heat:SetLevel(index) end,
    })
    ns.SettingsPages.FitStepper(controls.heatLevel, heatNames)
    controls.heatLevel:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Gather Route: a loop over your own herb and ore spots on the Grind
    -- tab, the arrow from stop to stop and a line on the maps (the owner
    -- said build it from a mockup, 2026-11-15). Off unless ticked.
    pages:Section("map", 1, L["GATHER ROUTE"])

    local gatherRouteRow = pages:Row("map", 1, L["Gather Route:"],
        L["Adds Route Mode to the Grind tab's Herbs, Ore and Leather pages. It plans a loop through the spots you gathered and the arrow leads you round."])
    controls.gatherRoute = Widgets.CreateSwitch(gatherRouteRow, nil, function(checked)
        if ns.GatherRoute then ns.GatherRoute:SetOn(checked) end
        SettingsUI:Refresh()
    end, false)
    controls.gatherRoute:SetPoint("TOPLEFT", CONTROL_X, -2)

    local routeZoneRow = pages:Row("map", 1, L["Current Zone Only:"],
        L["Keeps the route in the zone you are in. Off, it shows the best zone for you too."])
    controls.gatherRouteZoneOnly = Widgets.CreateSwitch(routeZoneRow, nil, function(checked)
        if ns.GatherRoute then ns.GatherRoute:SetZoneOnly(checked) end
    end, true)
    controls.gatherRouteZoneOnly:SetPoint("TOPLEFT", CONTROL_X, -2)

    local routeDrawRow = pages:Row("map", 1, L["Draw on Maps:"],
        L["Draws the route on the world map and the minimap. Gold is up, grey dashes are still growing back."])
    controls.gatherRouteDraw = Widgets.CreateSwitch(routeDrawRow, nil, function(checked)
        if ns.GatherRoute then ns.GatherRoute:SetDraw(checked) end
    end, true)
    controls.gatherRouteDraw:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The small route window (UI/RouteWindow.lua, the owner said build it
    -- from a mockup, 2026-11-15). Off unless ticked.

    -- The Zone Board (Logic/ZoneBoard.lua; the owner said build it from a
    -- mockup, 2026-11-18). Off unless ticked; the Zone Done banner is on
    -- unless unticked. The hunt shows in the board itself (no window).
    pages:Section("map", 1, L["ZONE BOARD"])
    local zoneBoardRow = pages:Row("map", 1, L["Zone Board:"], nil)
    controls.zoneBoard = Widgets.CreateSwitch(zoneBoardRow, nil, function(checked)
        if ns.ZoneBoard then ns.ZoneBoard:SetOn(checked) end
        SettingsUI:Refresh()
    end, false)
    controls.zoneBoard:SetPoint("TOPLEFT", CONTROL_X, -2)

    local zoneDoneRow = pages:Row("map", 1, L["Zone Done Banner:"], nil)
    controls.zoneBoardBanner = Widgets.CreateSwitch(zoneDoneRow, nil, function(checked)
        if ns.ZoneBoard then ns.ZoneBoard:SetBanner(checked) end
    end, true)
    controls.zoneBoardBanner:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Click a row to target its mob (UI/ZoneBoardTarget.lua; the owner
    -- said build it, 2026-11-29). Target and skull on, ping off.
    local targetRow = pages:Row("map", 1, L["Click to Target:"],
        L["Clicking a mob on the Zone Board targets it, if it's close by."])
    controls.zoneBoardTarget = Widgets.CreateSwitch(targetRow, nil, function(checked)
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:SetOn(checked) end
        SettingsUI:Refresh()
    end, true)
    controls.zoneBoardTarget:SetPoint("TOPLEFT", CONTROL_X, -2)

    local skullRow = pages:Row("map", 1, L["Mark With a Skull:"],
        L["Puts a skull over the mob you click."])
    controls.zoneBoardSkull = Widgets.CreateSwitch(skullRow, nil, function(checked)
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:SetSkull(checked) end
    end, true)
    controls.zoneBoardSkull:SetPoint("TOPLEFT", CONTROL_X, -2)

    local pingRow = pages:Row("map", 1, L["Ping It:"],
        L["Pings the mob you click. Your party sees the ping too."])
    controls.zoneBoardPing = Widgets.CreateSwitch(pingRow, nil, function(checked)
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:SetPing(checked) end
    end, false)
    controls.zoneBoardPing:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A sound and a "Next target:" line when a click finds the mob
    -- (UI/ZoneBoardTarget.lua; the owner said build it, 2026-11-29).
    -- Sound on, chat to the player alone unless picked.
    local alertSoundRow = pages:Row("map", 1, L["Alert Sound:"],
        L["Plays a short sound when a click targets a mob."])
    controls.zoneBoardAlertSound = Widgets.CreateSwitch(alertSoundRow, nil, function(checked)
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:SetSound(checked) end
    end, true)
    controls.zoneBoardAlertSound:SetPoint("TOPLEFT", CONTROL_X, -2)

    local alertChatRow = pages:Row("map", 1, L["Alert in Chat:"],
        L["Writes \"Next target:\" and the mob's name in chat when a click targets it."])
    local chatNames = ns.ZoneBoardTarget.ChatNames()
    controls.zoneBoardAlertChat = Widgets.CreatePickBar(alertChatRow, {
        min = 1, max = #ns.ZoneBoardTarget.CHATS, step = 1, value = ns.ZoneBoardTarget.ChatIndex(),
        format = function(index) return chatNames[index] end,
        onChange = function(index) ns.ZoneBoardTarget:SetChat(index) end,
    })
    ns.SettingsPages.FitStepper(controls.zoneBoardAlertChat, chatNames)
    controls.zoneBoardAlertChat:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A small moving face for each mob (UI/MobFaces.lua; the owner said
    -- build it, 2026-11-29; the Rares list too, 2026-12-01). On unless
    -- unticked.
    local facesRow = pages:Row("map", 1, L["Mob Faces:"],
        L["Shows a small moving face for each mob on the Zone Board and the Rares list."])
    controls.zoneBoardFaces = Widgets.CreateSwitch(facesRow, nil, function(checked)
        if ns.MobFaces then ns.MobFaces:SetOn(checked) end
    end, true)
    controls.zoneBoardFaces:SetPoint("TOPLEFT", CONTROL_X, -2)

    local leftOutRow = pages:Row("map", 1, L["Left Out:"], nil)
    local leftOut = Theme.CreateLabel(leftOutRow, "small", "muted")
    leftOut:SetPoint("TOPLEFT", CONTROL_X, -4)
    leftOut:SetWidth(COLUMN_WIDTH - CONTROL_X)
    if leftOut.SetWordWrap then leftOut:SetWordWrap(true) end
    leftOut:SetText(L["Rare mobs, bosses, town guards, critters"])
    controls.zoneBoardLeftOut = leftOut

end

--- Sharing: kills, drop rates and gathering with your other account.
function SettingsUI:BuildSharingPage()
    local controls = self.controls
    local pages = self.pages

    pages:Section("sharing", 1, L["YOUR OTHER ACCOUNT"])

    local shareRow = pages:Row("sharing", 1, L["Share With Your Other Account:"],
        L["Swaps your kill counts, drop rates, gathering and fishing with your other account while both are logged in. What comes in merges with your totals and can't be taken back out."])
    controls.share = Widgets.CreateSwitch(shareRow, nil, function(checked)
        ns.Share:SetEnabled(checked)
        SettingsUI:Refresh()
    end, false)
    controls.share:SetPoint("TOPLEFT", CONTROL_X, -2)

    local namesRow = pages:Row("sharing", 1, L["Other Accounts Characters:"],
        L["Type your other account's characters, first and last name, with commas. Name one of yours in Farmer there too."])
    GrowRow(namesRow, 26)
    local names = Widgets.CreateSearchBox(namesRow, L["Ana Smith, Bob Jones"], nil, function(text)
        ns.Share:SetNames(text)
        SettingsUI:Refresh()
    end, { plain = true })
    names:SetPoint("TOPLEFT", 0, -26)
    names:SetWidth(COLUMN_WIDTH)
    names:SetHeight(20)
    controls.shareNames = names
    -- What came in from the names typed, and when (Share:Status).
    GrowRow(namesRow, 30)
    controls.shareStatus = StatusText(namesRow, -50)

    local _, syncButton = CommandRow(pages, "sharing", 1, L["Sync Now:"],
        L["Swaps anything new right now. It also does this every ten minutes."], L["Sync"], "share sync")
    controls.shareSync = syncButton

    pages:Section("sharing", 1, L["WITH ANOTHER PLAYER"])

    local _, giveButton = CommandRow(pages, "sharing", 1, L["Give My Data:"],
        L["Turns your counts into text you can send to another player."],
        L["Export"], "give")
    controls.shareGive = giveButton

    local _, takeButton = CommandRow(pages, "sharing", 1, L["Take Their Data:"],
        L["Paste what another player gave you. You'll see what it adds before anything changes."], L["Import"], "take")
    controls.shareTake = takeButton

    -- Logic/GuildShare.lua: the same with guildmates who use Farmer.
    pages:Section("sharing", 2, L["YOUR GUILD"])

    local guildRow = pages:Row("sharing", 2, L["Share With Guild:"],
        L["Swaps drops with guildmates who use Farmer. Their drop rates fill in until you have your own. Your kills and Rankings stay yours."])
    controls.shareGuild = Widgets.CreateSwitch(guildRow, nil, function(checked)
        ns.GuildShare:SetOn(checked)
        SettingsUI:Refresh()
    end, false)
    controls.shareGuild:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Chat Notice (2026-11-18): GuildShare:NoteHeard.
    local noticeRow = pages:Row("sharing", 2, L["Chat Notice:"],
        L["Says in chat when drops come in from your guild."])
    controls.sharedChatNotice = Widgets.CreateSwitch(noticeRow, nil, function(checked)
        ns.db.sharedChatNotice = checked == true
    end, false)
    controls.sharedChatNotice:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- What came in from the guild, and when (GuildShare:Status).
    local guildStatusRow = pages:Row("sharing", 2, L["Guild Status:"], nil)
    GrowRow(guildStatusRow, 30)
    controls.guildStatus = StatusText(guildStatusRow, -18)
end

--- Advanced: debug output, the data the addon carries, and the commands.
--- About (UI/About.lua): the note on how the addons are made, then the
--- version, the Discord and the other Blackthornes addons.
function SettingsUI:BuildAboutPage()
    local pages = self.pages
    local About = ns.About
    if not About then return end
    pages:Section("about", 1, L["HOW THESE ADDONS ARE MADE"])
    local note = pages:Place("about", 1, About:Note(pages.pages.about.content, COLUMN_WIDTH))
    pages:Searchable("about", note, note.words)
    pages:Section("about", 2, L["ABOUT"])
    local info = pages:Place("about", 2, About:Info(pages.pages.about.content, COLUMN_WIDTH))
    pages:Searchable("about", info, info.words)

    -- Logic/Contribute.lua: drops sent to help Farmer's data, off until
    -- ticked, and offered only where it can send (North America). Its
    -- words wrap under the box, since they run long.
    if not ns.Contribute:InRegion() then return end
    local text = L["Share your data with Blackthornes to improve the Farmer AddOn."]
    local holder = CreateFrame("Frame", nil, pages.pages.about.content)
    holder:SetSize(COLUMN_WIDTH, 36)
    local box = Widgets.CreateSwitch(holder, text, function(checked)
        ns.Contribute:SetOn(checked)
        SettingsUI:Refresh()
    end, false)
    box:SetPoint("TOPLEFT", 0, -2)
    box:SetWidth(COLUMN_WIDTH)
    box.label:ClearAllPoints()
    box.label:SetPoint("TOPLEFT", box.box, "TOPRIGHT", 6, 1)
    box.label:SetWidth(COLUMN_WIDTH - Widgets.SWITCH_WIDTH - 6)
    box.label:SetJustifyH("LEFT")
    if box.label.SetWordWrap then box.label:SetWordWrap(true) end
    local ok, tall = pcall(box.label.GetStringHeight, box.label)
    tall = ok and tonumber(tall) or 0
    if tall < 14 then tall = 28 end
    box:SetHeight(math.max(18, tall + 2))
    holder:SetHeight(math.max(18, tall + 2) + 6)
    pages:Place("about", 2, holder, -14)
    pages:Searchable("about", holder, text)
    self.controls.shareDrops = box
end

function SettingsUI:BuildAdvancedPage()
    local controls = self.controls
    local pages = self.pages


    -- Debug and the checks are typed only (/farm debug, the owner,
    -- 2026-10-23): players don't need them.

    -- Core/SisterNote.lua: one chat line, once, naming the Blackthornes
    -- addons the player does not have. Off here is off in all of them.
    local sistersRow = pages:Row("all", 1, L["Sister Addons:"],
        L["Says once in chat which Blackthornes addons you don't have."])

    controls.sisters = Widgets.CreateSwitch(sistersRow, nil, function(checked)
        ns.SisterNote:SetOn(checked)
    end, true)
    controls.sisters:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- UI/WhatsNew.lua: one window after an update for every Blackthornes
    -- addon. Off here is off in all of them, as the sister note is.
    pages:Section("all", 2, L["WHAT'S NEW"])
    local _, whatsNewButton = CommandRow(pages, "all", 2, L["What's New:"], nil,
        L["Open"], "whatsnew")
    controls.whatsnew = whatsNewButton

    -- Off, Show or Show With Motion in one box (the two boxes it had).
    local afterRow = pages:Row("all", 2, L["After Updates:"],
        L["Opens What's New the first time you play after an update."])
    controls.whatsNewAfter = ns.SettingsPages.AfterUpdatesControl(afterRow, CONTROL_X,
        function() return ns.WhatsNew end)

    -- The chat-only commands (help, chat, stats, data, list) have no button
    -- here: they are typed only (the owner, 2026-10-15).
end

--------------------------------------------------------------------------------
-- Refresh
--------------------------------------------------------------------------------

--- Put every control back in step with what is saved.
--
-- Called whenever the page opens and after any /farm command, because each
-- of these can also be changed by typing, and a page showing a stale switch
-- is worse than no page.
--- Records came in: the status lines catch up, a moment later and only
--- while Settings shows.
function SettingsUI:ShareStatusChanged()
    if self.statusSoon then return end
    self.statusSoon = true
    C_Timer.After(2, function()
        SettingsUI.statusSoon = nil
        local controls = SettingsUI.controls
        if not (SettingsUI.frame and SettingsUI.frame:IsShown() and controls and controls.guildStatus) then return end
        controls.shareStatus:SetText(ns.Share:Status() or "")
        controls.guildStatus:SetText(ns.GuildShare:Status() or "")
    end)
end

function SettingsUI:Refresh()
    if not (self.frame and self.frame:IsShown() and ns.db) then return end

    local db = ns.db
    local controls = self.controls

    controls.windowScale:SetValue(db.windowScale or 100, true)
    local tallyPercent = ns.TrackerUI and ns.TrackerUI.DrawnPercent and ns.TrackerUI:DrawnPercent()
        or db.trackerScale or 100
    controls.trackerScale:SetValue(tallyPercent, true)
    for _, button in ipairs(controls.trackerSizes or {}) do
        button:SetLabelColor(button.percent == tallyPercent and "good" or nil)
    end
    controls.sisters:SetChecked(ns.SisterNote:IsOn())
    controls.whatsNewAfter:Sync()
    controls.share:SetChecked(db.shareData == true)
    controls.shareNames:SetText(db.shareNames or "")
    controls.shareGuild:SetChecked(db.shareGuild == true)
    controls.sharedChatNotice:SetChecked(db.sharedChatNotice == true)
    controls.shareStatus:SetText(ns.Share:Status() or "")
    controls.guildStatus:SetText(ns.GuildShare:Status() or "")
    if controls.shareDrops then controls.shareDrops:SetChecked(db.shareDrops == true) end
    controls.markersWorld:SetChecked(db.markersWorld ~= false)
    controls.markersMinimap:SetChecked(db.markersMinimap ~= false)
    for index, size in ipairs(ns.MapMarkers.SIZES) do
        if size == ns.MapMarkers.Size() then controls.markerSize:SetValue(index, true) end
    end
    if controls.mapButton then controls.mapButton:SetChecked(db.mapButton ~= false) end
    controls.markersMine:SetChecked(db.markersMyProfessions ~= false)
    if controls.rarePins then
        controls.rarePins:SetChecked(ns.Rares.PinsOn("rare"))
        controls.treasurePins:SetChecked(ns.Rares.PinsOn("treasure"))
        controls.rareSound:SetChecked(ns.Rares.SoundOn())
    end
    if controls.farmHud then
        controls.farmHud:SetChecked(ns.FarmHUD.IsOn())
        controls.farmHudTurn:SetChecked(ns.FarmHUD.TurnsWithYou())
        for index, size in ipairs(ns.FarmHUD.SIZES) do
            if size == ns.FarmHUD.Size() then controls.farmHudSize:SetValue(index, true) end
        end
    end
    controls.heatWorld:SetChecked(db.heatWorld == true)
    controls.heatMinimap:SetChecked(db.heatMinimap == true)
    controls.heatLevel:SetValue(ns.Heat:Level(), true)
    if controls.gatherRoute and ns.GatherRoute then
        local routeOn = ns.GatherRoute.IsOn()
        controls.gatherRoute:SetChecked(routeOn)
        controls.gatherRouteZoneOnly:SetChecked(ns.GatherRoute.ZoneOnly())
        controls.gatherRouteDraw:SetChecked(ns.GatherRoute.DrawsOnMaps())
        controls.gatherRouteZoneOnly:SetDisabled(not routeOn)
        controls.gatherRouteDraw:SetDisabled(not routeOn)
        if controls.routeWindow and ns.RouteWindow then
            controls.routeWindow:SetChecked(ns.RouteWindow.IsOn())
            controls.routeWindow:SetDisabled(not routeOn)
        end
    end
    if controls.zoneBoard and ns.ZoneBoard then
        local zoneOn = ns.ZoneBoard.IsOn()
        controls.zoneBoard:SetChecked(zoneOn)
        controls.zoneBoardBanner:SetChecked(ns.ZoneBoard.BannerOn())
        controls.zoneBoardBanner:SetDisabled(not zoneOn)
        local target = ns.ZoneBoardTarget
        if target and controls.zoneBoardTarget then
            local targetOn = target.IsOn()
            controls.zoneBoardTarget:SetChecked(targetOn)
            controls.zoneBoardTarget:SetDisabled(not zoneOn)
            controls.zoneBoardSkull:SetChecked(target.SkullOn())
            controls.zoneBoardSkull:SetDisabled(not (zoneOn and targetOn))
            controls.zoneBoardPing:SetChecked(target.PingOn())
            controls.zoneBoardPing:SetDisabled(not (zoneOn and targetOn and target.CanPing()))
            if controls.zoneBoardAlertSound then
                controls.zoneBoardAlertSound:SetChecked(target.SoundOn())
                controls.zoneBoardAlertSound:SetDisabled(not (zoneOn and targetOn))
            end
            local chat = controls.zoneBoardAlertChat
            if chat then
                chat:SetValue(target.ChatIndex(), true)
                if chat.SetEnabled then chat:SetEnabled(zoneOn and targetOn) end
            end
        end
        if controls.zoneBoardFaces and ns.MobFaces then
            -- Never greyed: the Rares list shows faces with the Zone Board off.
            controls.zoneBoardFaces:SetChecked(ns.MobFaces.IsOn())
            controls.zoneBoardFaces:SetDisabled(false)
        end
        if controls.zoneBoardShow and controls.zoneBoardShow.SetEnabled then
            controls.zoneBoardShow:SetEnabled(zoneOn)
        end
    end
    controls.nodeSparkle:SetChecked(db.nodeSparkle ~= false)
    controls.sparkleStyle:SetValue(ns.NodeSparkle:Style() == "sparkles" and 1 or 2, true)
    controls.nodeSparkleHideIcon:SetChecked(db.nodeSparkleHideIcon ~= false)
    controls.nodeSparkleColors:SetChecked(db.nodeSparkleColors ~= false)
    controls.nodeSparkleCorpses:SetChecked(db.nodeSparkleCorpses == true)
    controls.nodeSparkleBobber:SetChecked(db.nodeSparkleBobber ~= false)
    controls.nodeSparkleMine:SetChecked(db.nodeSparkleMine == true)
    for index, voice in ipairs(ns.NodeSparkle.VOICES) do
        if voice == ns.NodeSparkle:Voice() then controls.nodeVoice:SetValue(index, true) end
    end
    controls.lootBeacon:SetChecked(db.lootBeacon == true)
    for i, key in ipairs(ns.NodeSparkle.LOOT_COLOR_ORDER) do
        if key == ns.NodeSparkle:LootColorName() then controls.lootBeaconColor:SetValue(i, true) end
    end
    controls.lootBeaconHeight:SetValue(ns.NodeSparkle:LootHeight(), true)
    controls.lootBeaconWidth:SetValue(ns.NodeSparkle:LootWidth(), true)
    for _, name in ipairs({ "itemTooltip", "itemTooltipCraft", "killTooltip", "killTime", "killTooltipDrops" }) do
        local stepper = controls[name]
        stepper:SetValue(ns.TooltipShift:Mode(stepper.isOn(), stepper.shiftKey), true)
    end
    controls.questMobCount:SetChecked(db.questMobCount ~= false)
    controls.questMobCountMine:SetChecked(db.questMobCountMine == true)
    do
        local side = ns.QuestMobs:Side()
        for index, each in ipairs(ns.QuestMobs.SIDES) do
            if each == side then controls.questMobCountSide:SetValue(index, true) end
        end
    end
    controls.killPlates:SetChecked(db.killPlates ~= false)
    controls.killPlatesWorth:SetChecked(db.killPlatesWorth == true)
    do
        local side = ns.KillPlates:Side()
        for index, each in ipairs(ns.KillPlates.SIDES) do
            if each == side then controls.killPlatesSide:SetValue(index, true) end
        end
    end
    controls.hideSkinning:SetChecked(db.hideSkinning ~= false)
    controls.otherPriceAddons:SetChecked(db.otherPriceAddons ~= false)
    controls.priceOrder:SetValue(ns.Value:PriceOrder() == "auctionator" and 2 or 1, true)
    do
        local on = db.otherPriceAddons ~= false
        local box = controls.tsmPriceSource
        if not (box.editBox.HasFocus and box.editBox:HasFocus()) then
            box:SetText(db.tsmPriceSource or "")
        end
        if not on then box:ClearFocus() end
        box.editBox:EnableMouse(on)
        controls.tsmSourceRow:SetAlpha(on and 1 or 0.4)
        controls.tsmSourceNote:SetText(ns.Value:TSMSourceRefused()
            and L["TSM doesn't know that price. Using DBRecent."] or "")
        local gear = controls.tsmGearPriceSource
        if not (gear.editBox.HasFocus and gear.editBox:HasFocus()) then
            gear:SetText(db.tsmGearPriceSource or "")
        end
        if gear.hint then gear.hint:SetText(ns.Value:TSMSource()) end
        if not on then gear:ClearFocus() end
        gear.editBox:EnableMouse(on)
        controls.tsmGearRow:SetAlpha(on and 1 or 0.4)
        controls.tsmGearNote:SetText(ns.Value:TSMGearSourceRefused()
            and L["TSM doesn't know that price. Using your TSM Price Source."] or "")
    end
    controls.worldDrops:SetChecked(db.worldDrops ~= false)
    controls.rankingsOutside:SetChecked(db.rankingsOutside == true)
    controls.rankingsExclude:SetValue(ns.Rankings.Exclude())
    controls.rankingsVendorOnly:SetChecked(db.rankingsVendorOnly == true)
    if controls.rankingsNearLevel then controls.rankingsNearLevel:SetChecked(db.rankingsNearLevel == true) end
    if controls.rankingsMineOnly then controls.rankingsMineOnly:SetChecked(db.rankingsMineOnly == true) end
    controls.trashCan:SetChecked(db.trashCan ~= false)
    controls.openNote:SetChecked(db.openNote ~= false)
    controls.lootFeed:SetChecked(db.lootFeed == true)
    controls.fishingBar:SetChecked(db.fishingBar == true)
    controls.oneKeyFishing:SetChecked(db.oneKeyFishing == true)
    controls.fishingPanel:SetChecked(db.fishingPanel == true)
    controls.lootFeedHold:SetValue(ns.LootFeed:Hold(), true)
    controls.lootFeedWorth:SetChecked(db.lootFeedWorth ~= false)
    controls.bagsFull:SetChecked(db.bagsFullNotice ~= false)
    controls.openButton:SetChecked(db.openButton ~= false)
    controls.autoOpen:SetChecked(db.autoOpen == true)
    controls.arrow:SetChecked(db.arrowShown == true)
    controls.tomtom:SetChecked(db.useTomTom ~= false)
    controls.arrowRoute:SetChecked(db.arrowRoute ~= false)
    controls.arrowTeleports:SetChecked(db.arrowTeleports ~= false)
    controls.arrowDanger:SetChecked(db.arrowDanger ~= false)
    controls.arrowTrail:SetChecked(db.arrowTrail ~= false)
    controls.arrowCorpse:SetChecked(db.arrowCorpse ~= false)
    controls.arrowSize:SetValue(ns.ArrowUI and ns.ArrowUI.Size() or 100, true)
    controls.grindPins:SetChecked(db.grindPins ~= false)

    controls.tracker:SetChecked(not db.trackerHidden)
    controls.dodgeGroup:SetChecked(db.trackerDodgeGroup ~= false)
    controls.keepPanel:SetChecked(db.keepPanel == true)
    controls.savedFarms:SetChecked(db.savedFarms ~= false)
    controls.lastFarmOnSearch:SetChecked(db.lastFarmOnSearch ~= false)
    controls.lastFarmOnSearch:SetDisabled(db.savedFarms == false)
    controls.sessionTimer:SetChecked(db.sessionTimer == true)
    controls.sessionTimerAutoPause:SetChecked(db.sessionTimerAutoPause ~= false)
    controls.sessionTimerAutoPause:SetDisabled(db.sessionTimer ~= true)
    controls.runGraph:SetChecked(db.runGraph ~= false)
    controls.trackerGrowUp:SetChecked(db.trackerGrowUp == true)
    controls.recapStays:SetChecked(db.recapStays ~= false)
    controls.recapShow:SetValue(ns.RecapUI.Mode())
    controls.recapStays:SetDisabled(ns.RecapUI.Mode() ~= "card")
    controls.searchNames:SetChecked(db.searchNames ~= false)
    controls.seeThrough:SetValue(db.trackerSeeThrough == true and ns.TrackerUI:SeeThroughLevel() or 0, true)
    controls.goalsSeeThrough:SetValue(ns.SeeThrough:Level("goals"), true)
    controls.goalSpotsSeeThrough:SetValue(ns.SeeThrough:Level("places"), true)
    controls.rankUpSeeThrough:SetValue(ns.SeeThrough:Level("rankup"), true)
    controls.recapSeeThrough:SetValue(ns.SeeThrough:Level("recap"), true)
    controls.xpBarSeeThrough:SetValue(ns.SeeThrough:Level("xpbar"), true)
    controls.lootFeedSeeThrough:SetValue(ns.SeeThrough:Level("lootfeed"), true)
    controls.routeWindowSeeThrough:SetValue(ns.SeeThrough:Level("route"), true)
    controls.zoneBoardSeeThrough:SetValue(ns.SeeThrough:Level("zoneboard"), true)
    controls.report:SetChecked(db.trackerReport == true)
    controls.celebrate:SetChecked(db.trackerCelebrate ~= false)

    local ok, bank = pcall(function() return ns.Goals:CountsBank() end)
    controls.goalsBank:SetChecked(ok and bank == true)

    local level = ns.TrackerFX.Level()
    for index, name in ipairs(ns.TrackerFX.LEVELS) do
        if name == level then controls.effects:SetValue(index, true) end
    end
    controls.rareSound:SetChecked(ns.TrackerFX.RareSoundOn())
    controls.muteSounds:SetChecked(ns.Muted and ns.Muted() or false)
    controls.muteSoundsHere:SetChecked(ns.Muted and ns.Muted() or false)
    if ns.RankUp then
        controls.rankUp:SetChecked(ns.RankUp.On())
        controls.rankUpSound:SetChecked(ns.RankUp.SoundOn())
        controls.topFarm:SetChecked(ns.TopFarm.On())
        controls.statsBestCheer:SetChecked(ns.db.statsBestCheer ~= false)
    end
    controls.voice:SetChecked(ns.TrackerFX.VoiceOn())
    if ns.XPBarUI then
        controls.xpBar:SetChecked(ns.XPBarUI.On())
        controls.xpBarCheer:SetChecked(ns.XPBarUI.CheerOn())
        controls.xpBarChime:SetChecked(ns.XPBarUI.ChimeOn())
        controls.xpBarHideGame:SetChecked(ns.XPBarUI.HidesGame())
    end
    controls.textSize:Sync()
    if controls.lookFont then
        controls.lookFont:Sync()
        controls.lookColors:Sync()
        controls.lookFold:Sync()
    end
    controls.windowStyle:Sync()
    controls.combineButtons:SetChecked(not ns.SharedMinimap or ns.SharedMinimap.Combined())
    if controls.oneWindow then
        local One = ns.FarmerTabs and ns.FarmerTabs.One()
        controls.oneWindow:SetChecked(One ~= nil and One.On() == true)
        -- In the one window, All Addons is behind its gear, not on the switch.
        if self.pages.SetHidden then self.pages:SetHidden("all", One ~= nil and One.On() == true) end
    end
    if controls.snapPanels then controls.snapPanels:SetChecked(not ns.PanelSnap or ns.PanelSnap:IsOn()) end
    if controls.panelStyle and ns.PanelStyle then controls.panelStyle:SetValue(ns.PanelStyle:Index(), true) end
    if controls.trackerSlimBar and ns.SlimBar then controls.trackerSlimBar:SetValue(ns.SlimBar:Index(), true) end
    if controls.dockMap then controls.dockMap:SetChecked(ns.MapDock and ns.MapDock:IsOn() or false) end

    local usable = ns.Harvest:Capabilities().usable

    controls.record:SetChecked(usable and not db.harvestPaused)
    controls.record:SetDisabled(not usable)

    if not usable and not self.recordUnusable then
        self.recordUnusable = true
        self.recordRow:SetDescription(L["This client does not let addons read the loot window, so nothing can be recorded."])
        self.pages:Fit()
    end

    local corpses = ns.Harvest:CountCorpses()

    if corpses == 0 then
        self.harvestSummary:SetText(Util.Colored("muted", L["Nothing recorded yet."]))
    else
        self.harvestSummary:SetText(L.Format("%s recorded from %s.",
            Util.Plural(corpses, L["corpse"], L["corpses"]),
            Util.Plural(ns.Harvest:CountMobs(), L["mob"], L["mobs"])))
    end

    self.pages:Refresh()
end

--------------------------------------------------------------------------------
-- Position
--------------------------------------------------------------------------------

-- Settings opens in the main window's place, so it keeps the window's own
-- spot (`point`, `relativePoint`, `x`, `y`): the same anchor, size and
-- scale put it exactly where the window was. `settingsPoint`,
-- `settingsRelativePoint`, `settingsX` and `settingsY` stay in the save,
-- unread (2026-10-27).
function SettingsUI:SavePosition()
    if not (ns.db and self.frame) then return end
    if ns.FarmerTabs and ns.FarmerTabs.area then return end

    local point, _, relativePoint, x, y = self.frame:GetPoint()

    ns.db.point = point
    ns.db.relativePoint = relativePoint
    ns.db.x = x
    ns.db.y = y
end

function SettingsUI:RestorePosition()
    if not self.frame then return end

    local db = ns.db or {}

    if ns.Motion then ns.Motion:Stop(self.frame, "open", true) end
    self.frame:ClearAllPoints()
    self.frame:SetPoint(db.point or "CENTER", UIParent,
        db.relativePoint or "CENTER", db.x or 0, db.y or 40)
end

--------------------------------------------------------------------------------
-- Visibility
--------------------------------------------------------------------------------

-- How far below the window the tabs reach, kept on screen with it.
SettingsUI.TAB_HANG = 28

--- Open Settings. With the main window up it steps aside and Settings opens
--- in its place, at the same size and scale, without the opening rise.
function SettingsUI:Show()
    -- With "One Window:" ticked, the one window opens on Farmer's Settings.
    local Tabs = ns.FarmerTabs
    if Tabs and Tabs:Route("settings") then return end
    self:Build()

    if not self.frame:IsShown() then
        local main = ns.UI and rawget(ns.UI, "frame")
        local switching = main and main:IsShown()
        if switching then
            pcall(ns.UI.SavePosition, ns.UI)
            if Tabs then Tabs.switching = true end
            main:Hide()
            if Tabs then Tabs.switching = false end
        end
        if Tabs and Tabs.area then
            Tabs:LayIn(self)
            Tabs:Grow()
            self.frame:Show()
        else
            if self.pages and self.pages.fitted then self:TakeWindowSize() end
            Widgets.ApplySize(self.frame, ns.db and ns.db.windowScale)
            self:RestorePosition()
            self.frame:Show()
            if not switching then ns.Motion:Open(self.frame) end
        end
    end
    if self.tabStrip and self.tabStrip.selected ~= "settings" then self.tabStrip:Select("settings") end

    self:Refresh()
end

--- A tab under Settings was clicked: another opens the main window here.
--- Open Settings on the All Addons page (the one window's gear).
function SettingsUI:ShowAllAddons()
    -- The one Settings window holds the All Addons pages (2026-12-04).
    if ns.OneSettings then
        ns.OneSettings:Open("all")
        return
    end
    self:Show()
    if self.pages then self.pages:Show("all") end
end

function SettingsUI:OpenTab(key)
    if key == "settings" then return end
    if not ns.UI then return end
    ns.UI.searching = key ~= "search" or nil
    ns.UI:Show()
    ns.UI.searching = nil
    ns.UI:ShowTab(key)
end

function SettingsUI:Hide()
    if self.frame then self.frame:Hide() end
end

--- "One Window:" ticked or unticked here: written to every addon's save.
--- Ticked with Settings up, Settings moves into the one window.
function SettingsUI:SetOneWindow(on)
    local Tabs = ns.FarmerTabs
    local One = Tabs and Tabs.One()
    if not One then return end
    local inside = Tabs:Hosted()
    One.SetOn(on)
    if on and not inside and self.frame and self.frame:IsShown() then
        Tabs.switching = true
        self.frame:Hide()
        Tabs.switching = false
        self:Show()
    elseif not on and inside then
        self:Show()
    end
end

function SettingsUI:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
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
        if value == "titanforged" or value == "blizzard" then ns.db.windowStyle = value end
    elseif choice == "effects" then
        if value == "full" or value == "subtle" or value == "off" then if ns.TrackerFX then ns.TrackerFX:SetLevel(value) end end
    elseif choice == "useTomTom" then
        if ns.TomTom then ns.TomTom:SetOn(value and true or false) end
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
    if ns.SettingsUI and ns.SettingsUI.Refresh and ns.SettingsUI.frame and ns.SettingsUI.frame:IsShown() then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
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
    if self.controls and self.controls.muteSounds then self.controls.muteSounds:SetChecked(on) end
    if self.controls and self.controls.muteSoundsHere then self.controls.muteSoundsHere:SetChecked(on) end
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
    kit:Switch(L["One Key Fishing:"], L["Your Fish key lures, casts and reels in. Set it in Key Bindings."],
        function() return db().oneKeyFishing == true end, function(on) ns.OneKeyFishing:SetEnabled(on) end)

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
        kit:OnSync(function()
            zoneOnly:SetDisabled(not Route.IsOn())
            draw:SetDisabled(not Route.IsOn())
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
    kit:OnSync(function() banner:SetDisabled(not Board.IsOn()) end)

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
        ns.SettingsPages.FitStepper(pick, { names[0], names[1], names[2], names[3] })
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

    kit:Section(L["Kills & Loot"])
    kit:Pick(L["Size:"], nil, { { text = L["Full"], value = 1 }, { text = L["Slim Bar"], value = 2 } },
        function() return ns.SlimBar:Index() end, function(value) ns.SlimBar:Set(value) end)
    kit:Switch(L["Grow Upward:"], L["Kills & Loot keeps its bottom edge where you put it and grows up."],
        function() return db().trackerGrowUp == true end, function(on) ns.TrackerUI:SetGrowUp(on) end)

    kit:Section(L["Layout"])
    if ns.PanelStyle then
        kit:Pick(L["Panel Style:"], nil, { { text = L["Blackthornes"], value = 1 }, { text = L["Quest List"], value = 2 } },
            function() return ns.PanelStyle:Index() end, function(value) ns.PanelStyle:Set(value) end)
    end
    kit:Switch(L["Snap Panels:"], nil,
        function() return not ns.PanelSnap or ns.PanelSnap:IsOn() end,
        function(on) if ns.PanelSnap then ns.PanelSnap:SetOn(on) end end)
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
        restoreLabel = L["Farmer Settings:"],
        restoreHover = L["Puts Farmer's settings back to how they started. Your kills, loot, farms and goals stay."],
        open = function() SettingsUI:Show() end,
        parts = SettingsUI.OneSettingsParts,
        pages = SettingsUI.ONE_PAGES,
        page = function(pageKey, kit)
            local build = OnePage[pageKey]
            if build then build(kit) end
        end,
    })
end

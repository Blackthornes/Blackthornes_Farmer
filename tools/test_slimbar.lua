-- Slim Bar for Kills & Loot (UI/SlimBar.lua, the owner said build it
-- 2026-11-26).
--
-- What matters: Full Panel unless picked, so nothing changes for anyone who
-- never picks it; Slim Bar folds the panel to one line with gold an hour,
-- this run, kills and the clock; the mouse on it opens the whole list and
-- the mouse off folds it back after a moment; a click keeps it open; a
-- green drop shows on the bar for a while; the clock's tick writes only the
-- bar's words, never prices the session again; Full Panel puts every piece
-- back; the Settings choice and Set Default know the key.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("slimbar")

local ns = env.Load({ ui = true })
local Slim = ns.SlimBar
local TUI = ns.TrackerUI
local Tracker = ns.Tracker

ns.Harvest:OnEnable()
Tracker:OnEnable()
TUI:OnEnable()

local fire = ns.eventFrame:GetScript("OnEvent")
local serial = 0
local function Loot(mob, items)
    serial = serial + 1
    env.world.target = { name = mob, level = 8, dead = true, isPlayer = false,
        guid = "Creature-0-1-2-3-" .. serial }
    env.world.loot = items or {}
    fire(ns.eventFrame, "LOOT_OPENED")
end

local function Plain(text) return ns.Util.StripColor(text or ""):gsub("|T.-|t", "") end

local BOAR = "Mottled Boar"
local SCRAPS = { name = "Ruined Leather Scraps", id = 2934 }
local BELT = { name = "Wizard's Belt", id = 4827 }

--------------------------------------------------------------------------------
-- Off unless picked
--------------------------------------------------------------------------------

suite.check("Full Panel unless picked", not Slim.On() and Slim:Index() == 1
    and ns.db.trackerSlimBar == nil)
suite.check("the panel looks as it always has", TUI.title:GetText() == "Kills & Loot"
    and TUI.frame:GetHeight() > Slim.HEIGHT)
suite.check("no watcher runs for Full Panel", Slim.watch == nil
    or Slim.watch:GetScript("OnUpdate") == nil)

Loot(BOAR, { SCRAPS })
Loot(BOAR, {})

--------------------------------------------------------------------------------
-- Folded to the bar
--------------------------------------------------------------------------------

TUI.frame.IsMouseOver = function() return false end
suite.check("picking Slim Bar by its index saves it", Slim:Set(2) and ns.db.trackerSlimBar == true)
suite.check("it is folded to one line", Slim:Folded() and Slim.shape == "bar"
    and TUI.frame:GetHeight() == Slim.HEIGHT, TUI.frame:GetHeight())
local bar = Plain(TUI.title:GetText())
suite.check("the bar says this run and the kills", bar:find("this run", 1, true) ~= nil
    and bar:find("2 kills", 1, true) ~= nil, bar)
suite.check("the tabs, toolbar and lines are hidden", not TUI.tabStrip:IsShown()
    and not TUI.toolbar:IsShown() and not TUI.titleRow:IsShown())
local anyLine = false
for _, line in ipairs(TUI.lines) do if line:IsShown() then anyLine = true end end
suite.check("no line of the list shows", not anyLine)
suite.check("the panel still shows", TUI.frame:IsShown())
suite.check("the watcher runs", Slim.watch:GetScript("OnUpdate") ~= nil)

-- The gold an hour shows once the panel knows it.
local perHour = TUI.PerHour
TUI.PerHour = function() return 184000 end
TUI:Refresh()
bar = Plain(TUI.title:GetText())
suite.check("gold an hour leads the bar", bar:find("^ ?18g 40s an hour") ~= nil, bar)
TUI.PerHour = perHour

-- The clock.
suite.check("the clock reads minutes under an hour", Slim.Clock(1182) == "19:42")
suite.check("and hours past one", Slim.Clock(3725) == "1:02:05")

--------------------------------------------------------------------------------
-- The clock's tick prices nothing
--------------------------------------------------------------------------------

local priced = 0
local session = ns.Value.Session
ns.Value.Session = function(...) priced = priced + 1 return session(...) end
local refreshed = 0
local refresh = TUI.Refresh
TUI.Refresh = function(...) refreshed = refreshed + 1 return refresh(...) end
for _ = 1, 5 do Slim:Tick() end
suite.check("the tick never prices the session", priced == 0, priced)
suite.check("nor redraws the panel", refreshed == 0, refreshed)
ns.Value.Session = session
TUI.Refresh = refresh

--------------------------------------------------------------------------------
-- The mouse
--------------------------------------------------------------------------------

TUI.frame.IsMouseOver = function() return true end
Slim:Look(Slim.LOOK)
suite.check("the mouse on the bar opens the list", Slim:IsOpen() and not Slim:Folded()
    and Slim.shape == "open")
suite.check("the list is the whole panel", TUI.frame:GetHeight() > Slim.HEIGHT
    and TUI.toolbar:IsShown() and TUI.titleRow:IsShown())
suite.check("its title line keeps the bar's words",
    Plain(TUI.title:GetText()):find("this run", 1, true) ~= nil)
suite.check("how to keep it open is on the bar's hover",
    Slim.tipShown == true and GameTooltip._lines[#GameTooltip._lines] == "Click the bar to keep the list open.")
suite.check("not a line on the panel", TUI.titleRow.left:GetText() == "")
suite.check("no | between the numbers", (TUI.title:GetText() or ""):find("||", 1, true) == nil)

TUI.frame.IsMouseOver = function() return false end
Slim:Look(Slim.LOOK)
suite.check("a moment off it, the list stays", Slim:IsOpen())
for _ = 1, 4 do Slim:Look(Slim.LOOK) end
suite.check("then it folds back", Slim:Folded() and TUI.frame:GetHeight() == Slim.HEIGHT)

-- Never mid-drag.
TUI.frame.IsMouseOver = function() return true end
Slim:Look(Slim.LOOK)
TUI.frame.IsMouseOver = function() return false end
TUI.dragging = true
for _ = 1, 10 do Slim:Look(Slim.LOOK) end
suite.check("a drag never folds it under the mouse", Slim:IsOpen())
TUI.dragging = nil
for _ = 1, 5 do Slim:Look(Slim.LOOK) end
suite.check("let go, it folds", Slim:Folded())

-- A click keeps it open.
local up = TUI.frame:GetScript("OnMouseUp")
local down = TUI.frame:GetScript("OnMouseDown")
down(TUI.frame, "LeftButton")
up(TUI.frame, "LeftButton")
suite.check("a click keeps the list open", Slim.pinned == true and not Slim:Folded())
suite.check("kept open, the hint goes", TUI.titleRow.left:GetText() == "" and not Slim.tipShown)
for _ = 1, 10 do Slim:Look(Slim.LOOK) end
suite.check("the mouse off does not fold it", not Slim:Folded())
down(TUI.frame, "LeftButton")
up(TUI.frame, "LeftButton")
suite.check("a second click lets it fold", Slim:Folded())

-- A drag is not a click.
down(TUI.frame, "LeftButton")
TUI.frame:GetScript("OnDragStart")(TUI.frame)
TUI.frame:GetScript("OnDragStop")(TUI.frame)
up(TUI.frame, "LeftButton")
suite.check("a drag does not keep it open", not Slim.pinned)

-- The right-click menu.
local opened
local open = ns.RowMenu.Open
ns.RowMenu.Open = function(_, lines, opts) opened = { lines = lines, opts = opts } end
down(TUI.frame, "RightButton")
up(TUI.frame, "RightButton")
ns.RowMenu.Open = open
suite.check("a right-click opens Sort", opened ~= nil and opened.opts.title == "Sort"
    and #opened.lines >= 2)

-- Middle-click on the minimap button keeps the list open too.
ns.UI:BringBackPanels()
suite.check("middle-click keeps the list open", Slim.pinned == true and not Slim:Folded())
ns.UI:BringBackPanels()
suite.check("and lets it fold again", Slim:Folded())

--------------------------------------------------------------------------------
-- A good drop on the bar
--------------------------------------------------------------------------------

local quality = ns.TrackerFX.QualityOf
ns.TrackerFX.QualityOf = function(name) return name == BELT.name and 2 or 1 end
Loot(BOAR, { SCRAPS })
suite.check("a white drop leaves the bar as it is", Slim.flash == nil)
local clock = 100
_G.GetTime = function() return clock end
local after = C_Timer.After
-- The redraw after a loot runs; the bar's own wait is left to the clock.
C_Timer.After = function(delay, fn) if delay == 0 then fn() end end
Loot(BOAR, { BELT })
local flash = Plain(TUI.title:GetText())
suite.check("a green drop shows on the bar", flash:find("Wizard's Belt", 1, true) ~= nil
    and flash:find("from Mottled Boar", 1, true) ~= nil, flash)
clock = clock + Slim.FLASH + 1
Slim:Tick()
suite.check("a few seconds later the bar comes back",
    Plain(TUI.title:GetText()):find("this run", 1, true) ~= nil, Plain(TUI.title:GetText()))
C_Timer.After = after
_G.GetTime = nil
ns.TrackerFX.QualityOf = quality

--------------------------------------------------------------------------------
-- Full Panel again
--------------------------------------------------------------------------------

suite.check("picking Full Panel saves it as unset", Slim:Set(1) and ns.db.trackerSlimBar == nil)
suite.check("the title comes back", TUI.title:GetText() == "Kills & Loot")
suite.check("and the whole panel", TUI.frame:GetHeight() > Slim.HEIGHT
    and TUI.toolbar:IsShown() and TUI.titleRow:IsShown() and TUI.titleRow.left:GetText() == "")
suite.check("the watcher stops", Slim.watch:GetScript("OnUpdate") == nil)
suite.check("a word it does not know changes nothing", not Slim:Set("round") and ns.db.trackerSlimBar == nil)

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

local keys = {}
for _, key in ipairs(ns.SettingsUI.SETTING_KEYS) do keys[key] = true end
suite.check("Set Default puts it back", keys.trackerSlimBar == true)

local choice = env.SettingsControl(ns, "farmer", "panels", "Size:")
suite.check("Settings has the choice", choice ~= nil)
choice.choose(2)
suite.check("picking Slim Bar in Settings turns it on", Slim.On() and Slim:Folded())
choice.choose(1)
suite.check("and Full Panel off", not Slim.On())

--------------------------------------------------------------------------------
-- Room for the gems and the Open button
--------------------------------------------------------------------------------

Slim:Set(2)
do
    local gems = TUI.gems
    local taken = 12 + 6
    for _, key in ipairs({ "close", "fold", "lock", "see" }) do
        suite.check("the title line has its " .. key .. " gem", gems[key] ~= nil)
        taken = taken + 16 + (key == "close" and 0 or 4)
    end
    local text = "abc"
    suite.check("the words end clear of the last gem",
        Slim.WidthFor(text) >= taken + ns.Theme.TextWidth("normal", text) + 8, Slim.WidthFor(text))

    local Open = ns.OpenButton
    local queue, total, enabled = Open.queue, Open.total, ns.db.openButton
    ns.db.openButton = nil
    Slim.wide = nil
    TUI:Refresh()
    local before = TUI.frame:GetWidth()
    Open.queue, Open.total = { { bag = 0, slot = 1, itemID = 5523 } }, 1
    Open:Draw()
    suite.check("the Open button shows on the bar", Open.button and Open.button:IsShown())
    suite.check("and the bar makes room for it", TUI.frame:GetWidth() >= before + Open.SIZE + 6,
        before .. " then " .. TUI.frame:GetWidth())
    Open.queue, Open.total = queue, 0
    Open:Draw()
    Open.total, ns.db.openButton = total, enabled
end

--------------------------------------------------------------------------------
-- A milestone on the bar: no banner hanging under it
--------------------------------------------------------------------------------

do
    local FX = ns.TrackerFX
    local level = FX.Level
    FX.Level = function() return "full" end
    if FX.banner then FX.banner:Hide() end
    FX:Unlocked({ title = "CHAMPION", subject = "Boar", key = "mob:Boar", champion = true })
    suite.check("no banner while folded to the bar", not (FX.banner and FX.banner:IsShown()))

    -- Open, with the timer's strip on: the banner starts under the strip.
    Slim:Set(1)
    TUI:Refresh()
    local kept = TUI.timerHeight
    TUI.timerHeight = 30
    FX:Unlocked({ title = "CHAMPION", subject = "Boar", key = "mob:Boar" })
    suite.check("the full panel has its banner", FX.banner and FX.banner:IsShown())
    suite.check("at the top of the list, under the timer", FX.banner and FX.banner._point
        and FX.banner._point[5] == -(TUI:Top() + 4), FX.banner and FX.banner._point and FX.banner._point[5])
    TUI.timerHeight = kept
    FX.banner:Hide()
    FX.Level = level
end

--------------------------------------------------------------------------------
-- Grow Upward: folding keeps the bottom edge
--------------------------------------------------------------------------------

do
    local frame = TUI.frame
    local point, bottom = ns.db.trackerGrowUp, ns.db.trackerBottom
    frame.GetLeft = function() return 40 end
    ns.db.trackerGrowUp, ns.db.trackerBottom = true, 300
    Slim:Set(2)
    TUI:Refresh()
    suite.check("the bar sits on the panel's bottom edge",
        frame._point[3] == "BOTTOMLEFT" and frame._point[5] == 300 + Slim.HEIGHT, tostring(frame._point[5]))
    -- The list opens up from there, so the mouse is on its bottom line: a
    -- click where the bar was keeps the list open.
    local cursor, y = rawget(_G, "GetCursorPosition"), 310
    _G.GetCursorPosition = function() return 60, y end
    frame.GetEffectiveScale = function() return 1 end
    frame.GetTop = function() return 700 end
    frame.GetBottom = function() return 300 end
    local up = frame:GetScript("OnMouseUp")
    Slim.pinned, Slim.hovered, Slim.dragged = nil, true, nil
    y = 500
    up(frame, "LeftButton")
    suite.check("a click in the middle of the list pins nothing", not Slim.pinned)
    y = 310
    up(frame, "LeftButton")
    suite.check("a click where the bar was keeps the list open", Slim.pinned == true)
    up(frame, "LeftButton")
    suite.check("another one there leaves it open", Slim.pinned == true)
    y = 690
    up(frame, "LeftButton")
    suite.check("a click on the title line lets it fold", not Slim.pinned)
    ns.db.trackerGrowUp = nil
    y = 310
    up(frame, "LeftButton")
    suite.check("with Grow Upward off the bottom line is only the list", not Slim.pinned)
    Slim.hovered, _G.GetCursorPosition = nil, cursor
    frame.GetEffectiveScale, frame.GetTop, frame.GetBottom = nil, nil, nil
    ns.db.trackerGrowUp, ns.db.trackerBottom = point, bottom
    frame.GetLeft = nil
    Slim:Set(1)
end

--------------------------------------------------------------------------------
-- Grow Upward at the top of the screen: the bar can stay up there
--------------------------------------------------------------------------------

do
    local frame, db = TUI.frame, ns.db
    local kept = {}
    for _, key in ipairs({ "trackerGrowUp", "trackerBottom", "trackerBarLow", "trackerPoint",
        "trackerRelativePoint", "trackerX", "trackerY" }) do kept[key] = db[key] end
    local SCREEN = 768
    local over, cursor, screen = frame.IsMouseOver, rawget(_G, "GetCursorPosition"), UIParent.GetHeight
    local mouse = 0
    _G.GetCursorPosition = function() return 60, mouse end
    UIParent.GetHeight = function() return SCREEN end
    -- The frame answers from where it was last put, kept on the screen as
    -- the game keeps it (SetClampedToScreen).
    frame.GetEffectiveScale = function() return 1 end
    frame.GetLeft = function() return frame._point[4] end
    frame.GetTop = function()
        local p = frame._point
        local top = p[3] == "BOTTOMLEFT" and p[5] or SCREEN + p[5]
        return math.min(SCREEN, math.max(top, frame:GetHeight()))
    end
    frame.GetBottom = function() return frame:GetTop() - frame:GetHeight() end
    local function Mouse(on)
        Slim.hovered = on or nil
        TUI:Refresh()
    end
    local function Drop(top, y)
        frame:GetScript("OnDragStart")(frame)
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 40, top)
        mouse = y
        frame:GetScript("OnDragStop")(frame)
        TUI:Refresh()
    end

    Slim:Set(2)
    db.trackerGrowUp = true
    Mouse(true)
    local tall = frame:GetHeight()
    suite.check("the open list is taller than the bar", tall > 2 * Slim.HEIGHT, tostring(tall))

    -- Pulled up by the bar as far as it goes: the mouse ends at the top.
    Drop(SCREEN + 60, SCREEN - 2)
    suite.check("the list is at the top of the screen", frame:GetTop() == SCREEN, tostring(frame:GetTop()))
    Mouse(false)
    suite.check("folded, the bar stays at the top", frame:GetTop() == SCREEN, tostring(frame:GetTop()))
    Mouse(true)
    suite.check("opened again, the list is still there", frame:GetTop() == SCREEN, tostring(frame:GetTop()))
    -- There the list opens down, so its bottom line is only the list.
    Slim.pinned, Slim.dragged, mouse = nil, nil, frame:GetBottom() + 5
    frame:GetScript("OnMouseUp")(frame, "LeftButton")
    suite.check("a click on its bottom line pins nothing", not Slim.pinned)
    Slim.pinned = nil
    -- A new size for the panel is not a new spot for the bar.
    TUI:AnchorTop()
    TUI:SavePosition()
    Mouse(false)
    TUI:Place()
    suite.check("the bar is there after a new size and at the next login",
        frame:GetTop() == SCREEN, tostring(frame:GetTop()))

    -- A bar low on the screen stays where it is.
    Drop(100 + Slim.HEIGHT, 110)
    suite.check("a bar put low is low", frame:GetBottom() == 100, tostring(frame:GetBottom()))
    Mouse(true)
    suite.check("its list opens up from it", frame:GetBottom() == 100, tostring(frame:GetBottom()))
    Mouse(false)
    suite.check("and folds back to it", frame:GetBottom() == 100, tostring(frame:GetBottom()))

    -- A low bar whose list reaches the top, moved sideways by the bar: the
    -- mouse is still low, and so is the bar.
    local low = SCREEN - tall
    Mouse(true)
    Drop(SCREEN, low + 10)
    Mouse(false)
    suite.check("a list held by its bottom line folds to it",
        frame:GetBottom() == low, tostring(frame:GetBottom()))
    Mouse(true)
    TUI:AnchorTop()
    TUI:SavePosition()
    Mouse(false)
    suite.check("a new size leaves that bar low too", frame:GetBottom() == low, tostring(frame:GetBottom()))

    -- Put at the top before the bar's end was kept.
    db.trackerBarLow = nil
    TUI:Place()
    suite.check("a list left at the top before has its bar there",
        frame:GetTop() == SCREEN, tostring(frame:GetTop()))

    -- Put at the top with Move Windows, the list held open by a click.
    Drop(100 + Slim.HEIGHT, 110)
    Slim.pinned, mouse = true, 5
    TUI:Refresh()
    for _, piece in ipairs(ns.MoveWindows.PIECES) do
        if piece.key == "tracker" then piece.put(40, SCREEN, nil, nil, frame) end
    end
    Slim.pinned = nil
    Mouse(false)
    suite.check("put at the top with Move Windows, the bar stays there",
        frame:GetTop() == SCREEN, tostring(frame:GetTop()))

    db.trackerBarLow = true
    ns.SettingsUI:ResetTrackerSpot()
    suite.check("Set Default forgets which end the bar was on", db.trackerBarLow == nil)

    -- Full Panel keeps its bottom edge up there, as it always has.
    db.trackerPoint, db.trackerRelativePoint, db.trackerX, db.trackerY = "TOPLEFT", "BOTTOMLEFT", 40, SCREEN
    db.trackerBottom = 500
    Slim:Set(1)
    TUI:KeepBottom()
    suite.check("Full Panel still keeps its bottom edge",
        frame._point[5] == 500 + frame:GetHeight(), tostring(frame._point[5]))

    for _, key in ipairs({ "trackerGrowUp", "trackerBottom", "trackerBarLow", "trackerPoint",
        "trackerRelativePoint", "trackerX", "trackerY" }) do db[key] = kept[key] end
    frame.IsMouseOver, _G.GetCursorPosition, UIParent.GetHeight = over, cursor, screen
    frame.GetEffectiveScale, frame.GetLeft, frame.GetTop, frame.GetBottom = nil, nil, nil, nil
end

--------------------------------------------------------------------------------
-- Open, the clock ends clear of the gems too
--------------------------------------------------------------------------------

do
    local ReadNumbers, Text = Slim.ReadNumbers, Slim.Text
    local long = "12g 34s 56c an hour      12g 34s 56c this run      123 kills      1:09:21"
    Slim.ReadNumbers, Slim.Text = function() return {} end, function() return long end
    Slim.flash = nil
    Slim:Set(2)
    Slim.hovered, TUI.tabNeeds = true, nil
    TUI:Refresh()
    suite.check("the open list is as wide as the bar's words and every gem",
        TUI.title:GetText() == long and TUI.frame:GetWidth() >= Slim.WidthFor(long),
        TUI.frame:GetWidth() .. " of " .. Slim.WidthFor(long))
    Slim.ReadNumbers, Slim.Text = ReadNumbers, Text
    Slim.hovered, TUI.tabNeeds = nil, nil
    Slim:Set(1)
end

suite.done()

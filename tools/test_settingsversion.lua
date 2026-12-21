-- The Settings tab and the version in the main window's foot (2026-12-18),
-- outside WoW. In the glass look the tabs sit inside the window's glass and
-- the version shares their row, left of the size grip. Settings sat flush
-- with the window's right end, as far in as the version, so once the window
-- had grown (or in the one window) the two were drawn on top of each other.
--
-- What must hold:
--   1. In the glass look Settings ends short of the version, in every
--      language, at the narrowest window and a wide one.
--   2. After the window grows, and in the one window, it still does; there
--      the window stops short of the area's foot and the tabs and version
--      sit under it, inside the one window, and go back with it after.
--   3. Settings sits at the right end of the tabs from the first look, not
--      only once the window has changed width.
--   4. In the house look nothing moves: the version is inside the window
--      and Settings ends at the tabs' inset.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settingsversion")
local check = suite.check

local TAB_INSET = 34

local function Load(glass, locale, width, screen)
    local ns = env.Load({ ui = true, glass = glass, locale = locale })
    -- A narrow screen pulls the window down to its narrowest (UI:ScreenRoom).
    if screen then UIParent._width = screen end
    ns.GlassLook.Reset()
    ns.db.windowWidth = width
    -- The test frames keep no size from SetSize; the main window's does,
    -- as in the game, so its first width is known.
    local create = _G.CreateFrame
    _G.CreateFrame = function(kind, name, ...)
        local frame = create(kind, name, ...)
        if name == "BlackthornesFarmerFrame" then
            function frame:SetSize(w, h) self._width, self._height = w, h end
        end
        return frame
    end
    return ns
end

--- Where the Settings tab ends, from the window's left edge.
local function SettingsRight(UI)
    for _, tab in ipairs(UI.tabStrip.tabs) do
        if tab.key == "settings" then return TAB_INSET + tab.left + tab.span end
    end
end

--- Where the version's words start, from the window's left edge.
local function VersionLeft(ns, width)
    local words = ns.Theme.TextWidth("tiny", ns.VersionLabel())
    -- Clear of the size grip, as the version is placed (UI/Main.lua).
    return width - (ns.Widgets.SIZE_GRIP + 18) - words
end

--- The gap between the end of Settings and the start of the version.
local function Gap(ns, width)
    return VersionLeft(ns, width) - SettingsRight(ns.UI)
end

-- 2. The window grows (the way it was seen in the game).
do
    local ns = Load(true, nil, 724)
    local UI = ns.UI
    UI:Build()
    UI:Show()
    ns.db.windowWidth = 1500
    UI:ApplySize()
    local width = UI.frame:GetWidth()
    check("the window grew", width == 1500, width)
    check("grown: Settings ends short of the version", Gap(ns, width) >= 8, Gap(ns, width))
    check("grown: Settings still at the right end", Gap(ns, width) <= 30, Gap(ns, width))
    UI:Hide()
end

-- 1 and 3. Glass, every language, the narrowest window (on a narrow
-- screen) and a wide one.
for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    for _, case in ipairs({ { 1400, 760 }, { 980 }, { 1400 } }) do
        local ns = Load(true, locale, case[1], case[2])
        local UI = ns.UI
        UI:Build()
        local built = UI.frame:GetWidth()
        local where = locale .. " at " .. built
        if case[2] then check(where .. ": the narrowest window", built == 724) end
        check(where .. ": glass is on", ns.Theme.Glass() == true)
        check(where .. ": the version clear of the grip", rawget(UI.versionLabel, "_point")[4]
            == -(ns.Widgets.SIZE_GRIP + 18))
        check(where .. ": Settings ends short of the version", Gap(ns, built) >= 8,
            ("gap %s"):format(tostring(Gap(ns, built))))
        if built > 900 or not case[2] then
            check(where .. ": Settings at the right end from the first look", Gap(ns, built) <= 30,
                ("gap %s"):format(tostring(Gap(ns, built))))
        end
    end
end

-- 2. The one window.
do
    _G.BlackthornesWindow = nil
    local ns = Load(true, nil, 724)
    local UI, Tabs, SW = ns.UI, ns.FarmerTabs, ns.SharedWindow
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then module:OnEnable() end
    end
    UI:JoinSharedMinimap()
    SW.SetOn(true)
    UI:Show()
    local hub = _G.BlackthornesWindow
    local area = hub.frame and hub.frame.area
    check("one window: Farmer is in it", Tabs:Hosted() and UI.frame:GetParent() == area)
    area:SetWidth(1200)
    Tabs:LayIn(UI)
    check("one window: Settings ends short of the version", Gap(ns, 1200) >= 8, Gap(ns, 1200))
    check("one window: Settings at the right end", Gap(ns, 1200) <= 30, Gap(ns, 1200))
    -- In the glass look the tabs sit inside the window's glass, which
    -- reaches below it over them. Hung below the area, the tabs and their
    -- glass fell out past the one window's foot (a report, 2026-12-20), so
    -- the window stops that far short of the area's foot and the tabs and
    -- the version sit under it, inside the area.
    local hang = tonumber(rawget(UI.frame, "glassTabsInside")) or 0
    check("one window: the window's glass reaches over its tabs", hang > 0, hang)
    -- The fake frames keep the last point set: the foot is set last.
    local foot = rawget(UI.frame, "_point")
    foot = foot and foot[1] == "BOTTOMRIGHT" and foot or nil
    check("one window: the window stops short of the area's foot by the tabs", foot
        and foot[2] == area and foot[3] == "BOTTOMRIGHT" and foot[5] == hang,
        foot and ("%s %s %s"):format(tostring(foot[2] == area), tostring(foot[3]), tostring(foot[5])) or "no foot")
    local strip, version = rawget(UI.tabStrip, "_point"), rawget(UI.versionLabel, "_point")
    check("one window: the tabs hang under the window, inside the area", strip[2] == UI.frame
        and strip[3] == "BOTTOMLEFT" and strip[5] == 0, ("%s %s"):format(tostring(strip[3]), tostring(strip[5])))
    check("one window: the version shares the tabs' row", version[2] == UI.frame
        and version[3] == "BOTTOMRIGHT" and version[5] == -1, tostring(version[5]))
    Tabs:LayOut(UI)
    version = rawget(UI.versionLabel, "_point")
    check("its own place again: the version back under the window", version[2] == UI.frame
        and version[3] == "BOTTOMRIGHT" and version[5] == -1)
end

UIParent._width = nil

-- 4. The house look: as before.
do
    local ns = Load(false, nil, 1400)
    local UI = ns.UI
    UI:Build()
    local width = UI.frame:GetWidth()
    check("house: glass is off", ns.Theme.Glass() == false)
    check("house: the version is inside the window", rawget(UI.versionLabel, "_point")[1] == "BOTTOMRIGHT")
    check("house: Settings ends at the tabs' inset", SettingsRight(UI) == width - TAB_INSET,
        ("%s of %s"):format(tostring(SettingsRight(UI)), tostring(width)))
    ns.db.windowWidth = 1500
    UI:ApplySize()
    check("house grown: Settings ends at the tabs' inset", SettingsRight(UI) == 1500 - TAB_INSET,
        SettingsRight(UI))
end

suite.done()

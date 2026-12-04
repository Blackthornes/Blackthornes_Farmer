-- Settings as the window's last tab (the owner, 2026-10-27: "Last tab on
-- bottom right will always be settings").
--
-- What must hold:
--   1. The tabs are Search, Rankings, Grind, Stats and Settings, Settings
--      last and flush right on the strip.
--   2. The Settings tab opens the one Settings window on Farmer's pages;
--      the main window stays up on its own tab.
--   3. The minimap's right-click still opens and closes Settings.
--   4. The header has no Settings button any more.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settingstab")

local ns = env.Load({ ui = true })
local UI, SettingsUI = ns.UI, ns.SettingsUI

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

-- 1.
local tabs = UI.Tabs()
suite.check("six tabs, Farms among them", #tabs == 6, #tabs)
suite.check("Settings last, on the right", tabs[6].key == "settings" and tabs[6].right == true)
suite.check("the others in order", tabs[1].key == "search" and tabs[2].key == "rankings"
    and tabs[3].key == "grind" and tabs[4].key == "farms" and tabs[5].key == "stats")
suite.check("Farms shows by default", tabs[4].shown() == true)
ns.SavedFarms:SetOn(false)
suite.check("and hides once Saved Farms is unticked", tabs[4].shown() == false)

-- A save left on the Home tab (taken out 2026-11-27) opens on Search.
suite.check("no Home tab", (function()
    for _, t in ipairs(tabs) do if t.key == "home" then return false end end
    return true
end)())
ns.db.lastTab = "home"
UI:Toggle()
suite.check("a save left on Home opens on Search", UI.frame:IsShown() and UI.tab == "search", UI.tab)
UI:Hide()

UI:Show()
local strip = UI.tabStrip
local search, settings
for _, button in ipairs(strip.tabs or {}) do
    if button.key == "search" then search = button end
    if button.key == "settings" then settings = button end
end
suite.check("Settings sits past the others",
    settings and search and settings.right == true and (settings.left or 0) > (search.left or 0))

-- 2.
UI:ShowTab("settings")
suite.check("Settings opens", SettingsUI:IsShown() and ns.OneSettings.Window.addon == "farmer")
suite.check("the window stays up", UI.frame:IsShown())
suite.check("the window's tab stays lit", strip.selected == "search", strip.selected)
SettingsUI:Hide()
UI:Hide()

-- 3.
SettingsUI:Toggle()
suite.check("Settings opens from the minimap", SettingsUI:IsShown())
SettingsUI:Toggle()
suite.check("and closes", not SettingsUI:IsShown())

-- 4.
suite.check("no Settings button in the header", rawget(UI, "settingsButton") == nil)

suite.done()

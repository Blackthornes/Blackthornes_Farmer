-- The Panels page in the one Settings window (UI/Settings.lua OnePage.panels,
-- 2026-12-04): the Windows table (one line a window: Show, See-Through,
-- Reset), and old saved page keys opening the page their rows are on now.
-- Every saved key is the one it was.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("windowspage")

local ns = env.Load({ ui = true })
local SettingsUI, L = ns.SettingsUI, ns.L

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

-- Old page keys go to the page their rows are on now.
local old = SettingsUI.OLD_PAGES
suite.check("old saves of General, Windows and Advanced open Panels",
    old.general == "panels" and old.windows == "panels" and old.advanced == "panels")
suite.check("a save left on the Experimental page opens the first page", old.experimental == "tally")
suite.check("the shared pages open All Addons",
    old.tooltips == "all" and old.sounds == "all" and old.sharing == "all" and old.about == "all")
suite.check("no page takes a key that old saves send elsewhere", old.panels == nil and old.tally == nil)

-- The Windows table: each window's line holds its Show and its Reset.
local function Line(label)
    local _, row = env.SettingsControl(ns, "farmer", "panels", label)
    return row
end
local function Reset(row)
    for _, frame in ipairs(env.Descendants(row)) do
        local label = rawget(frame, "label")
        local text = label and label.GetText and label:GetText()
        if text == L["Reset"] and frame:GetScript("OnClick") then return frame end
    end
end
local function ShowSwitch(row)
    for _, frame in ipairs(env.Descendants(row)) do
        if rawget(frame, "isSwitch") then return frame end
    end
end

for _, label in ipairs({ "Kills & Loot", "Goals", "Where to Farm", "Top 15", "XP Bar", "Loot Feed",
    "Route", "Fishing Panel", "Zone Board" }) do
    local row = Line(L[label])
    suite.check(label .. " has a line with a Reset", row ~= nil and Reset(row) ~= nil)
end
suite.check("Run Recap has a line", Line(L["Run Recap"]) ~= nil)

-- Reset moves one window and nothing else.
ns.db.trackerX, ns.db.trackerY = 123, -45
ns.db.trackerWidth = 300
ns.db.lootFeedX = 77
env.Click(Reset(Line(L["Kills & Loot"])))
suite.check("Reset puts Kills & Loot back", ns.db.trackerX == ns.DEFAULTS.trackerX
    and ns.db.trackerY == ns.DEFAULTS.trackerY, tostring(ns.db.trackerX))
suite.check("and keeps its size", ns.db.trackerWidth == 300)
suite.check("and leaves the other windows where they are", ns.db.lootFeedX == 77)

ns.db.windowSpots = { ["farmer.fishingpanel"] = { x = 10, y = 20 }, ["farmer.export"] = { x = 1, y = 2 } }
env.Click(Reset(Line(L["Fishing Panel"])))
suite.check("Reset forgets the Fishing Panel's spot only",
    ns.db.windowSpots["farmer.fishingpanel"] == nil and ns.db.windowSpots["farmer.export"] ~= nil)

if ns.MapDock then
    ns.MapDock.loose = true
    env.Click(Reset(Line(L["Where to Farm"])))
    suite.check("Reset lets Where to Farm go back to its place", ns.MapDock.loose == nil)
end

-- The Kills & Loot switch writes the same saved value.
local show = ShowSwitch(Line(L["Kills & Loot"]))
local was = ns.db.trackerHidden
env.Click(show)
suite.check("the Kills & Loot switch writes trackerHidden", show ~= nil and ns.db.trackerHidden ~= was)
env.Click(show)

-- Under the table.
for _, label in ipairs({ "Snap Panels:", "Grow Upward:" }) do
    suite.check(label .. " sits on Panels", env.SettingsControl(ns, "farmer", "panels", L[label]) ~= nil)
end

-- What every Blackthornes addon shares is on All Addons.
suite.check("Mute All Sounds is on All Addons' Sounds page",
    env.SettingsControl(ns, "all", "sounds", L["Mute All Sounds:"]) ~= nil)
SettingsUI:SetMuteSounds(true)
local mute = env.SettingsControl(ns, "all", "sounds", L["Mute All Sounds:"])
suite.check("turning Mute on shows on the switch", ns.db.muteSounds == true and mute:GetChecked() == true)
SettingsUI:SetMuteSounds(false)
mute = env.SettingsControl(ns, "all", "sounds", L["Mute All Sounds:"])
suite.check("and off clears it", not ns.db.muteSounds and not mute:GetChecked())
ns.WhatsNew:SetOn(false)
local after = env.SettingsControl(ns, "all", "whatsnew", L["After Updates:"])
suite.check("After Updates shows what is saved", after and after:GetValue() == "off",
    tostring(after and after:GetValue()))
ns.WhatsNew:SetOn(true)
SettingsUI:ShowAllAddons()
suite.check("the one window's gear opens the one Settings window", ns.OneSettings:IsShown())
SettingsUI:Hide()

suite.done()

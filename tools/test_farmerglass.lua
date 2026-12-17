-- Farmer's own screens in the glass look (2026-12-17), outside WoW.
--
-- What must hold, only while the glass look is on (every other look draws
-- as before):
--   1. Headings, chips and tags read in Title Case, each language its own
--      way (Util.TitleCase); words with a small letter are never touched.
--   2. A picked chip is a dark face with a faint gold tint, never a bright
--      gold one.
--   3. Money shows coin pictures in place of g, s and c.
--   4. The main window shows "Farmer" where the emblem was, its tabs sit
--      inside its glass, and the version sits in the foot beside the grip,
--      so the footers get the whole width.
--   5. Kills & Loot's Farm and Loot tabs are plain words with one short
--      gold line, and its body and the Run Recap's are solid.
--   6. Grind's My Level and Rankings' switches read in Title Case.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("farmerglass")
local check = suite.check

local function Load(glass)
    local ns = env.Load({ ui = true, glass = glass })
    ns.GlassLook.Reset()
    return ns
end

-- 1. Title Case, language by language.
do
    local ns = Load(false)
    local T = ns.Util.TitleCase
    check("English: every word big", T("PER KILL", "en") == "Per Kill")
    check("English: small words stay small", T("RATE OF DROP", "en") == "Rate of Drop")
    check("English: XP stays", T("XP PER HOUR", "en") == "XP Per Hour")
    check("English: a slash", T("MOB / NODE", "en") == "Mob / Node")
    check("English: numbers", T("YOUR TOP 15", "en") == "Your Top 15")
    check("German: nouns big, small words small", T("EP PRO STUNDE", "de") == "EP pro Stunde")
    check("German: umlauts", T("WÄCHTER ÜBER ÖDLAND", "de") == "Wächter über Ödland", T("WÄCHTER ÜBER ÖDLAND", "de"))
    check("French: the first word only", T("PE PAR HEURE", "sentence") == "PE par heure")
    check("French: accents", T("ÉLÉMENT", "sentence") == "Élément")
    check("Russian: Cyrillic", T("ОПЫТ В ЧАС", "sentence") == "Опыт в час")
    check("Russian: Ё", T("ЁЛКА", "sentence") == "Ёлка")
    check("Chinese stays", T("每次击杀", "none") == "每次击杀")
    check("mixed case is never touched", T("Per kill", "en") == "Per kill")
    check("a sign alone stays", T("#", "en") == "#")
    check("English: at stays small", T("GOOD AT LEVEL 24", "en") == "Good at Level 24")
    check("outside the glass look a heading stays in capitals", ns.Util.Heading("PER KILL") == "PER KILL")
end

-- 2 to 6 in the house look: nothing changes.
do
    local ns = Load(false)
    local Theme, Widgets = ns.Theme, ns.Widgets
    check("house: glass is off", ns.GlassLook.On() == false and Theme.Glass() == false)
    local parent = CreateFrame("Frame", nil, UIParent)
    local label = Theme.CreateLabel(parent, "tiny", "heading")
    label:SetText("PER KILL")
    check("house: a heading stays in capitals", label:GetText() == "PER KILL")
    local chip = Widgets.CreateChip(parent, "ANY TYPE")
    check("house: a chip stays in capitals", chip.label:GetText() == "ANY TYPE")
    check("house: money in letters", ns.Value.Coins(12345):find("coin_", 1, true) == nil
        and ns.Value.Coins(12345):find("g", 1, true) ~= nil)
    ns.UI:Build()
    check("house: the version keeps its room", (ns.UI.VERSION_ROOM or 0) > 0)
    check("house: the tabs hang below", rawget(ns.UI.tabStrip, "glassInside") == nil)
    local frame = ns.TrackerUI:Build()
    check("house: Kills & Loot keeps its boxed tabs", not ns.TrackerUI.tabsPlain and frame ~= nil)
end

-- 2 to 6 in the glass look.
do
    local ns = Load(true)
    local Theme, Widgets, L = ns.Theme, ns.Widgets, ns.L
    check("glass is on for a new save", ns.GlassLook.On() == true and Theme.Glass() == true)
    local parent = CreateFrame("Frame", nil, UIParent)

    local label = Theme.CreateLabel(parent, "tiny", "heading")
    label:SetText("PER KILL")
    check("a heading in Title Case", label:GetText() == "Per Kill", label:GetText())
    local plain = Theme.CreateLabel(parent, "tiny", "text")
    plain:SetText("MOB")
    check("other words as given", plain:GetText() == "MOB")

    local chip = Widgets.CreateChip(parent, "ANY TYPE")
    check("a chip in Title Case", chip.label:GetText() == "Any Type", chip.label:GetText())
    chip.label:SetText("SORT: BUSIEST")
    check("a chip's later words too", chip.label:GetText() == "Sort: Busiest", chip.label:GetText())
    local painted
    local fill = chip.background
    local set = fill.SetColorTexture
    fill.SetColorTexture = function(self, r, g, b, a) painted = { r, g, b, a } return set(self, r, g, b, a) end
    ns.Motion:SetValue(chip, "selected", 1)
    chip:SetSelected(true)
    ns.Motion:SetValue(chip, "selected", 1)
    chip:SetSelected(false)
    chip:SetSelected(true)
    if ns.Motion.FinishAll then pcall(ns.Motion.FinishAll, ns.Motion) end
    local ar = Theme.Unpack("accent")
    check("a picked chip is a dark face, not a gold one", painted ~= nil and painted[1] < ar * 0.5,
        painted and painted[1])

    local money = ns.Value.Coins(12345)
    check("money shows the gold coin", money:find("coin_gold", 1, true) ~= nil, money)
    local bare = money:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    check("and no letters", not bare:find("%d[gsc]"), bare)
    check("plain money keeps letters for chat", ns.Value.Money(12345):find("1g", 1, true) ~= nil)

    ns.UI:Build()
    local UI = ns.UI
    check("the window's short name sits in its corner", rawget(UI.trim, "cornerName") == true
        and UI.trim.plate.label:GetText() == "Farmer")
    check("the tabs sit inside the glass", rawget(UI.tabStrip, "glassInside") == true)
    check("the footers get the whole width", UI.VERSION_ROOM == 0)
    local at = rawget(UI.versionLabel, "_point")
    check("the version sits in the foot", at and at[1] == "TOPRIGHT" and at[2] == UI.frame
        and at[3] == "BOTTOMRIGHT", at and at[1])
    check("the grip is bare dots", not UI.sizeGrip.background:IsShown())
    check("My Level in Title Case", ns.GrindingUI.mineButton == nil
        or ns.GrindingUI.mineButton.label:GetText() == L["My Level"])

    local TUI = ns.TrackerUI
    TUI:Build()
    check("Kills & Loot's tabs are words", TUI.tabsPlain == true)
    check("no glow under the open tab", not TUI.tabGlow:IsShown())
    pcall(TUI.DrawTabs, TUI, {})
    local edges = 0
    for _, tab in ipairs(TUI.tabs) do if tab.edge:IsShown() or tab.lit:IsShown() then edges = edges + 1 end end
    check("no lit face or edge on the open tab", edges == 0)
    check("the one gold line is short", (TUI.tabLineWidth or 999) < TUI:Width() / 2,
        TUI.tabLineWidth)
end

-- Every language has the new words.
do
    for _, locale in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
        local text = io.open(lfs_cwd .. "/Locale/" .. locale .. ".lua"):read("*a")
        local missing = {}
        for _, key in ipairs({ "My Level", "Outside Dungeons Only", "Vendor Prices Only", "Near My Level",
            "My Data Only", "Glass", "Gold Frame", "A New Look", "Try Glass", "Keep My Look" }) do
            if not text:find('L["' .. key .. '"]', 1, true) then missing[#missing + 1] = key end
        end
        check(locale .. " has the new words", #missing == 0, table.concat(missing, ", "))
    end
end

suite.done()

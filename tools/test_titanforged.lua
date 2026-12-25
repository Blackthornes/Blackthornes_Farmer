-- The Titanforged window frame (picked 2026-10-04), outside WoW.
--
-- What must hold:
--   1. A dressed window gets its rim, four corner gems turned to their
--      corners, the portrait with the emblem, and a close gem that
--      closes. No title plate across the top edge (the owner took it off
--      every window, 2026-12-02): the name is plain words inside the top
--      left corner, unseen beside the portrait or when the window asks,
--      and the frame asks for no plate art.
--   2. Its art comes from this addon's own Media\Frame folder.
--   3. The light round the portrait runs once as the window opens and goes
--      out; with Window effects off it never shows.
--   4. The glint runs along the top edge and comes round again while the
--      window shows, never with effects Subtle or Off, and stops when the
--      window hides.
--   5. Hanging tabs: the one showing is taller and reaches up over the rim.
--   6. A long name steps down a size rather than being cut.
--   7. Farmer's windows: the search window wears the whole frame with its
--      tabs hanging below; settings, export and the loot table their name
--      and close gem; the goal picker and Where to farm the rim and close
--      gem; the panels that stay up while playing keep their own look.
--   8. Every piece of art the frame asks for is in Media\Frame.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("titanforged")

local ns = {}

local Fake = dofile(lfs_cwd .. "/tools/fakeframe.lua")
local Region = Fake.Region
local _, PutBack = Fake.Install()

-- The Window effects setting, as Farmer's Motion reads it.
local effects
ns.TrackerFX = { Level = function() return effects or "full" end }

local function Load(path)
    local chunk = assert(loadfile(lfs_cwd .. path))
    chunk("Blackthornes_Farmer", ns)
end

Load("/UI/Theme.lua")
Load("/UI/Widgets.lua")
Load("/UI/Titanforged.lua")

local Theme, Widgets, Motion, Titanforged = ns.Theme, ns.Widgets, ns.Motion, ns.Titanforged

local function check(label, got, want)
    suite.check(label, got == want, tostring(got))
end

--------------------------------------------------------------------------------
-- Dressing a window
--------------------------------------------------------------------------------

local window = Region()
window:SetSize(660, 458)
local closed = false
local trim = Titanforged:Dress(window, {
    title = "Blackthornes Farmer", portrait = true,
    close = function() closed = true end,
})

check("the trim is kept on the window", window.titan, trim)
check("four corner gems", #trim.corners, 4)
check("from this addon's art", trim.corners[1].texture, [[Interface\AddOns\Blackthornes_Farmer\Media\Frame\Corner]])
check("the top left one unturned", trim.corners[1].coords[1] == 0 and trim.corners[1].coords[2] == 1, true)
check("the top right one turned to face it", trim.corners[2].coords[1] == 1 and trim.corners[2].coords[2] == 0, true)
check("the bottom right one upside down too", trim.corners[3].coords[3] == 1 and trim.corners[3].coords[4] == 0, true)
check("the name is kept for the folded bar", trim.plate.label.text, "Blackthornes Farmer")
check("but unseen, where the portrait sits", trim.plate.shown, false)
check("and it reaches no higher than the portrait", select(3, Titanforged.Reach(trim)), 20)
check("a portrait", trim.portrait ~= nil, true)
check("its light starts out", trim.portrait.sweep.alpha, 0)
check("drawn added, as light", trim.portrait.sweep.blend, "ADD")
check("the trim sits above the window's contents", trim.level, 21)

trim.closeButton.scripts.OnClick(trim.closeButton)
check("the close gem closes", closed, true)
trim.closeButton.scripts.OnEnter(trim.closeButton)
Motion:Step(1)
check("and glows red under the mouse", trim.closeButton.glow.alpha > 0.7, true)

local left, right, top, bottom = Titanforged.Reach(trim)
check("it reaches out past the top left for the portrait", left == 20 and top == 20, true)
check("and a little past the right for the gem", right > 3, true)

local plain = Titanforged:Dress(Region())
check("a side panel gets no plate", plain.plate, nil)
check("or portrait", plain.portrait, nil)
local pl, _, pt = Titanforged.Reach(plain)
check("so it reaches out only by its corners", pl == 3 and pt == 3, true)

--------------------------------------------------------------------------------
-- Opening
--------------------------------------------------------------------------------

Titanforged:Opened(window)
Motion:Step(0.1)
check("the light runs round the portrait", trim.portrait.sweep.alpha > 0, true)
check("turning as it goes", trim.portrait.sweep.rotation < 0, true)
Motion:Step(2)
check("and goes out when it has been round", trim.portrait.sweep.alpha, 0)

effects = "off"
Titanforged:Opened(window)
check("with effects off it never shows", trim.portrait.sweep.alpha, 0)
check("and nothing is left running", Motion:Running(trim.portrait.sweep), false)
effects = nil

--------------------------------------------------------------------------------
-- The glint
--------------------------------------------------------------------------------

window.shown = true
Titanforged:StartGlint(window, 0)
Motion:Step(0.8)
check("it runs along the top edge", trim.glint.alpha > 0.5, true)
local _, _, _, x = trim.glint:GetPoint(1)
check("about halfway along at halfway", x > 250 and x < 420, true)
Motion:Step(1)
check("then it is gone", trim.glint.alpha, 0)
check("and another is on its way", Motion:Running(trim.glint, "glint"), true)

Titanforged:StopGlint(window)
check("hidden, the window stops it", Motion:Running(trim.glint, "glint"), false)

effects = "subtle"
Titanforged:StartGlint(window, 0)
check("with effects subtle there is none", Motion:Running(trim.glint, "glint"), false)
effects = nil

Titanforged:StartGlint(window, 0)
window.shown = false
Motion:Step(2)
check("one finishing on a hidden window sends no other", Motion:Running(trim.glint, "glint"), false)

--------------------------------------------------------------------------------
-- Hanging tabs
--------------------------------------------------------------------------------

local strip = Widgets.CreateTabStrip(Region(), {
    { key = "a", text = "SEARCH", width = 90 },
    { key = "b", text = "RANKINGS", width = 90 },
}, nil, { hanging = true })
strip:Select("a")
check("the tab showing is taller", strip.tabs[1].height > strip.tabs[2].height, true)
local _, _, _, _, raised = strip.tabs[1]:GetPoint(1)
check("reaching up over the rim", raised > 0, true)
local _, _, _, _, level = strip.tabs[2]:GetPoint(1)
check("the others hang from the edge", level, 0)
check("its name lit gold", strip.tabs[1].label.textColor[1] == Theme.colors.accentHi[1], true)
strip:Select("b")
check("picking another swaps them", strip.tabs[2].height > strip.tabs[1].height, true)

--------------------------------------------------------------------------------
-- A long name
--------------------------------------------------------------------------------

local narrow = Region()
narrow:SetSize(180, 200)
local long = "Defias Pathstalker of the Deadmines"
local fonts = {}
local plate = Titanforged:Dress(narrow, { title = long, close = function() end }).plate
check("a name shows", plate.shown, true)
check("inside the top left corner", plate.points[1][1] == "TOPLEFT" and plate.points[1][3] == "TOPLEFT"
    and plate.points[1][4] > 0 and plate.points[1][5] < 0, true)
check("so the window reaches up only by its corners", select(3, Titanforged.Reach(narrow.titan)), 3)
local SetFont = plate.label.SetFont
plate.label.SetFont = function(self, font, size) fonts[#fonts + 1] = size end
plate:SetTitle(long)
check("a name too long to clear the close gem steps down a size", fonts[#fonts], Theme.sizes.small)
check("and all of it is still there", plate.label.text, long)
plate:SetTitle("Export")
check("a short one keeps its size", fonts[#fonts], Theme.sizes.normal)
plate.label.SetFont = SetFont
local hidden = Titanforged:Dress(Region(), { title = "Zone Board", unnamed = true }).plate
check("a window whose contents fill the top keeps its name unseen", hidden.shown, false)
check("for the folded bar", hidden.label.text, "Zone Board")

Motion:FinishAll()

PutBack()

--------------------------------------------------------------------------------
-- Farmer's windows
--------------------------------------------------------------------------------

local farmer = env.Load({ ui = true })
local UI = farmer.UI

--- A field set on a stub frame, or nil: the shared stub answers any other
--- with a function.
local function Raw(object, key)
    local value = type(object) == "table" and rawget(object, key) or nil
    if type(value) == "function" then return nil end
    return value
end

UI:Build()
local main = Raw(UI.frame, "titan")
check("the search window wears the frame", main ~= nil, true)
check("with the pick in its portrait", Raw(main, "portrait") ~= nil, true)
check("its name on the plate", Raw(Raw(main, "plate"), "label") and main.plate.label:GetText(),
    "Blackthornes Farmer")
UI:Show()
main.closeButton:GetScript("OnClick")(main.closeButton)
check("and the close gem closes it", UI.frame:IsShown(), false)

local hang = Raw(UI.tabStrip, "_point")
check("its tabs hang from its bottom edge", hang and hang[2] == UI.frame and hang[3] == "BOTTOMLEFT", true)
check("one for each tab, Settings last", #UI.tabStrip.tabs, 6)

local function Plated(trim, title)
    return Raw(trim, "plate") ~= nil and trim.plate.label:GetText() == title
        and Raw(trim, "closeButton") ~= nil and Raw(trim, "portrait") == nil
end


UI:ShowExport("a line", "Export -- test")
check("export names what it hands over",
    Plated(Raw(UI.exportFrame, "titan"), "Export -- test"), true)
UI:HideExport()

farmer.LootTableUI:Build()
local loot = Raw(farmer.LootTableUI.frame, "titan")
check("the loot table has its name and a close gem", Raw(loot, "plate") ~= nil
    and Raw(loot, "closeButton") ~= nil, true)
check("and closes from it", farmer.LootTableUI.closeButton, loot.closeButton)

local GUI = farmer.GoalsUI
GUI:BuildPicker()
local picker = Raw(GUI.picker, "titan")
check("the goal picker has the rim and the close gem", picker ~= nil
    and Raw(picker, "closeButton") ~= nil and Raw(picker, "plate") == nil, true)
GUI:BuildSpots()
local spots = Raw(GUI.spots, "titan")
check("so has Where to farm", spots ~= nil and Raw(spots, "closeButton") ~= nil
    and Raw(spots, "plate") == nil, true)

GUI:Build()
check("the goals panel, up while you play, keeps its own look", Raw(GUI.frame, "titan"), nil)
farmer.TrackerUI:Build()
check("so does the kills panel", Raw(farmer.TrackerUI.frame, "titan"), nil)

--------------------------------------------------------------------------------
-- The art
--------------------------------------------------------------------------------

local source = assert(io.open(lfs_cwd .. "/UI/Titanforged.lua")):read("*a")
check("the frame never asks for the title plate's art", source:find("TitlePlate", 1, true), nil)
local asked = 0
for name in source:gmatch('Art%([%w%.]+, "(%w+)"') do
    asked = asked + 1
    local handle = io.open(lfs_cwd .. "/Media/Frame/" .. name .. ".tga", "rb")
    check("Media/Frame/" .. name .. ".tga is there", handle ~= nil, true)
    if handle then handle:close() end
end
check("the frame asks for its art", asked >= 6, true)

suite.done()

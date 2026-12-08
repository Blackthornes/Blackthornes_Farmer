-- Borderless Zone Board and Grind to 60 mini panel (the owner said build it,
-- 2026-12-08, from the mockup farmer-borderless-panels).
--
-- What must hold:
--   1. With no style saved (nil) or Like Quest List ("quest"), both panels
--      are bare: no box, no glass, no row lines, the words over the world;
--      the Zone Board's tabs are plain words (the picked one yellow), the
--      mini panel's title is yellow, a thin yellow line sits under each.
--   2. Their controls wait for the mouse and come back under it (a size
--      grip past the edge counts as the panel), then go on leave.
--   3. The row under the mouse gets glass; the others none. Rings get a
--      dark track; the mini panel's lead loses its glass and gold edge and
--      its "Kill Now:" turns yellow; its bar keeps a dark track.
--   4. A saved "boxed" brings every piece back as it was.
--   5. Kills & Loot and Goals keep nil as boxed. Nothing writes the setting.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("borderlesspanels")
local check = suite.check

local ns = env.Load({ ui = true })
-- Show More open: these checks are of the mini panel's rows
-- (only the lead shows until then, tools/test_levelupminimore.lua).
ns.db.levelUpMiniOpen = true
local Style, See, Theme = ns.PanelStyle, ns.SeeThrough, ns.Theme
local Board, Mini, LevelUp = ns.ZoneBoardUI, ns.LevelUpMini, ns.LevelUp

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end
local function Yellow(c)
    local y = Style.YELLOW
    return c ~= nil and Near(c[1], y[1]) and Near(c[2], y[2]) and Near(c[3], y[3])
end
local function Is(c, key)
    local want = Theme.colors[key]
    return c ~= nil and Near(c[1], want[1]) and Near(c[2], want[2]) and Near(c[3], want[3])
end

-- Which frames were given the words-over-the-world look last.
local worded = {}
local words = Theme.WordsOverWorld
Theme.WordsOverWorld = function(frame, on)
    worded[frame] = on and true or false
    return words(frame, on)
end

check("nothing saved", ns.db.panelStyle == nil)

ns.ZoneBoard:SetOn(true)
Board:Build()
Board:Show()
_G.UnitLevel = function() return 20 end
LevelUp:SetMini(true)
Mini:Refresh()

local zb, mp = Style.panels.zoneboard, Style.panels.levelup
check("both panels are handed to Panel Style", zb ~= nil and mp ~= nil)
check("nil means bare for the two", Style:IsBare("zoneboard") and Style:IsBare("levelup"))
check("nil still means boxed for Kills & Loot and Goals", not Style:IsBare("tracker") and not Style:IsBare("goals")
    and not Style:Covers("goals"))

-- The box shows, as on screen; then the style is put in step again.
for _, panel in ipairs({ zb, mp }) do
    for _, texture in ipairs(panel.chrome) do texture._shown = true end
end
Style:Apply("zoneboard")
Style:Apply("levelup")

local function AllHidden(panel)
    for _, texture in ipairs(panel.chrome) do
        if texture:IsShown() then return false end
    end
    return #panel.chrome > 0
end
local function AllShown(panel)
    for _, texture in ipairs(panel.chrome) do
        if not texture:IsShown() then return false end
    end
    return true
end
local function GlassAt(id, want, skipKept)
    for _, part in ipairs(See.states[id].parts) do
        if not (skipKept and part.keepBare) and not Near(part.texture:GetAlpha(), want) then return false end
    end
    return true
end

-- 1. Bare -----------------------------------------------------------------------
check("Zone Board: the box goes", AllHidden(zb))
check("mini panel: the box goes", AllHidden(mp))
check("Zone Board: no glass, no row lines", See.states.zoneboard.bare and GlassAt("zoneboard", 0, true))
check("mini panel: no glass, no row lines", See.states.levelup.bare and GlassAt("levelup", 0, true))
check("the words take the look over the world", worded[Board.frame] == true and worded[Mini.frame] == true)
check("a thin yellow line under each", zb.line:IsShown() and mp.line:IsShown())
check("the mini panel's title is yellow", Yellow(Mini.title._color))

local picked, other
for _, button in ipairs(Board.tabs.tabs) do
    if button.key == Board.tabs.selected then picked = button else other = button end
end
check("tabs: no boxes", not picked.background:IsShown() and not other.background:IsShown()
    and not Board.tabs.line:IsShown())
check("tabs: the picked one yellow, the other parchment", Yellow(picked.label._color)
    and Is(other.label._color, "mutedSeeThrough"))
-- A redraw (Select puts the boxes back) keeps them plain.
ns.ZoneBoard:SetTab(picked.key == "finish" and "best" or "finish")
Board:Draw()
check("tabs stay plain after a tab change", not Board.tabs.line:IsShown()
    and Yellow(other.label._color) and Is(picked.label._color, "mutedSeeThrough"))
ns.ZoneBoard:SetTab(picked.key)
Board:Draw()

check("rings get a dark track", Board.ring.track:IsShown() and Board.rows[1].ring.track:IsShown())
check("Show More is yellow", Yellow(Board.strip.label._color))

local lead = Mini.lead
check("the lead loses its gold edge", not lead.edge:IsShown())
check("its glass goes", Near(lead.stripe:GetAlpha(), 0))
check("\"Kill Now:\" turns yellow", Yellow(lead.tag._color))
local track
lead.bar.back.SetColorTexture = function(_, r, g, b, a) track = { r, g, b, a } end
Mini:PaintLead()
check("the bar keeps a dark track", track and track[1] == 0 and track[2] == 0 and track[3] == 0
    and Near(track[4], Mini.TRACK_ALPHA))

-- 2. Controls under the mouse ---------------------------------------------------------
local function AllAlpha(list, want)
    for _, button in ipairs(list) do
        if not Near(button:GetAlpha(), want) then return false end
    end
    return #list > 0
end
local function Tick(panel) panel.watch:GetScript("OnUpdate")(panel.watch, 1) end

local boardButtons, miniButtons = zb.buttons(), mp.buttons()
check("Zone Board: gems, buttons, eyes, Show More and grip wait", AllAlpha(boardButtons, 0))
check("mini panel: menu, switch, buttons, eyes and grips wait", AllAlpha(miniButtons, 0))
local function Has(list, piece)
    for _, each in ipairs(list) do if each == piece then return true end end
    return false
end
check("the Zone Board's list holds its close gem and Show More",
    Has(boardButtons, rawget(Board.trim, "closeButton")) and Has(boardButtons, Board.strip))
check("the mini panel's list holds its Grind Style menu and grips",
    Has(miniButtons, Mini.style) and Has(miniButtons, Mini.sizeGrip) and Has(miniButtons, Mini.grip))

Board.frame.IsMouseOver = function() return true end
Tick(zb)
check("Zone Board: under the mouse they come back", AllAlpha(boardButtons, 1))
Board.frame.IsMouseOver = function() return false end
Tick(zb)
check("and go on leave", AllAlpha(boardButtons, 0))

-- The size grip sits past the panel's edge: the mouse on it keeps them.
Mini.frame.IsMouseOver = function() return false end
Mini.sizeGrip.IsMouseOver = function() return true end
Tick(mp)
check("mini panel: the grip past the edge counts as the panel", AllAlpha(miniButtons, 1))
Mini.sizeGrip.IsMouseOver = function() return false end
Tick(mp)
check("and they go once the mouse leaves", AllAlpha(miniButtons, 0))
check("a button keeps its face for the mouse", Near(Board.go.background:GetAlpha(), 1)
    and Near(Mini.first.background:GetAlpha(), 1))

-- 3. The row under the mouse ------------------------------------------------------------
local row = Board.rows[1]
row:GetScript("OnEnter")(row)
check("Zone Board: the row under the mouse gets glass and an edge", Near(row.stripe:GetAlpha(), 1)
    and row.edge:IsShown())
row:GetScript("OnLeave")(row)
check("and loses it after", Near(row.stripe:GetAlpha(), 0) and not row.edge:IsShown())
local mrow = Mini.rows[1]
mrow:GetScript("OnEnter")(mrow)
check("mini panel: the row under the mouse gets glass", Near(mrow.stripe:GetAlpha(), 1) and mrow.edge:IsShown())
mrow:GetScript("OnLeave")(mrow)
check("and loses it after", Near(mrow.stripe:GetAlpha(), 0) and not mrow.edge:IsShown())

-- "quest" reads as bare too.
check("Like Quest List keeps them bare", Style:Set("quest") and Style:IsBare("zoneboard")
    and Style:IsBare("levelup") and AllHidden(zb) and AllHidden(mp))

-- 4. Boxed ----------------------------------------------------------------------------
check("Boxed is saved when picked", Style:Set("boxed") and ns.db.panelStyle == "boxed")
check("Zone Board: the box comes back", AllShown(zb))
check("mini panel: the box comes back", AllShown(mp))
check("the glass comes back", not See.states.zoneboard.bare and GlassAt("zoneboard", 1)
    and not See.states.levelup.bare and GlassAt("levelup", 1))
check("the words get their own look back", worded[Board.frame] == false and worded[Mini.frame] == false)
check("no line, controls always shown", not zb.line:IsShown() and not mp.line:IsShown()
    and AllAlpha(boardButtons, 1) and AllAlpha(miniButtons, 1)
    and zb.watch:GetScript("OnUpdate") == nil and mp.watch:GetScript("OnUpdate") == nil)
check("the title is gold again", Is(Mini.title._color, "accent"))
check("tabs: boxes and the gold line back", picked.background:IsShown() and other.background:IsShown()
    and Board.tabs.line:IsShown() and not Board.tabsBare)
check("rings lose the track", not Board.ring.track:IsShown() and not Board.rows[1].ring.track:IsShown())
check("Show More is the house gold", Is(Board.strip.label._color, "heading"))
Mini:Draw()
check("the lead keeps its gold edge and gold \"Kill Now:\"", lead.edge:IsShown() and Is(lead.tag._color, "accent"))

-- 5. Nothing else ------------------------------------------------------------------------
Style:Set("quest")
Style:Set("boxed")
ns.db.panelStyle = nil
Style:Apply("zoneboard")
Style:Apply("levelup")
check("back to nothing saved: bare again", AllHidden(zb) and AllHidden(mp) and ns.db.panelStyle == nil)

suite.done()

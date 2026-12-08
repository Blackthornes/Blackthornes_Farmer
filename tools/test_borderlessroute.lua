-- The borderless route window (the owner asked for it, 2026-12-08, to match
-- the Zone Board and the Grind to 60 mini panel).
--
-- What must hold:
--   1. With no style saved (nil) or Borderless ("quest"), the route window
--      is bare: no box, no row glass, lines or gold edge, the words over
--      the world, and no yellow line (it has no heading).
--   2. Its gems, Leveling Mode, Skip Stop and Stop wait for the mouse and
--      come back under it (the size grip past the edge counts), then go.
--   3. It has a lock gem; locked, it won't drag.
--   4. A saved "boxed" brings every piece back. Nothing writes the setting.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("borderlessroute")
local check = suite.check

local ns = env.Load({ ui = true })
local Style, See, Theme, Lock = ns.PanelStyle, ns.SeeThrough, ns.Theme, ns.PanelLock
local RouteWindow, GatherRoute = ns.RouteWindow, ns.GatherRoute

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end

local worded = {}
local words = Theme.WordsOverWorld
Theme.WordsOverWorld = function(frame, on)
    worded[frame] = on and true or false
    return words(frame, on)
end

check("nothing saved", ns.db.panelStyle == nil)

local realRunning = GatherRoute.Running
GatherRoute.Running = function() return true end
GatherRoute.page = "herb"
RouteWindow:SetOn(true)
RouteWindow:Refresh()
local frame = RouteWindow.frame
check("the window shows", frame ~= nil and frame:IsShown())

local panel = Style.panels.route
check("handed to Panel Style", panel ~= nil)
check("nil means bare", Style:IsBare("route") and Style:Covers("route"))
check("nil still means boxed for Kills & Loot and Goals", not Style:IsBare("tracker") and not Style:IsBare("goals"))

for _, texture in ipairs(panel.chrome) do texture._shown = true end
Style:Apply("route")

local function AllHidden()
    for _, texture in ipairs(panel.chrome) do
        if texture:IsShown() then return false end
    end
    return #panel.chrome > 0
end
local function AllShown()
    for _, texture in ipairs(panel.chrome) do
        if not texture:IsShown() then return false end
    end
    return true
end
local function GlassAt(want)
    for _, part in ipairs(See.states.route.parts) do
        if not part.keepBare and not Near(part.texture:GetAlpha(), want) then return false end
    end
    return #See.states.route.parts > 0
end

-- 1. Bare -----------------------------------------------------------------------
check("the box goes", AllHidden())
check("no row glass, lines or gold edge", See.states.route.bare and GlassAt(0))
check("the words take the look over the world", worded[frame] == true)
check("no yellow line with no heading", not panel.line:IsShown())

-- 2. Controls under the mouse --------------------------------------------------------
local function AllAlpha(list, want)
    for _, button in ipairs(list) do
        if not Near(button:GetAlpha(), want) then return false end
    end
    return #list > 0
end
local function Has(list, piece)
    for _, each in ipairs(list) do if each == piece then return true end end
    return false
end
local function Tick() panel.watch:GetScript("OnUpdate")(panel.watch, 1) end

local buttons = panel.buttons()
check("the list holds the gems, Leveling Mode, Skip Stop and Stop",
    Has(buttons, RouteWindow.leveling) and Has(buttons, RouteWindow.skip) and Has(buttons, RouteWindow.stop)
    and Has(buttons, RouteWindow.lockGem) and Has(buttons, frame.sizeGrip)
    and (not RouteWindow.trim or Has(buttons, rawget(RouteWindow.trim, "closeButton"))))
check("they wait for the mouse", AllAlpha(buttons, 0))
frame.IsMouseOver = function() return true end
Tick()
check("under the mouse they come back", AllAlpha(buttons, 1))
frame.IsMouseOver = function() return false end
Tick()
check("and go on leave", AllAlpha(buttons, 0))
frame.sizeGrip.IsMouseOver = function() return true end
Tick()
check("the grip past the edge counts as the window", AllAlpha(buttons, 1))
frame.sizeGrip.IsMouseOver = function() return false end
Tick()

-- A redraw keeps the rows bare.
RouteWindow.key = nil
RouteWindow:Update()
check("a redraw keeps the rows bare", GlassAt(0))

-- 3. The lock -----------------------------------------------------------------------
check("Lock Panels holds the route window", Has(Lock.IDS, "routewindow"))
local moved = false
frame.StartMoving = function() moved = true end
Lock:Set("routewindow", true)
frame:GetScript("OnDragStart")(frame)
check("locked, it won't drag", not moved)
Lock:Set("routewindow", false)
frame:GetScript("OnDragStart")(frame)
check("free, it drags", moved)
check("freeing saves nothing", ns.db.lockedPanels == nil)

-- "quest" reads as bare too.
check("Borderless keeps it bare", Style:Set("quest") and Style:IsBare("route") and AllHidden())

-- 4. Boxed ----------------------------------------------------------------------------
check("Boxed is saved when picked", Style:Set("boxed") and ns.db.panelStyle == "boxed")
check("the box comes back", AllShown())
check("the glass comes back", not See.states.route.bare and GlassAt(1))
check("the words get their own look back", worded[frame] == false)
check("controls always shown", AllAlpha(buttons, 1) and panel.watch:GetScript("OnUpdate") == nil)

ns.db.panelStyle = nil
Style:Apply("route")
check("back to nothing saved: bare again", AllHidden() and ns.db.panelStyle == nil)

RouteWindow:SetOn(false)
GatherRoute.Running = realRunning
GatherRoute.page = nil
suite.done()

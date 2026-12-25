-- The run graph on Kills & Loot (UI/RunGraph.lua) and the Run Recap that
-- stays (UI/Recap.lua), the owner said build them 2026-11-26.
--
-- What matters: the graph is on unless unticked, shows only once the panel
-- knows its gold an hour, and hides in Slim Bar, Borderless and when
-- unticked; it takes a point at most once a minute, from the panel's own
-- numbers, and starts again after a Clear; your usual here is the play in
-- this zone before this session; the lines move only when a point is
-- added. The Run Recap stays until closed unless unticked, and then fades
-- as before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("rungraph")

local ns = env.Load({ ui = true })
local Graph = ns.RunGraph
local TUI = ns.TrackerUI

ns.Harvest:OnEnable()
ns.Tracker:OnEnable()
TUI:OnEnable()

local seconds, copper = nil, 0
local keptRead = Graph.Read
Graph.Read = function()
    if not seconds then return nil end
    return seconds, copper
end
local zone = "Duskwood"
_G.GetRealZoneText = function() return zone end
local perHour
TUI.PerHour = function() return perHour end

suite.check("on unless unticked", Graph.On() and ns.db.runGraph == nil)

TUI:Refresh()
suite.check("no gold an hour yet, no graph", not Graph:Shows(TUI) and TUI:Top() == TUI.TOP)
suite.check("before a clock, no points", Graph.points == nil)

--------------------------------------------------------------------------------
-- Points
--------------------------------------------------------------------------------

seconds, copper = 10, 100
TUI:Refresh()
suite.check("the first redraw starts the run", Graph.points and #Graph.points == 1 and Graph.points[1].s == 0)
seconds, copper = 40, 200
TUI:Refresh()
suite.check("under a minute in, no new point", #Graph.points == 1, #Graph.points)
for minute = 1, 12 do
    seconds, copper = minute * 60 + 5, minute * 1000
    TUI:Refresh()
end
suite.check("then one a minute", #Graph.points == 13, #Graph.points)
local series = Graph:Series()
suite.check("the line has a rate for each point", series and #series == 12)
-- 1000 copper a minute is 60000 an hour.
local last = series[#series].rate
suite.check("each read over the last ten minutes", math.abs(last - 60000) < 2000, last)

local version = Graph.version
TUI:Refresh()
suite.check("a redraw with nothing new leaves the line", Graph.version == version)

--------------------------------------------------------------------------------
-- The strip on the panel
--------------------------------------------------------------------------------

perHour = 60000
TUI:Refresh()
suite.check("with gold an hour, the graph shows", Graph:Shows(TUI) and Graph.strip:IsShown())
suite.check("the column moves down for it", TUI:Top() == TUI.TOP + Graph.HEIGHT)
suite.check("gold an hour is the big number",
    ns.Util.StripColor(Graph.strip.big:GetText()) == "6g an hour", Graph.strip.big:GetText())
suite.check("the length of the run under it", Graph.strip.length:GetText() == "12 min",
    Graph.strip.length:GetText())
suite.check("no usual here yet, no line for it", Graph.strip.usual:GetText() == ""
    and Graph.strip.versus:GetText() == "")

local drawn = Graph.drawn
TUI:Refresh()
suite.check("the lines are not drawn again for nothing", Graph.drawn == drawn)

-- Folded, Slim Bar and Borderless hide it.
ns.SlimBar:Set(2)
suite.check("hidden in Slim Bar", not Graph:Shows(TUI) and not Graph.strip:IsShown())
TUI.frame.IsMouseOver = function() return true end
ns.SlimBar:Look(ns.SlimBar.LOOK)
suite.check("even with the list open", not Graph.strip:IsShown() and TUI:Top() == TUI.TOP)
TUI.frame.IsMouseOver = function() return false end
ns.SlimBar:Set(1)
suite.check("back with Full Panel", Graph.strip:IsShown())
ns.PanelStyle:Set("quest")
suite.check("hidden in Borderless", not Graph.strip:IsShown())
ns.PanelStyle:Set("boxed")
Graph:SetOn(false)
suite.check("unticked, it goes", ns.db.runGraph == false and not Graph.strip:IsShown()
    and TUI:Top() == TUI.TOP)
Graph:SetOn(true)
suite.check("ticked, it comes back", ns.db.runGraph == nil and Graph.strip:IsShown())

--------------------------------------------------------------------------------
-- Your usual here
--------------------------------------------------------------------------------

local pace = ns.db.zonePace and ns.db.zonePace.Duskwood
suite.check("each minute adds to the zone's pace", pace and pace.s >= 700 and pace.c >= 11000,
    pace and (pace.s .. " " .. pace.c))
suite.check("this session alone is no usual", Graph.UsualIn("Duskwood") == nil)

-- An hour played here before, at 3g an hour.
pace.s = pace.s + 3600
pace.c = pace.c + 30000
Graph.drawn = nil
TUI:Refresh()
suite.check("with play here before, the usual shows", Graph.strip.usual:GetText() == "- - your usual here")
suite.check("and how far over it you are", Graph.strip.versus:GetText() == "100% over your usual here",
    Graph.strip.versus:GetText())
local over, color = Graph.VersusText(15000, 30000)
suite.check("and under", over == "50% under your usual here" and color == "muted")
zone = "Elwynn Forest"
suite.check("another zone has its own", Graph.UsualIn(zone) == nil)
zone = "Duskwood"

-- The session timer stops: the graph goes back to the panel's own clock,
-- whose time and gold the timer's run already added.
do
    local realRead, realTimer, realNow = Graph.Read, ns.SessionTimer, _G.GetTime
    local realStarted, realSession = TUI.startedAt, ns.Value.Session
    zone = "Duskwood"
    ns.db.zonePace = {}
    Graph.session = {}
    Graph:Forget()
    Graph.Read = keptRead
    local now, gold, timing, began = 1000, 0, false, 0
    _G.GetTime = function() return now end
    TUI.startedAt = 1000
    ns.Value.Session = function() return gold end
    ns.SessionTimer = { On = function() return timing end, state = "running",
        Seconds = function() return now - began end, Gained = function() return gold - 500 end }
    local function Play(seconds)
        for _ = 1, seconds / 10 do
            now, gold = now + 10, gold + 100 / 6
            Graph:Note()
        end
    end
    gold = 0
    Play(300)
    gold, timing, began = 500, true, now
    Play(360)
    timing = false
    Play(20)
    local saved = ns.db.zonePace.Duskwood
    suite.check("time already counted is not counted again", saved.s <= 680, saved.s)
    suite.check("nor is the gold", saved.c <= 1140, saved.c)
    Play(300)
    suite.check("and play after it still counts", ns.db.zonePace.Duskwood.s >= 900, ns.db.zonePace.Duskwood.s)
    -- A /reload with the panel kept: the clock goes on where it stopped, and
    -- that play was counted before it.
    Graph:Forget()
    local before = ns.db.zonePace.Duskwood.s
    Graph:Note()
    suite.check("play from before a /reload is not counted again",
        ns.db.zonePace.Duskwood.s == before, ns.db.zonePace.Duskwood.s - before)
    Graph.Read, ns.SessionTimer, _G.GetTime = realRead, realTimer, realNow
    TUI.startedAt, ns.Value.Session = realStarted, realSession
    ns.db.zonePace, Graph.session = nil, {}
    Graph:Forget()
end

--------------------------------------------------------------------------------
-- Drop dots take the item's colour: a blue drop is a blue dot
--------------------------------------------------------------------------------

do
    local Slim = ns.SlimBar
    local FX = ns.TrackerFX
    local bag = {}
    local qualities = { ["Green Thing"] = 2, ["Blue Thing"] = 3, ["Purple Thing"] = 4, ["Orange Thing"] = 5 }
    Slim.Counts = function()
        local copy = {}
        for name, count in pairs(bag) do copy[name] = count end
        return copy
    end
    FX.QualityOf = function(name) return qualities[name] end
    Graph:Forget()
    local minute = 0
    local function Loot(name)
        if name then bag[name] = (bag[name] or 0) + 1 end
        minute = minute + 1
        seconds, copper = minute * 60, minute * 1000
        TUI:Refresh()
    end
    Loot(nil)
    Loot("Blue Thing")
    Loot("Green Thing")
    Loot("Purple Thing")
    Loot("Orange Thing")
    local dots = Graph.dots or {}
    suite.check("each dot keeps its drop's quality", #dots == 4 and dots[1].q == 3 and dots[2].q == 2
        and dots[3].q == 4 and dots[4].q == 5, #dots)

    local r, g, b = Graph.DotColor(3)
    suite.check("a blue drop is a blue dot", r == 0 and math.abs(g - 0.44) < 0.01 and math.abs(b - 0.87) < 0.01)
    r, g, b = Graph.DotColor(4)
    suite.check("an epic is purple", math.abs(r - 0.64) < 0.01 and math.abs(b - 0.93) < 0.01)
    r, g, b = Graph.DotColor(nil)
    suite.check("an unknown quality stays green", math.abs(r - 0.12) < 0.01 and g == 1 and b == 0)
    -- A dot from before this change was a bare time.

    local painted = {}
    for index, dot in ipairs(Graph.strip.dots) do
        dot.SetColorTexture = function(_, cr, cg, cb) painted[index] = { cr, cg, cb } end
    end
    Graph.drawn = nil
    TUI:Refresh()
    suite.check("the drawn dots wear those colours", painted[1] and painted[1][1] == 0
        and painted[2] and painted[2][2] == 1 and painted[4] and painted[4][1] == 1
        and math.abs(painted[4][2] - 0.5) < 0.01)

end

--------------------------------------------------------------------------------
-- A Clear starts again
--------------------------------------------------------------------------------

seconds, copper = 20, 0
TUI:Refresh()
suite.check("a Clear starts a new run", #Graph.points == 1)
seconds = nil
TUI:Refresh()
suite.check("no clock, no run", Graph.points == nil)

--------------------------------------------------------------------------------
-- The Run Recap
--------------------------------------------------------------------------------

local Recap = ns.RecapUI
local summary = { kills = 102, copper = 142000, seconds = 2520, rate = 201700, zone = "Duskwood",
    items = { { name = "Wizard's Belt", count = 1, worth = 18500 },
              { name = "Silk Cloth", count = 46, worth = 55200 } },
    rest = 68300 }
suite.check("the Run Recap stays unless unticked", Recap.Stays() and ns.db.recapStays == nil)
Recap:Show(summary, "Your Run:")
suite.check("the title says how long and where",
    ns.Util.StripColor(Recap.frame.title:GetText()) == "Your Run: 42m in Duskwood", Recap.frame.title:GetText())
suite.check("what you made leads", ns.Util.StripColor(Recap.made:GetText()) == ns.Util.StripColor(ns.Value.Coins(142000)))
suite.check("then an hour and kills on one line",
    ns.Util.StripColor(Recap.stats:GetText()):find("^An Hour: .+Kills: 102$") ~= nil, Recap.stats:GetText())
suite.check("the drops, with how many",
    ns.Util.StripColor(Recap.lines[2].left:GetText()) == "Silk Cloth x46", Recap.lines[2].left:GetText())
suite.check("then the coin and everything else", Recap.lines[3].left:GetText() == "Coin and everything else")
suite.check("no countdown", Recap.holding == nil and not Recap.timer:IsShown())
Recap:Tick(120)
suite.check("it stays", Recap:IsShown())
Recap.closeButton:Click()
suite.check("Close puts it away", not Recap:IsShown())

Recap:SetStays(false)
Recap:Show(summary, "Your Run:")
suite.check("unticked, it counts down", Recap.holding == Recap.HOLD and ns.db.recapStays == false)
Recap:SetStays(true)
suite.check("ticked while it shows, it stays", Recap.holding == nil)
Recap:Hide()

-- A run saved before the drops were kept shows its best drop.
local rows = Recap.Rows({ kills = 30, copper = 100, best = "Silk Cloth" })
suite.check("an old run shows its best drop", #rows == 1 and rows[1][1] == "Best drop")

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

local keys = {}
for _, key in ipairs(ns.SettingsUI.SETTING_KEYS) do keys[key] = true end
suite.check("Set Default puts both back", keys.runGraph and keys.recapStays)
suite.check("both have their row", env.SettingsControl(ns, "farmer", "tally", "Gold Graph:") ~= nil
    and env.SettingsControl(ns, "farmer", "tally", "Run Recap:") ~= nil)

suite.done()

-- Work that waits until it is needed (2026-12-24): the main window and its
-- tabs, a search, the names as you type, the Stats tab and the Level Up
-- page. Each saving here must also let go of what it kept when the answer
-- can change.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("windowspeed")
local check = suite.check

local ns = env.Load({ ui = true })
local UI, Search, Stats, DB, Value = ns.UI, ns.Search, ns.Stats, ns.DB, ns.Value

-- Count the calls of owner[name] while fn runs.
local function Count(owner, name, fn)
    local real, calls = owner[name], 0
    owner[name] = function(...) calls = calls + 1 return real(...) end
    local ok, err = pcall(fn)
    owner[name] = real
    if not ok then error(err, 0) end
    return calls
end

--------------------------------------------------------------------------------
-- The window and its tabs
--------------------------------------------------------------------------------

UI:OnEnable()
check("login makes no window", UI.frame == nil)

-- Kept folded through a /reload: its round button comes back though the
-- window is not made yet.
local Fold = ns.FoldWindow
local key = Fold.Key("Main")
ns.db.foldedWindows = { [key] = true }
ns.db.windowSpots = ns.db.windowSpots or {}
ns.db.windowSpots["fold:" .. key] = { x = 300, y = 300 }
Fold.Restore()
check("a window kept folded comes back as its button",
    UI.frame == nil and Fold.rounds[key] ~= nil and Fold.rounds[key].ghost == true)

UI:Show()
check("showing it makes it, opened full", UI.frame ~= nil and UI.frame:IsShown() and not Fold:IsFolded(UI.frame))
local TABS = { rankings = "rankingsView", grind = "grindView", stats = "statsView" }
for tab, view in pairs(TABS) do check(tab .. " waits for its first pick", UI[view] == nil) end
for tab, view in pairs(TABS) do
    UI:ShowTab(tab)
    local made = UI[view]
    check(tab .. " is made when picked", made ~= nil and made:IsShown())
    UI:ShowTab("search")
    check(tab .. " goes when another is picked", not made:IsShown())
    UI:ShowTab(tab)
    check(tab .. " is made only once", UI[view] == made and made:IsShown())
end
UI:ShowTab("search")

--------------------------------------------------------------------------------
-- One pass a draw, always ended
--------------------------------------------------------------------------------

UI:Search("linen", true)
check("a draw ends its pass", Value.pass == nil)
local real = UI.RenderNow
local inside
UI.RenderNow = function() inside = Value.pass ~= nil error("broken row", 0) end
local ok, err = pcall(UI.Render, UI)
UI.RenderNow = real
check("a draw is one pass", inside == true)
check("a draw that fails says so and still ends its pass",
    not ok and tostring(err):find("broken row", 1, true) and Value.pass == nil)

--------------------------------------------------------------------------------
-- Searches
--------------------------------------------------------------------------------

local function Dump(query)
    local out = {}
    for _, result in ipairs(Search:Run(query)) do
        local line = { result.item.name, tostring(result.score) }
        for _, source in ipairs(result.sources or result.item.sources or {}) do
            line[#line + 1] = tostring(source.name) .. "/" .. tostring(source.zone)
        end
        out[#out + 1] = table.concat(line, "|")
    end
    return table.concat(out, "\n")
end
local function Fresh(query)
    Search.lastRun = nil
    return Dump(query)
end

-- Typed a letter at a time, forward and back: the same as asked fresh.
for _, word in ipairs({ "linen cloth", "westfall", "copper", "defias", "wolves" }) do
    local same = true
    local function Try(length)
        local query = word:sub(1, length)
        local typed = Dump(query)
        local kept = Search.lastRun
        if typed ~= Fresh(query) then same = false end
        Search.lastRun = kept
    end
    Search.lastRun = nil
    for length = 1, #word do Try(length) end
    for length = #word - 1, 1, -1 do Try(length) end
    check("typing \"" .. word .. "\" finds what a fresh search does", same)
end
check("there was something to find", Fresh("linen") ~= "")

-- What was kept for the next letter goes when the answer can change.
Dump("zyx")
DB:RegisterItem({ name = "Zyxwort Petal", id = 99501, category = "Misc",
    sources = { { name = "Zyxwort Grub", zone = "Westfall", minLevel = 10, maxLevel = 11, chance = 10 } } })
check("a new item is found on the next letter", Dump("zyxw"):find("Zyxwort Petal", 1, true) ~= nil)
DB:Hide("source", "Zyxwort Grub")
local hidden = Dump("zyxwo")
check("a hidden mob is gone on the next letter", not hidden:find("Zyxwort Grub", 1, true), hidden)
check("and the same as a fresh search", hidden == Fresh("zyxwo"))
DB:Unhide("source", "Zyxwort Grub")
check("and back once shown again", Dump("zyxwor"):find("Zyxwort Grub", 1, true) ~= nil)

--------------------------------------------------------------------------------
-- Names as you type
--------------------------------------------------------------------------------

local function Suggested(query, name)
    for _, entry in ipairs(Search:Suggest(query)) do if entry.name == name then return true end end
    return false
end
check("a mob is suggested", Suggested("zyxwort", "Zyxwort Grub"))
local index = Search:SuggestIndex()
check("the names are kept", Search:SuggestIndex() == index)
DB:Hide("source", "Zyxwort Grub")
check("a hidden mob is not suggested", not Suggested("zyxwort", "Zyxwort Grub"))
DB:Unhide("source", "Zyxwort Grub")
DB:RegisterItem({ name = "Zyxwort Seed", id = 99502, category = "Misc",
    sources = { { name = "Zyxwort Moth", zone = "Westfall", minLevel = 10, maxLevel = 11, chance = 10 } } })
check("a new item and its mob are suggested",
    Suggested("zyxwort", "Zyxwort Seed") and Suggested("zyxwort", "Zyxwort Moth"))

--------------------------------------------------------------------------------
-- The Stats tab
--------------------------------------------------------------------------------

UI:ShowTab("search")
check("the Stats tab draws once as it opens",
    Count(ns.StatsUI, "DrawTiles", function() UI:ShowTab("stats") end) == 1)
check("and ends its pass", Value.pass == nil)
UI:ShowTab("search")

-- Your pace over every mob is added up once, and again after a timed kill.
local pace = Stats:Store().pace
for name in pairs(pace) do pace[name] = nil end
pace["Zyxwort Grub"] = { kills = 20, seconds = 200 }
Stats.sharedPace = nil
check("the pace over every mob", Stats:SecondsPerKill("Nobody") == 10, Stats:SecondsPerKill("Nobody"))
local clock = 1000
_G.GetTime = function() return clock end
Stats:Kill("Zyxwort Grub", {}, 0)
clock = clock + 31
Stats:Kill("Zyxwort Grub", {}, 0)
local all = pace["Zyxwort Grub"]
check("a second kill was timed", all.kills == 21, all.kills)
check("the pace over every mob takes in the new kill",
    math.abs(Stats:SecondsPerKill("Nobody") - all.seconds / all.kills) < 0.001, Stats:SecondsPerKill("Nobody"))

--------------------------------------------------------------------------------
-- The Level Up page
--------------------------------------------------------------------------------

-- The styles a click on the mini window can pick show there though the
-- Grind tab was never made.
local menu = ns.GrindingUI.styleMenu
ns.GrindingUI.styleMenu = nil
check("the mini window's style is painted without the tab",
    Count(ns.LevelUpMini, "PaintStyle", function() ns.GrindingUI:PaintStyle() end) == 1)
ns.GrindingUI.styleMenu = menu

env.world.zone = "Westfall"
ns.LevelUp.kept = nil
local passes = 0
local score = ns.LevelUp.Score
ns.LevelUp.Score = function(...) if Value.pass then passes = passes + 1 end return score(...) end
local view = ns.LevelUp:View(true)
ns.LevelUp.Score = score
check("the page is laid out in one pass", type(view) == "table" and Value.pass == nil
    and passes >= #(view.rows or {}), passes)
ns.LevelUp.kept = nil
local order = ns.LevelUp.Order
ns.LevelUp.Order = function() error("broken order", 0) end
local fine = pcall(ns.LevelUp.View, ns.LevelUp, true)
ns.LevelUp.Order = order
check("a layout that fails still ends its pass", not fine and Value.pass == nil)

suite.done()

-- Looting stays smooth in a long session (2026-12-05, timed against a
-- real-sized save with the Loot tab up, see-through, and items on the
-- hide list).
--
-- What matters: a redraw of the Kills & Loot panel after one more kill
-- measures only the lines that kill changed, never every line of the
-- session; it asks the game to lay out only texts it has not measured
-- before; the panel comes out as wide as measuring every line gives; a
-- line whose words change is measured again; a new font measures again;
-- with items on the hide list a redraw looks each looted item up once,
-- never again while the list stands, and hiding or showing an item still
-- reaches the panel at once; the rank check a second after a kill draws
-- nothing on the Loot tab, nothing on the Farm tab while no card's rank
-- moved, and the panel again once one did.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("loothitches")
local check = suite.check

local ns = env.Load({ ui = true })
local DB, Tracker, UI, Theme, RankUp = ns.DB, ns.Tracker, ns.TrackerUI, ns.Theme, ns.RankUp
local fire = ns.eventFrame:GetScript("OnEvent")

-- The game's timers: nothing runs until the next frame.
local queue = {}
_G.C_Timer = {
    After = function(_, fn) queue[#queue + 1] = fn end,
    NewTicker = function(_, fn) return env.Stub({ _fn = fn }) end,
}
local function Frames()
    local count = 0
    while #queue > 0 and count < 200 do
        local due = queue
        queue = {}
        for _, fn in ipairs(due) do fn() end
        count = count + 1
    end
end

-- The client knows every item by its ID, as it does for loot in the bags.
local names = {}
_G.GetItemInfo = function(what)
    local id = tonumber(what) or (type(what) == "string" and tonumber(what:match("item:(%d+)")))
    local name = id and names[id]
    if not name then return nil end
    return name, ("|cffffffff|Hitem:%d::::::::25::::|h[%s]|h|r"):format(id, name), 1, 20, 15, "Trade Goods", "Cloth", 20, "", 134400, 25
end

local ITEMS = 40
for index = 1, ITEMS do
    names[97000 + index] = "Smooth Scrap " .. index
    DB:RegisterItem({ name = "Smooth Scrap " .. index, id = 97000 + index, category = "misc",
        sources = { { name = "Smooth Wolf " .. (index % 5 + 1), zone = "Smoothwood", minLevel = 10, maxLevel = 11,
            chance = 10, provenance = "forever" } } })
end
names[97900], names[97901] = "Smooth Hidden Fang", "Smooth Band"
DB:RegisterItem({ name = "Smooth Hidden Fang", id = 97900, category = "misc" })
DB:RegisterItem({ name = "Smooth Band", id = 97901, category = "misc" })

local serial = 0
--- Kill and loot one `mob`: the tally, the drop record, the panel's redraw.
local function Kill(mob, loot)
    serial = serial + 1
    env.world.zone = "Smoothwood"
    env.world.target = { name = mob, level = 10, dead = true, guid = "Smooth-" .. serial }
    env.world.loot = loot
    Tracker:OnLoot()
    ns.Harvest:RecordCorpse()
    Frames()
    UI:Refresh(true)
end
local function Item(index) return { name = "Smooth Scrap " .. index, id = 97000 + index } end

ns.db.trackerTab = "loot"
ns.db.trackerHidden = false
UI:Refresh(true)
check("the panel is up on the Loot tab", UI.frame:IsShown() and UI:Tab() == "loot")

-- A long session: every item looted, a few kills each.
for index = 1, ITEMS do
    Kill("Smooth Wolf " .. (index % 5 + 1), { Item(index), { name = "12 Copper", money = true } })
end
UI:Refresh(true)
local lines = #UI.arranged.all
check("the Loot tab lists the session's items", lines >= ITEMS, lines)

--------------------------------------------------------------------------------
-- 1. A redraw measures what changed
--------------------------------------------------------------------------------

local measured, texts = UI.linesMeasured, Theme.measuredTexts
UI:Refresh(true)
check("a redraw with nothing new measures no line", UI.linesMeasured == measured, UI.linesMeasured - measured)
check("and has the game lay out no text", Theme.measuredTexts == texts, Theme.measuredTexts - texts)

measured, texts = UI.linesMeasured, Theme.measuredTexts
Kill("Smooth Wolf 1", { Item(5), { name = "12 Copper", money = true } })
check("the kill's redraw came", #UI.arranged.all >= lines)
check("one more kill measures a few lines, never the whole session",
    UI.linesMeasured - measured > 0 and UI.linesMeasured - measured <= 8, UI.linesMeasured - measured)
check("and lays out a few texts", Theme.measuredTexts - texts <= 30, Theme.measuredTexts - texts)

-- The same width as measuring every line again.
local width = UI.frame:GetWidth()
UI.needsKept, UI.tabNeeds = nil, nil
UI:Refresh(true)
check("the panel is as wide as measuring every line gives", UI.frame:GetWidth() == width, width)

-- A line whose words changed is measured for what it says now.
local long = { style = "note", left = "A short note", right = "" }
local short = UI:Needs(long)
long.left = "A note with a good many more words in it than before"
check("a line that says more needs more", UI:Needs(long) > short)
long.left = "A short note"
check("and the first words need what they did", UI:Needs(long) == short)

-- Another font: nothing measured under the old one is trusted.
local font = Theme.Font
texts = Theme.measuredTexts
check("a text measured once is not laid out again",
    Theme.TextWidth("small", "Smooth Scrap 1") == Theme.TextWidth("small", "Smooth Scrap 1")
    and Theme.measuredTexts - texts <= 1)
texts = Theme.measuredTexts
Theme.Font = function() return "Fonts\\Another.ttf" end
Theme.TextWidth("small", "Smooth Scrap 1")
check("a new font lays it out again", Theme.measuredTexts == texts + 1)
measured = UI.linesMeasured
UI:Needs(long)
check("and measures a line again", UI.linesMeasured == measured + 1)
Theme.Font = font

--------------------------------------------------------------------------------
-- 2. The hide list
--------------------------------------------------------------------------------

DB:Hide("item", "Smooth Hidden Fang")
Frames()
UI:Refresh(true)
local looks = DB.hiddenLooks
UI:Refresh(true)
check("with a hide list, a redraw looks no looted item up again", DB.hiddenLooks == looks, DB.hiddenLooks - looks)

looks = DB.hiddenLooks
Kill("Smooth Wolf 2", { Item(6), { name = "Smooth Hidden Fang", id = 97900 }, { name = "12 Copper", money = true } })
check("a kill looks up only what it brought", DB.hiddenLooks - looks <= 4, DB.hiddenLooks - looks)
check("the hidden item is hidden", DB:IsHiddenItem("Smooth Hidden Fang") == true)
check("the others are not", DB:IsHiddenItem("Smooth Scrap 6") == false)

local function Listed(name)
    for _, line in ipairs(UI.arranged.all) do
        if line.item == name then return true end
    end
    return false
end
check("the Loot tab leaves the hidden item out", not Listed("Smooth Hidden Fang") and Listed("Smooth Scrap 6"))

DB:Hide("item", "Smooth Scrap 6")
Frames()
check("hiding an item reaches the answers at once", DB:IsHiddenItem("Smooth Scrap 6") == true)
UI:Refresh(true)
check("and the panel", not Listed("Smooth Scrap 6"))
DB:Unhide("item", "Smooth Scrap 6")
Frames()
check("showing it again does too", DB:IsHiddenItem("Smooth Scrap 6") == false)
UI:Refresh(true)
check("and the panel shows it", Listed("Smooth Scrap 6"))

-- A random suffix is hidden with its item, once the client names the item.
Kill("Smooth Wolf 3", { { name = "Smooth Band of the Monkey", id = 97901 }, { name = "12 Copper", money = true } })
check("a looted suffix is not hidden", DB:IsHiddenItem("Smooth Band of the Monkey") == false)
DB:Hide("item", "Smooth Band")
check("a suffix is hidden with its item", DB:IsHiddenItem("Smooth Band of the Monkey") == true)
DB:Unhide("item", "Smooth Band")
check("and shown again with it", DB:IsHiddenItem("Smooth Band of the Monkey") == false)

--------------------------------------------------------------------------------
-- 3. The rank check a second after a kill
--------------------------------------------------------------------------------

local redraws = 0
local redraw = UI.Redraw
UI.Redraw = function(...) redraws = redraws + 1 return redraw(...) end

UI:Refresh(true)
redraws = 0
RankUp:Changed()
check("on the Loot tab the rank check draws nothing", redraws == 0, redraws)

ns.db.trackerTab = "farm"
UI:Refresh(true)
redraws = 0
RankUp:Changed()
check("on the Farm tab it draws nothing while the ranks stand", redraws == 0, redraws)

-- A card's rank moves: the panel shows it.
local shown
for mob in pairs(UI.rankDrawn or {}) do shown = shown or mob end
if not shown then
    shown = "Smooth Wolf 1"
    UI.rankDrawn = UI.rankDrawn or {}
    UI.rankDrawn[shown] = { false, false }
end
local rankOf = RankUp.RankOf
RankUp.RankOf = function(self, mob)
    if mob == shown then return 1, 99 end
    return rankOf(self, mob)
end
redraws = 0
RankUp:Changed()
check("and the panel again once a card's rank moved", redraws >= 1, redraws)
RankUp.RankOf = rankOf

UI.rankDrawn = nil
redraws = 0
RankUp:Changed()
check("a panel never drawn is drawn", redraws >= 1, redraws)
UI.Redraw = redraw

suite.done()

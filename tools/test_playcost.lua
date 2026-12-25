-- A kill stays cheap with many kinds of mob on the panel (2026-12-24, timed
-- against a real-sized save).
--
-- What matters: a redraw of the Farm tab prices the open card alone, and the
-- number is the one Value:ForMob gives; a folded card's icons and counts are
-- kept while its mob stands as it was, and never after a kill, a hidden item
-- or a share moved it; the rank check reads only the lines of mobs whose
-- kills moved, and the order is still the one laying it all out gives; a
-- moved rank is written on its own line without drawing the panel again,
-- and the panel is drawn when that is not enough; the Loot tab puts an
-- item's places into words only when they moved; the loot feed sets a row's
-- fade only when it changes.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("playcost")
local check = suite.check

local ns = env.Load({ ui = true })
local DB, Tracker, UI, Value, RankUp = ns.DB, ns.Tracker, ns.TrackerUI, ns.Value, ns.RankUp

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
_G.InCombatLockdown = function() return false end

local names, prices, unloaded = {}, {}, {}
_G.GetItemInfo = function(what)
    local id = tonumber(what) or (type(what) == "string" and tonumber(what:match("item:(%d+)")))
    local name = id and names[id]
    if not name or unloaded[id] then return nil end
    return name, ("|cffffffff|Hitem:%d::::::::25::::|h[%s]|h|r"):format(id, name), 1, 20, 15,
        "Trade Goods", "Cloth", 20, "", 134400, 5
end
_G.BlackthornesTS = { Prices = { GetValue = function(_, id) return prices[id] end } }

local ITEMS, ZONE = 12, "Costwood"
for index = 1, ITEMS do
    local id = 97500 + index
    names[id], prices[id] = "Cost Scrap " .. index, 100 * index
    DB:RegisterItem({ name = names[id], id = id, category = "misc",
        sources = { { name = "Cost Rated Boar", zone = ZONE, minLevel = 10, maxLevel = 11,
            chance = 10, provenance = "forever" } } })
end
local function Item(index) return { name = "Cost Scrap " .. index, id = 97500 + index } end
local function Coin(copper) return { name = copper .. " Copper", money = true } end

local serial = 0
local function Kill(mob, loot, zone)
    serial = serial + 1
    env.world.zone = zone or ZONE
    env.world.target = { name = mob, level = 10, dead = true, guid = "Cost-" .. serial }
    env.world.loot = loot
    Tracker:OnLoot()
end
local function Wolf(index) return "Cost Wolf " .. index end

ns.db.trackerTab = "farm"
ns.db.trackerHidden = false
ns.db.trackerSortFarm = nil

local KINDS = 8
for kind = 1, KINDS do
    for count = 1, 22 do
        Kill(Wolf(kind), { Item((kind + count) % ITEMS + 1), Item(kind), Coin(10 * kind) })
    end
end
Kill("Cost Fresh Wolf", { Item(3), Coin(5) })
Frames()
RankUp:Forget()
RankUp:BuildNow()
UI:Refresh(true)
Frames()

--------------------------------------------------------------------------------
-- 1. Only an open card is priced
--------------------------------------------------------------------------------

local priced = {}
local killWorth = Value.KillWorth
Value.KillWorth = function(self, mob)
    priced[#priced + 1] = mob
    return killWorth(self, mob)
end

UI:Refresh(true)
check("a redraw prices the open card alone", #priced == 1 and priced[1] == "Cost Fresh Wolf", #priced)
priced = {}
UI:Toggle("mob:" .. Wolf(2), false)
check("a card you open is priced too", #priced == 2, #priced)

local function CardLine(mob, label)
    local on = false
    for _, line in ipairs(UI.arranged.all) do
        if line.style == "mob" then on = line.mob == mob end
        if on and line.left == label then return line end
    end
end
local worth = CardLine(Wolf(2), ns.L["Worth per kill"])
check("and says what a kill is worth", worth and worth.right == Value.Coins((Value:ForMob(Wolf(2)))))

prices[97502] = 90000
UI:Refresh(true)
worth = CardLine(Wolf(2), ns.L["Worth per kill"])
check("a price that moved shows on the next redraw",
    worth and worth.right == Value.Coins((Value:ForMob(Wolf(2)))))
UI:Toggle("mob:" .. Wolf(2), false)
Value.KillWorth = killWorth

--- KillWorth against ForMob for every mob here, in a pass and out of one.
local function SameWorth()
    local mobs = { "Cost Fresh Wolf", "Cost Rated Boar", "Nobody" }
    for kind = 1, KINDS do mobs[#mobs + 1] = Wolf(kind) end
    for turn = 1, 2 do
        if turn == 2 then Value:BeginPass() end
        for _, mob in ipairs(mobs) do
            local value, details = Value:ForMob(mob)
            local got, basis = Value:KillWorth(mob)
            if got ~= value or basis ~= (details and details.basis) then
                if turn == 2 then Value:EndPass() end
                return false, mob
            end
        end
    end
    Value:EndPass()
    return true
end
check("the number is ForMob's for every mob", SameWorth())
check("a mob rated by the database alone has one", select(2, Value:KillWorth("Cost Rated Boar")) == "database")
DB:Hide("item", "Cost Scrap 2")
Frames()
check("and with an item hidden", SameWorth())
prices[97504] = nil
check("and with a price gone", SameWorth())
prices[97504] = 400

--------------------------------------------------------------------------------
-- 2. A folded card is kept while its mob stands
--------------------------------------------------------------------------------

--- Every folded card on the panel against one worked out from nothing.
local function FoldsRight()
    local seen = 0
    for _, line in ipairs(UI.arranged.all) do
        if line.style == "mob" and line.folded then
            seen = seen + 1
            local summary = Tracker:Summary(line.mob)
            local at = summary.rated and 0 or 1
            if #line.hidden ~= #summary.items + at then return false, line.mob end
            for index, item in ipairs(summary.items) do
                local kept = line.hidden[index + at]
                if kept.count ~= item.corpses or kept.key ~= "mob:" .. line.mob .. ":" .. item.name then
                    return false, line.mob
                end
                if line.minis[index] and line.minis[index] ~= item.name then return false, line.mob end
            end
        end
    end
    return seen >= KINDS - 1, seen
end

UI:Refresh(true)
local made = UI.foldsMade
UI:Refresh(true)
check("a redraw with nothing new lays out no folded card", UI.foldsMade == made, UI.foldsMade - made)
Kill(Wolf(1), { Item(4), Coin(10) })
Frames()
Kill(Wolf(3), { Item(5), Coin(10) })
Frames()
check("two kills lay out a card or two", UI.foldsMade - made <= 3, UI.foldsMade - made)
check("the folded cards are right after them", FoldsRight())
DB:Unhide("item", "Cost Scrap 2")
Frames()
UI:Refresh(true)
check("and once an item is shown again", FoldsRight())
DB:Hide("item", "Cost Scrap 5")
Frames()
UI:Refresh(true)
check("and once one is hidden", FoldsRight())
DB:Unhide("item", "Cost Scrap 5")
Frames()
local shared = Tracker:GetMob(Wolf(6))
shared.kills = shared.kills + 7
shared.items["Cost Scrap 9"] = (shared.items["Cost Scrap 9"] or 0) + 7
UI:Refresh(true)
check("and after a share added to a mob", FoldsRight())
Frames()

--------------------------------------------------------------------------------
-- 3. The rank check reads what moved
--------------------------------------------------------------------------------

local function Order(snapshot)
    local out = {}
    for index, entry in ipairs(snapshot.list) do
        out[index] = ("%d:%s:%.6f:%s"):format(entry.rank, entry.mob, entry.value, tostring(entry.kills))
    end
    return table.concat(out, ";")
end
local function OrderRight()
    local kept, killed = RankUp.snapshot, RankUp.killed
    RankUp.snapshot, RankUp.building = nil, nil
    local fresh = Order(RankUp:BuildNow())
    RankUp.snapshot, RankUp.building, RankUp.killed = kept, nil, killed
    return Order(kept) == fresh
end

RankUp:Forget()
RankUp:BuildNow()
Kill(Wolf(4), { Coin(10) })
Frames()
local looked = RankUp.linesLooked
Kill(Wolf(4), { Coin(900) })
Frames()
check("a kill reads its own mob's line alone", RankUp.linesLooked - looked == 1, RankUp.linesLooked - looked)
check("and the order is right", OrderRight())

-- A share, a mob gone, a mob new, one split by zone, one under its 20 kills.
shared.kills = shared.kills + 40
Kill(Wolf(1), { Coin(10) })
Frames()
check("a share's kills reach the order with the next kill", OrderRight())
Tracker:Store()[Wolf(7)] = nil
Kill(Wolf(1), { Coin(10) })
Frames()
check("a mob gone from the tallies is off the board",
    RankUp.snapshot.byMob[Wolf(7)] == nil and OrderRight())
for _ = 1, 21 do Kill("Cost Late Wolf", { Coin(77) }) Frames() end
check("a new mob joins at its 20th kill", RankUp.snapshot.byMob["Cost Late Wolf"] ~= nil and OrderRight())
for _ = 1, 21 do Kill(Wolf(5), { Coin(300) }, "Otherwood") Frames() end
check("a mob killed in a second zone gets its two lines", RankUp.snapshot.byMob[Wolf(5)] == nil
    and RankUp.snapshot.byMob[Tracker.ZoneKey(Wolf(5), ZONE)] ~= nil
    and RankUp.snapshot.byMob[Tracker.ZoneKey(Wolf(5), "Otherwood")] ~= nil and OrderRight())
Tracker:Store()[Wolf(8)].kills = 3
Kill(Wolf(1), { Coin(10) })
Frames()
check("a mob back under 20 kills is off it", RankUp.snapshot.byMob[Wolf(8)] == nil and OrderRight())

--------------------------------------------------------------------------------
-- 4. A moved rank is written on its own line
--------------------------------------------------------------------------------

local render, renders = UI.Render, 0
UI.Render = function(...) renders = renders + 1 return render(...) end
Kill(Wolf(1), { Coin(10) })
Frames()
local rankLine = CardLine(Wolf(1), ns.L["Rank"])
check("the open card shows its rank", rankLine and rankLine.rankOf == Wolf(1))
local rankOf = RankUp.RankOf
local place, places = 2, 9
RankUp.RankOf = function(self, mob)
    if mob == Wolf(1) then return place, places end
    return rankOf(self, mob)
end
UI:Refresh(true)
renders, place = 0, 3
RankUp:Changed()
local shownText
for index, line in ipairs(UI.shown) do
    if line.rankOf == Wolf(1) then shownText = UI.lines[index].right:GetText() end
end
check("a moved rank draws no panel", renders == 0, renders)
check("and is on its line", shownText == ns.L.Format("#%d of %d", 3, 9), shownText)
RankUp:Changed()
check("and is not written again", renders == 0 and UI:RanksStand())

place, places = 12345678, 123456789
RankUp:Changed()
check("words of another width draw the panel", renders == 1, renders)
place, places = nil, nil
RankUp:Changed()
check("a rank gone draws the panel", renders == 2 and CardLine(Wolf(1), ns.L["Rank"]) == nil, renders)
place, places = 2, 9
RankUp:Changed()
check("and one that comes does", renders == 3 and CardLine(Wolf(1), ns.L["Rank"]) ~= nil, renders)

-- An item the client has not loaded: the look a second later draws again.
unloaded[97511] = true
names[97511] = "Cost Scrap 11"
local slow = 97690
names[slow], prices[slow], unloaded[slow] = "Cost Slow Hide", 5000, true
DB:RegisterItem({ name = "Cost Slow Hide", id = slow, category = "misc" })
Kill(Wolf(1), { { name = "Cost Slow Hide", id = slow }, Coin(10) })
UI:Refresh(true)
check("a price still on its way is noted", UI.pricesDue == true)
renders, unloaded[slow] = 0, nil
unloaded[97511] = nil
RankUp:Changed()
check("and the panel drawn for it", renders == 1 and not UI.pricesDue, renders)
Frames()

-- The hide list moved: the order is laid out again though no folded card
-- asks for its rank.
RankUp.RankOf = rankOf
RankUp:Forget()
RankUp:BuildNow()
DB:Hide("item", "Cost Scrap 1")
UI:Refresh(true)
check("a hidden item lays the order out again", RankUp.building ~= nil or RankUp.snapshot.hidden == RankUp.Stamp())
RankUp:BuildNow()
DB:Unhide("item", "Cost Scrap 1")
Frames()
UI.Render = render

--------------------------------------------------------------------------------
-- 5. The Loot tab
--------------------------------------------------------------------------------

UI:SetTab("loot")
UI:Refresh(true)
local texts = UI.sourcesMade
UI:Refresh(true)
check("a redraw puts no item's places into words again", UI.sourcesMade == texts, UI.sourcesMade - texts)
local function Loot(name)
    for _, line in ipairs(UI.arranged.all) do if line.item == name then return line end end
end
local was = Loot("Cost Scrap 6").sub
Kill("Cost New Boar", { Item(6), Coin(10) })
Frames()
UI:Refresh(true)
check("a kill does it for what it dropped", UI.sourcesMade - texts == 1, UI.sourcesMade - texts)
check("and the words follow", Loot("Cost Scrap 6").sub ~= was, Loot("Cost Scrap 6").sub)
texts = UI.sourcesMade
Kill("Cost New Boar", { Item(6), Coin(10) })
Frames()
UI:Refresh(true)
check("so does one more from a place it already had", UI.sourcesMade - texts == 1, UI.sourcesMade - texts)
check("the session's own counts are left alone",
    Tracker.sessionFrom["Cost Scrap 6"]["Cost New Boar"] == 2)
ns.Gathering.sessionItems = { ["Cost Scrap 6"] = 4 }
ns.Gathering.sessionFrom = { ["Cost Scrap 6"] = { ["Cost Vein"] = 4 } }
UI:Refresh(true)
local both
for _, entry in ipairs(UI:SessionItems()) do if entry.name == "Cost Scrap 6" then both = entry end end
check("an item gathered too adds its places to a copy", both.sources["Cost Vein"] == 4
    and both.sources["Cost New Boar"] == 2 and Tracker.sessionFrom["Cost Scrap 6"]["Cost Vein"] == nil)
UI:SetTab("farm")

--------------------------------------------------------------------------------
-- 6. The loot feed holds still
--------------------------------------------------------------------------------

local Feed, now = ns.LootFeed, 1000
_G.GetTime = function() return now end
ns.db.lootFeed = true
Feed.rows = { { name = "Cost Scrap 1", id = 97501, count = 1, at = now } }
Feed:Layout()
local set = {}
Feed.lines[1].SetAlpha = function(_, alpha) set[#set + 1] = alpha end
for _ = 1, 5 do now = now + 0.01 Feed:Tick(0.01) end
check("a row that holds is not faded each frame", #set == 0, #set)
now = 1000 + Feed:Hold() + Feed.FADE / 2
Feed:Tick(0.01)
check("one past its hold fades", #set == 1 and set[1] < 1 and set[1] > 0, set[1])
Feed.rows[1].at = now
Feed:Tick(0.01)
check("and is whole again once it holds", set[2] == 1, set[2])

suite.done()

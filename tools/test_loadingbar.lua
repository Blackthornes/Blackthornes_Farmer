-- The loading bar on Rankings and Grind to 60, and the first list that no
-- longer starts over (2026-12-28).
--
-- What must hold:
--   1. An item's rarity, or a kill, that lands while the board is built
--      does not start it over: it is built to its end and drawn, then built
--      once more. A changed switch does start it over.
--   2. With Near My Level on a mob far from your level is never priced, and
--      the board holds the same mobs in the same order.
--   3. The bar shows real progress, never goes backward, stops at 99%, stays
--      away for the first quarter second and when the list is nearly there,
--      and goes when the list comes.
--   4. The list's first line is at full strength at once after the bar.
--   5. Grind to 60 has the same bar while its mobs are laid out.
--   6. While the player waits at an empty Grind to 60 a frame's slice goes by
--      the clock; else it is SLICE rows. The mobs are the same.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("loadingbar")
local check = suite.check

local ns = env.Load({ ui = true })
local Rankings, RankingsUI, UI, Widgets = ns.Rankings, ns.RankingsUI, ns.UI, ns.Widgets

_G.C_Item = {
    GetItemInfo = function() return "item", nil, 1, 1, 1, "", "", 1, "", "", 7 end,
}
_G.BlackthornesTS = { Prices = { GetValue = function() return 50 end } }
local LEVEL = 11
_G.UnitLevel = function() return LEVEL end

-- Time that moves a frame at a time, and timers that wait for it.
local FRAME = 1 / 60
local now, timers = 1000, {}
_G.GetTime = function() return now end
_G.C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + (delay or 0), fn = fn } end
local function Tick()
    now = now + FRAME
    local due, rest = {}, {}
    for _, timer in ipairs(timers) do
        if timer.at <= now then due[#due + 1] = timer else rest[#rest + 1] = timer end
    end
    timers = rest
    for _, timer in ipairs(due) do timer.fn() end
end
local function Settle()
    local frames = 0
    while #timers > 0 and frames < 5000 do Tick() frames = frames + 1 end
    return frames
end
-- One millisecond each time it is read: a slice holds about five mobs.
local clock = 0
_G.debugprofilestop = function() clock = clock + 1 return clock end

for index = 1, 600 do
    local far = index % 3 ~= 0
    ns.DB:RegisterItem({ name = "Bar Tooth " .. index, id = 890000 + index, category = "misc",
        sources = { { kind = "mob", name = (far and "Bar Far Ogre " or "Bar Near Ogre ") .. index, zone = "Nowhere",
            minLevel = far and 40 or 10, maxLevel = far and 42 or 12, chance = index % 50 + 1 } } })
end
Settle()

local function Shape(board)
    local parts = {}
    for _, group in ipairs({ "measured", "estimate", "pending" }) do
        parts[#parts + 1] = group .. ":" .. #board[group]
        for _, entry in ipairs(board[group]) do
            parts[#parts + 1] = table.concat({ entry.mob, tostring(entry.value), tostring(entry.rank),
                tostring(entry.where), tostring(entry.level), tostring(entry.best and entry.best.name) }, "|")
        end
    end
    return table.concat(parts, "\n")
end

--------------------------------------------------------------------------------
-- Far mobs are not priced, and the board is the same
--------------------------------------------------------------------------------

-- The board as it was made before: every mob priced, the far ones dropped.
local function PricedFirst()
    local board, level = { measured = {}, estimate = {}, pending = {} }, Rankings.PlayerLevel()
    for _, name in ipairs(Rankings:Names()) do
        local entry = not Rankings:LeftOut(name) and Rankings:Entry(name)
        if entry and Rankings:NearYou(entry, level) then
            board[entry.group][#board[entry.group] + 1] = entry
        end
    end
    return Rankings:Finish(board)
end

for _, near in ipairs({ true, false }) do
    ns.db.rankingsNearLevel = near
    local was = PricedFirst()
    check("the same mobs in the same order, Near My Level " .. tostring(near),
        #was.estimate >= 200 and Shape(Rankings:Build()) == Shape(was), #was.estimate)
end

ns.db.rankingsNearLevel = true
local priced = {}
local forMob = ns.Value.ForMob
ns.Value.ForMob = function(self, name, ...) priced[name] = true return forMob(self, name, ...) end
Rankings:Build()
ns.Value.ForMob = forMob
local nearCount, farCount = 0, 0
for name in pairs(priced) do
    if name:find("Bar Near", 1, true) then nearCount = nearCount + 1 end
    if name:find("Bar Far", 1, true) then farCount = farCount + 1 end
end
check("mobs near your level are priced", nearCount == 200, nearCount)
check("no mob far from your level is", farCount == 0, farCount)
ns.db.rankingsNearLevel = false

--------------------------------------------------------------------------------
-- The first list, with rarities coming in late
--------------------------------------------------------------------------------

ns.db.rankingsExclude = "uncommon"
local builds, draws = 0, 0
local buildSoon = Rankings.BuildSoon
Rankings.BuildSoon = function(...) builds = builds + 1 return buildSoon(...) end
UI:Show()
UI:ShowTab("rankings")
local setData = RankingsUI.list.SetData
RankingsUI.list.SetData = function(...) draws = draws + 1 return setData(...) end
-- A frame of the game: timers, then the bar's own look at the clock.
local bar = RankingsUI.loading
local function Look(which, dt)
    which = which or bar
    if which and which:IsShown() then which._scripts.OnUpdate(which, dt or FRAME) end
end

local whole = #Rankings.job.names
local frames, seen, lastDone, back, most, firstSeen = 0, {}, 0, false, 0, nil
while draws == 0 and frames < 2000 do
    frames = frames + 1
    Tick()
    Look()
    -- The game sends a few items' rarity every tenth of a second.
    if frames % 6 == 0 then ns.Util.rarityWatchers.rankings() end
    if bar and bar.face:IsShown() and bar.running then
        firstSeen = firstSeen or frames
        local percent = tonumber(tostring(bar.words:GetText()):match("(%d+)%%"))
        seen[#seen + 1] = percent
        if percent < lastDone then back = true end
        lastDone = percent
        most = math.max(most, percent)
        local share = Rankings:Share()
        if share and math.abs(share * 100 - percent) > 2 then back = true end
    end
end
check("late rarities do not keep the first list away", draws == 1 and frames < whole / 2, frames)
check("the board was begun once for it", builds == 1, builds)
check("the bar was seen", #seen > 10, #seen)
check("not in the first quarter second", firstSeen and firstSeen >= 15 and firstSeen <= 20, firstSeen)
check("it never went backward and told the truth", not back)
check("it came near its end and never said 100%", most >= 90 and most <= 99, most)
check("it is gone with the list there", bar and not bar:IsShown() and not bar.face:IsShown())
local tweens = 0
for _, row in ipairs(RankingsUI.list.rows) do
    if row:IsShown() and ns.Motion:Running(row, "arrive") then tweens = tweens + 1 end
end
check("the first line is there at full strength", RankingsUI.list.rows[1]:GetAlpha() == 1
    and not ns.Motion:Running(RankingsUI.list.rows[1], "arrive"))
check("the lines under it come in as before", tweens > 2, tweens)
Settle()
check("one more board is built behind the list for what came in late", builds == 2, builds)
check("with the list as it is: the same rows are not drawn again", draws == 1, draws)
check("nothing is left building", Rankings.job == nil and RankingsUI.again == nil)

-- A kill while the board is built: the same.
builds, draws = 0, 0
RankingsUI:Render()
for _ = 1, 20 do Tick() end
RankingsUI:Refresh()
for _ = 1, 20 do Tick() end
check("a kill lets the board under way run on", builds == 1 and Rankings.job ~= nil, builds)
Settle()
check("and is on the board after it", builds == 2, builds)
Look()
check("a list on screen never has the bar", not bar:IsShown())

-- A switch is a new board: the one under way is dropped.
builds = 0
RankingsUI:Render()
for _ = 1, 20 do Tick() end
Rankings:SetNearLevel(true)
for _ = 1, 20 do Tick() end
check("a changed switch starts the board over", builds == 2, builds)
Settle()
check("and is what the list shows", builds == 2 and #RankingsUI.board.estimate < 300, #RankingsUI.board.estimate)
Rankings:SetNearLevel(false)
Settle()

-- On and off again before the tab asks: the mobs in between went by the
-- other choice, so the board is not kept.
local full = #Rankings:Build().estimate
RankingsUI:Render()
for _ = 1, 20 do Tick() end
ns.db.rankingsNearLevel = true
for _ = 1, 8 do Tick() end
ns.db.rankingsNearLevel = false
builds = 0
RankingsUI:Render()
check("a switch on and off again starts the board over", builds == 1, builds)
local waits = 0
while Rankings.job and waits < 5000 do
    waits = waits + 1
    Tick()
end
check("and the list misses no mob", #RankingsUI.board.estimate == full, #RankingsUI.board.estimate .. " of " .. full)
Settle()

-- The hide list and a level up are new boards too.
local choices = Rankings:Choices()
ns.DB.hiddenVersion = ns.DB.hiddenVersion + 1
check("the hide list moves what is built", Rankings:Choices() ~= choices)
choices = Rankings:Choices()
LEVEL = 12
check("your level does not, with Near My Level off", Rankings:Choices() == choices)
ns.db.rankingsNearLevel = true
choices = Rankings:Choices()
LEVEL = 13
check("and does with it on", Rankings:Choices() ~= choices)
ns.db.rankingsNearLevel = false
LEVEL = 11

-- An error in a build takes the bar away rather than leaving it standing.
RankingsUI.board, RankingsUI.drawn, RankingsUI.fitted = nil, nil, nil
RankingsUI:Render()
check("with no board the bar waits its turn", bar.running and not bar.face:IsShown())
for _ = 1, 30 do Tick() Look() end
check("and is up", bar.face:IsShown())
-- The other tab and back: the count runs on, the quiet start is there again.
bar._scripts.OnShow(bar)
check("back from another tab it stays away a moment again", bar.running and not bar.face:IsShown())
Rankings.job = nil
Look()
check("with nothing building the bar goes", not bar.running and not bar:IsShown())
timers = {}
RankingsUI:Render()
Settle()

--------------------------------------------------------------------------------
-- Work after the last mob, over frames too
--------------------------------------------------------------------------------

-- The World Drops rows price every world drop; done as the list is drawn
-- they held that frame twice as long.
local ticks, doneAt, workDone = 0, nil, nil
Rankings.job = nil
Rankings:BuildSoon(function() doneAt = ticks end, nil, function(tick)
    for _ = 1, 40 do ticks = ticks + 1 tick() end
    workDone = true
end)
while Rankings.job and Rankings.job.at <= #Rankings.job.names do Tick() end
frames = 0
while not doneAt and frames < 100 do Tick() frames = frames + 1 end
check("it takes frames of its own", workDone and doneAt == 40 and frames >= 5, frames)
local landed
Rankings:BuildSoon(function(board) landed = board end, nil, function() error("no") end)
Settle()
check("and the board comes even when it fails", landed ~= nil)

local WorldDrops = ns.WorldDrops
WorldDrops.Forget()
RankingsUI:Render()
local inDraw = 0
local bands, sums = WorldDrops.Bands, WorldDrops.Shipped
WorldDrops.Bands = function(self, tick) if not tick then inDraw = inDraw + 1 end return bands(self, tick) end
local summed = {}
WorldDrops.Shipped = function(self, tick) summed[#summed + 1] = tick and "slices" or "one go" return sums(self, tick) end
Settle()
WorldDrops.Bands, WorldDrops.Shipped = bands, sums
check("the list reads the bands laid out before it", inDraw > 0 and #summed == 1 and summed[1] == "slices",
    table.concat(summed, ","))
-- A kill may add a record between two frames.
local records = ns.Harvest.records
for index = 1, 30 do
    records["bar" .. index] = { mob = "Bar Ogre", zone = "Nowhere", corpses = 1, minLevel = 11, items = {} }
end
local walk = coroutine.wrap(function() return WorldDrops:Own(coroutine.yield) end)
walk()
for index = 31, 90 do records["bar" .. index] = { mob = "Bar Ogre", zone = "Nowhere", corpses = 1, minLevel = 11, items = {} } end
local whole10
for _ = 1, 200 do
    local got = walk()
    if got then whole10 = got break end
end
check("one between two frames does no harm", whole10 and whole10[10] and whole10[10].kills >= 30)
for index = 1, 90 do records["bar" .. index] = nil end

--------------------------------------------------------------------------------
-- The bar on its own
--------------------------------------------------------------------------------

local part = 0
local own = Widgets.CreateLoadingBar(_G.UIParent, function() return part end)
local width = 0
own:SetWidth(400)
own.fill.SetWidth = function(_, w) width = w end
local function Run(from, step, count)
    part = from
    own:Begin()
    for _ = 1, count do
        own:Step(FRAME)
        part = part + step
    end
    return own.face:IsShown()
end
-- 0.4 seconds in all: gone before it is worth showing.
check("a list nearly there shows no bar", not Run(0, 1 / 24, 23))
own:Finish()
check("one two seconds away does", Run(0, 1 / 120, 40))
local before = width
part = 0.1
own:Step(FRAME)
check("a count that drops does not pull it back", width >= before and before > 0 and own.percent >= 32, own.percent)
part = 1
own:Step(FRAME)
check("all done still says 99%", own.words:GetText() == "Loading: 99%", own.words:GetText())
part = 0.02
own:Restart()
own:Step(FRAME)
check("work begun again counts from its start", own.words:GetText() == "Loading: 2%", own.words:GetText())
check("the bright edge hides under the words", not own.edge:IsShown())
part = 0.6
own:Step(FRAME)
check("and shows once past them", own.edge:IsShown())
check("the bar says it was seen as it goes", own:Finish() == true and own:Finish() == false)

--------------------------------------------------------------------------------
-- Grind to 60
--------------------------------------------------------------------------------

local Grinding, Board, View = ns.Grinding, ns.ZoneBoard, ns.LevelUpView
env.world.zone = "Nowhere"
Grinding.SLICE = 10
Board.BUDGET = 10
Grinding.cache, Grinding.job, Board.list, Board.building, ns.LevelUp.kept = nil, nil, nil, nil, nil
Grinding:SetGives("levelup")
UI:ShowTab("grind")
local grindBar = View.loading
check("Grind to 60 waits with the bar's clock running", View.viewShown.state == "wait" and grindBar.running)
local last, dropped, shownAt, stood, ends = 0, false, nil, 0, {}
frames = 0
while View.viewShown.state == "wait" and frames < 5000 do
    frames = frames + 1
    Tick()
    Look(grindBar)
    if grindBar.running and grindBar.face:IsShown() then
        shownAt = shownAt or frames
        if grindBar.percent < last then dropped = true end
        stood = grindBar.percent == last and stood + 1 or 0
        ends.stood = math.max(ends.stood or 0, stood)
        last = grindBar.percent
    end
end
check("it is shown after a quarter second", shownAt and shownAt >= 15 and shownAt <= 20, shownAt)
check("it fills to near its end, never backward", last >= 90 and last <= 99 and not dropped, last)
check("without standing still for long", ends.stood < frames / 5, ends.stood .. " of " .. frames)
check("and goes as the mobs come", not grindBar:IsShown() and not grindBar.running
    and View.viewShown.state ~= "wait", View.viewShown.state)

-- A dungeon while it waits: the words there, no bar.
Grinding.cache, Grinding.job, Board.list, Board.building, ns.LevelUp.kept = nil, nil, nil, nil, nil
View:Draw()
check("waiting again", grindBar.running)
local inside = ns.Tracker.InInstance
ns.Tracker.InInstance = function() return true end
View:Draw()
check("a dungeon takes the bar away", not grindBar.running and View.empty:IsShown())
ns.Tracker.InInstance = inside

Board:OnEnable()
-- A fight as the mobs come in: the list waits for its end, and the bar does
-- not stand still over it.
Grinding.cache, Grinding.job, Board.list, Board.building, ns.LevelUp.kept = nil, nil, nil, nil, nil
View:Draw()
local fight = _G.InCombatLockdown
_G.InCombatLockdown = function() return true end
for _ = 1, 5000 do
    if Grinding:Kept() then break end
    Tick()
    Look(grindBar)
end
for _ = 1, 10 do
    Tick()
    Look(grindBar)
end
check("the zone's list waits for the fight to end", Grinding:Kept() and Board.waiting and View.viewShown.state == "wait")
check("and the bar is away", not grindBar.running)
_G.InCombatLockdown = fight
ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "PLAYER_REGEN_ENABLED")
for _ = 1, 5000 do
    if View.viewShown.state ~= "wait" then break end
    Tick()
end
check("after it the mobs come", View.viewShown.state ~= "wait" and not grindBar.running, View.viewShown.state)

-- While the player looks at the empty view a slice goes by the clock; with
-- nobody waiting it is SLICE rows, so play stays smooth.
local function Clear()
    Grinding.cache, Grinding.job, Board.list, Board.building, ns.LevelUp.kept = nil, nil, nil, nil, nil
end
local seen = false
grindBar.IsVisible = function() return seen end
local function Wait()
    Clear()
    View:Draw()
    local most, spent, count = 0, 0, 0
    while View.viewShown.state == "wait" and count < 5000 do
        local read, ms = Grinding.job and Grinding.job.read or 0, clock
        Tick()
        count = count + 1
        spent = math.max(spent, clock - ms)
        if Grinding.job then most = math.max(most, Grinding.job.read - read) end
    end
    local names = {}
    for key in pairs(Grinding.cache.all) do names[#names + 1] = key end
    table.sort(names)
    local list = {}
    for _, entry in ipairs(Board.list.entries) do list[#list + 1] = entry.name end
    return { frames = count, most = most, spent = spent,
        names = table.concat(names, "|"), list = table.concat(list, "|") }
end
local slow = Wait()
check("off the screen it reads SLICE rows a frame", slow.most == Grinding.SLICE, slow.most)
seen = true
local fast = Wait()
check("on the screen it uses the frame's time", fast.most > 5 * Grinding.SLICE and fast.frames < slow.frames / 4,
    fast.most .. " rows, " .. fast.frames .. " frames for " .. slow.frames)
check("and no more than its time", fast.spent <= Grinding.SLICE_MS + 1, fast.spent)
check("the same mobs come of it", #fast.names > 0 and fast.names == slow.names)
check("in the same order", #fast.list > 0 and fast.list == slow.list)

-- The list is drawn in a frame of its own.
Clear()
View:Draw()
local drawnWith
local refresh = ns.LevelUp.Redraw
ns.LevelUp.Redraw = function(...)
    if Board.list and Board.list.ready and not drawnWith then drawnWith = clock end
    return refresh(...)
end
local before
for _ = 1, 5000 do
    before = clock
    Tick()
    if drawnWith then break end
end
ns.LevelUp.Redraw = refresh
check("no slice runs before the draw in its frame", drawnWith == before, tostring(drawnWith) .. " " .. tostring(before))

-- A list is up: laying out the mobs again behind it stays gentle.
Grinding.cacheStamp = nil
local shown = View.viewShown.state
Grinding.job = nil
Grinding:MobsSoon(Board.OnMobs)
local read = Grinding.job and Grinding.job.read or 0
Tick()
check("behind a list that shows it stays at SLICE", shown ~= "wait" and Grinding.job
    and Grinding.job.read - read == Grinding.SLICE, tostring(shown) .. " " .. tostring(Grinding.job and Grinding.job.read))

-- A new zone with the mobs kept from before: the view waits for the zone's
-- list alone, and the mobs laid out again behind it stay gentle.
Grinding.job, Grinding.cacheStamp = nil, nil
Board.list, Board.building, ns.LevelUp.kept = nil, nil, nil
Grinding:MobsSoon(Board.OnMobs)
View:Draw()
check("the view waits with the mobs kept", grindBar.running and Grinding:Kept() and Board.building)
local job, ms = Grinding.job, clock
read = job.read
Tick()
check("the mobs behind it stay at SLICE", job.read - read == Grinding.SLICE, job.read - read)
check("and the frame holds one quick job", clock - ms <= Grinding.SLICE_MS + 1, clock - ms)

_G.debugprofilestop = nil

suite.done()

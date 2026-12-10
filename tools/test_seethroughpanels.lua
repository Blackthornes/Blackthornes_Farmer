-- See-through for the other panels (UI/SeeThrough.lua, the owner asked
-- 2026-10-16): the goals panel, Where to farm, the rank-up board, the run
-- recap and the XP bar, and the loot feed (2026-10-19).
--
-- What matters: each is off unless picked, so it looks as it always has;
-- each has its own saved key; picked, its dark glass thins to the level and
-- the mouse brings it back; a row made later follows; a shadow a word
-- already had is put back when it is turned off; and the command and
-- Settings write the same keys.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("seethroughpanels")

local ns = env.Load({ ui = true })
-- Boxed picked: these checks are of the boxed look (borderless is
-- the Zone Board's and mini panel's own, tools/test_borderlesspanels.lua).
ns.db.panelStyle = "boxed"
local SeeThrough = ns.SeeThrough

-- The loot feed starts at Some (it is new and off until ticked); the
-- checks below start every panel from off.
suite.check("the loot feed starts at Some", SeeThrough:Level("lootfeed") == 1)
ns.db.lootFeedSeeThrough = 0

ns.GoalsUI:Build()
ns.GoalsUI:BuildSpots()
ns.RankUpUI:Build()
ns.RecapUI:Build()
ns.XPBarUI:Build()
ns.LootFeed:Build()
ns.RouteWindow:Build()
ns.ZoneBoardUI:Build()
ns.LevelUpMini:Build()

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end
local function Settle() ns.Motion:FinishAll() end

local function Track(id)
    for _, part in ipairs(SeeThrough.states[id].parts) do
        local texture = part.texture
        if not rawget(texture, "_tracked") then
            texture._tracked = true
            texture.SetAlpha = function(self, value) self._alpha = value end
        end
    end
end

local function AllAt(id, shown)
    for _, part in ipairs(SeeThrough.states[id].parts) do
        if not Near(part.texture._alpha, math.max(shown, part.floor)) then return false end
    end
    return true
end

local over = {}
for _, id in ipairs(SeeThrough.ORDER) do
    local state = SeeThrough.states[id]
    suite.check(id .. " is handed over", state and state.frame and state.watch, id)
    suite.check(id .. " has glass", state and #state.parts >= 1, id)
    suite.check(id .. " is off unless picked", SeeThrough:Level(id) == 0
        and ns.db[SeeThrough.PANELS[id].key] == 0, id)
    suite.check(id .. "'s watcher sleeps while off", state.watch:GetScript("OnUpdate") == nil, id)
    state.frame.IsMouseOver = function() return over[id] == true end
end

-- Each key is its own.
local keys = {}
for _, id in ipairs(SeeThrough.ORDER) do keys[SeeThrough.PANELS[id].key] = true end
suite.check("nine keys of their own", (function()
    local n = 0
    for _ in pairs(keys) do n = n + 1 end
    return n == 9 and not keys.trackerSeeThrough
end)())

for _, id in ipairs(SeeThrough.ORDER) do
    Track(id)
    SeeThrough:Set(id, 2)
    Settle()
    local keep = SeeThrough.LEVELS[2]
    suite.check(id .. ": More thins its glass", AllAt(id, keep), id)
    suite.check(id .. ": the watcher runs", SeeThrough.states[id].watch:GetScript("OnUpdate") ~= nil, id)

    local watch = SeeThrough.states[id].watch
    over[id] = true
    watch:GetScript("OnUpdate")(watch, 1)
    Settle()
    suite.check(id .. ": the mouse brings the glass back", AllAt(id, 1), id)
    over[id] = false
    watch:GetScript("OnUpdate")(watch, 1)
    Settle()
    suite.check(id .. ": and it goes again", AllAt(id, keep), id)
end

-- Only the panel picked changes.
SeeThrough:Set("goals", 0)
suite.check("turning one off leaves the others", SeeThrough:On("places") and not SeeThrough:On("goals"))
suite.check("off, its glass is solid", AllAt("goals", 1))
suite.check("and its watcher sleeps", SeeThrough.states.goals.watch:GetScript("OnUpdate") == nil)

-- A row made later starts see-through.
SeeThrough:Set("rankup", 3)
Settle()
local row = ns.RankUpUI:Row(40)
local found
for _, part in ipairs(SeeThrough.states.rankup.parts) do
    if part.texture == row.active then found = part end
end
suite.check("a new rank-up row is glass too", found ~= nil)
suite.check("its gold keeps a floor", found and found.floor > SeeThrough.LEVELS[3])

local card = ns.GoalsUI:Card(40)
local cardGlass = false
for _, part in ipairs(SeeThrough.states.goals.parts) do
    if part.texture == card.band then cardGlass = true end
end
suite.check("a new goal card is glass too", cardGlass)

-- A word's own shadow comes back when it is turned off.
local label = {}
label.GetObjectType = function() return "FontString" end
label.GetShadowOffset = function() return 2, -2 end
label.GetShadowColor = function() return 0, 0, 0, 0.9 end
label.SetShadowColor = function(self, r, g, b, a) self.color = { r, g, b, a } end
label.SetShadowOffset = function(self, x, y) self.offset = { x, y } end
local holder = { GetRegions = function() return label end }
SeeThrough.ShadeAll(holder, true)
suite.check("words get a black shadow", label.offset[1] == 1 and label.offset[2] == -1)
SeeThrough.ShadeAll(holder, false)
suite.check("and get their own back after", label.offset[1] == 2 and label.offset[2] == -2
    and Near(label.color[4], 0.9))

-- A level not on the list is refused.
suite.check("a level not on the list is refused", SeeThrough:Set("recap", 9) == false)
suite.check("a panel not on the list is refused", SeeThrough:Set("nope", 1) == false)

-- The command: "transparent" is the word players see; "seethrough" still works.
ns.HandleSlash("transparent goals more")
suite.check("/farm transparent goals more", ns.db.goalsSeeThrough == 2)
ns.HandleSlash("transparent goals off")
suite.check("/farm transparent goals off", ns.db.goalsSeeThrough == 0)
local listed = {}
for _, name in ipairs(ns.commandOrder) do listed[name] = true end
suite.check("help lists transparent, not the old word", listed.transparent and not listed.seethrough)
ns.HandleSlash("seethrough xpbar most")
suite.check("/farm seethrough xpbar most", ns.db.xpBarSeeThrough == 3)
ns.HandleSlash("seethrough xpbar off")
suite.check("/farm seethrough xpbar off", ns.db.xpBarSeeThrough == 0)
SeeThrough:Set("recap", 0)
ns.HandleSlash("seethrough recap")
suite.check("alone it turns it on at More", ns.db.recapSeeThrough == 2)
ns.HandleSlash("seethrough recap")
suite.check("and off again", ns.db.recapSeeThrough == 0)
ns.HandleSlash("seethrough places some")
suite.check("/farm seethrough places some", ns.db.goalSpotsSeeThrough == 1)
ns.HandleSlash("seethrough places nonsense")
suite.check("a word it doesn't know changes nothing", ns.db.goalSpotsSeeThrough == 1)

-- Settings writes the same keys.
-- Each line of the Panels table holds its see-through pick.
local function SeePick(label)
    local _, line = env.SettingsControl(ns, "farmer", "panels", label)
    for _, frame in ipairs(env.Descendants(line)) do
        if rawget(frame, "SetValue") and rawget(frame, "value") ~= nil and not rawget(frame, "isSwitch") then return frame end
    end
end
for label, id in pairs({ ["Goals"] = "goals", ["Where to Farm"] = "places",
    ["Top 15"] = "rankup", ["Run Recap"] = "recap", ["XP Bar"] = "xpbar",
    ["Loot Feed"] = "lootfeed", ["Route"] = "route", ["Zone Board"] = "zoneboard",
    ["Grind to 60"] = "levelup" }) do
    local pick = SeePick(label)
    suite.check(label .. " is on the page", pick ~= nil, label)
    if pick then
        pick:SetValue(3)
        suite.check(label .. " writes " .. id, SeeThrough:Level(id) == 3, label)
        pick:SetValue(0)
        suite.check(label .. " turns it off", SeeThrough:Level(id) == 0, label)
    end
end
-- The XP bar thins as a whole, not only its well; its gold keeps enough
-- to read.
local xp = ns.XPBarUI
local fillPart, bandPart
for _, part in ipairs(SeeThrough.states.xpbar.parts) do
    if part.texture == xp.fill then fillPart = part end
    if part.texture == xp.rested then bandPart = part end
end
suite.check("the XP bar's gold is glass", fillPart ~= nil and Near(fillPart.floor, xp.GOLD_FLOOR))
suite.check("and so are its bands", bandPart ~= nil)
Track("xpbar")
SeeThrough:Set("xpbar", 3)
Settle()
suite.check("at Most the gold thins but stays readable", Near(xp.fill._alpha, xp.GOLD_FLOOR)
    and Near(xp.rested._alpha, SeeThrough.LEVELS[3]))
SeeThrough:Set("xpbar", 0)
Settle()
suite.check("off puts the bar back", Near(xp.fill._alpha, 1) and Near(xp.rested._alpha, 1))

-- The Kills & Loot line is one pick over its two keys.
local trackerSee = SeePick("Kills & Loot")
trackerSee:SetValue(3)
suite.check("Kills & Loot Most turns it on", ns.db.trackerSeeThrough == true
    and ns.db.trackerSeeThroughLevel == 3)
trackerSee:SetValue(0)
suite.check("Off turns it off and keeps the level", ns.db.trackerSeeThrough == false
    and ns.db.trackerSeeThroughLevel == 3)
trackerSee:SetValue(1)
suite.check("Some turns it on again", ns.db.trackerSeeThrough == true
    and ns.db.trackerSeeThroughLevel == 1)
trackerSee:SetValue(0)
ns.SettingsUI:Hide()

-- The Zone Board (the owner asked 2026-11-18): the window's glass and
-- every row thin out and the gold edge stays. The hunt lives in the board
-- now, so there is no hunt panel to clear.
do
    local board = ns.ZoneBoardUI
    local rowGlass, edgeGlass = false, false
    for _, part in ipairs(SeeThrough.states.zoneboard.parts) do
        if part.texture == board.rows[1].stripe then rowGlass = true end
        if part.texture == board.rows[1].edge then edgeGlass = true end
    end
    suite.check("a Zone Board row is glass", rowGlass)
    suite.check("its gold edge is left alone", not edgeGlass)
    Track("zoneboard")
    ns.HandleSlash("transparent zoneboard most")
    Settle()
    suite.check("/farm transparent zoneboard most", ns.db.zoneBoardSeeThrough == 3
        and AllAt("zoneboard", SeeThrough.LEVELS[3]))
    ns.HandleSlash("transparent zoneboard off")
    Settle()
    suite.check("off puts the Zone Board back", ns.db.zoneBoardSeeThrough == 0 and AllAt("zoneboard", 1))
    suite.check("no hunt panel any more", SeeThrough.PANELS.hunt == nil)
end

-- The Level Up mini panel (2026-12-05): its glass and rows thin out, the
-- round button flips Off and the last level (More unless picked), and the
-- command writes the same key.
do
    local mini = ns.LevelUpMini
    local rowGlass = false
    for _, part in ipairs(SeeThrough.states.levelup.parts) do
        if part.texture == mini.rows[1].stripe then rowGlass = true end
    end
    suite.check("a mini panel row is glass", rowGlass)
    suite.check("off by default", ns.db.levelUpMiniSeeThrough == 0)
    mini:FlipSeeThrough()
    suite.check("the round button turns it on at More", ns.db.levelUpMiniSeeThrough == 2)
    ns.HandleSlash("transparent levelup most")
    suite.check("/farm transparent levelup most", ns.db.levelUpMiniSeeThrough == 3)
    mini:FlipSeeThrough()
    suite.check("the round button turns it off", ns.db.levelUpMiniSeeThrough == 0)
    mini:FlipSeeThrough()
    suite.check("and back to the last level", ns.db.levelUpMiniSeeThrough == 3)
    ns.HandleSlash("transparent levelup off")
    suite.check("/farm transparent levelup off", ns.db.levelUpMiniSeeThrough == 0)
end

-- The Zone Board's round See-Through button (the owner, 2026-12-10), as the
-- mini panel has it: left of the lock gem, Off or back to the last level,
-- and it follows the command.
do
    local board = ns.ZoneBoardUI
    local round = board.seeRound
    suite.check("the Zone Board has the round button", round ~= nil)
    local point, rel = round:GetPoint(1)
    suite.check("left of its lock gem", point == "RIGHT" and rel == (board.lockGem or board.foldGem))
    local listed = false
    for _, piece in ipairs(board:HoverButtons()) do if piece == round then listed = true end end
    suite.check("it shows with the other hover buttons", listed)
    ns.db.zoneBoardSeeThrough = 0
    round:GetScript("OnClick")(round)
    suite.check("a click turns it on at More", ns.db.zoneBoardSeeThrough == 2)
    suite.check("its gold brightens", round.half:GetAlpha() == 1)
    ns.HandleSlash("transparent zoneboard most")
    round:GetScript("OnClick")(round)
    suite.check("a click turns it off", ns.db.zoneBoardSeeThrough == 0 and round.half:GetAlpha() < 1)
    round:GetScript("OnClick")(round)
    suite.check("and back to the last level", ns.db.zoneBoardSeeThrough == 3)
    ns.HandleSlash("transparent zoneboard off")
    suite.check("the command dims it", round.half:GetAlpha() < 1)
    ns.HandleSlash("transparent levelup some")
    suite.check("the mini panel's button follows the command", ns.LevelUpMini.round.half:GetAlpha() == 1)
    ns.HandleSlash("transparent levelup off")
    suite.check("and goes dim when it is off", ns.LevelUpMini.round.half:GetAlpha() < 1)
end

suite.done()

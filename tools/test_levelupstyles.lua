-- Grind styles on Grind to 60 (the owner said "Build all four", 2026-12-07,
-- with the words in the mockup).
--
-- What must hold:
--   1. New Mobs First is the default and today's order. The choice is a new
--      key, `levelUpStyle` (nil = New Mobs First), never an old Grind to 60
--      name. A style you pick starts the lead line over with no Move On.
--   2. Gold Per Hour (was Most Gold, still saved as "gold"): no measuring step; gold an hour = Per Kill x kills an
--      hour. A mob under 20 kills is worth Rankings' estimate plus the coin
--      your kills gave for mobs of its level, marked as a guess. With no
--      price known it says to open the auction house.
--   3. Fastest Leveling: XP an hour. XP a kill from your own kills (rested
--      and group bonus left out), else worked out from the levels.
--   4. Easy Kills: your level and under, shortest Kill Time, then nearest.
--   5. Kills an hour: your pace on the mob, else Kill Time plus your usual
--      gap, else your pace on mobs of that level, else your pace overall.
--   2b. Gold Per Kill (the owner asked for it, 2026-12-07): ranked by Per
--      Kill alone, measured and worked out alike, the guess keeps its "~".
--   6. Move On in Gold Per Hour, Gold Per Kill and Fastest Leveling waits
--      for 15% better.
--   7. The tab's "Grind Style:" menu and the mini panel's menu set the same
--      choice; the columns and the mini rows follow the style.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupstyles")
local check = suite.check

local ns = env.Load({ ui = true })
-- Show More open: these checks are of the mini panel's rows
-- (only the lead shows until then, tools/test_levelupminimore.lua).
ns.db.levelUpMiniOpen = true
local L = ns.L
local LevelUp, Tracker = ns.LevelUp, ns.Tracker

local ZONE = "Stylewood Vale"
env.world.zone = ZONE
local LEVEL = 20
_G.UnitLevel = function(unit)
    if unit == "target" then return env.world.target and env.world.target.level or 0 end
    return LEVEL
end

local function Mob(item, id, name, low, high, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = ZONE, location = "Here", minLevel = low, maxLevel = high,
            chance = 10, coords = coords, provenance = "forever" } } })
end
Mob("St Pelt", 99401, "St Wolf", 18, 19, { 40, 30 })
Mob("St Silk", 99402, "St Spider", 20, 21, { 60, 70 })
Mob("St Claw", 99403, "St Bear", 21, 22, { 50, 50 })

local YARDS = { ["St Wolf"] = 300, ["St Spider"] = 120, ["St Bear"] = 500 }
LevelUp.Measure = function(row) return YARDS[row.name], YARDS[row.name] and math.pi or nil end

local serial = 0
local function Kill(mob, count)
    for _ = 1, count do
        serial = serial + 1
        env.world.zone = ZONE
        env.world.target = { name = mob, level = LEVEL, dead = true, guid = "ST-" .. serial }
        env.world.loot = { { name = "12 Copper", money = true } }
        Tracker:OnLoot()
    end
end
local function Names(rows)
    local out = {}
    for _, row in ipairs(rows or {}) do out[#out + 1] = row.name end
    return table.concat(out, ",")
end
local function Find(rows, name)
    for _, row in ipairs(rows or {}) do if row.name == name then return row end end
end
local function Fresh() LevelUp.kept = nil; return LevelUp:View(true) end

Kill("St Wolf", 20)
Kill("St Bear", 20)

-- What the numbers come from, set by hand.
local WORTH = { ["St Wolf"] = 100, ["St Bear"] = 150 }
LevelUp.PerKill = function(key) return WORTH[key] end
LevelUp.perKills = {}
local ESTIMATE = { ["St Spider"] = 60 }
local realEntry = ns.Rankings.Entry
-- Rankings' estimate has the coin of mobs its level in it (Rankings.CoinNear,
-- tools/test_rankingscoin.lua), as the real one does.
ns.Rankings.Entry = function(_, name)
    if ESTIMATE[name] then
        return { group = "estimate", value = ESTIMATE[name] + (ns.Rankings.CoinNear(20, 21) or 0) }
    end
    return nil
end
local asked = 0
local countedEntry = ns.Rankings.Entry
ns.Rankings.Entry = function(...) asked = asked + 1; return countedEntry(...) end
local OWN = { ["St Wolf"] = 20, ["St Bear"] = 40 }
local PACE = 25
ns.Stats.SecondsPerKill = function(_, name)
    if OWN[name] then return OWN[name], true end
    if PACE then return PACE, false end
    return nil
end
local KT = {}
ns.KillTime.Seconds = function(_, key) return KT[key] end
local COIN = { [20] = { 400, 10 } }   -- 40 copper a kill at level 20
LevelUp.ByLevel = function() return { coin = COIN, pace = {} } end

-- 1. New Mobs First, the default -------------------------------------------
check("New Mobs First is the default", LevelUp.Style() == "newmobs" and ns.db.levelUpStyle == nil)
local view = Fresh()
check("the view is ready", view.state == "ready", view.state)
check("today's order: still to measure first", Names(view.rows) == "St Spider,St Bear,St Wolf", Names(view.rows))
check("no per hour numbers in New Mobs First", view.rows[1].value == nil and view.rows[1].perHour == nil)
check("the key is a new name", not ("levelUpStyle"):find("^grindTo60") and not ("levelUpStyle"):find("^grindPlan"))
check("an unknown style is refused", LevelUp:SetStyle("fastest") == false and ns.db.levelUpStyle == nil)

-- 2. Gold Per Hour (was Most Gold) -------------------------------------------------------------
local printed = {}
local realPrint = ns.Print
ns.Print = function(text) printed[#printed + 1] = text end
check("Gold Per Hour is saved", LevelUp:SetStyle("gold") and ns.db.levelUpStyle == "gold")
view = LevelUp:View(true)
check("by gold an hour: measured and estimates in one list", Names(view.rows) == "St Wolf,St Spider,St Bear",
    Names(view.rows))
local wolf, spider, bear = Find(view.rows, "St Wolf"), Find(view.rows, "St Spider"), Find(view.rows, "St Bear")
check("gold an hour is Per Kill x kills an hour", wolf.perHour == 100 * 3600 / 20 and not wolf.hourGuess,
    tostring(wolf.perHour))
check("an estimate adds the coin of mobs its level", spider.perKill == 100 and spider.perKillGuess == true,
    tostring(spider.perKill))
check("and runs at your pace overall, a guess", spider.seconds == PACE and spider.hourGuess == true)
check("its Kill Time is your pace less the usual gap", spider.killTimeGuess == PACE - LevelUp.GAP)
check("every ranked row has a number", wolf.rank == 1 and spider.rank == 2 and bear.rank == 3)
check("picking a style says no Move On", view.mode == "kill" and #printed == 0)
check("the lead is the first by the style", view.lead.name == "St Wolf")
asked = 0
LevelUp:Killed("St Wolf", ZONE)
LevelUp:View(true)
check("a kill asks Rankings again only for what moved", asked == 0, asked)
check("the guess shows a ~", ns.LevelUpView.PerKillText(spider):sub(1, 1) == "~"
    and ns.LevelUpView.HourText(spider, "gold"):sub(1, 1) == "~")

-- 6. Move On waits for 15% better.
OWN["St Wolf"] = 27.7          -- 13,000 an hour; the spider's 14,400 is only 11% more
view = Fresh()
check("11% better is not enough", view.lead.name == "St Wolf" and view.mode == "kill",
    Names(view.rows) .. " " .. tostring(view.mode))
ESTIMATE["St Spider"] = 80     -- 120 a kill, 17,280 an hour: 33% more
LevelUp.perKills = {}          -- a new price clears it (LevelUp.Prices)
view = Fresh()
check("15% better says Move On", view.mode == "move" and view.lead.name == "St Spider",
    tostring(view.mode) .. " " .. tostring(view.lead and view.lead.name))
check("Beats is 15%", LevelUp.Beats({ value = 115 }, { value = 100 })
    and not LevelUp.Beats({ value = 114 }, { value = 100 }))
LevelUp.moveOn, LevelUp.current = nil, nil

-- No price known anywhere: coin alone can't rank, so it asks for a scan.
local savedWorth, savedEstimate = WORTH, ESTIMATE
WORTH, ESTIMATE = {}, {}
LevelUp.perKills = {}   -- a price change clears it (LevelUp.Prices)
view = Fresh()
check("no prices yet", view.state == "noprices" and view.lead == nil, view.state)
check("and says to open the auction house",
    ns.LevelUpView.EmptyText(view) == L["No prices yet. Open the auction house once."])
WORTH, ESTIMATE = savedWorth, savedEstimate
LevelUp.perKills = {}

-- 2b. Gold Per Kill ----------------------------------------------------------
LevelUp.moveOn, LevelUp.current = nil, nil
check("Gold Per Kill is saved", LevelUp:SetStyle("goldkill") and ns.db.levelUpStyle == "goldkill")
view = Fresh()
wolf, spider = Find(view.rows, "St Wolf"), Find(view.rows, "St Spider")
bear = Find(view.rows, "St Bear")
check("ranked by Per Kill alone", Names(view.rows) == "St Bear,St Spider,St Wolf"
    and bear.perKill > spider.perKill and spider.perKill > wolf.perKill, Names(view.rows))
check("the number it ranks by is Per Kill", spider.value == spider.perKill and wolf.value == 100,
    tostring(wolf.value))
check("a worked out Per Kill counts, with its ~", spider.perKillGuess == true
    and ns.LevelUpView.StyleValue(spider, "goldkill"):sub(1, 1) == "~")
check("a measured one shows plain", ns.LevelUpView.StyleValue(wolf, "goldkill") == ns.LevelUpView.PerKillText(wolf)
    and ns.LevelUpView.StyleValue(wolf, "goldkill"):sub(1, 1) ~= "~")
check("no measuring step: every row with a Per Kill has a number", bear.rank == 1 and spider.rank == 2 and wolf.rank == 3)
check("Move On waits for 15% here too", LevelUp.MoveOnWanted("goldkill", { value = 100 }, { value = 114 }) == false
    and LevelUp.MoveOnWanted("goldkill", { value = 100 }, { value = 115 }) == true)
WORTH, ESTIMATE = {}, {}
LevelUp.perKills = {}
view = Fresh()
check("no prices yet here too", view.state == "noprices", view.state)
WORTH, ESTIMATE = savedWorth, savedEstimate
LevelUp.perKills = {}
ns.db.levelUpStyle = "gold"
check("a save on Most Gold reads as Gold Per Hour", LevelUp.Style() == "gold"
    and ns.LevelUpView.StyleOptions()[2].value == "gold"
    and ns.LevelUpView.StyleOptions()[2].text == L["Gold Per Hour"])
LevelUp.moveOn, LevelUp.current = nil, nil

-- 3. Fastest Leveling --------------------------------------------------------
OWN["St Wolf"] = 20
local XP = ns.XP
check("the bonus in a kill's line", XP.Bonus("St Wolf dies, you gain 238 experience. (+119 exp Rested bonus)") == 119
    and XP.Bonus("St Wolf dies, you gain 119 experience.") == 0)
XP.session = XP.session or { kills = 0, killXP = 0 }
XP.mobs = {}
for _ = 1, 3 do XP:Killed("St Bear", 400, 200) end
check("a kill's own XP is kept without the rested bonus", XP.mobs["St Bear"].base == 600
    and XP.mobs["St Bear"].baseKills == 3)
check("Fastest Leveling is saved", LevelUp:SetStyle("xp") and ns.db.levelUpStyle == "xp")
view = LevelUp:View(true)
wolf, spider, bear = Find(view.rows, "St Wolf"), Find(view.rows, "St Spider"), Find(view.rows, "St Bear")
check("XP a kill from your own kills", bear.xpKill == 200 and bear.xpGuess == false, tostring(bear.xpKill))
check("else worked out from the levels", spider.xpKill == 145 and spider.xpGuess == true
    and wolf.xpKill == LevelUp.XPGuess(18, 20), tostring(spider.xpKill))
check("a mob over you gives more", LevelUp.XPGuess(22, 20) > LevelUp.XPGuess(20, 20)
    and LevelUp.XPGuess(10, 20) == 0)
check("by XP an hour", Names(view.rows) == "St Wolf,St Spider,St Bear", Names(view.rows))
check("the lead's number says XP", ns.LevelUpView.HourText(wolf, "xp") == "~" .. L.Format("%s XP", XP.Comma(wolf.xpHour)))
check("a seen number has no ~", ns.LevelUpView.HourText(bear, "xp") == L.Format("%s XP", XP.Comma(bear.xpHour)))

-- 4. Easy Kills ----------------------------------------------------------------
check("Easy Kills is saved", LevelUp:SetStyle("easy") and ns.db.levelUpStyle == "easy")
KT["St Wolf"] = 12
view = LevelUp:View(true)
check("your level and under only", view.high == LEVEL and Find(view.rows, "St Bear") == nil, Names(view.rows))
check("shortest Kill Time first", Names(view.rows) == "St Wolf,St Spider", Names(view.rows))
KT["St Wolf"] = 15
view = Fresh()
check("the same Kill Time: nearest first", Names(view.rows) == "St Spider,St Wolf", Names(view.rows))
check("only a level up moves you on", view.mode == "kill" and view.lead.name == "St Wolf")

-- 5. Kills an hour --------------------------------------------------------------
local ctx = { gap = 8, byLevel = { pace = { [30] = { 900, 30 } } }, pace = 25 }
local seconds, guess = LevelUp.KillSeconds({ name = "St Wolf" }, nil, ctx)
check("your pace on the mob first", seconds == 20 and guess == false)
seconds, guess = LevelUp.KillSeconds({ name = "Nobody", minLevel = 30 }, 14, ctx)
check("then Kill Time plus your gap", seconds == 22 and guess == false)
seconds, guess = LevelUp.KillSeconds({ name = "Nobody", minLevel = 30, maxLevel = 31 }, nil, ctx)
check("then your pace on mobs of that level", seconds == 30 and guess == true, tostring(seconds))
seconds, guess = LevelUp.KillSeconds({ name = "Nobody", minLevel = 50 }, nil, ctx)
check("then your pace overall", seconds == 25 and guess == true)
PACE = nil
seconds = LevelUp.KillSeconds({ name = "Nobody", minLevel = 50 }, nil, { byLevel = {} })
check("then a plain guess", seconds == LevelUp.GUESS_SECONDS)
PACE = 25

-- 7. The menus, the columns and the mini panel -----------------------------------
LevelUp:SetStyle("newmobs")
local Grinding = ns.GrindingUI
ns.UI:ShowTab("grind")
ns.Grinding:SetGives("levelup")
local ok, err = pcall(function() Grinding:Render(true) end)
check("the Grind tab draws", ok, err)
check("Grind Style: sits on the top row", Grinding.styleMenu:IsShown() and Grinding.styleLabel:IsShown()
    and Grinding.styleLabel:GetText() == L["Grind Style:"])
check("it shows the saved style", Grinding.styleMenu:GetValue() == "newmobs")
local View = ns.LevelUpView
check("New Mobs First keeps today's columns", View.headingLabels.perkill:IsShown()
    and not View.headingLabels.perhour:IsShown() and not View.headingLabels.killtime:IsShown())
Grinding.styleMenu:Toggle()
local entry = Grinding.styleMenu.entries[2]
check("the menu lists the five styles", #Grinding.styleMenu.entries == 5 and entry.option.text == L["Gold Per Hour"]
    and Grinding.styleMenu.entries[3].option.text == L["Gold Per Kill"])
check("each with its hover", entry.option.tip == L["Sends you to the mob that earns the most gold in an hour."])
entry:GetScript("OnClick")(entry)
check("picking from the menu sets the style", ns.db.levelUpStyle == "gold")
View:Draw()
check("Gold Per Hour's columns", View.headingLabels.perhour:IsShown() and View.headingLabels.killtime:IsShown()
    and View.headingLabels.perkill:IsShown() and not View.headingLabels.xpkill:IsShown())
check("the lead says Per Hour:", View.lead.statKey:GetText() == L["Per Hour:"])
local shown = View.list.rows and View.list.rows[1]
check("a row shows its gold an hour", shown and shown.hour:IsShown() and shown.hour:GetText() ~= "--")
Grinding.styleMenu:Toggle()
local killEntry = Grinding.styleMenu.entries[3]
check("Gold Per Kill has its hover", killEntry.option.tip == L["Sends you to the mob worth the most gold a kill."])
killEntry:GetScript("OnClick")(killEntry)
View:Draw()
check("Gold Per Kill's columns", View.headingLabels.perkill:IsShown() and not View.headingLabels.perhour:IsShown()
    and not View.headingLabels.xpkill:IsShown())
check("the lead says Per Kill:", View.lead.statKey:GetText() == L["Per Kill:"])
LevelUp:SetStyle("gold")
View:Draw()

LevelUp:SetMini(true)
local Mini = ns.LevelUpMini
-- (The test game starts frames hidden; the real one shows a new frame.)
check("the mini panel has the menu", Mini.style ~= nil and Mini.style:GetValue() == "gold")
local row = Mini.rows[1]
check("its rows show gold an hour", row:IsShown()
    and row.value:GetText() == View.HourText(row.data, "gold"), row.value:GetText())
Mini.style:Toggle()
local xpEntry = Mini.style.entries[4]
xpEntry:GetScript("OnClick")(xpEntry)
check("the mini menu sets the same choice", ns.db.levelUpStyle == "xp" and Grinding.styleMenu:GetValue() == "xp")
row = Mini.rows[1]
check("and its rows follow", row.value:GetText() == View.HourText(row.data, "xp"), row.value:GetText())
View:Draw()
check("Fastest Leveling's columns", View.headingLabels.xphour:IsShown() and View.headingLabels.xpkill:IsShown()
    and not View.headingLabels.perkill:IsShown())
LevelUp:SetStyle("goldkill")
row = Mini.rows[1]
check("Gold Per Kill rows show Per Kill", row.value:GetText() == View.PerKillText(row.data), row.value:GetText())
LevelUp:SetStyle("easy")
row = Mini.rows[1]
check("Easy Kills shows Kill Time", row.value:GetText() == View.KillTimeText(row.data), row.value:GetText())
LevelUp:SetStyle("newmobs")
check("back to New Mobs First clears the key", ns.db.levelUpStyle == nil)

ns.Print = realPrint
ns.Rankings.Entry = realEntry
suite.done()

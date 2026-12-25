-- The XP bar (Logic/XP.lua, UI/XPBar.lua).
--
-- What matters: XP gained is counted across a level-up; a kill's chat line
-- gives the mob and its XP, and from it how many more kills finish the
-- level; finished quests in the log add up, and when they cover the rest of
-- the level the bar says so; the cap is the client's, else 60; a tenth of
-- the level crossed chimes once, and not when the chime is off; the time a
-- level took is kept by GUID and a fast one is cheered; the bar hides at the
-- cap and when turned off; the game's bar is made see-through, never
-- hidden, and put back; a /reload goes on with the session; and the command
-- writes the same keys as Settings.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("xpbar")

local now, clock = 1000, 50000
local realTime = _G.time

-- The player's XP, as the client gives it.
local player = { level = 20, xp = 1000, max = 23200, rested = 0 }
local function Client()
    _G.UnitLevel = function(unit)
        if unit == "player" then return player.level end
        return env.world.target and env.world.target.level or 0
    end
    _G.UnitXP = function() return player.xp end
    _G.UnitXPMax = function() return player.max end
    _G.GetXPExhaustion = function() return player.rested > 0 and player.rested or nil end
    _G.GetMaxLevelForPlayerExpansion = nil
    _G.GetMaxPlayerLevel = nil
    _G.MAX_PLAYER_LEVEL = nil
    _G.IsXPUserDisabled = nil
    _G.RequestTimePlayed = nil
    _G.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
    _G.C_QuestLog = nil
end

local ns = env.Load({ ui = true })
Client()
_G.GetTime = function() return now end
_G.time = function() return clock end
local XP, Bar = ns.XP, ns.XPBarUI

-- Off unless ticked (2026-10-15).
suite.check("the bar is off by default", ns.db.xpBar == nil and not Bar.On())
ns.db.xpBar = true

local sounds = {}
_G.PlaySoundFile = function(path) sounds[#sounds + 1] = path; return true end

env.Enable(ns)
local handler = _G.BlackthornesFarmerEventFrame:GetScript("OnEvent")
local function Fire(event, ...) handler(_G.BlackthornesFarmerEventFrame, event, ...) end
local run = SlashCmdList["BLACKTHORNESFARMER"]

local function Chimes()
    local count = 0
    for _, path in ipairs(sounds) do
        if path:find("xp%-tick") then count = count + 1 end
    end
    return count
end

--------------------------------------------------------------------------------
-- The cap
--------------------------------------------------------------------------------

suite.check("the cap is 60 when the client will not say", XP.MaxLevel() == 60, XP.MaxLevel())
_G.GetMaxPlayerLevel = function() return 30 end
suite.check("the client's cap wins", XP.MaxLevel() == 30, XP.MaxLevel())
_G.GetMaxLevelForPlayerExpansion = function() error("secret") end
suite.check("a cap that raises falls through", XP.MaxLevel() == 30, XP.MaxLevel())
_G.GetMaxPlayerLevel = nil
_G.GetMaxLevelForPlayerExpansion = nil
_G.MAX_PLAYER_LEVEL = 60
suite.check("the game's constant counts too", XP.MaxLevel() == 60, XP.MaxLevel())

--------------------------------------------------------------------------------
-- Start and gains
--------------------------------------------------------------------------------

Fire("PLAYER_ENTERING_WORLD")
suite.check("XP starts at login", XP.started == true)
suite.check("the bar shows", Bar.frame ~= nil and Bar.frame:IsShown())
suite.check("it has a session", XP.session and XP.session.gained == 0)

player.xp = 1500
Fire("PLAYER_XP_UPDATE", "player")
suite.check("XP gained is counted", XP.session.gained == 500, XP.session.gained)

-- 2320 is a tenth of 23200; crossing it chimes once.
player.xp = 2400
Fire("PLAYER_XP_UPDATE", "player")
suite.check("a tenth crossed chimes", Chimes() == 1, Chimes())
player.xp = 2500
Fire("PLAYER_XP_UPDATE", "player")
suite.check("no second chime inside the same tenth", Chimes() == 1, Chimes())

run("xpbar chime off")
suite.check("the chime command writes the setting", ns.db.xpBarChime == false)
player.xp = 4700
Fire("PLAYER_XP_UPDATE", "player")
suite.check("no chime while it is off", Chimes() == 1, Chimes())
run("xpbar chime on")
suite.check("the chime is on again", Bar.ChimeOn())

--------------------------------------------------------------------------------
-- Kills
--------------------------------------------------------------------------------

local name, amount = XP.ParseKill("Dalaran Apprentice dies, you gain 300 experience.")
suite.check("a kill line gives the mob", name == "Dalaran Apprentice", name)
suite.check("and its XP", amount == 300, amount)
local _, big = XP.ParseKill("Ogre dies, you gain 1,250 experience.")
suite.check("a number with a comma reads whole", big == 1250, big)
suite.check("another line gives nothing", XP.ParseKill("You receive loot: Linen Cloth.") == nil)

-- A client in another language swaps the order.
_G.COMBATLOG_XPGAIN_FIRSTPERSON = "Ihr erhaltet %2$d Erfahrung, weil %1$s stirbt."
local swapped, swappedXP = XP.ParseKill("Ihr erhaltet 120 Erfahrung, weil Gnoll stirbt.")
suite.check("a translated line in another order", swapped == "Gnoll" and swappedXP == 120,
    tostring(swapped) .. " " .. tostring(swappedXP))
_G.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."

for _ = 1, 3 do
    now = now + 20
    Fire("CHAT_MSG_COMBAT_XP_GAIN", "Dalaran Apprentice dies, you gain 300 experience.")
end
local summary = XP:Summary()
suite.check("kills are counted", XP.session.kills == 3, XP.session.kills)
suite.check("the mob's XP each", summary.mob and summary.mob.each == 300, summary.mob and summary.mob.each)
local left = player.max - player.xp
suite.check("kills to finish the level", summary.mob.kills == math.ceil(left / 300), summary.mob.kills)
suite.check("a streak of three", summary.streak and summary.streak.count == 3)
now = now + XP.STREAK_GAP + 1
suite.check("the streak ends after a pause", XP:Streak() == nil)

--------------------------------------------------------------------------------
-- Quests
--------------------------------------------------------------------------------

local log = {
    { questID = 11, title = "Done One", done = true, xp = 4000 },
    { questID = 12, title = "Done Two", done = true, xp = 3000 },
    { questID = 13, title = "Half Way", xp = 2000, have = 4, need = 8 },
    { isHeader = true, title = "Silverpine Forest" },
}
_G.C_QuestLog = {
    GetNumQuestLogEntries = function() return #log end,
    GetInfo = function(index) return log[index] end,
    IsComplete = function(id)
        for _, quest in ipairs(log) do if quest.questID == id then return quest.done == true end end
        return false
    end,
    GetQuestObjectives = function(id)
        for _, quest in ipairs(log) do
            if quest.questID == id and quest.need then
                return { { text = "Gnolls slain", numFulfilled = quest.have, numRequired = quest.need } }
            end
        end
        return {}
    end,
}
_G.GetQuestLogRewardXP = function(id)
    for _, quest in ipairs(log) do if quest.questID == id then return quest.xp end end
    return 0
end

Fire("QUEST_LOG_UPDATE")
summary = XP:Summary()
suite.check("finished quests add up", summary.readyXP == 7000, summary.readyXP)
suite.check("a quest under way is listed", #summary.near == 1 and summary.near[1].share == 0.5)
suite.check("not in reach yet", summary.inReach == false)
suite.check("kills after the hand-in", summary.mob.after == math.ceil((left - 7000) / 300), summary.mob.after)
suite.check("one quest partly done", summary.started == 1 and summary.startedXP == 2000, summary.started)

-- Every partly done quest is counted, though only the closest few are named;
-- one with nothing done yet is not.
for id = 21, 24 do
    log[#log + 1] = { questID = id, title = "More " .. id, xp = 100, have = 1, need = 4 }
end
log[#log + 1] = { questID = 25, title = "Not Begun", xp = 900, have = 0, need = 4 }
Fire("QUEST_LOG_UPDATE")
summary = XP:Summary()
suite.check("all partly done quests counted", summary.started == 5, summary.started)
suite.check("their XP added up", summary.startedXP == 2400, summary.startedXP)
suite.check("only a few named", #summary.near == XP.NEAR, #summary.near)
for _ = 1, 5 do table.remove(log) end

log[1].xp = 20000
Fire("QUEST_LOG_UPDATE")
summary = XP:Summary()
suite.check("the level is in reach", summary.inReach == true)
Bar:Refresh()
local topRight = Bar.labels.topRight:GetText() or ""
suite.check("the bar says to hand in", topRight:find("Hand in your quests to level up", 1, true) ~= nil, topRight)

Fire("QUEST_TURNED_IN", 11, 4000)
suite.check("a hand-in counts on the session", XP.session.quests == 1 and XP.session.questXP == 4000)

--------------------------------------------------------------------------------
-- Played time and levels
--------------------------------------------------------------------------------

Fire("TIME_PLAYED_MSG", 90000, 3000)
local total, level = XP:Played()
suite.check("played time read", total == 90000 and level == 3000, tostring(total) .. " " .. tostring(level))

-- One line over the bar (2026-12-04); the rest is on the hover card.
Bar:Refresh()
suite.check("no | on the bar", not (Bar.labels.bar:GetText() or ""):find("|  ", 1, true), Bar.labels.bar:GetText())
local status = Bar.StatusLine(XP:Summary())
local plainSub = ns.Util.StripColor(status.sub)
suite.check("the hover card leads with the level line", status.title == Bar.labels.bar:GetText())
suite.check("and has played time, this level and the session",
    plainSub:find("Played: ", 1, true) and plainSub:find("This Level: ", 1, true)
    and plainSub:find("This Session: ", 1, true), plainSub)

local guid = ns.Goals:Owner()
local record = ns.db.xpProgress[guid]
suite.check("kept by the character's GUID", type(record) == "table" and guid:find("^Player%-"), guid)
record.levels[17], record.levels[18], record.levels[19] = 4000, 5000, 6000

local cheered
local cheer = Bar.Cheer
Bar.Cheer = function(_, info) cheered = info end

now = now + 600
player.level, player.xp, player.max = 21, 200, 25200
Fire("PLAYER_XP_UPDATE", "player")
Fire("PLAYER_LEVEL_UP", 21, 0, 0, 1)
suite.check("the level's time is kept", record.levels[20] == 3600, record.levels[20])
suite.check("the cheer came", cheered and cheered.level == 21)
suite.check("the fastest level", cheered.since and cheered.since.fastest == true)
suite.check("21 is no milestone", cheered.milestone == false)
local _, onLevel = XP:Played()
suite.check("time on the new level starts at nought", onLevel == 0, onLevel)

suite.check("gains across a level count", XP.session.gained > 0)

-- A slow level after a run of fast ones says nothing; a level that beats
-- the last few but not one long ago names it.
local since = XP.FastestSince({ [10] = 500, [11] = 900, [12] = 950, [13] = 990, [14] = 800 }, 14)
suite.check("fastest since level 11", since and since.since == 11, since and since.since)
suite.check("a slow level says nothing", XP.FastestSince({ [10] = 500, [11] = 900 }, 11) == nil)

run("xpbar cheer off")
cheered = nil
Fire("PLAYER_LEVEL_UP", 22)
suite.check("no cheer while it is off", cheered == nil)
run("xpbar cheer on")
ns.db.xpBar = false
Fire("PLAYER_LEVEL_UP", 22)
suite.check("no cheer while the bar is off", cheered == nil)
ns.db.xpBar = true
Bar.Cheer = cheer

local milestone
Bar.Cheer = function(_, info) milestone = info end
Fire("PLAYER_LEVEL_UP", 30)
suite.check("30 is a milestone", milestone and milestone.milestone == true)
suite.check("30 is no cap at 60", milestone.cap == false)
Bar.Cheer = cheer

--------------------------------------------------------------------------------
-- To the cap
--------------------------------------------------------------------------------

player.level, player.xp, player.max = 58, 0, 202300
summary = XP:Summary()
suite.check("XP to the cap counts 58 and 59", summary.toCapXP == 202300 + 209800, summary.toCapXP)

player.level = 60
Bar:Refresh()
suite.check("not earning at the cap", XP.Earning() == false)
suite.check("the bar hides at the cap", not Bar.frame:IsShown())
player.level, player.xp, player.max = 22, 100, 27300
Bar:Refresh()
suite.check("back under the cap it shows", Bar.frame:IsShown())

_G.IsXPUserDisabled = function() return true end
Bar:Refresh()
suite.check("XP turned off hides it", not Bar.frame:IsShown())
_G.IsXPUserDisabled = nil

--------------------------------------------------------------------------------
-- On and off, and the game's bar
--------------------------------------------------------------------------------

run("xpbar off")
suite.check("off writes xpBar", ns.db.xpBar == false)
suite.check("off hides the bar", not Bar.frame:IsShown())
run("xpbar on")
suite.check("on shows it", ns.db.xpBar == true and Bar.frame:IsShown())

local hidden = false
local game = env.Stub({ _alpha = 1 })
game.Hide = function() hidden = true end
_G.MainStatusTrackingBarContainer = game

run("xpbar game hide")
suite.check("game hide writes the setting", ns.db.xpBarHideGame == true)
suite.check("the game's bar is see-through", game._alpha == 0, game._alpha)
suite.check("it is never hidden", hidden == false)
_G.IsXPUserDisabled = function() return true end
Bar:Refresh()
suite.check("our bar going mid-session gives the game's bar back", game._alpha == 1, game._alpha)
_G.IsXPUserDisabled = nil
Bar:Refresh()
suite.check("and it is see-through again when ours comes back", game._alpha == 0, game._alpha)
run("xpbar game show")
suite.check("game show puts it back", game._alpha == 1 and ns.db.xpBarHideGame == false, game._alpha)
_G.MainStatusTrackingBarContainer = nil

--------------------------------------------------------------------------------
-- A /reload goes on with the session
--------------------------------------------------------------------------------

local gained = XP.session.gained
Fire("PLAYER_LOGOUT")
suite.check("the session is kept at logout", record.session and record.session.gained == gained)
suite.check("the pace is banked", (record.paceXP or 0) >= gained)

clock = clock + 30
XP.started, XP.session = nil, nil
Fire("PLAYER_ENTERING_WORLD")
suite.check("a reload goes on with it", XP.session and XP.session.gained == gained, XP.session and XP.session.gained)

Fire("PLAYER_LOGOUT")
clock = clock + XP.RESUME + 60
XP.started, XP.session = nil, nil
Fire("PLAYER_ENTERING_WORLD")
suite.check("a long break starts a new session", XP.session.gained == 0, XP.session.gained)
suite.check("played time comes back without asking the game", XP:Played() ~= nil)

--------------------------------------------------------------------------------
-- Spells at the trainer, from Butler or Equipment
--------------------------------------------------------------------------------

suite.check("no sister, no training", Bar.Training() == nil)

local plan = { ready = { {}, {}, {} }, cost = 12000, unknown = 0 }
_G.BlackthornesEquipment = { ClassTraining = {
    IsOn = function() return true end,
    Plan = function() return plan end,
} }
local training = Bar.Training()
suite.check("Equipment's plan is read", training and training.count == 3 and training.cost == 12000)

local shown = { level = 23 }
Bar:Cheer(shown)
suite.check("the cheer gets the training row", shown.training and shown.training.count == 3)
local rows = Bar.CheerLines(shown)
local found
for _, row in ipairs(rows) do
    if row[1] == "New spells at your trainer" then found = row[2] end
end
suite.check("the row names count and cost", found and found:find("3 for", 1, true) and found:find("1g", 1, true), found)
Bar:HideCheer()

-- Try it (Settings, /farm xpbar try) shows the cheer, above the Settings window
Bar:TryCheer()
suite.check("Try it shows the cheer", Bar.cheer and Bar.cheer:IsShown())
suite.check("the cheer sits above the dialogs", Bar.cheer and Bar.cheer:GetFrameStrata() == "FULLSCREEN_DIALOG")
Bar:HideCheer()

plan.unknown = 1
suite.check("a cost with unpriced spells is left out", Bar.Training().cost == 0)
plan.ready = {}
suite.check("nothing to train, no row", Bar.Training() == nil)

_G.BlackthornesEquipment.ClassTraining.IsOn = function() return false end
plan.ready = { {} }
suite.check("class training turned off there, no row", Bar.Training() == nil)

_G.BlackthornesEquipment = { ClassTraining = { Plan = function() error("broken") end } }
suite.check("a sister that raises gives nothing", Bar.Training() == nil)
_G.BlackthornesEquipment = nil

--------------------------------------------------------------------------------
-- The star's breath and the light along the gold
--------------------------------------------------------------------------------

local function FakeGroup()
    local group = { playing = false, anims = {} }
    function group:Play() self.playing = true end
    function group:Stop() self.playing = false end
    return group
end
local function FakeAnim()
    local anim = {}
    return setmetatable(anim, { __index = function(_, key)
        return function(self, a, b) rawset(self, "_" .. key, { a, b }) end
    end })
end
Bar.breath, Bar.glowBreath, Bar.sweepGroup = FakeGroup(), FakeGroup(), FakeGroup()
Bar.breathScale, Bar.breathDim, Bar.glowDim = FakeAnim(), FakeAnim(), FakeAnim()
Bar.sweepMove, Bar.sweepLight = FakeAnim(), FakeAnim()

local savedEffects, savedGrip = ns.db.trackerEffects, Bar.grip
Bar.grip = nil
ns.db.trackerEffects = "full"
Bar:ApplyMotion()
Bar:FitSweep(200, true)
suite.check("full effects: the star breathes", Bar.breath.playing and Bar.glowBreath.playing)
suite.check("full effects: the light runs", Bar.sweepGroup.playing)
local offset = rawget(Bar.sweepMove, "_SetOffset")
suite.check("the light crosses the whole gold", offset and offset[1] == 200 + Bar.SWEEP, offset and offset[1])
local fullGrow = rawget(Bar.breathScale, "_SetScaleTo") or rawget(Bar.breathScale, "_SetScale")

ns.db.trackerEffects = "subtle"
Bar:Tick(0)
local subtleGrow = rawget(Bar.breathScale, "_SetScaleTo") or rawget(Bar.breathScale, "_SetScale")
suite.check("subtle effects: a smaller breath", subtleGrow and fullGrow and subtleGrow[1] < fullGrow[1])
suite.check("subtle effects: still moving", Bar.breath.playing and Bar.sweepGroup.playing)

Bar:FitSweep(10)
suite.check("a sliver of gold has no light", not Bar.sweepGroup.playing)
Bar:FitSweep(300)

ns.db.trackerEffects = "off"
Bar:Tick(0)
suite.check("effects off: nothing moves",
    not Bar.breath.playing and not Bar.glowBreath.playing and not Bar.sweepGroup.playing)
Bar:FitSweep(400)
suite.check("effects off: a new width starts nothing", not Bar.sweepGroup.playing)
ns.db.trackerEffects = savedEffects
Bar:Tick(0)
Bar.grip = savedGrip

--------------------------------------------------------------------------------
-- The lines round the bar never overlap (a player saw this session's XP run
-- into the time to level, 2026-10-18)
--------------------------------------------------------------------------------

do
    local labels = Bar.labels
    local line = Bar.LineHeight()
    suite.check("a line is as tall as its text size", line >= (ns.Theme.sizes.small or 11) + 5, line)

    labels.topLeft:SetText("Level 21 in about 2 hours")
    labels.topRight:SetText("This session +500 XP")
    local height, stacked = Bar.FitPair(labels.topLeft, labels.topRight, Bar.WIDTH - 8, line)
    suite.check("short words share a line", not stacked and height == line, height)

    -- A German line runs long: the two stay side by side, one at each
    -- end, each wrapping in its own share (a player asked, 2026-10-19).
    labels.topLeft:SetText("Stufe 5 in etwa 3Std 4Min bei deinem Tempo in dieser Sitzung")
    labels.topRight:SetText("Diese Sitzung +450 EP  |  272 EP pro Stunde")
    local leftRoom, rightRoom
    height, stacked, leftRoom, rightRoom = Bar.FitPair(labels.topLeft, labels.topRight, Bar.WIDTH - 8, line)
    suite.check("long words stay side by side", not stacked, height)
    suite.check("the two shares fill the line with a gap",
        leftRoom + rightRoom + Bar.LINE_GAP == Bar.WIDTH - 8, leftRoom .. "+" .. rightRoom)
    suite.check("the longer line gets the bigger share", leftRoom > rightRoom, leftRoom .. "/" .. rightRoom)
    suite.check("no share is too narrow to read",
        math.min(leftRoom, rightRoom) >= Bar.MIN_SHARE, leftRoom .. "/" .. rightRoom)

    Bar.layoutKey = nil
    Bar:Layout()
    local _, anchor = labels.topRight:GetPoint()
    suite.check("the right line sits at the bar's right end", anchor == Bar.frame, tostring(anchor))

    labels.topLeft:SetText("Level 21 in about 2 hours at this session's pace")
    labels.topRight:SetText("This session +12,345 XP  |  45,678 XP an hour (up 25%)")
    height, stacked = Bar.FitPair(labels.topLeft, labels.topRight, Bar.MIN_SHARE * 2, line)
    suite.check("too little room for two shares takes a line each", stacked and height >= line * 2, height)
    labels.topLeft:SetText(("Level 21 in about 2 hours at this session's pace "):rep(4))
    labels.topRight:SetText(("This session +12,345 XP  |  45,678 XP an hour (up 25%) "):rep(4))
    local savedWidth = Bar.WIDTH
    Bar.WIDTH = Bar.MIN_SHARE * 2
    Bar.layoutKey = nil
    Bar:Layout()
    _, anchor = labels.topRight:GetPoint()
    suite.check("stacked, the right line sits under the left one", anchor == labels.topLeft, tostring(anchor))
    local frameHeight = Bar.frame:GetHeight()
    suite.check("the bar grows to fit both lines", frameHeight >= line * 2 + Bar.BAR, frameHeight)
    Bar.WIDTH = savedWidth

    Bar:Refresh()
    suite.check("a refresh lays them out again", Bar.frame:GetHeight() < frameHeight, Bar.frame:GetHeight())
end

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

suite.check("hours and minutes", XP.Duration(49800) == "13h 50m", XP.Duration(49800))
suite.check("days", XP.Duration(86400 + 3600 + 60) == "1d 1h 1m", XP.Duration(90060))
suite.check("under a minute", XP.Duration(20) == "under a minute")
suite.check("commas", XP.Comma(1234567) == "1,234,567", XP.Comma(1234567))

_G.time = realTime
-- A second level while the first one's banner fades: the new one stays.
do
    local level = ns.Motion.Level
    ns.Motion.Level = function() return "full" end
    Bar:Cheer({ level = 11 })
    ns.Motion:Step(5)
    Bar:FadeCheer()
    ns.Motion:Step(Bar.FADE / 2)
    Bar:Cheer({ level = 12 })
    ns.Motion:Step(Bar.FADE)
    ns.Motion:Step(5)
    suite.check("the new level's banner stays up", Bar.cheer:IsShown() and Bar.cheer:GetAlpha() == 1,
        tostring(Bar.cheer:IsShown()) .. " " .. tostring(Bar.cheer:GetAlpha()))
    suite.check("with its hold still running", type(Bar.cheerHold) == "number")
    Bar:HideCheer()
    ns.Motion.Level = level
end

suite.done()

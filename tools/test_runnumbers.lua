-- A run's numbers agree and stay with the character that made them (bug
-- pass, 2026-12-14).
--
-- 1. Slim Bar with the session timer started: the clock and the gold an
--    hour were the timer's run, but "this run" and the kills were the whole
--    panel's. All four are the timer's now.
-- 2. The run recap left out the first corpse's coin: the coin was counted
--    before the run began, and the run took it as its starting point.
-- 3. "Last Time:" was one slot for the whole account, so the next
--    character to log in was shown another character's run, and that
--    character never saw it. It is kept by GUID now (`lastRecaps`); a GUID
--    the client will not read keeps nothing. An old save's single slot is
--    still shown once.
--
-- The guard at the end logs one character out and another in, and fails if
-- the second is shown anything of the first one's run: on a recap card,
-- in chat, or on the Slim Bar.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("runnumbers")

local ns = env.Load({ ui = true })
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local clock = 1000
_G.GetTime = function() return clock end
_G.time = function() return 1800000000 + clock end
local timers = {}
_G.C_Timer = {
    After = function(delay, fn) timers[#timers + 1] = { at = clock + delay, fn = fn } end,
    NewTicker = function(_, fn) return env.Stub({ _fn = fn }) end,
}
local function RunTimers()
    local index = 1
    while index <= #timers do
        if timers[index].at <= clock then
            local fn = table.remove(timers, index).fn
            fn()
        else
            index = index + 1
        end
    end
end

local fire = ns.eventFrame:GetScript("OnEvent")
local serial = 0
local function Kill(mob, coin, seconds)
    serial = serial + 1
    clock = clock + (seconds or 30)
    env.world.target = { name = mob, level = 22, dead = true, guid = "Creature-0-1-1-1-1867-" .. serial }
    env.world.loot = { { name = coin, money = true } }
    fire(ns.eventFrame, "LOOT_READY")
    fire(ns.eventFrame, "LOOT_CLOSED")
end

local function Plain(text)
    return ns.Util.StripColor((text or ""):gsub("|T.-|t%s*", ""))
end

--------------------------------------------------------------------------------
-- 1. Slim Bar follows the session timer
--------------------------------------------------------------------------------

ns.db.trackerHidden = false
ns.db.trackerSlimBar = true
for _ = 1, 10 do Kill("Slim Wolf", "1 Gold") end
clock = clock + 3000
ns.db.sessionTimer = true
ns.SessionTimer:Start()
for _ = 1, 2 do Kill("Slim Wolf", "1 Silver") end
clock = clock + 540
ns.TrackerUI:Refresh(true)
local parts = ns.SlimBar:ReadNumbers()
local copper, kills = ns.SessionTimer:Gained()
suite.check("the timer's run: 2 kills, 2 silver", kills == 2 and copper == 200, copper .. " " .. kills)
local line = Plain(table.concat(parts, " | "))
suite.check("Slim Bar's run is the timer's", Plain(parts[#parts - 1]) == "2s this run", line)
suite.check("and its kills", Plain(parts[#parts]) == "2 kills", line)
ns.SessionTimer:Reset()
ns.db.sessionTimer = nil
ns.db.trackerSlimBar = nil
parts = ns.SlimBar:ReadNumbers()
line = Plain(table.concat(parts, " | "))
suite.check("with the timer off, the panel's run", Plain(parts[#parts - 1]) == "10g 2s this run"
    and Plain(parts[#parts]) == "12 kills", line)

--------------------------------------------------------------------------------
-- 2. The run's first corpse brings its coin
--------------------------------------------------------------------------------

ns.Moments.run = nil
for _ = 1, 32 do Kill("Recap Proof Bandit", "50 Silver", 25) end
local summary = ns.Moments:Summary()
suite.check("a run long enough to sum up", summary ~= nil)
suite.check("32 kills at 50 silver come to 16 gold", summary and summary.kills == 32 and summary.copper == 160000,
    summary and (summary.kills .. " kills, " .. summary.copper .. " copper"))

--------------------------------------------------------------------------------
-- 3. Last Time stays with its character
--------------------------------------------------------------------------------

local FIRST = UnitGUID("player")
local shown = {}
ns.RecapUI.Deliver = function(_, kept, title) shown[#shown + 1] = { summary = kept, title = title } end

fire(ns.eventFrame, "PLAYER_LOGOUT")
suite.check("kept under the character's GUID", type(ns.db.lastRecaps) == "table"
    and type(ns.db.lastRecaps[FIRST]) == "table" and ns.db.lastRecaps[FIRST].kills == 32)
suite.check("not in the old one slot for the account", ns.db.lastRecap == nil)

-- The next login, as another character on the same account: a fresh
-- start of the addon with nothing held in memory, only the save.
local function LogInAs(name)
    local saved = ns.db
    local install = env.InstallClient
    env.InstallClient = function(...)
        install(...)
        _G.BlackthornesFarmerDB = saved
    end
    ns = env.Load({ ui = true })
    env.InstallClient = install
    _G.UnitName = function(unit)
        if unit ~= "target" then return name end
        return env.world.target and env.world.target.name or nil
    end
    _G.GetTime = function() return clock end
    _G.C_Timer = {
        After = function(delay, fn) timers[#timers + 1] = { at = clock + delay, fn = fn } end,
        NewTicker = function(_, fn) return env.Stub({ _fn = fn }) end,
    }
    shown, timers, env.chat = {}, {}, {}
    ns.RecapUI.Deliver = function(_, kept, title) shown[#shown + 1] = { summary = kept, title = title } end
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then module:OnEnable() end
    end
    fire = ns.eventFrame:GetScript("OnEvent")
    fire(ns.eventFrame, "PLAYER_ENTERING_WORLD", true, false)
    clock = clock + ns.Moments.LOGIN_DELAY + 1
    RunTimers()
end

LogInAs("Otheralt")
suite.check("another character", UnitGUID("player") ~= FIRST)
suite.check("is shown no Last Time", #shown == 0, shown[1] and shown[1].title)
suite.check("and the first character's run is still kept", type(ns.db.lastRecaps[FIRST]) == "table")
-- Guard: nothing of the first character's run on the second's screen.
local seen = {}
for _, text in ipairs(env.chat or {}) do
    if Plain(text):find("Recap Proof Bandit", 1, true) then seen[#seen + 1] = "chat: " .. Plain(text) end
end
for _, each in ipairs(shown) do seen[#seen + 1] = "card: " .. tostring(each.title) end
local slim = Plain(table.concat(ns.SlimBar:ReadNumbers() or {}, " "))
if not slim:find("^0 kills") and not slim:find(" 0 kills") then seen[#seen + 1] = "slim bar: " .. slim end
suite.check("nothing of the first character's run shows", #seen == 0, table.concat(seen, " | "))

LogInAs("Blackthornes")
suite.check("back on the first character", UnitGUID("player") == FIRST)
suite.check("its Last Time shows", #shown == 1 and shown[1].summary.kills == 32,
    shown[1] and shown[1].summary.kills)
suite.check("once", ns.db.lastRecaps[FIRST] == nil)

-- A GUID the client will not read keeps nothing.
for _ = 1, 32 do Kill("Recap Proof Bandit", "50 Silver", 25) end
local unitGUID = _G.UnitGUID
_G.UnitGUID = function(unit)
    if unit == "player" then return env.Secret("guid") end
    return unitGUID(unit)
end
ns.Goals.me = nil
fire(ns.eventFrame, "PLAYER_LOGOUT")
suite.check("no GUID, nothing kept", next(ns.db.lastRecaps) == nil)

-- An old save's one slot is still shown once, to whoever logs in first.
ns.db.lastRecap = { kills = 30, copper = 14700, seconds = 1980, rate = 26800, zone = "Duskwood",
    at = _G.time() }
LogInAs("Blackthornes")
suite.check("an old save's Last Time shows", #shown == 1 and shown[1].summary.kills == 30)
suite.check("once", ns.db.lastRecap == nil)

suite.done()

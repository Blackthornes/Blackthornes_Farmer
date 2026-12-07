-- Three finds from the deep audit (2026-12-07).
--
-- What must hold:
--   1. Removing an import can be cut short by a reload, a crash or closing
--      the game: it takes the records out over frames and only crossed the
--      import off at the end. Pressing Remove again took the records that
--      were already out a second time, from the player's own counts. Each
--      record is now crossed off as it comes out, so a second Remove takes
--      only what is left.
--   2. Grind to 60 with All Zones on follows the mob it leads by name and
--      zone. A mob with the same name in another zone (Crushridge Ogre in
--      Hillsbrad and Alterac) made Kill Now jump to the other zone's row at
--      0 kills and stay there, and Skip on that row cleared the lead here.
--   3. The XP line's bonus counts every part in the brackets:
--      "(+75 exp Rested bonus, +15 group bonus)" is 90, not 75, and a
--      raid penalty comes off.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("deepaudit")
local check = suite.check

local ns = env.Load({ ui = true })
local Share, Transfer, Tracker, LevelUp, XP = ns.Share, ns.Transfer, ns.Tracker, ns.LevelUp, ns.XP

check("the modules load", Share and Transfer and Tracker and LevelUp and XP)

--------------------------------------------------------------------------------
-- 1. A removal cut short is safe to run again
--------------------------------------------------------------------------------

local K
for _, section in ipairs(Share.SECTIONS) do
    if section.key == "k" then K = section end
end
check("the kills section is there", K ~= nil)

local function Record(kills)
    return { kills = kills, copper = 0, coinKills = kills, items = {}, qty = {}, stacks = {}, places = {} }
end

local function Own(name, kills)
    local mob = Tracker:GetMob(name)
    mob.kills, mob.coinKills = kills, kills
end

local function Kills(name) return Tracker:GetMob(name).kills end

local slice = Share.SLICE

-- A plain import and removal still takes all of it out.
Own("Audit Boar", 10)
Own("Audit Wolf", 10)
Transfer:Apply({ id = "audit-plain", at = 1, list = {
    { section = K, key = "Audit Boar", record = Record(5) },
    { section = K, key = "Audit Wolf", record = Record(5) },
} }, function() end)
check("the import adds to your own kills", Kills("Audit Boar") == 15 and Kills("Audit Wolf") == 15,
    Kills("Audit Boar") .. " / " .. Kills("Audit Wolf"))
local removed
Transfer:Remove("audit-plain", function(count) removed = count end)
check("Remove takes the import back out", Kills("Audit Boar") == 10 and Kills("Audit Wolf") == 10,
    Kills("Audit Boar") .. " / " .. Kills("Audit Wolf"))
check("Remove counts both records", removed == 2, tostring(removed))
check("the import is off the list", ns.db.shareIn[Transfer.LedgerKey("audit-plain")] == nil)

-- One record a slice, and the game reloads after the first slice.
Own("Audit Boar", 10)
Own("Audit Wolf", 10)
Share.SLICE = 1
Transfer:Apply({ id = "audit-cut", at = 1, list = {
    { section = K, key = "Audit Boar", record = Record(5) },
    { section = K, key = "Audit Wolf", record = Record(5) },
} }, function() end)
check("the second import adds to your own kills", Kills("Audit Boar") == 15 and Kills("Audit Wolf") == 15,
    Kills("Audit Boar") .. " / " .. Kills("Audit Wolf"))

local after = C_Timer.After
C_Timer.After = function() end
Transfer:Remove("audit-cut", function() end)
C_Timer.After = after
check("the first slice took one record out", Kills("Audit Boar") + Kills("Audit Wolf") == 25,
    Kills("Audit Boar") .. " / " .. Kills("Audit Wolf"))
check("the cut-short import is still on the list", ns.db.shareIn[Transfer.LedgerKey("audit-cut")] ~= nil)

-- After the reload nothing is in memory; the player presses Remove again.
Transfer.removing = {}
local second
Transfer:Remove("audit-cut", function(count) second = count end)
check("Remove again leaves your own kills whole", Kills("Audit Boar") == 10 and Kills("Audit Wolf") == 10,
    "Boar " .. Kills("Audit Boar") .. ", Wolf " .. Kills("Audit Wolf") .. " (own 10 each)")
check("Remove again crosses the import off", ns.db.shareIn[Transfer.LedgerKey("audit-cut")] == nil)
check("Remove again counts only the record that was left", second == 1, tostring(second))
Share.SLICE = slice

--------------------------------------------------------------------------------
-- 2. Grind to 60 follows the mob in its own zone
--------------------------------------------------------------------------------

local aimed = {}
LevelUp.Aim = function(_, row) aimed[#aimed + 1] = row return false end
LevelUp.MoveOnStarted = function() end
LevelUp.zone, LevelUp.current, LevelUp.moveOn = nil, nil, nil

local function Here(name, kills, value, yards)
    return { name = name, zone = "Westfall", kills = kills, measured = kills >= 20, value = value, yards = yards }
end

-- Standing in Westfall, killing Boar there. Gold Per Hour.
local view = { zone = "Westfall", style = "gold", rows = { Here("Boar", 25, 100, 20), Here("Wolf", 25, 50, 40) } }
LevelUp:Lead(view)
check("Kill Now: the Boar here", view.lead and view.lead.zone == "Westfall" and view.mode == "kill")

-- All Zones brings in Boar from Redridge, a little better, at the top.
local function Rows()
    return {
        { name = "Boar", zone = "Redridge Mountains", other = true, kills = 0, measured = false, value = 110, yards = 300 },
        Here("Boar", 26, 100, 20),
        Here("Wolf", 25, 50, 40),
    }
end
view = { zone = "Westfall", style = "gold", rows = Rows() }
LevelUp:Lead(view)
check("Kill Now stays on the Boar here",
    view.lead and view.lead.zone == "Westfall" and view.mode == "kill",
    tostring(view.lead and view.lead.zone) .. " " .. tostring(view.mode) .. " "
        .. tostring(view.lead and view.lead.kills) .. " kills")
view = { zone = "Westfall", style = "gold", rows = Rows() }
LevelUp:Lead(view)
check("and again on the next look", view.lead and view.lead.zone == "Westfall" and view.mode == "kill")

-- Skip the Redridge Boar: the Boar here keeps the lead.
local realView = LevelUp.View
LevelUp.View = function() return {} end
LevelUp:Skip("Boar", "Redridge Mountains")
check("Skip on the other zone's Boar keeps the lead here", LevelUp.current == "Boar")
view = { zone = "Westfall", style = "gold", rows = { Here("Boar", 27, 100, 20), Here("Wolf", 25, 50, 40) } }
LevelUp:Lead(view)
check("Kill Now: still the Boar here", view.lead and view.lead.zone == "Westfall" and view.lead.kills == 27)

-- Skip the Boar here: that one does let go.
LevelUp:Skip("Boar", "Westfall")
check("Skip on the Boar here lets go", LevelUp.current == nil)
LevelUp.View = realView

-- Move On to a Boar in another zone, then walk up to it.
LevelUp.zone, LevelUp.current, LevelUp.moveOn = nil, nil, nil
view = { zone = "Westfall", style = "gold", rows = { Here("Wolf", 25, 50, 20) } }
LevelUp:Lead(view)
local function Far(yards)
    return { name = "Wolf", zone = "Duskwood", other = true, kills = 0, measured = false, value = 90, yards = yards }
end
view = { zone = "Westfall", style = "gold", rows = { Far(300), Here("Wolf", 26, 50, 20) } }
LevelUp:Lead(view)
check("Move On to the Wolf in Duskwood", view.mode == "move" and view.lead and view.lead.zone == "Duskwood")
view = { zone = "Westfall", style = "gold", rows = { Far(300), Here("Wolf", 27, 50, 20) } }
LevelUp:Lead(view)
check("still Move On while the Wolf here gains kills",
    view.mode == "move" and view.lead and view.lead.zone == "Duskwood",
    tostring(view.mode) .. " " .. tostring(view.lead and view.lead.zone))
view = { zone = "Westfall", style = "gold", rows = { Far(10), Here("Wolf", 27, 50, 20) } }
LevelUp:Lead(view)
check("Kill Now on the Duskwood Wolf once there",
    view.mode == "kill" and view.lead and view.lead.zone == "Duskwood" and LevelUp.currentZone == "Duskwood")

--------------------------------------------------------------------------------
-- 3. Every bonus in the brackets counts
--------------------------------------------------------------------------------

check("Rested bonus alone", XP.Bonus("Defias Thug dies, you gain 150 experience. (+75 exp Rested bonus)") == 75)
check("group bonus alone", XP.Bonus("Defias Thug dies, you gain 165 experience. (+12 group bonus)") == 12)
check("Rested and group bonus add up",
    XP.Bonus("Defias Thug dies, you gain 240 experience. (+75 exp Rested bonus, +15 group bonus)") == 90,
    tostring(XP.Bonus("Defias Thug dies, you gain 240 experience. (+75 exp Rested bonus, +15 group bonus)")))
check("a raid penalty comes off",
    XP.Bonus("Defias Thug dies, you gain 60 experience. (+30 exp Rested bonus, -15 raid penalty)") == 15,
    tostring(XP.Bonus("Defias Thug dies, you gain 60 experience. (+30 exp Rested bonus, -15 raid penalty)")))
check("big numbers with a comma", XP.Bonus("Foe dies, you gain 3,000 experience. (+1,500 exp Rested bonus)") == 1500)
check("no brackets, no bonus", XP.Bonus("Defias Thug dies, you gain 150 experience.") == 0)
check("nothing to read", XP.Bonus(nil) == 0)

suite.done()

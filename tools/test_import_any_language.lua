-- Data given between clients in any two languages (a player's report,
-- 2026-12-08: English to French worked, French to English did not).
--
-- Only German zone names were shipped, so a French client's "Les Tarides"
-- taken on an English client stayed a zone of its own beside The Barrens.
-- Items and mobs were already named by ID; zones need the names from the
-- game tables (Data/Zones.lua) for every language a client runs in.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("import_any_language")
local check = suite.check

local ns = env.Load()
local Transfer = ns.Transfer

_G.time = _G.time or function() return 1000000 end
_G.date = _G.date or function() return "8 Dec" end
_G.InCombatLockdown = function() return false end

local ORE = 2770

-- What each client calls The Barrens, a Copper Vein, its ore and a
-- Plainstrider.
local NAMES = {
    enUS = { node = "Copper Vein", ore = "Copper Ore", mob = "Plainstrider" },
    deDE = { zone = "Brachland", node = "Kupfervorkommen", ore = "Kupfererz", mob = "Ebenenschreiter" },
    frFR = { zone = "Les Tarides", node = "Filon de cuivre", ore = "Minerai de cuivre", mob = "Haut-trotteur des plaines" },
    esES = { zone = "Los Baldíos", node = "Filón de cobre", ore = "Mineral de cobre", mob = "Zancudo de las llanuras" },
    esMX = { zone = "Los Baldíos", node = "Filón de cobre", ore = "Mena de cobre", mob = "Zancudo de las llanuras" },
    ruRU = { zone = "Степи", node = "Медная жила", ore = "Медная руда", mob = "Равнинный долгоног" },
    zhCN = { zone = "贫瘠之地", node = "铜矿脉", ore = "铜矿石", mob = "平原陆行鸟" },
}

local function Barrens(locale)
    if locale == "enUS" then return "The Barrens" end
    return NAMES[locale].zone
end

local function Player() return env.Player(ns) end
local function Switch(p, locale)
    ns.Share.ownNames, ns.Share.learned = nil, nil
    ns.db = p.db
    ns.Harvest.records = p.records
    p.db.harvest = p.records
    _G.GetLocale = function() return locale end
    if locale == "enUS" then
        _G.C_Item = nil
    else
        local ore = NAMES[locale].ore
        _G.C_Item = { GetItemNameByID = function(id) return id == ORE and ore or nil end }
    end
end

-- A player on `locale` with `gathers` Copper Veins, `corpses` Plainstriders
-- looted and `kills` of them, kept under the names that client shows.
local function Fill(p, locale, gathers, corpses, kills)
    local n, zone = NAMES[locale], Barrens(locale)
    p.db.gathering.nodes[zone .. "||" .. n.node] = {
        zone = zone, location = "", node = n.node, kind = "ore",
        gathers = gathers, items = { [n.ore] = { gathers = gathers, count = gathers * 2, id = ORE } },
    }
    p.records[n.mob .. "|" .. zone .. "|"] = {
        mob = n.mob, zone = zone, location = "", npc = 3244, corpses = corpses,
        items = { [n.ore] = { name = n.ore, count = 1, corpses = 1, id = ORE } },
    }
    p.db.tracker.mobs[n.mob] = { kills = kills, copper = kills * 100, coinKills = kills,
        items = { [n.ore] = 1 }, qty = {}, stacks = {}, places = { [zone] = kills } }
end

local function Pass(from, to)
    local label = from .. " to " .. to .. ": "
    local fromZone, toZone = Barrens(from), Barrens(to)
    check(label .. "the tables name The Barrens on both clients",
        fromZone ~= nil and toZone ~= nil, tostring(fromZone) .. " / " .. tostring(toZone))

    local giver = Player()
    Switch(giver, from)
    Fill(giver, from, 167, 30, 40)
    local text
    Transfer:Make(function(parts) text = parts and parts[1] end)
    check(label .. "the data is handed out", type(text) == "string")

    local taker = Player()
    Switch(taker, to)
    Fill(taker, to, 20, 10, 12)
    local plan
    Transfer:Parse(text, function(p) plan = p end)
    check(label .. "the text reads", plan ~= nil)
    Transfer:Apply(plan, function() end)

    local n = NAMES[to]
    local vein = taker.db.gathering.nodes[toZone .. "||" .. n.node]
    check(label .. "the veins join under this client's zone", vein ~= nil and vein.gathers == 187,
        "gathers " .. tostring(vein and vein.gathers))
    check(label .. "the ore has this client's name", vein ~= nil and vein.items[n.ore].count == 374,
        "count " .. tostring(vein and vein.items[n.ore] and vein.items[n.ore].count))
    local stray
    for key, node in pairs(taker.db.gathering.nodes) do
        if node.zone ~= toZone then stray = key end
    end
    check(label .. "no vein under another zone name", stray == nil, tostring(stray))

    local record = taker.records[n.mob .. "|" .. toZone .. "|"]
    check(label .. "the corpses join this client's Plainstrider", record ~= nil and record.corpses == 40,
        "corpses " .. tostring(record and record.corpses))
    stray = nil
    for key, r in pairs(taker.records) do
        if r.zone ~= toZone then stray = key end
    end
    check(label .. "no drop record under another zone name", stray == nil, tostring(stray))

    local tally = taker.db.tracker.mobs[n.mob]
    check(label .. "the kills join the tally in this client's zone",
        tally ~= nil and tally.kills == 52 and tally.places[toZone] == 52,
        "kills " .. tostring(tally and tally.kills))
    local place
    for name in pairs(tally and tally.places or {}) do
        if name ~= toZone then place = name end
    end
    check(label .. "no kill place under another zone name", place == nil, tostring(place))
end

-- The tables read each client's zone back to The Barrens.
for locale, n in pairs(NAMES) do
    if n.zone then
        local english = ns.ZONE_DATA.english[locale]
        check(locale .. ": " .. n.zone .. " reads back", english and english[n.zone] == "The Barrens",
            tostring(english and english[n.zone]))
    end
end

-- Into English: the report.
Pass("frFR", "enUS")
Pass("esES", "enUS")
Pass("esMX", "enUS")
Pass("ruRU", "enUS")
Pass("zhCN", "enUS")
-- Out of English.
Pass("enUS", "frFR")
Pass("enUS", "ruRU")
Pass("enUS", "deDE")
-- Between two languages, neither English.
Pass("frFR", "deDE")
Pass("ruRU", "frFR")
Pass("zhCN", "esMX")

_G.C_Item, _G.GetLocale = nil, nil
suite.done()

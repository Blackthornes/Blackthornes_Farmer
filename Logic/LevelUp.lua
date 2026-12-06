-- Blackthornes Farmer -- Logic/LevelUp.lua
-- The Grind tab's Level Up view and its mini panel (the owner said build
-- it, 2026-12-05, from mockups whose words he approved).
--
-- The mobs of the zone you stand in that meet your level, from
-- Rankings.NEAR_BELOW under to NEAR_ABOVE over, moving as you level. It
-- leaves out what the Zone Board leaves out (rares, bosses, guards,
-- critters, strays and dungeon mobs, through ZoneBoard:List), every
-- shipped rare and named mob (LevelUp.LeftOut, the owner, 2026-12-06), and
-- elites, rares and bosses learned when you look at one (`levelUpLeftOut`).
--
-- A mob is measured once you have Tracker.MIN_KILLS (20) of your own kills
-- of it here; Per Kill is then what Rankings says a kill is worth. The
-- order: mobs still to measure first, nearest first, then measured ones by
-- Per Kill. The lead line is the mob you are on: "Kill Now:".
--
-- Move On: the mob you are on is measured and a better one leads the
-- order, or a level up brought a new mob into your band here. The lead
-- line turns to "Move On:" and the new mob; the arrow turns to it if you
-- asked for the arrow; a chat line and a short sound say so ("Move On
-- Alert:", on). It turns into Kill Now once you kill one of it or stand
-- near it. Stay Here keeps you on your mob for that pair.
--
-- Go To (the owner, 2026-12-06): with no mobs in your band here, the
-- zones that have some, nearest first, each by its first mob. The lead
-- line says "Go To:" and the zone; Take Me There on any zone points the
-- arrow there, Skip takes the zone off (kept, like a mob's skip). Walking in turns
-- it into Kill Now.
--
-- Saved keys (new names; the old Grind to 60 keys, grindTo60*,
-- grindElites and grindPlan*, are never read or reused):
--   levelUpTab            the Grind to 60 chip (nil on, false off; the owner, 2026-12-06)
--   levelUpMoveOnAlert    the chat line and sound (nil on)
--   levelUpMini           the mini panel (nil off)
--   levelUpMiniSeeThrough the mini panel's Transparent (UI/SeeThrough.lua)
--   levelUpMiniLast       the level its round button brings back
--   levelUpSort           the table's column sort
--   levelUpLeftOut        elites seen in game, by name
--   levelUpSkips          Skip, kept per character (the owner, 2026-12-06):
--                         [GUID] = { mobs = { [zone] = { [name] = true } },
--                         zones = { [zone] = true } }. A GUID the client
--                         won't read keeps a skip for the session only.
-- Stay Here lasts the session.
--
-- Nothing here runs on a timer. The rows are laid out again only when
-- their stamp moves (zone, level, the zone's list, kills, skips); a tick
-- from a window on screen only measures yards.

local _, ns = ...
local L = ns.L

local LevelUp = ns.NewModule("LevelUp")
ns.LevelUp = LevelUp

LevelUp.ARRIVE = 35      -- yards: standing this near the Move On mob makes it Kill Now
LevelUp.SOUND = 3175     -- the short click the Zone Board's alert plays
LevelUp.MINI_ROWS = 3    -- mobs under the lead line on the mini panel

local function Board() return ns.ZoneBoard end
local function Tracker() return ns.Tracker end

LevelUp.version = 0      -- bumped by a kill, a skip or a stay
LevelUp.stays = {}       -- [zone]["from|to"] = true, this session
LevelUp.session = { mobs = {}, zones = {} } -- skips while the GUID can't be read

local NONE = { mobs = {}, zones = {} }

--- This character's skips (levelUpSkips). Reading never writes: with
--- `make`, the record is made if it is missing. A GUID that can't be read
--- gets the session's table, so nothing lands under another key.
function LevelUp:SkipStore(make)
    local me = ns.Goals and ns.Goals.Owner and ns.Goals:Owner()
    local db = ns.db
    if type(db) ~= "table" or type(me) ~= "string" then return self.session end
    local all = db.levelUpSkips
    local mine = type(all) == "table" and all[me] or nil
    if type(mine) ~= "table" then
        if not make then return NONE end
        if type(all) ~= "table" then all = {}; db.levelUpSkips = all end
        mine = {}
        all[me] = mine
    end
    if type(mine.mobs) ~= "table" then
        if not make then return NONE end
        mine.mobs = {}
    end
    if type(mine.zones) ~= "table" then
        if not make then return NONE end
        mine.zones = {}
    end
    return mine
end

function LevelUp.ZoneSkipped(zone)
    return zone ~= nil and LevelUp:SkipStore().zones[zone] == true
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

function LevelUp.IsOn() return ns.db ~= nil and ns.db.levelUpTab ~= false end
function LevelUp.AlertOn() return not (ns.db and ns.db.levelUpMoveOnAlert == false) end
function LevelUp.MiniOn() return LevelUp.IsOn() and ns.db.levelUpMini == true end

local function Redraw()
    if ns.LevelUpView and ns.LevelUpView.Refresh then pcall(ns.LevelUpView.Refresh, ns.LevelUpView) end
    if ns.LevelUpMini and ns.LevelUpMini.Refresh then pcall(ns.LevelUpMini.Refresh, ns.LevelUpMini) end
    if ns.LevelUpSkipped and ns.LevelUpSkipped.Refresh then pcall(ns.LevelUpSkipped.Refresh, ns.LevelUpSkipped) end
end
LevelUp.Redraw = Redraw

function LevelUp:SetOn(on)
    if on then ns.db.levelUpTab = nil else ns.db.levelUpTab = false end
    if not on then
        if ns.db.grindGives == "levelup" then ns.db.grindGives = nil end
        self:ForgetArrow()
    end
    if ns.GrindingUI and ns.GrindingUI.view then
        pcall(ns.GrindingUI.LayoutChips, ns.GrindingUI)
        pcall(ns.GrindingUI.Refresh, ns.GrindingUI)
    end
    Redraw()
end

function LevelUp:SetAlert(on)
    if on then ns.db.levelUpMoveOnAlert = nil else ns.db.levelUpMoveOnAlert = false end
end

function LevelUp:SetMini(on)
    ns.db.levelUpMini = on and true or nil
    Redraw()
end

--------------------------------------------------------------------------------
-- Which mobs
--------------------------------------------------------------------------------

--- Your level band: low and high, or nil when the level can't be read.
function LevelUp.Band(level)
    local Rankings = ns.Rankings
    level = level or Rankings.PlayerLevel()
    if not level then return nil end
    return math.max(1, level - Rankings.NEAR_BELOW), level + Rankings.NEAR_ABOVE, level
end

--- Does an entry's level range meet the band?
function LevelUp.InBand(entry, low, high)
    local min = tonumber(entry and entry.minLevel)
    if not (min and low and high) then return false end
    local max = tonumber(entry.maxLevel) or min
    return max >= low and min <= high
end

--- Elites and rares seen in game, kept apart from the Zone Board's list so
--- the board keeps its elites.
function LevelUp:Learn(unit, name)
    if not LevelUp.IsOn() or type(name) ~= "string" or name == "" then return end
    if type(UnitClassification) ~= "function" then return end
    local Readable = ns.Harvest and ns.Harvest.Readable
    local ok, value = pcall(UnitClassification, unit)
    value = ok and (Readable and Readable(value) or value) or nil
    if value ~= "elite" and value ~= "rareelite" and value ~= "rare" and value ~= "worldboss" then return end
    local store = ns.db.levelUpLeftOut
    if type(store) ~= "table" then
        store = {}
        ns.db.levelUpLeftOut = store
    end
    if store[name] ~= value then
        store[name] = value
        self.version = self.version + 1
    end
end

-- A first word that makes a name one mob, not a camp of them.
LevelUp.TITLES = {
    Captain = true, Lord = true, Lady = true, Overlord = true, Foreman = true, Chief = true,
    Chieftain = true, King = true, Queen = true, Prince = true, Princess = true, Baron = true,
    Baroness = true, Commander = true, General = true, Sergeant = true, Lieutenant = true,
    Marshal = true, Warlord = true, Admiral = true, Duke = true, Magistrate = true, Mayor = true,
    Sir = true, Count = true, Countess = true, Archmage = true, Matriarch = true, Patriarch = true,
    Thane = true, Taskmaster = true, Boss = true,
}

--- The shipped rares (Data/Data_Rares.lua), by name, built once.
function LevelUp.RareNames()
    if LevelUp.rares then return LevelUp.rares end
    local names = {}
    for _, row in ipairs(ns.RareData and ns.RareData.rares or {}) do
        if type(row[2]) == "string" then names[row[2]] = true end
    end
    LevelUp.rares = names
    return names
end

--- One named mob, not a camp of them: "Grek the Mauler", "Captain Grek".
function LevelUp.IsNamed(name)
    if type(name) ~= "string" then return false end
    -- One word, then "the": not "Druid of the Fang".
    if name:find("^%S+ the %S") then return true end
    local first = name:match("^(%S+)%s")
    return first ~= nil and LevelUp.TITLES[first] == true
end

--- Rares, named mobs, and elites, rares and bosses seen in game are never
--- ground (the owner, 2026-12-06).
function LevelUp.LeftOut(name)
    if type(name) ~= "string" then return true end
    local store = ns.db and ns.db.levelUpLeftOut
    if type(store) == "table" and store[name] ~= nil then return true end
    if LevelUp.RareNames()[name] then return true end
    return LevelUp.IsNamed(name)
end

function LevelUp.Skipped(zone, name)
    local skips = LevelUp:SkipStore().mobs[zone or ""]
    return type(skips) == "table" and skips[name] == true
end

--- How far you are from an entry's nearest spot, and the way: yards and
--- bearing, or nil.
function LevelUp.Measure(entry, here)
    local Arrow = ns.Arrow
    if not (Arrow and here and entry) then return nil end
    local map = Arrow:ZoneMap(ns.Spots.ZoneOf(entry.zone), here)
    if not map then return nil end
    local best, way
    for _, spot in ipairs(entry.spots or {}) do
        local coords = spot.coords
        if type(coords) == "table" and tonumber(coords[1]) and tonumber(coords[2]) then
            local north, west = Arrow.Offset(here, map, coords[1] / 100, coords[2] / 100)
            if north then
                local yards, bearing = Arrow.Measure(north, west)
                if not best or yards < best then best, way = yards, bearing end
            end
        end
    end
    return best, way
end

--- What a measured mob's kill is worth, as Rankings shows it, or nil.
function LevelUp.PerKill(key)
    local Rankings = ns.Rankings
    if not (Rankings and key) then return nil end
    local ok, ranking = pcall(Rankings.Entry, Rankings, key)
    if ok and type(ranking) == "table" and ranking.group == "measured" then return ranking.value end
    return nil
end

--- What Per Kill hangs on besides kills: the prices (an auction scan,
--- ZoneBoard's worth watch) and the Rankings choices (Vendor Prices,
--- Exclude Rarity, My Data Only; Rankings.outsideVersion). Rankings:Entry
--- follows those choices, so Per Kill asks again when one moves.
function LevelUp.Prices()
    local Rankings = ns.Rankings
    return tostring(Board().worthVersion or 0) .. ":" .. tostring(Rankings and Rankings.outsideVersion or 0)
end

-- Per Kill kept by key and kills, so a kill asks Rankings again only for
-- the mob killed; an auction scan or a Rankings choice clears it.
LevelUp.perKills = {}

function LevelUp:CachedPerKill(key, kills)
    local kept = self.perKills[key]
    local prices = LevelUp.Prices()
    if kept and kept.kills == kills and kept.version == prices then return kept.value end
    local value = LevelUp.PerKill(key)
    self.perKills[key] = { kills = kills, value = value, version = prices }
    return value
end

--- Mobs still to measure first, nearest first; then measured ones by Per
--- Kill, best first. Ranks 1 to 3 among the measured get their medal.
function LevelUp.Order(rows)
    table.sort(rows, function(a, b)
        if a.measured ~= b.measured then return not a.measured end
        if not a.measured then
            if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
            if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
            if a.kills ~= b.kills then return a.kills > b.kills end
            return a.name < b.name
        end
        if (a.perKill ~= nil) ~= (b.perKill ~= nil) then return a.perKill ~= nil end
        if a.perKill and b.perKill and a.perKill ~= b.perKill then return a.perKill > b.perKill end
        return a.name < b.name
    end)
    local rank = 0
    for _, row in ipairs(rows) do
        if row.measured and row.perKill then
            rank = rank + 1
            row.rank = rank
        else
            row.rank = nil
        end
    end
    return rows
end

--- The stamp the rows are laid out by.
function LevelUp:Stamp(zone, level, list)
    return table.concat({ tostring(zone), tostring(level), tostring(list and list.stamp),
        tostring(list and list.ready), tostring(self.version), tostring(Board().version or 0),
        LevelUp.Prices() }, "|")
end

--- The zone's rows in your band, in order, laid out again only when the
--- stamp moved. Returns a view: { state, zone, low, high, level, rows }.
--- state: "dungeon", "wait" (the zone's mobs are still being laid out),
--- "empty" or "ready". `now` lays the zone's list out at once (the tests).
function LevelUp:View(now)
    if Tracker().InInstance() then return { state = "dungeon" } end
    local zone = Board().Here()
    local low, high, level = LevelUp.Band()
    if not zone then return { state = "empty" } end
    local list = Board():List(zone, now)
    if not list or not list.ready then return { state = "wait", zone = zone, low = low, high = high } end
    if self.goZone == zone then self.goZone = nil end
    local stamp = self:Stamp(zone, level, list)
    local kept = self.kept
    if kept and kept.stamp == stamp then return kept end

    local here = Board().Position()
    local rows = {}
    local min = Tracker().MIN_KILLS
    for _, entry in ipairs(list.entries) do
        if LevelUp.InBand(entry, low, high) and not LevelUp.LeftOut(entry.name)
            and not LevelUp.Skipped(zone, entry.name) then
            local kills, key = Board().Kills(entry.name, zone)
            local row = {
                name = entry.name, zone = zone, location = entry.location, spots = entry.spots,
                minLevel = entry.minLevel, maxLevel = entry.maxLevel, kills = kills, key = key,
                measured = kills >= min,
            }
            if row.measured then row.perKill = self:CachedPerKill(key, kills) end
            row.yards, row.bearing = LevelUp.Measure(row, here)
            rows[#rows + 1] = row
        end
    end
    LevelUp.Order(rows)

    -- A level up that brought new mobs into the band here marks them.
    local known = self.known
    if known and known.zone == zone and level and known.level and level > known.level then
        for _, row in ipairs(rows) do
            if not known.names[row.name] then row.fresh = true end
        end
    end
    local names = {}
    for _, row in ipairs(rows) do names[row.name] = true end
    self.known = { zone = zone, level = level, names = names }

    local view = { state = #rows > 0 and "ready" or "empty", zone = zone, low = low, high = high,
        level = level, rows = rows, stamp = stamp, prices = LevelUp.Prices() }
    if #rows == 0 then
        -- Nothing here fits: the zones that do, nearest first (Go To).
        local zones, waiting = self:Away(zone, low, high, here, now)
        if waiting then return { state = "wait", zone = zone, low = low, high = high } end
        if zones and #zones > 0 then
            view.state, view.zones = "away", zones
        end
    end
    self.kept = view
    if view.state == "away" then self:GoLead(view) else self:Lead(view) end
    return view
end

--------------------------------------------------------------------------------
-- Go To: the zones that fit when the zone you stand in has none
--------------------------------------------------------------------------------

--- The zones other than `zone` with mobs in your band, one row each, nearest
--- first; zones the arrow can't measure (another continent) after, most
--- mobs first. A row is the zone's first mob by the same order as in a zone
--- (still to measure first, then Per Kill), with `away`, `count` (mobs that
--- fit), and the levels of all of them. Returns rows, or nil and true while
--- the mob spots are still being laid out.
function LevelUp:Away(zone, low, high, here, now)
    local grind = ns.Grinding
    if not (grind and low and high) then return nil end
    local mobs = grind.Kept and grind:Kept()
    if not mobs and now then mobs = grind:Mobs() end
    if not mobs then
        if grind.MobsSoon then
            mobs = grind:MobsSoon(function() LevelUp.kept = nil; Redraw() end)
        end
        if not mobs then return nil, true end
    end
    local byZone, order = {}, {}
    local LeftOut = Board().LeftOut
    for _, mob in pairs(mobs.all or {}) do
        local where = mob.zone
        if where and where ~= zone and not LevelUp.ZoneSkipped(where) and LevelUp.InBand(mob, low, high)
            and not LeftOut(mob) and not LevelUp.LeftOut(mob.name) and not LevelUp.Skipped(where, mob.name) then
            local names = byZone[where]
            if not names then
                names = {}
                byZone[where] = names
                order[#order + 1] = where
            end
            local entry = names[mob.name]
            if not entry then
                entry = { name = mob.name, zone = where, spots = {}, location = mob.location }
                names[mob.name] = entry
            end
            entry.spots[#entry.spots + 1] = mob
            local min = tonumber(mob.minLevel)
            local max = tonumber(mob.maxLevel) or min
            if min then
                entry.minLevel = math.min(entry.minLevel or min, min)
                entry.maxLevel = math.max(entry.maxLevel or max, max)
            end
        end
    end
    local min = Tracker().MIN_KILLS
    local zones = {}
    for _, where in ipairs(order) do
        local rows = {}
        local lowest, highest
        for _, entry in pairs(byZone[where]) do
            local kills, key = Board().Kills(entry.name, where)
            entry.kills, entry.key, entry.measured = kills, key, kills >= min
            if entry.measured then entry.perKill = self:CachedPerKill(key, kills) end
            entry.yards, entry.bearing = LevelUp.Measure(entry, here)
            rows[#rows + 1] = entry
            lowest = math.min(lowest or entry.minLevel, entry.minLevel)
            highest = math.max(highest or entry.maxLevel, entry.maxLevel)
        end
        LevelUp.Order(rows)
        local first = rows[1]
        local nearest
        for _, row in ipairs(rows) do
            if row.yards and (not nearest or row.yards < nearest) then nearest = row.yards end
        end
        zones[#zones + 1] = {
            away = true, zone = where, name = first.name, location = first.location, spots = first.spots,
            kills = first.kills, key = first.key, measured = first.measured, perKill = first.perKill,
            yards = first.yards, bearing = first.bearing, nearest = nearest,
            count = #rows, minLevel = lowest, maxLevel = highest,
        }
    end
    table.sort(zones, function(a, b)
        local ay, by = a.nearest, b.nearest
        if (ay ~= nil) ~= (by ~= nil) then return ay ~= nil end
        if ay and by and ay ~= by then return ay < by end
        if a.count ~= b.count then return a.count > b.count end
        return a.zone < b.zone
    end)
    return zones
end

--- The Go To lead: the zone you picked with Take Me There, else the
--- nearest. Never a chat line or a sound: you are not in a fight there.
function LevelUp:GoLead(view)
    if self.zone ~= view.zone then self.zone = view.zone end
    self.current, self.moveOn = nil, nil
    local lead = view.zones[1]
    for _, row in ipairs(view.zones) do
        if row.zone == self.goZone then lead = row break end
    end
    view.lead, view.mode = lead, "go"
    return lead
end

--------------------------------------------------------------------------------
-- The lead line
--------------------------------------------------------------------------------

local function Find(rows, name)
    if not name then return nil end
    for _, row in ipairs(rows or {}) do
        if row.name == name then return row end
    end
    return nil
end

local function PairKey(from, to) return tostring(from) .. "|" .. tostring(to) end

function LevelUp.Stayed(zone, from, to)
    local stays = LevelUp.stays[zone or ""]
    return stays ~= nil and stays[PairKey(from, to)] == true
end

--- Work out the lead line for `view`: view.lead (a row) and view.mode
--- ("kill" or "move"). A new Move On sends its alert and turns the arrow.
function LevelUp:Lead(view)
    local rows = view.rows or {}
    if self.zone ~= view.zone then
        self.zone, self.current, self.moveOn = view.zone, nil, nil
    end
    local first = rows[1]
    if not first then
        self.current, self.moveOn = nil, nil
        view.lead, view.mode = nil, nil
        return nil
    end

    local current = Find(rows, self.current)
    if not current then
        self.current, self.moveOn = first.name, nil
        current = first
        self:Aim(current)
        view.lead, view.mode = current, "kill"
        return current
    end

    local move = self.moveOn
    if move then
        local to = Find(rows, move.to)
        if to and to ~= current then
            if to.kills > (move.kills or 0) or (to.yards and to.yards <= LevelUp.ARRIVE) then
                self.current, self.moveOn = to.name, nil
                view.lead, view.mode = to, "kill"
                return to
            end
            if to == first then
                view.lead, view.mode = to, "move"
                return to
            end
        end
        self.moveOn = nil
    end

    if first ~= current and (current.measured or first.fresh)
        and not LevelUp.Stayed(view.zone, current.name, first.name) then
        self.moveOn = { from = current.name, to = first.name, kills = first.kills }
        view.lead, view.mode = first, "move"
        self:MoveOnStarted(first)
        return first
    end
    view.lead, view.mode = current, "kill"
    return current
end

--- The way as a word in the player's language: "east".
function LevelUp.Way(bearing)
    local Arrow = ns.Arrow
    if not (Arrow and Arrow.Compass and bearing) then return nil end
    local word = Arrow.Compass(bearing)
    return word and L[word] or nil
end

--- The chat line: "Move on to Elder Stranglethorn Tiger, 280 yd east."
function LevelUp.MoveOnLine(row)
    if not (row and row.yards) then return nil end
    local way = LevelUp.Way(row.bearing)
    if not way then return nil end
    return L.Format("Move on to %s, %s %s.", row.name, ns.Arrow.Yards(row.yards), way)
end

function LevelUp:MoveOnStarted(row)
    self:Aim(row)
    if not LevelUp.AlertOn() then return end
    local line = LevelUp.MoveOnLine(row)
    if line then ns.Print(line) end
    if not (ns.Muted and ns.Muted()) and type(rawget(_G, "PlaySound")) == "function" then
        pcall(PlaySound, self.SOUND, "Master")
    end
end

--------------------------------------------------------------------------------
-- The arrow
--------------------------------------------------------------------------------

--- True while the arrow is up and points at a Level Up mob (you asked for
--- it). Put away by its close gem or on arrival (Arrow:Arrived), it waits
--- for Show the Way again.
function LevelUp.Asked()
    local Arrow = ns.Arrow
    local camp = Arrow and Arrow.grind
    return type(camp) == "table" and camp.levelUp ~= nil and Arrow.IsOn() == true
end

--- The arrow at `row`'s spots.
function LevelUp:ShowWay(row)
    if not (row and ns.Arrow and ns.Arrow.Grind) then return false end
    local camp = Board():Camp(row)
    if not camp then return false end
    camp.zoneBoard = nil
    camp.levelUp = row.name
    camp.label = row.location or ns.Spots.Show(row.zone)
    local ok, done = pcall(ns.Arrow.Grind, ns.Arrow, camp)
    Redraw()
    return ok and done or false
end

--- Turn an arrow you asked for to `row`; the first visit waits for Show
--- the Way.
function LevelUp:Aim(row)
    if not LevelUp.Asked() or not row then return false end
    if ns.Arrow.grind.levelUp == row.name then return false end
    return self:ShowWay(row)
end

function LevelUp:ForgetArrow()
    if not LevelUp.Asked() then return false end
    ns.Arrow:StopGrind()
    Redraw()
    return true
end

--------------------------------------------------------------------------------
-- Buttons and the row menu
--------------------------------------------------------------------------------

local function Changed()
    LevelUp.version = LevelUp.version + 1
    LevelUp.kept = nil
end

--- Skip a mob in this zone. Kept for this character between sessions.
function LevelUp:Skip(name, zone)
    zone = zone or self.zone or Board().Here()
    if not (zone and name) then return false end
    local kept = self.kept
    if kept and kept.state == "away" and zone ~= kept.zone then
        -- A zone on the Go To list: the whole zone.
        self:SkipStore(true).zones[zone] = true
        if self.goZone == zone then self.goZone = nil end
        Changed()
        self:View()
        Redraw()
        return true
    end
    local mobs = self:SkipStore(true).mobs
    if type(mobs[zone]) ~= "table" then mobs[zone] = {} end
    mobs[zone][name] = true
    if self.current == name then self.current = nil end
    if self.moveOn and (self.moveOn.to == name or self.moveOn.from == name) then self.moveOn = nil end
    Changed()
    local view = self:View()
    if view.lead then self:Aim(view.lead) end
    Redraw()
    return true
end

--- Stay Here: keep killing the mob you are on.
function LevelUp:StayHere()
    local move = self.moveOn
    if not move then return false end
    local zone = self.zone
    self.stays[zone] = self.stays[zone] or {}
    self.stays[zone][PairKey(move.from, move.to)] = true
    self.moveOn = nil
    Changed()
    local view = self:View()
    if view.lead then self:Aim(view.lead) end
    Redraw()
    return true
end

--- Take Me There: this mob is the one you are on, and the arrow points at it.
function LevelUp:TakeMeThere(row)
    if not row then return false end
    if row.away then
        -- A zone on the Go To list: it leads, and the arrow takes you there.
        self.goZone = row.zone
        Changed()
        self:ShowWay(row)
        return true
    end
    self.current, self.moveOn = row.name, nil
    Changed()
    self:ShowWay(row)
    return true
end

--- Bring Back a mob skipped in `zone`, or with `isZone` a zone skipped on
--- the Go To list. The saved skip is taken off for this character.
function LevelUp:BringBack(name, zone, isZone)
    local store = self:SkipStore()
    if isZone then
        if store.zones[zone] ~= true then return false end
        store.zones[zone] = nil
    else
        local mobs = zone and store.mobs[zone]
        if not (type(mobs) == "table" and mobs[name] == true) then return false end
        mobs[name] = nil
        if next(mobs) == nil then store.mobs[zone] = nil end
    end
    Changed()
    local view = self:View()
    if view.lead then self:Aim(view.lead) end
    Redraw()
    return true
end

--- Everything this character skipped, for the Skipped window: every
--- skipped mob in any zone, sorted by name then zone, then every zone
--- skipped on the Go To list, sorted by name. Returns { { name, zone, isZone } }.
function LevelUp:SkippedAll()
    local store = self:SkipStore()
    local mobs, zones = {}, {}
    for zone, names in pairs(store.mobs) do
        if type(names) == "table" then
            for name, on in pairs(names) do
                if on == true then mobs[#mobs + 1] = { name = name, zone = zone } end
            end
        end
    end
    for zone, on in pairs(store.zones) do
        if on == true then zones[#zones + 1] = { name = zone, zone = zone, isZone = true } end
    end
    table.sort(mobs, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.zone) < tostring(b.zone)
    end)
    table.sort(zones, function(a, b) return a.name < b.name end)
    local out = {}
    for _, entry in ipairs(mobs) do out[#out + 1] = entry end
    for _, entry in ipairs(zones) do out[#out + 1] = entry end
    return out
end

--- Show Skipped: the small window with a Bring Back by each skip (the
--- owner said build it as mocked up, 2026-12-06).
function LevelUp:ShowSkipped()
    if not (ns.LevelUpSkipped and ns.LevelUpSkipped.Show) then return false end
    ns.LevelUpSkipped:Show()
    return true
end

--- Right-click on a mob: Take Me There, Skip and Show Skipped. What you
--- skipped lives in its own window, not in the menu (the owner, 2026-12-06).
function LevelUp:RowMenu(row)
    if not (ns.HideMenu and row and row.name) then return false end
    return ns.HideMenu:Open({
        { kind = "action", text = L["Take Me There"], run = function() LevelUp:TakeMeThere(row) end },
        { kind = "action", text = L["Skip"], run = function() LevelUp:Skip(row.name, row.zone) end },
        { kind = "action", text = L["Show Skipped"], run = function() LevelUp:ShowSkipped() end },
    })
end

--- Right-click on the mini panel's top bar: Show Skipped alone, so the
--- window opens even when every row is skipped and none is left to click.
function LevelUp:HeadMenu()
    if not ns.HideMenu then return false end
    return ns.HideMenu:Open({
        { kind = "action", text = L["Show Skipped"], run = function() LevelUp:ShowSkipped() end },
    })
end

--------------------------------------------------------------------------------
-- What moves the rows
--------------------------------------------------------------------------------

--- A kill (Logic/Tracker.lua): the kills in the band here moved.
function LevelUp:Killed(name, place)
    if not LevelUp.IsOn() or type(name) ~= "string" then return end
    local zone = place and ns.Spots.English(place)
    if self.kept and zone and self.kept.zone ~= zone then return end
    if self.kept and not Find(self.kept.rows, name) then return end
    Changed()
    Redraw()
end

--- A window on screen asks once a second: the yards of the rows, and
--- whether you reached the Move On mob. Never lays the rows out, unless a
--- Rankings choice moved Per Kill. When the lead line moved it draws every
--- window that is open (the view and the mini panel both ask; the second
--- to ask heard nothing and kept saying Move On) and returns true.
function LevelUp:Tick()
    local view = self.kept
    if view and view.prices and view.prices ~= LevelUp.Prices() then
        self.kept = nil
        Redraw()
        return true
    end
    if view and view.state == "away" then
        local here = Board().Position()
        for _, row in ipairs(view.zones) do row.yards, row.bearing = LevelUp.Measure(row, here) end
        return false
    end
    if not view or view.state ~= "ready" then return false end
    local here = Board().Position()
    for _, row in ipairs(view.rows) do row.yards, row.bearing = LevelUp.Measure(row, here) end
    local move = self.moveOn
    if move then
        local to = Find(view.rows, move.to)
        if to and to.yards and to.yards <= LevelUp.ARRIVE then
            self:Lead(view)
            Redraw()
            return true
        end
    end
    return false
end

function LevelUp:OnEnable()
    local function Moved()
        LevelUp.kept = nil
        Redraw()
    end
    ns.RegisterEvent(self, "PLAYER_LEVEL_UP", function()
        -- The new level reaches UnitLevel a moment later.
        if C_Timer and C_Timer.After then C_Timer.After(1, Moved) else Moved() end
    end)
    ns.RegisterEvent(self, "ZONE_CHANGED_NEW_AREA", function()
        if LevelUp.IsOn() and Board().Freshen then
            -- The zone's mobs, laid out over frames; they redraw when ready.
            local grind = ns.Grinding
            if grind and grind.MobsSoon then grind:MobsSoon(function() LevelUp.kept = nil; Redraw() end) end
        end
        Moved()
    end)
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", Moved)
end

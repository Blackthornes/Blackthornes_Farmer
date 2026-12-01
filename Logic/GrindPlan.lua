-- Blackthornes Farmer -- Logic/GrindPlan.lua
-- Grind to 60 (the owner said build it, 2026-12-01, from in-game mockups
-- whose words he approved): a third tab on the Zone Board, GRIND TO 60,
-- that walks you through every mob near your level.
--
--   The band   mobs from Rankings.NEAR_BELOW (3) levels under you to
--              NEAR_ABOVE (2) over. It moves when you level.
--   Measured   20 or more of your own kills of that mob on that zone's line
--              (ZoneBoard.Kills, the Zone Board's own count).
--   The order  Grind Order: (grindPlanOrder), New Mobs First by default:
--                new   new mobs here (nearest camp first), new mobs in other
--                      zones (nearest zone first, your side or shared), then
--                      your best measured mob near your level, any zone.
--                zone  new mobs here, then your best mob here; other zones
--                      only when this one has nothing near your level.
--                best  your best mob; new mobs only until one is measured.
--                near  the closest camp near your level, new or measured.
--   Left out   everything the Zone Board leaves out (ZoneBoard.LeftOut),
--              the shipped rares, elites the game marks (learned through
--              ZoneBoard:Learn) and named mobs by a name test
--              (GrindPlan.IsNamed). Show Again brings back the named ones
--              of a zone (grindPlanKeep) and its skipped mobs.
--
-- Take Me There starts a run (session only): the arrow points at the mob's
-- camp (Arrow:Grind, marked grindPlan). A 20th kill on the mob aimed at
-- moves on after the fight (Move On by Itself:), with a chat line; a new
-- zone asks first (Ask Before a New Zone:); every mob measured shows a
-- note. When the arrow is put away (its close gem, TomTom, another arrow)
-- the run is forgotten for good: nothing aims it again until the player
-- presses Take Me There.
--
-- Smooth play: the plan (who is in the band, by camp) is laid out from the
-- Grind tab's kept mob spots, BUDGET a frame, and kept by a stamp (level,
-- zone, data, hides, skips, what was learned). Kills are read fresh when
-- the order is worked out, which is a few hundred table look ups. Worth
-- for "your best" is kept until a scan or a new measured mob. Nothing here
-- runs on a timer.
--
-- Kill rewards stay secret: no gold, drop rates or XP on this tab. "Your
-- best" is only a rank from your own kills.
--
-- Saved, account wide, never rename them (the old Grind to 60's keys,
-- grindTo60*, grindElites, are never reused):
--   grindPlan         nil off, true on (Grind to 60:)
--   grindPlanOrder    nil "new", else "zone", "best" or "near"
--   grindPlanMoveOn   nil on, false off (Move On by Itself:)
--   grindPlanAsk      nil on, false off (Ask Before a New Zone:)
--   grindPlanElites   [mob] = true, elites the game marked
--   grindPlanKeep     [zone][mob] = true, named mobs brought back
--   zoneBoardTab      "grind" while the tab shows (Logic/ZoneBoard.lua)

local _, ns = ...
local L = ns.L

local GrindPlan = ns.NewModule("GrindPlan")

GrindPlan.BUDGET = 150
GrindPlan.ORDERS = { "new", "zone", "best", "near" }
-- How many camps the tab shows by name (NOW, NEXT, THEN).
GrindPlan.SHOWN = 3

-- Words that make a name a title: one mob, not a camp of them.
GrindPlan.TITLES = {
    Captain = true, Lord = true, Lady = true, Overlord = true, Foreman = true, Chief = true,
    Chieftain = true, King = true, Queen = true, Prince = true, Princess = true, Baron = true,
    Baroness = true, Commander = true, General = true, Sergeant = true, Lieutenant = true,
    Marshal = true, Warlord = true, Admiral = true, Duke = true, Magistrate = true, Mayor = true,
    Sir = true, Count = true, Countess = true, Archmage = true, Matriarch = true, Patriarch = true,
    Thane = true, Taskmaster = true, Boss = true,
}

local function Board() return ns.ZoneBoard end
local function Spots() return ns.Spots end
local function Need() return ns.Tracker.MIN_KILLS end

local function Fighting()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function Redraw()
    if Fighting() then
        GrindPlan.waiting = true
        return
    end
    if ns.ZoneBoardUI and ns.ZoneBoardUI.Refresh then pcall(ns.ZoneBoardUI.Refresh, ns.ZoneBoardUI) end
end

local function Settings()
    if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

--- The switch alone: true once ticked.
function GrindPlan.Ticked() return ns.db ~= nil and ns.db.grindPlan == true end

--- On: ticked, with the Zone Board it lives on.
function GrindPlan.IsOn()
    return GrindPlan.Ticked() and Board() ~= nil and Board().IsOn() and true or false
end

function GrindPlan:SetOn(on)
    if not ns.db then return end
    ns.db.grindPlan = on and true or nil
    if not on then
        self:Stop()
        if ns.db.zoneBoardTab == "grind" then ns.db.zoneBoardTab = nil end
    end
    self.plan = nil
    if ns.ZoneBoardUI and ns.ZoneBoardUI.Retab then pcall(ns.ZoneBoardUI.Retab, ns.ZoneBoardUI) end
    Redraw()
    Settings()
end

function GrindPlan.Order()
    local order = ns.db and ns.db.grindPlanOrder
    for _, key in ipairs(GrindPlan.ORDERS) do
        if key == order then return key end
    end
    return "new"
end

function GrindPlan:SetOrder(order)
    if not ns.db then return end
    local known = false
    for _, key in ipairs(GrindPlan.ORDERS) do known = known or key == order end
    ns.db.grindPlanOrder = (known and order ~= "new") and order or nil
    Redraw()
    Settings()
end

--- The menu's names, in ORDERS order.
function GrindPlan.OrderNames()
    return { L["New Mobs First"], L["This Zone First"], L["Best Mob First"], L["Nearest First"] }
end

--- The line under each order: what it does.
function GrindPlan.OrderLine(order)
    if order == "zone" then return L["New mobs here, then your best mob here."] end
    if order == "best" then return L["Your best mob near your level."] end
    if order == "near" then return L["The closest camp, new or done."] end
    return L["New mobs here first, then other zones."]
end

function GrindPlan.MoveOnOn() return not (ns.db and ns.db.grindPlanMoveOn == false) end
function GrindPlan:SetMoveOn(on)
    if not ns.db then return end
    if on then ns.db.grindPlanMoveOn = nil else ns.db.grindPlanMoveOn = false end
end

function GrindPlan.AskOn() return not (ns.db and ns.db.grindPlanAsk == false) end
function GrindPlan:SetAsk(on)
    if not ns.db then return end
    if on then ns.db.grindPlanAsk = nil else ns.db.grindPlanAsk = false end
end

--------------------------------------------------------------------------------
-- The level band
--------------------------------------------------------------------------------

--- Your level, or nil when the client won't say.
function GrindPlan.Level()
    if type(UnitLevel) ~= "function" then return nil end
    local ok, value = pcall(UnitLevel, "player")
    local read = ok and ns.Harvest and ns.Harvest.ReadableNumber and ns.Harvest.ReadableNumber(value) or nil
    -- At PLAYER_LEVEL_UP the client still gives the old level for a moment:
    -- the event's level wins until it catches up.
    local told = GrindPlan.toldLevel
    if told and (not read or read < told) then return told end
    if read and read > 0 then return read end
    return nil
end

--- The band for `level`: low and high.
function GrindPlan.Band(level)
    local R = ns.Rankings
    local below, above = R and R.NEAR_BELOW or 3, R and R.NEAR_ABOVE or 2
    return math.max(1, level - below), level + above
end

--- Does a mob of levels `min` to `max` meet the band? A boss (-1) or a
--- mob with no level never does.
function GrindPlan.InBand(min, max, low, high)
    min, max = tonumber(min), tonumber(max)
    if not min or min < 0 then return false end
    max = max or min
    return min <= high and max >= low
end

--------------------------------------------------------------------------------
-- Who is left out
--------------------------------------------------------------------------------

local function Words(name)
    local words = {}
    for word in name:gmatch("%S+") do words[#words + 1] = word end
    return words
end

--- What the name test reads across every mob: how many places each name
--- is seen at, and how many names start or end with each word.
function GrindPlan.NewIndex()
    return { places = {}, seen = {}, first = {}, last = {}, names = {} }
end

--- Count one mob spot into `index`.
function GrindPlan.IndexSpot(index, mob)
    local name = mob and mob.name
    if type(name) ~= "string" then return end
    -- "hyenas and raptors" is a group row, not a mob.
    if ns.Grinding and ns.Grinding.IsGroup(name) then return end
    local place = tostring(mob.zone) .. "|" .. tostring(mob.location)
    local seen = index.seen[name]
    if not seen then
        seen = {}
        index.seen[name] = seen
        index.places[name] = 0
        local words = Words(name)
        if #words >= 2 then
            index.first[words[1]] = (index.first[words[1]] or 0) + 1
            index.last[words[#words]] = (index.last[words[#words]] or 0) + 1
        end
        index.names[#index.names + 1] = name
    end
    if not seen[place] then
        seen[place] = true
        index.places[name] = index.places[name] + 1
    end
end

--- Is `name` one named mob, not a camp of them? Seen at one place only,
--- and a title word, " the ", or two or more words whose first no other mob
--- starts with and whose last at most one other ends with.
function GrindPlan.IsNamed(name, index)
    if type(name) ~= "string" or not index then return false end
    if (index.places[name] or 0) > 1 then return false end
    if name:find(" the ", 1, true) then return true end
    local words = Words(name)
    for _, word in ipairs(words) do
        if GrindPlan.TITLES[word] then return true end
    end
    if #words < 2 then return false end
    return (index.first[words[1]] or 0) <= 1 and (index.last[words[#words]] or 0) <= 2
end

--- The shipped rares, by name.
function GrindPlan.RareNames()
    if GrindPlan.rares then return GrindPlan.rares end
    local names = {}
    for _, row in ipairs(ns.RareData and ns.RareData.rares or {}) do
        if type(row[2]) == "string" then names[row[2]] = true end
    end
    GrindPlan.rares = names
    return names
end

--- An elite the game marked (from ZoneBoard:Learn): kept once.
function GrindPlan:NoteElite(name)
    if not GrindPlan.IsOn() or type(name) ~= "string" or not ns.db then return end
    if type(ns.db.grindPlanElites) ~= "table" then ns.db.grindPlanElites = {} end
    if ns.db.grindPlanElites[name] then return end
    ns.db.grindPlanElites[name] = true
    self.version = (self.version or 0) + 1
end

--- A named mob brought back in `zone` with Show Again.
function GrindPlan.Kept(zone, name)
    local keep = ns.db and type(ns.db.grindPlanKeep) == "table" and ns.db.grindPlanKeep[zone]
    return type(keep) == "table" and keep[name] == true or false
end

--- Why a mob spot is off the plan, or nil when it is on it.
function GrindPlan.LeftOut(mob, index)
    local why = Board().LeftOut(mob)
    if why then return why end
    local name = mob.name
    if GrindPlan.RareNames()[name] then return "rare" end
    local elites = ns.db and type(ns.db.grindPlanElites) == "table" and ns.db.grindPlanElites
    if elites and elites[name] then return "elite" end
    if GrindPlan.IsNamed(name, index) and not GrindPlan.Kept(mob.zone, name) then return "named" end
    return nil
end

--- Show Again: the mobs skipped in `zone` and its named mobs come back.
function GrindPlan:ShowAgain(zone)
    if type(zone) ~= "string" or not ns.db then return end
    local plan = self.plan
    local named = {}
    for name, why in pairs(plan and plan.zone == zone and plan.leftHere or {}) do
        if why == "named" then named[#named + 1] = name end
    end
    if #named > 0 then
        if type(ns.db.grindPlanKeep) ~= "table" then ns.db.grindPlanKeep = {} end
        ns.db.grindPlanKeep[zone] = type(ns.db.grindPlanKeep[zone]) == "table" and ns.db.grindPlanKeep[zone] or {}
        for _, name in ipairs(named) do ns.db.grindPlanKeep[zone][name] = true end
        self.version = (self.version or 0) + 1
    end
    Board():Unskip(zone)
end

--------------------------------------------------------------------------------
-- The plan
--------------------------------------------------------------------------------

--- The side zones (Logic/GatherToCap.lua): you are never sent to the other
--- side's own zones.
local function SideZones()
    return ns.GatherToCap and ns.GatherToCap.SIDE_ZONES or {}
end

local function PlayerSide()
    if ns.GatherToCap and ns.GatherToCap.PlayerSide then return ns.GatherToCap.PlayerSide() end
    return nil
end

local function Stamp(level, zone)
    local grind = ns.Grinding
    return table.concat({ tostring(level), tostring(zone), tostring(grind and grind.cacheShape or ""),
        tostring(GrindPlan.version or 0), tostring(Board().version or 0),
        tostring(ns.DB and ns.DB.hiddenVersion or 0), tostring(PlayerSide()) }, "|")
end

local function NewPlan(level, zone, stamp)
    local low, high = GrindPlan.Band(level)
    return { level = level, low = low, high = high, zone = zone, stamp = stamp, side = PlayerSide(),
        entries = {}, byKey = {}, camps = {}, byCamp = {}, leftHere = {}, index = GrindPlan.NewIndex() }
end

--- Put one mob spot on the plan, after the index is whole.
local function Collect(plan, mob)
    if type(mob.name) ~= "string" or type(mob.zone) ~= "string" then return end
    if not GrindPlan.InBand(mob.minLevel, mob.maxLevel, plan.low, plan.high) then return end
    if Board().Skipped(mob.zone, mob.name) then return end
    local owner = SideZones()[mob.zone]
    if owner and plan.side and owner ~= plan.side and mob.zone ~= plan.zone then return end
    local why = GrindPlan.LeftOut(mob, plan.index)
    if why then
        if mob.zone == plan.zone then plan.leftHere[mob.name] = why end
        return
    end
    local key = mob.zone .. "|" .. mob.name
    local entry = plan.byKey[key]
    if not entry then
        entry = { name = mob.name, zone = mob.zone, spots = {}, planKey = key }
        plan.byKey[key] = entry
        plan.entries[#plan.entries + 1] = entry
    end
    entry.spots[#entry.spots + 1] = mob
    entry.minLevel = math.min(entry.minLevel or mob.minLevel, mob.minLevel)
    local max = mob.maxLevel or mob.minLevel
    entry.maxLevel = math.max(entry.maxLevel or max, max)
    if mob.location and not entry.location then entry.location = mob.location end

    local campKey = mob.zone .. "|" .. tostring(mob.location or "")
    local camp = plan.byCamp[campKey]
    if not camp then
        camp = { key = campKey, zone = mob.zone, location = mob.location, entries = {}, spots = {}, has = {} }
        plan.byCamp[campKey] = camp
        plan.camps[#plan.camps + 1] = camp
    end
    camp.spots[#camp.spots + 1] = mob
    if not camp.has[key] then
        camp.has[key] = true
        camp.entries[#camp.entries + 1] = entry
    end
end

local function Finish(plan)
    -- A name left out at any spot here (a dungeon, say) leaves the plan, its
    -- camps too: an entry kept on a camp is never counted, and its missing
    -- kills stopped the order being worked out.
    local gone = {}
    for index = #plan.entries, 1, -1 do
        local entry = plan.entries[index]
        if entry.zone == plan.zone and plan.leftHere[entry.name] then
            table.remove(plan.entries, index)
            plan.byKey[entry.planKey] = nil
            gone[entry] = true
        end
    end
    if next(gone) then
        for index = #plan.camps, 1, -1 do
            local camp = plan.camps[index]
            for at = #camp.entries, 1, -1 do
                local entry = camp.entries[at]
                if gone[entry] then
                    table.remove(camp.entries, at)
                    camp.has[entry.planKey] = nil
                end
            end
            if #camp.entries == 0 then
                table.remove(plan.camps, index)
                plan.byCamp[camp.key] = nil
            end
        end
    end
    table.sort(plan.entries, function(a, b)
        if a.zone ~= b.zone then return a.zone < b.zone end
        return a.name < b.name
    end)
    for _, camp in ipairs(plan.camps) do
        table.sort(camp.entries, function(a, b) return a.name < b.name end)
    end
    table.sort(plan.camps, function(a, b) return a.key < b.key end)
    plan.ready = true
    GrindPlan.worth = nil
    return plan
end

local function MobSpots(mobs)
    return mobs and mobs.all or {}
end

--- The plan for `level` (yours when nil) where you stand, kept until its
--- stamp moves. `now` lays it out at once (a 20th kill, a level, the tests);
--- else BUDGET mob spots a frame and `ready` says when.
function GrindPlan:Plan(now, level)
    level = level or GrindPlan.Level()
    local zone = Board().Here()
    if not level then return nil end
    local stamp = Stamp(level, zone)
    local kept = self.plan
    if kept and kept.stamp == stamp and (kept.ready or self.building == stamp) then return kept end
    local grind = ns.Grinding
    local mobs = grind and ((grind.Kept and grind:Kept()) or nil)
    if grind and not mobs then
        if now or not grind.MobsSoon then
            mobs = grind:Mobs()
        else
            mobs = grind:MobsSoon(function() GrindPlan.plan = nil; Redraw() end)
        end
        if not mobs then return kept end
        stamp = Stamp(level, zone)
    end
    local all = MobSpots(mobs)
    if now then
        local plan = NewPlan(level, zone, stamp)
        for _, mob in pairs(all) do GrindPlan.IndexSpot(plan.index, mob) end
        for _, mob in pairs(all) do Collect(plan, mob) end
        self.plan = Finish(plan)
        self.building = nil
        return self.plan
    end
    if self.building ~= stamp then self:Build(level, zone, stamp, all) end
    -- Laid out at once (a client whose timers run at once): use it now.
    if self.plan and self.plan.ready and self.plan.stamp == stamp then return self.plan end
    if kept and kept.ready then return kept end
    return nil
end

--- Lay the plan out over frames: the name index first, then the band.
function GrindPlan:Build(level, zone, stamp, all)
    self.building = stamp
    local keys = {}
    for key in pairs(all) do keys[#keys + 1] = key end
    local plan = NewPlan(level, zone, stamp)
    local pass, index = 1, 1
    local function Step()
        if GrindPlan.building ~= stamp then return end
        local budget = GrindPlan.BUDGET
        while budget > 0 do
            if index > #keys then
                if pass == 2 then
                    GrindPlan.plan = Finish(plan)
                    GrindPlan.building = nil
                    Redraw()
                    return
                end
                pass, index = 2, 1
            end
            local mob = all[keys[index]]
            if mob then
                if pass == 1 then GrindPlan.IndexSpot(plan.index, mob) else Collect(plan, mob) end
            end
            index = index + 1
            budget = budget - 1
        end
        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(0, Step)
        else
            Step()
        end
    end
    Step()
end

--------------------------------------------------------------------------------
-- Distances
--------------------------------------------------------------------------------

--- A camp's spots on the world grid, worked out once: { { continent,
--- north, west } }, or false when the client won't place them.
local function Points(camp, here)
    if camp.points ~= nil then return camp.points end
    local Arrow = ns.Arrow
    local map = Arrow and here and Arrow:ZoneMap(Spots().ZoneOf(camp.zone), here)
    if not map then return nil end
    local points = {}
    for _, spot in ipairs(camp.spots) do
        local coords = spot.coords
        if type(coords) == "table" and tonumber(coords[1]) and tonumber(coords[2]) then
            local continent, north, west = Arrow.WorldPos(map, coords[1] / 100, coords[2] / 100)
            if continent then points[#points + 1] = { continent, north, west } end
        end
    end
    camp.points = #points > 0 and points or false
    return camp.points
end

--- Yards and bearing from `here` to a camp's nearest spot, or nil.
function GrindPlan.CampWay(camp, here)
    if not (camp and here) then return nil end
    local points = here.continent and Points(camp, here)
    if points then
        local best, bearing
        for _, point in ipairs(points) do
            if point[1] == here.continent then
                local yards, way = ns.Arrow.Measure(point[2] - here.north, point[3] - here.west)
                if not best or yards < best then best, bearing = yards, way end
            end
        end
        return best, bearing
    end
    -- No world grid: the map you are on only (the Zone Board's way).
    return Board().Yards({ zone = camp.zone, spots = camp.spots }, here), nil
end

--------------------------------------------------------------------------------
-- The order
--------------------------------------------------------------------------------

--- Each entry's kills, read fresh.
local function Fresh(entry)
    entry.kills, entry.key = Board().Kills(entry.name, entry.zone)
    entry.done = entry.kills >= Need()
end

local function Nearer(a, b)
    if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
    if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
    return a.key < b.key
end

--- Your measured mobs near your level, best first: { entry, camp, value }.
--- Worth is kept until a scan or a new measured mob (GrindPlan.worth).
local function Ranked(plan, measured)
    local kept = GrindPlan.worth
    if kept and kept.stamp == plan.stamp and kept.count == #measured then return kept.list end
    local list = {}
    for _, item in ipairs(measured) do
        local ok, ranking = pcall(ns.Rankings.Entry, ns.Rankings, item.entry.key)
        if ok and ranking and ranking.group == "measured" and ranking.value then
            list[#list + 1] = { entry = item.entry, camp = item.camp, value = ranking.value }
        end
    end
    GrindPlan.worth = { stamp = plan.stamp, count = #measured, list = list }
    return list
end

--- The camp an entry is nearest at.
local function HomeCamp(plan, entry)
    local best
    for _, camp in ipairs(plan.camps) do
        if camp.has[entry.planKey] and (not best or Nearer(camp, best)) then best = camp end
    end
    return best
end

local function SortEntries(entries)
    table.sort(entries, function(a, b)
        if (a.done and true or false) ~= (b.done and true or false) then return not a.done end
        if a.kills ~= b.kills then return a.kills > b.kills end
        return a.name < b.name
    end)
    return entries
end

--- The plan in the order picked: { items = { { camp, step, entries } },
--- here, elsewhere, elseZone, elseCount, best, measured, total, hereTotal }.
--- `step` is "here", "elsewhere", "best" or "near". Cheap: kills and yards
--- are read for the entries and camps in the band only.
function GrindPlan:Sequence(plan, here, order)
    plan = plan or self:Plan()
    order = order or GrindPlan.Order()
    local out = { items = {}, here = 0, elsewhere = 0, measured = 0, total = 0, hereTotal = 0, ranked = {} }
    if not (plan and plan.ready) then return out end
    for _, entry in ipairs(plan.entries) do
        Fresh(entry)
        out.total = out.total + 1
        if entry.done then out.measured = out.measured + 1 end
        if entry.zone == plan.zone then out.hereTotal = out.hereTotal + 1 end
    end
    for _, camp in ipairs(plan.camps) do camp.yards, camp.bearing = GrindPlan.CampWay(camp, here) end

    -- New mobs, by camp.
    local newHere, newElse, zoneNear, zoneCount = {}, {}, {}, {}
    local measured = {}
    for _, camp in ipairs(plan.camps) do
        local open = {}
        for _, entry in ipairs(camp.entries) do
            if not entry.done then open[#open + 1] = entry end
        end
        if #open > 0 then
            local item = { camp = camp, entries = SortEntries(open) }
            if camp.zone == plan.zone then
                item.step = "here"
                newHere[#newHere + 1] = item
            else
                item.step = "elsewhere"
                newElse[#newElse + 1] = item
                local near = zoneNear[camp.zone]
                if camp.yards and (not near or camp.yards < near) then zoneNear[camp.zone] = camp.yards end
            end
        end
    end
    for _, entry in ipairs(plan.entries) do
        if entry.done then
            measured[#measured + 1] = { entry = entry, camp = HomeCamp(plan, entry) }
        elseif entry.zone == plan.zone then
            out.here = out.here + 1
        else
            out.elsewhere = out.elsewhere + 1
            zoneCount[entry.zone] = (zoneCount[entry.zone] or 0) + 1
        end
    end
    table.sort(newHere, function(a, b) return Nearer(a.camp, b.camp) end)
    -- Other zones: the nearest zone first, then its camps nearest first.
    table.sort(newElse, function(a, b)
        if a.camp.zone ~= b.camp.zone then
            local na, nb = zoneNear[a.camp.zone], zoneNear[b.camp.zone]
            if (na ~= nil) ~= (nb ~= nil) then return na ~= nil end
            if na and nb and na ~= nb then return na < nb end
            return a.camp.zone < b.camp.zone
        end
        return Nearer(a.camp, b.camp)
    end)
    if newElse[1] then
        out.elseZone = newElse[1].camp.zone
        out.elseCount = zoneCount[out.elseZone] or 0
    end

    -- Your best: worth from your own kills, ties to the nearer one.
    local ranked = Ranked(plan, measured)
    table.sort(ranked, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        local ay, by = a.camp and a.camp.yards, b.camp and b.camp.yards
        if (ay ~= nil) ~= (by ~= nil) then return ay ~= nil end
        if ay and by and ay ~= by then return ay < by end
        return a.entry.name < b.entry.name
    end)
    out.ranked = ranked
    local function Best(only)
        for _, item in ipairs(ranked) do
            if item.camp and (not only or item.entry.zone == only) then
                return { camp = item.camp, step = "best", entries = { item.entry } }
            end
        end
        return nil
    end
    out.best = Best()

    local items = out.items
    local function Add(list)
        for _, item in ipairs(list) do items[#items + 1] = item end
    end
    if order == "zone" then
        Add(newHere)
        local bestHere = Best(plan.zone)
        if bestHere then items[#items + 1] = bestHere end
        if out.hereTotal == 0 then
            Add(newElse)
            if out.best then items[#items + 1] = out.best end
        end
    elseif order == "best" then
        if out.best then
            items[#items + 1] = out.best
        else
            Add(newHere)
            Add(newElse)
        end
    elseif order == "near" then
        local near = {}
        for _, camp in ipairs(plan.camps) do
            local all = {}
            for _, entry in ipairs(camp.entries) do all[#all + 1] = entry end
            near[#near + 1] = { camp = camp, step = "near", entries = SortEntries(all) }
        end
        table.sort(near, function(a, b) return Nearer(a.camp, b.camp) end)
        Add(near)
    else
        Add(newHere)
        Add(newElse)
        if out.best then items[#items + 1] = out.best end
    end
    return out
end

--- The steps strip in the order picked: { "here", "elsewhere", "best" }.
function GrindPlan.Steps(order)
    order = order or GrindPlan.Order()
    if order == "zone" then return { "here", "best", "elsewhere" } end
    if order == "best" then return { "best", "here", "elsewhere" } end
    return { "here", "elsewhere", "best" }
end

--- The first entry the plan sends you to, skipping `skip` (a name and
--- zone) and mobs passed with Next Mob, which go last.
function GrindPlan.First(seq, skip, passed)
    local pick, pickItem, pickRound
    for _, item in ipairs(seq.items) do
        for _, entry in ipairs(item.entries) do
            local skipped = skip and entry.name == skip.name and entry.zone == skip.zone
            if not skipped and (not entry.done or item.step == "best" or item.step == "near") then
                local round = passed and passed[entry.planKey] or 0
                if not pick or round < pickRound then
                    pick, pickItem, pickRound = entry, item, round
                    if round == 0 then return pick, pickItem end
                end
            end
        end
    end
    return pick, pickItem
end

--------------------------------------------------------------------------------
-- The run
--------------------------------------------------------------------------------

function GrindPlan:Running() return self.run ~= nil end

--- Is the arrow still on the camp this run aimed? False once it was put
--- away or another arrow took it.
function GrindPlan:StillAimed()
    local Arrow = ns.Arrow
    local camp = Arrow and Arrow.grind
    return type(camp) == "table" and camp.grindPlan == true and Arrow.IsOn() and true or false
end

--- The entry the run aims at, in the plan shown.
function GrindPlan:Target(plan)
    local run = self.run
    plan = plan or self.plan
    if not (run and plan) then return nil end
    return plan.byKey[run.zone .. "|" .. run.target]
end

local function Aim(entry, item)
    local camp = item and item.camp
    if not (entry and camp) then return false end
    local arrowCamp = { zone = entry.zone, location = camp.location,
        label = camp.location or Spots().Show(entry.zone), mobs = {}, grindPlan = true }
    for _, spot in ipairs(entry.spots) do
        if spot.location == camp.location then arrowCamp.mobs[#arrowCamp.mobs + 1] = spot end
    end
    -- The others still to measure at the same camp: done together.
    for _, other in ipairs(camp.entries) do
        if other ~= entry and not other.done then
            for _, spot in ipairs(other.spots) do
                if spot.location == camp.location then arrowCamp.mobs[#arrowCamp.mobs + 1] = spot end
            end
        end
    end
    if #arrowCamp.mobs == 0 then
        for _, spot in ipairs(entry.spots) do arrowCamp.mobs[#arrowCamp.mobs + 1] = spot end
    end
    local Arrow = ns.Arrow
    if not (Arrow and Arrow.Grind) then return false end
    local ok, aimed = pcall(Arrow.Grind, Arrow, arrowCamp)
    return ok and aimed and true or false
end

local function SetRun(entry, item, passed)
    GrindPlan.run = { target = entry.name, zone = entry.zone, camp = item.camp.key, step = item.step,
        passed = passed or {}, round = 0 }
end

--- Take Me There: aim at `name` in `zone` (the first one the plan picks
--- when nil). Returns the entry, or nil when there is nothing to do.
function GrindPlan:Start(name, zone)
    if not GrindPlan.IsOn() then return nil end
    local plan = self:Plan(true)
    if not plan then return nil end
    local seq = self:Sequence(plan, Board().Position())
    local entry, item
    if name then
        for _, candidate in ipairs(seq.items) do
            for _, e in ipairs(candidate.entries) do
                if not entry and e.name == name and (not zone or e.zone == zone) then entry, item = e, candidate end
            end
        end
    end
    if not entry then entry, item = GrindPlan.First(seq) end
    self:CloseNote()
    if not entry then
        self.run = nil
        Redraw()
        return nil
    end
    -- One arrow: the Zone Board's own hunt gives way.
    if Board():Hunting() then Board():StopHunt() end
    SetRun(entry, item)
    Aim(entry, item)
    Redraw()
    return entry
end

--- Stop: the run ends and the arrow it aimed goes back to your goals.
function GrindPlan:Stop()
    self:CloseNote()
    if not self.run then return end
    self.run = nil
    if self:StillAimed() then pcall(ns.Arrow.StopGrind, ns.Arrow) end
    Redraw()
end

--- The arrow was put away: the run is forgotten, nothing aims it again.
function GrindPlan:Forget()
    self.run = nil
    self:CloseNote()
    Redraw()
end

--- Next Mob: the one after the target; with `passing` the target goes last.
function GrindPlan:NextMob(passing)
    local run = self.run
    if not run then return nil end
    if not self:StillAimed() then self:Forget(); return nil end
    if passing then
        run.round = (run.round or 0) + 1
        run.passed[run.zone .. "|" .. run.target] = run.round
    end
    local plan = self:Plan(true)
    local seq = self:Sequence(plan, Board().Position())
    local entry, item = GrindPlan.First(seq, { name = run.target, zone = run.zone }, run.passed)
    if not entry then self:Stop(); return nil end
    SetRun(entry, item, run.passed)
    self.run.round = run.round
    Aim(entry, item)
    Redraw()
    return entry
end

local function Show(text) return ns.Util and ns.Util.Colored and ns.Util.Colored("accent", text) or text end

--- How many mobs in the plan are still to measure in `zone`.
local function OpenIn(seq, zone)
    local count = 0
    for _, item in ipairs(seq.items) do
        if item.camp.zone == zone then
            for _, entry in ipairs(item.entries) do
                if not entry.done then count = count + 1 end
            end
        end
    end
    return count
end

--- The mob aimed at was measured (its 20th kill, after the fight): on to
--- the next mob, the next camp, or a note before a new zone or when every
--- mob is measured.
function GrindPlan:MoveOn()
    local run = self.run
    if not run then return nil end
    if not self:StillAimed() then self:Forget(); return nil end
    local was = { name = run.target, zone = run.zone, camp = run.camp }
    local here = Board().Position()
    local plan = self:Plan(true)
    local seq = self:Sequence(plan, here)
    local entry, item = GrindPlan.First(seq, was, run.passed)
    if not entry then self:Stop(); return nil end
    local wasCamp = plan and plan.byCamp[was.camp]
    local place = wasCamp and (wasCamp.location or Spots().Show(wasCamp.zone)) or Spots().Show(was.zone)

    if item.step == "best" and run.step ~= "best" then
        -- Every mob near your level is measured.
        self:OpenNote({ kind = "all", entry = entry, item = item })
        return entry
    end
    if item.camp.zone ~= was.zone and GrindPlan.AskOn() then
        self:OpenNote({ kind = "zone", zone = was.zone, entry = entry, item = item,
            count = OpenIn(seq, item.camp.zone) })
        return entry
    end
    if item.camp.key == was.camp then
        ns.Print(L.Format("%s is measured. On to %s, same camp.", Show(was.name), Show(entry.name)))
    else
        local to = item.camp.location or Spots().Show(item.camp.zone)
        local yards, bearing = item.camp.yards, item.camp.bearing
        if yards and bearing then
            ns.Print(L.Format("%s is done. Next camp: %s, %d yards %s.", Show(place), Show(to),
                math.floor(yards + 0.5), L[ns.Arrow.Compass(bearing)]))
        else
            ns.Print(L.Format("%s is done. Next camp: %s.", Show(place), Show(to)))
        end
    end
    SetRun(entry, item, run.passed)
    Aim(entry, item)
    Redraw()
    return entry
end

--- The note's Take Me There.
function GrindPlan:TakeNote()
    local note = self.note
    if not note then return nil end
    self.note = nil
    local entry, item = note.entry, note.item
    if ns.ZoneBoardUI and ns.ZoneBoardUI.HideNote then pcall(ns.ZoneBoardUI.HideNote, ns.ZoneBoardUI) end
    if not (entry and item) then return nil end
    if Board():Hunting() then Board():StopHunt() end
    SetRun(entry, item, self.run and self.run.passed)
    Aim(entry, item)
    Redraw()
    return entry
end

--- The note's Not Now: the run ends, the arrow goes back.
function GrindPlan:NotNow()
    self.note = nil
    if ns.ZoneBoardUI and ns.ZoneBoardUI.HideNote then pcall(ns.ZoneBoardUI.HideNote, ns.ZoneBoardUI) end
    self:Stop()
end

function GrindPlan:OpenNote(note)
    self.note = note
    if ns.ZoneBoardUI and ns.ZoneBoardUI.ShowNote then pcall(ns.ZoneBoardUI.ShowNote, ns.ZoneBoardUI, note) end
end

function GrindPlan:CloseNote()
    if not self.note then return end
    self.note = nil
    if ns.ZoneBoardUI and ns.ZoneBoardUI.HideNote then pcall(ns.ZoneBoardUI.HideNote, ns.ZoneBoardUI) end
end

--- The note's words: title and line.
function GrindPlan.NoteText(note)
    if not note then return "", "" end
    if note.kind == "all" then
        local camp = note.item and note.item.camp
        local place = camp and (camp.location or Spots().Show(camp.zone)) or ""
        return L["You've measured them all"],
            L.Format("Your best mob near your level is %s at %s. Farmer will send you there until new mobs come in at your next level.",
                note.entry.name, place)
    end
    local to = note.item and note.item.camp.zone
    return L.Format("%s is done", Spots().Show(note.zone)),
        L.Format("You finished every mob near your level here. %s has %d you haven't done yet.",
            Spots().Show(to), note.count or 0)
end

--------------------------------------------------------------------------------
-- A kill, a level
--------------------------------------------------------------------------------

--- A new kill of `name` in the client's `place` zone (from ZoneBoard:Killed).
--- One row's bar moves; the 20th kill of the mob aimed at moves the run on.
function GrindPlan:Killed(name, place)
    if not GrindPlan.IsOn() or type(name) ~= "string" then return end
    local zone = place and Spots().English(place)
    if not zone then return end
    local kills = Board().Kills(name, zone)
    if ns.ZoneBoardUI and ns.ZoneBoardUI.GrindKilled then
        pcall(ns.ZoneBoardUI.GrindKilled, ns.ZoneBoardUI, name, zone, kills)
    end
    if kills ~= Need() then return end
    -- A new measured mob: "your best" is worked out again.
    GrindPlan.worth = nil
    local run = self.run
    if run and run.target == name and run.zone == zone then
        if not self:StillAimed() then self:Forget(); return end
        if not GrindPlan.MoveOnOn() then Redraw(); return end
        if Fighting() then run.moveOn = true else self:MoveOn() end
    else
        Redraw()
    end
end

--- How many entries of `after` were not in `before` (names by zone).
function GrindPlan.Joined(before, after)
    local count = 0
    for key in pairs(after and after.byKey or {}) do
        if not (before and before.byKey[key]) then count = count + 1 end
    end
    return count
end

--- You levelled: the band moves, the plan is laid out again and a cheer
--- says how many mobs joined.
function GrindPlan:LevelUp(level)
    if not GrindPlan.IsOn() then return end
    level = tonumber(level) or GrindPlan.Level()
    if not level then return end
    GrindPlan.toldLevel = level
    local before = self.plan
    local after = self:Plan(true, level)
    if not after then return end
    local low, high = GrindPlan.Band(level)
    local line = L.Format("Level %d! Mobs from %d to %d count now.", level, low, high)
    local joined = before and before.ready and GrindPlan.Joined(before, after) or 0
    if joined > 0 then line = line .. " " .. L.Format("%d new mobs joined the plan.", joined) end
    ns.Print(line)
    -- The mob aimed at went grey: on to the next.
    local run = self.run
    if run and not after.byKey[run.zone .. "|" .. run.target] then self:NextMob() end
    Redraw()
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

function GrindPlan:OnEnable()
    ns.RegisterEvent(self, "PLAYER_LEVEL_UP", function(_, _, level)
        GrindPlan:LevelUp(level)
    end)
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        local run = GrindPlan.run
        if run and run.moveOn then
            run.moveOn = nil
            GrindPlan:MoveOn()
        end
        if GrindPlan.waiting then
            GrindPlan.waiting = nil
            Redraw()
        end
    end)
end

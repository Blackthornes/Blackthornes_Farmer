-- Blackthornes Farmer -- Logic/PolestarGrind.lua
-- Grind to 60 as its own tab in Polestar's guide panel (the owner,
-- 2026-12-06: at the mob, Polestar said "Guide complete" in place of the
-- kill count).
--
-- With Polestar picked under "Arrow:" and a Grind to 60 lead followed, the
-- lead goes to a "Grind to 60" tab, not the shared Blackthornes tab
-- (Logic/Polestar.lua). Its first step is the lead: a goto to the mob's
-- spot, a kill goal for the mob, and a note with your kills ("Kills: 10/20"
-- while it is still to measure). Polestar ends a step of gotos when you get
-- there; the kill goal holds the step open, so the tab stays on the mob.
-- The steps after it are the mobs (or Go To zones) Grind to 60 lists next.
--
-- It moves on only when Grind to 60 does: a new lead (Move On, Skip, Take Me
-- There, a level up) opens the tab again on it; a kill only swaps the steps
-- (ReplaceSteps) so the count moves.
--
-- Put away: the player closing the tab is Forget Arrow (never brought back);
-- Forget Arrow, the red X or another arrow picked closes the tab. A tab
-- Polestar will not open (six tabs open) leaves the arrow as it was and is
-- asked again after RETRY seconds.
--
-- Polestar is GPL; nothing of it is copied. The calls are the ones
-- Logic/Polestar.lua already uses, all inside a pcall:
--   Polestar.Lookup.RegisterPlanner(kind, build), Polestar.Lookup.Guide,
--   Polestar.API.ReplaceSteps (API.version 1), Polestar.Engine.TabIds,
--   Engine.GetTabs and Engine.CloseTab. A goal `{ t = "kill", target }`
--   with no quest is one the player ticks: it never ends by itself.
--
-- Smooth play: steps are made again only when their short key (the lead,
-- its kills, the rows after it) changed. Nothing runs on a timer.

local _, ns = ...
local L = ns.L

local PolestarGrind = ns.NewModule("PolestarGrind")

local KIND, ID = "blackthornesgrind", "1"
local GUIDE = "lookup/" .. KIND .. "/" .. ID
PolestarGrind.GUIDE = GUIDE
PolestarGrind.RETRY = 10
PolestarGrind.NEXT = 4   -- steps after the lead

local function Now()
    local ok, now = pcall(function() return GetTime() end)
    return ok and tonumber(now) or 0
end

local function Polestar()
    local link = ns.Polestar
    if not (link and link.board and link.board.api) then return nil end
    return link.board.api.Polestar()
end

--- True when Polestar is the arrow picked and there.
function PolestarGrind.Picked()
    local link = ns.Polestar
    if not (link and type(link.ArrowBy) == "function") then return false end
    local ok, by = pcall(link.ArrowBy)
    return ok and by == "polestar"
end

--------------------------------------------------------------------------------
-- The steps
--------------------------------------------------------------------------------

--- Grind to 60's rows as they stand: the view laid out last, else laid out
--- now. Nil when it has none.
local function View()
    local LevelUp = ns.LevelUp
    if not LevelUp then return nil end
    local view = LevelUp.kept
    if not view then
        local ok, made = pcall(LevelUp.View, LevelUp)
        view = ok and made or nil
    end
    return type(view) == "table" and view or nil
end

--- The rows a view lists: the mobs here, or the zones to go to.
local function Rows(view)
    if not view then return {} end
    if view.state == "away" then return view.zones or {} end
    return view.rows or {}
end

local function Find(rows, name, zone)
    for _, row in ipairs(rows) do
        if row.name == name and (zone == nil or row.zone == zone) then return row end
    end
    return nil
end

--- Where on the map a row's first spot is: map, x, y (0 to 100), or nil.
--- A mob on another continent has no place the arrow can measure, so it
--- takes its zone's own map: Polestar plans the trip there (2026-12-21).
local function RowPoint(row)
    local spot = type(row.spots) == "table" and row.spots[1] or nil
    if type(spot) ~= "table" then return nil end
    local Arrow = ns.Arrow
    local okHere, here = pcall(Arrow.Here, Arrow)
    local ok, target = pcall(Arrow.SpotTarget, Arrow, spot, okHere and here or nil, 1)
    if ok and type(target) == "table" and type(target.map) == "number"
        and type(target.x) == "number" and type(target.y) == "number" then
        return target.map, target.x * 100, target.y * 100
    end
    -- Only a far one: in the zone you stand in, a spot with no coords has
    -- nothing to point at, and its step names the zone instead.
    if not (ok and type(target) == "table" and target.far) then return nil end
    local okZone, map, x, y = pcall(ns.Spots.ZonePoint, spot)
    if not (okZone and map) then return nil end
    return map, x * 100, y * 100
end

--- The arrow's own place for the lead (the nearest spot): map, x, y.
local function TargetPoint(target)
    local link = ns.Polestar
    local map, x, y
    if link and link.Point then map, x, y = link.Point(target) end
    if not map then return nil end
    return map, math.max(0, math.min(100, x * 100)), math.max(0, math.min(100, y * 100))
end

--- "Kills: 10/20" while a mob is still to measure, else "Kills: 34".
function PolestarGrind.KillsLine(kills)
    kills = tonumber(kills) or 0
    local min = ns.Tracker and ns.Tracker.MIN_KILLS or 20
    if kills < min then return L.Format("Kills: %d/%d", kills, min) end
    return ("%s %d"):format(L["Kills:"], kills)
end

--- One step for a mob: go there, kill it, the count.
local function Step(name, zone, kills, map, x, y)
    local goals = {}
    if map then
        -- Each mob its own step to Polestar, new each time the tab opens
        -- (PolestarGoals.Place, 2026-12-15).
        goals[#goals + 1] = { t = "goto", map = map, x = x, y = y, text = name,
            location = ns.PolestarGoals.Place(KIND, PolestarGrind.stamp, tostring(name) .. " " .. tostring(zone)) }
    end
    goals[#goals + 1] = { t = "kill", target = name }
    goals[#goals + 1] = { t = "note", text = PolestarGrind.KillsLine(kills) }
    if not map and zone and ns.Spots and ns.Spots.Show then
        goals[#goals + 1] = { t = "note", text = ns.Spots.Show(zone) or zone }
    end
    return { title = name, goals = goals }
end

--- The lead the arrow follows: { name, zone, kills }, from Grind to 60's
--- rows when it lists it, else from the arrow's camp.
function PolestarGrind.Lead(state)
    local camp = ns.Arrow and ns.Arrow.grind
    local name = type(camp) == "table" and camp.levelUp or nil
    if not name then return nil end
    local rows = Rows(View())
    local row = Find(rows, name, camp.zone) or Find(rows, name)
    if row then return row, rows end
    local kills = 0
    if ns.ZoneBoard and ns.ZoneBoard.Kills then
        local ok, n = pcall(ns.ZoneBoard.Kills, name, camp.zone)
        kills = ok and tonumber(n) or 0
    end
    return { name = name, zone = camp.zone, kills = kills, spots = camp.mobs }, rows
end

--- The steps: the lead first, then the rows after it.
function PolestarGrind.Steps(state)
    local lead, rows = PolestarGrind.Lead(state)
    if not lead then return {} end
    local map, x, y = TargetPoint(state and state.target)
    if not map then map, x, y = RowPoint(lead) end
    local steps = { Step(lead.name, lead.zone, lead.kills, map, x, y) }
    for _, row in ipairs(rows or {}) do
        if #steps > PolestarGrind.NEXT then break end
        if row ~= lead then
            local rmap, rx, ry = RowPoint(row)
            steps[#steps + 1] = Step(row.name, row.zone, row.kills, rmap, rx, ry)
        end
    end
    return steps
end

--- What the steps are made from, in a short line: made again only when
--- this changes.
function PolestarGrind.Key(state)
    local lead, rows = PolestarGrind.Lead(state)
    if not lead then return nil end
    local parts = { ("%s:%s:%s"):format(tostring(lead.name), tostring(lead.zone), tostring(lead.kills)) }
    local target = state and state.target
    if type(target) == "table" then
        parts[#parts + 1] = ("%s:%s:%s"):format(tostring(target.map), tostring(target.x), tostring(target.y))
    end
    local n = 0
    for _, row in ipairs(rows or {}) do
        if n >= PolestarGrind.NEXT then break end
        if row ~= lead then
            n = n + 1
            parts[#parts + 1] = ("%s:%s:%s"):format(tostring(row.name), tostring(row.zone), tostring(row.kills))
        end
    end
    return table.concat(parts, ";")
end

--------------------------------------------------------------------------------
-- The tab
--------------------------------------------------------------------------------

function PolestarGrind.Build()
    local steps = PolestarGrind.Steps(PolestarGrind.state)
    if #steps == 0 then return nil, "nothing" end
    return { title = L["Grind to 60"], steps = steps }
end

local function Plan(polestar)
    if PolestarGrind.planned then return end
    local ok = pcall(polestar.Lookup.RegisterPlanner, KIND, function()
        return PolestarGrind.Build()
    end)
    PolestarGrind.planned = ok or nil
end

local function IsOpen(polestar)
    local ok, ids = pcall(function() return polestar.Engine.TabIds() end)
    if not (ok and type(ids) == "table") then return nil end
    return ids[GUIDE] ~= nil and ids[GUIDE] ~= false
end

local function CloseTab(polestar)
    pcall(function()
        local engine = polestar.Engine
        for index, tab in ipairs(engine.GetTabs()) do
            if tab.guideId == GUIDE then
                engine.CloseTab(index, true)
                return
            end
        end
    end)
end

--- Is `state` a Grind to 60 lead Polestar should show here?
function PolestarGrind.Fits(state)
    if type(state) ~= "table" then return false end
    local mode = state.mode or "off"
    if mode == "off" or mode == "inside" or mode == "none" then return false end
    local Arrow = ns.Arrow
    local camp = Arrow and Arrow.grind
    if not (type(camp) == "table" and camp.levelUp ~= nil) then return false end
    if Arrow.pinned or Arrow.pinnedZone then return false end
    if not PolestarGrind.Picked() then return false end
    if PolestarGrind.refusedAt and Now() - PolestarGrind.refusedAt < PolestarGrind.RETRY then return false end
    return true
end

--- Show the Grind to 60 lead in its tab. True while the tab shows it (our
--- pill hides); false to let the arrow go on as before.
function PolestarGrind:Take(state)
    if not PolestarGrind.Fits(state) then
        self:Clear()
        return false
    end
    local polestar = Polestar()
    if not polestar then return false end
    Plan(polestar)

    -- The player closed the tab: Forget Arrow.
    if self.open and IsOpen(polestar) == false then
        self.open, self.key, self.lead = nil, nil, nil
        if ns.LevelUp then ns.LevelUp:ForgetArrow() end
        return true
    end

    PolestarGrind.state = state
    local camp = ns.Arrow.grind
    local lead = tostring(camp.levelUp) .. "|" .. tostring(camp.zone)
    local key = PolestarGrind.Key(state)
    if self.open and self.lead == lead then
        if key ~= self.key then
            self.key = key
            local steps = PolestarGrind.Steps(state)
            if #steps > 0 then pcall(polestar.API.ReplaceSteps, GUIDE, steps) end
        end
        return true
    end

    -- A new lead: open the tab again on it, so Polestar starts at its step.
    if self.open then CloseTab(polestar) end
    self.open = nil
    if #PolestarGrind.Steps(state) == 0 then return false end
    PolestarGrind.stamp = ns.PolestarGoals.NewStamp()
    local ok, opened = pcall(polestar.Lookup.Guide, KIND, ID)
    if ok and opened then
        self.open, self.key, self.lead, PolestarGrind.refusedAt = true, key, lead, nil
        if ns.Polestar then ns.Polestar:Clear() end
        return true
    end
    PolestarGrind.refusedAt = Now()
    if ns.Debug then ns.Debug("Polestar would not open the Grind to 60 tab:", tostring(opened)) end
    return false
end

--- Close the Grind to 60 tab, if it is open.
function PolestarGrind:Clear()
    if not self.open then return end
    self.open, self.key, self.lead = nil, nil, nil
    local polestar = Polestar()
    if polestar then CloseTab(polestar) end
end

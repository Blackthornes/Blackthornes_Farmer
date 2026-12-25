-- Blackthornes Farmer -- Logic/PolestarGoals.lua
-- Your goals as a Goals tab in Polestar's guide panel (the owner said build
-- it as mocked up, 2026-12-06; Docs/claude-notes.md, "Goal places and
-- Polestar").
--
-- With Polestar picked under "Arrow:", the goal arrow hands Polestar every
-- open goal of this character, one step each: the place a goal leads with
-- (Spots.GoalPick, the best drop chance in reach), the count, and the drop
-- chance with the place's levels. The goal followed comes first. Polestar
-- plans the trip and draws the arrow; its ‹ › buttons move between goals,
-- and clicking a goal on the Goals panel (Arrow:Follow) opens the tab again
-- on that goal. Reaching a place lets Polestar move on to the next goal, as
-- a walk list does.
--
-- Put away: the player closing the tab turns the goal arrow off (never
-- brought back); the arrow turned off closes the tab. A grinding camp or a
-- pinned place is not a goal list: those still go through the Blackthornes
-- tab (Logic/Polestar.lua). A tab Polestar will not open (six tabs open)
-- leaves the arrow as it was and is asked again after RETRY seconds.
--
-- Polestar is GPL; nothing of it is copied. The calls are the ones
-- Logic/Polestar.lua already uses, all inside a pcall:
--   Polestar.Lookup.RegisterPlanner(kind, build), Polestar.Lookup.Guide,
--   Polestar.API.ReplaceSteps (API.version 1), Polestar.Engine.TabIds,
--   Engine.GetTabs and Engine.CloseTab.
--
-- Smooth play: steps are made again only when what they show changed (a
-- short key of the goals, counts, follow and where you are), and places are
-- kept per goal until the ranking they come from changes.

local _, ns = ...
local L = ns.L

local PolestarGoals = ns.NewModule("PolestarGoals")

local KIND, ID = "blackthornesgoals", "1"
local GUIDE = "lookup/" .. KIND .. "/" .. ID
PolestarGoals.GUIDE = GUIDE
PolestarGoals.RETRY = 10

--- What a tab of `module`'s needs from Polestar; the Grind to 60 and Gather
--- Route tabs use it too.
function PolestarGoals.Tab(module, kind, guide)
    local tab = {}

    function tab.Now()
        local ok, now = pcall(function() return GetTime() end)
        return ok and tonumber(now) or 0
    end

    function tab.Polestar()
        local link = ns.Polestar
        if not (link and link.board and link.board.api) then return nil end
        return link.board.api.Polestar()
    end

    function tab.Plan(polestar)
        if module.planned then return end
        local ok = pcall(polestar.Lookup.RegisterPlanner, kind, function()
            return module.Build()
        end)
        module.planned = ok or nil
    end

    function tab.IsOpen(polestar)
        local ok, ids = pcall(function() return polestar.Engine.TabIds() end)
        if not (ok and type(ids) == "table") then return nil end
        return ids[guide] ~= nil and ids[guide] ~= false
    end

    function tab.Close(polestar)
        pcall(function()
            local engine = polestar.Engine
            for index, open in ipairs(engine.GetTabs()) do
                if open.guideId == guide then
                    engine.CloseTab(index, true)
                    return
                end
            end
        end)
    end

    return tab
end

local Tab = PolestarGoals.Tab(PolestarGoals, KIND, GUIDE)

local function Clock()
    local ok, now = pcall(function() return time() end)
    return ok and tonumber(now) or 0
end

local opens = 0

--- A new name for a tab opened again: the time and a count, so it is new
--- in this session and the next. Also used by the Grind to 60 and Gather
--- Route tabs.
function PolestarGoals.NewStamp()
    opens = opens + 1
    return ("%d.%d"):format(Clock(), opens)
end

--- A goto's own `location` for Polestar. Polestar knows a step by its
--- goals' verbs and ids, a goto's by its `location`, else its map, and
--- keeps a step's check mark in its save. With the map alone, every place in
--- one zone was one step to it, so a place reached checked off the next one
--- there at once (2026-12-15, as Logic/Polestar.lua's FILE_VERSION 2 does
--- for the shared tab). `part` tells the steps of one tab apart; `stamp` is
--- new each time the tab is opened.
function PolestarGoals.Place(kind, stamp, part)
    return ("Blackthornes %s %s %s"):format(tostring(kind), tostring(stamp or 0), tostring(part))
end

--- True when Polestar is the arrow picked and there.
function PolestarGoals.Picked()
    local link = ns.Polestar
    if not (link and type(link.ArrowBy) == "function") then return false end
    local ok, by = pcall(link.ArrowBy)
    return ok and by == "polestar"
end

--------------------------------------------------------------------------------
-- The steps
--------------------------------------------------------------------------------

local places = {}

--- The place a goal leads with: Spots.GoalPick, kept until its ranking's
--- inputs change.
function PolestarGoals.PickFor(item)
    local player = ns.Spots:Player()
    local key = ns.Spots.Stamp(player)
    local kept = places[item]
    if kept and kept.key == key then return kept.pick end
    local ok, _, _, pick = pcall(ns.Spots.For, ns.Spots, item, player)
    pick = ok and type(pick) == "table" and pick or nil
    places[item] = { key = key, pick = pick }
    return pick
end

--- "24% drop chance, level 40 to 42", or nil with no chance known.
function PolestarGoals.ChanceLine(spot)
    local rate = tonumber(spot.measured) or tonumber(spot.chance)
    if not rate then return nil end
    local chance = ns.Tracker.FormatChance(rate)
    local low, high = tonumber(spot.minLevel), tonumber(spot.maxLevel)
    if low and high and high ~= low then
        return L.Format("%s drop chance, level %d to %d", chance, low, high)
    elseif low then
        return L.Format("%s drop chance, level %d", chance, low)
    end
    return L.Format("%s drop chance", chance)
end

--- Where on the map a place is: map, x, y (0 to 100), or nil.
function PolestarGoals.Point(spot)
    local Arrow = ns.Arrow
    local okHere, here = pcall(Arrow.Here, Arrow)
    local ok, target = pcall(Arrow.SpotTarget, Arrow, spot, okHere and here or nil, 1)
    local map, x, y
    if ok and type(target) == "table" and type(target.map) == "number"
        and type(target.x) == "number" and type(target.y) == "number" then
        map, x, y = target.map, target.x, target.y
    elseif ok and type(target) == "table" and target.far then
        -- On another continent: its zone's own map; Polestar plans the trip.
        local okZone
        okZone, map, x, y = pcall(ns.Spots.ZonePoint, spot)
        if not (okZone and map) then return nil end
    else
        return nil
    end
    return map, math.max(0, math.min(100, x * 100)), math.max(0, math.min(100, y * 100))
end

--- The goals in the tab: the one followed first, then the rest as the
--- panel lists them; a goal with no place to go to last.
function PolestarGoals.Goals()
    local Arrow = ns.Arrow
    local okOpen, open = pcall(Arrow.OpenGoals, Arrow)
    open = okOpen and type(open) == "table" and open or {}
    local okLead, lead = pcall(Arrow.Goal, Arrow)
    lead = okLead and lead or nil
    local list = {}
    if lead then list[1] = lead end
    for _, goal in ipairs(open) do
        if goal ~= lead and not goal.grind then list[#list + 1] = goal end
    end
    return list
end

--- One step per goal, for Polestar.
function PolestarGoals.Steps()
    local steps, later = {}, {}
    for _, goal in ipairs(PolestarGoals.Goals()) do
        local item = goal.item
        local spot = PolestarGoals.PickFor(item)
        local goals = {}
        local map, x, y
        if spot then map, x, y = PolestarGoals.Point(spot) end
        if map then
            goals[#goals + 1] = { t = "goto", map = map, x = x, y = y, text = spot.name or item,
                location = PolestarGoals.Place(KIND, PolestarGoals.stamp, item) }
        end
        goals[#goals + 1] = { t = "note", text = ("%s  %d / %d"):format(item, tonumber(goal.have) or 0,
            tonumber(goal.target) or 0) }
        local line = spot and PolestarGoals.ChanceLine(spot)
        if line then goals[#goals + 1] = { t = "note", text = line } end
        if spot and not map and spot.zone then
            goals[#goals + 1] = { t = "note", text = ("%s, %s"):format(spot.name or "?", ns.Spots.Show(spot.zone) or spot.zone) }
        end
        local step = { title = item, goals = goals }
        if map then steps[#steps + 1] = step else later[#later + 1] = step end
    end
    for _, step in ipairs(later) do steps[#steps + 1] = step end
    return steps
end

--- What the steps are made from, in a short line: made again only when
--- this changes.
function PolestarGoals.Key()
    local parts = {}
    for _, goal in ipairs(PolestarGoals.Goals()) do
        parts[#parts + 1] = ("%s:%s:%s"):format(goal.item, tostring(goal.have), tostring(goal.target))
    end
    local player = ns.Spots:Player()
    local Gathering, Harvest = ns.Gathering, ns.Harvest
    parts[#parts + 1] = table.concat({ tostring(player.zone), tostring(player.level),
        tostring(Gathering and Gathering.spotsVersion or 0), tostring(Harvest and Harvest.changes or 0) }, "|")
    return table.concat(parts, ";")
end

--------------------------------------------------------------------------------
-- The tab
--------------------------------------------------------------------------------

function PolestarGoals.Build()
    local steps = PolestarGoals.Steps()
    if #steps == 0 then return nil, "nothing" end
    return { title = L["Goals"], steps = steps }
end

--- Is `state` a goal list Polestar should show here? A goal followed, not
--- a grinding camp or a pinned place, with Polestar picked.
function PolestarGoals.Fits(state)
    if type(state) ~= "table" or type(state.goal) ~= "table" then return false end
    local mode = state.mode or "off"
    if mode == "off" or mode == "inside" or mode == "none" then return false end
    local Arrow = ns.Arrow
    if Arrow.grind or Arrow.pinned or Arrow.pinnedZone then return false end
    if not PolestarGoals.Picked() then return false end
    if PolestarGoals.refusedAt and Tab.Now() - PolestarGoals.refusedAt < PolestarGoals.RETRY then return false end
    return true
end

--- Show `state`'s goals in the Goals tab. True while the tab shows them
--- (our pill hides); false to let the arrow go on as before.
function PolestarGoals:Take(state)
    if not PolestarGoals.Fits(state) then
        self:Clear()
        return false
    end
    local polestar = Tab.Polestar()
    if not polestar then return false end
    Tab.Plan(polestar)

    -- The player closed the tab: the goal arrow is put away.
    if self.open and Tab.IsOpen(polestar) == false then
        self.open, self.key, self.lead = nil, nil, nil
        ns.Arrow:SetOn(false)
        return true
    end

    local lead = state.goal.item
    local key = PolestarGoals.Key()
    if self.open and self.lead == lead then
        if key ~= self.key then
            self.key = key
            local steps = PolestarGoals.Steps()
            if #steps > 0 then pcall(polestar.API.ReplaceSteps, GUIDE, steps) end
        end
        return true
    end

    -- A new goal followed (a card clicked): open the tab again on it.
    if self.open then Tab.Close(polestar) end
    self.open = nil
    if #PolestarGoals.Steps() == 0 then return false end
    PolestarGoals.stamp = PolestarGoals.NewStamp()
    local ok, opened = pcall(polestar.Lookup.Guide, KIND, ID)
    if ok and opened then
        self.open, self.key, self.lead, PolestarGoals.refusedAt = true, key, lead, nil
        if ns.Polestar then ns.Polestar:Clear() end
        return true
    end
    PolestarGoals.refusedAt = Tab.Now()
    if ns.Debug then ns.Debug("Polestar would not open the Goals tab:", tostring(opened)) end
    return false
end

--- Close the Goals tab, if it is open.
function PolestarGoals:Clear()
    if not self.open then return end
    self.open, self.key, self.lead = nil, nil, nil
    local polestar = Tab.Polestar()
    if polestar then Tab.Close(polestar) end
end

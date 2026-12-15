-- Blackthornes Farmer -- Logic/PolestarRoute.lua
-- Gather Route as its own tab in Polestar's guide panel (the owner,
-- 2026-12-08: at the first node Polestar said "Guide complete" and showed no
-- next stop, while the route window still listed more).
--
-- Why the shared Blackthornes tab (Logic/Polestar.lua) could not do it:
-- Polestar knows a step by its goals' kinds and maps, so every goto on one
-- map reads as the same step. Once the first stop was reached, the next
-- stop handed in with ReplaceSteps took the done mark of the one before,
-- and the guide stayed complete.
--
-- So with Polestar picked under "Arrow:" and a Gather Route running, the
-- route goes to a "Gather Route" tab: the stop the arrow points at first,
-- then the stops after it. Each time the route moves on (a stop reached,
-- picked or skipped, or a nearer one picked as you walk) the tab is opened
-- again on the new stop, which starts it fresh in its own place. It keeps
-- going until the route is stopped.
--
-- Put away: the player closing the tab stops the route; Stop, the red X or
-- another arrow taking over closes the tab. A tab Polestar will not open (six
-- tabs open) leaves the arrow as it was and is asked again after RETRY
-- seconds.
--
-- Polestar is GPL; nothing of it is copied. The calls are the ones
-- Logic/Polestar.lua already uses, all inside a pcall:
--   Polestar.Lookup.RegisterPlanner(kind, build), Polestar.Lookup.Guide,
--   Polestar.Engine.TabIds, Engine.GetTabs and Engine.CloseTab.
--
-- Smooth play: the tab is opened again only when the stop the arrow points
-- at changed. Nothing runs on a timer here.

local _, ns = ...
local L = ns.L

local PolestarRoute = ns.NewModule("PolestarRoute")

local KIND, ID = "blackthornesroute", "1"
local GUIDE = "lookup/" .. KIND .. "/" .. ID
PolestarRoute.GUIDE = GUIDE
PolestarRoute.RETRY = 10
PolestarRoute.NEXT = 4   -- stops after the one the arrow points at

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
function PolestarRoute.Picked()
    local link = ns.Polestar
    if not (link and type(link.ArrowBy) == "function") then return false end
    local ok, by = pcall(link.ArrowBy)
    return ok and by == "polestar"
end

--------------------------------------------------------------------------------
-- The steps
--------------------------------------------------------------------------------

local function Clamp(v) return math.max(0, math.min(100, v * 100)) end

local function Step(spot)
    local title = tostring(spot.node or "?")
    return {
        title = title,
        -- Each stop its own step to Polestar, new each time the tab opens
        -- (PolestarGoals.Place, 2026-12-15).
        goals = { { t = "goto", map = spot.map, x = Clamp(spot.x), y = Clamp(spot.y), text = title,
            location = ns.PolestarGoals.Place(KIND, PolestarRoute.stamp,
                ("%s %.2f %.2f"):format(tostring(spot.map), Clamp(spot.x), Clamp(spot.y))) } },
    }
end

--- The stops for the tab: the one the arrow points at, then the stops still
--- to do after it in the loop's order (back round to the start).
function PolestarRoute.Stops()
    local route = ns.GatherRoute
    if not (route and route.run) then return {} end
    local ok, plan = pcall(route.Plan, route)
    if not (ok and type(plan) == "table" and plan.nextStop) then return {} end
    local aimed = plan.nextStop
    local out = { aimed.spot }
    local stops = plan.stops or {}
    local from
    for i, stop in ipairs(stops) do
        if stop == aimed then from = i break end
    end
    if from then
        for k = 1, #stops - 1 do
            if #out > PolestarRoute.NEXT then break end
            local stop = stops[(from - 1 + k) % #stops + 1]
            if not stop.done and stop.tier ~= 4 then out[#out + 1] = stop.spot end
        end
    end
    return out
end

function PolestarRoute.Steps()
    local steps = {}
    for _, spot in ipairs(PolestarRoute.Stops()) do
        if type(spot) == "table" and type(spot.map) == "number"
            and type(spot.x) == "number" and type(spot.y) == "number" then
            steps[#steps + 1] = Step(spot)
        end
    end
    return steps
end

--------------------------------------------------------------------------------
-- The tab
--------------------------------------------------------------------------------

function PolestarRoute.Build()
    local steps = PolestarRoute.Steps()
    if #steps == 0 then return nil, "nothing" end
    return { title = L["Gather Route"], steps = steps }
end

local function Plan(polestar)
    if PolestarRoute.planned then return end
    local ok = pcall(polestar.Lookup.RegisterPlanner, KIND, function()
        return PolestarRoute.Build()
    end)
    PolestarRoute.planned = ok or nil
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

--- The route's camp, while the arrow follows a running Gather Route.
local function RouteCamp()
    local Arrow, route = ns.Arrow, ns.GatherRoute
    local camp = Arrow and Arrow.grind
    if not (type(camp) == "table" and camp.route and route and route.run and route.camp == camp) then return nil end
    return camp
end

--- Is `state` a Gather Route stop Polestar should show here?
function PolestarRoute.Fits(state)
    if type(state) ~= "table" then return false end
    local mode = state.mode or "off"
    if mode == "off" or mode == "inside" or mode == "none" then return false end
    if not RouteCamp() then return false end
    local Arrow = ns.Arrow
    if Arrow.pinned or Arrow.pinnedZone then return false end
    if not PolestarRoute.Picked() then return false end
    if PolestarRoute.refusedAt and Now() - PolestarRoute.refusedAt < PolestarRoute.RETRY then return false end
    return true
end

--- Show the route's stop in its tab. True while the tab shows it (our pill
--- hides); false to let the arrow go on as before.
function PolestarRoute:Take(state)
    if not PolestarRoute.Fits(state) then
        self:Clear()
        return false
    end
    local polestar = Polestar()
    if not polestar then return false end
    Plan(polestar)

    -- The player closed the tab: the route stops.
    if self.open and IsOpen(polestar) == false then
        self.open, self.spot = nil, nil
        if ns.GatherRoute then ns.GatherRoute:Stop() end
        return true
    end

    local spot = ns.GatherRoute.run.aimed
    if self.open and self.spot == spot then return true end

    -- A new stop: open the tab again on it, so Polestar starts it fresh.
    if #PolestarRoute.Steps() == 0 then return false end
    PolestarRoute.stamp = ns.PolestarGoals.NewStamp()
    local ok, opened = pcall(polestar.Lookup.Guide, KIND, ID)
    if ok and opened then
        self.open, self.spot, PolestarRoute.refusedAt = true, spot, nil
        if ns.Polestar then ns.Polestar:Clear() end
        return true
    end
    self.open, self.spot = nil, nil
    PolestarRoute.refusedAt = Now()
    if ns.Debug then ns.Debug("Polestar would not open the Gather Route tab:", tostring(opened)) end
    return false
end

--- Close the Gather Route tab, if it is open.
function PolestarRoute:Clear()
    if not self.open then return end
    self.open, self.spot = nil, nil
    local polestar = Polestar()
    if polestar then CloseTab(polestar) end
end

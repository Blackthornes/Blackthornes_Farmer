-- Gather Route by the walk, not the straight line (the owner, 2026-12-08):
-- with Polestar's arrow picked, its walking router prices the walks, and the
-- next stop and the loop go by them. Straight yards when Polestar isn't
-- picked, its router isn't there, is switched off or can't walk the map.
-- One batch at a time, never in a fight, a few seconds apart; a batch that
-- never answers is dropped; the loop is laid out again once.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("gatherwalks")
local check = suite.check

local ns = env.Load({ ui = true })
local GatherRoute = ns.GatherRoute

-- Stubs ---------------------------------------------------------------------
ns.Spots.Skills = function() return { Herbalism = 150 } end
local here = { 1, 0.1, 0.5 }
ns.Harvest.PlayerMapPosition = function() return here[1], here[2], here[3] end
ns.Gathering.MapSize = function() return 1000, 1000 end
local clock = 1000
ns.Gathering.Clock = function() return clock end
ns.Respawn.BackAt = function() return nil end
ns.Spots.MAP_ZONES = ns.Spots.MAP_ZONES or {}
ns.Spots.MAP_ZONES[1] = "Test Vale"
GatherRoute.ZoneHour = function() return 1000 end
GatherRoute.WorthEach = function() return 10 end
local fight = false
_G.InCombatLockdown = function() return fight end

-- World spots: map 1 is 1000 yards a side, instance 1.
_G.CreateVector2D = function(x, y) return { x = x, y = y } end
_G.C_Map = _G.C_Map or {}
_G.C_Map.GetWorldPosFromMapPos = function(_, v)
    local x, y = v.x * 1000, v.y * 1000
    return 1, { GetXY = function() return x, y end }
end

local spots = {}
ns.Gathering.Spots = function() return spots end
local function Add(x, y)
    local spot = { kind = "herb", map = 1, x = x, y = y, node = "Peacebloom" }
    spots[#spots + 1] = spot
    return spot
end
-- A sits behind a cliff: from the west it is a long way round.
local A = Add(0.2, 0.5)
local B = Add(0.3, 0.5)
Add(0.5, 0.5)
Add(0.6, 0.6)
Add(0.7, 0.5)

local by = "ours"
ns.Polestar.ArrowBy = function() return by end

-- A fake router: walks are straight, but into A from the west costs 500 more.
local jobs, cancelled = {}, {}
local available = true
local function Walk(from, to)
    local dx, dy = from.x - to.x, from.y - to.y
    local yards = math.sqrt(dx * dx + dy * dy)
    local intoA = math.abs(to.x - 200) < 0.01 and math.abs(to.y - 500) < 0.01
    if intoA and from.x < 199 then yards = yards + 500 end
    return yards
end
local engine = {
    Available = function(c) return available and c == 1 end,
    FindMany = function(c, from, targets, callback)
        local job = { c = c, from = from, targets = targets, callback = callback, yards = {} }
        jobs[#jobs + 1] = job
        return job
    end,
    Cancel = function(job) cancelled[#cancelled + 1] = job end,
}
local function Answer(job, blocked)
    local costs = {}
    for i, t in ipairs(job.targets) do
        if blocked then costs[i] = false else
            costs[i] = Walk(job.from, t)
            job.yards[i] = costs[i]
        end
    end
    job.callback(costs, nil, job)
end

local function Fresh()
    GatherRoute.walks = { costs = {}, count = 0, priced = {}, settled = {}, worlds = {}, version = 0 }
    GatherRoute.order, GatherRoute.cache = nil, nil
    jobs, cancelled = {}, {}
end

-- Straight yards unless Polestar walks ---------------------------------------
GatherRoute:Changed()
check("no router while our own arrow is picked", GatherRoute.WalkEngine() == nil)
by = "polestar"
check("no router while Polestar's isn't loaded", GatherRoute.WalkEngine() == nil)
_G.Polestar_NavEngine = engine
_G.Polestar = { Get = function(key) if key == "nav.navRouting" then return false end end }
check("no router while Polestar's walking routes are off", GatherRoute.WalkEngine() == nil)
_G.Polestar = { Get = function() return true end }
check("the router with Polestar picked and loaded", GatherRoute.WalkEngine() == engine)
by = "ours"
local plan = GatherRoute:Plan()
check("straight yards pick the stop behind the cliff", plan.nextStop and plan.nextStop.spot == A)
check("with Polestar off, a leg is straight yards",
    GatherRoute.WalkDist(1)(A, B) == GatherRoute.Yards(1, A.x, A.y, B.x, B.y))

-- Walks priced --------------------------------------------------------------
by = "polestar"
Fresh()
GatherRoute:Changed()
plan = GatherRoute:Plan()
check("before any walk is priced, the same stop as straight yards", plan.nextStop.spot == A)
GatherRoute:Start()
check("the route runs", GatherRoute.run ~= nil)
GatherRoute:Look()
check("the first batch is the walk from you", #jobs == 1 and jobs[1].from.x == 100 and jobs[1].from.y == 500,
    tostring(#jobs))
check("it prices the nearest few stops only", #jobs[1].targets == GatherRoute.WALK_FROM_HERE
    or #jobs[1].targets == #spots)
check("it walks the stop's own instance", jobs[1].c == 1)
GatherRoute:Look()
check("one batch at a time", #jobs == 1)
Answer(jobs[1])
GatherRoute.cache = nil
plan = GatherRoute:Plan()
check("the walk picks the stop that is a shorter trip", plan.nextStop and plan.nextStop.spot == B,
    plan.nextStop and tostring(plan.nextStop.spot.x))
GatherRoute:Look()
check("the arrow follows the walk's pick", GatherRoute.run.aimed == B)
check("no new batch before the gap", #jobs == 1)

fight = true
clock = clock + GatherRoute.WALK_GAP
GatherRoute:Look()
check("never a batch in a fight", #jobs == 1)
fight = false
GatherRoute:Look()
check("then each stop to its nearest", #jobs == 2 and jobs[2].from.x ~= 100)
check("a stop's batch leaves itself out", (function()
    for _, t in ipairs(jobs[2].targets) do
        if t.x == jobs[2].from.x and t.y == jobs[2].from.y then return false end
    end
    return true
end)())
Answer(jobs[2])

-- Price the rest; the loop is laid out again once.
local version = GatherRoute.walks.version
for _ = 1, 20 do
    clock = clock + GatherRoute.WALK_GAP
    local before = #jobs
    GatherRoute:Look()
    if #jobs > before then Answer(jobs[#jobs]) end
end
check("every stop priced", (function()
    for _, s in ipairs(spots) do
        if not GatherRoute.walks.priced[GatherRoute.SpotKey(s)] then return false end
    end
    return true
end)())
check("the loop is laid out again once", GatherRoute.walks.version == version + 1, tostring(GatherRoute.walks.version))
local count = #jobs
for _ = 1, 3 do
    clock = clock + GatherRoute.WALK_GAP
    GatherRoute:Look()
end
check("then no more batches or layouts while you stand still", #jobs == count
    and GatherRoute.walks.version == version + 1)
check("a priced leg is the walk", math.abs(GatherRoute.WalkDist(1)(B, A) - 100) < 0.01
    or math.abs(GatherRoute.WalkDist(1)(A, B) - 100) < 0.01)
check("the loop takes the walks", plan.loopSeconds ~= nil)

-- Moving on prices the walk from you again.
here[2] = 0.4
clock = clock + GatherRoute.WALK_GAP
GatherRoute:Look()
check("moving prices the walk from you again", #jobs == count + 1 and jobs[#jobs].from.x == 400)

-- A batch that never answers is dropped.
clock = clock + GatherRoute.WALK_WAIT + 1
GatherRoute:Look()
check("a batch that never answers is cancelled", #cancelled == 1 and cancelled[1] == jobs[#jobs])
check("and the batch out is cleared", GatherRoute.walks.job == nil)

-- No walk at all counts as far.
Fresh()
GatherRoute.walks.costs[GatherRoute.SpotKey(A)] = { [GatherRoute.SpotKey(B)] = false }
check("a leg with no walk counts as far", GatherRoute.WalkDist(1)(A, B)
    == GatherRoute.Yards(1, A.x, A.y, B.x, B.y) * GatherRoute.WALK_BLOCKED)

-- A map the router can't walk keeps straight yards and asks nothing.
Fresh()
available = false
GatherRoute:Changed()
GatherRoute:Plan()
clock = clock + GatherRoute.WALK_GAP
GatherRoute:Look()
check("no batch where the router can't walk", #jobs == 0)
available = true

-- Stopping drops the batch out.
Fresh()
clock = clock + GatherRoute.WALK_GAP
here[2] = 0.1
GatherRoute:Look()
local out = jobs[#jobs]
GatherRoute:Stop()
check("stopping the route cancels its batch", out ~= nil and cancelled[#cancelled] == out
    and GatherRoute.walks.job == nil)

-- A late answer after the stop changes nothing.
if out then Answer(out) end
check("a late answer is ignored", GatherRoute.walks.from == nil)

_G.Polestar_NavEngine, _G.Polestar = nil, nil
suite.done()

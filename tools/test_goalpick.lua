-- A goal leads with the place that drops its item most, among places you
-- can farm now: no more than 2 levels over yours (the owner, 2026-12-06).
-- Before, the nearest place won even at a low drop chance.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("goalpick")

local ns = env.Load({})
local Spots = ns.Spots

local player = { level = 40, zone = "Desolace" }
local near = { name = "Near Mob", zone = "Desolace", minLevel = 36, chance = 4, score = 1 }
local best = { name = "Rich Mob", zone = "Feralas", minLevel = 41, chance = 22, score = 9 }
local over = { name = "Big Mob", zone = "Azshara", minLevel = 45, chance = 40, score = 20 }
local unsure = { name = "Unknown Mob", zone = "Tanaris", minLevel = 40, score = 5 }
local list = { near, unsure, best, over }

suite.check("level + 2 is in reach", Spots.InReach(best, player))
suite.check("level + 5 is not", not Spots.InReach(over, player))
suite.check("a place with no level is", Spots.InReach({ name = "Any" }, player))
suite.check("a node your skill can't take is not",
    not Spots.InReach({ name = "Vein", skillShort = { needed = 175 } }, player))

local pick = Spots.GoalPick(list, player)
suite.check("the best drop chance in reach leads", pick == best, pick and pick.name)

-- A measured rate counts over the listed one.
local measured = { name = "Measured Mob", zone = "Desolace", minLevel = 38, chance = 2, measured = 30, score = 3 }
pick = Spots.GoalPick({ near, measured, best }, player)
suite.check("your own measured rate counts", pick == measured, pick and pick.name)

-- No chance known anywhere: the usual best.
local a = { name = "A", zone = "Desolace", minLevel = 38, score = 1 }
local b = { name = "B", zone = "Feralas", minLevel = 39, score = 2 }
suite.check("no chance known keeps the usual order", Spots.GoalPick({ a, b }, player) == a)

-- Nothing in reach: the usual best still shows.
suite.check("nothing in reach keeps the usual best",
    Spots.GoalPick({ over }, { level = 20 }) == over)

-- Spots:For hands the pick back third.
local spots, _, forPick = Spots:For("Copper Ore", { zone = "Westfall", level = 12 })
suite.check("Spots:For gives a pick", type(forPick) == "table" or #spots == 0)

suite.done()

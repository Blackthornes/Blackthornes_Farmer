-- Polestar's Goals tab (Logic/PolestarGoals.lua, the owner said build it as
-- mocked up, 2026-12-06). With Polestar picked, every open goal is a step in
-- one Goals tab: the followed goal first, its place, count and drop chance;
-- a goal with nowhere to point last. Counts moving swap the steps only; a
-- card clicked (Arrow:Follow) opens the tab again on that goal; the player
-- closing the tab turns the goal arrow off; another arrow picked closes it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("polestargoals")

local clock, wall = 100, 1000000
local ns = env.Load({ ui = true })
local Arrow, ArrowUI, Goals, PG = ns.Arrow, ns.ArrowUI, ns.Goals, ns.PolestarGoals

_G.GetTime = function() return clock end
_G.time = function() return wall end
local counts = {}
_G.C_Item = { GetItemCount = function(item) return counts[item] or 0 end }
_G.IsInInstance = function() return false, "none" end
_G.GetPlayerFacing = function() return 0 end

-- Two zones of the Eastern Kingdoms side by side, and Durotar across the sea.
-- World coordinates: north runs up the map, west runs left.
local MAPS = {
    [37] = { name = "Elwynn Forest", mapType = 3, parentMapID = 13, continent = 0,
        top = 0, left = 0, width = 3000, height = 2000 },
    [52] = { name = "Westfall", mapType = 3, parentMapID = 13, continent = 0,
        top = -1500, left = 2600, width = 2500, height = 1700 },
    [13] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
    [1] = { name = "Durotar", mapType = 3, parentMapID = 12, continent = 1,
        top = 0, left = 0, width = 2000, height = 2000 },
    [12] = { name = "Kalimdor", mapType = 2, parentMapID = 947 },
    [947] = { name = "Azeroth", mapType = 1 },
}

_G.CreateVector2D = function(x, y) return { x = x, y = y } end

local function WorldPos(mapID, vector)
    local map = MAPS[mapID]
    if not (map and map.width) then return nil end
    local north = map.top - vector.y * map.height
    local west = map.left - vector.x * map.width
    return map.continent, { GetXY = function() return north, west end }
end

local C_Map = _G.C_Map
C_Map.GetMapInfo = function(mapID)
    local map = MAPS[mapID]
    if not map then return nil end
    return { name = map.name, mapType = map.mapType, parentMapID = map.parentMapID, mapID = mapID }
end
C_Map.GetMapChildrenInfo = function(mapID)
    local children = {}
    for id, map in pairs(MAPS) do
        if map.parentMapID == mapID then
            children[#children + 1] = { name = map.name, mapType = map.mapType, mapID = id }
        end
    end
    return children
end
C_Map.GetWorldPosFromMapPos = WorldPos
C_Map.GetMapWorldSize = function(mapID)
    local map = MAPS[mapID]
    if map and map.width then return map.width, map.height end
    return nil
end

env.world.zone = "Elwynn Forest"
env.world.subZone = ""
env.world.mapID = 37
env.world.position = { 0.45, 0.50 }

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end


for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

ArrowUI:Build()
local frame = ArrowUI.frame
frame.IsShown = function(self) return self._shown end

-- Places, as the ranking would give them.
local PICKS = {
    ["Mageweave Cloth"] = { name = "Razorfen Thornweaver", zone = "Elwynn Forest", coords = { 50, 40 },
        chance = 24, minLevel = 40, maxLevel = 42, kind = "mob" },
    ["Runecloth"] = { name = "Defias Looter", zone = "Westfall", coords = { 30, 60 }, chance = 8,
        minLevel = 41, kind = "mob" },
    ["Heavy Silken Thread"] = { name = "trade goods vendors", zone = "any capital city", kind = "vendor" },
}
ns.Spots.For = function(_, item, player)
    local pick = PICKS[item]
    return pick and { pick } or {}, player or {}, pick
end

-- A Polestar keeping tabs and steps, as its kept calls take them.
local tabs, steps, title, opened, replaced, refuse = {}, nil, nil, 0, 0, nil
local planners = {}
local Engine = {}
function Engine.TabIds() return tabs end
function Engine.GetTabs()
    local out = {}
    for id in pairs(tabs) do out[#out + 1] = { guideId = id } end
    return out
end
function Engine.CloseTab(index)
    local tab = Engine.GetTabs()[index]
    if tab then tabs[tab.guideId] = nil end
end
_G.Polestar = { API = { version = 1 }, Lookup = {}, Engine = Engine }
function _G.Polestar.API.ReplaceSteps(id, list)
    if not tabs[id] then return false, "unknown guide" end
    if id == PG.GUIDE then steps, replaced = list, replaced + 1 end
    return true
end
function _G.Polestar.Lookup.RegisterPlanner(kind, fn) planners[kind] = fn end
function _G.Polestar.Lookup.Guide(kind, id)
    if refuse then return nil, refuse end
    local fn = planners[kind]
    if not fn then return nil, "unknown" end
    local def = fn(id)
    if not def then return nil, "nothing" end
    local gid = "lookup/" .. kind .. "/" .. tostring(id)
    tabs[gid] = true
    if gid == PG.GUIDE then steps, title, opened = def.steps, def.title, opened + 1 end
    return gid
end

-- Polestar's own key for a step: its goals' verbs and ids, the first of
-- quest, npc, item, spell, object, faction, achievement, level, location or
-- map. Two steps with one key are one step to it, and its save keeps a done
-- mark by key: a goal's place reached checked off the next goal in the same
-- zone at once (found 2026-12-15).
local function Key(step)
    local ids = {}
    for i, goal in ipairs(step.goals) do
        ids[i] = goal.t .. ":" .. tostring(goal.quest or goal.npc or goal.item or goal.spell or goal.object
            or goal.faction or goal.achievement or goal.level or goal.location or goal.map or "")
    end
    return table.concat(ids, ",")
end
local function KeyOf(list, item)
    for _, step in ipairs(list or {}) do
        if step.title == item then return Key(step) end
    end
end

local function Draw()
    clock = clock + 2
    ArrowUI:Draw(true)
end

ns.db.arrowBy = "polestar"
suite.check("Polestar is there and picked", ns.Polestar.ArrowBy() == "polestar")

Goals:Set("Mageweave Cloth", 450)
Goals:Set("Heavy Silken Thread", 42)
Goals:Set("Runecloth", 20)
ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Draw()

suite.check("the Goals tab opens", tabs[PG.GUIDE] == true and opened == 1, opened)
suite.check("named Goals", title == "Goals", tostring(title))
suite.check("our pill hides", not frame:IsShown())
suite.check("no Blackthornes tab beside it", tabs[ns.Polestar.GUIDE] == nil)
suite.check("one step per goal", steps and #steps == 3, steps and #steps)
local first = steps and steps[1] or { goals = {} }
suite.check("the followed goal first", first.title == "Mageweave Cloth", first.title)
local go = first.goals[1] or {}
suite.check("it goes to the place picked", go.t == "goto" and go.map == 37
    and math.abs(go.x - 50) < 0.01 and math.abs(go.y - 40) < 0.01 and go.text == "Razorfen Thornweaver")
suite.check("with the count", first.goals[2] and first.goals[2].text == "Mageweave Cloth  0 / 450",
    first.goals[2] and first.goals[2].text)
suite.check("and the drop chance and levels", first.goals[3]
    and first.goals[3].text == "24% drop chance, level 40 to 42", first.goals[3] and first.goals[3].text)
local last = steps and steps[3] or { goals = {} }
suite.check("a goal with nowhere to point comes last", last.title == "Heavy Silken Thread", last.title)
suite.check("with no place to go to", last.goals[1] and last.goals[1].t == "note")

local mageweaveKey, runeclothKey = KeyOf(steps, "Mageweave Cloth"), KeyOf(steps, "Runecloth")
suite.check("two goals in one zone are two steps to Polestar", mageweaveKey and runeclothKey
    and mageweaveKey ~= runeclothKey, tostring(mageweaveKey) .. " / " .. tostring(runeclothKey))

-- Nothing changed: nothing is sent again.
Draw()
replaced = 0
Draw()
Draw()
suite.check("nothing changed sends nothing", replaced == 0, replaced)

-- A count moved: the steps change in place.
counts["Mageweave Cloth"] = 31
local clothID = ns.Value:ItemID("Mageweave Cloth")
if clothID then counts[clothID] = 31 end
Goals:Update(true)
Draw()
suite.check("a count moved swaps the steps", replaced == 1 and opened == 1, replaced)
suite.check("with the new count", steps[1].goals[2].text == "Mageweave Cloth  31 / 450", steps[1].goals[2].text)
suite.check("a count moved keeps each goal's step", KeyOf(steps, "Mageweave Cloth") == mageweaveKey
    and KeyOf(steps, "Runecloth") == runeclothKey)

-- A card clicked: the tab opens again on that goal.
Arrow:Follow("Runecloth")
Draw()
suite.check("following another goal opens the tab on it", opened == 2 and steps[1].title == "Runecloth",
    steps and steps[1] and steps[1].title)
suite.check("one Goals tab still", tabs[PG.GUIDE] == true)
suite.check("the tab opened again is new steps to Polestar", KeyOf(steps, "Runecloth") ~= runeclothKey
    and KeyOf(steps, "Mageweave Cloth") ~= mageweaveKey)

-- The player closes the tab: the goal arrow is put away.
tabs[PG.GUIDE] = nil
Draw()
suite.check("closing the tab turns the goal arrow off", not Arrow.IsOn())
Draw()
suite.check("and it does not come back", tabs[PG.GUIDE] == nil and opened == 2)

-- Our own arrow picked: the tab closes and the pill shows.
ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Draw()
suite.check("on again, the tab opens", tabs[PG.GUIDE] == true)
ns.db.arrowBy = "ours"
Draw()
suite.check("another arrow picked closes the tab", tabs[PG.GUIDE] == nil)
suite.check("and our pill shows", frame:IsShown())

-- Polestar will not open the tab (six tabs open): our arrow goes on as before.
ns.db.arrowBy = "polestar"
refuse = "full"
Draw()
suite.check("a tab turned down leaves no Goals tab", tabs[PG.GUIDE] == nil)
refuse = nil
Draw()
suite.check("and is not asked again at once", tabs[PG.GUIDE] == nil)
clock = clock + PG.RETRY
Draw()
suite.check("but after a while", tabs[PG.GUIDE] == true)

-- Left as found: later suites share these globals.
_G.Polestar = nil
ns.db.arrowBy = nil

suite.done()

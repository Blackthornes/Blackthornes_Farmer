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

env.InstallMaps()

env.Enable(ns)

ArrowUI:Build()
local frame = ArrowUI.frame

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

local polestar = env.FakePolestar(PG.GUIDE)

local function KeyOf(list, item)
    for _, step in ipairs(list or {}) do
        if step.title == item then return env.StepKey(step) end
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

suite.check("the Goals tab opens", polestar.tabs[PG.GUIDE] == true and polestar.opened == 1, polestar.opened)
suite.check("named Goals", polestar.title == "Goals", tostring(polestar.title))
suite.check("our pill hides", not frame:IsShown())
suite.check("no Blackthornes tab beside it", polestar.tabs[ns.Polestar.GUIDE] == nil)
suite.check("one step per goal", polestar.steps and #polestar.steps == 3, polestar.steps and #polestar.steps)
local first = polestar.steps and polestar.steps[1] or { goals = {} }
suite.check("the followed goal first", first.title == "Mageweave Cloth", first.title)
local go = first.goals[1] or {}
suite.check("it goes to the place picked", go.t == "goto" and go.map == 37
    and math.abs(go.x - 50) < 0.01 and math.abs(go.y - 40) < 0.01 and go.text == "Razorfen Thornweaver")
suite.check("with the count", first.goals[2] and first.goals[2].text == "Mageweave Cloth  0 / 450",
    first.goals[2] and first.goals[2].text)
suite.check("and the drop chance and levels", first.goals[3]
    and first.goals[3].text == "24% drop chance, level 40 to 42", first.goals[3] and first.goals[3].text)
local last = polestar.steps and polestar.steps[3] or { goals = {} }
suite.check("a goal with nowhere to point comes last", last.title == "Heavy Silken Thread", last.title)
suite.check("with no place to go to", last.goals[1] and last.goals[1].t == "note")

local mageweaveKey, runeclothKey = KeyOf(polestar.steps, "Mageweave Cloth"), KeyOf(polestar.steps, "Runecloth")
suite.check("two goals in one zone are two steps to Polestar", mageweaveKey and runeclothKey
    and mageweaveKey ~= runeclothKey, tostring(mageweaveKey) .. " / " .. tostring(runeclothKey))

-- Nothing changed: nothing is sent again.
Draw()
polestar.replaced = 0
Draw()
Draw()
suite.check("nothing changed sends nothing", polestar.replaced == 0, polestar.replaced)

-- A count moved: the steps change in place.
counts["Mageweave Cloth"] = 31
local clothID = ns.Value:ItemID("Mageweave Cloth")
if clothID then counts[clothID] = 31 end
Goals:Update(true)
Draw()
suite.check("a count moved swaps the steps", polestar.replaced == 1 and polestar.opened == 1, polestar.replaced)
suite.check("with the new count", polestar.steps[1].goals[2].text == "Mageweave Cloth  31 / 450", polestar.steps[1].goals[2].text)
suite.check("a count moved keeps each goal's step", KeyOf(polestar.steps, "Mageweave Cloth") == mageweaveKey
    and KeyOf(polestar.steps, "Runecloth") == runeclothKey)

-- A card clicked: the tab opens again on that goal.
Arrow:Follow("Runecloth")
Draw()
suite.check("following another goal opens the tab on it", polestar.opened == 2 and polestar.steps[1].title == "Runecloth",
    polestar.steps and polestar.steps[1] and polestar.steps[1].title)
suite.check("one Goals tab still", polestar.tabs[PG.GUIDE] == true)
suite.check("the tab opened again is new steps to Polestar", KeyOf(polestar.steps, "Runecloth") ~= runeclothKey
    and KeyOf(polestar.steps, "Mageweave Cloth") ~= mageweaveKey)

-- The player closes the tab: the goal arrow is put away.
polestar.tabs[PG.GUIDE] = nil
Draw()
suite.check("closing the tab turns the goal arrow off", not Arrow.IsOn())
Draw()
suite.check("and it does not come back", polestar.tabs[PG.GUIDE] == nil and polestar.opened == 2)

-- The arrow turned off in Settings or with /farm arrow: the tab and the
-- step box go too.
do
    ns.db.arrowTurnedOff = nil
    Arrow:SetOn(true)
    Draw()
    suite.check("on, the tab is open", polestar.tabs[PG.GUIDE] == true)
    local hidden = 0
    local realHide = ns.TravelCard.Hide
    ns.TravelCard.Hide = function(...) hidden = hidden + 1 return realHide(...) end
    Arrow:SetOn(false)
    ns.TravelCard.Hide = realHide
    suite.check("turned off, its tab closes", polestar.tabs[PG.GUIDE] == nil)
    suite.check("and the step box goes", hidden > 0)
    polestar.opened = 2
end

-- Our own arrow picked: the tab closes and the pill shows.
ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Draw()
suite.check("on again, the tab opens", polestar.tabs[PG.GUIDE] == true)
ns.db.arrowBy = "ours"
Draw()
suite.check("another arrow picked closes the tab", polestar.tabs[PG.GUIDE] == nil)
suite.check("and our pill shows", frame:IsShown())

-- Polestar will not open the tab (six tabs open): our arrow goes on as before.
ns.db.arrowBy = "polestar"
polestar.refuse = "full"
Draw()
suite.check("a tab turned down leaves no Goals tab", polestar.tabs[PG.GUIDE] == nil)
polestar.refuse = nil
Draw()
suite.check("and is not asked again at once", polestar.tabs[PG.GUIDE] == nil)
clock = clock + PG.RETRY
Draw()
suite.check("but after a while", polestar.tabs[PG.GUIDE] == true)

-- Left as found: later suites share these globals.
_G.Polestar = nil
ns.db.arrowBy = nil

suite.done()

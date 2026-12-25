-- Polestar keeps a Grind to 60 lead (the owner, 2026-12-06).
--
-- With Polestar picked under "Arrow:", the Grind to 60 lead went away from
-- Polestar's Blackthornes tab a moment after the player reached the camp:
-- the arrival rule (stay a moment, then put away) turned the arrow off, so
-- Grind to 60 had nothing left to move on to the next mob or zone.
--
-- What must hold:
--   1. Polestar picked, a Grind to 60 camp reached: the step stays in the
--      tab and the arrow stays on, however long the player stays.
--   2. Grind to 60 moves on: the tab's step moves to the new mob.
--   3. Forget Arrow and the red X still put it away.
--   4. Any other camp still puts itself away on arrival.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("polestargrind")

local clock, wall = 100, 1000000

_G.TomTom, _G.BlackthornesPolestar = nil, nil
local ns = env.Load({ ui = true })
local Arrow, ArrowUI = ns.Arrow, ns.ArrowUI

_G.GetTime = function() return clock end
_G.time = function() return wall end
_G.C_Item = { GetItemCount = function() return 12 end }
_G.IsInInstance = function() return false, "none" end

local facing = 0
_G.GetPlayerFacing = function() return facing end

env.InstallMaps()

env.Enable(ns)

local function near(a, b) return a and b and math.abs(a - b) < 0.01 end

ArrowUI:Build()
local frame = ArrowUI.frame

local polestar = env.FakePolestar()
-- A Grind to 60 lead has its own tab (Logic/PolestarGrind.lua); any
-- other camp goes in the shared Blackthornes tab.
local function TabOpen() return polestar.tabs[ns.PolestarGrind.GUIDE] == true or polestar.tabs[ns.Polestar.GUIDE] == true end
local function StepX()
    local goal = polestar.steps and polestar.steps[1] and polestar.steps[1].goals[1]
    return goal and goal.x
end

ns.db.arrowBy = "polestar"

local function Camp(x, levelUp)
    env.world.position = { 0.50, 0.50 }
    local camp = { zone = "Elwynn Forest", label = "Test Camp", count = 1, levelUp = levelUp, mobs = {
        { name = levelUp or "Near Bandit", zone = "Elwynn Forest", coords = { x, 50 }, minLevel = 5, maxLevel = 6 } } }
    Arrow:Grind(camp)
    clock = clock + 10
    ArrowUI:Draw(true)
end
local function Stay(seconds)
    for _ = 1, seconds do
        clock = clock + 1.02
        ArrowUI:Refresh()
    end
end

suite.check("Polestar is the arrow", ns.Polestar.ArrowBy() == "polestar", ns.Polestar.ArrowBy())

--------------------------------------------------------------------------------
-- 1. A Grind to 60 camp reached
--------------------------------------------------------------------------------

ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Camp(50, "Near Bandit")
suite.check("there, our tab holds the camp", ArrowUI.state.mode == "arrived" and TabOpen()
    and near(StepX(), 50) and not frame:IsShown(), ArrowUI.state.mode)
Stay(10)
suite.check("it stays on after the moment there", Arrow.IsOn() and ns.LevelUp.Asked())
suite.check("and stays in Polestar's tab", TabOpen() and near(StepX(), 50), tostring(StepX()))

--------------------------------------------------------------------------------
-- 2. Grind to 60 moves on
--------------------------------------------------------------------------------

Camp(60, "Far Wolf")
suite.check("the tab's step moves to the next mob", TabOpen() and near(StepX(), 60), tostring(StepX()))
Stay(10)
suite.check("and stays there too", Arrow.IsOn() and TabOpen() and near(StepX(), 60))

--------------------------------------------------------------------------------
-- 3. Forget Arrow and the red X
--------------------------------------------------------------------------------

ns.LevelUp:ForgetArrow()
ArrowUI:Draw(true)
suite.check("Forget Arrow takes it out of Polestar", not ns.LevelUp.Asked() and not TabOpen())

Arrow:SetOn(true)
Camp(50, "Near Bandit")
suite.check("back in the tab", TabOpen())
ArrowUI:Close()
ArrowUI:Draw(true)
suite.check("the red X puts it away", not Arrow.IsOn() and not TabOpen())

--------------------------------------------------------------------------------
-- 4. Any other camp still puts itself away
--------------------------------------------------------------------------------

ns.db.arrowTurnedOff = nil
Arrow:SetOn(true)
Camp(50, nil)
suite.check("a plain camp there is in the tab", TabOpen())
Stay(5)
suite.check("then puts itself away", not Arrow.IsOn() and not TabOpen())

-- Left as found: later suites share these globals.
_G.Polestar, _G.TomTom = nil, nil
ns.db.arrowBy = nil

suite.done()

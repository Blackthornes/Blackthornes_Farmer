--------------------------------------------------------------------------------
-- The round See-Through button gives back the look it took.
--
-- The Zone Board and the Grind to 60 mini panel have no box until the
-- player picks one (2026-12-08). A click on a panel's round See-Through
-- button brings its box back so the level shows (2026-12-10), but the next
-- click, Off, left a solid box, and no click on the button brought the
-- look with no box back. Only a Panel Style pick did, which changes
-- Kills & Loot too.
--
-- What must hold:
--   1. On a panel with no box, the round button on, then off, leaves the
--      panel with no box again, however many times it is clicked.
--   2. The same on the Grind to 60 mini panel.
--   3. A level picked on the panel's own Settings row (or by the command)
--      keeps the box: the round button's Off is then solid, as the row's
--      Off is (tools/test_zoneboardseethroughrow.lua).
--   4. With Panel Style at Blackthornes, the round button's Off stays a
--      solid box.
--   5. The round button never writes Panel Style.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("roundseethroughbare")
local check = suite.check

local ns = env.Load({ ui = true })
local Style, See = ns.PanelStyle, ns.SeeThrough
local Board, Mini, LevelUp = ns.ZoneBoardUI, ns.LevelUpMini, ns.LevelUp

ns.ZoneBoard:SetOn(true)
Board:Build()
Board:Show()
_G.UnitLevel = function() return 20 end
LevelUp:SetMini(true)
Mini:Refresh()
ns.Motion:FinishAll()

local function Click(round)
    round:GetScript("OnClick")(round)
    ns.Motion:FinishAll()
end

local function NoMarks()
    return ns.db.panelBoxed == nil or next(ns.db.panelBoxed) == nil
end

-- 1. -----------------------------------------------------------------------------
local round = Board.seeRound
check("nothing saved", ns.db.panelStyle == nil and ns.db.panelBoxed == nil)
check("the board starts with no box", Style:IsBare("zoneboard") and See.states.zoneboard.bare == true)

Click(round)
check("a click turns See-Through on at More", See:Level("zoneboard") == 2)
check("and the box comes back so it shows", not Style:IsBare("zoneboard"))

Click(round)
check("the next click turns it off", See:Level("zoneboard") == 0)
check("and the box goes again", Style:IsBare("zoneboard") and See.states.zoneboard.bare == true)
check("nothing is left saved for the panel", NoMarks())

Click(round)
Click(round)
check("the same the second time round", See:Level("zoneboard") == 0 and Style:IsBare("zoneboard"))

-- 2. -----------------------------------------------------------------------------
check("the mini panel starts with no box", Style:IsBare("levelup"))
Mini:FlipSeeThrough()
ns.Motion:FinishAll()
check("its round button brings the box back", See:Level("levelup") == 2 and not Style:IsBare("levelup"))
check("the board is left alone", Style:IsBare("zoneboard"))
Mini:FlipSeeThrough()
ns.Motion:FinishAll()
check("and Off takes the box away again", See:Level("levelup") == 0 and Style:IsBare("levelup"))

-- 3. -----------------------------------------------------------------------------
See:Set("zoneboard", 1)
ns.Motion:FinishAll()
check("a pick on the row brings the box back", not Style:IsBare("zoneboard"))
Click(round)
check("the round button turns that off", See:Level("zoneboard") == 0)
check("and the row's box stays, solid", not Style:IsBare("zoneboard"))
Click(round)
check("on again at the row's level", See:Level("zoneboard") == 1 and not Style:IsBare("zoneboard"))

-- The round button first, then the row: the row's pick keeps the box.
Style:Set("quest")
ns.db.panelStyle = nil
ns.Motion:FinishAll()
check("no box again after a Panel Style pick", Style:IsBare("zoneboard") and NoMarks())
ns.db.zoneBoardSeeThrough = 0
Click(round)
See:Set("zoneboard", 3)
ns.Motion:FinishAll()
Click(round)
check("a row pick after the button keeps the box at Off",
    See:Level("zoneboard") == 0 and not Style:IsBare("zoneboard"))

-- 4. -----------------------------------------------------------------------------
Style:Set("boxed")
ns.Motion:FinishAll()
ns.db.zoneBoardSeeThrough = 0
Click(round)
check("Blackthornes style: on", See:Level("zoneboard") > 0 and not Style:IsBare("zoneboard"))
Click(round)
check("Blackthornes style: Off is a solid box", See:Level("zoneboard") == 0 and not Style:IsBare("zoneboard"))

-- 5. -----------------------------------------------------------------------------
check("the round button never writes Panel Style", ns.db.panelStyle == "boxed")

suite.done()

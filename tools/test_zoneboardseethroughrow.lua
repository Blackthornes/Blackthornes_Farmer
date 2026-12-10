-- The Zone Board's See-Through row (Settings > Panels) does something.
--
-- A player's report (2026-12-10): the Zone Board stayed see-through with
-- its See-Through at Off, and changing the setting did nothing. Since
-- 2026-12-08 the board is bare unless "boxed" is saved, and a bare panel
-- ignored its own See-Through level, so the row was dead.
--
-- What must hold:
--   1. With nothing picked, the board stays bare (the owner's default).
--   2. A pick on the board's own row brings its box back at that level:
--      Some lets the world show through, Off is solid.
--   3. Only that panel: Grind to 60 stays bare.
--   4. A later Panel Style pick wins again, for every panel.
--   5. Nothing else writes the setting.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("zoneboardseethroughrow")
local check = suite.check

local ns = env.Load({ ui = true })
local Style, See = ns.PanelStyle, ns.SeeThrough
local Board, Mini, LevelUp = ns.ZoneBoardUI, ns.LevelUpMini, ns.LevelUp

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end

ns.ZoneBoard:SetOn(true)
Board:Build()
Board:Show()
_G.UnitLevel = function() return 20 end
LevelUp:SetMini(true)
Mini:Refresh()

local zb = Style.panels.zoneboard
for _, texture in ipairs(zb.chrome) do texture._shown = true end
Style:Apply("zoneboard")
ns.Motion:FinishAll()

local function BoxShown()
    for _, texture in ipairs(zb.chrome) do
        if not texture:IsShown() then return false end
    end
    return #zb.chrome > 0
end
-- The glass parts that follow the level (not the button faces kept whole).
local function GlassAt(want)
    for _, part in ipairs(See.states.zoneboard.parts) do
        if not part.keepBare and not Near(part.texture:GetAlpha(), want) then return false end
    end
    return true
end

-- 1. -----------------------------------------------------------------------------
check("nothing saved", ns.db.panelStyle == nil and ns.db.panelBoxed == nil)
check("the board starts bare", Style:IsBare("zoneboard") and See.states.zoneboard.bare == true)

-- 2. -----------------------------------------------------------------------------
-- The mouse is off the board.
Board.frame.IsMouseOver = function() return false end
See:Set("zoneboard", 1)
ns.Motion:FinishAll()
check("a pick on the row brings the box back", not Style:IsBare("zoneboard") and BoxShown())
check("the glass shows at Some", not See.states.zoneboard.bare and GlassAt(See.LEVELS[1]))

See:Set("zoneboard", 0)
ns.Motion:FinishAll()
check("Off makes the board solid", not Style:IsBare("zoneboard") and GlassAt(1))
check("the thin yellow line goes", not zb.line:IsShown())

-- 3. -----------------------------------------------------------------------------
check("Grind to 60 stays bare", Style:IsBare("levelup"))

-- 4. -----------------------------------------------------------------------------
Style:Set("quest")
ns.Motion:FinishAll()
check("a Panel Style pick wins again", Style:IsBare("zoneboard") and See.states.zoneboard.bare == true
    and ns.db.panelBoxed == nil)

-- 5. -----------------------------------------------------------------------------
check("the row never writes Panel Style", ns.db.panelStyle == "quest")

suite.done()

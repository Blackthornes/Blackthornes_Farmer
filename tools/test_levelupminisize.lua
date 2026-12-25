-- The Grind to 60 mini panel can be made bigger or smaller (the owner's
-- report, 2026-12-06).
--
-- What must hold, as on Kills & Loot:
--   1. A corner grip drags the width; letting go saves it as
--      `levelUpMiniWidth`, and the panel opens at that width next time.
--   2. The gold grip beside the corner grows or shrinks the whole panel,
--      saved in percent as `levelUpMiniScale`; right-click is Normal.
--   3. Names wrap rather than being cut: a row grows taller for a name that
--      takes two lines.
--   4. Putting the windows back puts the size back too.
--   5. No old grindTo60* key is written.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupminisize")
local check = suite.check

local ns = env.Load({ ui = true })
-- Show More open: these checks are of the mini panel's rows
-- (only the lead shows until then, tools/test_levelupminimore.lua).
ns.db.levelUpMiniOpen = true
local LevelUp, Mini = ns.LevelUp, ns.LevelUpMini
check("the mini panel loads", LevelUp and Mini)

_G.UnitLevel = function() return 20 end
LevelUp:SetMini(true)
Mini:Refresh()
local frame = Mini.frame
-- On screen, as the client would place it.
frame._left, frame._top = 100, 800
check("the mini panel is open", frame and frame:IsShown())

-- 1. The corner grip --------------------------------------------------------------
local grip = rawget(Mini, "grip")
check("the panel has a corner grip", grip ~= nil)
local press = grip and grip:GetScript("OnMouseDown")
local release = grip and grip:GetScript("OnMouseUp")
check("the grip answers a press and a let go", type(press) == "function" and type(release) == "function")
local sizedFrom
frame.StartSizing = function(_, point) sizedFrom = point end
if press then press(grip, "LeftButton") end
check("pressing it drags the right edge only", sizedFrom == "RIGHT", tostring(sizedFrom))
frame:SetWidth(420)
local onSize = frame:GetScript("OnSizeChanged")
if onSize then onSize(frame, 420, frame:GetHeight()) end
if release then release(grip, "LeftButton") end
check("letting go saves the width", ns.db.levelUpMiniWidth == 420, tostring(ns.db.levelUpMiniWidth))
check("and the panel keeps it", frame:GetWidth() == 420, frame:GetWidth())

ns.db.levelUpMiniWidth = 5
check("too narrow is held at the least", Mini.Width() == Mini.MIN_WIDTH, Mini.Width())
ns.db.levelUpMiniWidth = 99999
check("too wide is held at the most", Mini.Width() == Mini.MAX_WIDTH, Mini.Width())
ns.db.levelUpMiniWidth = 420

-- A fresh build opens at the saved width.
Mini.frame:Hide()
Mini.frame = nil
Mini:Refresh()
check("the next time it opens at the saved width", Mini.frame:GetWidth() == 420, Mini.frame:GetWidth())
frame = Mini.frame
frame._left, frame._top = 100, 800

-- 2. The gold grip ----------------------------------------------------------------
local gold = rawget(Mini, "sizeGrip")
check("the panel has the gold size grip", gold ~= nil)
local scale = 1
frame.SetScale = function(_, value) scale = value end
frame.GetScale = function() return scale end
frame._left, frame._top = 100, 800
Mini:SetPercent(120)
check("a size is saved in percent", ns.db.levelUpMiniScale == 120, tostring(ns.db.levelUpMiniScale))
check("and drawn at it", math.abs(scale - 1.2) < 0.001, scale)
check("pinned by its top left corner", frame._point and frame._point[1] == "TOPLEFT")
local goldPress = gold and gold:GetScript("OnMouseDown")
if goldPress then goldPress(gold, "RightButton") end
check("right-click is back to Normal", math.abs(scale - 1) < 0.001 and ns.db.levelUpMiniScale == nil,
    tostring(ns.db.levelUpMiniScale))

-- 3. Names wrap, never cut --------------------------------------------------------
local row = Mini.rows[1]
row.name:SetText("A Very Long Mob Name That Takes Two Lines")
row.name.GetStringHeight = function() return 28 end
check("a two line name makes its row taller", Mini.RowHeight(row) > Mini.ROW_H, Mini.RowHeight(row))
row.name.GetStringHeight = function() return 12 end
check("a one line name keeps the row's height", Mini.RowHeight(row) == Mini.ROW_H, Mini.RowHeight(row))
check("the row names wrap", row.name:GetWordWrap())
Mini.lead.name.GetStringHeight = function() return 40 end
check("a wrapped lead name makes the lead taller", Mini.LeadHeight(Mini.lead) > 50, Mini.LeadHeight(Mini.lead))

-- 4. Putting windows back ---------------------------------------------------------
ns.db.levelUpMiniScale = 130
ns.SettingsUI:ResetPositions()
check("putting windows back resets the width", ns.db.levelUpMiniWidth == nil and frame:GetWidth() == Mini.WIDTH,
    tostring(ns.db.levelUpMiniWidth))
check("and the size", ns.db.levelUpMiniScale == nil and math.abs(scale - 1) < 0.001)
do
    -- Dragged narrow, then put back while it shows: the rows are laid out
    -- for the width it has now.
    local draw, widths = Mini.Draw, {}
    Mini.Draw = function(self, ...) widths[#widths + 1] = frame:GetWidth(); return draw(self, ...) end
    ns.db.levelUpMiniWidth = Mini.MIN_WIDTH or 200
    frame:SetWidth(ns.db.levelUpMiniWidth)
    Mini:Draw()
    widths = {}
    Mini:ResetPlace()
    check("and draws the rows again at that width", widths[#widths] == Mini.WIDTH, tostring(widths[#widths]))
    Mini.Draw = nil
    if Mini.Draw ~= draw then Mini.Draw = draw end
end

-- 5. Old keys stay unused ---------------------------------------------------------
local stray
for key in pairs(ns.db) do
    if type(key) == "string" and (key:find("^grindTo60") or key:find("^grindPlan")) then stray = key end
end
check("no old grindTo60 key is written", stray == nil, tostring(stray))

-- 6. Long names push the rows below down (the owner's report, 2026-12-06:
--    "Corrupted Bloodtalon Scythemaw" ran into the row under it) -------------------
frame:SetWidth(Mini.WIDTH)
local A = { name = "Corrupted Bloodtalon Scythemaw", rank = 1, kills = 0, zone = "Durotar" }
local B = { name = "Corrupted Mottled Boar", rank = 2, kills = 1, zone = "Durotar" }
local C = { name = "Dreadmaw Crocolisk", rank = 3, kills = 5, zone = "Durotar" }
local fake = { state = "ready", mode = "kill", lead = A, rows = { A, B, C } }
local realView = LevelUp.View
LevelUp.View = function() return fake end
Mini.lead.name.GetStringHeight = function() return 48 end      -- three lines
Mini.lead.tag.GetStringHeight = function() return 10 end
for _, r in ipairs(Mini.rows) do r.name.GetStringHeight = function() return 28 end end  -- two lines
Mini:Draw()
local first, second = Mini.rows[1], Mini.rows[2]
local leadBottom = Mini.HEAD_H + Mini.lead:GetHeight()
check("the lead line grows for a three line name", Mini.lead:GetHeight() >= 8 + 10 + 3 + 48 + 8, Mini.lead:GetHeight())
check("the first row starts under the lead line", first._point and -first._point[5] >= leadBottom,
    first._point and first._point[5])
check("a two line row is tall enough for both lines", first:GetHeight() >= 28 + 8, first:GetHeight())
check("the next row starts under it", second._point and -second._point[5] >= -first._point[5] + first:GetHeight(),
    second._point and second._point[5])
check("the panel is tall enough for all of it", frame:GetHeight() >= -second._point[5] + second:GetHeight() + 22,
    frame:GetHeight())

-- 7. The heat map eye, as on the Zone Board ----------------------------------------
local picked = {}
local realRecording, realPicked, realHas, realToggle =
    ns.Heat.Recording, ns.Heat.IsPicked, ns.Heat.HasSpots, ns.Heat.TogglePicked
ns.Heat.Recording = function() return false end
Mini:Draw()
check("each row has the eye", first.eye ~= nil and second.eye ~= nil)
check("the lead line has the eye", rawget(Mini.lead, "eye") ~= nil)
check("no eye while Kill Heat is off", not first.eye:IsShown())
ns.Heat.Recording = function() return true end
ns.Heat.IsPicked = function(_, name) return picked[name] == true end
ns.Heat.HasSpots = function() return true end
ns.Heat.TogglePicked = function(_, name) picked[name] = not picked[name] end
Mini:Eyes()
check("with Kill Heat on the eyes show", first.eye:IsShown() and Mini.lead.eye:IsShown())
check("the yards step left of the eye", first.yards._point and first.yards._point[2] == -(Mini.EYE + 8),
    first.yards._point and tostring(first.yards._point[2]))
first.eye:Click()
check("a click shows that mob's heat on the map", picked[B.name] == true)
Mini:Eyes()
check("and the eye lights", first.eye.on == true)
ns.Heat.Recording, ns.Heat.IsPicked, ns.Heat.HasSpots, ns.Heat.TogglePicked =
    realRecording, realPicked, realHas, realToggle
LevelUp.View = realView

-- 8. The plain edge of Kills & Loot, not the gold rim -------------------------------
check("no gold rim", Mini.trim == nil)
check("a plain header with the gold words", Mini.header ~= nil and Mini.title:GetText() == ns.L["Grind to 60"])

suite.done()

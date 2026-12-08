-- The Grind to 60 mini panel shows only the lead at first (the owner asked,
-- 2026-12-08): the mob to kill now, its face and name a step bigger, and
-- "Show More" at the foot opens the next mobs.
--
-- What must hold:
--   1. Nothing saved: only the lead line and its two buttons; no rows.
--   2. "Show More" shows while there are more mobs; a click opens the rows,
--      saves `levelUpMiniOpen`, and turns the words to "Show Less".
--   3. "Show Less" closes them again and clears the save.
--   4. The lead's face and name are bigger than the old compact ones.
--   5. Nothing more to show: no strip.
--   6. Borderless, the strip waits for the mouse and its words are yellow.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("levelupminimore")
local check = suite.check

local ns = env.Load({ ui = true })
local L = ns.L
local LevelUp, Mini, View = ns.LevelUp, ns.LevelUpMini, ns.LevelUpView

_G.UnitLevel = function() return 20 end

-- A view with a lead and three mobs after it.
local function Row(name, rank)
    return { name = name, rank = rank, zone = "Testwood Vale", kills = 2, need = 20, yards = 100 }
end
local lead = Row("Test Wolf", 1)
local rows = { lead, Row("Test Bear", 2), Row("Test Owl", 3), Row("Test Spider", 4) }
local view = { state = "ready", mode = "kill", lead = lead, rows = rows, style = "newmobs" }
LevelUp.View = function() return view end

check("nothing saved", ns.db.levelUpMiniOpen == nil and not Mini.IsOpen())
LevelUp:SetMini(true)
Mini:Refresh()

local function ShownRows()
    local n = 0
    for _, row in ipairs(Mini.rows) do if row:IsShown() then n = n + 1 end end
    return n
end

-- 1.
check("only the lead line shows", Mini.lead:IsShown() and ShownRows() == 0)
check("with its two buttons", Mini.first:IsShown() and Mini.second:IsShown())

-- 2.
check("Show More shows while there are more mobs", Mini.strip:IsShown()
    and Mini.strip.label:GetText() == L["Show More"])
local shut = Mini.frame:GetHeight()
Mini.strip:Click()
check("a click opens the next mobs", ShownRows() == 3 and Mini.IsOpen())
check("and keeps it open", ns.db.levelUpMiniOpen == true)
check("the words turn to Show Less", Mini.strip.label:GetText() == L["Show Less"])
check("the panel grows to hold them", Mini.frame:GetHeight() > shut)

-- 3.
Mini.strip:Click()
check("Show Less closes them", ShownRows() == 0 and not Mini.IsOpen() and ns.db.levelUpMiniOpen == nil)
check("and the panel shrinks back", Mini.frame:GetHeight() == shut)

-- 4.
check("the lead's face is bigger", View.BIG_FACE_SCALE > 1.3)
check("its words start clear of the face", Mini.lead.nameLeft == View.BIG_NAME_LEFT and View.BIG_NAME_LEFT > 60)
check("the lead is tall enough for it", Mini.lead:GetHeight() >= Mini.LEAD_MIN)

-- 5.
view.rows = { lead }
Mini:Draw()
check("nothing more to show: no strip", not Mini.strip:IsShown())
view.rows = rows
Mini:Draw()

-- 6.
check("borderless: the strip waits for the mouse", ns.PanelStyle:IsBare("levelup")
    and Mini.strip:GetAlpha() == 0)
local y = ns.PanelStyle.YELLOW
local c = Mini.strip.label._color
check("and its words are yellow", c and math.abs(c[1] - y[1]) < 0.001 and math.abs(c[2] - y[2]) < 0.001)

suite.done()

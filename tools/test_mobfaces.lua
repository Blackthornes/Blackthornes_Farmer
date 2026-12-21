-- Mob faces on the Zone Board (the owner said build it, 2026-11-29, from a
-- mockup whose words he approved).
--
-- What must hold:
--   1. "Mob Faces:" is on unless unticked (zoneBoardFaces, false only);
--      Settings has its switch (never greyed: the Rares list has faces
--      too), and Set
--      Default clears it. The words are in every language.
--   2. On: each row on screen has a round face left of the level, and the
--      rows are a little taller. Off: no face, rows as before.
--   3. The model is set only once the client knows the creature (its
--      tooltip by link names it): SetCreature(id), SetPortraitZoom(1),
--      SetKeepModelOnHide(true). One model per row, made once; a redraw of
--      the same mob sets nothing again.
--   4. Not known yet: a still portrait of one close by, else an empty
--      ring. The board's once a second look asks again and the model comes
--      when the client has it; after WAIT seconds it stops asking, unless
--      one is close.
--   5. Mob IDs come from the mob seen, the drop records and the name lists.
--   6. A game window with its own model over the board: no model, until it
--      goes.
--   7. No work while the board is hidden or folded; only rows on screen
--      ask; the board makes no timer of its own for faces.
--   8. BEST: the face takes the drop icon's place.
--   9. Click to target still lays its button over a row.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("mobfaces")
local check = suite.check

local ns = env.Load({ ui = true })
local L = ns.L
local ZoneBoard, UI, Tracker, Faces, Harvest = ns.ZoneBoard, ns.ZoneBoardUI, ns.Tracker, ns.MobFaces, ns.Harvest

check("the module loads", Faces ~= nil)

local ZONE = "Facewood Vale"
env.world.zone = ZONE

local function Mob(item, id, name, location, level, coords)
    ns.DB:RegisterItem({ name = item, id = id, category = "misc",
        sources = { { name = name, zone = ZONE, location = location, minLevel = level, maxLevel = level + 1,
            chance = 10, coords = coords, provenance = "forever" } } })
end
local MOBS = { "Face Wolf", "Face Spider", "Face Bear", "Face Boar", "Face Crab", "Face Hawk", "Face Owl", "Face Toad" }
local IDS = {}
for i, name in ipairs(MOBS) do
    Mob(name .. " Bit", 99400 + i, name, "Spot " .. i, 10, { 10 + i * 5, 30 })
    IDS[name] = 7700 + i
end

local serial = 0
local function Loot(mob)
    serial = serial + 1
    env.world.target = { name = mob, level = 10, dead = true, guid = "FACE-" .. serial }
    env.world.loot = { { name = "12 Copper", money = true } }
    Tracker:OnLoot()
end

-- The client: model frames record what they were told; the tooltip by link
-- names a creature only once it is "known"; units close by have names.
local models = {}
local create = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
    local frame = create(kind, name, parent, template)
    if kind == "PlayerModel" then
        frame._calls = {}
        for _, method in ipairs({ "SetCreature", "SetPortraitZoom", "SetKeepModelOnHide" }) do
            frame[method] = function(self, ...) self._calls[#self._calls + 1] = { method, ... } end
        end
        models[#models + 1] = frame
    end
    return frame
end
local function Called(model, method)
    local found
    for _, call in ipairs(model._calls) do if call[1] == method then found = call end end
    return found
end
local function CountCalls(method)
    local count = 0
    for _, model in ipairs(models) do
        for _, call in ipairs(model._calls) do if call[1] == method then count = count + 1 end end
    end
    return count
end

local known, asks = {}, 0
_G.C_TooltipInfo = { GetHyperlink = function(link)
    asks = asks + 1
    local id = tonumber(link:match("^unit:Creature%-0%-0%-0%-0%-(%d+)%-0000000000$"))
    if id and known[id] then return { lines = { { leftText = known[id] } } } end
    return { lines = {} }
end }
local close = {}
_G.UnitName = function(unit) return close[unit] end
local portraits = {}
_G.SetPortraitTexture = function(texture, unit) portraits[#portraits + 1] = { texture, unit } end
local clock = 100
_G.GetTime = function() return clock end

-- The Zone Board with eight of our own mobs.
ZoneBoard:SetOn(true)
for _, name in ipairs(MOBS) do Loot(name) end
env.world.target = nil
ZoneBoard:List(ZONE, true)
-- The IDs: each mob seen in the world once.
for name, id in pairs(IDS) do Faces:Note(name, id) end

local function Shown()
    local list = {}
    for _, row in ipairs(UI.rows) do
        if row:IsShown() and row.data then list[#list + 1] = row end
    end
    return list
end
local function Draw()
    UI:Draw()
    return Shown()
end

-- 1.
check("on unless unticked", Faces.IsOn() == true and ns.db.zoneBoardFaces == nil)
Faces:SetOn(false)
check("unticked saves false", ns.db.zoneBoardFaces == false and Faces.IsOn() == false)
Faces:SetOn(true)
check("ticked again clears the key", ns.db.zoneBoardFaces == nil)

-- 2. Off: plain rows.
Faces:SetOn(false)
UI:Show()
ZoneBoard:SetTab("finish")
local rows = Draw()
check("the board shows rows", #rows >= 2, #rows)
local anyFace = false
for _, row in ipairs(rows) do if row.face:IsShown() then anyFace = true end end
check("off: no face on any row", not anyFace)
check("off: rows keep their height", UI:RowH() == UI.ROW_H)
check("off: no model made", #models == 0, #models)
local plainHeight = UI.frame:GetHeight()

-- On, nothing known yet: empty rings, waiting.
Faces:SetOn(true)
asks = 0
rows = Draw()
check("on: rows are a little taller", UI:RowH() == UI.FACE_ROW_H and UI.FACE_ROW_H > UI.ROW_H)
check("on: the board grows to fit", UI.frame:GetHeight() > plainHeight,
    tostring(UI.frame:GetHeight()) .. " vs " .. tostring(plainHeight))
local allFaces = true
for _, row in ipairs(rows) do
    if not row.face:IsShown() then allFaces = false end
end
check("on: every row on screen has a face", allFaces)
local first = rows[1]
check("the face sits left of the level", first.face._point and first.face._point[1] == "LEFT"
    and first.rank._point and first.rank._point[2] > first.face._point[2],
    first.face._point and tostring(first.face._point[2]))
check("unknown to the client: an empty ring", first.face.s.look == "empty")
check("unknown to the client: no model set", CountCalls("SetCreature") == 0)
check("each row on screen waits on the client", Faces.Waiting(UI.rows) == #rows, Faces.Waiting(UI.rows))
check("only rows on screen asked", asks == #rows, asks .. " asks, " .. #rows .. " rows")

-- 4. One close by: its still picture.
local name1 = first.data.name
close.nameplate3 = name1
asks = 0
UI:Tick()
check("one close by: its flat portrait", first.face.s.look == "still"
    and portraits[#portraits] and portraits[#portraits][1] == first.face.still
    and portraits[#portraits][2] == "nameplate3")
check("the look asks only for faces waiting", asks == #rows, asks)

-- 3. The client learns the creature: the model comes on the next look.
known[IDS[name1]] = name1
UI:Tick()
check("known now: a moving face", first.face.s.look == "model")
local model = first.face.s.model
check("the model is set to the creature", model and Called(model, "SetCreature")
    and Called(model, "SetCreature")[2] == IDS[name1])
check("zoomed in on the head", model and Called(model, "SetPortraitZoom")
    and Called(model, "SetPortraitZoom")[2] == 1)
check("it keeps its model when hidden", model and Called(model, "SetKeepModelOnHide")
    and Called(model, "SetKeepModelOnHide")[2] == true)
check("the model is shown, the ring's ? is not", model:IsShown() and not first.face.mystery:IsShown())
check("no longer waiting", not first.face.s.waiting)

-- The picture sits inside its ring (a square model once poked its corners
-- out past the ring). A model can't be clipped round, so its corners must
-- stay inside the ring's painted circle, and a lid with a round hole, drawn
-- over the model, hides all but a round picture.
do
    local face, half = first.face, Faces.SIZE / 2
    local corner = Faces.MODEL / 2 * math.sqrt(2)
    check("the model's corners stay inside the ring", corner <= half * Faces.RING_FILL, corner)
    local lid = rawget(face, "lid")
    check("a lid with a round hole covers the picture", lid ~= nil and lid.art ~= nil
        and tostring(Faces.LID_ART or ""):find("PortraitLid$") ~= nil)
    check("the lid draws over the model", lid and lid:GetFrameLevel() > model:GetFrameLevel(),
        lid and (lid:GetFrameLevel() .. " vs " .. model:GetFrameLevel()))
    -- The window raised and its frames given new levels: a redraw of the
    -- same mob puts the lid back on top.
    model:SetFrameLevel(lid:GetFrameLevel() + 3)
    Draw()
    check("a redraw keeps the lid over the model", lid:GetFrameLevel() > model:GetFrameLevel(),
        lid:GetFrameLevel() .. " vs " .. model:GetFrameLevel())
    check("the hole is no wider than the model, so no straight edge shows",
        Faces.HOLE * 2 <= Faces.MODEL, Faces.HOLE)
    local art = io.open(lfs_cwd .. "/Media/Frame/PortraitLid.tga", "rb")
    check("the lid's picture ships", art ~= nil)
    if art then art:close() end
end

-- One model per row, made once; a redraw of the same mob sets nothing.
local made, sets = #models, CountCalls("SetCreature")
asks = 0
Draw()
check("a redraw makes no new model", #models == made)
check("a redraw sets no creature again", CountCalls("SetCreature") == sets)
check("a drawn face is not asked about again", asks == #rows - 1, asks)

-- Stops asking after WAIT seconds with none close.
close.nameplate3 = nil
clock = clock + Faces.WAIT + 1
UI:Tick()
check("after WAIT seconds it stops asking", Faces.Waiting(UI.rows) == 0, Faces.Waiting(UI.rows))
asks = 0
UI:Tick()
check("and nothing is asked again", asks == 0, asks)
-- Unless one is close.
local second = rows[2]
close.target = second.data.name
Draw()
UI:Tick()
check("one close keeps it asking", second.face.s.waiting == true and second.face.s.look == "still")
close.target = nil

-- 5. IDs from what is kept.
Faces.index = nil
Harvest.records["Kept Wolf@x"] = { mob = "Kept Wolf", npc = 4242, items = {}, corpses = 1 }
check("an ID from the drop records", Faces:IdOf("Kept Wolf") == 4242)
ns.NPC_NAMES = ns.NPC_NAMES or {}
ns.NPC_NAMES[5151] = "Listed Bat"
Faces.index = nil
check("an ID from the name lists", Faces:IdOf("Listed Bat") == 5151)
check("no ID for a mob never met", Faces:IdOf("Nobody At All") == nil)
check("seen in the world: Harvest:NoteUnit passes the ID on", (function()
    local saved = { UnitGUID = _G.UnitGUID, UnitName = _G.UnitName }
    _G.UnitGUID = function() return "Creature-0-1-2-3-6161-0000ABCD" end
    _G.UnitName = function() return "Seen Toad" end
    Harvest:NoteUnit("mouseover")
    _G.UnitGUID, _G.UnitName = saved.UnitGUID, saved.UnitName
    return Faces:IdOf("Seen Toad") == 6161
end)())
_G.UnitName = function(unit) return close[unit] end

-- 6. A game window with its own model over the board.
for _, row in ipairs(rows) do known[IDS[row.data.name]] = row.data.name end
Draw()
UI:Tick()
check("every known face moves", (function()
    for _, row in ipairs(rows) do if row.face.s.look ~= "model" then return false end end
    return true
end)())
UI.frame.GetLeft = function() return 100 end
UI.frame.GetRight = function() return 440 end
UI.frame.GetTop = function() return 700 end
UI.frame.GetBottom = function() return 300 end
_G.DressUpFrame = env.Stub({ _shown = true })
DressUpFrame.IsVisible = function() return true end
DressUpFrame.GetLeft = function() return 300 end
DressUpFrame.GetRight = function() return 700 end
DressUpFrame.GetTop = function() return 800 end
DressUpFrame.GetBottom = function() return 200 end
UI:Tick()
check("covered by a window with a model: no model shows", first.face.s.look ~= "model" and not model:IsShown())
DressUpFrame.IsVisible = function() return false end
UI:Tick()
check("the window gone: the model is back", first.face.s.look == "model" and model:IsShown())
DressUpFrame.IsVisible = function() return true end
DressUpFrame.GetLeft = function() return 900 end
UI:Tick()
check("a window off to the side changes nothing", first.face.s.look == "model")
_G.DressUpFrame = nil

-- 7. Hidden or folded: no work.
for _, row in ipairs(rows) do known[IDS[row.data.name]] = nil; row.face.s.name = nil end
Draw()
check("faces wait again", Faces.Waiting(UI.rows) > 0)
UI:Hide()
asks = 0
UI:Tick()
check("hidden: nothing is asked", asks == 0, asks)
UI:Show()
Draw()
if ns.FoldWindow and ns.FoldWindow.IsFolded then
    local real = ns.FoldWindow.IsFolded
    ns.FoldWindow.IsFolded = function() return true end
    asks = 0
    UI:Tick()
    UI:Draw()
    check("folded: nothing is asked", asks == 0, asks)
    ns.FoldWindow.IsFolded = real
end
check("faces make no timer of their own", (function()
    local src = io.open(lfs_cwd .. "/UI/MobFaces.lua"):read("*a")
    return not src:find("C_Timer", 1, true) and not src:find("OnUpdate", 1, true)
end)())

-- 8. BEST.
ZoneBoard:SetTab("best")
rows = Draw()
check("BEST shows rows", #rows >= 1, #rows)
local best = rows[1]
check("BEST: the row has a face", best.face:IsShown())
check("BEST: the face takes the drop icon's place", not best.icon:IsShown())
Faces:SetOn(false)
rows = Draw()
check("BEST off: no face", not rows[1].face:IsShown())
Faces:SetOn(true)
ZoneBoard:SetTab("finish")
rows = Draw()

-- 9. Click to target still lays its button over a row.
if ns.ZoneBoardTarget then
    local row = rows[1]
    row._left = 100
    row.GetBottom = function() return 460 end
    row.GetWidth = function() return 324 end
    row.GetHeight = function() return UI.FACE_ROW_H end
    _G.InCombatLockdown = function() return false end
    row:GetScript("OnEnter")(row)
    local button = ns.ZoneBoardTarget.button
    check("click to target still arms over a face row", button ~= nil and ns.ZoneBoardTarget.row == row)
    row:GetScript("OnLeave")(row)
end

-- 1. Settings and words.
local src = io.open(lfs_cwd .. "/UI/Settings.lua"):read("*a")
check("Settings has the Mob Faces switch",
    src:find('kit:Switch(L["Mob Faces:"]', 1, true) ~= nil)
check("Set Default clears the key", src:find('"zoneBoardFaces"', 1, true) ~= nil)
for _, lang in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local text = io.open(lfs_cwd .. "/Locale/" .. lang .. ".lua"):read("*a")
    check(lang .. " has the words", text:find('L["Mob Faces:"]', 1, true) ~= nil
        and text:find('L["Shows a small moving face for each mob on the Zone Board and the Rares list."]', 1, true) ~= nil)
end

UI:Hide()
_G.C_TooltipInfo, _G.SetPortraitTexture, _G.GetTime, _G.UnitName = nil, nil, nil, nil
_G.CreateFrame = create
suite.done()

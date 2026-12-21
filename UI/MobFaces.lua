local ADDON, ns = ...

-- Mob faces on the Zone Board (the owner said build it, 2026-11-29, from a
-- mockup whose words he approved), and on the Grind tab's Rares list
-- (UI/RaresView.lua, 2026-12-01). Each row gets a round face of its mob:
-- the game's own 3D model of that creature, zoomed in on the head.
--
-- One model frame per row, made once and reused as the board scrolls. The
-- game can only draw a creature it has seen, so a model is set only once
-- the client knows the mob (its tooltip by link names it). Until then the
-- row shows the flat portrait of one close by, else an empty ring, and the
-- board's own once a second look asks again, for WAIT seconds, longer while
-- one is close. Nothing here has a timer of its own, and only rows on
-- screen are filled.
--
-- Mob IDs come from the unit seen (Harvest:NoteUnit calls Note), the drop
-- records' `npc`, and the name lists (npcNames, Forever's and Classic's).
--
-- "Mob Faces:" on the Map page under ZONE BOARD, saved as zoneBoardFaces
-- (nil on, false off; never rename it).

local MobFaces = ns.NewModule("MobFaces")
local Lift
ns.MobFaces = MobFaces

MobFaces.SIZE = 32          -- the ring
-- The game can't clip a model round, so the model is a square whose corners
-- stay inside the ring's painted circle (RING_FILL of its width), and a lid
-- (Media/Frame/PortraitLid, tools/make_face_art.py) drawn over it shows
-- only a round picture HOLE across from the middle. HOLE is half of MODEL,
-- so no straight edge of the model shows.
MobFaces.MODEL = 22         -- the model inside it
MobFaces.HOLE = 11          -- the round picture's radius
MobFaces.RING_FILL = 0.98
MobFaces.LID_ART = nil      -- set below, once MEDIA is known
MobFaces.WAIT = 30          -- seconds to keep asking the client for a mob
MobFaces.NAMEPLATES = 40
-- Game windows with a 3D model of their own: while one lies over the board,
-- the faces show still pictures, so two models never draw on each other.
MobFaces.COVERS = { "DressUpFrame", "SideDressUpFrame", "CharacterFrame", "InspectFrame",
    "ModelPreviewFrame", "PetStableFrame", "WardrobeFrame", "CollectionsJournal" }

local MEDIA = ([[Interface\AddOns\%s\Media\Frame\]]):format(ADDON)
MobFaces.LID_ART = MEDIA .. "PortraitLid"

local function Now()
    local fn = rawget(_G, "GetTime")
    return type(fn) == "function" and fn() or 0
end

local function Readable(value)
    local read = ns.Harvest and ns.Harvest.Readable
    if read then return read(value) end
    return type(value) == "string" and value or nil
end

--------------------------------------------------------------------------------
-- The setting (account wide; never rename the key)
--------------------------------------------------------------------------------

--- On unless unticked.
function MobFaces.IsOn() return not (ns.db and ns.db.zoneBoardFaces == false) end

function MobFaces:SetOn(on)
    if not ns.db then return end
    if on then ns.db.zoneBoardFaces = nil else ns.db.zoneBoardFaces = false end
    -- Taller or plainer rows: the board lays itself out again.
    if ns.ZoneBoardUI and ns.ZoneBoardUI.Draw then ns.ZoneBoardUI:Draw() end
    -- So does the Grind tab's Rares list, while it shows.
    local rares = ns.RaresView
    if rares and rares.frame and rares.frame:IsShown() then
        rares.key = nil
        rares:Update()
    end
end

--------------------------------------------------------------------------------
-- Mob IDs
--------------------------------------------------------------------------------

MobFaces.ids = {}

--- A mob seen in the world: its name and ID (from Harvest:NoteUnit).
function MobFaces:Note(name, npcID)
    if type(name) ~= "string" or name == "" or type(npcID) ~= "number" then return end
    self.ids[name] = npcID
end

-- Name to ID from what is kept: the drop records and the name lists. Made
-- once, the first time a face needs it; mobs seen later come through Note.
function MobFaces:Index()
    if self.index then return self.index end
    local index = {}
    local function Add(name, id)
        id = tonumber(id)
        if type(name) == "string" and name ~= "" and id and not index[name] then index[name] = id end
    end
    local records = ns.Harvest and ns.Harvest.records
    if type(records) == "table" then
        for _, record in pairs(records) do
            if type(record) == "table" and record.npc then Add(record.mob, record.npc) end
        end
    end
    local learned = ns.db and ns.db.npcNames
    for _, names in ipairs({ type(learned) == "table" and learned or {}, ns.FOREVER_NPC_NAMES or {}, ns.NPC_NAMES or {} }) do
        for id, name in pairs(names) do Add(name, id) end
    end
    self.index = index
    return index
end

--- The mob ID for a name, or nil.
function MobFaces:IdOf(name)
    if type(name) ~= "string" then return nil end
    return self.ids[name] or self:Index()[name]
end

--- The link the client answers for a creature it has seen.
function MobFaces.Link(npcID)
    return ("unit:Creature-0-0-0-0-%d-0000000000"):format(npcID)
end

--- Does the client have this creature now? Its tooltip by link names it
--- only then. Asking also makes the client fetch it, for the next look.
function MobFaces.Cached(npcID)
    local tips = rawget(_G, "C_TooltipInfo")
    if type(tips) ~= "table" or type(tips.GetHyperlink) ~= "function" then return false end
    local ok, data = pcall(tips.GetHyperlink, MobFaces.Link(npcID))
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    local line = data.lines[1]
    local text = type(line) == "table" and Readable(line.leftText) or nil
    if not text or text == "" then return false end
    local waiting = rawget(_G, "RETRIEVING_DATA")
    if type(waiting) == "string" and text == waiting then return false end
    return true
end

--- Units close by, by name: target, mouseover, focus and nameplates.
function MobFaces.CloseUnits()
    local found = {}
    local UnitName = rawget(_G, "UnitName")
    if type(UnitName) ~= "function" then return found end
    local function Look(unit)
        local ok, name = pcall(UnitName, unit)
        name = ok and Readable(name) or nil
        if name and name ~= "" and not found[name] then found[name] = unit end
    end
    Look("target"); Look("mouseover"); Look("focus")
    for i = 1, MobFaces.NAMEPLATES do Look("nameplate" .. i) end
    return found
end

--------------------------------------------------------------------------------
-- Covered by a game window with a model
--------------------------------------------------------------------------------

local function Box(frame)
    local ok, left, right, top, bottom = pcall(function()
        return frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    end)
    if not (ok and type(left) == "number" and type(right) == "number"
        and type(top) == "number" and type(bottom) == "number") then return nil end
    return left, right, top, bottom
end

--- Does a game window with its own 3D model lie over `frame`?
function MobFaces.Covered(frame)
    if not frame then return false end
    local l1, r1, t1, b1 = Box(frame)
    if not l1 then return false end
    for _, key in ipairs(MobFaces.COVERS) do
        local other = rawget(_G, key)
        local shown = false
        if type(other) == "table" and other ~= frame then
            local ok, yes = pcall(other.IsVisible, other)
            shown = ok and yes and true or false
        end
        if shown then
            local l2, r2, t2, b2 = Box(other)
            if l2 and l1 < r2 and l2 < r1 and b1 < t2 and b2 < t1 then return true end
        end
    end
    return false
end

--------------------------------------------------------------------------------
-- The face on a row
--------------------------------------------------------------------------------

local function Call(object, method, ...)
    if object and type(object[method]) == "function" then pcall(object[method], object, ...) end
end

--- A row's face: a dark round ring, an empty "?" in it, the still picture
--- and (made the first time it is needed) the model.
function MobFaces:Make(row)
    local face = CreateFrame("Frame", nil, row)
    face.s = {}   -- what it shows, kept apart from the frame's own keys
    face:SetSize(self.SIZE, self.SIZE)
    face.ring = face:CreateTexture(nil, "BACKGROUND")
    face.ring:SetAllPoints()
    face.ring:SetTexture(MEDIA .. "Portrait")
    face.still = face:CreateTexture(nil, "ARTWORK")
    face.still:SetPoint("CENTER")
    face.still:SetSize(self.MODEL, self.MODEL)
    Call(face.still, "SetTexCoord", 0.08, 0.92, 0.08, 0.92)
    face.still:Hide()
    face.mystery = ns.Theme.CreateLabel(face, "normal", "accent", "CENTER")
    face.mystery:SetPoint("CENTER")
    face.mystery:SetText("?")
    -- The lid: its own frame, so it draws over the model.
    face.lid = CreateFrame("Frame", nil, face)
    face.lid:SetAllPoints()
    Call(face.lid, "EnableMouse", false)
    face.lid.art = face.lid:CreateTexture(nil, "ARTWORK")
    face.lid.art:SetAllPoints()
    face.lid.art:SetTexture(self.LID_ART)
    face:Hide()
    row.face = face
    return face
end

-- Keep the lid over the model, whatever the row's own frame level.
Lift = function(face)
    local model = face.s.model
    if not model or type(model.GetFrameLevel) ~= "function" then return end
    local ok, level = pcall(model.GetFrameLevel, model)
    if ok and type(level) == "number" and face.lid:GetFrameLevel() <= level then
        Call(face.lid, "SetFrameLevel", level + 1)
    end
end

-- The model, made once per row.
function MobFaces:Model(face)
    if face.s.model ~= nil then return face.s.model or nil end
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, face)
    if not ok or not model then face.s.model = false; return nil end
    model:SetPoint("CENTER")
    model:SetSize(self.MODEL, self.MODEL)
    Call(model, "SetKeepModelOnHide", true)
    Call(model, "EnableMouse", false)
    model:Hide()
    face.s.model = model
    Lift(face)
    return model
end

-- Show one of the three looks: "model", "still" or "empty".
local function Look(face, look)
    face.s.look = look
    if look == "model" then Lift(face) end
    if face.s.model then face.s.model:SetShown(look == "model") end
    face.still:SetShown(look == "still")
    face.mystery:SetShown(look == "empty")
end

--- Fill a row's face for `name`. The same mob already drawn as a model is
--- left alone, so a redraw costs nothing.
function MobFaces:Fill(row, name, near, covered)
    local face = rawget(row, "face") or self:Make(row)
    if not MobFaces.IsOn() or type(name) ~= "string" then
        face:Hide()
        face.s.name, face.s.waiting = nil, nil
        return face
    end
    face:Show()
    Lift(face)
    if covered == nil then covered = self.covered end
    if face.s.name ~= name then
        face.s.name, face.s.since = name, Now()
        Look(face, "empty")
    elseif face.s.look == "model" and not covered then
        return face
    end
    local id = self:IdOf(name)
    if id and not covered and MobFaces.Cached(id) then
        local model = self:Model(face)
        if model then
            if face.s.drawn ~= id then
                Call(model, "SetCreature", id)
                Call(model, "SetPortraitZoom", 1)
                face.s.drawn = id
            end
            Look(face, "model")
            face.s.waiting = nil
            return face
        end
    end
    near = near or MobFaces.CloseUnits()
    local unit = near[name]
    if unit then
        local SetPortraitTexture = rawget(_G, "SetPortraitTexture")
        if type(SetPortraitTexture) == "function" and pcall(SetPortraitTexture, face.still, unit) then
            Look(face, "still")
        else
            Look(face, "empty")
        end
    elseif face.s.look ~= "still" then
        -- A picture taken while one was close stays until the model comes.
        Look(face, "empty")
    end
    -- Ask again on the board's next look: for WAIT seconds, longer while
    -- one is close; covered faces wait for the window to go.
    face.s.waiting = covered or unit ~= nil or (id ~= nil and Now() - (face.s.since or 0) < self.WAIT)
    return face
end

--- The board's once a second look: faces still waiting ask again, and
--- every face follows a game window opening over the board or going.
function MobFaces:Tick(rows, frame)
    if not MobFaces.IsOn() or type(rows) ~= "table" then return end
    local covered = MobFaces.Covered(frame)
    local moved = covered ~= (self.covered or false)
    self.covered = covered
    local near
    for _, row in ipairs(rows) do
        local face = rawget(row, "face")
        if face and face:IsShown() and row:IsShown() and face.s.name and (face.s.waiting or moved) then
            near = near or MobFaces.CloseUnits()
            self:Fill(row, face.s.name, near, covered)
        end
    end
end

--- How many faces wait on the client (for the tests).
function MobFaces.Waiting(rows)
    local count = 0
    for _, row in ipairs(rows or {}) do
        if rawget(row, "face") and row.face.s.waiting and row:IsShown() then count = count + 1 end
    end
    return count
end

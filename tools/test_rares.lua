-- Rares and Treasures: the shipped list, the Grind tab's two views, the map
-- pins, the search rows, and Last seen / Killed from your own play. Never a
-- drop rate; the three Map settings are off until ticked.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("rares")
local check = suite.check

local ns = env.Load({ ui = true })
local Rares, DB = ns.Rares, ns.DB

--------------------------------------------------------------------------------
-- The shipped list
--------------------------------------------------------------------------------

local rares, treasures = Rares:Entries("rare"), Rares:Entries("treasure")
check("rares load", #rares > 300, #rares)
check("treasures load", #treasures > 50, #treasures)

local badSpot, noName = 0, 0
for _, list in ipairs({ rares, treasures }) do
    for _, entry in ipairs(list) do
        if entry.kind == "rare" and not entry.name then noName = noName + 1 end
        for _, spot in ipairs(entry.spots) do
            if not (spot.zone and spot.x > 0 and spot.x < 100 and spot.y > 0 and spot.y < 100) then
                badSpot = badSpot + 1
            end
        end
    end
end
check("every spot is in a zone, on the map", badSpot == 0, badSpot)
check("every rare has a name", noName == 0, noName)

local boahn
for _, entry in ipairs(rares) do if entry.name == "Boahn" then boahn = entry end end
check("Boahn is a rare in The Barrens", boahn and boahn.zone == "The Barrens" and boahn.low == 20)
check("an unnamed drop is not called a Forever drop",
    not Rares.ItemsText({ items = {}, more = true }):find("Forever", 1, true),
    Rares.ItemsText({ items = {}, more = true }))
check("with what it can drop, named", boahn and Rares.ItemsText(boahn):find("Boahn's Fang", 1, true) ~= nil,
    boahn and Rares.ItemsText(boahn))

-- The search names the rare, with no rate.
local fang = DB:GetItem("Boahn's Fang")
local lead
for _, source in ipairs(fang and fang.sources or {}) do
    if source.name == "Boahn" then lead = source end
end
check("the search finds Boahn's Fang on Boahn", lead ~= nil)
check("never with a drop rate", lead and lead.chance == nil)

local rated = 0
for _, item in pairs(DB.items) do
    for _, source in ipairs(item.sources) do
        if source.rare and source.chance then rated = rated + 1 end
    end
end
check("no rare row carries a rate", rated == 0, rated)

-- What lies on the ground or in a chest is found by name too, in every zone
-- it is in (a player searched Blood of Heroes and got nothing, 2026-12-31).
local function Found(name)
    for _, result in ipairs(ns.Search:Run(name)) do
        if result.item.name == name then return result.item end
    end
end
local blood = Found("Blood of Heroes")
check("the search finds Blood of Heroes", blood ~= nil)
local bloodZones = {}
for _, source in ipairs(blood and blood.sources or {}) do
    if source.kind == "container" and source.coords then bloodZones[source.zone] = true end
end
check("with the zone's levels", blood.sources[1].minLevel and blood.sources[1].minLevel > 50,
    blood.sources[1].minLevel)
check("in both Plaguelands",
    bloodZones["Eastern Plaguelands"] and bloodZones["Western Plaguelands"])

local unfound = {}
for _, entry in ipairs(treasures) do
    for _, id in ipairs(entry.items) do
        local name = ns.RareData.items[id]
        local item = Found(name)
        for _, spot in ipairs(entry.spots) do
            local there = false
            for _, source in ipairs(item and item.sources or {}) do
                if source.zone == spot.zone then there = true end
            end
            if not there then
                unfound[#unfound + 1] = name .. " in " .. spot.zone
                break
            end
        end
    end
end
check("so is everything else in the treasure list", #unfound == 0,
    #unfound .. ": " .. table.concat(unfound, ", "):sub(1, 300))

-- One with no name is a Treasure, as in the Treasures list, in your language.
do
    local german = env.Load({ ui = true, locale = "deDE" })
    local spot = german.Spots:For("Demons and You", { level = 35, zone = "Desolace" })[1]
    check("a treasure with no name has a word for it", spot and spot.name == "Schatz", spot and spot.name)
    local line = german.ItemTooltip:LineFor(german.DB:GetItem("Demons and You"), { level = 35, zone = "Desolace" })
    check("on the item's tooltip too", line and line:find("Schatz", 1, true) ~= nil, line)
    line = german.Search:SourceLine(german.DB:GetItem("Demons and You").sources[1])
    check("and in chat", line:find("Schatz", 1, true) ~= nil, line)
    ns = env.Load({ ui = true })
    Rares, DB = ns.Rares, ns.DB
    rares, treasures = Rares:Entries("rare"), Rares:Entries("treasure")
    boahn = nil
    for _, entry in ipairs(rares) do if entry.name == "Boahn" then boahn = entry end end
end

local worth = 0
for _, item in pairs(DB.items) do
    for _, source in ipairs(item.sources) do
        if source.kind == "container" and source.searchOnly and source.chance then worth = worth + 1 end
    end
end
check("and none carries a drop rate", worth == 0, worth)

--------------------------------------------------------------------------------
-- The lists
--------------------------------------------------------------------------------

local list, here = Rares:List("rare", "The Barrens", 22)
check("The Barrens lists its own rares", here and #list > 5, #list)
local onlyHere = true
for _, entry in ipairs(list) do
    if not Rares.InZone(entry, "The Barrens") then onlyHere = false end
end
check("and only those", onlyHere)
check("near your level first", Rares.LevelGap(list[1], 22) <= Rares.NEAR)
local sawFar = false
local nearAfterFar = false
for _, entry in ipairs(list) do
    local near = Rares.LevelGap(entry, 22) <= Rares.NEAR
    if not near then sawFar = true elseif sawFar then nearAfterFar = true end
end
check("no near rare after a far one", not nearAfterFar)

local all, inZone = Rares:List("rare", "Nowhere Land", 30)
check("a zone with none lists every rare", not inZone and #all == #rares)

local chests = Rares:List("treasure", nil, nil)
check("treasures list", #chests == #treasures)

--------------------------------------------------------------------------------
-- Last seen and Killed, from your own play
--------------------------------------------------------------------------------

local guid = ("Creature-0-1-1-1-%d-0000000001"):format(boahn.id)
check("never seen at first", Rares.SeenText(boahn) == "Never seen")

local played = 0
_G.PlaySound = function() played = played + 1; return true end

env.world.target = { name = "Boahn", level = 20, dead = false, guid = guid }
Rares:NoteUnit("target")
check("targeting it: seen today", Rares.SeenText(boahn) == "Seen today", Rares.SeenText(boahn))
check("saved account wide", type(ns.db.rareLog.seen[boahn.id]) == "number")
check("no sound while Rare Seen Sound is off", played == 0)

ns.db.rareLog.seen[boahn.id] = nil
Rares:SetSound(true)
Rares:NoteUnit("target")
check("with it on, a sound", played == 1, played)
Rares:NoteUnit("target")
check("but not twice in a row", played == 1, played)

ns.db.rareLog.seen[boahn.id] = nil
ns.SharedChoices:SetMute(true)
check("muted", ns.Muted())
Rares:NoteUnit("target")
check("Mute All Sounds quiets it", played == 1, played)
ns.SharedChoices:SetMute(false)
Rares:SetSound(false)

-- A guid a dungeon will not let us read never breaks it.
env.world.target = { name = "Boahn", guid = env.Secret("guid") }
local ok = pcall(Rares.NoteUnit, Rares, "target")
check("a secret guid is left alone", ok)

-- The live game's secret guid is a string: joining it works, indexing it
-- raises (Sunken Temple and Blackfathom Deeps, on every hover).
do
    local secretGuid, undo = env.SecretString("guid")
    env.world.target = { name = "Boahn", guid = secretGuid }
    local okTarget, errTarget = pcall(Rares.NoteUnit, Rares, "target")
    local okNpc, npc = pcall(ns.Harvest.NpcID, secretGuid)
    local okRead, read = pcall(ns.Harvest.Readable, secretGuid)
    local okSeen, errSeen = pcall(ns.Harvest.NoteUnit, ns.Harvest, "target")
    local okPlate, errPlate = true, nil
    if ns.KillPlates and ns.KillPlates.Read then
        okPlate, errPlate = pcall(ns.KillPlates.Read, ns.KillPlates, "target")
    end
    undo()
    check("the mob seen alive skips a secret guid", okSeen, errSeen)
    check("the kill count by a nameplate skips it", okPlate and errPlate == nil, errPlate)
    check("a secret string guid raises nothing", okTarget, errTarget)
    check("and notes nothing", okTarget and errTarget == false, errTarget)
    check("NpcID leaves a secret guid alone", okNpc and npc == nil, npc)
    check("Readable refuses a secret string", okRead and read == nil, read)
end

-- Looting it is a kill.
env.Loot(ns, { name = "Boahn", level = 20, dead = true, guid = guid }, { { name = "Boahn's Fang", id = 5423 } })
ns.Tracker:OnLoot()
check("looted: killed today", Rares.SeenText(boahn) == "Killed today", Rares.SeenText(boahn))
check("the hover says so", Rares.TipText(boahn) == "You killed it today.")
-- Hovering the corpse after is no sighting (a bug pass, 2026-11-28: the
-- line went back to "Seen today" and the seen sound could play).
Rares:SetSound(true)
local playedBefore = played
env.world.target = { name = "Boahn", level = 20, dead = true, guid = guid }
check("a corpse is not noted", Rares:NoteUnit("target") == false)
check("killed stays killed", Rares.SeenText(boahn) == "Killed today", Rares.SeenText(boahn))
check("and no seen sound for a corpse", played == playedBefore, played)
Rares:SetSound(false)
_G.UnitIsDead = function() return env.Secret("dead") end
env.world.target = { name = "Boahn", level = 20, dead = false, guid = guid }
check("a secret dead answer raises nothing", pcall(Rares.NoteUnit, Rares, "target"))
_G.UnitIsDead = function(unit)
    if unit ~= "target" then return false end
    return env.world.target ~= nil and env.world.target.dead ~= false
end
check("a few days later", Rares.When(Rares.Clock() - 3 * 86400 - 60) == "3 days ago", Rares.When(Rares.Clock() - 3 * 86400 - 60))

-- A chest you loot is opened.
local chest = treasures[1]
check("a chest starts never opened", Rares.SeenText(chest) == "Never opened")
check("opened by its guid", Rares:NoteOpened(("GameObject-0-1-1-1-%d-0000000002"):format(chest.id)))
check("opened today", Rares.SeenText(chest) == "Opened today", Rares.SeenText(chest))
check("a mob's guid opens no chest", not Rares:NoteOpened(guid))

--------------------------------------------------------------------------------
-- Settings: off until ticked
--------------------------------------------------------------------------------

check("rares off the map at first", not Rares.PinsOn("rare"))
check("treasures off the map at first", not Rares.PinsOn("treasure"))
check("the sound off at first", ns.db.rareSound == nil)
check("no pins while off", #ns.RarePins.On(1413) == 0)
Rares:SetPins("rare", true)
local pins = ns.RarePins.On(1413)
check("ticked: The Barrens' rares get pins", #pins > 5, #pins)
check("only rares", pins[1].entry.kind == "rare")
Rares:SetPins("treasure", true)
check("and chests with the other tick", #ns.RarePins.On(chest.spots[1].map) > 0)
Rares:SetPins("rare", false)
Rares:SetPins("treasure", false)
check("unticked, saved as nothing", ns.db.rarePins == nil and ns.db.treasurePins == nil)
check("the settings are on the reset list", (function()
    local keys = {}
    for _, key in ipairs(ns.SettingsUI.SETTING_KEYS) do keys[key] = true end
    return keys.rarePins and keys.treasurePins and keys.rareSound
end)())

--------------------------------------------------------------------------------
-- The Grind tab
--------------------------------------------------------------------------------

local UI, GrindingUI, Grinding = ns.UI, ns.GrindingUI, ns.Grinding
env.world.zone = "The Barrens"
Grinding:SetGives("rares")
check("Rares is a Grind view", GrindingUI.Layout() == "rares")
check("no camps worked out for it", #(Grinding:Camps()) == 0)
UI:ShowTab("grind")
local view = ns.RaresView
check("the Rares view shows", view.frame:IsShown())
check("over the list", not GrindingUI.list:IsShown())
check("its line names your zone", view.head:GetText():find("The Barrens", 1, true) ~= nil, view.head:GetText())
check("rows for The Barrens' rares", #view.list.data > 5, #view.list.data)
check("headed RARE", view.nameHeading:GetText() == "RARE")

local row = view.list.rows[1]
check("a row has its name, level and Show Way", row and row.name:GetText() ~= "" and row.button ~= nil)

view:ShowWay(boahn)
check("Show Way points the arrow at it", ns.Arrow.grind and ns.Arrow.grind.rare == boahn)
check("at its spot", ns.Arrow.grind.mobs[1].coords[1] == 49.1)

-- Its row keeps the gold edge only while the arrow follows it (2026-12-12).
do
    local function Lit()
        local count = 0
        for _, each in ipairs(view.list.rows) do
            if each:IsShown() and each.active:IsShown() then count = count + 1 end
        end
        return count
    end
    -- A rare on a row in view.
    local first = view.list.rows[1].data
    view:ShowWay(first)
    check("the followed rare's row gets the gold edge", Lit() == 1 and view.list.rows[1].active:IsShown(), Lit())
    ns.Arrow:SetOn(false)
    check("the arrow put away takes the edge off at once", Lit() == 0, Lit())
    ns.db.arrowTurnedOff = nil
    view:ShowWay(first)
    check("Show Way again lights it again", Lit() == 1, Lit())
end

Grinding:SetGives("treasures")
GrindingUI:Render()
check("Treasures is its own view", view.kind == "treasure" and view.nameHeading:GetText() == "TREASURE")

Grinding:SetGives("cloth")
GrindingUI:Render()
check("back on Cloth the list returns", not view.frame:IsShown() and GrindingUI.list:IsShown())

--------------------------------------------------------------------------------
-- Mob faces on the Rares list (the owner said build it, 2026-12-01)
--------------------------------------------------------------------------------

local Faces = ns.MobFaces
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
local known, asks = {}, 0
_G.C_TooltipInfo = { GetHyperlink = function(link)
    asks = asks + 1
    local id = tonumber(link:match("^unit:Creature%-0%-0%-0%-0%-(%d+)%-0000000000$"))
    if id and known[id] then return { lines = { { leftText = "Known" } } } end
    return { lines = {} }
end }
local clock = 500
_G.GetTime = function() return clock end
local function Rows()
    local list = {}
    for _, each in ipairs(view.list.rows) do
        if each:IsShown() and each.data then list[#list + 1] = each end
    end
    return list
end
local function SetCreatureOf(model)
    for _, call in ipairs(model._calls) do if call[1] == "SetCreature" then return call[2] end end
end

-- Rows filled earlier in this file start fresh, as on a new login.
for _, each in ipairs(view.list.rows) do
    local face = rawget(each, "face")
    if face then face.s.name = nil end
end
Grinding:SetGives("rares")
GrindingUI:Render()
check("Mob Faces is on unless unticked", Faces.IsOn())
local rows = Rows()
check("rows on screen", #rows > 5, #rows)
local allFaced = true
for _, each in ipairs(rows) do
    local face = rawget(each, "face")
    if not (face and face:IsShown() and not each.icon:IsShown()) then allFaced = false end
end
check("each rare row shows a face in the icon's place", allFaced)
local first = rows[1]
check("the name moves right of the face", first.faced == true
    and first.nameLeft == view.FACE_X + Faces.SIZE + 6, first.nameLeft)
check("the RARE heading follows", view.nameHeading._point[2] == view.FACE_X + Faces.SIZE + 6)
check("not known yet: an empty ring, still asking", first.face.s.look == "empty" and Faces.Waiting(rows) == #rows, tostring(first.face.s.look) .. " " .. Faces.Waiting(rows) .. "/" .. #rows)
check("no model set for a creature the client lacks", #models == 0 or SetCreatureOf(models[1]) == nil)

-- The client loads the first rare: the next look draws it by its own ID.
known[first.data.id] = true
clock = clock + 1
view:LookAgain()
local model = first.face.s.model
check("the look again draws the model", first.face.s.look == "model" and model ~= nil)
check("by the rare's own mob ID", model and SetCreatureOf(model) == first.data.id)
check("one model per row, and only where needed", #models == 1, #models)
check("the rest still ask", Faces.Waiting(rows) == #rows - 1)

-- A redraw of the same rare sets nothing again.
local calls = #model._calls
view.key = nil
view:Update()
check("a redraw sets nothing again", #model._calls == calls)
check("the top says the zone's name alone where you are",
    view.HeadText("rare", "Elwynn Forest", 10, true) == ns.Spots.Show("Elwynn Forest"))

-- After WAIT seconds faces stop asking.
clock = clock + Faces.WAIT + 1
view:LookAgain()
local before = asks
view:LookAgain()
check("after the wait no more asks", asks == before and Faces.Waiting(rows) == 0)

-- Hidden: no work.
view.frame:Hide()
rows[2].face.s.waiting = true
before = asks
view:LookAgain()
check("hidden: no asks", asks == before)
view.frame:Show()

-- The look runs from the view's own OnUpdate, once a second.
before = asks
view.frame:GetScript("OnUpdate")(view.frame, 0.5)
check("not before a second", asks == before)
view.frame:GetScript("OnUpdate")(view.frame, 0.6)
check("then it asks again", asks > before)

-- Unticked: plain rows with their icons, at once.
Faces:SetOn(false)
check("unticked: no faces, icons back", not first.face:IsShown() and first.icon:IsShown() and first.faced == false)
check("the heading goes back", view.nameHeading._point[2] == 10 + view.ICON + 8)
Faces:SetOn(true)
check("ticked again: faces back", first.face:IsShown() and not first.icon:IsShown())

-- Treasures never get faces.
Grinding:SetGives("treasures")
GrindingUI:Render()
local chestFace = false
for _, each in ipairs(Rows()) do
    if rawget(each, "face") and each.face:IsShown() then chestFace = true end
end
check("chests have no faces", not chestFace and #Rows() > 0)
before = asks
view:LookAgain()
check("and ask nothing", asks == before)

Grinding:SetGives("cloth")
GrindingUI:Render()
_G.CreateFrame, _G.C_TooltipInfo, _G.GetTime = create, nil, nil

-- An item's name on a client that keeps the call in C_Item alone.
do
    local plain, api = rawget(_G, "GetItemInfo"), rawget(_G, "C_Item")
    _G.GetItemInfo = nil
    _G.C_Item = { GetItemInfo = function(id) if id == 99401 then return "Client Name" end end }
    local _, name = Rares.ItemName(99401)
    check("the client's own name is read from C_Item", name == "Client Name", tostring(name))
    _G.GetItemInfo, _G.C_Item = plain, api
end

suite.done()

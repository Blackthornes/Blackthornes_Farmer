-- Your kill count beside mobs' nameplates.
--
-- What matters: a mob you can attack shows 0/20 in gold to the left of its
-- nameplate and counts up as it is killed; from 20 kills it shows the
-- whole count, and the worth only with "Worth on nameplates" ticked and
-- only from your own kills; friendly NPCs, players, pets, critters, objects
-- and hidden mobs get nothing; a kill reads only plates of that mob again
-- and pops its count with a gold glow, never on a plate that only appeared;
-- a plate going away takes its count; a secret value costs nothing worse;
-- /farm plates and the Settings boxes turn it off and on.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("killplates")

local ns = env.Load({ ui = true })
local KillPlates = ns.KillPlates

_G.GetTime = function() return 1000 end

local units = {}       -- [token] = { guid, name, player, pet, friendly, kind }
local plates = {}      -- [token] = frame
local realName, realGuid = _G.UnitName, _G.UnitGUID
_G.UnitGUID = function(unit) if units[unit] then return units[unit].guid end return realGuid(unit) end
_G.UnitName = function(unit) if units[unit] then return units[unit].name end return realName(unit) end
_G.UnitIsPlayer = function(unit) return units[unit] and units[unit].player or false end
_G.UnitPlayerControlled = function(unit) return units[unit] and units[unit].pet or false end
_G.UnitCanAttack = function(_, unit) return units[unit] ~= nil and not units[unit].friendly end
_G.UnitCreatureType = function(unit) return units[unit] and (units[unit].kind or "Beast") or nil end
_G.C_NamePlate = { GetNamePlateForUnit = function(unit) return plates[unit] end }

local reads = 0
ns.Value.ForMob = function(_, name)
    reads = reads + 1
    if name == "Plainstrider" then return 120, { basis = "tally", priced = {} } end
    if name == "Kodo" then return 300, { basis = "database", priced = {} } end
    return nil
end

local serial = 0
local function Mob(token, name, extra)
    serial = serial + 1
    local unit = { name = name, guid = ("Creature-0-1-2-3-%d-%08d"):format(2955, serial) }
    for key, value in pairs(extra or {}) do unit[key] = value end
    units[token] = unit
    plates[token] = plates[token] or CreateFrame("Frame")
    return KillPlates:Update(token)
end

ns.db.tracker = ns.db.tracker or {}
ns.db.tracker.mobs = ns.db.tracker.mobs or {}

local function Kills(name, kills)
    ns.db.tracker.mobs[name] = { kills = kills, items = {} }
    ns.KillTooltip.ForgetKept()
end

local function Plain(text)
    return text and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or nil
end

suite.check("on by default", ns.DEFAULTS.killPlates == true)
suite.check("the worth is off by default", ns.DEFAULTS.killPlatesWorth == false)

suite.check("a mob never killed shows 0/20", Plain(Mob("nameplate1", "Plainstrider")) == "0/20")
suite.check("in bright gold, easy to see on red ground", (Mob("nameplate1", "Plainstrider") or ""):find("^|cffffe7a0") ~= nil)
Kills("Plainstrider", 7)
suite.check("it counts up", Plain(Mob("nameplate1", "Plainstrider")) == "7/20")
suite.check("it shows over the plate", Plain(KillPlates:Shown(plates.nameplate1)) == "7/20")

Kills("Plainstrider", 64)
suite.check("from 20 it's the whole count", Plain(Mob("nameplate1", "Plainstrider")) == "64")

ns.db.killPlatesWorth = true
local withWorth = Plain(Mob("nameplate1", "Plainstrider")) or ""
suite.check("with the worth ticked, the worth follows", withWorth:find("^64  ") ~= nil and #withWorth > 5, withWorth)
local before = reads
Mob("nameplate2", "Plainstrider")
suite.check("a second plate uses the kept worth", reads == before, reads - before)
Kills("Kodo", 40)
suite.check("never a worth from the database's rates", Plain(Mob("nameplate3", "Kodo")) == "40")
ns.db.killPlatesWorth = false

suite.check("a friendly NPC never killed shows nothing", Mob("nameplate4", "Innkeeper", { friendly = true }) == nil)
suite.check("a player shows nothing", Mob("nameplate5", "Bob", { player = true, guid = "Player-1-0001" }) == nil)
suite.check("a pet shows nothing", Mob("nameplate6", "Wolf", { pet = true }) == nil)
suite.check("a critter shows nothing", Mob("nameplate7", "Rabbit", { kind = "Critter" }) == nil)
suite.check("an object shows nothing", Mob("nameplate8", "Peacebloom", { guid = "GameObject-0-1-2-3-1-0" }) == nil)
suite.check("a secret guid costs nothing worse", Mob("nameplate9", "Kodo", { guid = env.Secret("string") }) == nil)

ns.DB:Hide("source", "Kodo")
suite.check("a hidden mob shows nothing", KillPlates:Shown(plates.nameplate3) == nil)
ns.DB:Unhide("source", "Kodo")
suite.check("and comes back when shown again", Plain(KillPlates:Shown(plates.nameplate3)) == "40")

-- A kill: only plates of that mob are read again.
Kills("Plainstrider", 65)
local updated = {}
local realUpdate = KillPlates.Update
KillPlates.Update = function(self, unit) updated[#updated + 1] = unit; return realUpdate(self, unit) end
KillPlates:Killed("Plainstrider")
KillPlates.Update = realUpdate
suite.check("a kill reads only that mob's plates", #updated == 2, #updated)
suite.check("and they show the new count", Plain(KillPlates:Shown(plates.nameplate2)) == "65")

-- A kill pops the count; a plate that only appears does not.
do
    local cheered = {}
    local realCheer = KillPlates.Cheer
    KillPlates.Cheer = function(self, entry) cheered[#cheered + 1] = entry; return realCheer(self, entry) end
    Kills("Plainstrider", 66)
    KillPlates:Killed("Plainstrider")
    suite.check("a kill pops each plate of that mob", #cheered == 2, #cheered)
    local count = #cheered
    KillPlates:Killed("Plainstrider")
    suite.check("no pop when the count did not move", #cheered == count, #cheered)
    Mob("nameplate1", "Plainstrider")
    suite.check("no pop for a plate that only appeared", #cheered == count, #cheered)
    KillPlates.Cheer = realCheer
end

-- The animations: the game's own, made once, and only at full effects.
do
    local played = {}
    local made = 0
    local function Group(tag)
        made = made + 1
        local group = {}
        function group:CreateAnimation(kind)
            return setmetatable({ kind = kind }, { __index = function(t, k)
                local f = function() end
                rawset(t, k, f); return f end })
        end
        function group:Stop() end
        function group:Play() played[#played + 1] = tag end
        return group
    end
    local entry = KillPlates:LabelOf(plates.nameplate1)
    entry.cheers = nil
    local saved = { entry.frame.CreateAnimationGroup, entry.frame.CreateTexture, entry.frame.CreateFontString }
    local fonts = 0
    entry.frame.CreateAnimationGroup = function() return Group("pop") end
    entry.frame.CreateTexture = function()
        local t = env.Stub(); t.CreateAnimationGroup = function() return Group("glow") end; return t
    end
    entry.frame.CreateFontString = function() fonts = fonts + 1; return env.Stub() end
    local realLevel = ns.Motion.Level
    ns.Motion.Level = function() return "full" end
    suite.check("full effects play the pop and glow",
        KillPlates:Cheer(entry) == true and table.concat(played, ",") == "pop,glow", table.concat(played, ","))
    suite.check("nothing floats off it", fonts == 0, fonts)
    played = {}
    KillPlates:Cheer(entry)
    suite.check("the pieces are made once", made == 2, made)
    played = {}
    ns.Motion.Level = function() return "subtle" end
    suite.check("subtle plays nothing", KillPlates:Cheer(entry) == nil and #played == 0)
    ns.Motion.Level = function() return "off" end
    suite.check("off plays nothing", KillPlates:Cheer(entry) == nil and #played == 0)
    ns.Motion.Level = realLevel
    entry.frame.CreateAnimationGroup, entry.frame.CreateTexture, entry.frame.CreateFontString = saved[1], saved[2], saved[3]
    entry.cheers = nil
end

-- The crown Farmer gave you on a mob shows beside its name too.
Kills("Plainstrider", 99)
suite.check("no crown before the 100th kill", Plain(Mob("nameplate1", "Plainstrider")) == "99")
Kills("Plainstrider", 100)
KillPlates:Killed("Plainstrider")
local crowned = KillPlates:Shown(plates.nameplate1) or ""
suite.check("the 100th kill puts the crown on its plate",
    crowned:find(ns.TrackerUI.CROWN, 1, true) ~= nil, crowned)
suite.check("after the count, next to the name", crowned:sub(-#ns.TrackerUI.CROWN) == ns.TrackerUI.CROWN, crowned)
Kills("Plainstrider", 300)
local laurel = Mob("nameplate1", "Plainstrider") or ""
suite.check("the laurel comes with it from 300", laurel:find("Laurel", 1, true) ~= nil, laurel)
Kills("Plainstrider", 1000)
local bane = Mob("nameplate1", "Plainstrider") or ""
suite.check("the legendary crown at 1000", bane:find(ns.TrackerUI.LEGENDARY_CROWN, 1, true) ~= nil, bane)
Kills("Plainstrider", 65)
Mob("nameplate1", "Plainstrider")

-- Hide Count After 20 Kills: the count and its crown go once the drop
-- rates unlock, and the worth, a choice of its own, stays.
do
    local plate = plates.nameplate1
    suite.check("the count stays after 20 kills unless picked", ns.DEFAULTS.killPlatesHideDone == false
        and Plain(KillPlates:Shown(plate)) == "65")
    KillPlates:SetHideDone(true)
    suite.check("picked, a mob past 20 kills loses its count at once", KillPlates:Shown(plate) == nil)
    Kills("Plainstrider", 100)
    KillPlates:Killed("Plainstrider")
    suite.check("a crown goes with its count", KillPlates:Shown(plate) == nil)

    Kills("Plainstrider", 18)
    Mob("nameplate1", "Plainstrider")
    Kills("Plainstrider", 19)
    KillPlates:Killed("Plainstrider")
    suite.check("a mob under 20 still counts up", Plain(KillPlates:Shown(plate)) == "19/20")
    Kills("Plainstrider", 20)
    KillPlates:Killed("Plainstrider")
    suite.check("the 20th kill takes the count off", KillPlates:Shown(plate) == nil
        and not KillPlates:LabelOf(plate).frame:IsShown())
    KillPlates:Killed("Plainstrider")
    suite.check("and the next kill leaves it off", KillPlates:Shown(plate) == nil)

    KillPlates:SetWorthEnabled(true)
    local worth = ns.KillTooltip:Read("Plainstrider", 20).text
    suite.check("the worth stands on its own", worth ~= nil and KillPlates:Shown(plate) == worth, KillPlates:Shown(plate))
    local cheered = 0
    local realCheer, realForMob = KillPlates.Cheer, ns.Value.ForMob
    KillPlates.Cheer = function() cheered = cheered + 1 end
    ns.Value.ForMob = function() return 10250, { basis = "tally", priced = {} } end
    Kills("Plainstrider", 21)
    KillPlates:Killed("Plainstrider")
    suite.check("a worth that moves shows, with no pop", KillPlates:Shown(plate) ~= worth
        and KillPlates:Shown(plate) ~= nil and cheered == 0, cheered)
    KillPlates.Cheer, ns.Value.ForMob = realCheer, realForMob
    KillPlates:SetWorthEnabled(false)

    KillPlates:SetHideDone(false)
    suite.check("turned off, the count is back", Plain(KillPlates:Shown(plate)) == "21")
    Kills("Plainstrider", 65)
    Mob("nameplate1", "Plainstrider")
end

KillPlates:Removed("nameplate2")
suite.check("a plate going away takes its count", KillPlates:Shown(plates.nameplate2) == nil)

ns.HandleSlash("plates")
suite.check("/farm plates turns it off", ns.db.killPlates == false)
suite.check("and nothing shows", KillPlates:Shown(plates.nameplate1) == nil)
ns.HandleSlash("plates on")
suite.check("/farm plates on turns it on", ns.db.killPlates == true)
ns.HandleSlash("plates worth on")
suite.check("/farm plates worth on turns the worth on", ns.db.killPlatesWorth == true)
ns.HandleSlash("plates worth off")
suite.check("/farm plates worth off turns it off", ns.db.killPlatesWorth == false)

-- The second Kill Count on Tooltips is the one beside nameplates.
local box = env.SettingsControl(ns, "all", "tooltips", "Kill Count:", 2)
suite.check("the settings page shows it on", box:GetValue() ~= "off", box:GetValue())
local sideWas = box:GetValue()
box.choose("off")
suite.check("Off turns it off", ns.db.killPlates == false)
box.choose(sideWas)
suite.check("and a side turns it back on", ns.db.killPlates == true)
local worthBox = env.SettingsControl(ns, "all", "tooltips", "Kill Worth:")
suite.check("the worth switch starts off", not worthBox:GetChecked())
env.Click(worthBox)
suite.check("a click turns the worth on", ns.db.killPlatesWorth == true)
local hideBox = env.SettingsControl(ns, "all", "tooltips", "Hide Count After 20 Kills:")
suite.check("the hide switch starts off", not hideBox:GetChecked())
env.Click(hideBox)
suite.check("a click hides counts past 20", ns.db.killPlatesHideDone == true and hideBox:GetChecked())
env.Click(hideBox)
suite.check("and another brings them back", ns.db.killPlatesHideDone == false)
ns.SettingsUI:Hide()

-- Counter Position: where the count sits beside the plate.
suite.check("left of the name unless picked", ns.DEFAULTS.killPlatesSide == "left" and KillPlates:Side() == "left")
local namePlate = CreateFrame("Frame")
local nameText = CreateFrame("Frame")
nameText.GetObjectType = function() return "FontString" end
local castBar = CreateFrame("StatusBar")
castBar.GetObjectType = function() return "StatusBar" end
namePlate.UnitFrame = { name = nameText, castBar = castBar }
plates.nameplate1 = namePlate
Mob("nameplate1", "Plainstrider")
local function Point() return KillPlates:LabelOf(namePlate).frame._point end
local function Anchor() return unpack(Point(), 1, 3) end
local p1, to, p2 = Anchor()
suite.check("left: its right edge by the name's left", p1 == "CENTER" and to == nameText and p2 == "LEFT"
    and Point()[4] == -(4 + KillPlates.WIDTH / 2))
KillPlates:SetSide("above")
p1, to, p2 = Anchor()
suite.check("above: over the name", p1 == "CENTER" and to == nameText and p2 == "TOP")
KillPlates:SetSide("below")
p1, to, p2 = Anchor()
suite.check("below: under the cast bar, clear of the name and bars", p1 == "CENTER" and to == castBar and p2 == "BOTTOM")
-- Forever writes a cast's spell name on its own line under the cast bar:
-- a count right under the bar sat on the name while a mob cast (a
-- player's report, 2026-12-21). It goes under the name and icon too.
local plainBelow = -2 - KillPlates.HEIGHT / 2
suite.check("below: with no spell name on the bar, right under it", KillPlates:LabelOf(namePlate).frame._point[5] == plainBelow)
local spellName = CreateFrame("Frame")
spellName.GetObjectType = function() return "FontString" end
local spellIcon = CreateFrame("Frame")
castBar.GetBottom = function() return 100 end
spellName.GetBottom = function() return 89 end
spellIcon.GetBottom = function() return 87 end
castBar.Text, castBar.Icon = spellName, spellIcon
KillPlates:SetSide("left")
KillPlates:SetSide("below")
suite.check("below: under the spell name and icon that hang under the cast bar",
    KillPlates:LabelOf(namePlate).frame._point[5] == plainBelow - 13, KillPlates:LabelOf(namePlate).frame._point[5])
-- Before a cast the spell name is empty and sits right under the bar;
-- the count still leaves the line it fills once a cast starts.
spellName.GetBottom = function() return 99 end
spellIcon.GetBottom = function() return 99 end
KillPlates:SetSide("left")
KillPlates:SetSide("below")
suite.check("below: an empty spell name under the bar still gets a line's room",
    KillPlates:LabelOf(namePlate).frame._point[5] == plainBelow - KillPlates.CAST_TEXT_ROOM, KillPlates:LabelOf(namePlate).frame._point[5])
spellName.GetBottom = function() return 89 end
-- Secret anchor words raise nothing.
local secretWas = _G.issecretvalue
_G.issecretvalue = function(v) return v == "TOPLEFT" end
spellName._point = { "TOPLEFT", castBar, "BOTTOMLEFT", 0, -2 }
castBar.GetBottom = function() return nil end
local okSecretPoint = pcall(KillPlates.SetSide, KillPlates, "left") and pcall(KillPlates.SetSide, KillPlates, "below")
suite.check("below: a secret anchor on the spell name raises nothing", okSecretPoint)
_G.issecretvalue = secretWas
castBar.GetBottom = function() return 100 end
spellName._point = nil
-- In a fight the edges can be secret: a spell name tied under the bar
-- still gets its room.
castBar.GetBottom = function() return nil end
spellName._point = { "TOPLEFT", castBar, "BOTTOMLEFT", 0, -2 }
KillPlates:SetSide("left")
KillPlates:SetSide("below")
suite.check("below: edges unread, a set room for the spell name tied under the bar",
    KillPlates:LabelOf(namePlate).frame._point[5] == plainBelow - KillPlates.CAST_TEXT_ROOM, KillPlates:LabelOf(namePlate).frame._point[5])
-- A spell name drawn inside the bar adds nothing.
castBar.GetBottom = function() return 100 end
spellName.GetBottom = function() return 102 end
spellIcon.GetBottom = function() return 101 end
spellName._point = { "CENTER", castBar, "CENTER", 0, 0 }
KillPlates:SetSide("left")
KillPlates:SetSide("below")
suite.check("below: a spell name inside the bar adds no room",
    KillPlates:LabelOf(namePlate).frame._point[5] == plainBelow, KillPlates:LabelOf(namePlate).frame._point[5])
castBar.Text, castBar.Icon, castBar.GetBottom = nil, nil, nil
KillPlates:SetSide("right")
p1, to, p2 = Anchor()
suite.check("right: past the name", p1 == "CENTER" and to == nameText and p2 == "RIGHT")
ns.QuestMobs:Show(namePlate, "3/8")
local quest = ns.QuestMobs:LabelFor(namePlate)
p1, to, p2 = Anchor()
suite.check("right: past the quest count when one shows", quest and to == quest.text and p2 == "RIGHT")
ns.QuestMobs:Hide(namePlate)
p1, to = Anchor()
suite.check("and back by the name when it goes", to == nameText)
-- Both counts on one side never share a spot: the kill count goes past
-- the quest count, whichever side that is.
for _, case in ipairs({
    { "left", "CENTER", "LEFT" }, { "right", "CENTER", "RIGHT" },
    { "above", "CENTER", "TOP" }, { "below", "CENTER", "BOTTOM" },
}) do
    local side = case[1]
    ns.QuestMobs:SetSide(side)
    KillPlates:SetSide(side)
    ns.QuestMobs:Show(namePlate, "0/9")
    quest = ns.QuestMobs:LabelFor(namePlate)
    local point = Point()
    suite.check(side .. ": the kill count goes past the quest count",
        quest and point[1] == case[2] and point[2] == quest.text and point[3] == case[3], tostring(point[1]))
    ns.QuestMobs:Hide(namePlate)
    suite.check(side .. ": and back to its own spot when the quest count goes", Point()[2] ~= quest.text)
end
-- On different sides each keeps its own spot.
ns.QuestMobs:SetSide("right")
KillPlates:SetSide("left")
ns.QuestMobs:Show(namePlate, "0/9")
quest = ns.QuestMobs:LabelFor(namePlate)
suite.check("on different sides the kill count stays by the name", Point()[3] == "LEFT" and Point()[2] == nameText)
-- The quest count moving onto the kill count's side pushes it along.
ns.QuestMobs:SetSide("left")
ns.QuestMobs:Show(namePlate, "0/9")     -- what reading the plate again does
suite.check("a quest count moved to its side pushes the kill count past it", Point()[2] == quest.text and Point()[3] == "LEFT")
ns.QuestMobs:SetSide("right")
ns.QuestMobs:Show(namePlate, "0/9")
suite.check("and moved away, it goes back by the name", Point()[2] == nameText)
ns.QuestMobs:Hide(namePlate)
KillPlates:SetSide("right")
KillPlates:SetSide("sideways")
suite.check("a side that isn't one is left alone", ns.db.killPlatesSide == "right")
local sideStepper = env.SettingsControl(ns, "all", "tooltips", "Kill Count:", 2)
ns.SettingsUI:Refresh()
suite.check("Settings shows the side picked", sideStepper:GetValue() == "right", sideStepper:GetValue())
sideStepper.choose("above")
suite.check("the pick sets the side", ns.db.killPlatesSide == "above")
sideStepper.choose("left")
suite.check("and back to left", ns.db.killPlatesSide == "left")
ns.SettingsUI:Hide()

-- Move Count: small steps left, right, up and down from the side's spot,
-- for a nameplate look that puts the name somewhere else (a player asked).
do
    local function Near(plate) local point = KillPlates:LabelOf(plate).frame._point return point[2], point[3], point[4], point[5] end
    suite.check("the count starts unmoved", ns.DEFAULTS.killPlatesX == 0 and ns.DEFAULTS.killPlatesY == 0)
    for _, side in ipairs(KillPlates.SIDES) do
        KillPlates:SetSide(side)
        KillPlates:SetOffset(0, 0)
        local to, point, x, y = Near(namePlate)
        KillPlates:SetOffset(12, nil)
        KillPlates:SetOffset(nil, -7)
        local to2, point2, x2, y2 = Near(namePlate)
        suite.check(side .. ": moved right and down from its own spot",
            to2 == to and point2 == point and x2 == x + 12 and y2 == y - 7, ("%s %s"):format(tostring(x2), tostring(y2)))
    end
    KillPlates:SetSide("left")
    KillPlates:SetOffset(0, 0)
    local _, _, homeX, homeY = Near(namePlate)

    -- The two sliders in Settings.
    local across = env.SettingsControl(ns, "all", "tooltips", "Move Count Left or Right:")
    local upDown = env.SettingsControl(ns, "all", "tooltips", "Move Count Up or Down:")
    suite.check("both sliders start at 0", across:GetValue() == 0 and upDown:GetValue() == 0
        and across.text:GetText() == "0" and upDown.text:GetText() == "0")
    env.Click(across.minus)
    env.Click(across.minus)
    env.Click(upDown.plus)
    suite.check("the buttons move it a step at a time", ns.db.killPlatesX == -2 and ns.db.killPlatesY == 1)
    suite.check("and say which way", across.text:GetText() == "Left 2" and upDown.text:GetText() == "Up 1", across.text:GetText())
    local _, _, x, y = Near(namePlate)
    suite.check("the count over a mob moves as you go", x == homeX - 2 and y == homeY + 1)

    -- Dragging the knob.
    local track = across.track
    local cursor = 500
    local realCursor = _G.GetCursorPosition
    _G.GetCursorPosition = function() return cursor, 0 end
    track.GetLeft = function() return 440 end
    track.GetEffectiveScale = function() return 1 end
    local function Press() track:GetScript("OnMouseDown")(track, "LeftButton") end
    local function Drag(to) cursor = to track:GetScript("OnUpdate")(track, 0) end
    Press()
    suite.check("a click on the knob itself moves nothing", ns.db.killPlatesX == -2, ns.db.killPlatesX)
    Drag(527)
    suite.check("the knob follows the mouse", ns.db.killPlatesX > 40 and ns.db.killPlatesX < 60, ns.db.killPlatesX)
    Drag(9000)
    suite.check("and stops at the end", ns.db.killPlatesX == KillPlates.MOVE_MAX)
    Drag(501)
    suite.check("near the middle it lands on 0", ns.db.killPlatesX == 0, ns.db.killPlatesX)
    track:GetScript("OnMouseUp")(track, "LeftButton")
    suite.check("letting go ends the drag", track:GetScript("OnUpdate") == nil)
    cursor = 473
    Press()
    suite.check("a click on the groove brings the knob there", ns.db.killPlatesX < -40 and ns.db.killPlatesX > -60, ns.db.killPlatesX)
    track:GetScript("OnHide")(track)
    suite.check("a window closed mid-drag ends it", track:GetScript("OnUpdate") == nil)

    -- The glass look's diamond is wider than the round knob: a press near
    -- its tip holds it too, and moves nothing.
    local realOn, realArt = ns.GlassLook.On, ns.GlassLook.HasArt
    ns.GlassLook.On, ns.GlassLook.HasArt = function() return true end, function() return true end
    local moved = 0
    local glass = ns.Widgets.CreateSlider(CreateFrame("Frame"), { min = -100, max = 100, value = 0, onChange = function() moved = moved + 1 end })
    ns.GlassLook.On, ns.GlassLook.HasArt = realOn, realArt
    glass.track.GetLeft, glass.track.GetEffectiveScale = track.GetLeft, track.GetEffectiveScale
    cursor = 509
    glass.track:GetScript("OnMouseDown")(glass.track, "LeftButton")
    suite.check("glass: a click near the diamond's tip moves nothing", moved == 0 and glass:GetValue() == 0, glass:GetValue())
    glass.track:GetScript("OnMouseUp")(glass.track, "LeftButton")
    cursor = 530
    glass.track:GetScript("OnMouseDown")(glass.track, "LeftButton")
    suite.check("glass: one on the groove brings it there", moved == 1 and glass:GetValue() > 40, glass:GetValue())
    glass.track:GetScript("OnMouseUp")(glass.track, "LeftButton")
    _G.GetCursorPosition = realCursor

    -- A save the sliders did not write never raises or sends it off.
    ns.db.killPlatesX, ns.db.killPlatesY = "far", 5000
    local right, up = KillPlates:Offset()
    suite.check("an odd saved value is kept in range", right == 0 and up == KillPlates.MOVE_MAX)
    KillPlates:SetOffset(0, 0)
    ns.SettingsUI:Refresh()
    suite.check("Settings shows the saved spot again", across:GetValue() == 0 and upDown:GetValue() == 0)
    ns.SettingsUI:Hide()
end

-- A live mob's nameplate inside a dungeon: what it lets the kill count read.
do
    local plate = CreateFrame("Frame")
    local oldName, oldGuid = _G.UnitName, _G.UnitGUID
    local Harvest = ns.Harvest
    local function Lines() return table.concat(ns.db.lastProbe and ns.db.lastProbe.lines or {}, "\n") end
    local realPlates = _G.C_NamePlate
    _G.C_NamePlate = { GetNamePlateForUnit = function(unit)
        if unit == "nameplate1" then return plate end
    end }
    _G.UnitName = function() return env.Secret("string") end
    _G.UnitGUID = function() return env.Secret("string") end
    ns.KillPlates:Update("nameplate1")
    Harvest.checkArmed = true
    local ran, why = pcall(Harvest.RunArmedCheck, Harvest)
    suite.check("a hidden nameplate does not raise", ran, why)
    suite.check("it counts the nameplates", Lines():find("nameplates: %d+"), Lines())
    suite.check("it describes the plate's mob",
        Lines():find("nameplate1 name: unreadable", 1, true), Lines())
    suite.check("and whether the kill count shows there",
        Lines():find("nameplate1 kill count: not shown", 1, true), Lines())
    ns.KillPlates:Removed("nameplate1")
    _G.C_NamePlate = realPlates
    _G.UnitName, _G.UnitGUID = oldName, oldGuid
end


-- In a fight the game won't let a frame move onto a nameplate: it refuses
-- without a word (no error, no point). In a group someone is nearly always
-- fighting, so plates showed up mid-fight, their count got no spot and
-- stayed hidden while the plate was up, though the kills still counted
-- (a player's report, 2026-11-30).
do
    local fighting = false
    local realLockdown = _G.InCombatLockdown
    _G.InCombatLockdown = function() return fighting end
    local realCreate = _G.CreateFrame
    _G.CreateFrame = function(...)
        local f = realCreate(...)
        f.SetPoint = function(self, ...) if not fighting then self._point = { ... } end end
        f.ClearAllPoints = function(self) if not fighting then self._point = nil end end
        f.GetNumPoints = function(self) return rawget(self, "_point") and 1 or 0 end
        return f
    end
    local function Spot(plate)
        local entry = KillPlates:LabelOf(plate)
        return entry and entry.frame:GetNumPoints() or 0
    end
    KillPlates:OnEnable()
    local handler = _G.BlackthornesFarmerEventFrame:GetScript("OnEvent")

    -- A plate that shows up mid-fight gets its spot once the fight ends.
    Kills("Mottled Boar", 2)
    fighting = true
    Mob("nameplate20", "Mottled Boar")
    suite.check("a plate seen in a fight has its count", Plain(KillPlates:Shown(plates.nameplate20)) == "2/20")
    fighting = false
    handler(_G.BlackthornesFarmerEventFrame, "PLAYER_REGEN_ENABLED")
    suite.check("the fight's end gives it a spot", Spot(plates.nameplate20) == 1, Spot(plates.nameplate20))
    suite.check("and nothing waits any more", not KillPlates.waiting)

    -- A kill after the fight shows the new count where it can be seen.
    Kills("Mottled Boar", 2)
    fighting = true
    Mob("nameplate21", "Mottled Boar")
    fighting = false
    Kills("Mottled Boar", 3)
    KillPlates:Killed("Mottled Boar")
    suite.check("a kill after the fight shows the count", Spot(plates.nameplate21) == 1
        and Plain(KillPlates:Shown(plates.nameplate21)) == "3/20", Spot(plates.nameplate21))

    -- A plate that leaves and comes back in a fight keeps its spot.
    Mob("nameplate22", "Mottled Boar")
    KillPlates:Removed("nameplate22")
    fighting = true
    Mob("nameplate22", "Mottled Boar")
    suite.check("back in a fight, the count keeps its spot", Spot(plates.nameplate22) == 1, Spot(plates.nameplate22))
    fighting = false

    -- A count already placed stays put in a fight when the quest count moves.
    fighting = true
    KillPlates:QuestMoved(plates.nameplate22)
    suite.check("a quest count moving in a fight leaves it in place", Spot(plates.nameplate22) == 1)
    fighting = false
    handler(_G.BlackthornesFarmerEventFrame, "PLAYER_REGEN_ENABLED")

    -- Moved by the sliders in a fight, it waits for the fight's end.
    local before = KillPlates:LabelOf(plates.nameplate22).frame._point[4]
    fighting = true
    KillPlates:SetOffset(9, nil)
    suite.check("a slider moved in a fight leaves the count in place",
        KillPlates:LabelOf(plates.nameplate22).frame._point[4] == before)
    fighting = false
    handler(_G.BlackthornesFarmerEventFrame, "PLAYER_REGEN_ENABLED")
    suite.check("and it moves when the fight ends",
        KillPlates:LabelOf(plates.nameplate22).frame._point[4] == before + 9)
    KillPlates:SetOffset(0, nil)

    for _, token in ipairs({ "nameplate20", "nameplate21", "nameplate22" }) do KillPlates:Removed(token) end
    _G.CreateFrame, _G.InCombatLockdown = realCreate, realLockdown
end

-- The count's frame never loses its point: only the words inside it are
-- laid out again.
do
    local file = io.open(lfs_cwd .. "/UI/KillPlates.lua", "r")
    local source = file:read("*a")
    file:close()
    local cleared = {}
    for line in source:gmatch("[^\n]+") do
        if line:find("ClearAllPoints", 1, true) and not line:find("text.ClearAllPoints, text", 1, true)
            and not line:find("^%s*%-%-") then
            cleared[#cleared + 1] = line
        end
    end
    suite.check("a count's spot is never cleared", #cleared == 0, table.concat(cleared, " | "))
end

_G.C_NamePlate = nil
suite.done()

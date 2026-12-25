-- Sparkles on the herb or ore node you face.
--
-- What matters: a herb or vein the interact key points at sparkles, over the
-- game's nameplate for it; a mob, a chest, a hidden node or no nameplate
-- gets nothing; turning it on sets the game's two settings only where they
-- were lower, keeping the old values, and turning it off puts them back; in
-- a fight the settings wait; a secret guid costs nothing worse than the
-- sparkle; /farm sparkle and the Settings box turn it off and on.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("nodesparkle")

local ns = env.Load({ ui = true })
local NodeSparkle = ns.NodeSparkle

-- The game's settings.
local cvars = { SoftTargetInteract = "1", SoftTargetNameplateInteract = "0", SoftTargetInteractRange = "10", SoftTargetInteractArc = "0",
    SoftTargetIconGameObject = "0", SoftTargetIconInteract = "0" }
local world, Face = env.FakeInteract(ns, cvars)

local VEIN = "GameObject-0-1-2-3-1731-0000ABCDEF"

suite.check("on by default", ns.DEFAULTS.nodeSparkle == true)

suite.check("a copper vein sparkles", Face("Copper Vein", VEIN) == "shown")
suite.check("the sparkle shows", NodeSparkle.frame and NodeSparkle.frame:IsShown())
suite.check("a herb the data knows sparkles", Face("Peacebloom", VEIN) == "shown")
suite.check("any case", Face("peacebloom", VEIN) == "shown")
suite.check("a mob does not", Face("Kobold Vermin", "Creature-0-1-2-3-6-0000000001") == "nothing")
suite.check("and the sparkle goes", not NodeSparkle.frame:IsShown())
suite.check("a chest sparkles", Face("Battered Chest", VEIN) == "shown")
suite.check("a fishing school sparkles", Face("Oily Blackmouth School", VEIN) == "shown")
suite.check("your fishing bobber does", Face("Fishing Bobber", VEIN) == "shown")
suite.check("a mailbox does not", Face("Mailbox", VEIN) == "notnode")
_G.C_QuestLog = {
    GetNumQuestLogEntries = function() return 2 end,
    GetInfo = function(i) if i == 1 then return { isHeader = true } end return { questID = 77 } end,
    GetQuestObjectives = function() return { { text = "Venture Co. Documents: 0/1", finished = false } } end,
}
NodeSparkle:QuestLogChanged()
suite.check("an object a quest wants sparkles", Face("Venture Co. Documents", VEIN) == "shown")
_G.C_QuestLog.GetQuestObjectives = function() return { { text = "Venture Co. Documents: 1/1", finished = true } } end
NodeSparkle:QuestLogChanged()
suite.check("not once that objective is done", Face("Venture Co. Documents", VEIN) == "notnode")
-- A quest pickup named something other than its objective: the game's
-- tooltip for it carries the objective's count.
_G.C_QuestLog.GetQuestObjectives = function() return { { text = "9/15 Windstone Cluster", finished = false } } end
NodeSparkle:QuestLogChanged()
suite.check("a pickup named apart from its objective gets nothing without a tooltip", Face("Shiny Windstone", VEIN) == "notnode")
local tipLines
_G.C_TooltipInfo = { GetUnit = function(unit)
    if unit == "softinteract" and tipLines then return { lines = tipLines } end
    return nil
end }
tipLines = { { leftText = "Shiny Windstone" }, { leftText = "Harvesting Windstones" }, { leftText = " - 9/15 Windstone Cluster" } }
suite.check("its tooltip's objective count makes it sparkle", Face("Shiny Windstone", VEIN) == "shown")
tipLines = { { leftText = "Shiny Windstone" }, { leftText = "Windstone Cluster" } }
suite.check("so does an objective named on its tooltip", Face("Shiny Windstone", VEIN) == "shown")
tipLines = { { leftText = "Shiny Windstone" }, { leftText = "15/15 Windstone Cluster" } }
suite.check("not a finished count", Face("Shiny Windstone", VEIN) == "notnode")
tipLines = nil
_G.C_TooltipInfo = nil

-- One looted before (and kept as a gather) that gave the objective's item.
ns.db.gathering = ns.db.gathering or {}
ns.db.gathering.nodes = ns.db.gathering.nodes or {}
ns.db.gathering.nodes["Zephras Isle|Thendal|Shiny Windstone"] = { node = "Shiny Windstone", kind = "quest",
    gathers = 1, items = { ["Windstone Cluster"] = { gathers = 1, count = 1 } } }
suite.check("an object that gave the objective's item before sparkles", Face("Shiny Windstone", VEIN) == "shown")
-- A thing Farmer already knew gives an objective's item for the first time.
do
    ns.db.gathering.nodes["Zephras Isle|Thendal|Dusty Crate"] = { node = "Dusty Crate", kind = "quest", gathers = 0, items = {} }
    suite.check("an object that gave nothing wanted yet does not", Face("Dusty Crate", VEIN) == "notnode")
    ns.Gathering:Record("Zephras Isle", "Thendal", "Dusty Crate", "quest", { "Windstone Cluster" }, { ["Windstone Cluster"] = 1 })
    suite.check("its first quest item makes it sparkle at once", Face("Dusty Crate", VEIN) == "shown", Face("Dusty Crate", VEIN))
    ns.db.gathering.nodes["Zephras Isle|Thendal|Dusty Crate"] = nil
end
_G.C_QuestLog.GetQuestObjectives = function() return { { text = "15/15 Windstone Cluster", finished = true } } end
NodeSparkle:QuestLogChanged()
suite.check("not once that objective is done either", Face("Shiny Windstone", VEIN) == "notnode")
_G.C_QuestLog = nil
suite.check("facing nothing", Face(nil, nil) == "nothing")

-- A node the player gathered that the data does not know (say, Forever's).
ns.db.gathering.nodes["Elwynn Forest||Silberblatt"] = { node = "Silberblatt", kind = "herb", gathers = 3, items = {} }
suite.check("a node you gathered sparkles, in the client's language", Face("Silberblatt", VEIN) == "shown")

-- With the game's icon on the nameplate, the sparkles gather round it.
local icon = CreateFrame("Frame")
icon.GetObjectType = function() return "Frame" end
world.plate.UnitFrame = { SoftTargetFrame = icon }
NodeSparkle:HideSparkle()
suite.check("round the game's icon", Face("Copper Vein", VEIN) == "shown" and NodeSparkle.Icon(world.plate) == icon)
suite.check("down on the node, under the icon", NodeSparkle:Drop(world.plate) == NodeSparkle.DROP)
world.plate.GetEffectiveScale = function() return 0.5 end
suite.check("less far down for a plate drawn smaller", NodeSparkle:Drop(world.plate) < NodeSparkle.DROP)
world.plate.GetEffectiveScale = nil
world.plate.UnitFrame = nil
suite.check("no icon to read, still a sparkle", NodeSparkle.Icon(world.plate) == nil)

world.noPlate = true
suite.check("no nameplate, no sparkle", Face("Copper Vein", VEIN) == "noplate")
world.noPlate = nil

ns.DB:Hide("source", "Copper Vein")
suite.check("a hidden node does not", Face("Copper Vein", VEIN) == "notnode")
ns.DB:Unhide("source", "Copper Vein")

suite.check("a secret guid costs nothing worse", Face("Copper Vein", env.Secret("string")) == "nothing")

-- The game's settings.
NodeSparkle:SetEnabled(true)
suite.check("turns on the interact target", cvars.SoftTargetInteract == "3", cvars.SoftTargetInteract)
suite.check("and its nameplate", cvars.SoftTargetNameplateInteract == "1")
suite.check("looks farther", cvars.SoftTargetInteractRange == "15")
suite.check("and all the way round", cvars.SoftTargetInteractArc == "2")
suite.check("turns on the game's icon over objects", cvars.SoftTargetIconGameObject == "1" and cvars.SoftTargetIconInteract == "1")
suite.check("keeping what they were", ns.db.nodeSparkleCVars.SoftTargetInteract == "1"
    and ns.db.nodeSparkleCVars.SoftTargetNameplateInteract == "0")

local before = world.sets
NodeSparkle:ApplySettings()
suite.check("nothing set twice", world.sets == before)

cvars.SoftTargetInteractRange = "100"
NodeSparkle:ApplySettings()
suite.check("a reach Farmer set to 100 comes back down", cvars.SoftTargetInteractRange == "15")
suite.check("still keeping the player's own", ns.db.nodeSparkleCVars.SoftTargetInteractRange == "10")

NodeSparkle:SetEnabled(false)
suite.check("off puts them back", cvars.SoftTargetInteract == "1" and cvars.SoftTargetNameplateInteract == "0"
    and cvars.SoftTargetInteractRange == "10" and cvars.SoftTargetInteractArc == "0"
    and cvars.SoftTargetIconGameObject == "0" and cvars.SoftTargetIconInteract == "0")
suite.check("and forgets them", next(ns.db.nodeSparkleCVars) == nil)
suite.check("off shows nothing", Face("Copper Vein", VEIN) == "off")

cvars.SoftTargetInteract = "3"
NodeSparkle:SetEnabled(true)
suite.check("a setting already on is left alone", ns.db.nodeSparkleCVars.SoftTargetInteract == nil)
NodeSparkle:SetEnabled(false)
suite.check("and stays on after", cvars.SoftTargetInteract == "3")
cvars.SoftTargetInteract = "1"

world.fighting = true
NodeSparkle:SetEnabled(true)
suite.check("in a fight nothing is set", cvars.SoftTargetInteract == "1")
world.fighting = false
NodeSparkle:ApplySettings()
suite.check("after the fight it is", cvars.SoftTargetInteract == "3")

-- The player turns the game's Interact Key off after Farmer turned it on:
-- Farmer leaves it off from then on, and its nameplate goes back too.
cvars.SoftTargetInteract = "0"
before = world.sets
NodeSparkle:ApplySettings()
suite.check("an interact key the player turned off stays off", cvars.SoftTargetInteract == "0", cvars.SoftTargetInteract)
suite.check("and is noted as theirs", ns.db.nodeSparkleCVarsLeft.SoftTargetInteract == true)
suite.check("and nothing is kept to put back for it", ns.db.nodeSparkleCVars.SoftTargetInteract == nil)
suite.check("its nameplate goes back as they had it", cvars.SoftTargetNameplateInteract == "0")
NodeSparkle:ApplySettings()
NodeSparkle:ApplySettings()
suite.check("a loading screen later it is still off", cvars.SoftTargetInteract == "0")
suite.check("and the other settings are untouched", cvars.SoftTargetInteractRange == "15" and cvars.SoftTargetIconGameObject == "1")
NodeSparkle:SetEnabled(false)
suite.check("off leaves the interact key as the player set it", cvars.SoftTargetInteract == "0")
suite.check("and puts the rest back", cvars.SoftTargetInteractRange == "10")
NodeSparkle:SetEnabled(true)
suite.check("ticking the box again turns it on again", cvars.SoftTargetInteract == "3")
suite.check("and forgets it was left", next(ns.db.nodeSparkleCVarsLeft or {}) == nil)

-- Farmer turning the nameplate down itself (facing a creature) is no sign
-- the player changed it.
cvars.SoftTargetNameplateInteract = "0"
NodeSparkle:ApplySettings()
suite.check("the nameplate Farmer moves is not taken as the player's", cvars.SoftTargetNameplateInteract == "1"
    and not (ns.db.nodeSparkleCVarsLeft and ns.db.nodeSparkleCVarsLeft.SoftTargetNameplateInteract))
NodeSparkle:SetEnabled(false)
cvars.SoftTargetInteract = "1"
NodeSparkle:SetEnabled(true)

-- The command and the Settings box.
ns.HandleSlash("sparkle")
suite.check("/farm sparkle turns it off", ns.db.nodeSparkle == false)
suite.check("and puts the settings back", cvars.SoftTargetInteract == "1")
ns.HandleSlash("sparkle on")
suite.check("/farm sparkle on turns it on", ns.db.nodeSparkle == true)

local box = env.SettingsControl(ns, "farmer", "sparkles", "Sparkles:")
suite.check("the settings page shows it on", box:GetChecked())
env.Click(box)
suite.check("switching it off turns it off", ns.db.nodeSparkle == false)
box:GetScript("OnClick")(box)
suite.check("and ticking it back on", ns.db.nodeSparkle == true)

suite.check("a beacon unless sparkles are picked", NodeSparkle:Style() == "beacon")
ns.db.nodeSparkleStyle, ns.db.nodeSparkleStylePicked = "sparkles", nil
suite.check("the first default's sparkles become the beacon", NodeSparkle:Style() == "beacon")
ns.HandleSlash("sparkle sparkles")
suite.check("sparkles picked stay sparkles", NodeSparkle:Style() == "sparkles")
Face("Copper Vein", VEIN)
ns.HandleSlash("sparkle beacon")
suite.check("/farm sparkle beacon picks the beacon", ns.db.nodeSparkleStyle == "beacon")
suite.check("the beacon shows", NodeSparkle.beacon.holder:IsShown())
suite.check("and the sparkles go", not NodeSparkle.sparks[1].holder:IsShown())
local lookPick = env.SettingsControl(ns, "farmer", "sparkles", "Look:")
suite.check("the settings page shows the beacon", lookPick:GetValue() == "beacon", lookPick:GetValue())
lookPick.choose("sparkles")
suite.check("picking sparkles again", ns.db.nodeSparkleStyle == "sparkles"
    and NodeSparkle.sparks[1].holder:IsShown() and not NodeSparkle.beacon.holder:IsShown())

-- The game's icon, out of sight without a controller.
local gameIcon = CreateFrame("Frame")
gameIcon.GetObjectType = function() return "Frame" end
local iconAlpha = 0.8
gameIcon.GetAlpha = function() return iconAlpha end
gameIcon.SetAlpha = function(_, a) iconAlpha = a end
world.plate.UnitFrame = { SoftTargetFrame = gameIcon }
ns.HandleSlash("sparkle on")
suite.check("hidden by default", ns.DEFAULTS.nodeSparkleHideIcon == true)
Face("Copper Vein", VEIN)
suite.check("no controller: the game's icon goes see-through", iconAlpha == 0)
Face("Mailbox", VEIN)
suite.check("on anything the interact key picks", iconAlpha == 0)
cvars.GamePadEnable = "1"
Face("Copper Vein", VEIN)
suite.check("a controller brings it back as it was", iconAlpha == 0.8)
cvars.GamePadEnable = "0"
_G.C_GamePad = { IsEnabled = function() return true end }
Face("Copper Vein", VEIN)
suite.check("a controller the game reports does too", iconAlpha == 0.8)
_G.C_GamePad = nil
Face("Copper Vein", VEIN)
suite.check("hidden again without it", iconAlpha == 0)
world.fighting = true
iconAlpha = 0.5
Face("Copper Vein", VEIN)
suite.check("nothing touched in a fight", iconAlpha == 0.5)
world.fighting = false
Face("Copper Vein", VEIN)
ns.HandleSlash("sparkle icon")
suite.check("/farm sparkle icon shows it", ns.db.nodeSparkleHideIcon == false and iconAlpha == 0.8)
ns.HandleSlash("sparkle icon hide")
suite.check("/farm sparkle icon hide hides it", ns.db.nodeSparkleHideIcon == true and iconAlpha == 0)
local iconBox = env.SettingsControl(ns, "farmer", "sparkles", "Hide Game Icon:")
suite.check("the settings switch shows it on", iconBox:GetChecked())
env.Click(iconBox)
suite.check("switching it off shows the icon", ns.db.nodeSparkleHideIcon == false and iconAlpha == 0.8)
iconBox:GetScript("OnClick")(iconBox)
ns.NodeSparkle:SetEnabled(false)
suite.check("turning sparkles off gives the icon back", iconAlpha == 0.8)
ns.NodeSparkle:SetEnabled(true)
local keep = ns.db.nodeSparkleCVars
ns.db.nodeSparkleCVars = {}
Face("Copper Vein", VEIN)
suite.check("an icon the player turned on themselves is left alone", iconAlpha == 0.8)
ns.db.nodeSparkleCVars = keep

-- The plate's name, bars and level, which the game draws over every NPC and
-- object the interact key picks once Farmer turns those plates on.
local function Piece(start)
    local piece = { alpha = start }
    piece.GetAlpha = function(self) return self.alpha end
    piece.SetAlpha = function(self, a) self.alpha = a end
    return piece
end
local nameText, healthBar = Piece(1), Piece(0.9)
world.plate.UnitFrame = {
    SoftTargetFrame = gameIcon,
    name = nameText,
    GetRegions = function() return nameText end,
    GetChildren = function() return healthBar, gameIcon end,
}
ns.db.nodeSparkleHideIcon = true
Face("Copper Vein", VEIN)
suite.check("an object's plate name and bars go see-through", nameText.alpha == 0 and healthBar.alpha == 0 and iconAlpha == 0)
local NPC = "Creature-0-1-2-3-3346-0000000002"
Face("Kaja", NPC)
suite.check("a vendor's bars do, but its name stays", nameText.alpha == 1 and healthBar.alpha == 0)
ns.db.nodeSparkleHideIcon = false
Face("Kaja", NPC)
suite.check("the icon can show without the plate", iconAlpha == 0.8 and healthBar.alpha == 0 and nameText.alpha == 1)
ns.db.nodeSparkleHideIcon = true
cvars.nameplateShowFriends = "1"
Face("Kaja", NPC)
suite.check("friendly nameplates on: the vendor keeps its plate", nameText.alpha == 1 and healthBar.alpha == 0.9)
cvars.nameplateShowFriends = "0"
local realCanAttack = _G.UnitCanAttack
_G.UnitCanAttack = function() return true end
Face("Kobold Vermin", NPC)
suite.check("a mob you could fight keeps its plate", nameText.alpha == 1 and healthBar.alpha == 0.9)
-- The game still calls a dead mob one you can attack, but it shows no plate
-- over a body. The plate over a body to loot is Farmer's doing, so its empty
-- bar goes see-through like any other.
do
    local realIsDead = _G.UnitIsDead
    _G.UnitIsDead = function(unit) return unit == "softinteract" end
    Face("Elder Mistvale Gorilla", NPC)
    suite.check("a dead mob's empty bar goes see-through", healthBar.alpha == 0 and nameText.alpha == 1,
        tostring(healthBar.alpha))
    _G.UnitIsDead = realIsDead
    Face("Kobold Vermin", NPC)
    suite.check("alive again, it keeps its plate", nameText.alpha == 1 and healthBar.alpha == 0.9)
end
_G.UnitCanAttack = realCanAttack
Face("Kaja", NPC)
world.fighting = true
healthBar.alpha = 0.7
Face("Kaja", NPC)
suite.check("nothing touched in a fight either", healthBar.alpha == 0.7)
world.fighting = false
Face("Kaja", NPC)
ns.NodeSparkle:SetEnabled(false)
suite.check("turning sparkles off gives the plate back", nameText.alpha == 1 and healthBar.alpha == 0.9)
ns.NodeSparkle:SetEnabled(true)
Face("Kaja", NPC)
ns.NodeSparkle:UnveilAll()
suite.check("a fight starting gives the plate back, so a mob it goes to keeps its bars",
    nameText.alpha == 1 and healthBar.alpha == 0.9)
keep = ns.db.nodeSparkleCVars
ns.db.nodeSparkleCVars = {}
Face("Kaja", NPC)
suite.check("plates the player turned on themselves are left alone", nameText.alpha == 1)
ns.db.nodeSparkleCVars = keep
world.plate.UnitFrame = nil

-- The interact plate is only for objects: on an NPC the game moves its
-- name onto the plate, white and cut short, so the setting goes back to the
-- player's own while a creature is picked, and on again for an object.
ns.NodeSparkle:SetEnabled(true)
suite.check("an object keeps the interact plate on", Face("Copper Vein", VEIN) and cvars.SoftTargetNameplateInteract == "1")
Face("Kaja", NPC)
suite.check("an NPC gets the player's own setting back", cvars.SoftTargetNameplateInteract == "0")
suite.check("and the player's value is still kept", ns.db.nodeSparkleCVars.SoftTargetNameplateInteract == "0")
Face(nil, nil)
suite.check("facing nothing turns it on again for the next node", cvars.SoftTargetNameplateInteract == "1")
Face("Kaja", NPC)
world.fighting = true
Face("Copper Vein", VEIN)
suite.check("never changed in a fight", cvars.SoftTargetNameplateInteract == "0")
world.fighting = false
Face("Copper Vein", VEIN)
suite.check("back on for an object after the fight", cvars.SoftTargetNameplateInteract == "1")
Face("Kaja", NPC)
ns.NodeSparkle:SetEnabled(false)
suite.check("turning sparkles off leaves the player's own", cvars.SoftTargetNameplateInteract == "0")
Face("Copper Vein", VEIN)
suite.check("and nothing raises it while off", cvars.SoftTargetNameplateInteract == "0")
ns.NodeSparkle:SetEnabled(true)
keep = ns.db.nodeSparkleCVars
ns.db.nodeSparkleCVars = {}
cvars.SoftTargetNameplateInteract = "1"
Face("Kaja", NPC)
suite.check("a plate the player turned on is left alone", cvars.SoftTargetNameplateInteract == "1")
ns.db.nodeSparkleCVars = keep

-- Already on before Farmer came to it, with friendly NPC nameplates off:
-- the player's value is kept to put back, NPCs lose the plate and nodes
-- keep it while sparkles are on.
ns.NodeSparkle:SetEnabled(false)
keep = ns.db.nodeSparkleCVars
ns.db.nodeSparkleCVars = {}
cvars.SoftTargetNameplateInteract = "1"
cvars.nameplateShowFriendlyNPCs = "0"
ns.NodeSparkle:SetEnabled(true)
suite.check("a plate already on is kept to put back", ns.db.nodeSparkleCVars.SoftTargetNameplateInteract == "1")
Face("Kaja", NPC)
suite.check("an NPC loses the plate when friendly NPC nameplates are off", cvars.SoftTargetNameplateInteract == "0")
Face("Copper Vein", VEIN)
suite.check("a node still gets it", cvars.SoftTargetNameplateInteract == "1")
cvars.nameplateShowFriendlyNPCs = "1"
Face("Kaja", NPC)
suite.check("with friendly NPC nameplates on it stays", cvars.SoftTargetNameplateInteract == "1")
cvars.nameplateShowFriendlyNPCs = "0"
Face("Kaja", NPC)
ns.NodeSparkle:SetEnabled(false)
suite.check("turning sparkles off puts the player's own back", cvars.SoftTargetNameplateInteract == "1")
cvars.nameplateShowFriendlyNPCs = nil
cvars.SoftTargetNameplateInteract = "0"
ns.db.nodeSparkleCVars = keep

-- Fishing: a cast lands past the usual reach, so the reach goes up while
-- the Fishing channel runs, and comes back when it ends.
NodeSparkle:SetEnabled(true)
cvars.SoftTargetInteractRange = "15"
ns.db.nodeSparkleFishingRange = nil
NodeSparkle:FishingStarted(12345)
suite.check("another channel leaves the reach alone", cvars.SoftTargetInteractRange == "15" and not NodeSparkle.fishing)
NodeSparkle:FishingStarted(7620)
suite.check("fishing reaches as far as the bobber lands",
    cvars.SoftTargetInteractRange == tostring(NodeSparkle.FISHING_RANGE), cvars.SoftTargetInteractRange)
suite.check("keeping what it was", ns.db.nodeSparkleFishingRange == "15")
suite.check("the bobber far out shows", Face("Fishing Bobber", VEIN) == "shown")
suite.check("a bobber named a little differently too", Face("Fishing Bobber (Forever)", VEIN) == "shown")
NodeSparkle:FishingStopped()
suite.check("the reach comes back after the cast", cvars.SoftTargetInteractRange == "15" and ns.db.nodeSparkleFishingRange == nil)
suite.check("and the bobber goes with the cast", Face("Fishing Bobber (Forever)", VEIN) == "notnode")
cvars.SoftTargetInteractRange = "50"
NodeSparkle:FishingStarted(7620)
suite.check("a reach already farther is left alone", cvars.SoftTargetInteractRange == "50" and ns.db.nodeSparkleFishingRange == nil)
NodeSparkle:FishingStopped()
cvars.SoftTargetInteractRange = "15"
world.fighting = true
NodeSparkle:FishingStarted(7620)
suite.check("nothing set in a fight", cvars.SoftTargetInteractRange == "15")
NodeSparkle:FishingStopped()
world.fighting = false
NodeSparkle:FishingStarted(7620)
world.fighting = true
NodeSparkle:FishingStopped()
suite.check("a fight ending the cast waits to put it back", cvars.SoftTargetInteractRange == tostring(NodeSparkle.FISHING_RANGE))
world.fighting = false
NodeSparkle:LowerReach()
suite.check("and puts it back after", cvars.SoftTargetInteractRange == "15")
NodeSparkle:FishingStarted(7620)
NodeSparkle:SetEnabled(false)
suite.check("turning it off mid-cast puts the reach back", ns.db.nodeSparkleFishingRange == nil)
NodeSparkle:FishingStopped()
NodeSparkle:SetEnabled(true)
NodeSparkle:FishingStarted(7620)
NodeSparkle.fishing = nil   -- the game closed mid-cast
NodeSparkle:LowerReach()
suite.check("a reach left raised is put back at the next login", cvars.SoftTargetInteractRange == "15")

-- A /reload or logout while the line is out: the player's own reach, 10,
-- is what logout puts back and what turning sparkles off brings back.
do
    NodeSparkle:SetEnabled(false)
    cvars.SoftTargetInteractRange = "10"
    ns.db.nodeSparkleCVars, ns.db.nodeSparkleFishingRange = nil, nil
    NodeSparkle:SetEnabled(true)
    NodeSparkle:FishingStarted(7620)
    suite.check("the line is out", cvars.SoftTargetInteractRange == tostring(NodeSparkle.FISHING_RANGE))
    NodeSparkle:RestoreForLogout()
    suite.check("logout puts the player's reach back", cvars.SoftTargetInteractRange == "10", cvars.SoftTargetInteractRange)
    NodeSparkle.fishing = nil
    -- The next login, PLAYER_ENTERING_WORLD first.
    NodeSparkle:LowerReach()
    NodeSparkle:ApplySettings()
    suite.check("the sparkle's reach is on again", cvars.SoftTargetInteractRange == "15", cvars.SoftTargetInteractRange)
    NodeSparkle:SetEnabled(false)
    suite.check("and turned off, the player has 10 again", cvars.SoftTargetInteractRange == "10", cvars.SoftTargetInteractRange)
    NodeSparkle:SetEnabled(true)
end

-- Colours (the owner, 2026-10-24): herbs and ore by your skill, quest
-- things blue, chests, schools and the bobber white, gold when off.
local C = NodeSparkle.COLORS
local realSkills = ns.Spots.Skills
local skills = { Mining = 10 }
ns.Spots.Skills = function() return skills end
suite.check("colours on by default", ns.DEFAULTS.nodeSparkleColors == true)
suite.check("corpses off by default", ns.DEFAULTS.nodeSparkleCorpses == false)
local skill, need = NodeSparkle:NodeNeeds("Copper Vein")
suite.check("a vein knows its need", skill == "Mining" and need == 1)
Face("Copper Vein", VEIN)
suite.check("a vein just reached is orange", NodeSparkle.tint == C.orange)
skills.Mining = 30
Face("Copper Vein", VEIN)
suite.check("further on it is yellow", NodeSparkle.tint == C.yellow)
skills.Mining = 200
Face("Copper Vein", VEIN)
suite.check("far past it stays green", NodeSparkle.tint == C.green)
skills = { Herbalism = 50 }
Face("Copper Vein", VEIN)
suite.check("without Mining it is grey and still shows", NodeSparkle.tint == C.grey and NodeSparkle.frame:IsShown())
suite.check("too low is grey", NodeSparkle.SkillColor(40, 65, true) == C.grey)
skills = nil
Face("Copper Vein", VEIN)
suite.check("no skills read is gold", NodeSparkle.tint == NodeSparkle.GOLD)

-- Forever's "Wilted Peacebloom" and "Stunted Silverleaf" (a player's
-- report, 2026-11-05): a word in front of a known node still sparkles, in
-- that node's skill colour.
skills = { Herbalism = 200 }
suite.check("a wilted herb is a node", NodeSparkle:IsNode("Wilted Peacebloom"))
suite.check("a stunted herb is a node", NodeSparkle:IsNode("Stunted Silverleaf"))
local herbSkill, herbNeed = NodeSparkle:NodeNeeds("Wilted Peacebloom")
suite.check("a wilted herb takes its herb's need", herbSkill == "Herbalism" and herbNeed == 1)
Face("Wilted Peacebloom", VEIN)
suite.check("a wilted herb sparkles green far past it", NodeSparkle.frame:IsShown() and NodeSparkle.tint == C.green)
suite.check("a name that only ends in a word is not a node", not NodeSparkle:IsNode("Copper Veinstone"))
suite.check("an unknown name is still not a node", not NodeSparkle:IsNode("Wilted Old Statue"))
ns.db.gathering.nodes["test|Stunted Silverleaf"] = { node = "Stunted Silverleaf", kind = "herb" }
local leafSkill = NodeSparkle:NodeNeeds("Stunted Silverleaf")
suite.check("a gathered stunted herb still takes its herb's need", leafSkill == "Herbalism")
ns.db.gathering.nodes["test|Stunted Silverleaf"] = nil
Face("Battered Chest", VEIN)
suite.check("a chest is white", NodeSparkle.tint == C.white)
Face("Fishing Bobber", VEIN)
suite.check("the bobber is white", NodeSparkle.tint == C.white)
-- The bobber's own switch (a player found the beam hid the bob, 2026-11-07).
suite.check("bobber beam on by default", ns.DEFAULTS.nodeSparkleBobber == true)
ns.HandleSlash("sparkle bobber off")
suite.check("bobber off is saved", ns.db.nodeSparkleBobber == false)
suite.check("the bobber gets nothing while it is off", Face("Fishing Bobber", VEIN) == "notnode"
    and not NodeSparkle.frame:IsShown())
Face("Battered Chest", VEIN)
suite.check("a chest still sparkles with the bobber off", NodeSparkle.frame:IsShown())
suite.check("the bobber is still known for reeling in", NodeSparkle:IsBobber("Fishing Bobber"))
local bobberSwitch = env.SettingsControl(ns, "farmer", "sparkles", "Bobber Beam:")
ns.SettingsUI:Refresh()
suite.check("Settings shows it off", bobberSwitch and not bobberSwitch:GetChecked())
ns.HandleSlash("sparkle bobber on")
suite.check("bobber on again", ns.db.nodeSparkleBobber == true)
suite.check("and it shines", Face("Fishing Bobber", VEIN) == "shown")
skills = { Mining = 30 }
ns.HandleSlash("sparkle colors off")
suite.check("colors off is saved", ns.db.nodeSparkleColors == false)
Face("Copper Vein", VEIN)
suite.check("and everything is gold", NodeSparkle.tint == NodeSparkle.GOLD)
ns.HandleSlash("sparkle colors on")
Face("Copper Vein", VEIN)
suite.check("colors come back", NodeSparkle.tint == C.yellow)
NodeSparkle:SetStyle("sparkles")
suite.check("a new look keeps the colour", NodeSparkle.tint == C.yellow and #NodeSparkle.sparks[1].tinted == 2)
NodeSparkle:SetStyle("beacon")

-- A corpse you can skin (off until ticked).
local CORPSE = "Creature-0-1-2-3-3099-0000000002"
local dead, level = true, 12
local realDead, realLevel = _G.UnitIsDead, _G.UnitLevel
_G.UnitIsDead = function(unit) if unit == "softinteract" then return dead end return realDead and realDead(unit) end
_G.UnitLevel = function(unit) if unit == "softinteract" then return level end return realLevel and realLevel(unit) end
local realTips = _G.C_TooltipInfo
local tipLines = { { leftText = "Dire Mottled Boar" }, { leftText = "Skinnable" } }
_G.C_TooltipInfo = { GetUnit = function() return { lines = tipLines } end }
skills = { Skinning = 30 }
suite.check("a corpse gets nothing while it is off", Face("Dire Mottled Boar", CORPSE) == "nothing")
ns.HandleSlash("sparkle corpses on")
suite.check("corpses on is saved", ns.db.nodeSparkleCorpses == true)
suite.check("a skinnable corpse sparkles", Face("Dire Mottled Boar", CORPSE) == "shown")
suite.check("in your Skinning's colour", NodeSparkle.tint == C.orange)
suite.check("its plate stays on", NodeSparkle:FitPlateToTarget() == "1")
dead = false
suite.check("a live beast does not", Face("Dire Mottled Boar", CORPSE) == "nothing")
dead = true
tipLines = { { leftText = "Dire Mottled Boar" } }
suite.check("one that can't be skinned does not", Face("Dire Mottled Boar", CORPSE) == "nothing")
tipLines = { { leftText = "Dire Mottled Boar" }, { leftText = "Skinnable" } }
skills = { Mining = 30 }
suite.check("not without Skinning", Face("Dire Mottled Boar", CORPSE) == "nothing")
skills = { Skinning = 30 }
Face("Dire Mottled Boar", CORPSE)
ns.GrindGather:NoteSkin("Dire Mottled Boar", CORPSE, {}, {})
suite.check("once skinned it goes", not NodeSparkle.frame:IsShown()
    and Face("Dire Mottled Boar", CORPSE) == "nothing")
ns.HandleSlash("sparkle corpses off")
suite.check("corpses off again", ns.db.nodeSparkleCorpses == false)
_G.UnitIsDead, _G.UnitLevel, _G.C_TooltipInfo = realDead, realLevel, realTips
ns.Spots.Skills = realSkills

ns.HandleSlash("sparkle check")
suite.check("the check is kept for a report", ns.db.lastProbe and ns.db.lastProbe.check == "sparkle check")

-- A pack of mobs coming into view adds many nameplates in one frame. The
-- first is looked at at once (so nothing flashes) and the rest wait for one
-- more look on the next frame, not one look each.
do
    local queued = {}
    local savedTimer = _G.C_Timer
    _G.C_Timer = { After = function(_, fn) queued[#queued + 1] = fn end }
    local savedSafe = NodeSparkle.SafeRefresh
    local looks = 0
    NodeSparkle.SafeRefresh = function(self, ...) looks = looks + 1 end
    for _ = 1, 8 do NodeSparkle:OnPlateAdded() end
    suite.check("eight plates in one frame look once at once", looks == 1, tostring(looks))
    for _, fn in ipairs(queued) do fn() end
    suite.check("and once more on the next frame", looks == 2, tostring(looks))
    queued = {}
    NodeSparkle:OnPlateAdded()
    suite.check("a lone plate later looks at once", looks == 3, tostring(looks))
    for _, fn in ipairs(queued) do fn() end
    suite.check("with no second look when nothing else came", looks == 3, tostring(looks))
    NodeSparkle.SafeRefresh = savedSafe
    _G.C_Timer = savedTimer
end

-- Logging out puts the game's settings back, so a game started with Farmer
-- turned off shows no health bars over NPCs up close (the owner's report,
-- 2026-11-26: Farmer off for a test, the interact nameplate stayed on).
do
    local function Fire(event) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event) end
    NodeSparkle:OnEnable()
    NodeSparkle:SetEnabled(false)
    cvars.SoftTargetInteract, cvars.SoftTargetNameplateInteract = "1", "0"
    NodeSparkle:SetEnabled(true)
    suite.check("on again before logout", cvars.SoftTargetInteract == "3" and cvars.SoftTargetNameplateInteract == "1")
    Fire("PLAYER_LOGOUT")
    suite.check("logout puts the nameplate back", cvars.SoftTargetNameplateInteract == "0", cvars.SoftTargetNameplateInteract)
    suite.check("and the interact key", cvars.SoftTargetInteract == "1" and cvars.SoftTargetInteractRange == "10")
    suite.check("the box stays ticked", ns.db.nodeSparkle == true)
    Fire("PLAYER_ENTERING_WORLD")
    suite.check("the next login turns them on again", cvars.SoftTargetInteract == "3" and cvars.SoftTargetNameplateInteract == "1")
    suite.check("keeping the player's own again", ns.db.nodeSparkleCVars.SoftTargetInteract == "1")
    -- A setting the player turned back mid-session stays theirs.
    cvars.SoftTargetInteract = "0"
    Fire("PLAYER_LOGOUT")
    suite.check("an interact key turned off before logout stays off", cvars.SoftTargetInteract == "0")
    suite.check("and is noted as theirs", ns.db.nodeSparkleCVarsLeft.SoftTargetInteract == true)
    Fire("PLAYER_ENTERING_WORLD")
    suite.check("and is not turned on at the next login", cvars.SoftTargetInteract == "0")
    NodeSparkle:SetEnabled(false)
    NodeSparkle:SetEnabled(true)
end

-- At login the game loads its own copy of its settings after Farmer turned
-- them on, and that copy holds what logout put back. The sparkles stayed off
-- until the box was ticked off and on (players' reports, 2026-11-28, 1.37.0).
do
    local function Fire(event, ...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...) end
    local queued = {}
    local savedTimer = _G.C_Timer
    _G.C_Timer = { After = function(_, fn) queued[#queued + 1] = fn end }
    NodeSparkle:OnEnable()
    NodeSparkle:SetEnabled(false)
    cvars.SoftTargetInteract, cvars.SoftTargetNameplateInteract = "1", "0"
    NodeSparkle:SetEnabled(true)
    Fire("PLAYER_LOGOUT")
    Fire("PLAYER_ENTERING_WORLD", true, false)
    suite.check("login turns them on", cvars.SoftTargetInteract == "3")
    -- The game's own copy comes in over them.
    cvars.SoftTargetInteract, cvars.SoftTargetNameplateInteract = "1", "0"
    cvars.SoftTargetIconGameObject, cvars.SoftTargetIconInteract = "0", "0"
    Fire("VARIABLES_LOADED")
    suite.check("the game's late settings are turned on again", cvars.SoftTargetInteract == "3"
        and cvars.SoftTargetIconGameObject == "1", cvars.SoftTargetInteract)
    suite.check("and are not taken as the player's choice", next(ns.db.nodeSparkleCVarsLeft or {}) == nil)
    suite.check("the player's own is still kept", ns.db.nodeSparkleCVars.SoftTargetInteract == "1")
    -- A client that loads them late with no event: a look a moment after login.
    cvars.SoftTargetInteract = "1"
    for _, fn in ipairs(queued) do fn() end
    suite.check("a look after login turns them on again", cvars.SoftTargetInteract == "3", cvars.SoftTargetInteract)
    suite.check("still not the player's choice", next(ns.db.nodeSparkleCVarsLeft or {}) == nil)
    -- Later in the session, the player turning it off is still theirs.
    cvars.SoftTargetInteract = "0"
    Fire("PLAYER_ENTERING_WORLD", false, false)
    suite.check("turned off mid-session stays off", cvars.SoftTargetInteract == "0")
    suite.check("and is noted as theirs", ns.db.nodeSparkleCVarsLeft.SoftTargetInteract == true)
    _G.C_Timer = savedTimer
    NodeSparkle:SetEnabled(false)
    NodeSparkle:SetEnabled(true)
end

-- Saves this fault marked "turned back by the player" are cleared once.
do
    ns.db.nodeSparkleCVarsLeft = { SoftTargetInteract = true }
    ns.db.nodeSparkleLeftCleared = nil
    NodeSparkle:ClearOldLeft()
    suite.check("old notes from the login fault are cleared", next(ns.db.nodeSparkleCVarsLeft or {}) == nil)
    ns.db.nodeSparkleCVarsLeft = { SoftTargetInteract = true }
    NodeSparkle:ClearOldLeft()
    suite.check("only once", ns.db.nodeSparkleCVarsLeft.SoftTargetInteract == true)
    ns.db.nodeSparkleCVarsLeft = nil
end

ns.SettingsUI:Hide()

suite.done()

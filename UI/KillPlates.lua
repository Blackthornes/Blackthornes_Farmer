-- Blackthornes Farmer -- UI/KillPlates.lua
-- Your kill count to the left of a mob's nameplate, as its tooltip has it.
--
--   7/20 [Plainstrider]           (until drop rates unlock at 20)
--   134 [Plainstrider]            (your kills from 20 on)
--   134  1s 20c [Plainstrider]    (with "Worth on nameplates" ticked)
--   134 (crown) [Plainstrider]    (from 100 kills, the kills panel's mark)
--
-- A player asked, the owner said build it (2026-10-15). The numbers are
-- the tooltip's own (KillTooltip.Kills, KillTooltip:Worth), so the two
-- never disagree, and the worth only shows from 20 of your own kills,
-- never from the database's rates. "Kill count on nameplates"
-- (`killPlates`, on unless unticked) and "Worth on nameplates"
-- (`killPlatesWorth`, off unless ticked) on the Map & goals page, account
-- wide, never rename either; `/farm plates [on|off|worth on|off]`.
-- "Hide Count After 20 Kills:" (`killPlatesHideDone`, off unless picked,
-- account wide, never rename it; a player asked, the owner said yes
-- 2026-12-31) takes the count and its crown off once the mob's drop rates
-- unlock. The worth, a choice of its own, stays.
-- "Counter Position" picks where it sits (a player asked, the owner said
-- yes 2026-10-18, since it covered another nameplate addon's text):
-- `killPlatesSide`, "above", "below", "left" or "right", "left" unless
-- picked, account wide, never rename it. Above sits over the name, below
-- under the health and cast bars, so none of them covers the plate's own
-- text. On the side the quest count sits too ("Quest Count Position",
-- right unless picked) it stands past the quest count, further from the
-- name, so the two never sit on each other.
-- "Move Count Left or Right" and "Move Count Up or Down" (a player asked,
-- the owner said yes 2027-01-02) move the count, its worth and its crown
-- from that spot: `killPlatesX` and `killPlatesY`, 0 unless moved, right and
-- up above 0, up to MOVE_MAX each way, account wide, never rename either.
--
-- Which mobs: the same as the tooltip. A creature you can attack, or one
-- you have killed; never a player, a pet or a critter, and never a hidden
-- mob. Only where the game lets addons read a nameplate (not inside
-- dungeons), and only the plates the player has turned on.
--
-- Nothing is written on a game frame: each count is Farmer's own frame on
-- UIParent, anchored to the left of the nameplate's name (or the plate),
-- never parented to it, as UI/QuestMobs.lua does on the right. Smooth play:
-- a plate is read when it appears, and again only when a mob of the same
-- name is killed, a setting changes or the hide list moves; the worth is
-- the tooltip's kept answer, and the text is set only when it changed. No
-- OnUpdate, no ticker. Every client value is read in a pcall.
--
-- Easy to see on any ground (the owner said yes, 2026-10-26, after the red
-- count got lost on Durotar's red earth): the count is bright gold, a size
-- up, with a dark outline. When a kill moves it, it pops: it grows, glows
-- gold behind it and settles back (`KillPlates:Cheer`). The game plays the
-- animations, so nothing runs per frame here. Window effects Full only;
-- Subtle and Off show the new number with no motion. Nothing floats off
-- it. Like the other kill marks, never announced.

local ADDON, ns = ...
local L = ns.L

local KillPlates = ns.NewModule("KillPlates")

local labels = {}      -- [plate] = { frame, text, shown }
local plateOf = {}     -- [unit token] = plate
local nameOf = {}      -- [unit token] = the mob's name, as its kills are kept

local GOLD = "ffffe7a0"

local Field = ns.Util.Field

function KillPlates:IsEnabled()
    return not (ns.db and ns.db.killPlates == false)
end

KillPlates.SIDES = { "above", "below", "left", "right" }
local IS_SIDE = { above = true, below = true, left = true, right = true }

--- Where the count sits beside the plate: "left" unless picked.
function KillPlates:Side()
    local side = ns.db and ns.db.killPlatesSide
    if IS_SIDE[side] then return side end
    return "left"
end

KillPlates.MOVE_MAX = 100      -- how far the count can be moved each way

local function Moved(value)
    if type(value) ~= "number" or value ~= value then return 0 end
    return math.max(-KillPlates.MOVE_MAX, math.min(KillPlates.MOVE_MAX, value))
end

--- How far the count is moved from its side's spot: right, up.
function KillPlates:Offset()
    if not ns.db then return 0, 0 end
    return Moved(ns.db.killPlatesX), Moved(ns.db.killPlatesY)
end

function KillPlates:WorthEnabled()
    return self:IsEnabled() and ns.db and ns.db.killPlatesWorth == true or false
end

--- Whether a mob's count goes away once its drop rates unlock.
function KillPlates:HidesDone()
    return ns.db ~= nil and ns.db.killPlatesHideDone == true
end

--------------------------------------------------------------------------------
-- The text
--------------------------------------------------------------------------------

--- What to show for a mob of this name, from its kills, or nil when the
--- count is put away and no worth stands in its place.
function KillPlates:TextFor(name)
    local Tooltip = ns.KillTooltip
    local kills = Tooltip.Kills(name)
    local need = ns.Tracker.MIN_KILLS
    if kills < need then
        return ("|c%s%d/%d|r"):format(GOLD, kills, need)
    end
    local worth
    if self:WorthEnabled() then
        local ok, entry = pcall(Tooltip.Read, Tooltip, name, kills)
        if ok and type(entry) == "table" and entry.text and not entry.estimate then
            worth = entry.text
        end
    end
    if self:HidesDone() then return worth end
    local text = ("|c%s%d|r"):format(GOLD, kills)
    if worth then text = text .. "  " .. worth end
    -- The crown you earned on this mob, next to its name.
    local crown = Tooltip.Crown(kills)
    if crown then text = text .. " " .. crown end
    return text
end

--- The mob over `unit` and its text, or nil: a creature you could farm or
--- have killed, not hidden.
function KillPlates:Read(unit)
    if type(UnitGUID) ~= "function" then return nil end
    local ok, value = pcall(UnitGUID, unit)
    local guid = ok and ns.Harvest.Readable(value) or nil
    if type(guid) ~= "string" or not ns.Harvest.NpcID(guid) then return nil end
    if not (guid:find("^Creature%-") or guid:find("^Vehicle%-")) then return nil end

    local Tooltip = ns.KillTooltip
    local name = Tooltip:MobName(unit, guid)
    if not name then return nil end
    if ns.DB and ns.DB:IsHiddenSource(name) then return nil end
    local key = Tooltip.KeyHere(name, guid)
    if Tooltip.Kills(key) == 0 and Tooltip:Attackable(unit) ~= true then return nil end
    return name, self:TextFor(key)
end

--------------------------------------------------------------------------------
-- The labels
--------------------------------------------------------------------------------

local PlateFor = ns.QuestMobs.PlateFor

--- The nameplate's name text, when the game lets us read it.
local function NameText(plate)
    local name = Field(Field(plate, "UnitFrame"), "name")
    if type(name) ~= "table" then return nil end
    local ok, kind = pcall(function() return name:GetObjectType() end)
    if ok and kind == "FontString" then return name end
    return nil
end

local function Label(plate)
    local entry = labels[plate]
    if entry then return entry end
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(KillPlates.WIDTH, KillPlates.HEIGHT)
    pcall(frame.EnableMouse, frame, false)
    local text = ns.Theme.CreateLabel(frame, "normal", "text")
    local size = (ns.Theme.sizes and ns.Theme.sizes.normal or 12) + KillPlates.SIZE_UP
    pcall(text.SetFont, text, ns.Theme.FONT, size, "OUTLINE")
    pcall(text.SetShadowOffset, text, 1, -1)
    frame:Hide()
    entry = { frame = frame, text = text }
    labels[plate] = entry
    return entry
end

KillPlates.WIDTH, KillPlates.HEIGHT = 80, 16   -- the count's own frame
KillPlates.SIZE_UP = 2         -- points over the usual label size
KillPlates.POP = 1.3           -- how big the count grows on a kill
KillPlates.GROW = 0.12         -- seconds to grow
KillPlates.SETTLE = 0.3        -- seconds to settle back

--- A scale step, by the older calls where the client has no SetScale.
local function Grow(piece, by)
    if piece.SetScale then piece:SetScale(by, by)
    else piece:SetScaleFrom(1, 1); piece:SetScaleTo(by, by) end
end

--- The pop and the glow, made the first time a kill moves this count.
--- Each is left out when the client will not make it.
local function Cheers(entry)
    if entry.cheers then return entry.cheers end
    local frame, cheers = entry.frame, {}
    pcall(function()
        local glow = frame:CreateTexture(nil, "BACKGROUND")
        glow:SetTexture(([[Interface\AddOns\%s\Media\Frame\Glow]]):format(ADDON))
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(1, 0.82, 0.3)
        glow:SetPoint("TOPLEFT", entry.text, "TOPLEFT", -10, 8)
        glow:SetPoint("BOTTOMRIGHT", entry.text, "BOTTOMRIGHT", 10, -8)
        glow:SetAlpha(0)
        local group = glow:CreateAnimationGroup()
        local up = group:CreateAnimation("Alpha")
        up:SetFromAlpha(0); up:SetToAlpha(1); up:SetDuration(KillPlates.GROW); up:SetOrder(1)
        local down = group:CreateAnimation("Alpha")
        down:SetFromAlpha(1); down:SetToAlpha(0); down:SetDuration(0.4); down:SetOrder(2)
        if group.Play then cheers.glow = group end
    end)
    pcall(function()
        local group = frame:CreateAnimationGroup()
        local grow = group:CreateAnimation("Scale")
        Grow(grow, KillPlates.POP)
        grow:SetDuration(KillPlates.GROW); grow:SetSmoothing("OUT"); grow:SetOrder(1)
        local settle = group:CreateAnimation("Scale")
        Grow(settle, 1 / KillPlates.POP)
        settle:SetDuration(KillPlates.SETTLE); settle:SetSmoothing("IN_OUT"); settle:SetOrder(2)
        cheers.steps = { grow, settle }
        if group.Play then cheers.pop = group end
    end)
    entry.cheers = cheers
    return cheers
end

local function Replay(group)
    if not group then return end
    pcall(group.Stop, group)
    pcall(group.Play, group)
end

-- The pop grows from the side that faces the plate, so the count never
-- slides over the mob's name.
local ORIGIN = { left = "RIGHT", right = "LEFT", above = "BOTTOM", below = "TOP" }

--- A kill moved this count: pop it with a gold glow.
-- @return true when it played
function KillPlates:Cheer(entry)
    if not entry or not entry.frame:IsShown() then return nil end
    local level = ns.Motion and ns.Motion.Level and ns.Motion.Level() or "full"
    if level ~= "full" then return nil end
    local cheers = Cheers(entry)
    local point = ORIGIN[entry.placed or self:Side()] or "CENTER"
    for _, step in ipairs(cheers.steps or {}) do
        pcall(step.SetOrigin, step, point, 0, 0)
    end
    Replay(cheers.pop)
    Replay(cheers.glow)
    return true
end

local JUSTIFY = { left = "RIGHT", right = "LEFT", above = "CENTER", below = "CENTER" }

--- The lowest bar under the name the game lets us read: the cast bar
--- (so a cast never runs over the count, its spell name either; see
--- `KillPlates.CastTextRoom`), else the health bar.
local function LowestBar(plate)
    local unitFrame = Field(plate, "UnitFrame")
    for _, key in ipairs({ "castBar", "CastBar", "healthBar", "HealthBar" }) do
        local bar = Field(unitFrame, key)
        if type(bar) == "table" then
            local ok, kind = pcall(function() return bar:GetObjectType() end)
            if ok and type(kind) == "string" then return bar end
        end
    end
    return nil
end

--- A number the client hands over plainly, or nil (a secret or an error).
local function Plain(fn)
    local ok, value = pcall(fn)
    if not ok or type(value) ~= "number" then return nil end
    local test = _G.issecretvalue
    if type(test) == "function" then
        local tested, secret = pcall(test, value)
        if not tested or secret == true then return nil end
    end
    return value
end

--- A piece's bottom edge in screen pixels, or nil when the client won't say.
local function Bottom(piece)
    if type(piece) ~= "table" then return nil end
    local bottom = Plain(function() return piece:GetBottom() end)
    if not bottom then return nil end
    local scale = Plain(function() return piece:GetEffectiveScale() end)
    if not scale or scale <= 0 then scale = 1 end
    return bottom * scale
end

--- How far a cast's spell name and icon hang under the cast bar. Forever
--- writes the spell's name on its own line under the bar, so a count put
--- right under the bar sat on the name while a mob cast (a player's
--- report, 2026-12-21). Read off the plate when the client lets us;
--- else, when the name is tied under the bar, a set `CAST_TEXT_ROOM`.
KillPlates.CAST_TEXT_ROOM = 12
function KillPlates.CastTextRoom(bar, frame)
    local barBottom = Bottom(bar)
    local lowest, nameUnder, below
    for _, key in ipairs({ "Text", "Icon" }) do
        local piece = Field(bar, key)
        if type(piece) == "table" then
            local bottom = Bottom(piece)
            if barBottom and bottom and (not lowest or bottom < lowest) then lowest = bottom end
            if key == "Text" then
                if barBottom and bottom and bottom < barBottom then nameUnder = true end
                local ok, tied = pcall(function()
                    local point, _, relative = piece:GetPoint(1)
                    if type(point) ~= "string" or type(relative) ~= "string" then return false end
                    local test = _G.issecretvalue
                    if type(test) == "function" and (test(point) or test(relative)) then return false end
                    return point:find("^TOP") ~= nil and relative:find("^BOTTOM") ~= nil
                end)
                below = ok and tied == true
            end
        end
    end
    local room = 0
    if barBottom and lowest then
        local scale = frame and Plain(function() return frame:GetEffectiveScale() end) or 1
        if not scale or scale <= 0 then scale = 1 end
        room = (barBottom - lowest) / scale
        if room < 0 or room >= 60 then room = 0 end
        room = math.ceil(room)
    end
    -- With no cast on, the spell name is empty and only a line tall once
    -- a cast fills it in, so a name under the bar always gets its room.
    if below or nameUnder then room = math.max(room, KillPlates.CAST_TEXT_ROOM) end
    return room
end

--- Whether a fight is on, read in a pcall; no when the client won't say.
local InCombat = ns.Util.InCombat

--- How many points the frame stands on, or nil when the client won't say.
local function Points(frame)
    local ok, count = pcall(function() return frame:GetNumPoints() end)
    if ok and type(count) == "number" then return count end
    return nil
end

--- Where the count's middle goes for this side: what it hangs on, which
--- point of that, and how far off. On the side the quest count stands
--- too, it goes past the quest count, further from the name, so the two
--- never sit on each other.
-- @return anchor, relative point, x, y, and true when past the quest count
function KillPlates:Spot(plate, frame, side)
    local halfW, halfH = KillPlates.WIDTH / 2, KillPlates.HEIGHT / 2
    local name = NameText(plate)
    local quest = ns.QuestMobs and ns.QuestMobs.LabelFor and ns.QuestMobs:LabelFor(plate)
    if quest and quest.side ~= side then quest = nil end
    if quest then
        if side == "left" then return quest.text, "LEFT", -4 - halfW, 0, true
        elseif side == "right" then return quest.text, "RIGHT", 4 + halfW, 0, true
        elseif side == "above" then return quest.text, "TOP", 0, 1 + halfH, true end
        return quest.text, "BOTTOM", 0, -1 - halfH, true
    elseif side == "left" then
        if name then return name, "LEFT", -4 - halfW, 0 end
        return plate, "LEFT", -2 - halfW, 0
    elseif side == "right" then
        if ns.QuestMobs and ns.QuestMobs.Anchor then
            local anchor, gap = ns.QuestMobs.Anchor(plate, frame)
            return anchor, "RIGHT", gap + halfW, 0
        end
        if name then return name, "RIGHT", 4 + halfW, 0 end
        return plate, "RIGHT", 2 + halfW, 0
    elseif side == "above" then
        return name or plate, "TOP", 0, 2 + halfH
    end
    local bar = LowestBar(plate)
    if not bar then return plate, "BOTTOM", 0, -2 - halfH end
    local room = 0
    if bar == Field(Field(plate, "UnitFrame"), "castBar") or bar == Field(Field(plate, "UnitFrame"), "CastBar") then
        room = KillPlates.CastTextRoom(bar, frame)
    end
    return bar, "BOTTOM", 0, -2 - halfH - room
end

--- The plate's own edge on this side, when the name's spot is refused.
local function ByPlate(plate, side)
    local halfW, halfH = KillPlates.WIDTH / 2, KillPlates.HEIGHT / 2
    if side == "left" then return "LEFT", -2 - halfW, 0
    elseif side == "right" then return "RIGHT", 2 + halfW, 0
    elseif side == "above" then return "TOP", 0, 2 + halfH end
    return "BOTTOM", 0, -2 - halfH
end

--- Lays the count out on the side picked. The frame stands on one point,
--- its middle, which each move replaces, so it is never without a spot
--- (nothing clears it). In a fight the game can refuse the move without
--- a word: in a group someone is nearly always fighting, and a count
--- placed then had no spot and stayed hidden while its plate was up,
--- though the kills still counted (a player's report, 2026-11-30). A spot
--- refused is tried again when the fight ends, as UI/QuestMobs.lua does.
-- @return true when the frame stands somewhere
function KillPlates:Place(plate, entry)
    local side = self:Side()
    local frame = entry.frame
    local right, up = self:Offset()
    local anchor, relative, x, y, beside = self:Spot(plate, frame, side)
    local ok = pcall(frame.SetPoint, frame, "CENTER", anchor, relative, x + right, y + up)
    if not ok and anchor ~= plate then
        beside = nil
        relative, x, y = ByPlate(plate, side)
        ok = pcall(frame.SetPoint, frame, "CENTER", plate, relative, x + right, y + up)
    end
    if not ok or Points(frame) == 0 then
        entry.placed, entry.beside, entry.waiting = nil, nil, true
        KillPlates.waiting = true
        return false
    end
    entry.placed, entry.beside, entry.waiting = side, beside, nil
    if entry.layout ~= side then
        -- The words are Farmer's own, on Farmer's own frame, so they can
        -- move any time; the frame's point is the one never cleared.
        local text, justify = entry.text, JUSTIFY[side]
        pcall(text.ClearAllPoints, text)
        pcall(text.SetPoint, text, justify)
        pcall(text.SetJustifyH, text, justify)
        entry.layout = side
    end
    return true
end

--- Move a count already showing, but only out of a fight: in one the
--- plate's edges are secret and the move can be refused, so it keeps its
--- place until the fight ends.
function KillPlates:Move(plate, entry)
    if entry.placed and InCombat() then
        entry.waiting = true
        KillPlates.waiting = true
        return false
    end
    return self:Place(plate, entry)
end

function KillPlates:Show(plate, text)
    local entry = Label(plate)
    if entry.shown ~= text then
        entry.text:SetText(text)
        entry.shown = text
    end
    -- A plate back again out of a fight is looked at anew; in one, the
    -- count keeps the spot it had.
    if not entry.placed or (not entry.frame:IsShown() and not InCombat()) then
        self:Place(plate, entry)
    end
    entry.frame:Show()
end

--- The quest count over this plate came, went or changed sides: the
--- count moves when it stood past it, or now shares its side.
function KillPlates:QuestMoved(plate)
    local entry = plate and labels[plate]
    if not entry or not entry.placed then return end
    local quest = ns.QuestMobs and ns.QuestMobs.LabelFor and ns.QuestMobs:LabelFor(plate)
    if entry.beside or (quest and quest.side == self:Side()) then
        self:Move(plate, entry)
    end
end

--- The fight ended: every count whose move was refused or put off goes
--- to its spot now.
function KillPlates:FightOver()
    if not self.waiting then return end
    self.waiting = nil
    for plate, entry in pairs(labels) do
        if entry.waiting then self:Place(plate, entry) end
    end
end

--- The count's frame and text over a plate, for the tests.
function KillPlates:LabelOf(plate)
    return labels[plate]
end

--- The nameplate units being read now, in order, for the loot check.
function KillPlates:Units()
    local units = {}
    for unit in pairs(plateOf) do units[#units + 1] = unit end
    table.sort(units)
    return units
end

--- The text showing over a plate, or nil.
function KillPlates:Shown(plate)
    local entry = plate and labels[plate]
    return entry and entry.frame:IsShown() and entry.shown or nil
end

function KillPlates:Hide(plate)
    local entry = plate and labels[plate]
    if not entry then return end
    entry.frame:Hide()
    -- The spot is kept: a hidden frame with no points can't come back in
    -- a fight, and the next Show looks at it again out of one.
    entry.shown = nil
end

--- Read one plate's mob again.
-- @return the text shown, or nil
function KillPlates:Update(unit)
    local plate = PlateFor(unit)
    local old = plateOf[unit]
    if old and old ~= plate then self:Hide(old) end
    plateOf[unit], nameOf[unit] = plate, nil
    if not plate then return nil end
    local name, text
    if self:IsEnabled() then name, text = self:Read(unit) end
    nameOf[unit] = name
    if text then self:Show(plate, text) else self:Hide(plate) end
    return text
end

function KillPlates:Removed(unit)
    local plate = plateOf[unit]
    plateOf[unit], nameOf[unit] = nil, nil
    self:Hide(plate)
end

--- Every plate showing, read again.
function KillPlates:UpdateAll()
    for unit in pairs(plateOf) do self:Update(unit) end
end

--- A kill moved this mob's count: only plates of that name are read again.
function KillPlates:Killed(name)
    if not self:IsEnabled() or type(name) ~= "string" then return end
    for unit, shown in pairs(nameOf) do
        if shown == name then
            local before = self:Shown(plateOf[unit])
            local text = self:Update(unit)
            -- With the count put away only the worth is left, and it moves
            -- a little on most kills: nothing pops for that.
            if before and text and text ~= before and text:find("^|c" .. GOLD) then
                self:Cheer(labels[plateOf[unit]])
            end
        end
    end
end

function KillPlates:SetEnabled(on)
    ns.db.killPlates = on and true or false
    self:UpdateAll()
end

--- Every count placed goes to where the settings now put it.
local function MoveAll()
    for plate, entry in pairs(labels) do
        if entry.placed then KillPlates:Move(plate, entry) end
    end
end

--- Moves every count to the side picked.
function KillPlates:SetSide(side)
    if not IS_SIDE[side] then return end
    ns.db.killPlatesSide = side
    MoveAll()
end

--- Moves every count this far right and up from its side's spot; nil leaves
--- that way as it is.
function KillPlates:SetOffset(right, up)
    if right then ns.db.killPlatesX = Moved(right) end
    if up then ns.db.killPlatesY = Moved(up) end
    MoveAll()
end

function KillPlates:SetWorthEnabled(on)
    ns.db.killPlatesWorth = on and true or false
    self:UpdateAll()
end

function KillPlates:SetHideDone(on)
    ns.db.killPlatesHideDone = on and true or false
    self:UpdateAll()
end

local function Safe(fn)
    return function(...)
        local ok = pcall(fn, ...)
        return ok
    end
end

function KillPlates:OnEnable()
    ns.RegisterEvent(self, "NAME_PLATE_UNIT_ADDED", Safe(function(_, _, unit)
        if type(unit) == "string" then KillPlates:Update(unit) end
    end))
    ns.RegisterEvent(self, "NAME_PLATE_UNIT_REMOVED", Safe(function(_, _, unit)
        if type(unit) == "string" then KillPlates:Removed(unit) end
    end))
    -- A spot the game refused in a fight is tried again once it ends.
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", Safe(function()
        KillPlates:FightOver()
    end))
end

ns.DB.hideWatchers.killPlates = function() KillPlates:UpdateAll() end

ns.RegisterCommand("plates", L["your kill count beside mobs' nameplates on or off"], function(rest)
    local argument = ns.Util.Trim(rest or ""):lower()
    local worth, value = argument:match("^(worth)%s*(%a*)$")
    if worth then
        local on
        if value == "on" then on = true
        elseif value == "off" then on = false
        else on = not (ns.db.killPlatesWorth == true) end
        KillPlates:SetWorthEnabled(on)
        ns.Print(on and L["worth on nameplates on."] or L["worth on nameplates off."])
    else
        local on
        if argument == "on" then on = true
        elseif argument == "off" then on = false
        else on = not KillPlates:IsEnabled() end
        KillPlates:SetEnabled(on)
        ns.Print(on and L["kill count on nameplates on."] or L["kill count on nameplates off."])
    end
    if ns.SettingsUI then ns.SettingsUI:Refresh() end
end)

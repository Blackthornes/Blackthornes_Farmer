-- Blackthornes Farmer -- UI/LevelUpMini.lua
-- The Level Up mini panel (the owner said build it, 2026-12-05): a small
-- copy of the Level Up view that stays up while you play, turned on by the
-- "Mini Panel:" switch on the view's top row (`levelUpMini`, off).
--
-- "Level Up" in gold words top left (no title plate, no red X), then on the
-- right the round See-Through button, the minimize gem and a small gold
-- switch that turns the panel off. Under them the lead line, the next
-- three mobs (medal, face, name, Per Kill or 0/20, yards) and two buttons:
-- Show the Way or Forget Arrow, and Skip or Stay Here. The same empty and
-- dungeon lines as the view. Clicks are the view's: left targets, right
-- opens Take Me There and Skip.
--
-- Its spot: SharedWindow.KeepSpot as "farmer.levelupmini" (`windowSpots`),
-- just above the player frame at first; it folds with the fold gem.
-- Transparent (UI/SeeThrough.lua's "levelup", `levelUpMiniSeeThrough`,
-- off): the round button flips between Off and the last level picked
-- (`levelUpMiniLast`, More unless picked).
--
-- Nothing runs while it is hidden. Drawn again only when Logic/LevelUp.lua
-- says its rows moved; a once a second look while shown sets the yards.

local _, ns = ...
local L = ns.L

local LevelUpMini = ns.NewModule("LevelUpMini")
ns.LevelUpMini = LevelUpMini

local Theme = ns.Theme
local Widgets = ns.Widgets

LevelUpMini.WIDTH = 300
LevelUpMini.ROW_H = 26
LevelUpMini.HEAD_H = 26
LevelUpMini.PAD = 6
LevelUpMini.SPOT_KEY = "farmer.levelupmini"
LevelUpMini.HOME = { "BOTTOMLEFT", "TOPLEFT", 20, 6 }   -- above the player frame
LevelUpMini.LOOK = 1
LevelUpMini.BUTTON_FLOOR = 0.4

local ROUND = [[Interface\CharacterFrame\TempPortraitAlphaMask]]

local function LU() return ns.LevelUp end
local function View() return ns.LevelUpView end

LevelUpMini.host = {
    Pick = function() end,
    Go = function() end,
    RowMenu = function(_, data) LU():RowMenu(data) end,
    RowPlace = function(row) return row and row.data and row.data.location or nil end,
}

--------------------------------------------------------------------------------
-- See-through
--------------------------------------------------------------------------------

--- The round button's level: the last one picked, More unless picked.
function LevelUpMini.LastLevel()
    local last = ns.db and tonumber(ns.db.levelUpMiniLast)
    if last and ns.SeeThrough and ns.SeeThrough.LEVELS[last] then return last end
    return 2
end

--- The round button: off, or back to the last level.
function LevelUpMini:FlipSeeThrough()
    local See = ns.SeeThrough
    if not See then return end
    if See:On("levelup") then
        ns.db.levelUpMiniLast = See:Level("levelup")
        See:Set("levelup", 0)
    else
        See:Set("levelup", LevelUpMini.LastLevel())
    end
    self:PaintRound()
end

function LevelUpMini:PaintRound()
    local round = self.round
    if not round then return end
    local on = ns.SeeThrough and ns.SeeThrough:On("levelup")
    round.half:SetVertexColor(Theme.Unpack(on and "accentHi" or "accent"))
    round.half:SetAlpha(on and 1 or 0.75)
end

local function MakeRound(parent)
    local round = CreateFrame("Button", nil, parent)
    round:SetSize(16, 16)
    round.back = round:CreateTexture(nil, "ARTWORK")
    round.back:SetAllPoints()
    round.back:SetTexture(ROUND)
    round.back:SetVertexColor(Theme.Unpack("border"))
    round.face = round:CreateTexture(nil, "ARTWORK", nil, 1)
    round.face:SetPoint("CENTER")
    round.face:SetSize(13, 13)
    round.face:SetTexture(ROUND)
    round.face:SetVertexColor(Theme.Unpack("glass"))
    round.half = round:CreateTexture(nil, "ARTWORK", nil, 2)
    round.half:SetPoint("LEFT", round.face, "LEFT", 0, 0)
    round.half:SetSize(6.5, 13)
    round.half:SetTexture(ROUND)
    round.half:SetTexCoord(0, 0.5, 0, 1)
    round:SetScript("OnClick", function() LevelUpMini:FlipSeeThrough() end)
    round:SetScript("OnEnter", function(self)
        self.back:SetVertexColor(Theme.Unpack("accent"))
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["See-Through:"], Theme.Unpack("heading"))
        GameTooltip:Show()
    end)
    round:SetScript("OnLeave", function(self)
        self.back:SetVertexColor(Theme.Unpack("border"))
        if GameTooltip then GameTooltip:Hide() end
    end)
    return round
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Glass(id, texture, floor)
    if ns.SeeThrough then ns.SeeThrough:AddGlass(id, texture, floor) end
    return texture
end

function LevelUpMini:MakeRow(index)
    local row = CreateFrame("Button", nil, self.frame)
    row.index = index
    row:SetHeight(self.ROW_H)
    pcall(row.RegisterForClicks, row, "LeftButtonUp", "RightButtonUp")
    row.stripe = Glass("levelup", row:CreateTexture(nil, "BACKGROUND"))
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(Theme.Unpack(index % 2 == 1 and "glass" or "glassAlt"))
    row.line = Glass("levelup", row:CreateTexture(nil, "BORDER"))
    row.line:SetPoint("BOTTOMLEFT")
    row.line:SetPoint("BOTTOMRIGHT")
    row.line:SetHeight(1)
    row.line:SetColorTexture(Theme.Unpack("border", 0.6))
    row.edge = row:CreateTexture(nil, "ARTWORK")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    row.edge:SetColorTexture(Theme.Unpack("accent"))
    row.edge:Hide()

    row.medal = View().MakeMedal(row)
    row.medal:SetPoint("CENTER", row, "LEFT", 14, 0)
    row.faceHolder = CreateFrame("Frame", nil, row)
    row.faceHolder:SetSize(1, 1)
    row.faceHolder:SetPoint("LEFT", row, "LEFT", 26, 0)
    if ns.MobFaces then
        local face = ns.MobFaces:Make(row.faceHolder)
        face:SetScale(0.7)
        face:SetPoint("LEFT", row.faceHolder, "LEFT", 0, 0)
    end
    row.yards = Theme.CreateLabel(row, "small", "muted", "RIGHT")
    row.yards:SetPoint("RIGHT", -8, 0)
    row.yards:SetWidth(52)
    row.value = Theme.CreateLabel(row, "small", "text", "RIGHT")
    row.value:SetPoint("RIGHT", row.yards, "LEFT", -6, 0)
    row.value:SetWidth(70)
    row.name = Theme.CreateLabel(row, "small", "text")
    row.name:SetPoint("LEFT", row, "LEFT", 54, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
    row.name:SetWordWrap(true)

    row:SetScript("OnClick", function(self, button)
        if not self.data then return end
        if button == "RightButton" then
            LU():RowMenu(self.data)
        elseif self.data.away then
            -- A zone on the Go To list: Take Me There.
            LU():TakeMeThere(self.data)
        end
    end)
    row:SetScript("OnEnter", function(self)
        self.hover = true
        LevelUpMini.Stripe(self)
        if ns.ZoneBoardTarget and self.data and not self.data.away then ns.ZoneBoardTarget:Arm(self) end
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = nil
        LevelUpMini.Stripe(self)
    end)
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Watch(row, self.host, true) end
    row:Hide()
    self.rows[index] = row
    return row
end

--- Dark glass by place, glassHover and a gold edge under the mouse.
function LevelUpMini.Stripe(row)
    local key = row.hover and "glassHover" or (row.index % 2 == 1 and "glass" or "glassAlt")
    row.stripe:SetColorTexture(Theme.Unpack(key))
    row.edge:SetShown(row.hover and true or false)
end
LevelUpMini.host.Stripe = LevelUpMini.Stripe

function LevelUpMini:Build()
    if self.frame then return self.frame end
    local name = "BlackthornesFarmerLevelUpMini"
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetSize(self.WIDTH, 160)
    local home, anchor = self.HOME, rawget(_G, "PlayerFrame")
    if anchor then
        frame:SetPoint(home[1], anchor, home[2], home[3], home[4])
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -120)
    end
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:Hide()
    self.frame = frame
    self.host.frame = frame
    self.rows = {}

    Glass("levelup", Theme.Fill(frame, "window"))
    if ns.Titanforged then
        self.trim = ns.Titanforged:Dress(frame, { title = L["Grind to 60"] })
        local left, right, top, bottom = ns.Titanforged.Reach(self.trim)
        if frame.SetClampRectInsets then pcall(frame.SetClampRectInsets, frame, -left, right, top, -bottom) end
    else
        Theme.Border(frame, "borderLit")
    end
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    -- The head: the switch that puts it away, the fold gem, See-Through.
    local switch = Widgets.CreateSwitch(frame, nil, function(on)
        if not on then LU():SetMini(false) end
    end, true)
    switch:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -4)
    switch:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Mini Panel:"], Theme.Unpack("heading"))
        GameTooltip:Show()
    end)
    switch:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    self.switch = switch
    local gem
    if ns.FoldWindow and ns.FoldWindow.Add then
        gem = ns.FoldWindow:Add(frame, { key = "LevelUpMini", onToggle = function() LevelUpMini:Draw() end,
            line = function()
                local view = LU().kept
                return view and view.lead and view.lead.name or L["Grind to 60"]
            end })
        if gem then
            gem:ClearAllPoints()
            gem:SetPoint("RIGHT", switch, "LEFT", -6, 0)
        end
    end
    self.round = MakeRound(frame)
    self.round:SetPoint("RIGHT", gem or switch, "LEFT", -6, 0)
    self:PaintRound()

    local pad = self.PAD
    self.lead = View().MakeLead(frame, true, self.host)
    self.lead:SetPoint("TOPLEFT", pad, -self.HEAD_H)
    self.lead:SetPoint("TOPRIGHT", -pad, -self.HEAD_H)
    Glass("levelup", self.lead.stripe, 0.3)
    for index = 1, LU().MINI_ROWS do self:MakeRow(index) end

    self.empty = Theme.CreateLabel(frame, "normal", "text", "CENTER")
    self.empty:SetPoint("TOPLEFT", pad + 8, -(self.HEAD_H + 18))
    self.empty:SetPoint("TOPRIGHT", -(pad + 8), -(self.HEAD_H + 18))
    self.empty:SetWordWrap(true)

    local first = math.max(Theme.TextWidth("small", L["Forget Arrow"]), Theme.TextWidth("small", L["Show the Way"]),
        Theme.TextWidth("small", L["Take Me There"])) + 26
    local second = math.max(Theme.TextWidth("small", L["Skip"]), Theme.TextWidth("small", L["Stay Here"])) + 26
    self.first = Widgets.CreateButton(frame, L["Show the Way"], function() View().FirstButton(self.lead) end,
        { width = math.ceil(first), height = 22 })
    self.second = Widgets.CreateButton(frame, L["Skip"], function() View().SecondButton(self.lead) end,
        { width = math.ceil(second), height = 22 })
    for _, button in ipairs({ self.first, self.second }) do
        if button.background then Glass("levelup", button.background, self.BUTTON_FLOOR) end
    end

    local since = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        since = since + (elapsed or 0)
        if since < LevelUpMini.LOOK then return end
        since = 0
        LevelUpMini:Look()
    end)
    frame:SetScript("OnHide", function()
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Disarm() end
    end)

    if ns.SeeThrough then ns.SeeThrough:Attach("levelup", frame) end
    if ns.SharedWindow and ns.SharedWindow.KeepSpot then ns.SharedWindow.KeepSpot(frame, self.SPOT_KEY) end
    return frame
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

--- The rows under the lead line: the next MINI_ROWS in order.
function LevelUpMini.Next(view)
    local out = {}
    for _, row in ipairs(view and (view.zones or view.rows) or {}) do
        if row ~= view.lead and #out < LU().MINI_ROWS then out[#out + 1] = row end
    end
    return out
end

function LevelUpMini:Draw()
    local frame = self.frame
    if not (frame and frame:IsShown()) then return nil end
    local view = LU():View()
    local pad = self.PAD
    local text = View().EmptyText(view)
    local ready = (view.state == "ready" or view.state == "away") and view.lead ~= nil
    View().FillLead(self.lead, ready and view or nil)
    self.empty:SetShown(text ~= nil)
    self.empty:SetText(text or "")

    local y = self.HEAD_H
    if ready then y = y + self.lead:GetHeight() end
    local rows = ready and LevelUpMini.Next(view) or {}
    for index, row in ipairs(self.rows) do
        local data = rows[index]
        row.data = data
        if data then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
            row:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -pad, -y)
            row.medal:SetRank(data.rank)
            View().Face(row.faceHolder, data.name)
            row.name:SetText(data.away and (ns.Spots.Show(data.zone) or data.zone) or data.name)
            row.yards:SetWidth(data.away and 64 or 52)
            if data.away then
                row.value:SetText(View().LevelText(data))
                row.value:SetTextColor(Theme.Unpack("muted"))
            elseif data.measured then
                row.value:SetText(View().PerKillText(data))
                row.value:SetTextColor(Theme.Unpack("text"))
            else
                row.value:SetText(View().KillsText(data))
                row.value:SetTextColor(Theme.Unpack("muted"))
            end
            row.yards:SetText(View().YardsText(data))
            LevelUpMini.Stripe(row)
            row:Show()
            y = y + self.ROW_H
        else
            row:Hide()
        end
    end

    if ready then
        local first, second = View().ButtonWords(view.mode)
        self.first:SetText(first)
        self.second:SetText(second)
        self.first:ClearAllPoints()
        self.first:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + 6, -(y + 6))
        self.second:ClearAllPoints()
        self.second:SetPoint("LEFT", self.first, "RIGHT", 8, 0)
        self.first:Show()
        self.second:Show()
        y = y + 6 + 22 + 8
    else
        self.first:Hide()
        self.second:Hide()
        y = y + 50
    end
    frame:SetHeight(y)
    if ns.SeeThrough then ns.SeeThrough:Grew("levelup", frame) end
    self:PaintRound()
    -- The row under the mouse may show another mob now, or be gone.
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
    return view
end

--- Show or hide it as the settings say.
function LevelUpMini:Refresh()
    if not LU().MiniOn() then
        if self.frame and self.frame:IsShown() then self.frame:Hide() end
        return
    end
    self:Build()
    if not self.frame:IsShown() then self.frame:Show() end
    if self.switch then self.switch:SetChecked(true) end
    self:Draw()
end

function LevelUpMini:Look()
    if not (self.frame and self.frame:IsShown()) then return end
    -- The lead line moved: Tick drew this panel and the Grind tab's view.
    if LU():Tick() then return end
    local view = LU().kept
    if view and view.lead and self.lead:IsShown() then
        self.lead.yards:SetText(View().YardsText(view.lead))
    end
    local holders = { self.lead.holder }
    for _, row in ipairs(self.rows) do
        if row:IsShown() and row.data then
            row.yards:SetText(View().YardsText(row.data))
            holders[#holders + 1] = row.faceHolder
        end
    end
    if ns.MobFaces and ns.MobFaces.IsOn() then ns.MobFaces:Tick(holders, self.frame) end
end

--- Back to its first spot.
function LevelUpMini:ResetPlace()
    if ns.db and type(ns.db.windowSpots) == "table" then ns.db.windowSpots[self.SPOT_KEY] = nil end
    if not self.frame then return end
    self.frame:ClearAllPoints()
    local home, anchor = self.HOME, rawget(_G, "PlayerFrame")
    if anchor then
        self.frame:SetPoint(home[1], anchor, home[2], home[3], home[4])
    else
        self.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -120)
    end
end

function LevelUpMini:OnEnable()
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function() LevelUpMini:Refresh() end)
end

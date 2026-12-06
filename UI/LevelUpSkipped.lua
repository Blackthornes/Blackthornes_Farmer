-- Blackthornes Farmer -- UI/LevelUpSkipped.lua
-- The Skipped window for Grind to 60 (the owner said build it as mocked
-- up, 2026-12-06): every mob this character skipped, in any zone, and
-- every zone skipped on the Go To list, each with its own Bring Back
-- button. It replaces the long "Skipped:" list that used to sit inside the
-- right-click menu.
--
-- Ways in: "Show Skipped" in a row's right-click menu, a right-click on the
-- mini panel's top bar (works when every row is skipped), and
-- /farm skipped.
--
-- The Grind to 60 panel's look: its plain edge and see-through glass
-- ("levelup"), gold words top left, the close gem only. "Mobs:" and
-- "Zones:" lines in game yellow, the rows in dark glass. Up to ROWS rows
-- show; more scroll. It remembers where it was dragged
-- (SharedWindow.KeepSpot, "farmer.levelupskipped").
--
-- Nothing runs while it is hidden. Logic/LevelUp.lua's Redraw (a skip or a
-- Bring Back) draws it again while it is open.

local _, ns = ...
local L = ns.L

local LevelUpSkipped = ns.NewModule("LevelUpSkipped")
ns.LevelUpSkipped = LevelUpSkipped

local Theme = ns.Theme
local Widgets = ns.Widgets

LevelUpSkipped.WIDTH = 300
LevelUpSkipped.ROW_H = 28
LevelUpSkipped.HEAD_H = 26
LevelUpSkipped.PAD = 6
LevelUpSkipped.ROWS = 8
LevelUpSkipped.SPOT_KEY = "farmer.levelupskipped"
LevelUpSkipped.FRAME_NAME = "BlackthornesFarmerSkippedFrame"

local function LU() return ns.LevelUp end

local function Glass(texture, floor)
    if ns.SeeThrough and ns.SeeThrough.AddGlass then ns.SeeThrough:AddGlass("levelup", texture, floor) end
    return texture
end

--- The rows to draw: a "Mobs:" line, the mobs, a "Zones:" line, the zones.
--- Each skip row keeps the entry LevelUp:SkippedAll gave.
function LevelUpSkipped.Rows()
    local out, mobs, zones = {}, {}, {}
    for _, entry in ipairs(LU():SkippedAll()) do
        if entry.isZone then zones[#zones + 1] = entry else mobs[#mobs + 1] = entry end
    end
    if #mobs > 0 then
        out[#out + 1] = { type = "spacer", head = L["Mobs:"] }
        for _, entry in ipairs(mobs) do out[#out + 1] = { entry = entry } end
    end
    if #zones > 0 then
        out[#out + 1] = { type = "spacer", head = L["Zones:"] }
        for _, entry in ipairs(zones) do out[#out + 1] = { entry = entry } end
    end
    return out
end

--- A zone's name as this client shows it.
local function ZoneShown(zone)
    return ns.Spots and ns.Spots.Show and ns.Spots.Show(zone) or zone
end

function LevelUpSkipped.ButtonWidth()
    return math.ceil(Theme.TextWidth("small", L["Bring Back"]) + 20)
end

function LevelUpSkipped:CreateRow(row)
    row.head = Theme.CreateLabel(row, "small", "heading", "LEFT")
    row.head:SetPoint("LEFT", 10, 0)
    row.back = Widgets.CreateButton(row, L["Bring Back"], function()
        local entry = row.data and row.data.entry
        if entry then LU():BringBack(entry.name, entry.zone, entry.isZone) end
    end, { width = self.ButtonWidth(), height = 20 })
    row.back:SetPoint("RIGHT", -4, 0)
    if row.back.background then Glass(row.back.background, 0.4) end
    row.zone = Theme.CreateLabel(row, "small", "muted", "RIGHT")
    row.zone:SetPoint("RIGHT", row.back, "LEFT", -8, 0)
    row.name = Theme.CreateLabel(row, "small", "text", "LEFT")
    row.name:SetPoint("LEFT", 10, 0)
    row.name:SetPoint("RIGHT", row.zone, "LEFT", -8, 0)
    row.name:SetWordWrap(true)
    if row.stripe then Glass(row.stripe, 0.3) end
end

function LevelUpSkipped:FillRow(row, data)
    local head = data.head
    row.head:SetShown(head ~= nil)
    row.name:SetShown(head == nil)
    row.zone:SetShown(head == nil)
    row.back:SetShown(head == nil)
    if head then
        row.head:SetText(head)
        return
    end
    local entry = data.entry
    if entry.isZone then
        row.name:SetText(ZoneShown(entry.name))
        row.zone:SetText("")
    else
        row.name:SetText(entry.name)
        row.zone:SetText(ZoneShown(entry.zone) or "")
    end
end

function LevelUpSkipped:Build()
    if self.frame then return self.frame end

    local frame = CreateFrame("Frame", self.FRAME_NAME, UIParent)
    frame:SetSize(self.WIDTH, self.HEAD_H + 60)
    frame:SetFrameStrata("HIGH")
    if frame.SetToplevel then frame:SetToplevel(true) end
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    -- First spot: beside the mini panel when it shows, else the middle.
    local mini = ns.LevelUpMini and ns.LevelUpMini.frame
    local ok, shown = pcall(function() return mini and mini:IsShown() end)
    if ok and shown then
        frame:SetPoint("TOPLEFT", mini, "TOPRIGHT", 8, 0)
    else
        frame:SetPoint("CENTER", 0, 60)
    end
    frame:Hide()
    self.frame = frame

    -- The Grind to 60 panel's plain edge and glass, not the gold rim.
    Glass(Theme.Fill(frame, "window", 0.88))
    Theme.Border(frame, "border")
    if Theme.Halo then Theme.Halo(frame, 8, 0.08) end
    local header = Theme.CreatePanel(frame, "header", false)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(self.HEAD_H - 2)
    header:SetFrameLevel(frame:GetFrameLevel() or 1)
    if Theme.HouseHeader then Theme.HouseHeader(header) end
    if header.background then Glass(header.background) end
    self.title = Theme.CreateLabel(header, "normal", "accent")
    self.title:SetPoint("LEFT", header, "LEFT", 10, 0)
    self.title:SetText(L["Skipped"])
    local close = Widgets.HeaderCloseGem(frame, function() LevelUpSkipped:Hide() end, 16)
    close:SetPoint("RIGHT", header, "RIGHT", -6, 0)
    self.close = close

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, self.FRAME_NAME) end

    local pad = self.PAD
    local list = Widgets.CreateRowList(frame, {
        rowHeight = self.ROW_H,
        createRow = function(row) LevelUpSkipped:CreateRow(row) end,
        updateRow = function(row, data) LevelUpSkipped:FillRow(row, data) end,
    })
    list:SetPoint("TOPLEFT", pad, -self.HEAD_H)
    list:SetPoint("BOTTOMRIGHT", -pad, pad)
    self.list = list

    self.empty = Theme.CreateLabel(frame, "small", "muted", "LEFT")
    self.empty:SetPoint("TOPLEFT", 16, -(self.HEAD_H + 14))
    self.empty:SetPoint("TOPRIGHT", -16, -(self.HEAD_H + 14))
    self.empty:SetWordWrap(true)
    self.empty:SetText(L["Nothing skipped."])
    self.empty:Hide()

    if ns.SharedWindow and ns.SharedWindow.KeepSpot then ns.SharedWindow.KeepSpot(frame, self.SPOT_KEY) end
    return frame
end

--- Draw the rows; the window's height follows them, up to ROWS rows.
function LevelUpSkipped:Draw()
    local rows = self.Rows()
    self.rows = rows
    local shown = math.max(1, math.min(#rows, self.ROWS))
    local body = #rows == 0 and 40 or shown * self.ROW_H
    self.frame:SetHeight(self.HEAD_H + body + self.PAD)
    self.list:SetShown(#rows > 0)
    self.list:SetData(rows)
    self.empty:SetShown(#rows == 0)
end

--- Logic/LevelUp.lua's Redraw: draw again only while open.
function LevelUpSkipped:Refresh()
    if not (self.frame and self.frame:IsShown()) then return end
    self:Draw()
end

function LevelUpSkipped:Show()
    self:Build()
    local opening = not self.frame:IsShown()
    self.frame:Show()
    self:Draw()
    if opening and ns.Motion and ns.Motion.Open then ns.Motion:Open(self.frame) end
end

function LevelUpSkipped:Hide()
    if self.frame then self.frame:Hide() end
end

function LevelUpSkipped:Toggle()
    if self.frame and self.frame:IsShown() then self:Hide() else self:Show() end
end

ns.RegisterCommand("skipped", L["Show Skipped"], function()
    LevelUpSkipped:Toggle()
end)

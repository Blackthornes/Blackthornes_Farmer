-- Blackthornes Farmer -- UI/LevelUpMini.lua
-- The Level Up mini panel (the owner said build it, 2026-12-05): a small
-- copy of the Level Up view that stays up while you play, turned on by the
-- "Mini Panel:" switch on the view's top row (`levelUpMini`, off).
--
-- "Grind to 60" in gold words top left on Kills & Loot's plain header (no
-- title plate, no red X), then on the
-- right the round See-Through button, the minimize gem and a small gold
-- switch that turns the panel off. Under them the lead line, the next
-- three mobs (medal, face, name, Per Kill or 0/20, yards) and two buttons:
-- Show the Way or Forget Arrow, and Skip or Stay Here. The same empty and
-- dungeon lines as the view. Clicks are the view's: left targets, right
-- opens Take Me There, Skip and Show Skipped. A right-click on the top bar
-- opens Show Skipped alone (UI/LevelUpSkipped.lua).
--
-- Its spot: SharedWindow.KeepSpot as "farmer.levelupmini" (`windowSpots`),
-- just above the player frame at first; it folds with the fold gem.
-- Transparent (UI/SeeThrough.lua's "levelup", `levelUpMiniSeeThrough`,
-- off): the round button flips between Off and the last level picked
-- (`levelUpMiniLast`, More unless picked).
--
-- Its size (the owner asked, 2026-12-06): the corner grip drags its width
-- (`levelUpMiniWidth`; the height follows the rows, which wrap), and the
-- gold grip beside the bottom right corner grows or shrinks the whole
-- panel, as Kills & Loot's does (`levelUpMiniScale`, percent; right-click
-- for Normal). Both go back with the window spots.
--
-- Only the lead line shows at first, its face and name a step bigger (the
-- owner, 2026-12-08); "Show More" at the foot opens the next mobs and "Show
-- Less" closes them. Kept as `levelUpMiniOpen` (nil shows the lead only,
-- true open; never rename).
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
LevelUpMini.TRACK_ALPHA = 0.55  -- the dark track under the bar while borderless
LevelUpMini.STRIP_H = 16        -- the Show More / Show Less strip
LevelUpMini.LEAD_MIN = 60       -- the lead line's least height, for its big face
LevelUpMini.MIN_WIDTH = 230
LevelUpMini.MAX_WIDTH = 600
LevelUpMini.SCALE_MIN, LevelUpMini.SCALE_MAX = 50, 150
LevelUpMini.GRIP = 20
LevelUpMini.EYE = 20
LevelUpMini.LOCK = 18
-- The switch, fold gem, round button and lock gem, with gaps.
LevelUpMini.HEAD_RIGHT = 8 + 40 + 6 + 18 + 6 + 16 + 6 + LevelUpMini.LOCK + 8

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

--------------------------------------------------------------------------------
-- The heat map eye, as on the Zone Board's rows
--------------------------------------------------------------------------------

local function Board() return ns.ZoneBoardUI end

--- The eye's hover words: the Zone Board's.
local function EyeTip(eye, data)
    if not (GameTooltip and data and ns.Heat) then return end
    GameTooltip:SetOwner(eye, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Heat:IsPicked(data.name) and L["Hide from Map"] or L["Show on Map"])
    if not ns.Heat:HasSpots(data.name) then
        GameTooltip:AddLine(L["Kill a few first and it will show here."], 1, 1, 1, true)
    end
    GameTooltip:Show()
end

--- The Zone Board's eye on `owner` (a row or the lead line): a click turns
--- that mob's kill heat on or off (Heat:TogglePicked).
function LevelUpMini.MakeEye(owner)
    local board = Board()
    if not (board and board.Eye) then return nil end
    local eye = board.Eye(owner)
    eye:SetScript("OnClick", function(self)
        local data = owner.data
        if not (data and ns.Heat) then return end
        ns.Heat:TogglePicked(data.name)
        EyeTip(self, data)
    end)
    eye:SetScript("OnEnter", function(self)
        if owner.stripe and owner.index then
            owner.hover = true
            LevelUpMini.Stripe(owner)
        end
        EyeTip(self, owner.data)
    end)
    eye:SetScript("OnLeave", function()
        if owner.stripe and owner.index then
            owner.hover = nil
            LevelUpMini.Stripe(owner)
        end
        if GameTooltip then GameTooltip:Hide() end
    end)
    return eye
end

--- Is the eye shown at all? Only while Kill Heat draws on a map.
function LevelUpMini.EyesOn()
    local board = Board()
    return board ~= nil and board.EyesOn ~= nil and board.EyesOn() or false
end

--- Set an eye: hidden on a zone, off (grey), on (gold and lit), dim with no
--- spot. Returns whether it shows.
function LevelUpMini.FillEye(eye, data)
    if not eye then return false end
    local shown = LevelUpMini.EyesOn() and data ~= nil and not data.away and data.name ~= nil
    eye:SetShown(shown)
    if not shown then return false end
    local on = ns.Heat:IsPicked(data.name)
    eye.on = on
    eye.art:SetVertexColor(Theme.Unpack(on and "accentHi" or "muted"))
    eye.glow:SetShown(on)
    eye:SetAlpha((on or ns.Heat:HasSpots(data.name)) and 1 or 0.4)
    return true
end

--- A row's eye, and its yards moved left of it while it shows.
function LevelUpMini:FillRowEye(row)
    local shown = LevelUpMini.FillEye(row.eye, row.data)
    row.yards:ClearAllPoints()
    row.yards:SetPoint("RIGHT", shown and -(self.EYE + 8) or -8, 0)
end

--- The lead line's eye sits under the bar, left of the yards.
function LevelUpMini:FillLeadEye()
    local lead = self.lead
    if not (lead and rawget(lead, "eye")) then return end
    LevelUpMini.FillEye(lead.eye, lead:IsShown() and lead.data or nil)
end

--- Kill Heat changed: only the eyes are set again.
function LevelUpMini:Eyes()
    if not (self.frame and self.frame:IsShown()) then return end
    for _, row in ipairs(self.rows) do
        if row:IsShown() then self:FillRowEye(row) end
    end
    self:FillLeadEye()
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
    row.eye = LevelUpMini.MakeEye(row)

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

--- Dark glass by place, glassHover and a gold edge under the mouse. The
--- lead line has no place in the list (no `index`): it keeps its picked
--- glass and gold edge, with or without the mouse on it.
--- Borderless (UI/PanelStyle.lua): no glass and no gold edge on the lead
--- line, and only the row under the mouse has glass.
function LevelUpMini.Stripe(row)
    local bare = LevelUpMini.Bare()
    if type(row.index) ~= "number" then
        row.stripe:SetColorTexture(Theme.Unpack("glassActive"))
        row.edge:SetShown(not bare)
        return
    end
    if bare then
        row.stripe:SetColorTexture(Theme.Unpack("glassHover"))
        -- Asked as == true: a test frame answers any field it was never given.
        local hover = rawget(row, "hover") == true
        row.stripe:SetAlpha(hover and 1 or 0)
        row.edge:SetShown(hover)
        return
    end
    local key = row.hover and "glassHover" or (row.index % 2 == 1 and "glass" or "glassAlt")
    row.stripe:SetColorTexture(Theme.Unpack(key))
    row.edge:SetShown(row.hover and true or false)
end
LevelUpMini.host.Stripe = LevelUpMini.Stripe

--- True while the mini panel is borderless (Panel Style, nil or Borderless;
--- the owner, 2026-12-08).
function LevelUpMini.Bare()
    return ns.PanelStyle ~= nil and ns.PanelStyle:IsBare("levelup")
end

--------------------------------------------------------------------------------
-- Size
--------------------------------------------------------------------------------

--- The saved width, kept within bounds, or the first width.
function LevelUpMini.Width()
    local width = ns.db and tonumber(ns.db.levelUpMiniWidth)
    if not width or width ~= width then return LevelUpMini.WIDTH end
    return math.floor(math.max(LevelUpMini.MIN_WIDTH, math.min(LevelUpMini.MAX_WIDTH, width)) + 0.5)
end

--- A size in percent, kept within bounds and whole.
function LevelUpMini.ClampPercent(value)
    value = tonumber(value)
    if not value or value ~= value then return 100 end
    return math.floor(math.max(LevelUpMini.SCALE_MIN, math.min(LevelUpMini.SCALE_MAX, value)) + 0.5)
end

--- The saved size in percent.
function LevelUpMini.Percent()
    return LevelUpMini.ClampPercent(ns.db and ns.db.levelUpMiniScale or 100)
end

local function ScaleOf(frame)
    local ok, scale = pcall(function() return frame:GetScale() end)
    if ok and type(scale) == "number" and scale > 0 then return scale end
    return 1
end

--- Draw at `percent`, the top left corner staying where it is on screen,
--- and save it.
function LevelUpMini:SetPercent(percent)
    percent = LevelUpMini.ClampPercent(percent)
    if ns.db then ns.db.levelUpMiniScale = percent ~= 100 and percent or nil end
    local frame = self.frame
    if not frame then return percent end
    local old = ScaleOf(frame)
    local ok, left, top = pcall(function() return frame:GetLeft(), frame:GetTop() end)
    frame:SetScale(percent / 100)
    if ok and type(left) == "number" and type(top) == "number" then
        local scale = percent / 100
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / scale, top * old / scale)
        -- SharedWindow.KeepSpot saves the spot when a move or size stops.
        pcall(frame.StopMovingOrSizing, frame)
    end
    return percent
end

--- The corner grip: drag it and the panel gets wider or narrower; the rows
--- wrap to fit, and the height follows them.
function LevelUpMini:BuildWidthGrip(frame)
    frame:SetResizable(true)
    if not pcall(frame.SetResizeBounds, frame, self.MIN_WIDTH, 40, self.MAX_WIDTH, 2000) then
        pcall(frame.SetMinResize, frame, self.MIN_WIDTH, 40)
        pcall(frame.SetMaxResize, frame, self.MAX_WIDTH, 2000)
    end
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel((frame:GetFrameLevel() or 0) + 5)
    grip:EnableMouse(true)
    pcall(grip.SetNormalTexture, grip, [[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
    pcall(grip.SetHighlightTexture, grip, [[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Highlight]])
    pcall(grip.SetPushedTexture, grip, [[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Down]])

    grip:SetScript("OnMouseDown", function(_, button)
        if button and button ~= "LeftButton" then return end
        grip.held = true
        LevelUpMini.sizing = true
        -- Only the right edge moves; the rows set the height.
        frame:StartSizing("RIGHT")
    end)
    local function StopSizing()
        if not rawget(grip, "held") then return end
        grip.held = nil
        frame:StopMovingOrSizing()
        LevelUpMini.sizing = false
        local width = math.floor((tonumber(frame:GetWidth()) or LevelUpMini.WIDTH) + 0.5)
        if ns.db then ns.db.levelUpMiniWidth = width end
        frame:SetWidth(LevelUpMini.Width())
        LevelUpMini:Draw()
    end
    grip:SetScript("OnMouseUp", StopSizing)
    grip:SetScript("OnHide", StopSizing)

    -- Wrap the rows again while dragging, so you see what fits as you go.
    local lastWidth
    frame:SetScript("OnSizeChanged", function(_, width)
        width = tonumber(width) or tonumber(frame:GetWidth())
        if width == lastWidth then return end
        lastWidth = width
        if LevelUpMini.sizing then LevelUpMini:Draw() end
    end)
    self.grip = grip
    return grip
end

--- The gold grip beside the bottom right corner, as on Kills & Loot: drag
--- it and the whole panel grows or shrinks from its top left corner;
--- right-click it for Normal.
function LevelUpMini:BuildSizeGrip(frame)
    local grip = Theme.CreatePanel(frame, "panel", "borderLit")
    grip:SetSize(self.GRIP, self.GRIP)
    grip:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 3, 0)
    grip:SetFrameLevel((frame:GetFrameLevel() or 0) + 20)
    grip:EnableMouse(true)
    if Theme.TopSheen then Theme.TopSheen(grip) end
    self.sizeGrip = grip

    -- Six gold dots in a stair down to the bottom right corner.
    local dots = {}
    for row = 0, 2 do
        for column = 2 - row, 2 do
            local dot = grip:CreateTexture(nil, "ARTWORK")
            dot:SetSize(3, 3)
            dot:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -3 - (2 - column) * 5, 3 + (2 - row) * 5)
            dot:SetColorTexture(Theme.Unpack("accent"))
            dots[#dots + 1] = dot
        end
    end
    local function Light(on)
        Theme.SetBorderColor(grip, on and "accent" or "borderLit")
        for _, dot in ipairs(dots) do dot:SetColorTexture(Theme.Unpack(on and "accentHi" or "accent")) end
    end

    local function Track(self)
        local cx, cy = GetCursorPosition()
        local uiScale = UIParent:GetEffectiveScale()
        if not (cx and cy and type(uiScale) == "number" and uiScale > 0) then return end
        cx, cy = cx / uiScale, cy / uiScale
        local width = cx - self.grabX - self.anchorLeft
        local height = self.anchorTop - (cy + self.grabY)
        local percent = LevelUpMini.ClampPercent((width / self.wide + height / self.tall) / 2 * 100)
        local scale = percent / 100
        if math.abs(scale - ScaleOf(frame)) < 0.005 then return end
        frame:SetScale(scale)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", self.anchorLeft / scale, self.anchorTop / scale)
        if GameTooltip and GameTooltip:IsOwned(self) then
            GameTooltip:SetText(("%d%%"):format(percent), Theme.Unpack("accentHi"))
            GameTooltip:Show()
        end
    end

    local function StopSizing(self)
        if not self.sizing then return end
        self.sizing = false
        self:SetScript("OnUpdate", nil)
        local percent = LevelUpMini.ClampPercent(ScaleOf(frame) * 100)
        if ns.db then ns.db.levelUpMiniScale = percent ~= 100 and percent or nil end
        pcall(frame.StopMovingOrSizing, frame)
    end

    grip:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then
            LevelUpMini:SetPercent(100)
            return
        end
        if button and button ~= "LeftButton" then return end
        local scale = ScaleOf(frame)
        local ok, left, top, wide, tall = pcall(function()
            return frame:GetLeft(), frame:GetTop(), frame:GetWidth(), frame:GetHeight()
        end)
        local cx, cy = GetCursorPosition()
        local uiScale = UIParent:GetEffectiveScale()
        if not (ok and type(left) == "number" and type(top) == "number"
            and type(wide) == "number" and wide > 0 and type(tall) == "number" and tall > 0
            and cx and cy and type(uiScale) == "number" and uiScale > 0) then
            return
        end
        self.wide, self.tall = wide, tall
        self.anchorLeft, self.anchorTop = left * scale, top * scale
        self.grabX = cx / uiScale - (self.anchorLeft + wide * scale)
        self.grabY = (self.anchorTop - tall * scale) - cy / uiScale
        -- Pinned by its top left corner, so it grows from there.
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        self.sizing = true
        self:SetScript("OnUpdate", Track)
    end)
    grip:SetScript("OnMouseUp", StopSizing)
    grip:SetScript("OnHide", StopSizing)
    grip:SetScript("OnEnter", function(self)
        Light(true)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local percent = math.floor(ScaleOf(frame) * 100 + 0.5)
        local words = ns.TrackerUI and ns.TrackerUI.ScaleText and ns.TrackerUI.ScaleText(percent)
        GameTooltip:SetText(words or ("%d%%"):format(percent), Theme.Unpack("accentHi"))
        GameTooltip:AddLine(L["Drag to make the panel bigger or smaller."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Right-click to go back to the normal size."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function()
        Light(false)
        if GameTooltip then GameTooltip:Hide() end
    end)
    return grip
end

function LevelUpMini:Build()
    if self.frame then return self.frame end
    local name = "BlackthornesFarmerLevelUpMini"
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetWidth(self.Width())
    frame:SetHeight(160)
    frame:SetScale(self.Percent() / 100)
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

    -- The plain edge and soft glow of Kills & Loot, not the gold rim (the
    -- owner, 2026-12-06), with its header and gold words top left.
    Glass("levelup", Theme.Fill(frame, "window", 0.88))
    Theme.Border(frame, "border")
    if Theme.Halo then Theme.Halo(frame, 8, 0.08) end
    local header = Theme.CreatePanel(frame, "header", false)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(self.HEAD_H - 2)
    header:SetFrameLevel(frame:GetFrameLevel() or 1)
    if Theme.HouseHeader then Theme.HouseHeader(header) end
    Glass("levelup", header.background)
    self.header = header
    self.title = Theme.CreateLabel(header, "normal", "accent")
    self.title:SetPoint("LEFT", header, "LEFT", 10, 0)
    self.title:SetText(L["Grind to 60"])
    -- The box, for borderless (UI/PanelStyle.lua): the fill, edge and glow,
    -- and the header's fill, stripe and sheen.
    local chrome = ns.PanelStyle and ns.PanelStyle.Chrome(frame) or {}
    if ns.PanelStyle then
        ns.PanelStyle.Chrome(header, chrome)
        -- Named too, for a client that lists no regions.
        ns.PanelStyle.Add(chrome, rawget(frame, "borderTextures"))
        ns.PanelStyle.Add(chrome, rawget(header, "borderTextures"))
    end
    frame:SetScript("OnDragStart", function(self)
        if ns.PanelLock and ns.PanelLock.IsLocked("levelupmini") then return end
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    -- A right-click on the top bar opens Show Skipped, so the Skipped
    -- window opens even when every row is skipped (the owner, 2026-12-06).
    frame:SetScript("OnMouseUp", function(_, button)
        if button ~= "RightButton" then return end
        local ok, over = pcall(header.IsMouseOver, header)
        if ok and over == false then return end
        LU():HeadMenu()
    end)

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
    -- The lock gem left of See-Through (Lock Panels, 2026-12-08).
    if ns.PanelLock then
        self.lock = ns.PanelLock:Gem(frame, "levelupmini", LevelUpMini.LOCK)
        self.lock:SetPoint("RIGHT", self.round, "LEFT", -6, 0)
    end

    -- "Grind Style:" in the header, the same choice as the tab's menu.
    local style = View().StyleMenu(frame)
    style:SetHeight(20)
    style:SetPoint("RIGHT", self.lock or self.round, "LEFT", -8, 0)
    style:HookScript("OnEnter", function(self)
        if not GameTooltip or (self.menu and self.menu:IsShown()) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Grind Style:"], Theme.Unpack("heading"))
        GameTooltip:Show()
    end)
    style:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    style:HookScript("OnMouseDown", function() if GameTooltip then GameTooltip:Hide() end end)
    -- Borderless shows the menu by its alpha under the mouse; the title
    -- follows it on a cramped header.
    local setAlpha = style.SetAlpha
    style.SetAlpha = function(menu, alpha)
        setAlpha(menu, alpha)
        LevelUpMini:PaintTitle()
    end
    self.style = style

    local pad = self.PAD
    self.lead = View().MakeLead(frame, true, self.host, true)
    self.lead:SetPoint("TOPLEFT", pad, -self.HEAD_H)
    self.lead:SetPoint("TOPRIGHT", -pad, -self.HEAD_H)
    Glass("levelup", self.lead.stripe, 0.3)
    local leadEye = LevelUpMini.MakeEye(self.lead)
    if leadEye then
        leadEye:ClearAllPoints()
        leadEye:SetPoint("RIGHT", self.lead.yards, "LEFT", -4, 0)
        self.lead.eye = leadEye
    end
    for index = 1, LU().MINI_ROWS do self:MakeRow(index) end

    self.empty = Theme.CreateLabel(frame, "normal", "text", "CENTER")
    self.empty:SetPoint("TOPLEFT", pad + 8, -(self.HEAD_H + 18))
    self.empty:SetPoint("TOPRIGHT", -(pad + 8), -(self.HEAD_H + 18))
    self.empty:SetWordWrap(true)

    local first = math.max(Theme.TextWidth("small", L["Forget Arrow"]), Theme.TextWidth("small", L["Take Me There"])) + 26
    local second = math.max(Theme.TextWidth("small", L["Skip"]), Theme.TextWidth("small", L["Stay Here"])) + 26
    self.first = Widgets.CreateButton(frame, L["Take Me There"], function() View().FirstButton(self.lead) end,
        { width = math.ceil(first), height = 22 })
    self.second = Widgets.CreateButton(frame, L["Skip"], function() View().SecondButton(self.lead) end,
        { width = math.ceil(second), height = 22 })
    for _, button in ipairs({ self.first, self.second }) do
        if button.background and ns.SeeThrough then
            ns.SeeThrough:AddGlass("levelup", button.background, self.BUTTON_FLOOR, true)
        end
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

    self.strip = self:MakeStrip(frame)
    chrome[#chrome + 1] = self.strip.line

    self:BuildWidthGrip(frame)
    self:BuildSizeGrip(frame)

    if ns.SeeThrough then ns.SeeThrough:Attach("levelup", frame) end
    self.gem = gem
    self:BuildPanelStyle(frame, chrome)
    if ns.SharedWindow and ns.SharedWindow.KeepSpot then ns.SharedWindow.KeepSpot(frame, self.SPOT_KEY) end
    return frame
end

--------------------------------------------------------------------------------
-- Show More
--------------------------------------------------------------------------------

--- True while the next mobs show (Show More), false while only the lead does.
function LevelUpMini.IsOpen()
    return ns.db ~= nil and ns.db.levelUpMiniOpen == true
end

--- Show More (true) or Show Less (false): saved, then one redraw.
function LevelUpMini:SetOpen(on)
    if ns.db then ns.db.levelUpMiniOpen = on and true or nil end
    self:Draw()
end

--- The strip across the foot, as on the Zone Board: "Show More" with the
--- gold arrow down, or "Show Less" with it up.
function LevelUpMini:MakeStrip(frame)
    local strip = CreateFrame("Button", nil, frame)
    strip:SetHeight(self.STRIP_H)
    strip:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    strip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    strip.fill = Glass("levelup", Theme.Fill(strip, "header", 0.7))
    strip.line = strip:CreateTexture(nil, "BORDER")
    strip.line:SetPoint("TOPLEFT")
    strip.line:SetPoint("TOPRIGHT")
    strip.line:SetHeight(1)
    strip.line:SetColorTexture(Theme.Unpack("accent", 0.8))
    strip.label = Theme.CreateLabel(strip, "tiny", "heading", "CENTER")
    strip.label:SetPoint("CENTER", -6, 0)
    strip.arrow = strip:CreateTexture(nil, "OVERLAY")
    strip.arrow:SetTexture([[Interface\AddOns\Blackthornes_Farmer\Media\Frame\SortArrow]])
    strip.arrow:SetSize(8, 8)
    strip.arrow:SetPoint("LEFT", strip.label, "RIGHT", 4, 0)
    strip:SetScript("OnEnter", function() LevelUpMini:PaintStrip(true) end)
    strip:SetScript("OnLeave", function() LevelUpMini:PaintStrip(false) end)
    strip:SetScript("OnClick", function() LevelUpMini:SetOpen(not LevelUpMini.IsOpen()) end)
    strip:Hide()
    return strip
end

--- Show More's words: the game's yellow while borderless, the house gold
--- boxed; brighter under the mouse.
function LevelUpMini:PaintStrip(hover)
    local strip = self.strip
    if not strip then return end
    if hover then
        strip.label:SetTextColor(Theme.Unpack("accentHi"))
    elseif LevelUpMini.Bare() then
        local y = ns.PanelStyle.YELLOW
        strip.label:SetTextColor(y[1], y[2], y[3])
    else
        strip.label:SetTextColor(Theme.Unpack("heading"))
    end
end

--- Show More or Show Less, as the panel stands.
function LevelUpMini:FillStrip()
    local open = LevelUpMini.IsOpen()
    local strip = self.strip
    strip.label:SetText(open and L["Show Less"] or L["Show More"])
    if open then strip.arrow:SetTexCoord(0, 1, 1, 0) else strip.arrow:SetTexCoord(0, 1, 0, 1) end
    self:PaintStrip(false)
end

--- Hand the panel to Panel Style (UI/PanelStyle.lua), borderless unless
--- the player picked Boxed (the owner, 2026-12-08): no box, the title in
--- the game's yellow over a thin yellow line, the controls under the mouse.
function LevelUpMini:BuildPanelStyle(frame, chrome)
    local PanelStyle = ns.PanelStyle
    if not PanelStyle then return end
    PanelStyle:Register("levelup", {
        frame = frame,
        chrome = chrome,
        title = self.title,
        lineParent = self.header,
        lineRight = 8,
        reach = true,
        buttons = function() return LevelUpMini:HoverButtons() end,
        refresh = function() LevelUpMini:PaintBare() end,
    })
end

--- What shows only while the mouse is on the borderless panel.
function LevelUpMini:HoverButtons()
    local list = {}
    for _, piece in ipairs({ "style", "round", "lock", "gem", "switch", "first", "second", "strip", "grip", "sizeGrip" }) do
        if self[piece] then list[#list + 1] = self[piece] end
    end
    if self.lead and self.lead.eye then list[#list + 1] = self.lead.eye end
    for _, row in ipairs(self.rows or {}) do
        if row.eye then list[#list + 1] = row.eye end
    end
    return list
end

--- The lead's words and bar as the style stands: "Kill Now:" in the
--- game's yellow and a dark track under the bar while borderless.
function LevelUpMini:PaintLead()
    local lead = self.lead
    if not lead then return end
    local bare = LevelUpMini.Bare()
    if bare then
        local y = ns.PanelStyle.YELLOW
        lead.tag:SetTextColor(y[1], y[2], y[3])
    else
        lead.tag:SetTextColor(Theme.Unpack("accent"))
    end
    if lead.bar and lead.bar.back then
        if bare then lead.bar.back:SetColorTexture(0, 0, 0, LevelUpMini.TRACK_ALPHA)
        else lead.bar.back:SetColorTexture(Theme.Unpack("border", 0.9)) end
    end
    LevelUpMini.Stripe(lead)
end

--- Put the panel in step with Panel Style: its glass and words, the lead
--- and the rows' glass.
function LevelUpMini:PaintBare()
    if ns.SeeThrough then ns.SeeThrough:Apply("levelup") end
    self:PaintLead()
    self:PaintStrip(false)
    for _, row in ipairs(self.rows or {}) do LevelUpMini.Stripe(row) end
    if self.frame and self.frame:IsShown() then self:Draw() end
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

--- How tall a label is drawn, or `fallback` when the client cannot say.
function LevelUpMini.TextHeight(label, fallback)
    local ok, height = pcall(label.GetStringHeight, label)
    height = ok and tonumber(height) or nil
    if not height or height ~= height or height <= 0 then return fallback end
    return height
end

--- A row tall enough for its name, which wraps rather than being cut.
function LevelUpMini.RowHeight(row)
    return math.max(LevelUpMini.ROW_H, math.ceil(LevelUpMini.TextHeight(row.name, 0) + 10))
end

--- The lead line tall enough for "Go To:" or "Kill Now:" and a name that
--- wraps on a narrow panel.
function LevelUpMini.LeadHeight(lead)
    local tall = 8 + LevelUpMini.TextHeight(lead.tag, 10) + 3 + LevelUpMini.TextHeight(lead.name, 16) + 8
    return math.max(LevelUpMini.LEAD_MIN, math.ceil(tall))
end

--- The header's Grind Style menu: the saved style, wide enough for the
--- longest style's name. On a panel too narrow for both, the menu takes
--- the title's place while it shows ("New M..." was cut off, 2026-12-10).
function LevelUpMini:PaintStyle()
    local menu, frame = self.style, self.frame
    if not (menu and frame) then return end
    if menu:GetValue() ~= LU().Style() then menu:SetValue(LU().Style()) end
    local width = tonumber(frame:GetWidth()) or self.Width()
    local title = LevelUpMini.TextWidth(self.title, 80)
    local need = View().StyleMenuWidth()
    local full = width - 10 - LevelUpMini.HEAD_RIGHT
    self.cramped = need > full - title - 12
    menu:SetWidth(math.max(60, math.min(need, math.floor(full))))
    self:PaintTitle()
end

--- The title shows unless a cramped header's menu shows over its spot.
function LevelUpMini:PaintTitle()
    local menu, title = self.style, self.title
    if not (menu and title) then return end
    local alpha = 1
    pcall(function() alpha = tonumber(menu:GetAlpha()) or 1 end)
    title:SetShown(not (self.cramped and menu:IsShown() and alpha > 0))
end

--- How wide a label's words are drawn, or `fallback`.
function LevelUpMini.TextWidth(label, fallback)
    local ok, width = pcall(label.GetStringWidth, label)
    width = ok and tonumber(width) or nil
    if not width or width ~= width or width <= 0 then return fallback end
    return width
end

function LevelUpMini:Draw()
    local frame = self.frame
    if not (frame and frame:IsShown()) then return nil end
    local view = LU():View()
    self:PaintStyle()
    local pad = self.PAD
    local text = View().EmptyText(view)
    local ready = (view.state == "ready" or view.state == "away") and view.lead ~= nil
    View().FillLead(self.lead, ready and view or nil)
    self:PaintLead()
    self.empty:SetShown(text ~= nil)
    self.empty:SetText(text or "")

    local y = self.HEAD_H
    self:FillLeadEye()
    if ready then
        self.lead:SetHeight(LevelUpMini.LeadHeight(self.lead))
        y = y + self.lead:GetHeight()
    end
    -- Only the lead until Show More (the owner, 2026-12-08).
    local more = ready and LevelUpMini.Next(view) or {}
    local rows = LevelUpMini.IsOpen() and more or {}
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
            row.value:SetWidth(view.style == "xp" and 86 or ((view.style == "gold" or view.style == "goldkill") and 80 or 70))
            if data.away then
                row.value:SetText(View().LevelText(data))
                row.value:SetTextColor(Theme.Unpack("muted"))
            else
                -- The style's number: Per Kill or 0/20, gold or XP an
                -- hour, or Kill Time.
                local text, soft = View().StyleValue(data, view.style)
                row.value:SetText(text)
                row.value:SetTextColor(Theme.Unpack(soft and "muted" or "text"))
            end
            row.yards:SetText(View().YardsText(data))
            self:FillRowEye(row)
            LevelUpMini.Stripe(row)
            row:SetHeight(LevelUpMini.RowHeight(row))
            row:Show()
            y = y + row:GetHeight()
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
        y = y + math.max(50, LevelUpMini.TextHeight(self.empty, 14) + 36)
    end
    -- Show More only when there is more to show.
    if #more > 0 then
        self:FillStrip()
        self.strip:Show()
        y = y + self.STRIP_H
    else
        self.strip:Hide()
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
    if ns.db then
        ns.db.levelUpMiniWidth = nil
        ns.db.levelUpMiniScale = nil
    end
    if not self.frame then return end
    self.frame:SetScale(1)
    self.frame:SetWidth(self.Width())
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

local ADDON, ns = ...
local L = ns.L

-- The Zone Board window (Logic/ZoneBoard.lua; the owner said build it from
-- a mockup whose words he approved, 2026-11-18). Its own small window, not
-- part of Kills & Loot: FINISH and BEST tabs, the house frame, dark glass
-- rows. Opens from /farm zone, Shift-click on Farmer's minimap button (or
-- its row in the shared menu) and the Zone Board button on Kills & Loot,
-- only while "Zone Board:" is ticked. Its spot is kept by
-- SharedWindow.KeepSpot as "farmer.zoneboard", its size as zoneBoardScale.
--
-- Smooth play: a redraw only when something moved (a tab, a scan, a 20th
-- kill, the zone); a kill sets one row's count; distances are read once a
-- second for the rows on screen while it shows, and the rows re-sort by
-- distance at most every RESORT seconds, never in a fight.
--
-- The hunt lives here too (the owner asked for one window, 2026-11-18,
-- from a mockup): while a hunt runs in the zone shown, FINISH puts the mob
-- hunted first with the gold arrow and the next one under it ("Then:").
-- With the hunted mob picked, Take Me There and Skip turn into Next Mob and
-- Stop; picking another row brings them back, to switch mobs. Folded with
-- its gem the board is one line: "FINISH Dustwind Harpy 17/20".
--
-- Compact or open (the owner said build it, 2026-12-01, from a mockup whose
-- words he approved): compact, the default, is the tabs, the head with its
-- two buttons on the right and the first COMPACT_ROWS rows; the wheel steps
-- through the rest. "Show More" on the strip at the foot opens the whole
-- board downward, "Show Less" closes it. Kept as zoneBoardOpen (nil
-- compact, true open; never rename). A board with no saved spot starts at
-- HOME, in the gap between Kills & Loot and the XP bar.

local ZoneBoardUI = ns.NewModule("ZoneBoardUI")
ns.ZoneBoardUI = ZoneBoardUI

ZoneBoardUI.WIDTH = 340
ZoneBoardUI.PAD = 8
ZoneBoardUI.ROW_H = 36
ZoneBoardUI.FACE_ROW_H = 40   -- a little taller with Mob Faces on (UI/MobFaces.lua)
ZoneBoardUI.ROWS = 6
ZoneBoardUI.HEAD_H = 56
ZoneBoardUI.TICK_H = 24
ZoneBoardUI.BUTTON_H = 24
ZoneBoardUI.KILL_RING = 34   -- each row's ring of kills toward 20
ZoneBoardUI.DOTS = 28
ZoneBoardUI.LOOK = 1          -- seconds between distance reads while open
ZoneBoardUI.RESORT = 5        -- seconds between re-sorts by distance
ZoneBoardUI.SPOT_KEY = "farmer.zoneboard"
ZoneBoardUI.ORANGE = { 1, 0.5, 0.25 }
ZoneBoardUI.EYE = 20          -- the heat map eye on each row (and its gap)
ZoneBoardUI.SMALL_EYE = 17    -- an eye this wide or less takes the small eyes
ZoneBoardUI.RIGHT_W = 64      -- the yards or worth column, narrower beside the eye
ZoneBoardUI.RIGHT_W_EYE = 54
ZoneBoardUI.COMPACT_ROWS = 2   -- rows shown while compact
ZoneBoardUI.STRIP_H = 18       -- the Show More / Show Less strip
ZoneBoardUI.TRACK_ALPHA = 0.5  -- the dark disc behind a ring while borderless
ZoneBoardUI.BUTTON_FLOOR = 0.4 -- the least of a button's gold Transparent leaves
-- Where a board with no saved spot starts: under the top edge, left of the
-- XP bar (UI/XPBar.lua, 520 wide at the top centre).
ZoneBoardUI.HOME = { "TOP", "TOP", -450, -40 }
ZoneBoardUI.STRIP_ARROW = [[Interface\AddOns\Blackthornes_Farmer\Media\Frame\SortArrow]]

local Theme, Widgets, Util = ns.Theme, ns.Widgets, ns.Util
local EYE_ART = ([[Interface\AddOns\%s\Media\Frame\]]):format(ADDON)

local function Board() return ns.ZoneBoard end

local function FacesOn() return ns.MobFaces ~= nil and ns.MobFaces.IsOn() end

--- The row height: taller while Mob Faces is on.
function ZoneBoardUI:RowH()
    return FacesOn() and self.FACE_ROW_H or self.ROW_H
end

local function Fighting()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

--- Colour a label by a key, "orange" for a mob well above you.
function ZoneBoardUI.Paint(label, key)
    if key == "orange" then
        local c = ZoneBoardUI.ORANGE
        label:SetTextColor(c[1], c[2], c[3])
    else
        label:SetTextColor(Theme.Unpack(key or "text"))
    end
end

--- "17/20".
function ZoneBoardUI.Count(kills)
    local need = ns.Tracker.MIN_KILLS
    return ("%d/%d"):format(math.min(kills or 0, need), need)
end

--- The kill ring's colour at a share of 20 kills: red, then yellow, then
--- green when full.
local RED, YELLOW, GREEN = { 0.85, 0.2, 0.15 }, { 0.95, 0.78, 0.2 }, { 0.3, 0.85, 0.3 }
function ZoneBoardUI.RingColor(share)
    share = math.max(0, math.min(1, share or 0))
    local from, to, t = RED, YELLOW, share * 2
    if share > 0.5 then from, to, t = YELLOW, GREEN, (share - 0.5) * 2 end
    return from[1] + (to[1] - from[1]) * t, from[2] + (to[2] - from[2]) * t,
        from[3] + (to[3] - from[3]) * t
end

--- A dark disc behind a ring, shown while the board is borderless so the
--- ring reads on bright ground (ZoneBoardUI:PaintBare).
function ZoneBoardUI.Track(ring, size)
    local track = ring:CreateTexture(nil, "BACKGROUND")
    track:SetSize(size, size)
    track:SetPoint("CENTER")
    track:SetTexture(([[Interface\AddOns\%s\Media\Frame\HudDisc]]):format(ADDON))
    track:SetVertexColor(0, 0, 0, ZoneBoardUI.TRACK_ALPHA)
    track:Hide()
    return track
end

--- A row's ring: one dot for each kill toward 20, with "11/20" inside.
function ZoneBoardUI.KillRing(parent)
    local size = ZoneBoardUI.KILL_RING
    local need = ns.Tracker.MIN_KILLS
    local ring = CreateFrame("Frame", nil, parent)
    ring:SetSize(size, size)
    ring.track = ZoneBoardUI.Track(ring, size)
    ring.dots = {}
    local radius = size / 2 - 2.5
    for i = 1, need do
        local angle = math.pi / 2 - (i - 1) / need * 2 * math.pi
        local dot = ring:CreateTexture(nil, "ARTWORK")
        dot:SetSize(4, 4)
        dot:SetTexture(([[Interface\AddOns\%s\Media\Frame\HeatDot]]):format(ADDON))
        dot:SetPoint("CENTER", ring, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
        ring.dots[i] = dot
    end
    ring.text = Theme.CreateLabel(ring, "tiny", "text", "CENTER")
    ring.text:SetPoint("CENTER", 0, 0)
    function ring:SetKills(kills)
        local lit = math.max(0, math.min(need, kills or 0))
        local r, g, b = ZoneBoardUI.RingColor(lit / need)
        for i, dot in ipairs(self.dots) do
            if i <= lit then dot:SetVertexColor(r, g, b)
            else dot:SetVertexColor(Theme.Unpack("border")) end
        end
        self.lit = lit
        self.text:SetText(ZoneBoardUI.Count(kills))
    end
    return ring
end

--- The small gold ALMOST tag.
function ZoneBoardUI.Tag(parent)
    local tag = CreateFrame("Frame", nil, parent)
    tag:SetHeight(12)
    Theme.Fill(tag, "accent", 0.25)
    Theme.Border(tag, "accent", 0.8)
    tag.label = Theme.CreateLabel(tag, "tiny", "accentHi")
    tag.label:SetPoint("CENTER")
    tag.label:SetText(L["ALMOST"])
    tag:SetWidth(Theme.TextWidth("tiny", L["ALMOST"]) + 10)
    tag:Hide()
    return tag
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Glass(row)
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.line = row:CreateTexture(nil, "BORDER")
    row.line:SetPoint("BOTTOMLEFT")
    row.line:SetPoint("BOTTOMRIGHT")
    row.line:SetHeight(1)
    row.line:SetColorTexture(Theme.Unpack("border", 0.6))
    row.edge = row:CreateTexture(nil, "ARTWORK")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(3)
    row.edge:SetColorTexture(Theme.Unpack("accentHi"))
    row.edge:Hide()
    -- Transparent (UI/SeeThrough.lua's "zoneboard"); the gold edge stays.
    if ns.SeeThrough then
        ns.SeeThrough:AddGlass("zoneboard", row.stripe)
        ns.SeeThrough:AddGlass("zoneboard", row.line)
    end
end

--- Dark glass by place; glassActive and a gold left edge when picked,
--- glassHover with a gold edge under the mouse.
--- Borderless (UI/PanelStyle.lua), only the row under the mouse has glass.
function ZoneBoardUI.Stripe(row)
    if ZoneBoardUI.Bare() then
        row.stripe:SetColorTexture(Theme.Unpack("glassHover"))
        -- Asked as == true: a test frame answers any field it was never given.
        local hover = rawget(row, "hover") == true
        row.stripe:SetAlpha(hover and 1 or 0)
        row.edge:SetShown(hover)
        row.edge:SetAlpha(0.6)
        return
    end
    local key
    if row.picked then key = "glassActive"
    elseif row.hover then key = "glassHover"
    else key = row.index % 2 == 1 and "glass" or "glassAlt" end
    row.stripe:SetColorTexture(Theme.Unpack(key))
    row.edge:SetShown((row.picked or row.hover) and true or false)
    row.edge:SetAlpha(row.picked and 1 or 0.6)
end

--- True while the board is borderless (Panel Style, nil or Borderless).
function ZoneBoardUI.Bare()
    return ns.PanelStyle ~= nil and ns.PanelStyle:IsBare("zoneboard")
end

function ZoneBoardUI:MakeRow(index)
    local frame = self.body
    local row = CreateFrame("Button", nil, frame)
    row.index = index
    row:SetHeight(self.ROW_H)
    Glass(row)

    row.rank = Theme.CreateLabel(row, "normal", "muted", "CENTER")
    row.rank:SetPoint("LEFT", 2, 0)
    row.rank:SetWidth(26)
    -- The hunted mob's gold arrow, where its level shows on other rows.
    row.pointer = row:CreateTexture(nil, "ARTWORK")
    row.pointer:SetSize(16, 16)
    row.pointer:SetPoint("CENTER", row.rank, "CENTER")
    row.pointer:SetTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
    row.pointer:SetVertexColor(Theme.Unpack("accentHi"))
    row.pointer:Hide()
    row.icon = Theme.CreateItemIcon(row, 20)
    row.icon:SetPoint("LEFT", 30, 0)
    row.mystery = Theme.CreateLabel(row, "normal", "accent", "CENTER")
    row.mystery:SetPoint("CENTER", row.icon, "CENTER")
    row.mystery:SetText("?")

    row.right = Theme.CreateLabel(row, "small", "muted", "RIGHT")
    row.right:SetPoint("RIGHT", -6, 0)
    row.right:SetWidth(64)
    row.ring = ZoneBoardUI.KillRing(row)
    row.ring:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
    row.count = row.ring.text

    row.name = Theme.CreateLabel(row, "small", "text")
    row.name:SetPoint("TOPLEFT", 30, -5)
    row.name:SetPoint("RIGHT", row.ring, "LEFT", -6, 0)
    row.name:SetWordWrap(true)
    row.sub = Theme.CreateLabel(row, "tiny", "muted")
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.sub:SetPoint("RIGHT", row.ring, "LEFT", -6, 0)
    row.sub:SetWordWrap(false)
    row.tag = ZoneBoardUI.Tag(row)
    row.tag:SetPoint("LEFT", row.sub, "LEFT", 0, 0)
    row.eye = ZoneBoardUI.Eye(row)
    -- The mob's face, left of the level (UI/MobFaces.lua).
    if ns.MobFaces then ns.MobFaces:Make(row) end

    pcall(row.RegisterForClicks, row, "LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if not self.data then return end
        if button == "RightButton" then ZoneBoardUI:RowMenu(self.data) return end
        ZoneBoardUI:Pick(self.data.name)
    end)
    row:SetScript("OnDoubleClick", function(self)
        if self.data then ZoneBoardUI:Pick(self.data.name); ZoneBoardUI:Go() end
    end)
    row:SetScript("OnEnter", function(self)
        self.hover = true
        ZoneBoardUI.Stripe(self)
        -- Where the mob is, on the hover (2026-12-04), not under its name.
        local place = ZoneBoardUI.RowPlace(self)
        if place and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.data.name, 1, 1, 1)
            GameTooltip:AddLine(place, Theme.Unpack("muted"))
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = nil
        ZoneBoardUI.Stripe(self)
        if GameTooltip and ZoneBoardUI.RowPlace(self) then GameTooltip:Hide() end
    end)
    -- Click to target (UI/ZoneBoardTarget.lua) lays its button over the row.
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Watch(row) end
    row:Hide()
    self.rows[index] = row
    return row
end

--- The ring of gold dots round "9/14": lit as far as the zone is done.
function ZoneBoardUI:MakeRing(parent)
    local ring = CreateFrame("Frame", nil, parent)
    ring:SetSize(48, 48)
    ring.track = ZoneBoardUI.Track(ring, 48)
    ring.dots = {}
    local count, radius = self.DOTS, 21
    for i = 1, count do
        local angle = math.pi / 2 - (i - 1) / count * 2 * math.pi
        local dot = ring:CreateTexture(nil, "ARTWORK")
        dot:SetSize(5, 5)
        dot:SetTexture(([[Interface\AddOns\%s\Media\Frame\HeatDot]]):format(ADDON))
        dot:SetPoint("CENTER", ring, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
        ring.dots[i] = dot
    end
    ring.text = Theme.CreateLabel(ring, "small", "text", "CENTER")
    ring.text:SetPoint("CENTER")
    function ring:SetShare(done, total)
        local lit = total > 0 and math.floor(count * done / total + 0.5) or 0
        for i, dot in ipairs(self.dots) do
            if i <= lit then dot:SetVertexColor(Theme.Unpack("accentHi"))
            else dot:SetVertexColor(Theme.Unpack("border")) end
        end
        self.text:SetText(("%d/%d"):format(done, total))
    end
    return ring
end

function ZoneBoardUI:Build()
    if self.frame then return self.frame end
    local name = "BlackthornesFarmerZoneBoard"
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetSize(self.WIDTH, 420)
    local home = self.HOME
    frame:SetPoint(home[1], UIParent, home[2], home[3], home[4])
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:Hide()
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, name) end
    self.frame = frame
    self.rows = {}
    self.picks = {}
    self.offset = 0

    local back = Theme.Fill(frame, "window")
    if ns.SeeThrough then ns.SeeThrough:AddGlass("zoneboard", back) end
    if ns.Titanforged then
        self.trim = ns.Titanforged:Dress(frame, { title = L["ZONE BOARD"], unnamed = true, close = function() ZoneBoardUI:Hide() end })
        local left, right, top, bottom = ns.Titanforged.Reach(self.trim)
        if frame.SetClampRectInsets then pcall(frame.SetClampRectInsets, frame, -left, right, top, -bottom) end
    else
        Theme.Border(frame, "borderLit")
    end
    -- The box, for borderless (UI/PanelStyle.lua): the fill, the rim, the
    -- light, the corners and the glint, taken before anything else goes on.
    local chrome = ns.PanelStyle and ns.PanelStyle.Chrome(frame) or {}
    if ns.PanelStyle and self.trim then
        ns.PanelStyle.Chrome(self.trim, chrome)
        local plate = rawget(self.trim, "plate")
        if plate then chrome[#chrome + 1] = plate end
    end
    frame:SetScript("OnDragStart", function(self)
        if ns.PanelLock and ns.PanelLock.IsLocked("zoneboard") then return end
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    Widgets.ApplySize(frame, ns.db and ns.db.zoneBoardScale)
    frame.sizeGrip = Widgets.CreateSizeGrip(frame, {
        below = self.trim and select(4, ns.Titanforged.Reach(self.trim)) or 0,
        get = function() return ns.db and ns.db.zoneBoardScale end,
        save = function(percent) if ns.db then ns.db.zoneBoardScale = percent end end,
    })
    if ns.FoldWindow and ns.FoldWindow.Add then
        self.foldGem = ns.FoldWindow:Add(frame, { key = "ZoneBoard", onToggle = function() ZoneBoardUI:Draw() end,
            -- Folded, the button's tooltip names the mob hunted.
            line = function()
                local board = Board()
                local target = board:Hunting() and board:Target() or nil
                return ZoneBoardUI.FoldTitle(board.Here(), target)
            end })
    end
    -- The lock gem left of the fold gem (Lock Panels, 2026-12-08).
    local beside = self.foldGem or (self.trim and rawget(self.trim, "closeButton"))
    if ns.PanelLock and beside then
        local size = tonumber(self.foldGem and self.foldGem:GetWidth()) or 22
        self.lockGem = ns.PanelLock:Gem(beside:GetParent() or frame, "zoneboard", size)
        self.lockGem:SetPoint("RIGHT", beside, "LEFT", -2, 0)
    end
    -- The round See-Through button left of them (the owner, 2026-12-10),
    -- as Grind to 60's mini panel has it: Off, or back to the last level.
    if ns.SeeThrough and ns.SeeThrough.Round and beside then
        local size = tonumber(self.foldGem and self.foldGem:GetWidth()) or 22
        self.seeRound = ns.SeeThrough.Round(beside:GetParent() or frame, { id = "zoneboard", size = size })
        self.seeRound:SetPoint("RIGHT", self.lockGem or beside, "LEFT", -2, 0)
    end

    local pad = self.PAD
    self.tabs = Widgets.CreateTabStrip(frame, {
        { key = "finish", text = L["Finish"] },
        { key = "best", text = L["Best"] },
    }, function(key)
        Board():SetTab(key)
        ZoneBoardUI.offset = 0
        ZoneBoardUI:Draw()
    end, { width = self.WIDTH - pad * 2 })
    self.tabs:SetPoint("TOPLEFT", pad, -pad)
    self.tabs:SetPoint("TOPRIGHT", -pad, -pad)

    -- FINISH's head: the ring and the counts.
    local head = CreateFrame("Frame", nil, frame)
    head:SetHeight(self.HEAD_H)
    head:SetPoint("TOPLEFT", pad, -pad - 34)
    head:SetPoint("TOPRIGHT", -pad, -pad - 34)
    self.head = head
    self.ring = self:MakeRing(head)
    self.ring:SetPoint("LEFT", 4, 0)
    self.headline = Theme.CreateLabel(head, "normal", "text")
    self.headline:SetPoint("TOPLEFT", self.ring, "TOPRIGHT", 12, -6)
    self.headline:SetPoint("RIGHT", head, "RIGHT", -4, 0)
    self.headline:SetWordWrap(true) -- wrap, never "..."
    self.headsub = Theme.CreateLabel(head, "tiny", "muted")
    self.headsub:SetPoint("TOPLEFT", self.headline, "BOTTOMLEFT", 0, -4)
    self.headsub:SetPoint("RIGHT", head, "RIGHT", -4, 0)
    self.headsub:SetWordWrap(true)

    -- FINISH's ticks.
    local ticks = CreateFrame("Frame", nil, frame)
    ticks:SetHeight(self.TICK_H)
    self.ticks = ticks
    self.near = Widgets.CreateCheckbox(ticks, L["Near Me First:"], function(on)
        Board():SetNearFirst(on)
    end, true)
    self.near:SetPoint("LEFT", 2, 0)
    if self.near.HookScript then
        self.near:HookScript("OnEnter", function(box)
            if not GameTooltip then return end
            GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
            GameTooltip:AddLine(L["Near Me First:"])
            GameTooltip:AddLine(L["Puts the closest mobs at the top. Untick it to put the ones you're closest to finishing first."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        self.near:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    self.showDone = Widgets.CreateCheckbox(ticks, L["Show Finished:"], function(on)
        Board():SetShowDone(on)
    end, false)
    self.showDone:SetPoint("LEFT", ticks, "LEFT", 150, 0)

    self.body = CreateFrame("Frame", nil, frame)
    for index = 1, self.ROWS do self:MakeRow(index) end
    self.empty = Theme.CreateLabel(self.body, "small", "muted", "CENTER")
    self.empty:SetPoint("TOPLEFT", 8, -20)
    self.empty:SetPoint("TOPRIGHT", -8, -20)
    self.empty:SetWordWrap(true)

    self.go = Widgets.CreateButton(frame, L["Take Me There"], function() ZoneBoardUI:Go() end,
        { primary = true, height = self.BUTTON_H })
    self.skip = Widgets.CreateButton(frame, L["Skip"], function() ZoneBoardUI:SkipPicked() end,
        { height = self.BUTTON_H })
    self.save = Widgets.CreateButton(frame, L["Save Farm"], function() ZoneBoardUI:SavePicked() end,
        { height = self.BUTTON_H })
    self.nextMob = Widgets.CreateButton(frame, L["Next Mob"], function() Board():NextMob(true) end,
        { primary = true, height = self.BUTTON_H })
    self.stop = Widgets.CreateButton(frame, L["Stop"], function() Board():StopHunt() end,
        { height = self.BUTTON_H })
    self.nextMob:Hide()
    self.stop:Hide()
    -- Transparent thins the buttons with the glass; their gold stays a little.
    if ns.SeeThrough then
        for _, button in ipairs({ self.go, self.skip, self.save, self.nextMob, self.stop }) do
            if button.background then ns.SeeThrough:AddGlass("zoneboard", button.background, self.BUTTON_FLOOR, true) end
        end
    end
    self.foot = Theme.CreateLabel(frame, "tiny", "muted")
    self.foot:SetWordWrap(true)
    self.showAgain = ZoneBoardUI.ShowAgainLink(frame)
    self.strip = self:MakeStrip(frame)

    frame:SetScript("OnMouseWheel", function(_, delta)
        ZoneBoardUI:Scroll(delta > 0 and -1 or 1)
    end)
    frame:SetScript("OnShow", function() ZoneBoardUI:Watch(true) end)
    frame:SetScript("OnHide", function()
        ZoneBoardUI:Watch(false)
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Disarm() end
    end)

    if ns.SeeThrough then ns.SeeThrough:Attach("zoneboard", frame) end
    self:BuildPanelStyle(frame, chrome)
    if ns.SharedWindow and ns.SharedWindow.KeepSpot then ns.SharedWindow.KeepSpot(frame, self.SPOT_KEY) end
    return frame
end

--- Hand the board to Panel Style (UI/PanelStyle.lua), borderless unless the
--- player picked Boxed (the owner, 2026-12-08): no box, the tabs as plain
--- words over a thin yellow line, and the controls only under the mouse.
function ZoneBoardUI:BuildPanelStyle(frame, chrome)
    local PanelStyle = ns.PanelStyle
    if not PanelStyle then return end
    chrome[#chrome + 1] = self.strip.line
    PanelStyle:Register("zoneboard", {
        frame = frame,
        chrome = chrome,
        lineAnchor = self.tabs,
        lineY = 0,
        lineRight = self.PAD,
        reach = true,
        buttons = function() return ZoneBoardUI:HoverButtons() end,
        refresh = function() ZoneBoardUI:PaintBare() end,
    })
end

--- What shows only while the mouse is on the borderless board.
function ZoneBoardUI:HoverButtons()
    local trim = self.trim
    local list = {}
    -- Some may be missing (no trim, no fold gem): skipped, never a hole.
    for _, piece in ipairs({ "closeButton", "sizeGrip", "go", "skip", "save", "nextMob", "stop",
        "ticks", "showAgain", "strip", "foldGem", "lockGem", "seeRound" }) do
        local found
        if piece == "closeButton" then found = trim and rawget(trim, "closeButton")
        elseif piece == "sizeGrip" then found = self.frame and rawget(self.frame, "sizeGrip")
        else found = self[piece] end
        if found then list[#list + 1] = found end
    end
    for _, row in ipairs(self.rows or {}) do
        if row.eye then list[#list + 1] = row.eye end
    end
    return list
end

--- Put the board in step with Panel Style: its glass and words, the tabs,
--- the ring tracks, the Show More words and the rows' glass.
function ZoneBoardUI:PaintBare()
    if ns.SeeThrough then ns.SeeThrough:Apply("zoneboard") end
    local bare = ZoneBoardUI.Bare()
    if self.ring and self.ring.track then self.ring.track:SetShown(bare) end
    for _, row in ipairs(self.rows or {}) do
        if row.ring and row.ring.track then row.ring.track:SetShown(bare) end
        ZoneBoardUI.Stripe(row)
    end
    self:PaintTabs(true)
    self:PaintStrip(false)
    if self.frame and self.frame:IsShown() then self:Draw() end
end

--- The tabs while borderless: plain words, the one picked in the game's
--- yellow and the other parchment, no boxes, no gold line. Boxed again,
--- the strip lays itself out as it was made (`changed` true).
function ZoneBoardUI:PaintTabs(changed)
    local strip = self.tabs
    if not strip then return end
    local bare = ZoneBoardUI.Bare()
    if not bare then
        if changed and self.tabsBare then
            self.tabsBare = nil
            for _, button in ipairs(strip.tabs) do
                button.background:Show()
                button.hover:Show()
                button.underline:Show()
            end
            strip:Relayout()
        end
        return
    end
    self.tabsBare = true
    local x = 0
    for _, button in ipairs(strip.tabs) do
        button.background:Hide()
        button.hover:Hide()
        button.underline:Hide()
        button.lit:Hide()
        if button.standing then
            local width = math.ceil(Theme.TextWidth(button.labelSize or "normal", button.label:GetText()) + 12)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
            button:SetWidth(width)
            x = x + width + 6
            if button.key == strip.selected then
                local y = ns.PanelStyle.YELLOW
                button.label:SetTextColor(y[1], y[2], y[3])
            else
                button.label:SetTextColor(Theme.Unpack("mutedSeeThrough"))
            end
        end
    end
    if strip.line then strip.line:Hide() end
    if strip.lineGlow then strip.lineGlow:Hide() end
end

--- Show More's words: the game's yellow while borderless, the house gold
--- boxed; brighter under the mouse.
function ZoneBoardUI:PaintStrip(hover)
    local strip = self.strip
    if not strip then return end
    if hover then
        strip.label:SetTextColor(Theme.Unpack("accentHi"))
    elseif ZoneBoardUI.Bare() then
        local y = ns.PanelStyle.YELLOW
        strip.label:SetTextColor(y[1], y[2], y[3])
    else
        strip.label:SetTextColor(Theme.Unpack("heading"))
    end
end

--------------------------------------------------------------------------------
-- Compact or open
--------------------------------------------------------------------------------

--- True while the whole board shows (Show More), false while compact.
function ZoneBoardUI.IsOpen()
    return ns.db ~= nil and ns.db.zoneBoardOpen == true
end

--- Show More (true) or Show Less (false): saved, then one redraw.
function ZoneBoardUI:SetOpen(on)
    if ns.db then ns.db.zoneBoardOpen = on and true or nil end
    self:Draw()
end

--- The most rows FINISH and BEST show now.
function ZoneBoardUI:RowsShown()
    return self.IsOpen() and self.ROWS or self.COMPACT_ROWS
end

--- The strip across the foot: "Show More" with the gold arrow down, or
--- "Show Less" with it up.
function ZoneBoardUI:MakeStrip(frame)
    local strip = CreateFrame("Button", nil, frame)
    strip:SetHeight(self.STRIP_H)
    strip:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    strip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    strip.fill = Theme.Fill(strip, "header", 0.7)
    if ns.SeeThrough then ns.SeeThrough:AddGlass("zoneboard", strip.fill) end
    strip.line = strip:CreateTexture(nil, "BORDER")
    strip.line:SetPoint("TOPLEFT")
    strip.line:SetPoint("TOPRIGHT")
    strip.line:SetHeight(1)
    strip.line:SetColorTexture(Theme.Unpack("accent", 0.8))
    strip.label = Theme.CreateLabel(strip, "tiny", "heading", "CENTER")
    strip.label:SetPoint("CENTER", -6, 0)
    strip.arrow = strip:CreateTexture(nil, "OVERLAY")
    self.DressStripArrow(strip)
    strip:SetScript("OnEnter", function() ZoneBoardUI:PaintStrip(true) end)
    strip:SetScript("OnLeave", function() ZoneBoardUI:PaintStrip(false) end)
    strip:SetScript("OnClick", function() ZoneBoardUI:SetOpen(not ZoneBoardUI.IsOpen()) end)
    return strip
end

--- The arrow after Show More: the family's open V, as on a drop-down, or
--- the small triangle on a client that lacks it. Its middle is 8 past the
--- words. The Grind to 60 panel's strip has the same one.
function ZoneBoardUI.DressStripArrow(strip)
    local kit = ns.HouseKit
    local chevron = kit and kit.HasArt and kit.HasArt("ChevronDown")
    strip.arrow:SetTexture(chevron and EYE_ART .. "ChevronDown" or ZoneBoardUI.STRIP_ARROW)
    local size = chevron and 12 or 8
    strip.arrow:SetSize(size, size)
    strip.arrow:SetPoint("CENTER", strip.label, "RIGHT", 8, 0)
end

function ZoneBoardUI:FillStrip()
    local open = self.IsOpen()
    local strip = self.strip
    strip.label:SetText(open and L["Show Less"] or L["Show More"])
    if open then strip.arrow:SetTexCoord(0, 1, 1, 0) else strip.arrow:SetTexCoord(0, 1, 0, 1) end
    strip:Show()
end

--- How much of the head's right side the two buttons take while compact,
--- the wider pair, so the head lines keep their place when the pair swaps.
function ZoneBoardUI:ButtonRoom()
    local function W(button) return button and button.GetWidth and button:GetWidth() or 0 end
    return math.max(W(self.go) + W(self.skip), W(self.nextMob) + W(self.stop)) + 6
end

--- Lay out the head's two lines (room on the right for the buttons while
--- compact) and give back the head's height.
function ZoneBoardUI:LayHead()
    local right = self.IsOpen() and 4 or self:ButtonRoom() + 10
    self.headline:ClearAllPoints()
    self.headline:SetPoint("TOPLEFT", self.ring, "TOPRIGHT", 12, -6)
    self.headline:SetPoint("RIGHT", self.head, "RIGHT", -right, 0)
    self.headsub:ClearAllPoints()
    self.headsub:SetPoint("TOPLEFT", self.headline, "BOTTOMLEFT", 0, -4)
    self.headsub:SetPoint("RIGHT", self.head, "RIGHT", -right, 0)
    local function H(label) return math.ceil(label:GetStringHeight() or 0) end
    return math.max(self.HEAD_H, 6 + H(self.headline) + 4 + H(self.headsub) + 8)
end

--- Put the two buttons in place: on the right of the head while compact,
--- else in their own line at `y`. Gives back how far down they take.
function ZoneBoardUI:PlaceButtons(first, second, y, onHead)
    first:ClearAllPoints()
    second:ClearAllPoints()
    if onHead then
        second:SetPoint("RIGHT", self.head, "RIGHT", -2, 0)
        first:SetPoint("RIGHT", second, "LEFT", -6, 0)
        return 0
    end
    first:SetPoint("TOPLEFT", self.PAD, -y)
    second:SetPoint("LEFT", first, "RIGHT", 6, 0)
    return self.BUTTON_H + 6
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

--- The title: "ZONE BOARD Durotar".
function ZoneBoardUI.Title(zone)
    if zone then return L["ZONE BOARD"] .. " " .. ns.Spots.Show(zone) end
    return L["ZONE BOARD"]
end

--- Folded during a hunt: "FINISH Dustwind Harpy 17/20".
function ZoneBoardUI.FoldTitle(zone, target)
    if target then
        return ("%s %s %s"):format(L["Finish"], target.name, ZoneBoardUI.Count(target.kills))
    end
    return ZoneBoardUI.Title(zone)
end

--- Finish's head line. The second line went (2026-12-04): the ring
--- already shows how many are left.
function ZoneBoardUI.HeadLines(unlocked, total)
    local first = L.Format("%d of %d mobs unlocked", unlocked, total)
    if total - unlocked <= 0 then return first, L["Every mob here is unlocked."] end
    return first, ""
end

--- BEST's foot line.
function ZoneBoardUI.BestFoot(mysteries)
    local line = L["Worth a kill, coin and drops, from your own kills."]
    if mysteries > 0 then
        line = line .. " " .. L.Format("%d mobs here are still a mystery.", mysteries)
    end
    return line
end

--- "Skull Rock", or the zone when the drop list names no place.
--- The eye on a row (the owner said build it, 2026-11-18): turns the mob's
--- kill heat on or off (Heat:TogglePicked). Shown only while Kill Heat is on.
--- On, a filled gold eye; off, an outline eye with a grey dot; with no spot
--- kept yet, the outline alone, dim (tools/make_eye_art.py, 2026-12-21).
function ZoneBoardUI.Eye(row)
    local size = ZoneBoardUI.EYE
    local eye = CreateFrame("Button", nil, row)
    eye:SetSize(size, size)
    eye:SetPoint("RIGHT", -4, 0)
    eye.glow = eye:CreateTexture(nil, "BACKGROUND")
    eye.glow:SetPoint("CENTER")
    eye.glow:SetSize(size + 6, size + 6)
    eye.glow:SetTexture(([[Interface\AddOns\%s\Media\Frame\HeatDot]]):format(ADDON))
    eye.glow:SetVertexColor(Theme.Unpack("accent"))
    eye.glow:SetAlpha(0.5)
    eye.art = eye:CreateTexture(nil, "ARTWORK")
    eye.art:SetPoint("CENTER")
    eye.art:SetSize(size - 4, size - 4)
    eye.art:SetTexture(EYE_ART .. "Eye")
    -- The hover words: on or off, and a note while no spot is kept.
    local function Tip()
        local data = row.data
        if not (GameTooltip and data and ns.Heat) then return end
        GameTooltip:SetOwner(eye, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.Heat:IsPicked(data.name) and L["Hide from Map"] or L["Show on Map"])
        if not ns.Heat:HasSpots(data.name) then
            GameTooltip:AddLine(L["Kill a few first and it will show here."], 1, 1, 1, true)
        end
        GameTooltip:Show()
    end
    eye:SetScript("OnClick", function()
        local data = row.data
        if not (data and ns.Heat) then return end
        ns.Heat:TogglePicked(data.name)
        Tip() -- the mouse is on it, so the words follow the tap
    end)
    eye:SetScript("OnEnter", function()
        row.hover = true
        ZoneBoardUI.Stripe(row)
        Tip()
    end)
    eye:SetScript("OnLeave", function()
        row.hover = nil
        ZoneBoardUI.Stripe(row)
        if GameTooltip then GameTooltip:Hide() end
    end)
    eye:Hide()
    return eye
end

--- Is the eye shown at all? Only while Kill Heat draws on a map.
function ZoneBoardUI.EyesOn()
    return ns.Heat ~= nil and ns.Heat.Recording() and true or false
end

--- Paint an eye: on, off, or off with no spot kept yet. A small eye
--- (every row's, 16 across) takes the small eyes, drawn for that size with a
--- faint dark edge. A client not restarted since the small eyes came takes
--- the eyes for each state, and one older still keeps the one eye, gold and
--- lit when on.
function ZoneBoardUI.PaintEye(eye, on, spots)
    local kit = ns.HouseKit
    local function Has(suffix)
        return kit and kit.HasArt and kit.HasArt("EyeOn" .. suffix) and kit.HasArt("EyeOff" .. suffix)
            and kit.HasArt("EyeEmpty" .. suffix)
    end
    local width
    pcall(function() width = eye.art:GetWidth() end)
    local suffix = type(width) == "number" and width > 0 and width <= ZoneBoardUI.SMALL_EYE and Has("Small")
        and "Small" or ""
    local states = Has(suffix)
    eye.on = on
    if states then
        eye.art:SetTexture(EYE_ART .. (on and "EyeOn" or spots and "EyeOff" or "EyeEmpty") .. suffix)
        eye.art:SetVertexColor(Theme.Unpack(on and "accent" or "muted"))
        eye.glow:SetShown(false)
    else
        eye.art:SetTexture(EYE_ART .. "Eye")
        eye.art:SetVertexColor(Theme.Unpack(on and "accentHi" or "muted"))
        eye.glow:SetShown(on)
    end
    eye:SetAlpha((on or spots) and 1 or 0.4)
end

--- Set a row's eye: hidden, off (grey), on (gold), dim with no spot.
function ZoneBoardUI:FillEye(row)
    local eye, data = row.eye, row.data
    local shown = ZoneBoardUI.EyesOn() and data ~= nil
    eye:SetShown(shown)
    row.right:ClearAllPoints()
    row.right:SetPoint("RIGHT", shown and -(ZoneBoardUI.EYE + 8) or -6, 0)
    row.right:SetWidth(shown and ZoneBoardUI.RIGHT_W_EYE or ZoneBoardUI.RIGHT_W)
    if not shown then return end
    ZoneBoardUI.PaintEye(eye, ns.Heat:IsPicked(data.name), ns.Heat:HasSpots(data.name))
end

--- Kill Heat changed (a pick, Stop Tracking, a map switch): only the eyes
--- on the rows showing are set again.
function ZoneBoardUI:Eyes()
    if not (self.frame and self.frame:IsShown()) then return end
    for _, row in ipairs(self.rows) do
        if row:IsShown() then self:FillEye(row) end
    end
end

local function Where(entry)
    return entry.location or ns.Spots.Show(entry.zone)
end

--- A Finish row's place, for its hover; nil on Best and Then rows.
function ZoneBoardUI.RowPlace(row)
    local entry = row and row.data
    if not (entry and row.finishRow) or row.sameCamp then return nil end
    return Where(entry)
end

--- The name's top inset: centred a little lower in the taller face rows.
function ZoneBoardUI:NameTop()
    return FacesOn() and 7 or 5
end

--- Place and fill the row's face at `x`; returns the room it takes (0 with
--- Mob Faces off).
function ZoneBoardUI:Face(row, entry, x)
    local faces = ns.MobFaces
    if not faces then return 0 end
    local face = faces:Fill(row, entry and entry.name)
    if not face:IsShown() then return 0 end
    face:ClearAllPoints()
    face:SetPoint("LEFT", x, 0)
    return faces.SIZE + 4
end

--- The room a row's name has between `left` and the parts on its right:
--- the yards or worth, the eye while shown, and `extra` (the kill ring).
function ZoneBoardUI:NameRoom(row, left, extra)
    local eye = ZoneBoardUI.EyesOn() and row.data ~= nil
    local right = (eye and self.EYE + 8 or 6) + (eye and self.RIGHT_W_EYE or self.RIGHT_W)
    return self.WIDTH - self.PAD * 2 - left - right - (extra or 0) - 6
end

--- Place the name from `left` to just short of `edge`. A name too long for
--- one line wraps to two, centred in the row, and the place line under it
--- steps aside (row.long). Never cut short with "...".
function ZoneBoardUI:PlaceName(row, text, left, edge, extra)
    local long = Theme.TextWidth("small", text) > self:NameRoom(row, left, extra)
    row.long = long
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", left, -(long and math.max(2, self:NameTop() - 3) or self:NameTop()))
    row.name:SetPoint("RIGHT", edge, "LEFT", -6, 0)
    row.name:SetText(text)
end

function ZoneBoardUI:FillFinish(row, entry, role, sameCamp)
    row.data = entry
    row.finishRow = true
    row.role, row.sameCamp = role, sameCamp
    row.rank:SetText(entry.minLevel and entry.minLevel >= 0 and tostring(entry.minLevel) or "")
    local lead = self:Face(row, entry, 4)
    row.rank:ClearAllPoints()
    row.rank:SetPoint("LEFT", 2 + lead, 0)
    row.rank:SetShown(role ~= "target")
    row.pointer:SetShown(role == "target")
    ZoneBoardUI.Paint(row.rank, Board().LevelColor(entry))
    row.icon:Hide()
    row.mystery:Hide()
    local text = role == "then" and L.Format("Then: %s", entry.name) or entry.name
    self:PlaceName(row, text, 32 + lead, row.ring, self.KILL_RING + 4)
    ZoneBoardUI.Paint(row.name, entry.done and "good" or "text")
    self:FillProgress(row, entry)
    row.ring:Show()
    row.right:SetText(entry.yards and ns.Arrow.Yards(entry.yards) or "")
    ZoneBoardUI.Paint(row.right, "muted")
    self:FillEye(row)
end

--- The parts a kill moves: the bar, the count, ALMOST.
function ZoneBoardUI:FillProgress(row, entry)
    local need = ns.Tracker.MIN_KILLS
    row.ring:SetKills(math.min(entry.kills or 0, need))
    -- A long name wraps to two lines and takes the place line's room.
    local almost = not row.long and not entry.done and (entry.kills or 0) >= Board().ALMOST
    row.tag:SetShown(almost)
    row.sub:SetShown(not row.long)
    -- The place is on the row's hover now; only "Same camp" stays.
    row.sub:SetText(almost and "" or (row.sameCamp and L["Same camp"]) or "")
    if almost then
        row.tag:ClearAllPoints()
        row.tag:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.sub:SetText("")
    end
end

function ZoneBoardUI:FillBest(row, item, rank)
    local entry = item.entry or item
    row.data = entry
    row.finishRow = nil
    row.role, row.sameCamp = nil, nil
    row.rank:Show()
    row.pointer:Hide()
    row.ring:Hide()
    row.tag:Hide()
    row.rank:ClearAllPoints()
    row.rank:SetPoint("LEFT", 2, 0)
    -- With faces on, the face takes the drop icon's place.
    local faced = self:Face(row, entry, 30) > 0
    self:PlaceName(row, entry.name, faced and 30 + ns.MobFaces.SIZE + 4 or 56, row.right, 0)
    row.sub:SetShown(not row.long)
    row.sub:ClearAllPoints()
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.sub:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    if item.entry then
        row.mystery:Hide()
        row.icon:SetShown(not faced)
        Theme.SetItemIcon(row.icon, item.bestID)
        row.rank:SetText(rank == 1 and ns.TrackerUI.CROWN or tostring(rank))
        ZoneBoardUI.Paint(row.rank, rank == 1 and "accentHi" or "muted")
        row.name:SetText(entry.name)
        ZoneBoardUI.Paint(row.name, rank == 1 and "accentHi" or "text")
        local sub = Where(entry)
        if rank == 1 and item.best then
            sub = L.Format("%s. Best drop: %s", sub, Util.ColorItem(item.best, item.bestID))
        end
        row.sub:SetText(sub)
        row.right:SetText(ns.Value.Coins(item.value))
    else
        row.icon:Hide()
        row.mystery:SetShown(not faced)
        row.rank:SetText("")
        row.name:SetText(entry.name)
        ZoneBoardUI.Paint(row.name, "muted")
        local need = math.max(0, ns.Tracker.MIN_KILLS - (entry.kills or 0))
        row.sub:SetText(L.Format("%d more kills to find out", need))
        row.right:SetText("???")
        ZoneBoardUI.Paint(row.right, "muted")
    end
    self:FillEye(row)
end

--- The rows for the tab showing, in order: FINISH entries, or BEST's ranked
--- then mysteries.
function ZoneBoardUI:Data(tab, list)
    local board = Board()
    if tab == "best" then
        local best = board:Best(list)
        local data = {}
        for rank, item in ipairs(best.ranked) do data[#data + 1] = { item = item, rank = rank } end
        for _, entry in ipairs(best.mysteries) do data[#data + 1] = { item = entry } end
        return data, best
    end
    local rows, unlocked, total = board:Rows(list)
    if not Fighting() or not self.order then
        board.Order(rows, board.Position())
    end
    self.order = rows
    local target, after = self:HuntPair(list)
    local data = {}
    if target then data[#data + 1] = { item = target, role = "target" } end
    if after then
        local same = after.location and target and after.location == target.location
        data[#data + 1] = { item = after, role = "then", sameCamp = same and true or nil }
    end
    for _, entry in ipairs(rows) do
        if entry ~= target and entry ~= after then data[#data + 1] = { item = entry } end
    end
    return data, nil, unlocked, total
end

--- The mob hunted and the one after it, while a hunt runs in `list`'s zone.
function ZoneBoardUI:HuntPair(list)
    local board = Board()
    if not (list and board:Hunting() and board.hunt.zone == list.zone) then
        self.target, self.after = nil, nil
        return nil, nil
    end
    local target = board:Target()
    local after = target and board:After(board:Queue(board.Position())) or nil
    self.target, self.after = target, after
    return target, after
end

--- The name picked on a tab, else the first row's.
function ZoneBoardUI:Picked(data)
    local tab = Board().Tab()
    local name = self.picks[tab]
    for _, d in ipairs(data or self.data or {}) do
        local entry = d.item.entry or d.item
        if entry.name == name then return entry end
    end
    local first = data and data[1] or (self.data or {})[1]
    return first and (first.item.entry or first.item) or nil
end

function ZoneBoardUI:Pick(name)
    local was = self.picks[Board().Tab()]
    self.picks[Board().Tab()] = name
    -- To or from the hunted mob: its buttons change, so redraw.
    if self.target and was ~= name and (was == self.target.name or name == self.target.name) then
        self:Draw()
        return
    end
    for _, row in ipairs(self.rows) do
        row.picked = row:IsShown() and row.data and row.data.name == name or nil
        ZoneBoardUI.Stripe(row)
    end
end

function ZoneBoardUI:Draw()
    local frame = self.frame
    if not frame or not frame:IsShown() then return end
    local board = Board()
    local tab = board.Tab()
    if self.tabs.selected ~= tab then self.tabs:Select(tab) end
    -- Borderless: Select put the tab boxes and gold line back.
    if self.tabsBare then self:PaintTabs() end
    local zone = board.Here()
    local list = zone and board:List(zone)
    local plate = self.trim and self.trim.plate
    if ns.FoldWindow and ns.FoldWindow.IsFolded and ns.FoldWindow:IsFolded(frame) then
        -- Folded: the title is all that shows.
        local target = board:Hunting() and board:Target() or nil
        if plate and plate.SetTitle then plate:SetTitle(ZoneBoardUI.FoldTitle(zone, target)) end
        ns.FoldWindow:Refresh(frame)
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
        return
    end
    if plate and plate.SetTitle then plate:SetTitle(ZoneBoardUI.Title(zone)) end

    local pad, y = self.PAD, self.PAD + 34
    local data, best, unlocked, total = {}, nil, 0, 0
    self.target, self.after = nil, nil
    if list and list.ready then
        data, best, unlocked, total = self:Data(tab, list)
    end
    self.data = data
    local finish = tab == "finish"
    -- A new mob hunted: the pick follows it to the top.
    local target = finish and self.target or nil
    if target and self.following ~= target.name then
        self.following = target.name
        self.picks.finish = target.name
        self.offset = 0
    elseif not (board:Hunting()) then
        self.following = nil
    end

    local open = self.IsOpen()
    local picked = self:Picked(data)
    -- The hunted mob picked: Next Mob and Stop where Take Me There and
    -- Skip sit.
    local onTarget = target ~= nil and picked ~= nil and picked.name == target.name
    local first = onTarget and self.nextMob or self.go
    local second = onTarget and self.stop or finish and self.skip or self.save
    self.go:SetShown(not onTarget)
    self.nextMob:SetShown(onTarget)
    self.stop:SetShown(onTarget)
    self.skip:SetShown(finish and not onTarget)
    self.save:SetShown(not finish)
    if onTarget then
        self.nextMob:SetEnabled(self.after ~= nil)
    else
        self.go:SetEnabled(picked ~= nil and (finish and not picked.done or not finish))
    end
    second:SetEnabled(onTarget or picked ~= nil)

    self.head:SetShown(finish)
    self.ticks:SetShown(finish and open)
    if finish then
        self.head:ClearAllPoints()
        self.head:SetPoint("TOPLEFT", pad, -pad - 34)
        self.head:SetPoint("TOPRIGHT", -pad, -pad - 34)
        self.ring:SetShare(unlocked, total)
        local line1, line2 = ZoneBoardUI.HeadLines(unlocked, total)
        self.headline:SetText(line1)
        self.headsub:SetText(line2)
        local headH = self:LayHead()
        self.head:SetHeight(headH)
        y = y + headH
        if open then
            self.ticks:ClearAllPoints()
            self.ticks:SetPoint("TOPLEFT", pad, -y)
            self.ticks:SetPoint("TOPRIGHT", -pad, -y)
            self.near:SetChecked(board.NearFirst())
            self.showDone:SetChecked(board.ShowDone())
            y = y + self.TICK_H + 2
        end
    end

    local shown = math.min(self:RowsShown(), #data)
    self.offset = math.max(0, math.min(self.offset or 0, #data - shown))
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", pad, -y)
    self.body:SetPoint("TOPRIGHT", -pad, -y)
    local rowH = self:RowH()
    local bodyH = math.max(shown, 1) * rowH
    self.body:SetHeight(bodyH)
    for index, row in ipairs(self.rows) do
        row.index = index
        local d = data[index + self.offset]
        if d and index <= shown then
            row:ClearAllPoints()
            row:SetHeight(rowH)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * rowH)
            row:SetPoint("TOPRIGHT", 0, -(index - 1) * rowH)
            if finish then self:FillFinish(row, d.item, d.role, d.sameCamp) else self:FillBest(row, d.item, d.rank) end
            row.picked = picked and row.data and row.data.name == picked.name or nil
            ZoneBoardUI.Stripe(row)
            row:Show()
        else
            row.data = nil
            row:Hide()
        end
    end

    -- A new best here: its row slides up from the foot of the list into
    -- first place, the way the top 15 shuffles.
    if not finish and self.shuffle then
        local name = self.shuffle
        self.shuffle = nil
        for index, row in ipairs(self.rows) do
            if row:IsShown() and row.data and row.data.name == name and index < shown and ns.Motion then
                local to, from = -(index - 1) * rowH, -(shown - 1) * rowH
                ns.Motion:Run(row, "shuffle", 0.6, function(p)
                    local at = from + (to - from) * p
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", 0, at)
                    row:SetPoint("TOPRIGHT", 0, at)
                end, { ease = ns.Motion.EaseOutBack })
            end
        end
    end

    local empty
    if not zone then empty = L["Nothing to hunt here."]
    elseif not (list and list.ready) then empty = L["Reading this zone."]
    elseif #data == 0 then empty = finish and total > 0 and L["Every mob here is unlocked."] or L["Nothing to hunt here."] end
    self.empty:SetText(empty or "")
    self.empty:SetShown(empty ~= nil)
    y = y + bodyH + 6

    -- Compact FINISH: the buttons sit on the head. Open, or on BEST (no
    -- head), they take their own line under the rows.
    y = y + self:PlaceButtons(first, second, y, finish and not open)

    self:FillStrip()
    self.foot:SetShown(open)
    self.showAgain.zone = zone
    if not open then
        self.showAgain:Hide()
        frame:SetHeight(y + self.STRIP_H)
    else
        self.foot:ClearAllPoints()
        self.foot:SetPoint("TOPLEFT", pad, -y)
        self.foot:SetWidth(self.WIDTH - pad * 2)
        local footText
        if finish then
            -- Only "6 hidden here. Show Again" stays (2026-12-04).
            footText = ""
        else
            footText = ZoneBoardUI.BestFoot(best and #best.mysteries or 0)
        end
        -- Mobs hidden here: how many, and Show Again to bring them back.
        local hidden = zone and board.SkipCount(zone) or 0
        self.showAgain:SetShown(hidden > 0)
        if hidden > 0 then
            footText = (footText ~= "" and footText .. " " or "") .. L.Format("%d hidden here.", hidden)
            self.showAgain:ClearAllPoints()
            self.showAgain:SetPoint("TOPRIGHT", -pad, -y)
            self.foot:SetWidth(self.WIDTH - pad * 2 - self.showAgain.width - 8)
        end
        self.foot:SetText(footText)
        local footH = math.max(14, math.ceil(self.foot:GetStringHeight() or 0))
        frame:SetHeight(y + footH + pad + self.STRIP_H)
    end
    self.ticksSince = 0
    -- The row under the click-to-target button may show another mob now.
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
end

--- A kill moved one mob's count: only its row changes.
function ZoneBoardUI:Killed(entry)
    if not (self.frame and self.frame:IsShown()) then return end
    if ns.FoldWindow and ns.FoldWindow.IsFolded and ns.FoldWindow:IsFolded(self.frame) then
        local target = Board():Hunting() and Board():Target() or nil
        if target and target.name == entry.name then self:Draw() end
        return
    end
    for _, row in ipairs(self.rows) do
        if row:IsShown() and row.data and row.data.name == entry.name then
            if Board().Tab() == "finish" then
                self:FillProgress(row, entry)
                self:FillEye(row) -- a first spot brightens it
            elseif not entry.done then
                self:FillBest(row, entry)
            end
        end
    end
end

--- Once a second while it shows: the yards on the rows on screen, and a
--- re-sort by distance every RESORT seconds, never in a fight.
function ZoneBoardUI:Tick()
    if not (self.frame and self.frame:IsShown()) then return end
    -- Faces still waiting on the client ask again (never while folded).
    if ns.MobFaces and not (ns.FoldWindow and ns.FoldWindow.IsFolded and ns.FoldWindow:IsFolded(self.frame)) then
        ns.MobFaces:Tick(self.rows, self.frame)
    end
    if Board().Tab() ~= "finish" then return end
    local board = Board()
    local here = board.Position()
    for _, row in ipairs(self.rows) do
        if row:IsShown() and row.data then
            row.data.yards = board.Yards(row.data, here)
            row.right:SetText(row.data.yards and ns.Arrow.Yards(row.data.yards) or "")
        end
    end
    self.ticksSince = (self.ticksSince or 0) + 1
    if self.ticksSince >= self.RESORT and board.NearFirst() and not Fighting() and self.order then
        self.ticksSince = 0
        local before = {}
        for i, entry in ipairs(self.order) do before[i] = entry.name end
        board.Order(self.order, here)
        for i, entry in ipairs(self.order) do
            if before[i] ~= entry.name then self:Draw(); return end
        end
    end
end

function ZoneBoardUI:Scroll(by)
    local data = self.data or {}
    local most = math.max(0, #data - self:RowsShown())
    local offset = math.max(0, math.min(most, (self.offset or 0) + by))
    if offset ~= self.offset then
        self.offset = offset
        self:Draw()
    end
end

--------------------------------------------------------------------------------
-- Buttons
--------------------------------------------------------------------------------

--- Take Me There: on FINISH a hunt; on BEST the arrow to that mob's camp.
function ZoneBoardUI:Go()
    local entry = self:Picked()
    if not entry then return end
    local board = Board()
    if board.Tab() == "finish" then
        board:StartHunt(entry.name)
    else
        local camp = board:Camp(entry)
        if camp and ns.Arrow then ns.Arrow:Grind(camp) end
    end
end

--- "Show Again" in the foot: a gold word with a line under it, that brings
--- back every mob hidden in this zone.
function ZoneBoardUI.ShowAgainLink(parent)
    local link = CreateFrame("Button", nil, parent)
    link.label = Theme.CreateLabel(link, "tiny", "accent", "LEFT")
    link.label:SetPoint("TOPLEFT")
    link.label:SetText(L["Show Again"])
    link.line = link:CreateTexture(nil, "ARTWORK")
    link.line:SetColorTexture(Theme.Unpack("accent"))
    link.line:SetHeight(1)
    link.line:SetPoint("TOPLEFT", link.label, "BOTTOMLEFT", 0, -1)
    link.line:SetPoint("TOPRIGHT", link.label, "BOTTOMRIGHT", 0, -1)
    local ok, drawn = pcall(link.label.GetStringWidth, link.label)
    link.width = math.max(ok and type(drawn) == "number" and math.ceil(drawn) or 0,
        Theme.TextWidth("tiny", L["Show Again"]) or 0) + 2
    link:SetSize(link.width, 14)
    link:SetScript("OnEnter", function(self)
        self.label:SetTextColor(Theme.Unpack("accentHi"))
        self.line:SetColorTexture(Theme.Unpack("accentHi"))
    end)
    link:SetScript("OnLeave", function(self)
        self.label:SetTextColor(Theme.Unpack("accent"))
        self.line:SetColorTexture(Theme.Unpack("accent"))
    end)
    link:SetScript("OnClick", function(self)
        if self.zone then Board():Unskip(self.zone) end
    end)
    link:Hide()
    return link
end

--- Right-click on a row: what a click does first, then Hide from Zone Board.
function ZoneBoardUI:RowMenu(data)
    local name = data and data.name
    if not (ns.HideMenu and name) then return false end
    local zone = data.zone or Board().Here()
    return ns.HideMenu:Open({
        { kind = "action", text = L["Take Me There"], run = function()
            ZoneBoardUI:Pick(name)
            ZoneBoardUI:Go()
        end },
        { kind = "action", text = L["Hide from Zone Board"], run = function()
            ZoneBoardUI:HideMob(zone, name)
        end },
    })
end

--- Hide one mob from this zone's board (the Skip list, this zone only) and
--- say in chat how to bring it back.
function ZoneBoardUI:HideMob(zone, name)
    if type(zone) ~= "string" or type(name) ~= "string" then return end
    Board():Skip(zone, name)
    ns.Print(L.Format("%s is off the Zone Board here. Show Again at the bottom of the board brings it back.",
        Util.Colored("accent", name)))
end

function ZoneBoardUI:SkipPicked()
    local entry = self:Picked()
    if entry then Board():Skip(entry.zone, entry.name) end
end

--- Save Farm: the Saved Farms box, a kills farm of that mob here.
function ZoneBoardUI:SavePicked()
    local entry = self:Picked()
    if not (entry and ns.SavedFarmsUI) then return end
    ns.SavedFarmsUI:OpenBox({
        name = entry.name, mob = entry.name, zone = entry.zone, how = "kills",
        amount = ns.SavedFarms and ns.SavedFarms.DEFAULT_AMOUNT,
    })
end

--------------------------------------------------------------------------------
-- Showing
--------------------------------------------------------------------------------

function ZoneBoardUI:Shown()
    return self.frame and self.frame:IsShown() and true or false
end

function ZoneBoardUI:Show()
    if not Board().IsOn() then return false end
    self:Build()
    self.frame:Show()
    if Board().Freshen then Board():Freshen() end
    Board():List()
    self:Draw()
    return true
end

function ZoneBoardUI:Hide()
    if self.frame then self.frame:Hide() end
end

function ZoneBoardUI:Toggle()
    if self:Shown() then self:Hide() else self:Show() end
end

--- Redraw when something moved; hide when Zone Board was unticked.
function ZoneBoardUI:Refresh()
    if not Board().IsOn() then self:Hide(); return end
    if self:Shown() then self:Draw() end
end

function ZoneBoardUI:ResetPlace()
    if ns.db then ns.db.zoneBoardScale = nil end
    if ns.db and type(ns.db.windowSpots) == "table" then ns.db.windowSpots[self.SPOT_KEY] = nil end
    local frame = self.frame
    if frame then
        Widgets.ApplySize(frame, 100)
        frame:ClearAllPoints()
        local home = self.HOME
        frame:SetPoint(home[1], UIParent, home[2], home[3], home[4])
    end
end

function ZoneBoardUI:Watch(on)
    if self.ticker then
        pcall(self.ticker.Cancel, self.ticker)
        self.ticker = nil
    end
    if on and type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        self.ticker = C_Timer.NewTicker(self.LOOK, function() ZoneBoardUI:Tick() end)
    end
end

function ZoneBoardUI:OnEnable()
    if ns.SharedWindow and ns.SharedWindow.AddSpotReset then
        pcall(ns.SharedWindow.AddSpotReset, self.SPOT_KEY, function() ZoneBoardUI:ResetPlace() end)
    end
end

-- Kept folded through a /reload, its round button opens it (UI/FoldWindow.lua).
if ns.FoldWindow and ns.FoldWindow.Opener then
    ns.FoldWindow:Opener("ZoneBoard", { open = function() ZoneBoardUI:Show() end })
end

-- Blackthornes Farmer -- UI/LevelUpView.lua
-- The Grind tab's Level Up view (Logic/LevelUp.lua; the owner said build
-- it, 2026-12-05, from mockups whose words he approved).
--
-- One bold thing on top, the lead line: the mob's face, "Kill Now:" or
-- "Move On:", its name and levels; on the right its kills with a bar (still
-- measuring) or Per Kill (measured), how far, and two buttons: Show the Way
-- or Forget Arrow, and Skip (Stay Here while it says Move On). Under it the
-- zone's mobs in your band in the Rankings look: a medal on the top three
-- measured, MOB, LEVEL, KILLS, PER KILL, WHERE and DISTANCE, every heading
-- sorting (`levelUpSort`).
--
-- A left-click on a mob targets it, skulls and pings it (the Zone Board's
-- click to target, UI/ZoneBoardTarget.lua, with its switches); a
-- right-click opens Take Me There, Skip and Show Skipped.
--
-- Drawn over the Grind tab's list the way UI/RaresView.lua is, only while
-- it shows. The rows are filled again only when the view's stamp moved; a
-- once a second look while shown updates the yards and the faces.
--
-- The lead line's pieces are made by LevelUpView.MakeLead and filled by
-- FillLead, which the mini panel (UI/LevelUpMini.lua) shares.

local _, ns = ...
local L = ns.L

local LevelUpView = ns.NewModule("LevelUpView")

local Theme = ns.Theme
local Widgets = ns.Widgets
local Util = ns.Util

LevelUpView.LEAD_H = 64
LevelUpView.HEADING_H = 20
LevelUpView.ROW_H = 30
LevelUpView.FACE_SCALE = 1.7   -- the lead line's face, from the rows' size
LevelUpView.BIG_FACE_SCALE = 1.6  -- the mini panel's lead face, shown alone
LevelUpView.BIG_NAME_LEFT = 70    -- where its words start, clear of that face
LevelUpView.LOOK = 1           -- seconds between looks while shown
LevelUpView.BAR_W = 70

local MEDALS = {
    { 1.00, 0.82, 0.30 },
    { 0.78, 0.80, 0.84 },
    { 0.80, 0.52, 0.30 },
}

local function LU() return ns.LevelUp end

local function ButtonWidth(...)
    local width = 0
    for _, text in ipairs({ ... }) do
        local ok, w = pcall(Theme.TextWidth, "small", text)
        width = math.max(width, math.ceil(ok and tonumber(w) or 60))
    end
    return width + 26
end

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

function LevelUpView.LevelText(row)
    local low, high = tonumber(row and row.minLevel), tonumber(row and row.maxLevel)
    if not low then return "" end
    if high and high ~= low then return ("%d-%d"):format(low, high) end
    return tostring(low)
end

function LevelUpView.KillsText(row)
    return ("%d/%d"):format(math.min(row.kills or 0, ns.Tracker.MIN_KILLS), ns.Tracker.MIN_KILLS)
end

function LevelUpView.YardsText(row)
    if not (row and row.yards and ns.Arrow) then return row and row.away and "--" or "" end
    return ns.Arrow.Yards(row.yards)
end

--- A guess carries a "~", as on Rankings.
local function Guess(text, guessed)
    return guessed and ("~" .. text) or text
end

function LevelUpView.PerKillText(row)
    if not (row and row.perKill) then return "--" end
    return Guess(ns.Coins.Text(row.perKill), row.perKillGuess)
end

--- Kill Time: yours from 5 fights, else a guess.
function LevelUpView.KillTimeText(row)
    local KillTime = ns.KillTime
    if not (row and KillTime) then return "--" end
    if row.killTime then return KillTime.Text(row.killTime) end
    if row.killTimeGuess then return Guess(KillTime.Text(row.killTimeGuess), true) end
    return "--"
end

--- XP a kill: "285".
function LevelUpView.XPKillText(row)
    if not (row and row.xpKill and ns.XP) then return "--" end
    return Guess(ns.XP.Comma(row.xpKill), row.xpGuess)
end

--- Gold or XP an hour, as the style ranks: "31g 05s" or "26,700 XP".
function LevelUpView.HourText(row, style)
    if not row then return "--" end
    if style == "xp" then
        if not (row.xpHour and ns.XP) then return "--" end
        return Guess(L.Format("%s XP", ns.XP.Comma(row.xpHour)), row.hourGuess)
    end
    if not row.perHour then return "--" end
    return Guess(ns.Coins.Text(row.perHour), row.hourGuess)
end

--- The number a style shows for a row on the mini panel and the lead
--- line, and whether it is soft (a guess, or still measuring).
function LevelUpView.StyleValue(row, style)
    if style == "gold" or style == "xp" then
        return LevelUpView.HourText(row, style), row.hourGuess or row.value == nil
    end
    if style == "easy" then return LevelUpView.KillTimeText(row), row.killTime == nil end
    if style == "goldkill" then return LevelUpView.PerKillText(row), row.perKillGuess or row.value == nil end
    if row.measured then return LevelUpView.PerKillText(row), false end
    return LevelUpView.KillsText(row), true
end

--- The grind styles for the "Grind Style:" menus, each with its hover.
function LevelUpView.StyleOptions()
    return {
        { value = "newmobs", text = L["New Mobs First"], tip = L["Learns each new mob first, then sends you to the best one."] },
        { value = "gold", text = L["Gold Per Hour"], tip = L["Sends you to the mob that earns the most gold in an hour."] },
        { value = "goldkill", text = L["Gold Per Kill"], tip = L["Sends you to the mob worth the most gold a kill."] },
        { value = "xp", text = L["Fastest Leveling"], tip = L["Sends you to the mob that gives the most XP in an hour."] },
        { value = "easy", text = L["Easy Kills"], tip = L["Sends you to mobs at or below your level that die fast."] },
    }
end

--- A "Grind Style:" menu; both set the same choice.
function LevelUpView.StyleMenu(parent, width)
    local menu = Widgets.CreateDropdown(parent, LevelUpView.StyleOptions(), function(value)
        LU():SetStyle(value)
    end, { width = width or LevelUpView.StyleMenuWidth(), glass = true })
    menu:SetValue(LU().Style())
    return menu
end

--- Wide enough for the longest style's name.
function LevelUpView.StyleMenuWidth()
    local widest = 0
    for _, option in ipairs(LevelUpView.StyleOptions()) do
        local ok, w = pcall(Theme.TextWidth, "small", option.text)
        widest = math.max(widest, math.ceil(ok and tonumber(w) or 90))
    end
    return widest + 30
end

--- The top row of the Grind tab: "Zone: Stranglethorn Vale  Levels: 45 to 50".
function LevelUpView.TopLine(view)
    view = view or {}
    local parts = {}
    if view.zone then
        parts[#parts + 1] = Util.Colored("muted", L["Zone:"]) .. " " .. ns.Spots.Show(view.zone)
    end
    if view.low and view.high then
        parts[#parts + 1] = Util.Colored("muted", L["Levels:"]) .. " "
            .. ("%d %s %d"):format(view.low, L["to"], view.high)
    end
    return table.concat(parts, "     ")
end

--- What the view says with no rows, or nil.
function LevelUpView.EmptyText(view)
    if not view or view.state == "dungeon" then return L["Waits until you leave the dungeon."] end
    if view.state == "empty" then return L["No mobs near your level here."] end
    if view.state == "noprices" then return L["No prices yet. Open the auction house once."] end
    return nil
end

--------------------------------------------------------------------------------
-- Small pieces
--------------------------------------------------------------------------------

--- A thin bar: a dark well and a gold fill.
function LevelUpView.Bar(parent, width, colorKey)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, 4)
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints()
    bar.back:SetColorTexture(Theme.Unpack("border", 0.9))
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    bar.fill:SetColorTexture(Theme.Unpack(colorKey or "accentHi"))
    function bar:SetShare(share)
        share = math.max(0, math.min(1, share or 0))
        self.fill:SetWidth(math.max(0.001, width * share))
        self.fill:SetShown(share > 0)
    end
    return bar
end

--- A medal behind ranks 1 to 3; a grey number after.
function LevelUpView.MakeMedal(parent)
    local medal = CreateFrame("Frame", nil, parent)
    medal:SetSize(16, 14)
    medal.back = medal:CreateTexture(nil, "ARTWORK")
    medal.back:SetAllPoints()
    medal.text = Theme.CreateLabel(medal, "tiny", "muted", "CENTER")
    medal.text:SetPoint("CENTER", 0, 0)
    function medal:SetRank(rank)
        local color = rank and MEDALS[rank]
        if color then
            self.back:SetColorTexture(color[1], color[2], color[3], 0.95)
            self.back:Show()
            Theme.MedalNumber(self.text, true)
        else
            self.back:Hide()
            Theme.MedalNumber(self.text, false)
            self.text:SetTextColor(Theme.Unpack("muted"))
        end
        self.text:SetText(rank and tostring(rank) or "")
    end
    return medal
end

--- The face in a row or the lead line (UI/MobFaces.lua), or nothing.
function LevelUpView.Face(holder, name)
    local faces = ns.MobFaces
    if not faces then return false end
    local face = faces:Fill(holder, name)
    return face:IsShown()
end

--------------------------------------------------------------------------------
-- The lead line (shared with the mini panel)
--------------------------------------------------------------------------------

--- The lead line's frame. `compact` lays it out for the mini panel; `big`
--- (with compact) gives it a bigger face and name, for the mini panel that
--- shows only the lead until Show More (the owner, 2026-12-08).
function LevelUpView.MakeLead(parent, compact, host, big)
    local lead = CreateFrame("Button", nil, parent)
    lead:SetHeight(compact and 50 or LevelUpView.LEAD_H)
    pcall(lead.RegisterForClicks, lead, "LeftButtonUp", "RightButtonUp")
    lead.compact = compact
    big = compact and big and true or false
    lead.stripe = Theme.Fill(lead, "glassActive")
    lead.edge = lead:CreateTexture(nil, "ARTWORK")
    lead.edge:SetPoint("TOPLEFT")
    lead.edge:SetPoint("BOTTOMLEFT")
    lead.edge:SetWidth(3)
    lead.edge:SetColorTexture(Theme.Unpack("accentHi"))

    lead.holder = CreateFrame("Frame", nil, lead)
    lead.holder:SetSize(1, 1)
    lead.holder:SetPoint("LEFT", compact and 12 or 16, 0)
    if ns.MobFaces then
        local face = ns.MobFaces:Make(lead.holder)
        face:SetScale(big and LevelUpView.BIG_FACE_SCALE or (compact and 1.3 or LevelUpView.FACE_SCALE))
        face:SetPoint("LEFT", lead.holder, "LEFT", 0, 0)
    end
    local nameLeft = big and LevelUpView.BIG_NAME_LEFT or (compact and 60 or 80)
    lead.nameLeft = nameLeft

    lead.tag = Theme.CreateLabel(lead, (compact and not big) and "small" or "normal", "accent")
    lead.tag:SetPoint("TOPLEFT", nameLeft, compact and -8 or -12)
    lead.name = Theme.CreateLabel(lead, (compact and not big) and "large" or "title", "text")
    lead.name:SetPoint("TOPLEFT", lead.tag, "BOTTOMLEFT", 0, -3)
    lead.name:SetWordWrap(true)
    lead.levels = Theme.CreateLabel(lead, "small", "muted")
    lead.levels:SetPoint("BOTTOMLEFT", lead.name, "BOTTOMRIGHT", 8, 1)
    -- Go To: the mob to kill first, under the zone's name.
    lead.sub = Theme.CreateLabel(lead, "small", "muted")
    lead.sub:SetPoint("TOPLEFT", lead.name, "BOTTOMLEFT", 0, -2)
    lead.sub:Hide()

    if compact then
        -- One column on the right: kills or Per Kill, a bar, yards.
        lead.value = Theme.CreateLabel(lead, "normal", "text", "RIGHT")
        lead.value:SetPoint("TOPRIGHT", -10, -8)
        lead.bar = LevelUpView.Bar(lead, 60)
        lead.bar:SetPoint("TOPRIGHT", lead.value, "BOTTOMRIGHT", 0, -3)
        lead.yards = Theme.CreateLabel(lead, "small", "muted", "RIGHT")
        lead.yards:SetPoint("BOTTOMRIGHT", -10, 7)
        lead.name:SetPoint("RIGHT", lead, "RIGHT", -84, 0)
    else
        local first = ButtonWidth(L["Forget Arrow"], L["Take Me There"])
        local second = ButtonWidth(L["Skip"], L["Stay Here"])
        lead.first = Widgets.CreateButton(lead, L["Take Me There"], function()
            LevelUpView.FirstButton(lead)
        end, { width = first, height = 24 })
        lead.second = Widgets.CreateButton(lead, L["Skip"], function()
            LevelUpView.SecondButton(lead)
        end, { width = second, height = 24 })
        lead.second:SetPoint("RIGHT", -12, 0)
        lead.first:SetPoint("RIGHT", lead.second, "LEFT", -8, 0)

        lead.distanceKey = Theme.CreateLabel(lead, "small", "muted", "RIGHT")
        lead.distanceKey:SetText(L["Distance:"])
        lead.distanceKey:SetPoint("TOPRIGHT", lead.first, "TOPLEFT", -18, 10)
        lead.yards = Theme.CreateLabel(lead, "large", "text", "RIGHT")
        lead.yards:SetPoint("TOPRIGHT", lead.distanceKey, "BOTTOMRIGHT", 0, -3)
        local distanceW = math.max(70, ButtonWidth(L["Distance:"]))
        lead.statKey = Theme.CreateLabel(lead, "small", "muted", "RIGHT")
        lead.statKey:SetPoint("TOPRIGHT", lead.distanceKey, "TOPRIGHT", -(distanceW + 14), 0)
        lead.value = Theme.CreateLabel(lead, "large", "text", "RIGHT")
        lead.value:SetPoint("TOPRIGHT", lead.statKey, "BOTTOMRIGHT", 0, -3)
        lead.bar = LevelUpView.Bar(lead, LevelUpView.BAR_W)
        lead.bar:SetPoint("TOPRIGHT", lead.value, "BOTTOMRIGHT", 0, -4)
        lead.name:SetPoint("RIGHT", lead.statKey, "LEFT", -90, 0)
    end

    lead:SetScript("OnClick", function(self, button)
        if self.data and button == "RightButton" then LU():RowMenu(self.data) end
    end)
    lead:SetScript("OnEnter", function(self)
        -- A zone on the Go To list has no mob near to target.
        if ns.ZoneBoardTarget and self.data and not self.data.away then ns.ZoneBoardTarget:Arm(self) end
    end)
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Watch(lead, host, true) end
    return lead
end

--- Show the Way, or Forget Arrow once it points.
function LevelUpView.FirstButton(lead)
    local Level = LU()
    if Level.Asked() then
        Level:ForgetArrow()
    elseif lead.data and lead.data.away then
        Level:TakeMeThere(lead.data)
    elseif lead.data then
        Level:ShowWay(lead.data)
    end
end

--- Skip, or Stay Here while it says Move On.
function LevelUpView.SecondButton(lead)
    local Level = LU()
    if lead.mode == "move" then
        Level:StayHere()
    elseif lead.data then
        Level:Skip(lead.data.name, lead.data.zone)
    end
end

--- The buttons' words, as the lead line stands. Returns first, second.
function LevelUpView.ButtonWords(mode)
    local first = LU().Asked() and L["Forget Arrow"] or L["Take Me There"]
    local second = mode == "move" and L["Stay Here"] or L["Skip"]
    return first, second
end

--- Fill the lead line from `view` (Logic/LevelUp.lua's view).
function LevelUpView.FillLead(lead, view)
    local row, mode = view and view.lead, view and view.mode
    lead.data, lead.mode = row, mode
    if not row then
        lead:Hide()
        return false
    end
    lead:Show()
    local faced = LevelUpView.Face(lead.holder, row.name)
    lead.tag:SetPoint("TOPLEFT", faced and lead.nameLeft or 16, lead.compact and -8 or -12)
    lead.yards:SetText(LevelUpView.YardsText(row))
    if rawget(lead, "first") then
        local first, second = LevelUpView.ButtonWords(mode)
        lead.first:SetText(first)
        lead.second:SetText(second)
    end
    if mode == "go" then
        -- Go To: the zone, its levels and the mob to kill first; Mobs: how
        -- many fit there.
        lead.tag:SetText(L["Go To:"])
        lead.name:SetText(ns.Spots.Show(row.zone) or row.zone)
        lead.tag:SetPoint("TOPLEFT", faced and lead.nameLeft or 16, lead.compact and -8 or -6)
        lead.levels:SetText(lead.compact and "" or LevelUpView.LevelText(row))
        lead.sub:SetText(row.name)
        lead.sub:SetShown(not lead.compact)
        lead.bar:Hide()
        lead.value:SetTextColor(Theme.Unpack("text"))
        if rawget(lead, "statKey") then
            lead.statKey:SetText(L["Mobs:"])
            lead.value:SetText(tostring(row.count or 0))
        else
            lead.value:SetText(LevelUpView.LevelText(row))
        end
        return true
    end
    lead.sub:Hide()
    lead.tag:SetText(mode == "move" and L["Move On:"] or L["Kill Now:"])
    lead.name:SetText(row.name)
    lead.levels:SetText(lead.compact and "" or LevelUpView.LevelText(row))
    local style = view.style or "newmobs"
    if style ~= "newmobs" then
        -- The style's number: gold or XP an hour, gold a kill, or Kill Time.
        if rawget(lead, "statKey") then
            lead.statKey:SetText(style == "easy" and L["Kill Time:"]
                or (style == "goldkill" and L["Per Kill:"] or L["Per Hour:"]))
        end
        local text, soft = LevelUpView.StyleValue(row, style)
        lead.value:SetText(text)
        lead.value:SetTextColor(Theme.Unpack(soft and "muted" or "text"))
        lead.bar:Hide()
    elseif row.measured then
        if rawget(lead, "statKey") then lead.statKey:SetText(L["Per Kill:"]) end
        lead.value:SetText(LevelUpView.PerKillText(row))
        lead.value:SetTextColor(Theme.Unpack("text"))
        lead.bar:Hide()
    else
        if rawget(lead, "statKey") then lead.statKey:SetText(L["Kills:"]) end
        lead.value:SetText(LevelUpView.KillsText(row))
        lead.value:SetTextColor(Theme.Unpack("text"))
        lead.bar:SetShare((row.kills or 0) / ns.Tracker.MIN_KILLS)
        lead.bar:Show()
    end
    return true
end

--------------------------------------------------------------------------------
-- The view
--------------------------------------------------------------------------------

LevelUpView.COLUMNS = { "mob", "level", "kills", "killtime", "perkill", "xpkill", "perhour", "xphour", "where", "distance" }
-- Each grind style's columns (the owner said "Build all four", 2026-12-07).
LevelUpView.STYLE_COLUMNS = {
    newmobs = { "mob", "level", "kills", "perkill", "where", "distance" },
    gold = { "mob", "level", "kills", "killtime", "perkill", "perhour", "where", "distance" },
    goldkill = { "mob", "level", "kills", "perkill", "where", "distance" },
    xp = { "mob", "level", "kills", "killtime", "xpkill", "xphour", "where", "distance" },
    easy = { "mob", "level", "kills", "killtime", "where", "distance" },
}
LevelUpView.HEADINGS = {
    mob = "MOB", level = "LEVEL", kills = "KILLS", perkill = "PER KILL", where = "WHERE", distance = "DISTANCE",
    killtime = "KILL TIME", perhour = "PER HOUR", xpkill = "XP PER KILL", xphour = "XP PER HOUR",
}
-- Read through L at Build: L["KILL TIME"], L["PER HOUR"], L["XP PER KILL"], L["XP PER HOUR"].
LevelUpView.RIGHT = { perkill = true, distance = true, killtime = true, perhour = true, xpkill = true, xphour = true }
-- The columns between LEVEL and WHERE, each with the room after it.
LevelUpView.WIDTHS = { kills = 150, killtime = 84, perkill = 120, xpkill = 100, perhour = 160, xphour = 160 }
LevelUpView.HOUR_BAR_W = 40
LevelUpView.STARTS_LOW = { mob = true, level = true, where = true, distance = true }

local function Style() return LU().Style() end

--- Is `key` one of `style`'s columns?
function LevelUpView.HasColumn(style, key)
    for _, each in ipairs(LevelUpView.STYLE_COLUMNS[style or "newmobs"] or LevelUpView.STYLE_COLUMNS.newmobs) do
        if each == key then return true end
    end
    return false
end

--- The sort the headings ask for in `style`: key and ascending. A saved
--- sort on a column the style lacks reads as the style's own order (nil).
--- New Mobs First's own order is nearest first while a mob is still to
--- measure, then best Per Kill first (UsualFor).
function LevelUpView.SortFor(style)
    local saved = ns.db and ns.db.levelUpSort
    style = style or "newmobs"
    if type(saved) ~= "table" or not saved.key then return nil, false end
    if not LevelUpView.HasColumn(style, saved.key) then return nil, false end
    return saved.key, saved.ascending and true or false
end

--- The column New Mobs First's own order follows at the top of the list,
--- and whether lowest first. Nil for the other styles.
function LevelUpView.UsualFor(style, rows)
    if (style or "newmobs") ~= "newmobs" then return nil, false end
    local first = rows and rows[1]
    if first and first.measured then return "perkill", false end
    return "distance", true
end

-- Go To's zone list (Logic/LevelUp.lua's view.zones).
LevelUpView.ZONE_COLUMNS = { "zone", "level", "mobs", "killfirst", "distance" }
LevelUpView.ZONE_HEADINGS = {
    zone = "ZONE", level = "LEVEL", mobs = "MOBS", killfirst = "KILL FIRST", distance = "DISTANCE",
}
LevelUpView.ZONE_STARTS_LOW = { zone = true, level = true, killfirst = true, distance = true }
LevelUpView.zoneSort = { key = "distance", ascending = true }   -- this session

--- The host click to target hands its clicks to.
LevelUpView.host = {
    Pick = function(_, name) LevelUpView:Pick(name) end,
    Go = function() LevelUpView:Go() end,
    RowMenu = function(_, data) LU():RowMenu(data) end,
    RowPlace = function(row) return row and row.data and row.data.location or nil end,
    Wheel = function(delta)
        local list = LevelUpView.list
        local wheel = list and list:GetScript("OnMouseWheel")
        if wheel then wheel(list, delta) end
    end,
}

--- Click to target lays its button over the row under the mouse, so the
--- row loses the mouse to it: the row is lit by `hover` instead (true
--- while the mouse is on the button). The lead line has no row light and
--- is left as it is.
function LevelUpView.host.Stripe(row)
    if type(row) ~= "table" or type(row.highlight) ~= "table" then return end
    local value = row.hover == true and 1 or 0
    ns.Motion:Stop(row, "hover")
    ns.Motion:SetValue(row, "hover", value)
    Widgets.SetRowLight(row, value)
end

function LevelUpView:Pick(name)
    self.picked = name
    if self.list then self.list:Refresh() end
end

--- Double-click: Take Me There on the picked mob.
function LevelUpView:Go()
    local view = LU().kept
    for _, row in ipairs(view and view.zones or {}) do
        if row.zone == self.picked then LU():TakeMeThere(row) return end
    end
    for _, row in ipairs(view and view.rows or {}) do
        if row.name == self.picked then LU():TakeMeThere(row) return end
    end
end

function LevelUpView:Build(panel)
    if self.frame then return self.frame end
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetPoint("TOPLEFT", 6, -6)
    frame:SetPoint("BOTTOMRIGHT", -6, 6)
    frame:Hide()
    self.frame = frame
    self.host.frame = frame

    local lead = LevelUpView.MakeLead(frame, false, self.host)
    lead:SetPoint("TOPLEFT", 0, 0)
    lead:SetPoint("TOPRIGHT", 0, 0)
    self.lead = lead

    local headings = CreateFrame("Frame", nil, frame)
    headings:SetPoint("TOPLEFT", lead, "BOTTOMLEFT", 0, -2)
    headings:SetPoint("TOPRIGHT", lead, "BOTTOMRIGHT", 0, -2)
    headings:SetHeight(self.HEADING_H)
    self.headings = headings
    self.headingLabels = {}
    for _, key in ipairs(self.COLUMNS) do
        local justify = self.RIGHT[key] and "RIGHT" or "LEFT"
        local label = Theme.CreateLabel(headings, "tiny", "heading", justify)
        label:SetText(L[self.HEADINGS[key]])
        label:SetHeight(self.HEADING_H)
        self.headingLabels[key] = label
    end
    local saved = type(ns.db.levelUpSort) == "table" and ns.db.levelUpSort or nil
    self.sorter = Widgets.SortableHeadings(self.headingLabels, {
        mob = L["Sort by mob name, A to Z."],
        level = L["Sort by level, lowest first."],
        kills = L["Sort by kills, most first."],
        perkill = L["Sort by what a kill is worth, best first."],
        where = L["Sort by where it is, A to Z."],
        distance = L["Sort by distance, nearest first."],
    }, function(key, ascending)
        ns.db.levelUpSort = key and { key = key, ascending = ascending } or nil
        LevelUpView:Draw()
    end, { startsLow = self.STARTS_LOW, key = saved and saved.key,
        ascending = saved and saved.ascending,
        usual = function()
            return LevelUpView.UsualFor(Style(), LevelUpView.viewShown and LevelUpView.viewShown.rows)
        end })

    -- Go To's headings, in the same spot.
    local zoneHeadings = CreateFrame("Frame", nil, frame)
    zoneHeadings:SetPoint("TOPLEFT", lead, "BOTTOMLEFT", 0, -2)
    zoneHeadings:SetPoint("TOPRIGHT", lead, "BOTTOMRIGHT", 0, -2)
    zoneHeadings:SetHeight(self.HEADING_H)
    zoneHeadings:Hide()
    self.zoneHeadings = zoneHeadings
    self.zoneLabels = {}
    for _, key in ipairs(self.ZONE_COLUMNS) do
        local label = Theme.CreateLabel(zoneHeadings, "tiny", "heading", key == "distance" and "RIGHT" or "LEFT")
        label:SetText(L[self.ZONE_HEADINGS[key]])
        label:SetHeight(self.HEADING_H)
        self.zoneLabels[key] = label
    end
    self.zoneSorter = Widgets.SortableHeadings(self.zoneLabels, {
        zone = L["Sort by name, A to Z."],
        level = L["Sort by level, lowest first."],
        killfirst = L["Sort by mob name, A to Z."],
        distance = L["Sort by distance, nearest first."],
    }, function(key, ascending)
        LevelUpView.zoneSort = { key = key or "distance", ascending = key == nil or ascending }
        LevelUpView:Draw()
    end, { startsLow = self.ZONE_STARTS_LOW, key = "distance", ascending = true })

    local list = Widgets.CreateRowList(frame, {
        rowHeight = self.ROW_H,
        createRow = function(row) LevelUpView:CreateRow(row) end,
        updateRow = function(row, data) LevelUpView:FillRow(row, data) end,
        onClick = function(data, button)
            if button == "RightButton" then
                LU():RowMenu(data)
            else
                LevelUpView:Pick(data.away and data.zone or data.name)
            end
        end,
        onEnter = function(row)
            if ns.ZoneBoardTarget and not (row.data and row.data.away) then ns.ZoneBoardTarget:Arm(row) end
        end,
    })
    list:SetPoint("TOPLEFT", headings, "BOTTOMLEFT", 0, -2)
    list:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    self.list = list

    local empty = Theme.CreateLabel(frame, "normal", "text", "CENTER")
    empty:SetPoint("TOPLEFT", 8, -40)
    empty:SetPoint("TOPRIGHT", -8, -40)
    empty:SetWordWrap(true)
    empty:Hide()
    self.empty = empty

    -- Where "Kill Now:" will be, until the mobs are laid out.
    local bar = Widgets.CreateLoadingBar(frame, LevelUpView.Share)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    self.loading = bar

    local since = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        since = since + (elapsed or 0)
        if since < LevelUpView.LOOK then return end
        since = 0
        LevelUpView:Look()
    end)
    frame:SetScript("OnHide", function()
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Disarm() end
    end)
    return frame
end

--- Column spots across `width`: { key = { x, w } }.
function LevelUpView.Columns(width, style)
    width = math.max(600, width or 900)
    local cols = {}
    cols.rank = { x = 4, w = 22 }
    cols.face = { x = 30, w = 32 }
    local nameX = 66
    local keys = LevelUpView.STYLE_COLUMNS[style or "newmobs"] or LevelUpView.STYLE_COLUMNS.newmobs
    local widths = ((style or "newmobs") == "newmobs" or style == "goldkill") and { kills = 150, perkill = 154 } or LevelUpView.WIDTHS
    local middle = 0
    for _, key in ipairs(keys) do middle = middle + (widths[key] or 0) end
    local fixed = 70 + middle + 90
    local flex = width - nameX - fixed - 24
    local mobW = math.max(100, math.floor(flex * 0.55))
    cols.mob = { x = nameX, w = mobW }
    cols.level = { x = nameX + mobW + 8, w = 62 }
    local x = cols.level.x + 70
    for _, key in ipairs(keys) do
        local room = widths[key]
        if room then
            cols[key] = { x = x, w = room - 10 }
            x = x + room
        end
    end
    -- The rows stop at the list's scroll bar, and so do the yards.
    cols.where = { x = x, w = math.max(60, width - x - 108) }
    cols.distance = { x = width - 102, w = 86 }
    return cols
end

--- Go To's column spots across `width`: the Take Me There button last.
function LevelUpView.ZoneColumns(width, buttonW)
    width = math.max(600, width or 900)
    buttonW = buttonW or 110
    local cols = { face = { x = 30, w = 32 } }
    local nameX = 66
    local right = width - buttonW - 16
    cols.distance = { x = right - 100, w = 92 }
    cols.zone = { x = nameX, w = math.floor((cols.distance.x - nameX) * 0.36) }
    cols.level = { x = cols.zone.x + cols.zone.w + 8, w = 62 }
    cols.mobs = { x = cols.level.x + 70, w = 60 }
    cols.killfirst = { x = cols.mobs.x + 68, w = cols.distance.x - (cols.mobs.x + 68) - 8 }
    cols.go = { x = width - buttonW - 8, w = buttonW }
    return cols
end

function LevelUpView:PlaceColumns()
    local width = self.frame:GetWidth()
    if type(width) ~= "number" or width <= 0 then width = 900 end
    local style = Style()
    local cols = LevelUpView.Columns(width, style)
    self.cols, self.colsStyle = cols, style
    for key, label in pairs(self.headingLabels) do
        local col = cols[key == "mob" and "face" or key]
        local shown = col ~= nil and LevelUpView.HasColumn(style, key)
        label:SetShown(shown)
        local button = self.sorter.buttons[key]
        if button then button:SetShown(shown) end
        if shown then
            local x, w = col.x, col.w
            if key == "mob" then w = cols.mob.x + cols.mob.w - x end
            label:ClearAllPoints()
            label:SetPoint("LEFT", self.headings, "LEFT", x, 0)
            label:SetWidth(w)
        end
    end
    -- The arrow sits on the column the order follows (none for the own
    -- order of a style no heading sorts).
    local key, ascending = LevelUpView.SortFor(style)
    self.sorter.key, self.sorter.ascending = key, ascending
    self.sorter.Paint()
    local zcols = LevelUpView.ZoneColumns(width, self.goWidth)
    self.zcols = zcols
    for key, label in pairs(self.zoneLabels) do
        local col = zcols[key == "zone" and "face" or key]
        local w = col.w
        if key == "zone" then w = zcols.zone.x + zcols.zone.w - col.x end
        label:ClearAllPoints()
        label:SetPoint("LEFT", self.zoneHeadings, "LEFT", col.x, 0)
        label:SetWidth(w)
    end
    self.zoneSorter.Paint()
end

function LevelUpView:CreateRow(row)
    row.active = row:CreateTexture(nil, "OVERLAY", nil, 1)
    row.active:SetPoint("TOPLEFT")
    row.active:SetPoint("BOTTOMLEFT")
    row.active:SetWidth(3)
    row.active:SetColorTexture(Theme.Unpack("accentHi"))
    row.active:Hide()
    row.medal = LevelUpView.MakeMedal(row)
    row.faceHolder = CreateFrame("Frame", nil, row)
    row.faceHolder:SetSize(1, 1)
    if ns.MobFaces then
        local face = ns.MobFaces:Make(row.faceHolder)
        face:SetScale(0.8)
        face:SetPoint("LEFT", row.faceHolder, "LEFT", 0, 0)
    end
    row.name = Theme.CreateLabel(row, "small", "text")
    row.level = Theme.CreateLabel(row, "small", "text")
    row.bar = LevelUpView.Bar(row, LevelUpView.BAR_W)
    row.kills = Theme.CreateLabel(row, "small", "text")
    row.perkill = Theme.CreateLabel(row, "small", "text", "RIGHT")
    row.killtime = Theme.CreateLabel(row, "small", "text", "RIGHT")
    row.xpkill = Theme.CreateLabel(row, "small", "text", "RIGHT")
    row.hour = Theme.CreateLabel(row, "small", "text", "RIGHT")
    row.hourBar = LevelUpView.Bar(row, LevelUpView.HOUR_BAR_W, "good")
    row.where = Theme.CreateLabel(row, "small", "text")
    row.distance = Theme.CreateLabel(row, "small", "text", "RIGHT")
    for _, label in ipairs({ row.name, row.where }) do label:SetWordWrap(true) end
    -- Go To's rows: Take Me There on each zone.
    LevelUpView.goWidth = LevelUpView.goWidth or ButtonWidth(L["Take Me There"])
    row.go = Widgets.CreateButton(row, L["Take Me There"], function()
        if row.data and row.data.away then LU():TakeMeThere(row.data) end
    end, { width = LevelUpView.goWidth, height = 20 })
    row.go:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.go:Hide()
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Watch(row, self.host, true) end
end

local function Place(label, row, col, w)
    label:ClearAllPoints()
    label:SetPoint("LEFT", row, "LEFT", col.x, 0)
    label:SetWidth(w or col.w)
end

--- A zone row on the Go To list: its first mob's face, the zone, levels,
--- how many mobs fit, the mob to kill first, how far, Take Me There.
function LevelUpView:FillZoneRow(row, data)
    local cols = self.zcols or LevelUpView.ZoneColumns(900, self.goWidth)
    local picked = self.picked == data.zone
    row.active:SetShown(picked)
    if picked then row.stripe:SetColorTexture(Theme.Unpack("glassActive")) end
    row.medal:SetRank(nil)
    row.bar:Hide()
    row.faceHolder:ClearAllPoints()
    row.faceHolder:SetPoint("LEFT", row, "LEFT", cols.face.x, 0)
    LevelUpView.Face(row.faceHolder, data.name)
    Place(row.name, row, cols.zone)
    row.name:SetText(ns.Spots.Show(data.zone) or data.zone)
    Place(row.level, row, cols.level)
    row.level:SetText(LevelUpView.LevelText(data))
    row.level:SetTextColor(Theme.Unpack(ns.ZoneBoard.LevelColor(data, LU().kept and LU().kept.level)))
    Place(row.kills, row, cols.mobs)
    row.kills:SetText(tostring(data.count or 0))
    row.perkill:SetText("")
    for _, label in ipairs({ row.killtime, row.xpkill, row.hour }) do label:Hide() end
    row.hourBar:Hide()
    Place(row.where, row, cols.killfirst)
    row.where:SetText(data.name)
    row.where:SetTextColor(Theme.Unpack("muted"))
    Place(row.distance, row, cols.distance)
    row.distance:SetText(LevelUpView.YardsText(data))
    row.go:Show()
end

function LevelUpView:FillRow(row, data)
    if data.away then return self:FillZoneRow(row, data) end
    row.go:Hide()
    row.where:SetTextColor(Theme.Unpack("text"))
    local cols = self.cols or LevelUpView.Columns(900)
    local picked = self.picked == data.name
    row.active:SetShown(picked)
    if picked then row.stripe:SetColorTexture(Theme.Unpack("glassActive")) end

    row.medal:ClearAllPoints()
    row.medal:SetPoint("CENTER", row, "LEFT", cols.rank.x + cols.rank.w / 2, 0)
    row.medal:SetRank(data.rank)
    row.faceHolder:ClearAllPoints()
    row.faceHolder:SetPoint("LEFT", row, "LEFT", cols.face.x, 0)
    LevelUpView.Face(row.faceHolder, data.name)

    Place(row.name, row, cols.mob)
    row.name:SetText(data.name)
    Place(row.level, row, cols.level)
    row.level:SetText(LevelUpView.LevelText(data))
    row.level:SetTextColor(Theme.Unpack(ns.ZoneBoard.LevelColor(data, LU().kept and LU().kept.level)))

    row.bar:ClearAllPoints()
    if data.measured then
        row.bar:Hide()
        Place(row.kills, row, cols.kills)
        row.kills:SetText(tostring(data.kills or 0))
    else
        row.bar:SetPoint("LEFT", row, "LEFT", cols.kills.x, 0)
        row.bar:SetShare((data.kills or 0) / ns.Tracker.MIN_KILLS)
        row.bar:Show()
        row.kills:ClearAllPoints()
        row.kills:SetPoint("LEFT", row.bar, "RIGHT", 8, 0)
        row.kills:SetWidth(cols.kills.w - LevelUpView.BAR_W - 8)
        row.kills:SetText(LevelUpView.KillsText(data))
    end
    local style = (LU().kept and LU().kept.style) or "newmobs"
    local function Column(label, key, text, soft)
        local col = LevelUpView.HasColumn(style, key) and cols[key]
        label:SetShown(col and true or false)
        if not col then return end
        Place(label, row, col)
        label:SetText(text)
        label:SetTextColor(Theme.Unpack(soft and "muted" or "text"))
    end
    Column(row.perkill, "perkill", LevelUpView.PerKillText(data), not data.perKill or data.perKillGuess)
    Column(row.killtime, "killtime", LevelUpView.KillTimeText(data), data.killTime == nil)
    Column(row.xpkill, "xpkill", LevelUpView.XPKillText(data), not data.xpKill or data.xpGuess)
    local hourKey = style == "xp" and "xphour" or "perhour"
    local hourCol = LevelUpView.HasColumn(style, hourKey) and cols[hourKey]
    row.hour:SetShown(hourCol and true or false)
    row.hourBar:SetShown(false)
    if hourCol then
        -- The number, then a short bar: its share of the best here.
        local barW = LevelUpView.HOUR_BAR_W
        row.hour:ClearAllPoints()
        row.hour:SetPoint("LEFT", row, "LEFT", hourCol.x, 0)
        row.hour:SetWidth(hourCol.w - barW - 8)
        row.hour:SetText(LevelUpView.HourText(data, style))
        row.hour:SetTextColor(Theme.Unpack((data.value == nil or data.hourGuess) and "muted" or "text"))
        local best = LU().kept and LU().kept.best
        if data.value and best and best > 0 then
            row.hourBar:ClearAllPoints()
            row.hourBar:SetPoint("LEFT", row, "LEFT", hourCol.x + hourCol.w - barW, 0)
            row.hourBar:SetShare(data.value / best)
            row.hourBar:Show()
        end
    end
    Place(row.where, row, cols.where)
    row.where:SetText(LevelUpView.WhereText(data))
    Place(row.distance, row, cols.distance)
    row.distance:SetText(LevelUpView.YardsText(data))
end

--- WHERE: the place in the zone you stand in; with All Zones, a mob from
--- another zone shows its zone.
function LevelUpView.WhereText(data)
    if not data then return "" end
    if data.other then return ns.Spots.Show(data.zone) or data.zone or "" end
    return data.location or ns.Spots.Show(data.zone) or ""
end

--- Go To's zones in the order the headings ask for.
function LevelUpView.SortedZones(zones, key, ascending)
    local list = {}
    for i, row in ipairs(zones or {}) do list[i] = row end
    local function Value(row)
        if key == "zone" then return ns.Spots.Show(row.zone) or row.zone end
        if key == "level" then return tonumber(row.minLevel) or 0 end
        if key == "mobs" then return row.count or 0 end
        if key == "killfirst" then return row.name end
        return row.nearest
    end
    if not key or key == "distance" then
        if ascending == false then
            for i = 1, math.floor(#list / 2) do list[i], list[#list + 1 - i] = list[#list + 1 - i], list[i] end
        end
        return list
    end
    table.sort(list, function(a, b)
        local va, vb = Value(a), Value(b)
        if va == vb then return a.zone < b.zone end
        if ascending then return va < vb end
        return va > vb
    end)
    return list
end

--- The rows in the order the headings ask for.
function LevelUpView.Sorted(rows, key, ascending)
    local list = {}
    for i, row in ipairs(rows or {}) do list[i] = row end
    if not key then return list end
    local function Value(row)
        if key == "mob" then return row.name end
        if key == "level" then return tonumber(row.minLevel) or 0 end
        if key == "kills" then return row.kills or 0 end
        if key == "perkill" then return row.perKill end
        if key == "where" then return LevelUpView.WhereText(row) end
        if key == "distance" then return row.yards end
    end
    table.sort(list, function(a, b)
        local va, vb = Value(a), Value(b)
        if va == nil or vb == nil then
            if (va == nil) ~= (vb == nil) then return va ~= nil end
            return a.name < b.name
        end
        if va == vb then return a.name < b.name end
        if ascending then return va < vb end
        return va > vb
    end)
    return list
end

--- Show or hide the view over the Grind tab's list.
function LevelUpView:Toggle(grinding, on)
    if not self.frame then return end
    local wasOn = self.frame:IsShown()
    self.frame:SetShown(on)
    if grinding and (on or wasOn) then
        local listOn = not on and not grinding.routeShown and not grinding.raresShown
        grinding:CoverList(on, listOn)
    end
    self.key = nil
end

-- The mobs of every zone are laid out first (Grinding:MobsSoon), about
-- three quarters of the wait, then the zone's own list (ZoneBoard:Build).
LevelUpView.SPOTS_SHARE = 0.75

--- How much of the wait is over, 0 to 1. A wait that began with the mobs
--- already laid out is the zone's list alone.
function LevelUpView.Share()
    local grind, board = ns.Grinding, ns.ZoneBoard
    if not grind:Kept() then
        LevelUpView.waitedForMobs = true
        local spots = grind:Share()
        return spots and spots * LevelUpView.SPOTS_SHARE
    end
    local list = board:Share()
    -- In a fight the zone's list waits for its end (ZoneBoard's Redraw): no
    -- bar stands still over it.
    if not list and board.waiting then return false end
    if not (list and LevelUpView.waitedForMobs) then return list end
    return LevelUpView.SPOTS_SHARE + list * (1 - LevelUpView.SPOTS_SHARE)
end

--- Is the player looking at the empty view, waiting for its mobs?
function LevelUpView.Waiting()
    local bar = LevelUpView.loading
    return bar and bar.running and bar:IsVisible() and true or false
end

--- Show the loading bar while the view waits, or put it away.
function LevelUpView:ShowLoading(waiting)
    if waiting then
        self.loading:Begin()
    else
        self.waitedForMobs = nil
        self.loading:Finish()
    end
end

--- Draw the view from Logic/LevelUp.lua's rows. Returns the view.
function LevelUpView:Draw()
    if not (self.frame and self.frame:IsShown()) then return nil end
    local view = LU():View()
    self.viewShown = view
    self:PlaceColumns()
    local text = LevelUpView.EmptyText(view)
    local rows = view.rows or {}
    local hasRows = view.state == "ready" and #rows > 0
    local away = view.state == "away"
    LevelUpView.FillLead(self.lead, (hasRows or away) and view or nil)
    self.headings:SetShown(hasRows)
    self.zoneHeadings:SetShown(away)
    self.list:SetShown(hasRows or away)
    self.empty:SetShown(text ~= nil)
    self.empty:SetText(text or "")
    self:ShowLoading(view.state == "wait")
    if away then
        local sort = LevelUpView.zoneSort
        self.list:SetData(LevelUpView.SortedZones(view.zones, sort.key, sort.ascending), true)
        if ns.GrindingUI and ns.GrindingUI.PaintLevelUpTop then pcall(ns.GrindingUI.PaintLevelUpTop, ns.GrindingUI, view) end
        -- The row under the mouse may show another mob now, or be gone.
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
        return view
    end
    local key, ascending = LevelUpView.SortFor(view.style)
    self.list:SetData(hasRows and LevelUpView.Sorted(rows, key, ascending) or {}, true)
    if ns.GrindingUI and ns.GrindingUI.PaintLevelUpTop then pcall(ns.GrindingUI.PaintLevelUpTop, ns.GrindingUI, view) end
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
    return view
end

--- Logic/LevelUp.lua asks for a redraw.
function LevelUpView:Refresh()
    if self.frame and self.frame:IsShown() then self:Draw() end
end

--- Once a second while shown: yards on the shown rows and the lead line,
--- the faces still waiting, and a Move On reached.
function LevelUpView:Look()
    if not (self.frame and self.frame:IsShown()) then return end
    -- The lead line moved: Tick drew this view and the mini panel.
    if LU():Tick() then return end
    local view = LU().kept
    if view and view.lead and self.lead:IsShown() then
        self.lead.yards:SetText(LevelUpView.YardsText(view.lead))
    end
    for _, row in ipairs(self.list.rows or {}) do
        if row:IsShown() and row.data then row.distance:SetText(LevelUpView.YardsText(row.data)) end
    end
    if ns.MobFaces and ns.MobFaces.IsOn() then
        ns.MobFaces:Tick({ self.lead.holder }, self.frame)
        local holders = {}
        for _, row in ipairs(self.list.rows or {}) do
            if row:IsShown() then holders[#holders + 1] = row.faceHolder end
        end
        ns.MobFaces:Tick(holders, self.frame)
    end
end

--- Grinding asks for the footer: none.
function LevelUpView:Update()
    self:Draw()
    return ""
end

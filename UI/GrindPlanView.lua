local ADDON, ns = ...
local L = ns.L

-- The GRIND TO 60 tab on the Zone Board (Logic/GrindPlan.lua; the owner
-- said build it, 2026-12-01, from in-game mockups whose words he
-- approved). Adds its drawing to ZoneBoardUI (UI/ZoneBoard.lua), which
-- calls DrawGrind while the tab shows and HideGrind on the other tabs.
--
--   The head   the ring (measured of all near your level), "Level 12. Mobs
--              9 to 14 count.", how many are done and what the order does.
--   The order  "Grind Order:" and its menu.
--   The steps  NEW HERE, NEW ELSEWHERE, YOUR BEST in the order picked, a
--              count under each, the step you are on lit.
--   The camps  NOW, NEXT and THEN, each a heading with the place and its
--              mobs as rows: face, level, name, a kill bar with "11/20" or
--              "Done", yards and the heat eye. Then "3 more camps here".
--   The foot   Take Me There and Skip (Next Mob and Stop on the mob aimed
--              at), what is left out here and Show Again.
--
-- Rows are the board's own (ZoneBoardUI:MakeRow), so click to target, the
-- right-click menu, faces and eyes work the same. A kill moves one bar
-- (GrindKilled); yards move once a second for rows on screen; the camps
-- are put in order again every RESORT seconds out of a fight.
--
-- Compact (the Zone Board's Show Less, UI/ZoneBoard.lua): the head with the
-- two buttons on its right, the NOW camp's heading and its first
-- COMPACT_ROWS mobs, the wheel stepping through the rest of that camp.
--
-- The note (ShowNote): "Tirisfal Glades is done" before a new zone, or
-- "You've measured them all", with Take Me There and Not Now.

local ZoneBoardUI = ns.ZoneBoardUI
if not ZoneBoardUI then return end

local Theme, Widgets, Util = ns.Theme, ns.Widgets, ns.Util

ZoneBoardUI.GRIND_ORDER_H = 26
ZoneBoardUI.GRIND_STEPS_H = 34
ZoneBoardUI.GRIND_HEAD_ROW = 18     -- a camp's heading
ZoneBoardUI.GRIND_ROWS = { 4, 3, 3 } -- the most rows NOW, NEXT and THEN show
ZoneBoardUI.GRIND_BAR_W = 96

local function Plan() return ns.GrindPlan end
local function Board() return ns.ZoneBoard end

local function Fighting()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

--- "Level 12. Mobs 9 to 14 count."
function ZoneBoardUI.GrindHeadline(level, low, high)
    return L.Format("Level %d. Mobs %d to %d count.", level, low, high)
end

--- The step's title and the line under it.
function ZoneBoardUI.StepText(step, seq, current)
    if step == "here" then
        return L["NEW HERE"], seq.here > 0 and L.Format("%d left", seq.here) or L["done"]
    end
    if step == "elsewhere" then
        if seq.elsewhere > 0 and seq.elseZone then
            return L["NEW ELSEWHERE"], L.Format("%d in %s", seq.elseCount or 0, ns.Spots.Show(seq.elseZone))
        end
        return L["NEW ELSEWHERE"], L["done"]
    end
    local best = seq.best and seq.best.entries[1]
    if current == "best" and best then return L["YOUR BEST"], best.name end
    return L["YOUR BEST"], L["after that"]
end

--- A camp's place: "Balnir Farmstead", with its zone when not this one.
function ZoneBoardUI.CampPlace(camp, here)
    local zone = ns.Spots.Show(camp.zone)
    if not camp.location or camp.location == "" then return zone end
    if camp.zone == here then return camp.location end
    return ("%s, %s"):format(camp.location, zone)
end

--- The line under the camps: what is left after THEN.
function ZoneBoardUI.MoreLine(seq, shown, here, order)
    local rest, herePlaces, elseZone, elseCount, seen = 0, {}, nil, 0, {}
    local bestNext = false
    for index = shown + 1, #seq.items do
        local item = seq.items[index]
        if item.step == "best" then
            bestNext = true
        else
            rest = rest + 1
            if item.camp.zone == here then
                local place = item.camp.location or ns.Spots.Show(here)
                if not seen[place] then
                    seen[place] = true
                    herePlaces[#herePlaces + 1] = place
                end
            elseif not elseZone or item.camp.zone == elseZone then
                elseZone = item.camp.zone
                elseCount = elseCount + 1
            end
        end
    end
    local parts = {}
    if #herePlaces > 0 then
        parts[#parts + 1] = L.Format("%d more camps here: %s.", #herePlaces, table.concat(herePlaces, ", "))
    elseif elseZone then
        parts[#parts + 1] = L.Format("%d more camps in %s.", elseCount, ns.Spots.Show(elseZone))
    end
    local best = seq.best and seq.best.entries[1]
    if bestNext and best and order == "new" then
        parts[#parts + 1] = L.Format("After that, your best mob near your level: %s at %s.", best.name,
            seq.best.camp.location or ns.Spots.Show(seq.best.camp.zone))
    end
    return table.concat(parts, " ")
end

--- The foot: what is left out here.
function ZoneBoardUI.GrindFoot(count)
    return L.Format("Named mobs, rares, bosses and town guards are left out. %d here.", count)
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Step(parent)
    local step = CreateFrame("Frame", nil, parent)
    step.fill = Theme.Fill(step, "glass")
    step.edges = Theme.Border(step, "border", 0.8)
    step.title = Theme.CreateLabel(step, "tiny", "accent", "CENTER")
    step.title:SetPoint("TOP", 0, -4)
    step.title:SetPoint("LEFT", 2, 0)
    step.title:SetPoint("RIGHT", -2, 0)
    step.sub = Theme.CreateLabel(step, "tiny", "muted", "CENTER")
    step.sub:SetPoint("TOP", step.title, "BOTTOM", 0, -2)
    step.sub:SetPoint("LEFT", 2, 0)
    step.sub:SetPoint("RIGHT", -2, 0)
    step.sub:SetWordWrap(false)
    return step
end

--- The grind parts, made the first time the tab shows.
function ZoneBoardUI:BuildGrind()
    if self.grind then return self.grind end
    local frame = self.frame
    local grind = {}
    self.grind = grind

    grind.orderLabel = Theme.CreateLabel(frame, "small", "text")
    grind.orderLabel:SetText(L["Grind Order:"])
    local names, options = Plan().OrderNames(), {}
    for index, key in ipairs(Plan().ORDERS) do options[#options + 1] = { text = names[index], value = key } end
    local widest = 0
    for _, name in ipairs(names) do widest = math.max(widest, Theme.TextWidth("small", name) or 0) end
    grind.order = Widgets.CreateDropdown(frame, options, function(value)
        Plan():SetOrder(value)
    end, { width = math.max(130, math.ceil(widest) + 30) })

    grind.steps = CreateFrame("Frame", nil, frame)
    grind.steps:SetHeight(self.GRIND_STEPS_H)
    grind.step = { Step(grind.steps), Step(grind.steps), Step(grind.steps) }

    grind.heads = {}
    grind.more = Theme.CreateLabel(self.body, "tiny", "muted")
    grind.more:SetWordWrap(true)

    grind.showAgain = ZoneBoardUI.ShowAgainLink(frame)
    grind.showAgain:SetScript("OnClick", function(link)
        if link.zone then Plan():ShowAgain(link.zone) end
    end)
    self:HideGrind()
    return grind
end

--- A camp's heading: "NOW Balnir Farmstead".
function ZoneBoardUI:GrindHead(index)
    local heads = self.grind.heads
    if heads[index] then return heads[index] end
    local head = CreateFrame("Frame", nil, self.body)
    head:SetHeight(self.GRIND_HEAD_ROW)
    head.fill = Theme.Fill(head, "header", 0.7)
    head.line = head:CreateTexture(nil, "BORDER")
    head.line:SetPoint("BOTTOMLEFT")
    head.line:SetPoint("BOTTOMRIGHT")
    head.line:SetHeight(1)
    head.line:SetColorTexture(Theme.Unpack("border", 0.6))
    head.label = Theme.CreateLabel(head, "tiny", "muted")
    head.label:SetPoint("LEFT", 6, 0)
    head.label:SetPoint("RIGHT", -6, 0)
    head.label:SetWordWrap(false)
    heads[index] = head
    return head
end

--- A row's kill bar and "11/20" or "Done", made on first use.
function ZoneBoardUI:Bar(row)
    if rawget(row, "killBar") then return row.killBar end
    local bar = CreateFrame("Frame", nil, row)
    bar:SetSize(self.GRIND_BAR_W, 4)
    bar.track = bar:CreateTexture(nil, "ARTWORK")
    bar.track:SetAllPoints()
    bar.track:SetColorTexture(Theme.Unpack("border", 0.9))
    bar.fill = bar:CreateTexture(nil, "OVERLAY")
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    bar.text = Theme.CreateLabel(row, "tiny", "muted", "LEFT")
    bar.text:SetPoint("LEFT", bar, "RIGHT", 6, 0)
    function bar:SetKills(kills)
        local need = ns.Tracker.MIN_KILLS
        local lit = math.max(0, math.min(need, kills or 0))
        local share = lit / need
        self.fill:SetShown(lit > 0)
        self.fill:SetWidth(math.max(1, ZoneBoardUI.GRIND_BAR_W * share))
        self.fill:SetColorTexture(ZoneBoardUI.RingColor(share))
        self.text:SetText(lit >= need and L["Done"] or ZoneBoardUI.Count(kills))
        self.lit = lit
    end
    local hide = bar.Hide
    function bar:Hide()
        hide(self)
        self.text:Hide()
    end
    local show = bar.Show
    function bar:Show()
        show(self)
        self.text:Show()
    end
    row.killBar = bar
    return bar
end

--- Hide the grind parts (the other tabs).
function ZoneBoardUI:HideGrind()
    local grind = self.grind
    if not grind then return end
    grind.orderLabel:Hide()
    grind.order:Hide()
    grind.steps:Hide()
    grind.more:Hide()
    grind.showAgain:Hide()
    for _, head in ipairs(grind.heads) do head:Hide() end
    for _, row in ipairs(self.rows or {}) do
        if rawget(row, "killBar") then row.killBar:Hide() end
    end
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

--- One row: face, level (the gold arrow on the mob aimed at), name, the
--- kill bar, yards, eye.
function ZoneBoardUI:FillGrind(row, entry, camp, target)
    row.data = entry
    row.grindCamp = camp
    row.role, row.sameCamp = target and "target" or nil, nil
    row.rank:SetText(entry.minLevel and entry.minLevel >= 0 and tostring(entry.minLevel) or "")
    local lead = self:Face(row, entry, 4)
    row.rank:ClearAllPoints()
    row.rank:SetPoint("LEFT", 2 + lead, 0)
    row.rank:SetShown(not target)
    row.pointer:SetShown(target and true or false)
    ZoneBoardUI.Paint(row.rank, Board().LevelColor(entry))
    row.icon:Hide()
    row.mystery:Hide()
    row.ring:Hide()
    row.tag:Hide()
    row.sub:Hide()
    local left = 32 + lead
    self:PlaceName(row, entry.name, left, row.right, 0)
    ZoneBoardUI.Paint(row.name, entry.done and "good" or "text")
    local bar = self:Bar(row)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", left, 7)
    bar:SetKills(entry.kills)
    bar:SetShown(not row.long)
    row.right:SetText(camp and camp.yards and ns.Arrow.Yards(camp.yards) or "")
    ZoneBoardUI.Paint(row.right, "muted")
    self:FillEye(row)
end

--- Light the step the NOW camp comes from; a step with nothing left reads
--- "done" and dims.
function ZoneBoardUI:FillSteps(seq, current)
    local grind = self.grind
    local order = Plan().Steps()
    local width = (self.WIDTH - self.PAD * 2 - 4) / 3
    for index, step in ipairs(grind.step) do
        local key = order[index]
        local title, sub = ZoneBoardUI.StepText(key, seq, current)
        step.title:SetText(title)
        step.sub:SetText(sub)
        step:ClearAllPoints()
        step:SetPoint("TOPLEFT", (index - 1) * (width + 2), 0)
        step:SetSize(width, self.GRIND_STEPS_H)
        local on = key == current
        step.fill:SetColorTexture(Theme.Unpack(on and "glassActive" or "glass"))
        for _, edge in pairs(step.edges or {}) do
            if type(edge) == "table" and edge.SetColorTexture then
                edge:SetColorTexture(Theme.Unpack(on and "accent" or "border", on and 1 or 0.8))
            end
        end
        step.title:SetTextColor(Theme.Unpack(on and "accentHi" or "accent"))
        step.sub:SetTextColor(Theme.Unpack(on and "text" or "muted"))
        step:SetAlpha(sub == L["done"] and not on and 0.6 or 1)
    end
end

--- The tab: called by ZoneBoardUI:Draw while GRIND TO 60 shows.
function ZoneBoardUI:DrawGrind(zone)
    local frame = self.frame
    local grind = self:BuildGrind()
    local board, plan = Board(), Plan()
    local pad, y = self.PAD, self.PAD + 34
    local open = self.IsOpen()
    -- The FINISH parts that have no place here.
    self.ticks:Hide()
    self.save:Hide()
    self.showAgain:Hide()

    -- The arrow was put away or taken by another: the run is forgotten.
    if plan.run and not plan:StillAimed() then
        plan.run = nil
        plan:CloseNote()
    end
    local p = plan:Plan()
    local here = board.Position()
    local seq = p and p.ready and plan:Sequence(p, here) or nil
    local target = p and plan:Target(p) or nil
    self.target, self.after = target, nil
    self.grindSeq = seq

    -- The head.
    self.head:Show()
    self.head:ClearAllPoints()
    self.head:SetPoint("TOPLEFT", pad, -y)
    self.head:SetPoint("TOPRIGHT", -pad, -y)
    if seq then
        self.ring:SetShare(seq.measured, seq.total)
        self.headline:SetText(ZoneBoardUI.GrindHeadline(p.level, p.low, p.high))
        local second = L.Format("%d of %d done near your level.", seq.measured, seq.total)
        local third = plan.OrderLine(plan.Order())
        if seq.hereTotal > 0 and seq.here == 0 then third = L.Format("%s is done.", ns.Spots.Show(p.zone)) end
        self.headsub:SetText(second .. "\n" .. third)
    else
        self.ring:SetShare(0, 0)
        self.headline:SetText("")
        self.headsub:SetText("")
    end
    local headH = self:LayHead()
    self.head:SetHeight(headH)
    y = y + headH

    -- The order (open only).
    grind.orderLabel:SetShown(open)
    grind.order:SetShown(open)
    if open then
        grind.orderLabel:ClearAllPoints()
        grind.orderLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + 2, -(y + 5))
        grind.order:ClearAllPoints()
        grind.order:SetPoint("LEFT", grind.orderLabel, "RIGHT", 8, 0)
        grind.order:SetValue(plan.Order())
        y = y + self.GRIND_ORDER_H
    end

    -- The steps.
    local items = seq and seq.items or {}
    local current = items[1] and items[1].step or nil
    if current == "near" then current = nil end
    grind.steps:ClearAllPoints()
    grind.steps:SetPoint("TOPLEFT", pad, -y)
    grind.steps:SetPoint("TOPRIGHT", -pad, -y)
    grind.steps:SetShown(seq ~= nil and open)
    if seq and open then
        self:FillSteps(seq, current)
        y = y + self.GRIND_STEPS_H + 4
    end

    -- The camps.
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", pad, -y)
    self.body:SetPoint("TOPRIGHT", -pad, -y)
    local rowH = self:RowH()
    local by, used, data = 0, 0, {}
    local words = { L["NOW"], L["NEXT"], L["THEN"] }
    local shownCamps = math.min(open and plan.SHOWN or 1, #items)
    -- Compact: the NOW camp's mobs from where the wheel left off.
    self.grindNowCount = items[1] and #items[1].entries or 0
    local skip = 0
    if not open then
        skip = math.max(0, math.min(self.grindOffset or 0, self.grindNowCount - self.COMPACT_ROWS))
        self.grindOffset = skip
    end
    for index = 1, shownCamps do
        local item = items[index]
        local head = self:GrindHead(index)
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", 0, -by)
        head:SetPoint("TOPRIGHT", 0, -by)
        head.label:SetText(Util.Colored("accent", words[index]) .. " " .. ZoneBoardUI.CampPlace(item.camp, p.zone))
        head:Show()
        by = by + self.GRIND_HEAD_ROW
        local most = open and (self.GRIND_ROWS[index] or 2) or self.COMPACT_ROWS
        for n = skip + 1, #item.entries do
            local entry = item.entries[n]
            if n > skip + most then break end
            used = used + 1
            local row = self.rows[used] or self:MakeRow(used)
            row:ClearAllPoints()
            row:SetHeight(rowH)
            row:SetPoint("TOPLEFT", 0, -by)
            row:SetPoint("TOPRIGHT", 0, -by)
            local isTarget = target ~= nil and entry == target
            self:FillGrind(row, entry, item.camp, isTarget)
            data[#data + 1] = { item = entry }
            row:Show()
            by = by + rowH
        end
    end
    for index = shownCamps + 1, #grind.heads do grind.heads[index]:Hide() end
    for index = used + 1, #self.rows do
        local row = self.rows[index]
        row.data = nil
        if rawget(row, "killBar") then row.killBar:Hide() end
        row:Hide()
    end
    self.data = data
    self.shownCamps = {}
    for index = 1, shownCamps do self.shownCamps[index] = items[index].camp.key end

    local picked = self:Picked(data)
    for index = 1, used do
        local row = self.rows[index]
        row.index = index
        row.picked = picked and row.data == picked or nil
        ZoneBoardUI.Stripe(row)
    end

    -- What is left after THEN.
    local more = open and seq and ZoneBoardUI.MoreLine(seq, shownCamps, p.zone, plan.Order()) or ""
    grind.more:SetShown(more ~= "")
    if more ~= "" then
        grind.more:ClearAllPoints()
        grind.more:SetPoint("TOPLEFT", 4, -(by + 4))
        grind.more:SetWidth(self.WIDTH - pad * 2 - 8)
        grind.more:SetText(more)
        by = by + math.ceil(grind.more:GetStringHeight() or 12) + 8
    end

    local empty
    if not zone or not plan.Level() then empty = L["Nothing to hunt here."]
    elseif not seq then empty = L["Reading this zone."]
    elseif #items == 0 then empty = L["Nothing to hunt here."] end
    self.empty:SetText(empty or "")
    self.empty:SetShown(empty ~= nil)
    if empty then by = math.max(by, 50) end
    local bodyH = math.max(by, 1)
    self.body:SetHeight(bodyH)
    y = y + bodyH + 6

    -- Take Me There and Skip; Next Mob and Stop on the mob aimed at.
    local onTarget = target ~= nil and picked ~= nil and picked == target
    local first = onTarget and self.nextMob or self.go
    self.go:SetShown(not onTarget)
    self.nextMob:SetShown(onTarget)
    if onTarget then
        self.nextMob:SetEnabled(#items > 1 or (items[1] and #items[1].entries > 1) or false)
    else
        self.go:SetEnabled(picked ~= nil)
    end
    local second = onTarget and self.stop or self.skip
    self.stop:SetShown(onTarget)
    self.skip:SetShown(not onTarget)
    second:SetEnabled(onTarget or picked ~= nil)
    -- Compact: on the right of the head. Open: their own line.
    y = y + self:PlaceButtons(first, second, y, not open)

    self:FillStrip()
    self.foot:SetShown(open)
    if not open then
        grind.showAgain:Hide()
        frame:SetHeight(y + self.STRIP_H)
        self.ticksSince = 0
        if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
        return
    end

    -- The foot: left out here, and Show Again.
    local leftOut = 0
    for _, why in pairs(p and p.leftHere or {}) do
        if why then leftOut = leftOut + 1 end
    end
    local hidden = zone and board.SkipCount(zone) or 0
    local named = 0
    for _, why in pairs(p and p.leftHere or {}) do
        if why == "named" then named = named + 1 end
    end
    self.foot:ClearAllPoints()
    self.foot:SetPoint("TOPLEFT", pad, -y)
    self.foot:SetWidth(self.WIDTH - pad * 2)
    grind.showAgain.zone = zone
    local again = (hidden + named) > 0
    grind.showAgain:SetShown(again)
    if again then
        grind.showAgain:ClearAllPoints()
        grind.showAgain:SetPoint("TOPRIGHT", -pad, -y)
        self.foot:SetWidth(self.WIDTH - pad * 2 - grind.showAgain.width - 8)
    end
    self.foot:SetText(ZoneBoardUI.GrindFoot(leftOut))
    local footH = math.max(14, math.ceil(self.foot:GetStringHeight() or 0))
    frame:SetHeight(y + footH + pad + self.STRIP_H)
    self.ticksSince = 0
    if ns.ZoneBoardTarget then ns.ZoneBoardTarget:Follow() end
end

--- A kill: only the rows of that mob in that zone move.
function ZoneBoardUI:GrindKilled(name, zone, kills)
    if not (self.frame and self.frame:IsShown()) or Board().Tab() ~= "grind" then return end
    if ns.FoldWindow and ns.FoldWindow.IsFolded and ns.FoldWindow:IsFolded(self.frame) then return end
    for _, row in ipairs(self.rows) do
        local data = row.data
        if row:IsShown() and data and data.name == name and data.zone == zone then
            data.kills = kills
            data.done = kills >= ns.Tracker.MIN_KILLS
            if rawget(row, "killBar") then row.killBar:SetKills(kills) end
            ZoneBoardUI.Paint(row.name, data.done and "good" or "text")
            self:FillEye(row)
        end
    end
end

--- Once a second while the tab shows: yards on the rows, and the camps
--- put in order again every RESORT seconds out of a fight.
function ZoneBoardUI:TickGrind()
    local here = Board().Position()
    for _, row in ipairs(self.rows) do
        if row:IsShown() and row.data and row.grindCamp then
            row.grindCamp.yards, row.grindCamp.bearing = Plan().CampWay(row.grindCamp, here)
            row.right:SetText(row.grindCamp.yards and ns.Arrow.Yards(row.grindCamp.yards) or "")
        end
    end
    self.ticksSince = (self.ticksSince or 0) + 1
    if self.ticksSince < self.RESORT or Fighting() then return end
    self.ticksSince = 0
    local p = Plan().plan
    if not (p and p.ready) then return end
    local seq = Plan():Sequence(p, here)
    local shown = self.shownCamps or {}
    for index = 1, math.min(Plan().SHOWN, #seq.items) do
        if shown[index] ~= seq.items[index].camp.key then self:Draw(); return end
    end
    if #shown ~= math.min(Plan().SHOWN, #seq.items) then self:Draw() end
end

--- The tab comes or goes with the switch.
function ZoneBoardUI:Retab()
    if self.tabs and self.tabs.Relayout then self.tabs:Relayout() end
    if not (Plan() and Plan().IsOn()) then self:HideGrind() end
end

--------------------------------------------------------------------------------
-- The note
--------------------------------------------------------------------------------

ZoneBoardUI.NOTE_W = 360

function ZoneBoardUI:BuildNote()
    if self.noteFrame then return self.noteFrame end
    local note = CreateFrame("Frame", "BlackthornesFarmerGrindNote", UIParent)
    note:SetSize(self.NOTE_W, 120)
    note:SetPoint("TOP", UIParent, "TOP", 0, -220)
    note:SetFrameStrata("DIALOG")
    note:SetToplevel(true)
    note:SetClampedToScreen(true)
    note:EnableMouse(true)
    note:SetMovable(true)
    note:RegisterForDrag("LeftButton")
    note:SetScript("OnDragStart", function(self) self:StartMoving() end)
    note:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    Theme.Fill(note, "window")
    if ns.Titanforged then
        ns.Titanforged:Dress(note, { title = L["GRIND TO 60"], close = function() Plan():NotNow() end })
    else
        Theme.Border(note, "borderLit")
    end
    note.title = Theme.CreateLabel(note, "normal", "accentHi", "CENTER")
    note.title:SetPoint("TOPLEFT", 14, -18)
    note.title:SetPoint("TOPRIGHT", -14, -18)
    note.text = Theme.CreateLabel(note, "small", "text", "CENTER")
    note.text:SetPoint("TOPLEFT", note.title, "BOTTOMLEFT", 0, -8)
    note.text:SetPoint("TOPRIGHT", note.title, "BOTTOMRIGHT", 0, -8)
    note.text:SetWordWrap(true)
    note.go = Widgets.CreateButton(note, L["Take Me There"], function() Plan():TakeNote() end,
        { primary = true, height = self.BUTTON_H })
    note.later = Widgets.CreateButton(note, L["Not Now"], function() Plan():NotNow() end,
        { height = self.BUTTON_H })
    note:Hide()
    if ns.SharedWindow and ns.SharedWindow.KeepSpot then ns.SharedWindow.KeepSpot(note, "farmer.grindnote") end
    self.noteFrame = note
    return note
end

function ZoneBoardUI:ShowNote(info)
    local note = self:BuildNote()
    local title, text = Plan().NoteText(info)
    note.title:SetText(title)
    note.text:SetText(text)
    local textH = math.ceil(note.text:GetStringHeight() or 28)
    local y = 18 + 18 + 8 + textH + 12
    local goW, laterW = note.go:GetWidth() or 110, note.later:GetWidth() or 90
    note.go:ClearAllPoints()
    note.go:SetPoint("TOPLEFT", note, "TOPLEFT", (self.NOTE_W - goW - laterW - 8) / 2, -y)
    note.later:ClearAllPoints()
    note.later:SetPoint("LEFT", note.go, "RIGHT", 8, 0)
    note:SetHeight(y + self.BUTTON_H + 16)
    note:Show()
    return note
end

function ZoneBoardUI:HideNote()
    if self.noteFrame then self.noteFrame:Hide() end
end

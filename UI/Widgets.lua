-- Blackthornes Farmer -- UI/Widgets.lua
-- The controls this addon needs: buttons, search boxes, lists that recycle
-- their rows, chips, tabs, checkboxes and steppers, and the tweens that move
-- them.

local _, ns = ...

-- The family of small marks (tools/make_gem_marks.py).
local MARK_ART = ([[Interface\AddOns\%s\Media\Frame\]]):format(tostring((...) or ""))
-- The words through the addon's translation table (ns.L, Locale/Locale.lua),
-- else in English, for a test that loads this file on its own.
local L = ns.L or setmetatable({ Format = function(key, ...) return key:format(...) end },
    { __index = function(_, key) return key end })

local Widgets = {}
ns.Widgets = Widgets

local Theme = ns.Theme

--------------------------------------------------------------------------------
-- Motion
--
-- Small tweens for the windows, the panels and the controls: a button easing
-- into its hover colour, a window or panel fading up as it opens, a glow
-- flaring, rows arriving one after another. The kill panel's and the goals
-- panel's own effects (floats, counts, bars) keep their own clocks
-- (TrackerFX, GoalsUI). This one follows the same /farm effects setting:
-- Off means every tween lands at its end at once.
--
-- One OnUpdate on one small frame, shown only while something is moving, so
-- an idle window costs nothing per frame. A tween that errors is dropped
-- rather than raised: a hover colour must never break a click.
--------------------------------------------------------------------------------

local Motion = {}
ns.Motion = Motion

Motion.tweens = {}

--- "full", "subtle" or "off", from the /farm effects setting.
function Motion.Level()
    if ns.TrackerFX and ns.TrackerFX.Level then return ns.TrackerFX.Level() end
    return "full"
end

function Motion.EaseOut(p)
    return 1 - (1 - p) ^ 3
end

--- Overshoots a touch and settles, for things that should feel like they
--- landed.
function Motion.EaseOutBack(p)
    local c = 1.4
    return 1 + (c + 1) * (p - 1) ^ 3 + c * (p - 1) ^ 2
end

--- Two colours mixed, `p` of the way from `a` to `b`: each a palette key or
--- an { r, g, b[, a] } of its own.
function Motion.Mix(a, b, p, alphaA, alphaB)
    local r1, g1, b1, a1
    if type(a) == "table" then r1, g1, b1, a1 = a[1], a[2], a[3], alphaA or a[4] or 1
    else r1, g1, b1, a1 = Theme.Unpack(a, alphaA) end

    local r2, g2, b2, a2
    if type(b) == "table" then r2, g2, b2, a2 = b[1], b[2], b[3], alphaB or b[4] or 1
    else r2, g2, b2, a2 = Theme.Unpack(b, alphaB) end

    return r1 + (r2 - r1) * p, g1 + (g2 - g1) * p, b1 + (b2 - b1) * p, a1 + (a2 - a1) * p
end

function Motion:Driver()
    if self.driver then return self.driver end

    local driver = CreateFrame("Frame", nil, UIParent)
    driver:SetScript("OnUpdate", function(_, elapsed) Motion:Step(elapsed) end)
    driver:Hide()

    self.driver = driver
    return driver
end

local function Finish(tween)
    pcall(tween.apply, 1)
    if tween.done then pcall(tween.done) end
end

--- Run `apply(p)` with p going 0 to 1 over `duration` seconds.
--
-- `owner` and `slot` name the tween: a new one for the same owner and slot
-- replaces the old, so hovering on and off quickly never leaves two fighting.
-- opts: delay (seconds before it starts), done (called at the end), ease
-- (a function of p; EaseOut unless given, false for linear).
function Motion:Run(owner, slot, duration, apply, opts)
    opts = opts or {}

    self:Stop(owner, slot)

    local tween = { owner = owner, slot = slot, duration = duration or 0.2,
        apply = apply, done = opts.done, age = -(opts.delay or 0) }

    local ease = opts.ease
    if ease == nil then ease = Motion.EaseOut end
    tween.ease = ease or nil

    if self.Level() == "off" or tween.duration <= 0 then
        Finish(tween)
        return
    end

    -- Drawn at its start now, so nothing flashes at its end for a frame
    -- before the first step.
    pcall(apply, 0)

    self.tweens[#self.tweens + 1] = tween
    self:Driver():Show()
end

local function Fits(tween, owner, slot)
    return tween and tween.owner == owner and (slot == nil or tween.slot == slot)
end

local function StopIn(tweens, owner, slot, finish)
    for index = #tweens, 1, -1 do
        local tween = tweens[index]
        if Fits(tween, owner, slot) then
            table.remove(tweens, index)
            if finish then Finish(tween) end
        end
    end
end

local function RunningIn(tweens, owner, slot)
    for _, tween in ipairs(tweens) do
        if Fits(tween, owner, slot) then return true end
    end
    return false
end

--- Stop a running tween where it is. `finish` lands it at its end first.
--- One tween's end can stop another that waits its turn in the same step.
function Motion:Stop(owner, slot, finish)
    if self.waiting then StopIn(self.waiting, owner, slot, finish) end
    StopIn(self.tweens, owner, slot, finish)
end

--- Whether a tween is running for this owner (and slot, when given).
function Motion:Running(owner, slot)
    return RunningIn(self.tweens, owner, slot)
        or (self.waiting ~= nil and RunningIn(self.waiting, owner, slot))
end

--- Land every running tween at its end. For the tests, and for a window
--- being hidden mid-animation.
function Motion:FinishAll()
    local tweens, waiting = self.tweens, self.waiting
    self.tweens = {}
    for _, tween in ipairs(tweens) do Finish(tween) end
    while waiting and waiting[1] do Finish(table.remove(waiting, 1)) end
    if self.driver then self.driver:Hide() end
end

function Motion:Step(elapsed)
    elapsed = tonumber(elapsed) or 0

    -- Each leaves `waiting` as its turn comes, so Stop finds the ones to come.
    local live = {}
    local waiting = self.tweens
    self.tweens, self.waiting = live, waiting

    while waiting[1] do
        local tween = table.remove(waiting, 1)
        tween.age = tween.age + elapsed

        if tween.age >= 0 then
            local p = math.min(1, tween.age / tween.duration)
            local eased = tween.ease and tween.ease(p) or p
            local ok = pcall(tween.apply, eased)

            if not ok or p >= 1 then
                if ok and tween.done then pcall(tween.done) end
            else
                live[#live + 1] = tween
            end
        else
            live[#live + 1] = tween
        end
    end

    self.waiting = nil

    -- Tweens started from inside an apply or done landed in `live` already.
    if #self.tweens == 0 and self.driver then self.driver:Hide() end
end

--- Ease a number kept on `owner` toward `target`, calling `apply(value)` as
--- it goes. Starts from wherever the last one left it, so a hover that is
--- undone halfway turns round smoothly instead of jumping.
function Motion:Blend(owner, slot, target, duration, apply)
    local from = self:Value(owner, slot)
    if from == target and not self:Running(owner, slot) then
        apply(target)
        return
    end

    self:Run(owner, slot, duration, function(p)
        local value = from + (target - from) * p
        self:SetValue(owner, slot, value)
        apply(value)
    end, { ease = false })
end

-- Blended values, kept here rather than as fields on the frames so they never
-- collide with a frame's own keys.
Motion.values = setmetatable({}, { __mode = "k" })

--- Where Blend last left `owner`'s `slot`: 0 until it has moved.
function Motion:Value(owner, slot)
    local values = self.values[owner]
    return values and values[slot] or 0
end

function Motion:SetValue(owner, slot, value)
    local values = self.values[owner]
    if not values then
        values = {}
        self.values[owner] = values
    end
    values[slot] = value
end

--- Fade a window up as it opens: from clear, and a few pixels low.
--
-- Only the alpha and one point's offset move, so the window's saved spot is
-- never touched: the last step puts back exactly the point it started with.
function Motion:Open(frame, rise)
    if not frame then return end

    -- Opened again before the last opening finished: land that one first,
    -- which puts its point back, or the window would start from the
    -- lowered spot and settle a few pixels further down every time.
    self:Stop(frame, "open", true)

    -- A window with the house glow round it flares as it opens.
    local rest = frame.haloTextures and frame.haloRest
    if rest then
        self:Run(frame, "halo", 0.7, function(p)
            Theme.SetHalo(frame, rest * 3.2 + (rest - rest * 3.2) * p)
        end)
    end

    local level = self.Level()
    if level == "off" then
        frame:SetAlpha(1)
        return
    end

    rise = level == "full" and (rise or 8) or 0

    local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
    local canMove = rise ~= 0 and point ~= nil and type(x) == "number" and type(y) == "number"

    self:Run(frame, "open", level == "full" and 0.2 or 0.12, function(p)
        frame:SetAlpha(p)
        if canMove then
            frame:SetPoint(point, relativeTo, relativePoint, x, y - rise * (1 - p))
        end
    end)
end

--------------------------------------------------------------------------------
-- Reading the client
--------------------------------------------------------------------------------

--- Whether the mouse is on `frame` and the frame is on screen. Read in a
--- pcall, as every client value is; a client that cannot say answers no.
local function UnderMouse(frame)
    local ok, over = pcall(function() return frame:IsVisible() and frame:IsMouseOver() end)
    return ok and over and true or false
end

--- Every point `region` hangs from, as SetPoint takes them, or nil when one
--- of them cannot be read. A client that will not count them gets the
--- first, which is all most labels have.
local function Points(region)
    local ok, count = pcall(function() return region:GetNumPoints() end)
    count = ok and tonumber(count) or 1

    local points = {}
    for index = 1, math.max(1, count) do
        local point, relativeTo, relativePoint, x, y = region:GetPoint(index)
        if not (point and type(x) == "number" and type(y) == "number") then return nil end
        points[index] = { point, relativeTo, relativePoint, x, y }
    end
    return points
end

--------------------------------------------------------------------------------
-- Button
--------------------------------------------------------------------------------

local HOVER_TIME = 0.12

--- A button in the house style.
--
-- opts: width, height; primary (the bronze face and bright gold words, for
-- the one button on a screen that does the main thing); danger (red label and
-- edge, for a close button); labelKey (the label's resting colour).
function Widgets.CreateButton(parent, text, onClick, opts)
    opts = opts or {}

    local button = CreateFrame("Button", nil, parent)
    button:SetSize(opts.width or 80, opts.height or 22)

    -- Bronze Plate (2026-12-04): every button is a dark metal face, lighter
    -- at the top, in a 1 px edge with gold words. The main button
    -- (opts.primary) wears bronze in a metal edge with a bright top edge
    -- and bright gold words; the rest a plain plate in the border color.
    -- Under the mouse the edge and words brighten; no glow. A danger
    -- button keeps red words and edge on the dark face.
    local Look = ns.BlizzardLook
    local blizzard = Look and Look.DressesButtons()
    local primary = opts.primary and true or false
    local edgeKey = opts.danger and "loss" or primary and "metal" or "border"
    local edgeAlpha = opts.danger and 0.7 or 1
    local hotEdge = opts.danger and "loss" or "accent"
    local topKey = opts.danger and "loss" or primary and "accent" or edgeKey
    local hotTop = opts.danger and "loss" or primary and "accentHi" or hotEdge
    local restLabel = opts.danger and "loss" or primary and "accentHi" or "accent"
    local labelHot = opts.danger and "loss" or "accentHi"
    -- The Blizzard window style keeps the game's red button with its gold
    -- label (UI/BlizzardLook.lua), as before.
    if blizzard then
        restLabel = opts.danger and "loss" or "gilt"
        labelHot = opts.danger and "loss" or { 1, 0.953, 0.784 }
    end
    local labelKey = opts.labelKey or restLabel

    button.background = Theme.Fill(button, "plateBottom")
    Theme.Border(button, edgeKey, opts.danger and edgeAlpha or nil)
    button.sheen = Theme.TopSheen(button)
    Theme.PlateSheen(button.sheen, primary)

    button.label = Theme.CreateLabel(button, "small", labelKey, "CENTER")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    -- A "+", "-" or "x" is drawn in our own marks, in the label's place.
    if ns.HouseKit and ns.HouseKit.Sign then ns.HouseKit.Sign(button, button.label, text) end
    Theme.PlateLabel(button.label)
    -- Its words sit on its own face, so a see-through panel's outline
    -- (Theme.WordsOverWorld) would only smudge them. A face that fades with
    -- the panel's glass gives them the outline back (SeeThrough:AddGlass).
    Theme.KeepOwnLook(button.label, true)
    button.background.plateLabel = button.label

    -- Never narrower than its text: the game's font runs wider than a width
    -- picked by eye.
    local function Fit(value)
        button:SetWidth(math.max(opts.width or 80, Theme.TextWidth("small", value) + 12))
    end
    Fit(text)

    --- The label, `p` of the way to its hover colour. A dim label (a
    --- stepper at the end of its range) stays dim: there is nothing to press.
    local function ApplyLabelColor(p)
        if labelKey == "dim" then
            button.label:SetTextColor(Theme.Unpack("dim"))
        else
            button.label:SetTextColor(Motion.Mix(labelKey, labelHot, p or 0))
        end
    end

    --- How lit the button is: 0 at rest, 1 under the mouse.
    local function Light(p)
        p = p or 0
        Theme.PaintPlate(button.background, primary, p, rawget(button, "held"))

        local r, g, b, a = Motion.Mix(edgeKey, hotEdge, p, edgeAlpha, 1)
        for _, edge in ipairs(button.borderTextures or {}) do
            edge:SetColorTexture(r, g, b, a)
        end
        local top = button.borderTextures and button.borderTextures[1]
        if top then top:SetColorTexture(Motion.Mix(topKey, hotTop, p, edgeAlpha, 1)) end

        ApplyLabelColor(p)
    end
    button.Light = Light

    button:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, HOVER_TIME, Light)
    end)

    button:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, HOVER_TIME * 1.5, Light)
    end)

    -- The label dips a pixel while held, so a click feels pressed. Every
    -- point it hangs from moves together, or a label held at both ends
    -- would tilt; and wherever it was put (a caller may have moved it
    -- beside an icon), it goes back to exactly there.
    button:SetScript("OnMouseDown", function(self)
        -- Already held with another mouse button: dipped once is enough.
        -- Taking the dipped spot as the rest sank the label a pixel a time.
        -- Held is what the Blizzard style's pressed art reads.
        self.held = true
        Light(Motion:Value(self, "hover"))
        if rawget(self, "restPoints") then return end

        local points = Points(self.label)
        if not points then return end

        self.restPoints = points
        for _, p in ipairs(points) do self.label:SetPoint(p[1], p[2], p[3], p[4], p[5] - 1) end
    end)

    local function Release(self)
        local wasHeld = rawget(self, "held")
        self.held = nil
        if wasHeld then Light(Motion:Value(self, "hover")) end
        local rest = rawget(self, "restPoints")
        if not rest then return end

        self.restPoints = nil
        for _, p in ipairs(rest) do self.label:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
    end

    button:SetScript("OnMouseUp", Release)
    -- Hidden while held (the click closed its window), the mouse-up never
    -- comes: let go, or the label would stay a pixel low from then on.
    -- Hidden under the mouse, no leave comes either: put the light out, or
    -- a close button is still lit when its panel opens again.
    button:SetScript("OnHide", function(self)
        Release(self)
        Motion:Stop(self, "hover")
        Motion:SetValue(self, "hover", 0)
        Light(0)
    end)

    if onClick then button:SetScript("OnClick", onClick) end

    function button:SetText(value)
        self.label:SetText(value)
        Fit(value)
    end

    --- The label's resting colour, for a button whose text means something
    --- (a goal's "23/40" in gold); nil puts back the button's own.
    function button:SetLabelColor(key)
        labelKey = key or opts.labelKey or restLabel
        ApplyLabelColor(Motion:Value(self, "hover"))
    end

    Light(0)
    if blizzard then Look.Button(button) end

    return button
end

--------------------------------------------------------------------------------
-- Drop-down
--
-- Pets' (itself Tradeskills'), for the word choices in Settings: the owner,
-- 2026-10-23, drop-downs, never < > pickers.
--------------------------------------------------------------------------------

local MENU_ROWS = 12
local MENU_ROW_HEIGHT = 20

--- A box that opens a menu of options, each { text, value }; a click on one
--- picks it and calls onSelect(value, option). opts.width sets the box's
--- width; Widgets.DropdownWidth measures one that fits every option.
function Widgets.CreateDropdown(parent, options, onSelect, opts)
    opts = opts or {}

    local dropdown = Theme.CreatePanel(parent, "row")
    dropdown:SetSize(opts.width or 140, 22)
    dropdown:EnableMouse(true)
    Theme.TopSheen(dropdown)

    local label = Theme.CreateLabel(dropdown, "small", "text")
    label:SetPoint("LEFT", 6, 0)
    label:SetPoint("RIGHT", -18, 0)
    dropdown.label = label

    -- An option may carry small columns on its right (`option.columns`,
    -- each { text, color = { r, g, b }, w }, the first at the far right),
    -- shown in its menu line and in the box once picked: a level range
    -- and a drop chance, say.
    local function ColumnsWidth(option)
        local width = 0
        for _, column in ipairs(option and option.columns or {}) do width = width + (column.w or 40) + 6 end
        return width
    end
    local function DrawColumns(holder, labels, option, right, dim)
        local x = right
        for index, column in ipairs(option and option.columns or {}) do
            local text = labels[index]
            if not text then
                text = Theme.CreateLabel(holder, "small", "muted")
                text:SetJustifyH("RIGHT")
                labels[index] = text
            end
            text:ClearAllPoints()
            text:SetPoint("RIGHT", holder, "RIGHT", -x, 0)
            text:SetWidth(column.w or 40)
            text:SetText(column.text or "")
            local c = column.color
            if dim then
                text:SetTextColor(Theme.Unpack("dim"))
            elseif c then
                text:SetTextColor(c[1], c[2], c[3], 1)
            else
                text:SetTextColor(Theme.Unpack("muted"))
            end
            text:Show()
            x = x + (column.w or 40) + 6
        end
        for index = #(option and option.columns or {}) + 1, #labels do labels[index]:Hide() end
    end
    dropdown.columnLabels = {}

    -- The arrow: the family's down chevron (tools/make_gem_marks.py),
    -- drawn where the solid arrow of four bars stood (7 wide, 4 tall, its
    -- middle 9.5 in from the box's right edge). A client not restarted
    -- since that art came keeps the bars.
    local arrow = {}
    local kit = ns.HouseKit
    if kit and kit.HasArt and kit.HasArt("ChevronDown") then
        local chevron = dropdown:CreateTexture(nil, "ARTWORK")
        chevron:SetSize(12, 12)
        chevron:SetPoint("CENTER", dropdown, "RIGHT", -9.5, 0)
        chevron:SetTexture(MARK_ART .. "ChevronDown")
        chevron:SetVertexColor(Theme.Unpack("muted"))
        chevron.isChevron = true
        arrow[1] = chevron
    else
        for row = 0, 3 do
            local bar = dropdown:CreateTexture(nil, "ARTWORK")
            bar:SetSize(7 - row * 2, 1)
            bar:SetPoint("TOPLEFT", dropdown, "RIGHT", -13 + row, 2 - row)
            bar:SetColorTexture(Theme.Unpack("muted"))
            arrow[#arrow + 1] = bar
        end
    end

    local menu = Theme.CreatePanel(parent, "panel", "borderLit")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -2)
    menu:SetPoint("TOPRIGHT", dropdown, "BOTTOMRIGHT", 0, -2)
    menu:EnableMouse(true)
    menu:Hide()
    dropdown.menu = menu

    -- The first option a long menu shows, and a slim bar saying how far
    -- through the list that is.
    menu.first = 1
    local thumb = menu:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(3)
    thumb:SetColorTexture(Theme.Unpack("borderLit"))
    thumb:Hide()

    dropdown.options = options or {}
    dropdown.selected = nil

    local entries = {}
    dropdown.entries = entries

    local function Rebuild()
        local count = #dropdown.options
        local shown = math.min(count, MENU_ROWS)
        local scrolls = count > shown
        menu.first = math.max(1, math.min(menu.first or 1, count - shown + 1))

        for index, option in ipairs(dropdown.options) do
            local entry = entries[index]
            if not entry then
                entry = CreateFrame("Button", nil, menu)
                entry:SetHeight(MENU_ROW_HEIGHT)
                if opts.glass then
                    -- Dark glass, like every list: glass and glassAlt in
                    -- turn, a line under each, a gold edge under the mouse.
                    entry.fill = Theme.Fill(entry, "glass", nil, "BACKGROUND")
                    local rule = entry:CreateTexture(nil, "BORDER")
                    rule:SetPoint("BOTTOMLEFT")
                    rule:SetPoint("BOTTOMRIGHT")
                    rule:SetHeight(1)
                    rule:SetColorTexture(Theme.Unpack("border", 0.6))
                    Widgets.RowLight(entry)
                    entry:SetScript("OnEnter", function(self) Widgets.SetRowLight(self, 1) end)
                    entry:SetScript("OnLeave", function(self) Widgets.SetRowLight(self, 0) end)
                else
                    -- Drawn in full and faded with SetAlpha: made with a colour
                    -- alpha of 0, no hover ever showed (Tradeskills).
                    entry.highlight = Theme.Fill(entry, "rowHover", nil, "ARTWORK")
                    entry.highlight:SetAlpha(0)
                    local function Light(value) entry.highlight:SetAlpha(value) end
                    entry:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.08, Light) end)
                    entry:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.15, Light) end)
                end
                entry.label = Theme.CreateLabel(entry, "small", "text")
                entry.label:SetPoint("LEFT", 8, 0)
                entry.label:SetPoint("RIGHT", -8, 0)
                entry.columns = {}
                entry.mark = Theme.AccentStripe(entry, 2)
                -- Above the hover, which is near solid in glass.
                entry.mark:SetDrawLayer("ARTWORK", 1)
                entry.mark:Hide()
                -- An option may carry a one-sentence hover (`option.tip`),
                -- under its name.
                local enter, leave = entry:GetScript("OnEnter"), entry:GetScript("OnLeave")
                entry:SetScript("OnEnter", function(self)
                    if enter then enter(self) end
                    local option = self.option
                    if option and option.tip and GameTooltip then
                        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                        GameTooltip:AddLine(option.text, Theme.Unpack("heading"))
                        GameTooltip:AddLine(option.tip, 1, 1, 1, true)
                        GameTooltip:Show()
                    end
                end)
                entry:SetScript("OnLeave", function(self)
                    if leave then leave(self) end
                    if self.option and self.option.tip and GameTooltip then GameTooltip:Hide() end
                end)
                entries[index] = entry
            end

            local slot = index - menu.first
            if slot >= 0 and slot < shown then
                local y = -4 - slot * MENU_ROW_HEIGHT
                entry:SetPoint("TOPLEFT", 1, y)
                entry:SetPoint("TOPRIGHT", scrolls and -7 or -1, y)
                entry.label:SetText(option.text)
                entry.label:SetPoint("RIGHT", -8 - ColumnsWidth(option), 0)
                DrawColumns(entry, entry.columns, option, 8, false)
                if rawget(entry, "fill") then
                    local r, g, b, a = Theme.Unpack(slot % 2 == 0 and "glass" or "glassAlt")
                    entry.fill:SetColorTexture(r, g, b, a)
                    if opts.glass and option.value == dropdown.selected then
                        entry.fill:SetColorTexture(Theme.Unpack("glassActive"))
                    end
                end
                local on = option.value == dropdown.selected
                entry.label:SetTextColor(Theme.Unpack(on and "accent" or "text"))
                entry.mark:SetShown(on)
                entry.option = option
                entry:Show()
            else
                entry:Hide()
            end

            entry:SetScript("OnClick", function()
                -- A choice (Widgets.CreateChoice) calls its own onChange.
                if rawget(dropdown, "Pick") then return dropdown:Pick(option.value) end
                dropdown:SetValue(option.value)
                menu:Hide()
                if onSelect then onSelect(option.value, option) end
            end)
        end
        for index = count + 1, #entries do entries[index]:Hide() end

        menu:SetHeight(math.max(8, shown * MENU_ROW_HEIGHT + 8))

        thumb:SetShown(scrolls)
        if scrolls then
            local track = shown * MENU_ROW_HEIGHT
            local size = math.max(12, math.floor(track * shown / count))
            local offset = math.floor((track - size) * (menu.first - 1) / (count - shown) + 0.5)
            thumb:SetHeight(size)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOPRIGHT", -2, -4 - offset)
        end
    end

    --- New options; the choice stays when it is still one of them.
    function dropdown:SetOptions(newOptions)
        self.options = newOptions or {}
        local value = self.options[1] and self.options[1].value
        for _, option in ipairs(self.options) do
            if option.value == self.selected then value = self.selected break end
        end
        self:SetValue(value)
        if menu:IsShown() then Rebuild() end
    end

    --- Show `value` as the choice, without calling onSelect.
    function dropdown:SetValue(value)
        self.selected = value
        for _, option in ipairs(self.options) do
            if option.value == value then
                label:SetText(option.text)
                label:SetPoint("RIGHT", -18 - ColumnsWidth(option), 0)
                DrawColumns(self, self.columnLabels, option, 18, rawget(self, "greyed"))
                return
            end
        end
        label:SetText(opts.placeholder or "")
        label:SetPoint("RIGHT", -18, 0)
        DrawColumns(self, self.columnLabels, nil, 18)
    end

    --- Greyed out: drawn dim in its place, and a click does nothing.
    function dropdown:SetEnabled(on)
        self.greyed = not on
        if self.greyed then menu:Hide() end
        label:SetTextColor(Theme.Unpack(self.greyed and "dim" or "text"))
        self:SetValue(self.selected)
    end

    function dropdown:IsEnabled()
        return not rawget(self, "greyed")
    end

    function dropdown:GetValue()
        return self.selected
    end

    --- How wide the open list must be to show every option in full.
    local function MenuWidth()
        local widest = 0
        for _, option in ipairs(dropdown.options) do
            local ok, w = pcall(Theme.TextWidth, "small", option.text)
            w = ok and tonumber(w) or 0
            widest = math.max(widest, math.ceil(w) + 16 + ColumnsWidth(option))
        end
        if #dropdown.options > MENU_ROWS then widest = widest + 6 end
        return widest + 2
    end

    --- Down from the box, or up from it when the screen has no room below.
    --- A list wider than its box keeps the box's left edge, or its right
    --- edge when the screen has no room to the right.
    local function Place()
        local up = false
        pcall(function()
            local scale = dropdown:GetEffectiveScale()
            local need = (menu:GetHeight() + 2) * scale
            local below = dropdown:GetBottom() * scale
            local above = UIParent:GetTop() * UIParent:GetEffectiveScale() - dropdown:GetTop() * scale
            up = below < need and above >= need
        end)
        menu:ClearAllPoints()
        local box = tonumber(dropdown:GetWidth()) or 0
        local need = MenuWidth()
        local v, y = up and "BOTTOM" or "TOP", up and 2 or -2
        local edge = up and "TOP" or "BOTTOM"
        if need <= box then
            menu:SetPoint(v .. "LEFT", dropdown, edge .. "LEFT", 0, y)
            menu:SetPoint(v .. "RIGHT", dropdown, edge .. "RIGHT", 0, y)
            return
        end
        local left = true
        pcall(function()
            local scale = dropdown:GetEffectiveScale()
            local right = dropdown:GetLeft() * scale + need * scale
            left = right <= UIParent:GetRight() * UIParent:GetEffectiveScale()
        end)
        local side = left and "LEFT" or "RIGHT"
        menu:SetWidth(need)
        menu:SetPoint(v .. side, dropdown, edge .. side, 0, y)
    end

    -- The menu opens on UIParent at the box's own scale, so a window
    -- that scrolls (Settings) never cuts it off at its edge.
    local function Lift()
        pcall(function()
            if menu:GetParent() ~= UIParent then menu:SetParent(UIParent) end
            local mine, screen = dropdown:GetEffectiveScale(), UIParent:GetEffectiveScale()
            if mine and screen and screen > 0 then menu:SetScale(mine / screen) end
        end)
    end

    function dropdown:Toggle()
        if menu:IsShown() then
            menu:Hide()
            return
        end
        if rawget(self, "greyed") then return end
        Lift()
        -- A long menu opens with the choice in view, near its middle.
        menu.first = 1
        for index, option in ipairs(self.options) do
            if option.value == self.selected then
                menu.first = index - math.floor(MENU_ROWS / 2)
                break
            end
        end
        Rebuild()
        Place()
        -- A window that sets its own strata (One Window does) takes the
        -- menu down with it, so lift it back on top each time it opens.
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:Show()
        menu:Raise()
        Motion:Run(menu, "open", 0.12, function(p) menu:SetAlpha(p) end)
    end

    dropdown:SetScript("OnMouseDown", function(self) self:Toggle() end)

    -- The wheel moves a long menu a row at a time.
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function(_, delta)
        local count = #dropdown.options
        if count <= MENU_ROWS then return end
        local step = (tonumber(delta) or 0) > 0 and -1 or 1
        local first = math.max(1, math.min(count - MENU_ROWS + 1, menu.first + step))
        if first ~= menu.first then
            menu.first = first
            Rebuild()
        end
    end)

    -- A click anywhere else closes the menu, as the game's own menus do. The
    -- event is asked for only while the menu is open, and inside a pcall: a
    -- client that does not know it raises, and the menu then stays open
    -- until picked from or clicked shut.
    menu:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnEvent", function(self)
        if self:IsMouseOver() or dropdown:IsMouseOver() then return end
        self:Hide()
    end)

    -- Its window closing takes the menu with it.
    dropdown:SetScript("OnHide", function() menu:Hide() end)

    --- How lit the box is under the mouse: its edge and its arrow.
    local function Light(p)
        local r, g, b = Motion.Mix("border", "borderLit", p)
        for _, edge in ipairs(dropdown.borderTextures or {}) do edge:SetColorTexture(r, g, b, 1) end
        local ar, ag, ab = Motion.Mix("muted", "accent", p)
        for _, bar in ipairs(arrow) do
            if rawget(bar, "isChevron") then bar:SetVertexColor(ar, ag, ab, 1) else bar:SetColorTexture(ar, ag, ab, 1) end
        end
    end
    dropdown:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Light) end)
    dropdown:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.18, Light) end)

    dropdown:SetValue(nil)
    return dropdown
end

--- A drop-down in a stepper's place, for a setting that picks one of a
--- few words (the owner, 2026-10-23: drop-downs, never < > pickers). It
--- takes a stepper's opts (min, max, step, value, format, onChange) and
--- answers its calls: SetValue(value, silent), GetValue() and .text, so a
--- row swaps one for the other and nothing else changes. Number boxes stay
--- steppers. choice:Pick(value) is what a click on a line of its menu does.
function Widgets.CreateChoice(parent, opts)
    opts = opts or {}
    local step = opts.step or 1
    local low = opts.min or 0
    local high = opts.max or 100

    local function Clamp(value)
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end
    local function Words(value)
        return opts.format and opts.format(value) or tostring(value)
    end

    local options = {}
    for value = low, high, step do
        options[#options + 1] = { text = Words(value), value = value }
    end

    local choice = Widgets.CreateDropdown(parent, options, nil,
        { width = opts.width or Widgets.DropdownWidth(options, 100) })
    choice.text = choice.label

    local Show = choice.SetValue
    function choice:SetValue(value, silent)
        self.value = Clamp(tonumber(value) or low)
        -- The words are read again each time, since some follow the game
        -- (a level, a spec) and not only the value.
        for _, option in ipairs(self.options) do option.text = Words(option.value) end
        Show(self, self.value)
        if not silent and opts.onChange then opts.onChange(self.value) end
    end

    function choice:GetValue()
        return self.value
    end

    function choice:Pick(value)
        if self.menu then self.menu:Hide() end
        if Clamp(tonumber(value) or low) ~= self.value then self:SetValue(value) end
    end

    choice:SetValue(opts.value or low, true)
    return choice
end

--- A dropdown width that fits every option's words, never below `least`.
function Widgets.DropdownWidth(options, least)
    local widest = 0
    for _, option in ipairs(options or {}) do
        widest = math.max(widest, Theme.TextWidth("small", option.text))
    end
    return math.max(least or 0, math.ceil(widest) + 30)
end

--------------------------------------------------------------------------------
-- Search box
--------------------------------------------------------------------------------

--- An edit box with placeholder text.
--
-- onChange fires on every keystroke so results follow typing; onAccept fires on
-- Enter. Escape clears focus rather than the text, because losing what you
-- typed on a mis-key is worse than an extra keystroke.
--
-- opts.plain leaves out the magnifier and the clear button, for a small box
-- that is not a search: the room they keep is most of a narrow box.
function Widgets.CreateSearchBox(parent, placeholder, onChange, onAccept, opts)
    opts = opts or {}
    local inset = opts.plain and 6 or 26

    local holder = Theme.CreatePanel(parent, "row", "border")
    holder:SetHeight(24)

    -- Sunk into the window, and glowing gold while it has the keyboard
    -- (Titanforged, as Tradeskills' search box).
    if Theme.Recess then Theme.Recess(holder) end
    if Theme.Halo then Theme.Halo(holder, 6, 0) end

    -- The magnifying glass, so the box reads as search at a glance.
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 7, 0)
    ns.HouseKit.SearchArt(icon)
    icon:SetVertexColor(Theme.Unpack("muted"))
    icon:SetShown(not opts.plain)
    holder.icon = icon

    local box = CreateFrame("EditBox", nil, holder)
    box:SetPoint("TOPLEFT", inset, 0)
    box:SetPoint("BOTTOMRIGHT", -inset, 0)
    box:SetAutoFocus(false)
    box:SetFont(Theme.FONT, Theme.sizes.normal, "")
    box:SetTextColor(Theme.Unpack("text"))
    if ns.GlassLook and ns.GlassLook.ShadeWords then ns.GlassLook.ShadeWords(box) end
    box:SetMaxLetters(80)

    local hint = Theme.CreateLabel(holder, "normal", "dim")
    hint:SetPoint("LEFT", inset, 0)
    hint:SetText(placeholder or "")
    holder.hint = hint

    -- Clears what you typed in one click, and only shows when there is
    -- something to clear.
    local clear = CreateFrame("Button", nil, holder)
    clear:SetSize(20, 20)
    clear:SetPoint("RIGHT", -3, 0)
    local cross = Theme.CreateLabel(clear, "normal", "muted", "CENTER")
    cross:SetPoint("CENTER", 0, 0)
    cross:SetText("x")
    if ns.HouseKit and ns.HouseKit.Sign then ns.HouseKit.Sign(clear, cross, "x") end
    clear:Hide()
    holder.clear = clear

    local function UpdateHint()
        local empty = box:GetText() == ""
        hint:SetShown(empty)
        clear:SetShown(not empty and not opts.plain)
    end

    --- The edge and the magnifier, from how far the mouse and the keyboard
    --- have each eased in: the edge lifts under the mouse and turns gold
    --- while the box has the keyboard, and the keyboard's gold wins.
    local function Paint()
        local hover = Motion:Value(holder, "hover")
        local focus = Motion:Value(holder, "focus")

        local r1, g1, b1 = Motion.Mix("border", "borderLit", hover)
        local r2, g2, b2 = Theme.Unpack("accent")
        local r, g, b = r1 + (r2 - r1) * focus, g1 + (g2 - g1) * focus, b1 + (b2 - b1) * focus
        for _, edge in ipairs(holder.borderTextures or {}) do
            edge:SetColorTexture(r, g, b, 1 - 0.2 * focus)
        end
        if rawget(holder, "haloTextures") then Theme.SetHalo(holder, 0.3 * focus) end

        icon:SetVertexColor(Motion.Mix("muted", "accent", math.max(focus, hover * 0.4)))
    end

    --- The mouse came onto part of the box or left it. Lit while it is
    --- anywhere on the box: going from the margin onto the text, or onto
    --- the x, is a leave and an enter of their own.
    local function Hover()
        local over = UnderMouse(holder)
        Motion:Blend(holder, "hover", over and 1 or 0, over and 0.12 or 0.18, Paint)
    end

    holder:EnableMouse(true)
    holder:SetScript("OnEnter", Hover)
    holder:SetScript("OnLeave", Hover)
    box:SetScript("OnEnter", Hover)
    box:SetScript("OnLeave", Hover)
    -- The margin answers the mouse now, so a click there (on the
    -- magnifier, say) gives the box the keyboard rather than nothing.
    holder:SetScript("OnMouseDown", function() box:SetFocus() end)

    -- The x lifts to the text colour under the mouse, eased like the rest.
    local function LightCross(p)
        cross:SetTextColor(Motion.Mix("muted", "text", p))
    end
    clear:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, 0.12, LightCross)
        Hover()
    end)
    clear:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, 0.18, LightCross)
        Hover()
    end)

    -- Hidden under the mouse (its window closing, or the x going with the
    -- text it cleared), no leave may come: let go, or it shows again lit.
    local function LetGo(frame, apply)
        Motion:Stop(frame, "hover")
        Motion:SetValue(frame, "hover", 0)
        apply(0)
    end
    holder:SetScript("OnHide", function() LetGo(holder, Paint) end)
    clear:SetScript("OnHide", function() LetGo(clear, LightCross) end)

    box:SetScript("OnEditFocusGained", function()
        Motion:Blend(holder, "focus", 1, 0.15, Paint)
    end)

    box:SetScript("OnEditFocusLost", function()
        Motion:Blend(holder, "focus", 0, 0.2, Paint)
    end)

    box:SetScript("OnTextChanged", function(self, userInput)
        UpdateHint()
        if userInput and onChange then
            onChange(self:GetText())
        end
    end)

    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if onAccept then onAccept(self:GetText()) end
    end)

    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    clear:SetScript("OnClick", function()
        box:SetText("")
        UpdateHint()
        if onChange then onChange("") end
        box:SetFocus()
    end)

    holder.editBox = box

    function holder:SetText(value)
        box:SetText(value or "")
        UpdateHint()
    end

    function holder:GetText()
        return box:GetText()
    end

    function holder:SetFocus()
        box:SetFocus()
    end

    function holder:ClearFocus()
        box:ClearFocus()
    end

    UpdateHint()
    return holder
end

--------------------------------------------------------------------------------
-- Scrollbar
--------------------------------------------------------------------------------

--- The thin bar down a list's right edge: a dark track, and a thumb that is
--- as long as the part of the list on screen and lights gold under the
--- mouse or while dragged.
---
--- Drawn and dragged by hand rather than with the game's Slider: on the
--- Forever client a vertical slider ran the wrong way (dragging the thumb
--- down scrolled the list up, 2026-10-13). Here the thumb sits `value`
--- steps down from the top and follows the cursor while it is held, so
--- down is always down. `onValueChanged(value)` is told of each move the
--- player makes; SetValue from code says nothing.
local function CreateScrollbar(list, thumbKey)
    local scrollbar = CreateFrame("Frame", nil, list)
    scrollbar:SetWidth(8)
    scrollbar:SetPoint("TOPRIGHT", 0, 0)
    scrollbar:SetPoint("BOTTOMRIGHT", 0, 0)
    scrollbar:EnableMouse(true)
    scrollbar.min, scrollbar.max, scrollbar.value = 0, 0, 0
    scrollbar.thumbHeight = 40

    local track = scrollbar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(scrollbar)
    track:SetColorTexture(Theme.Unpack("panel"))

    local thumb = scrollbar:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(Theme.Unpack(thumbKey))
    thumb:SetSize(8, 40)
    thumb:SetPoint("TOP", scrollbar, "TOP", 0, 0)
    scrollbar.thumb = thumb

    -- The Blizzard window style draws the thumb as the game's knob, lit by
    -- tint (UI/BlizzardLook.lua).
    local Look = ns.BlizzardLook
    if Look then Look.Thumb(thumb) end

    local function Light(p)
        if Look and Look.LightThumb(thumb, p >= 0.5) then return end
        thumb:SetColorTexture(Motion.Mix(thumbKey, "accent", p, 1, 0.9))
    end

    --- Pixels the thumb can travel: the bar less the thumb.
    function scrollbar:Room()
        local height = tonumber(self:GetHeight()) or 0
        return math.max(0, height - (self.thumbHeight or 0))
    end

    --- How far down the bar the thumb's top is, in pixels.
    function scrollbar:ThumbTop()
        local span = (self.max or 0) - (self.min or 0)
        if span <= 0 then return 0 end
        return self:Room() * ((self.value or 0) - self.min) / span
    end

    local function Place()
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", scrollbar, "TOP", 0, -scrollbar:ThumbTop())
    end

    function scrollbar:SetMinMaxValues(low, high)
        self.min, self.max = tonumber(low) or 0, math.max(tonumber(low) or 0, tonumber(high) or 0)
        self.value = math.max(self.min, math.min(self.max, self.value or 0))
        Place()
    end

    function scrollbar:SetValue(value)
        value = math.floor((tonumber(value) or 0) + 0.5)
        self.value = math.max(self.min or 0, math.min(self.max or 0, value))
        Place()
    end

    function scrollbar:GetValue() return self.value end

    -- The player moved it: a whole step, and the list told when it changed.
    local function Move(value)
        local before = scrollbar.value
        scrollbar:SetValue(value)
        if scrollbar.value ~= before and scrollbar.onValueChanged then
            scrollbar.onValueChanged(scrollbar.value)
        end
    end

    --- The value that puts the thumb's top `pos` pixels down the bar.
    function scrollbar:ValueAt(pos)
        local room = self:Room()
        if room <= 0 then return self.min or 0 end
        pos = math.max(0, math.min(room, pos))
        return (self.min or 0) + pos / room * ((self.max or 0) - (self.min or 0))
    end

    --- How far down the bar the cursor is, in the bar's own pixels, or nil.
    function scrollbar:CursorDown()
        local top = self:GetTop()
        if type(top) ~= "number" or type(GetCursorPosition) ~= "function" then return nil end
        local _, y = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        if type(y) ~= "number" then return nil end
        if type(scale) ~= "number" or scale <= 0 then scale = 1 end
        return top - y / scale
    end

    --- Press on the bar: on the thumb it is held where it was caught; off
    --- it, the thumb's middle jumps under the cursor. Until the button comes
    --- up the thumb follows the cursor (OnUpdate runs only then).
    function scrollbar:StartDrag()
        if (self.max or 0) <= (self.min or 0) then return end
        local pos = self:CursorDown()
        if not pos then return end
        local top, size = self:ThumbTop(), self.thumbHeight or 0
        if pos >= top and pos <= top + size then
            self.grabAt = pos - top
        else
            self.grabAt = size / 2
            Move(self:ValueAt(pos - self.grabAt))
        end
        self:SetScript("OnUpdate", function(bar)
            local now = bar:CursorDown()
            if now then Move(bar:ValueAt(now - (bar.grabAt or 0))) end
        end)
    end

    function scrollbar:StopDrag()
        self.grabAt = nil
        self:SetScript("OnUpdate", nil)
    end

    scrollbar:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Light) end)
    scrollbar:SetScript("OnLeave", function(self)
        if not self.held then Motion:Blend(self, "hover", 0, 0.2, Light) end
    end)
    scrollbar:SetScript("OnMouseDown", function(self, button)
        if button ~= nil and button ~= "LeftButton" then return end
        self.held = true
        Motion:Blend(self, "hover", 1, 0.08, Light)
        self:StartDrag()
    end)
    scrollbar:SetScript("OnMouseUp", function(self)
        self.held = false
        self:StopDrag()
        local over = type(self.IsMouseOver) == "function" and self:IsMouseOver()
        if not over then Motion:Blend(self, "hover", 0, 0.2, Light) end
    end)

    -- Hidden mid-drag (the list shrank), the mouse-up never comes: let go.
    scrollbar:SetScript("OnHide", function(self)
        self.held = false
        self:StopDrag()
        Motion:Stop(self, "hover")
        Motion:SetValue(self, "hover", 0)
        Light(0)
    end)

    scrollbar:SetScript("OnSizeChanged", function() Place() end)

    --- Size the thumb for `visible` of `total` rows on screen.
    function scrollbar:SizeThumb(visible, total)
        local height = tonumber(self:GetHeight())
        if not (height and height > 0 and total and total > 0) then return end
        self.thumbHeight = math.max(18, math.min(height, height * visible / total))
        thumb:SetHeight(self.thumbHeight)
        Place()
    end

    return scrollbar
end

-- Other windows (UI/Export.lua) wear the same bar.
Widgets.CreateScrollbar = CreateScrollbar

--------------------------------------------------------------------------------
-- Fade
--------------------------------------------------------------------------------

--- A soft fade over one cut edge of a scrolling list, drawn above its rows
--- in the colour behind them (`key`), so a list with more above or below
--- fades out rather than stopping hard. The caller anchors it. Nil where
--- the client has no gradients: a flat band would only hide a row.
function Widgets.CreateFade(parent, side, key, height)
    if type(CreateColor) ~= "function" then return nil end

    local fade = CreateFrame("Frame", nil, parent)
    fade:SetFrameLevel(parent:GetFrameLevel() + 12)
    fade:SetHeight(height or 16)

    local texture = fade:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints(fade)
    texture:SetColorTexture(1, 1, 1, 1)

    local r, g, b = Theme.Unpack(key or "panel")
    local solid, clear = CreateColor(r, g, b, 0.95), CreateColor(r, g, b, 0)
    local ok
    if side == "TOP" then
        ok = pcall(texture.SetGradient, texture, "VERTICAL", clear, solid)
    else
        ok = pcall(texture.SetGradient, texture, "VERTICAL", solid, clear)
    end
    if not ok then return nil end

    fade:EnableMouse(false)
    fade:Hide()
    return fade
end

--------------------------------------------------------------------------------
-- Row list
--------------------------------------------------------------------------------

--- The light a row wears under the mouse, built on `row` once: a lifted
--- wash, a thin gold edge down its left so your place in a long list is easy
--- to keep, and a soft gold light bleeding off that edge into the row.
--- Unlit until Widgets.SetRowLight lights it.
function Widgets.RowLight(row)
    -- Filled at full strength and hidden with SetAlpha: a texture whose
    -- colour is clear stays clear whatever alpha it is given later, which
    -- is how the hover went missing.
    row.highlight = Theme.Fill(row, "glassHover", nil, "BORDER")
    row.highlight:SetAlpha(0)

    row.edge = row:CreateTexture(nil, "OVERLAY")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    row.edge:SetColorTexture(Theme.Unpack("accentHi"))
    row.edge:SetAlpha(0)

    -- Titanforged: a soft gold wash fading across the row from its left, as
    -- Tradeskills' rows light. Both gold lights hide at rest and are lit by
    -- Theme.LightGradient: faded with SetAlpha alone they stayed on every
    -- row in game.
    row.lightWash = row:CreateTexture(nil, "BORDER", nil, 1)
    row.lightWash:SetAllPoints(row)
    row.lightWash:Hide()

    row.bleed = row:CreateTexture(nil, "BORDER", nil, 1)
    row.bleed:SetPoint("TOPLEFT", 2, 0)
    row.bleed:SetPoint("BOTTOMLEFT", 2, 0)
    row.bleed:SetWidth(18)
    pcall(row.bleed.SetBlendMode, row.bleed, "ADD")
    row.bleed:Hide()
end

--- How lit a row from Widgets.RowLight is: 0 at rest, 1 under the mouse.
--- In glass the wash is half as strong (UI/GlassLook.lua, HOVER_WASH).
function Widgets.SetRowLight(row, value)
    row.highlight:SetAlpha(value)
    row.edge:SetAlpha(value)
    local Glass = ns.GlassLook
    local wash = (Glass and Glass.On and Glass.On() and Glass.HOVER_WASH) or 0.10
    Theme.LightGradient(row.bleed, "HORIZONTAL", "accent", 0.18, 0, value)
    Theme.LightGradient(row.lightWash, "HORIZONTAL", "accent", wash, 0, value)
end

--- The small red close gem on a panel that keeps its own frame (the Kills &
--- Loot and Goals panels): Titanforged's gem, sized for a title bar, its
--- glow scaled with it. The flat red "X" where the gem art is not loaded.
function Widgets.HeaderCloseGem(parent, onClick, size)
    size = size or 18
    local Titanforged = ns.Titanforged
    local close = Titanforged.CloseGem(parent, onClick)
    close:SetSize(size, size)
    if close.glow then close.glow:SetSize(size * 2.2, size * 2.2) end
    close:ClearAllPoints()
    return close
end

--- A scrolling list that recycles row frames.
--
-- Each row has a set of children the caller builds once and fills per row,
-- which is what a table of columns needs. Only the rows on screen exist, so the length of the data does
-- not change the cost of drawing it.
--
-- @param opts
--   rowHeight  pixel height of one row
--   createRow  function(row)            -- build the row's children once
--   updateRow  function(row, data, i)   -- fill a row with data
--   onClick    function(data, button)
--   itemOf     function(data) -> itemID, link  -- a row that is an item:
--              Shift-click links it in chat, Ctrl-click tries it on
--              (Widgets.ItemClick), before onClick
--   onEnter    function(row, data)      -- the mouse came onto a row
--   onLeave    function(row)
--   onRefresh  function(list, shown, visible)
function Widgets.CreateRowList(parent, opts)
    opts = opts or {}

    local list = CreateFrame("Frame", nil, parent)
    local rowHeight = opts.rowHeight or 20

    list.data = {}
    list.rows = {}
    list.offset = 0

    local scrollbar = CreateScrollbar(list, "metal")

    list.scrollbar = scrollbar

    -- The cut edges fade while there is more above or below.
    local fadeTop = Widgets.CreateFade(list, "TOP", opts.fadeKey, 14)
    local fadeBottom = fadeTop and Widgets.CreateFade(list, "BOTTOM", opts.fadeKey, 14)
    if fadeBottom then
        fadeTop:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
        fadeTop:SetPoint("TOPRIGHT", scrollbar, "TOPLEFT", -6, 0)
        fadeBottom:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", 0, 0)
        fadeBottom:SetPoint("BOTTOMRIGHT", scrollbar, "BOTTOMLEFT", -6, 0)
        list.fadeTop, list.fadeBottom = fadeTop, fadeBottom
    end

    local function VisibleRowCount()
        local height = list:GetHeight()
        if not height or height <= 0 then return 0 end
        return math.floor(height / rowHeight)
    end

    -- The row under the mouse, from its OnEnter to its OnLeave.
    local hovered

    --- How lit a row is: 0 at rest, 1 under the mouse.
    local Lit = Widgets.SetRowLight

    local function Unlight(row)
        Motion:Stop(row, "hover")
        Motion:SetValue(row, "hover", 0)
        Lit(row, 0)
    end

    --- The mouse is on `row`: light it, and let the caller show its tooltip.
    local function Enter(row)
        hovered = row
        if row.data and row.data.type ~= "spacer" then
            Motion:Blend(row, "hover", 1, 0.08, function(value) Lit(row, value) end)
        else
            Unlight(row)
        end
        if row.data and opts.onEnter then opts.onEnter(row, row.data) end
    end

    local function AcquireRow(index)
        local row = list.rows[index]
        if row then return row end

        row = CreateFrame("Button", nil, list)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("RIGHT", scrollbar, "LEFT", -6, 0)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        -- Dark glass: every other row a shade apart, with a fine line under
        -- each, so the rows read as separate.
        row.stripe = Theme.Fill(row, "glass")
        row.line = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.line:SetPoint("BOTTOMLEFT")
        row.line:SetPoint("BOTTOMRIGHT")
        row.line:SetHeight(1)
        row.line:SetColorTexture(Theme.Unpack("border", 0.6))

        -- The wash, the gold edge and the gold light that come up under the
        -- mouse.
        Widgets.RowLight(row)

        if opts.createRow then
            opts.createRow(row)
        end

        -- Callers hook hovering through opts rather than HookScript on the
        -- row: SetScript here would replace a hook set in createRow.
        row:SetScript("OnEnter", Enter)

        row:SetScript("OnLeave", function(self)
            if hovered == self then hovered = nil end
            Motion:Blend(self, "hover", 0, 0.18, function(value) Lit(self, value) end)
            if opts.onLeave then opts.onLeave(self) end
        end)

        row:SetScript("OnClick", function(self, button)
            if self.data and opts.itemOf and button == "LeftButton" then
                local itemID, link = opts.itemOf(self.data)
                if (itemID or link) and Widgets.ItemClick(itemID, link) then return end
            end
            if self.data and opts.onClick then
                opts.onClick(self.data, button)
            end
        end)

        list.rows[index] = row
        return row
    end

    function list:MaxOffset()
        return math.max(0, #self.data - VisibleRowCount())
    end

    function list:Refresh()
        local visible = VisibleRowCount()
        local maxOffset = self:MaxOffset()

        if self.offset > maxOffset then self.offset = maxOffset end
        if self.offset < 0 then self.offset = 0 end

        -- Asked before the rows change: one emptied below is hidden, and a
        -- hidden row is under no mouse.
        local stillOver = hovered and UnderMouse(hovered)

        for index = 1, visible do
            local row = AcquireRow(index)
            local data = self.data[index + self.offset]

            row.data = data
            row.dataIndex = index + self.offset

            -- A row handed new data starts unlit, except the one under the
            -- mouse, which is lit again for its new data below.
            if not (stillOver and row == hovered) then Unlight(row) end

            if data then
                -- Banding follows the row's place on screen rather than its
                -- index in the data, so the stripes do not crawl as you scroll.
                row.stripe:SetColorTexture(Theme.Unpack(index % 2 == 0 and "glassAlt" or "glass"))

                if opts.updateRow then
                    opts.updateRow(row, data, index + self.offset)
                end

                row:Show()
            else
                row:Hide()
            end
        end

        for index = visible + 1, #self.rows do
            self.rows[index]:Hide()
        end

        -- A scroll or a redraw hands the row under a still mouse new data,
        -- and no OnEnter comes for that: it went dark, and its tooltip
        -- still spoke of the last row. Leave and enter it again, as if the
        -- mouse had just come onto what it shows now.
        if hovered then
            local row = hovered
            hovered = nil
            if stillOver and opts.onLeave then opts.onLeave(row) end
            if stillOver and row.data and row:IsShown() then
                Enter(row)
            else
                Unlight(row)
            end
        end

        -- Set from here, so not taken as the player's move.
        scrollbar:SetMinMaxValues(0, maxOffset)
        scrollbar:SetValue(self.offset)
        scrollbar:SetShown(maxOffset > 0)
        scrollbar:SizeThumb(visible, #(self.data or self.lines))

        if fadeBottom then
            fadeTop:SetShown(self.offset > 0)
            fadeBottom:SetShown(self.offset < maxOffset)
        end

        if opts.onRefresh then
            opts.onRefresh(self, #self.data, visible)
        end
    end

    --- New rows. `keepPlace` keeps the list scrolled where it was (a redraw
    --- of the same results after a kill, a heading folded); otherwise it
    --- starts from the top.
    function list:SetData(data, keepPlace)
        self.data = data or {}
        if not keepPlace then self.offset = 0 end
        self:Refresh()
    end

    --- Bring the rows on screen in one after another, top down: a new set
    --- of results arriving rather than appearing. Full effects only. With
    --- `firstStays` the top row is there at once: it takes the place of a
    --- loading bar, and fading in it would blink dark.
    function list:Arrive(firstStays)
        if Motion.Level() ~= "full" then return end

        local shown = 0
        for index, row in ipairs(self.rows) do
            if index == 1 and firstStays then
                Motion:Stop(row, "arrive")
                row:SetAlpha(1)
                shown = 1
            elseif row:IsShown() and row.data then
                shown = shown + 1
                local delay = math.min(shown - 1, 14) * 0.02
                Motion:Run(row, "arrive", 0.22, function(p) row:SetAlpha(p) end,
                    { delay = delay })
            end
        end
    end

    function list:Scroll(delta)
        self.offset = self.offset - (delta * 3)
        self:Refresh()
    end

    scrollbar.onValueChanged = function(value)
        local wanted = math.floor(value + 0.5)
        if wanted ~= list.offset then
            list.offset = wanted
            list:Refresh()
        end
    end

    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        list:Scroll(delta)
    end)

    return list
end

--------------------------------------------------------------------------------
-- Loading bar
--------------------------------------------------------------------------------

-- The bar in the place of a list's first line while the list is worked out
-- over frames (the owner, 2026-12-28, from a mockup): gold filling from the
-- left, with "Loading: 53%" on it. A list that is nearly there shows none,
-- so the bar never flashes: it stays away for LOADING_QUIET seconds, then
-- comes only when the pace says LOADING_WORTH seconds or more are left, on
-- LOADING_SURE frames in a row.
Widgets.LOADING_HEIGHT = 20
Widgets.LOADING_QUIET = 0.25
Widgets.LOADING_WORTH = 0.5
Widgets.LOADING_SURE = 3
-- The end of the work is the list itself, so the bar stops short of full.
Widgets.LOADING_MOST = 0.99

--- A loading bar on `parent`, for the caller to place. `share()` says how
--- much is done, 0 to 1, nil when it can't say just now, or false when
--- nothing is being worked out any more.
--   bar:Begin()    the list is being worked out; nothing changes when the
--                  bar already runs
--   bar:Restart()  the work began again from its start
--   bar:Finish()   the list is here, or gone; true when the bar was seen
function Widgets.CreateLoadingBar(parent, share)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(Widgets.LOADING_HEIGHT)
    bar.running = false
    bar:Hide()

    -- What is seen, apart from the frame that counts the time.
    local face = CreateFrame("Frame", nil, bar)
    face:SetAllPoints(bar)
    face:Hide()
    bar.face = face

    local track = Theme.Fill(face, "glassAlt")
    local line = face:CreateTexture(nil, "BACKGROUND", nil, 1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)

    local fill = face:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT")
    fill:SetPoint("BOTTOMLEFT", 0, 1)
    bar.fill = fill

    local stripe = face:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(2)

    local edge = face:CreateTexture(nil, "ARTWORK", nil, 1)
    edge:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    edge:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    edge:SetWidth(2)
    bar.edge = edge

    local words = Theme.CreateLabel(face, "small", "accentHi")
    words:SetPoint("LEFT", 8, 0)
    bar.words = words

    -- Every color by its key, each time the bar comes up.
    local function Paint()
        track:SetColorTexture(Theme.Unpack("glassAlt"))
        -- As the list's own lines and headings draw them.
        line:SetColorTexture(Theme.Unpack("border", 0.6))
        stripe:SetColorTexture(Theme.Unpack("accent", 0.8))
        edge:SetColorTexture(Theme.Unpack("accentHi"))
        words:SetTextColor(Theme.Unpack("accentHi"))
        bar.past = nil
    end

    -- The gold, softer while its bright end is still under the words.
    local function Gold(past)
        if past == bar.past then return end
        bar.past = past
        local game = ns.BlizzardLook and ns.BlizzardLook.On()
        Theme.LightGradient(fill, "HORIZONTAL", "accent", game and 0.34 or 0.20, game and past and 0.74 or 0.52, 1)
    end

    -- The fill moves every frame; the words only with the whole number.
    local function Draw()
        local width = (tonumber(bar:GetWidth()) or 0) * bar.done
        local percent = math.floor(bar.done * 100 + 0.0001)
        if percent ~= bar.percent then
            bar.percent = percent
            local text = L.Format("Loading: %d%%", percent)
            words:SetText(text)
            bar.wordsEnd = 8 + Theme.TextWidth("small", text) + 8
        end
        -- No bright line through the words.
        local past = width > bar.wordsEnd
        Gold(past)
        edge:SetShown(past)
        fill:SetShown(width >= 1)
        if width >= 1 then fill:SetWidth(width) end
    end

    -- The quiet start and the pace are counted from here.
    local function Watch()
        bar.waited, bar.from, bar.sure = 0, false, 0
    end

    function bar:Begin()
        if self.running then return end
        self.running = true
        self.done, self.percent = 0, nil
        Watch()
        face:Hide()
        self:Show()
    end

    function bar:Restart()
        if not self.running then return end
        self.done = 0
        Watch()
    end

    function bar:Finish()
        local seen = self.running and face:IsShown()
        self.running = false
        face:Hide()
        self:Hide()
        return seen and true or false
    end

    function bar:Step(elapsed)
        local part = share()
        if part == false then self:Finish() end
        if not part then return end
        -- Never backward, whatever the count does.
        self.done = math.max(self.done, math.min(Widgets.LOADING_MOST, part))

        if not face:IsShown() then
            self.waited = self.waited + (tonumber(elapsed) or 0)
            self.from = self.from or part
            local moved = part - self.from
            local left = moved > 0 and (1 - part) * self.waited / moved or math.huge
            self.sure = left >= Widgets.LOADING_WORTH and self.sure + 1 or 0
            if self.waited < Widgets.LOADING_QUIET or self.sure < Widgets.LOADING_SURE then return end
            Paint()
            face:Show()
        end
        Draw()
    end

    bar:SetScript("OnUpdate", function(self, elapsed) self:Step(elapsed) end)
    -- The tab was away and is back: the quiet start again.
    bar:SetScript("OnShow", function()
        Watch()
        face:Hide()
    end)
    return bar
end

--------------------------------------------------------------------------------
-- Filter chip
--------------------------------------------------------------------------------

--- A small toggle used in a row of filters. Selected chips carry the accent,
--- and a gold line with a soft glow along their foot (opts.noUnderline for
--- chips that have a sliding line of their own, like the window's tabs).
function Widgets.CreateChip(parent, text, onClick, opts)
    opts = opts or {}
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(18)

    chip.background = Theme.Fill(chip, "row")
    Theme.Border(chip, "metal", 0.7)

    chip.label = Theme.CreateLabel(chip, "tiny", "muted", "CENTER")
    chip.label:SetPoint("CENTER")
    -- In the glass look a chip's words read in Title Case.
    Theme.TitleWords(chip.label)
    chip.label:SetText(text)
    local glass = rawget(chip.label, "titleWords") and true or false

    local under, glow
    if not opts.noUnderline then
        under = chip:CreateTexture(nil, "OVERLAY")
        under:SetHeight(1)
        under:SetPoint("BOTTOMLEFT", 3, 1)
        under:SetPoint("BOTTOMRIGHT", -3, 1)
        under:SetColorTexture(Theme.Unpack("accent"))
        under:SetAlpha(0)

        glow = chip:CreateTexture(nil, "ARTWORK")
        glow:SetHeight(5)
        glow:SetPoint("BOTTOMLEFT", 1, 1)
        glow:SetPoint("BOTTOMRIGHT", -1, 1)
        Theme.SetGradientAlpha(glow, "VERTICAL", "accent", 0.3, 0)
        pcall(glow.SetBlendMode, glow, "ADD")
        glow:SetAlpha(0)
    end

    -- Sized to its text, so a row of chips packs tightly whatever the labels.
    chip:SetWidth(math.max(34, Theme.TextWidth("tiny", glass and ns.Util.Heading(text) or text) + 16))

    -- The All chip holds false; everything else holds a kind. Either way the
    -- caller gets nil or a string back, never an absent field.
    function chip:GetFilterKind()
        return self.filterKind or nil
    end

    -- Two things light a chip, each eased on its own: being selected (gold)
    -- and being under the mouse (a lift, only while not selected).
    local function Paint()
        local on = Motion:Value(chip, "selected")
        local hover = Motion:Value(chip, "hover") * (1 - on)

        local r, g, b = Motion.Mix("row", "rowActive", on)
        if glass then
            -- Picked, a dark face with a faint gold tint, never a bright
            -- gold one (the glass look's picked chip).
            local fr, fg, fb = Theme.Unpack("row") -- house-ok: a chip face, not a list row
            local ar, ag, ab = Theme.Unpack("accent")
            local tint = 0.16 * on
            r, g, b = fr + (ar - fr) * tint, fg + (ag - fg) * tint, fb + (ab - fb) * tint
        end
        local hr, hg, hb = Theme.Unpack("rowHover")
        chip.background:SetColorTexture(r + (hr - r) * hover, g + (hg - g) * hover,
            b + (hb - b) * hover, 1)

        -- In the house metal (Titanforged): a dim gold edge at rest, the
        -- lit gold of a hovered button's edge once chosen.
        local lr, lg, lb = Motion.Mix("muted", "accentHi", on)
        local tr, tg, tb = Theme.Unpack("text")
        chip.label:SetTextColor(lr + (tr - lr) * hover, lg + (tg - lg) * hover,
            lb + (tb - lb) * hover)

        local er, eg, eb, ea = Motion.Mix("metal", "accentHi", on, 0.7, 0.8)
        for _, edge in ipairs(chip.borderTextures or {}) do
            edge:SetColorTexture(er, eg, eb, ea)
        end

        if under then
            under:SetAlpha(on)
            glow:SetAlpha(on)
        end
    end

    function chip:SetSelected(selected)
        local was = self.selected
        self.selected = selected and true or false

        -- The first draw, and a chip that is already where it should be,
        -- land at once; only a change eases.
        if was == nil then
            Motion:SetValue(self, "selected", self.selected and 1 or 0)
            Paint()
            return
        end

        Motion:Blend(self, "selected", self.selected and 1 or 0, 0.15, Paint)
    end

    chip:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, 0.1, Paint)
    end)

    chip:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, 0.16, Paint)
    end)

    chip:SetScript("OnClick", function(self)
        if onClick then onClick(self) end
    end)

    chip:SetSelected(false)
    return chip
end

--------------------------------------------------------------------------------
-- Tab strip
--------------------------------------------------------------------------------

-- Room either side of a tab's name, and the narrowest a tab gets, when the
-- tabs are sized to their names.
local TAB_PAD = 20
local TAB_MIN = 56

--- Widths for tabs sized to their names: each name measured with room either
--- side, and what is left of `room` shared out, a little each, so a strip of
--- a few tabs does not stretch them wide. Nil when a name cannot be measured,
--- or when they do not all fit `room`.
local function NameWidths(buttons, room)
    local widths, total = {}, 0
    for index, button in ipairs(buttons) do
        local width = Theme.TextWidth(button.labelSize, button.label:GetText())
        if not width or width <= 0 then return nil end
        widths[index] = math.max(TAB_MIN, math.ceil(width) + TAB_PAD)
        total = total + widths[index]
    end

    if room and total > room then return nil end

    local extra = room and math.min(24, math.floor((room - total) / #buttons)) or 0
    for index in ipairs(widths) do widths[index] = widths[index] + extra end
    return widths
end

-- Hanging tabs (opts.hanging): how tall a tab is, and how far the one
-- showing reaches up over the window's rim to join it.
local HANG_HEIGHT = 26
local HANG_JOIN = 5

--- The metal edge round a hanging tab: down both sides and along the foot.
local function HangingEdges(button)
    local Gradient = ns.Titanforged.Gradient
    local metalLo, metal = { 0.357, 0.267, 0.086 }, { 0.690, 0.545, 0.235 }
    local hi = { 0.941, 0.831, 0.541 }

    local function Edge(a, b, width, height)
        local edge = button:CreateTexture(nil, "BORDER", nil, 2)
        edge:SetPoint(a)
        edge:SetPoint(b)
        if width then edge:SetWidth(width) else edge:SetHeight(height) end
        return edge
    end

    local left = Edge("TOPLEFT", "BOTTOMLEFT", 2)
    local right = Edge("TOPRIGHT", "BOTTOMRIGHT", 2)
    local foot = Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    button.edges = { left, right, foot }

    Gradient(left, "VERTICAL", hi, metalLo)
    Gradient(right, "VERTICAL", metal, metalLo)
    Gradient(foot, "HORIZONTAL", metal, hi)
end

--- A row of tabs, Tradeskills' tab strip. Each tab is { key, text, width };
--- a tab given no width is as wide as its name needs, and opts.width is the
--- room all of them have. opts.hanging hangs them below the strip's top
--- edge, as the game's own windows wear their tabs (Titanforged): anchor the
--- strip's top to the window's bottom.
function Widgets.CreateTabStrip(parent, tabs, onSelect, opts)
    opts = opts or {}
    local hanging = opts.hanging and true or false

    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(28)

    strip.tabs = {}
    -- False rather than nil until set: Farmer's test frames answer a field
    -- they were never given.
    strip.selected = false
    strip.lineX, strip.lineWidth = false, false

    -- In the Blizzard window style a resting tab's name is the game's gold,
    -- and hanging tabs wear the character window's tab art.
    local Look = ns.BlizzardLook
    local blizzard = Look and Look.On()
    local restKey = blizzard and "gilt" or "muted"

    --- How lit a tab is under the mouse, 0 to 1: its wash, its underline
    --- and its label.
    local function Hover(button, p)
        button.hover:SetAlpha(p)
        button.underline:SetAlpha(p)
        if strip.selected ~= button.key then
            button.label:SetTextColor(Motion.Mix(restKey, "text", p))
        end
    end

    for index, tab in ipairs(tabs) do
        local button = CreateFrame("Button", nil, strip)
        button:SetHeight(hanging and HANG_HEIGHT or 28)

        button.background = Theme.Fill(button, "panel")
        button.hover = Theme.Fill(button, "rowHover", 0.45, "BORDER")
        button.hover:SetAlpha(0)

        if hanging then
            HangingEdges(button)
            -- Each tab glows faintly gold when it is the one showing.
            if Theme.Halo then Theme.Halo(button, 6, 0) end
        end

        -- The tab showing sits in a soft gold light rising from its line.
        button.lit = button:CreateTexture(nil, "BORDER", nil, 1)
        button.lit:SetAllPoints(button)
        Theme.SetGradientAlpha(button.lit, "VERTICAL", "accent", hanging and 0.28 or 0.14, 0)
        button.lit:Hide()

        -- Under the mouse, a faint line along the tab's foot echoes the gold
        -- one under the tab showing. It is inset from the tab's edges and
        -- drawn on the tab, below the layer the gold line rides on, so the
        -- gold line passes over it as it slides, and the tab showing never
        -- lights its own.
        button.underline = button:CreateTexture(nil, "ARTWORK")
        button.underline:SetPoint("BOTTOMLEFT", 10, 0)
        button.underline:SetPoint("BOTTOMRIGHT", -10, 0)
        button.underline:SetHeight(1)
        button.underline:SetColorTexture(Theme.Unpack("muted"))
        button.underline:SetAlpha(0)

        -- A step smaller on a narrow tab given its width, so its name stays
        -- inside it. Tabs sized to their names are sized below.
        button.labelSize = tab.width and tab.width < 90 and "small" or "normal"
        button.label = Theme.CreateLabel(button, button.labelSize, restKey, "CENTER")
        button.label:SetPoint("CENTER", 0, 0)
        button.label:SetText(tab.text)

        if blizzard and hanging then Look.Tab(button) end

        button.key = tab.key
        button.fixedWidth = tab.width or false
        -- A tab marked right sits flush with the strip's right end (Settings
        -- is always last there, the owner 2026-10-27).
        button.right = tab.right and true or false
        button.shownFn = type(tab.shown) == "function" and tab.shown or false
        button.standing = true

        button:SetScript("OnClick", function(self)
            strip:Select(self.key)
            if onSelect then onSelect(self.key) end
        end)

        button:SetScript("OnEnter", function(self)
            if strip.selected == self.key then return end
            Motion:Blend(self, "hover", 1, 0.12, function(p) Hover(self, p) end)
        end)

        button:SetScript("OnLeave", function(self)
            Motion:Blend(self, "hover", 0, 0.18, function(p) Hover(self, p) end)
        end)

        strip.tabs[index] = button
    end

    -- A tab given `shown` (a function) stands only while it answers true;
    -- strip:Relayout() lays the tabs out again when that changes (Farmer's
    -- Farms tab, only while Saved Farms is ticked).
    local function Standing(button)
        if not button.shownFn then return true end
        local ok, shown = pcall(button.shownFn)
        return ok and shown and true or false
    end

    local packed = 1
    local gap = hanging and 3 or 0
    local room = opts.width

    local function PlaceRight(width)
        local full = packed
        if hanging and type(width) == "number" and width > packed then
            local right = width
            for index = #strip.tabs, 1, -1 do
                local button = strip.tabs[index]
                if button.right and button.standing then
                    right = right - button.span
                    button.left = right
                    right = right - gap
                    full = width
                end
            end
        end
        strip:SetWidth(full)
        for _, button in ipairs(strip.tabs) do
            if button.right and hanging and button.standing then
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", button.left, 0)
            end
        end
    end

    local function Layout()
        -- Tabs given no width are as wide as their names, at the full size
        -- when all of them fit opts.width and a step smaller when not. When
        -- a name cannot be measured they share the room equally.
        local sized, left = {}, opts.width
        for _, button in ipairs(strip.tabs) do
            button.standing = Standing(button)
            button:SetShown(button.standing)
            if button.standing then
                if button.fixedWidth then
                    if left then left = left - button.fixedWidth end
                else
                    sized[#sized + 1] = button
                end
            end
        end

        local widths = {}
        if #sized > 0 then
            -- Shrunk for a strip that was fuller: back to the full size
            -- before they are measured again.
            for _, button in ipairs(sized) do
                if button.shrunk then
                    button.shrunk, button.labelSize = nil, "normal"
                    button.label:SetFont(Theme.FONT, Theme.sizes.normal, "")
                end
            end
            local named = NameWidths(sized, left)
            if not named then
                for _, button in ipairs(sized) do
                    button.labelSize, button.shrunk = "small", true
                    button.label:SetFont(Theme.FONT, Theme.sizes.small, "")
                end
                named = NameWidths(sized, left)
            end

            for index, button in ipairs(sized) do
                widths[button] = named and named[index]
                    or (left and math.min(96, math.floor(left / #sized)) or 96)
            end
        end

        -- Hanging tabs stand a little apart, so each reads as its own tab.
        local x = 0
        for _, button in ipairs(strip.tabs) do
            if button.standing then
                local width = button.fixedWidth or widths[button]
                button:ClearAllPoints()
                if hanging then
                    button:SetPoint("TOPLEFT", x, 0)
                    width = math.max(1, width - gap)
                else
                    button:SetPoint("BOTTOMLEFT", x, 0)
                end
                button:SetWidth(width)
                button.left, button.span = x, width
                x = x + width + gap
            end
        end

        -- Tabs marked right move to the far end of the strip, keeping their
        -- order, when the strip has room for them. Again when the window it
        -- hangs from changes width (strip:SetRoom).
        packed = math.max(x, 1)
        PlaceRight(room)
    end
    Layout()

    -- One gold line for the whole strip, gliding to the tab picked, with a
    -- soft glow over it. Both ride on a layer of their own above the tabs:
    -- drawn on the strip itself they sat under every tab's fill (a frame's
    -- children draw over it) and never showed.
    local layer = CreateFrame("Frame", nil, strip)
    layer:SetAllPoints(strip)
    local ok, level = pcall(strip.GetFrameLevel, strip)
    if ok and type(level) == "number" then layer:SetFrameLevel(level + 3) end
    pcall(layer.EnableMouse, layer, false)
    strip.lineLayer = layer

    local line = layer:CreateTexture(nil, "OVERLAY")
    line:SetHeight(2)
    line:SetColorTexture(Theme.Unpack("accent"))
    line:Hide()
    strip.line = line

    local glow = layer:CreateTexture(nil, "ARTWORK")
    glow:SetHeight(7)
    glow:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", -2, 0)
    glow:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 2, 0)
    Theme.SetGradientAlpha(glow, "VERTICAL", "accent", 0.32, 0)
    pcall(glow.SetBlendMode, glow, "ADD")
    glow:Hide()
    strip.lineGlow = glow
    if blizzard and hanging then Look.TabStrip(strip) end

    --- Put the line under `button`, sliding there from wherever it is now,
    --- so a tab picked mid-slide turns the line round rather than making it
    --- jump back first.
    local function MarkTab(button)
        local fromX, fromWidth = strip.lineX or button.left, strip.lineWidth or button.span
        local still = fromX == button.left and fromWidth == button.span

        line:Show()
        glow:Show()

        -- Hung from the tab it is heading for, so it lands exactly under it;
        -- only the distance still to go is worked out.
        Motion:Run(line, "slide", still and 0 or 0.22, function(p)
            local x = fromX + (button.left - fromX) * p
            local width = fromWidth + (button.span - fromWidth) * p
            strip.lineX, strip.lineWidth = x, width

            line:ClearAllPoints()
            line:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", x - button.left, 0)
            line:SetWidth(math.max(1, width))
        end)
    end

    -- Pick a tab afresh, its gold line set straight under it.
    local function Repick(key)
        strip.selected = false
        strip.lineX, strip.lineWidth = false, false
        if key then strip:Select(key) end
    end

    --- A tab's `shown` answer changed: lay the tabs out again and keep the
    --- one picked, else the first.
    function strip:Relayout()
        Layout()
        local picked = self.selected
        for _, button in ipairs(self.tabs) do
            if button.key == picked and not button.standing then picked = self.tabs[1] and self.tabs[1].key end
        end
        Repick(picked)
    end

    function strip:SetRoom(width)
        room = width
        PlaceRight(width)
        Repick(self.selected)
    end

    function strip:Select(key)
        self.selected = key

        for _, button in ipairs(self.tabs) do
          if button.standing then
            local active = button.key == key
            button.selected = active
            Motion:Stop(button, "hover")
            Motion:SetValue(button, "hover", 0)
            button.hover:SetAlpha(0)
            button.underline:SetAlpha(0)
            button.lit:SetShown(active)
            button.label:SetTextColor(Theme.Unpack(active and (hanging and "accentHi" or "accent") or restKey))
            button.background:SetColorTexture(Theme.Unpack(active and "header" or (hanging and "window" or "panel")))
            if hanging then
                -- The tab showing is taller, reaching up over the window's
                -- rim so it joins the window, and glows.
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", strip, "TOPLEFT", button.left, active and HANG_JOIN or 0)
                button:SetHeight(HANG_HEIGHT + (active and HANG_JOIN or 0))
                if rawget(button, "haloTextures") then Theme.SetHalo(button, active and 0.22 or 0) end
            end
            if active then MarkTab(button) end
            if blizzard then Look.SelectTab(button, active) end
          end
        end
    end

    return strip
end

--------------------------------------------------------------------------------
-- Checkbox
--------------------------------------------------------------------------------

--- A square toggle with its label beside it. Ported from the tradeskills addon
--- so the two settings pages feel the same under the mouse.
function Widgets.CreateCheckbox(parent, text, onToggle, initial)
    local checkbox = CreateFrame("Button", nil, parent)
    checkbox:SetHeight(18)

    local box = CreateFrame("Frame", nil, checkbox)
    box:SetSize(14, 14)
    box:SetPoint("LEFT")
    -- A small dark well in a gold edge, glowing when ticked (Titanforged,
    -- as Tradeskills' boxes).
    box.background = Theme.Fill(box, "well")
    Theme.Border(box, "metal")
    if Theme.Halo then Theme.Halo(box, 4, 0) end

    local tick = box:CreateTexture(nil, "OVERLAY")
    tick:SetPoint("CENTER")
    tick:SetSize(8, 8)
    tick:SetColorTexture(Theme.Unpack("accentHi"))

    local label = Theme.CreateLabel(checkbox, "small", "text")
    label:SetPoint("LEFT", box, "RIGHT", 6, 0)
    label:SetText(text)

    checkbox.label = label
    checkbox.box = box
    checkbox:SetWidth(Theme.TextWidth("small", text) + 24)
    checkbox.checked = initial and true or false
    checkbox.disabled = false

    --- The box and its label, from its state and from how far the mouse has
    --- eased in. A ticked box wears a gold edge, so its state shows at a
    --- glance and not only by the small mark; an unticked one lifts under
    --- the mouse; the label eases to gold. A disabled one does not answer
    --- the mouse.
    local function Paint()
        local hover = checkbox.disabled and 0 or Motion:Value(checkbox, "hover")
        tick:SetShown(checkbox.checked)

        local r, g, b, a
        if checkbox.checked then
            r, g, b, a = Theme.Unpack("accentHi", checkbox.disabled and 0.4 or 1)
        else
            r, g, b, a = Motion.Mix("metal", "accent", hover)
        end
        for _, edge in ipairs(box.borderTextures or {}) do edge:SetColorTexture(r, g, b, a) end

        if rawget(box, "haloTextures") then
            local glow = checkbox.checked and not checkbox.disabled and 0.3 or 0.15 * hover
            Theme.SetHalo(box, glow)
        end

        label:SetTextColor(Motion.Mix(checkbox.disabled and "dim" or "text", "accent", hover))
    end

    function checkbox:SetChecked(value)
        self.checked = value and true or false
        Paint()
    end

    function checkbox:GetChecked()
        return self.checked
    end

    --- A disabled box keeps showing its state but ignores clicks, for a
    --- setting this client cannot honour.
    function checkbox:SetDisabled(disabled)
        self.disabled = disabled and true or false
        -- In the Blizzard style the house tick stays put out.
        if not rawget(self, "blizzardBox") then tick:SetAlpha(self.disabled and 0.4 or 1) end
        Paint()
    end

    checkbox:SetScript("OnClick", function(self)
        if self.disabled then return end
        self:SetChecked(not self.checked)

        -- Ticking pops the mark in from small, a touch past size and back.
        if self.checked then
            Motion:Run(self, "tick", 0.22, function(p)
                local size = math.max(1, 8 * p)
                tick:SetSize(size, size)
            end, { ease = Motion.EaseOutBack })
        end

        if onToggle then onToggle(self.checked) end
    end)

    checkbox:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, 0.12, Paint)
    end)

    checkbox:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, 0.18, Paint)
    end)

    Paint()
    -- The Blizzard window style: the game's own box and tick.
    if ns.BlizzardLook and ns.BlizzardLook.Checkbox(checkbox, box, tick) then
        checkbox.blizzardBox = true
    end
    return checkbox
end

--------------------------------------------------------------------------------
-- Switch, pick bar and toggle chips (Settings, the owner said yes 2026-11-29)
--------------------------------------------------------------------------------

-- The same in all five addons' Widgets.lua; a fix to one belongs in all.
-- The art is the goal arrow's pill and the game's round mask, both already
-- shipped, so no file is added.
local SWITCH_ART = ([[Interface\AddOns\%s\Media\Arrow\]]):format(tostring((...) or ""))
local SWITCH_ROUND = [[Interface\CharacterFrame\TempPortraitAlphaMask]]
local SWITCH_WIDTH, SWITCH_HEIGHT, KNOB = 36, 18, 12

Widgets.SWITCH_WIDTH = SWITCH_WIDTH

--- A pill drawn in three slices, so it stretches to any width and keeps
--- round ends `height` tall.
local function PillSlices(frame, file, layer, sublevel, height)
    local parts = {}
    for index, coords in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
        local texture = frame:CreateTexture(nil, layer, nil, sublevel)
        texture:SetTexture(file)
        pcall(texture.SetTexCoord, texture, coords[1], coords[2], 0, 1)
        parts[index] = texture
    end
    local left, middle, right = parts[1], parts[2], parts[3]
    local cap = math.floor(height / 2)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(cap)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(cap)
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    return parts
end

local function TintSlices(parts, r, g, b, a)
    for _, texture in ipairs(parts) do texture:SetVertexColor(r, g, b, a or 1) end
end

--- A settings row (SettingsPages' Page:Row, Tradeskills' CreateRow) flips
--- the first switch on it when clicked anywhere, so the switch is easy to
--- hit. Only rows that ask for it (`flipsSwitch`) take one.
local function JoinRow(parent, control)
    if type(parent) == "table" and rawget(parent, "flipsSwitch") and not rawget(parent, "rowSwitch") then
        parent.rowSwitch = control
    end
end

--- How wide a control's own label draws `text`. The label is at the Text
--- Size picked now. The shared measure can be older: words measured before
--- the save was read keep Normal's size, so at Larger text a switch came out
--- too narrow and the next knob sat on its words. The wider of the two is
--- used, so a measure that runs wider (an outline) still counts.
local function LabelWidth(label, text)
    local own = 0
    for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        local measure = label[method]
        if own == 0 and type(measure) == "function" then
            local ok, width = pcall(measure, label)
            if ok and type(width) == "number" and width > 0 then own = width end
        end
    end
    local ok, shared = pcall(Theme.TextWidth, "small", text)
    return math.max(own, ok and tonumber(shared) or 0)
end

--- An on and off switch: a small pill with a round knob, gold and to the
--- right when on. It takes CreateCheckbox's calls (SetChecked, GetChecked,
--- SetDisabled, .checked, onToggle(checked)), so a row swaps one for the
--- other and nothing else changes. `text` is optional: the setting's own
--- name says what it does, so Settings passes none.
function Widgets.CreateSwitch(parent, text, onToggle, initial)
    local switch = CreateFrame("Button", nil, parent)
    switch:SetHeight(SWITCH_HEIGHT)

    local track = CreateFrame("Frame", nil, switch)
    track:SetSize(SWITCH_WIDTH, SWITCH_HEIGHT)
    track:SetPoint("LEFT")
    local fill = PillSlices(track, SWITCH_ART .. "Pill", "BACKGROUND", 0, SWITCH_HEIGHT)
    local edge = PillSlices(track, SWITCH_ART .. "PillEdge", "BORDER", 0, SWITCH_HEIGHT)

    local knob = track:CreateTexture(nil, "ARTWORK")
    knob:SetTexture(SWITCH_ROUND)
    knob:SetSize(KNOB, KNOB)

    local label
    -- "" still makes the label, for a list that names its rows later.
    if text ~= nil then
        label = Theme.CreateLabel(switch, "small", "text")
        label:SetPoint("LEFT", track, "RIGHT", 6, 0)
        label:SetText(text)
        switch:SetWidth(SWITCH_WIDTH + 6 + math.ceil(LabelWidth(label, text)) + 2)
    else
        switch:SetWidth(SWITCH_WIDTH)
    end

    switch.label = label
    switch.box = track
    switch.knob = knob
    switch.isSwitch = true
    switch.checked = initial and true or false
    switch.disabled = false

    local travel = SWITCH_WIDTH - KNOB - 6
    local function PlaceKnob(p)
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", track, "LEFT", 3 + travel * p, 0)
    end

    --- Off: a dark well with a metal edge and a grey knob. On: gold with a
    --- bright edge and a pale gold knob. The mouse lifts the edge to gold.
    local function Paint()
        local hover = switch.disabled and 0 or Motion:Value(switch, "hover")
        local fade = switch.disabled and 0.45 or 1
        if switch.checked then
            TintSlices(fill, Theme.Unpack("accent", fade))
            TintSlices(edge, Theme.Unpack("accentHi", fade))
            knob:SetVertexColor(Theme.Unpack("accentHi", fade))
        else
            TintSlices(fill, Theme.Unpack("well", fade))
            local r, g, b = Motion.Mix("metal", "accent", hover)
            TintSlices(edge, r, g, b, fade)
            knob:SetVertexColor(Theme.Unpack("muted", fade))
        end
        if label then
            label:SetTextColor(Motion.Mix(switch.disabled and "dim" or "text", "accent", hover))
        end
    end

    function switch:SetChecked(value)
        self.checked = value and true or false
        Motion:Stop(self, "knob")
        PlaceKnob(self.checked and 1 or 0)
        Paint()
    end

    function switch:GetChecked()
        return self.checked
    end

    --- Shows its state but ignores clicks, for a setting this client
    --- cannot honour.
    function switch:SetDisabled(disabled)
        self.disabled = disabled and true or false
        Paint()
    end

    switch:SetScript("OnClick", function(self)
        if self.disabled then return end
        self.checked = not self.checked
        Paint()
        -- The knob slides across rather than jumping.
        local from, to = self.checked and 0 or 1, self.checked and 1 or 0
        Motion:Run(self, "knob", 0.16, function(p) PlaceKnob(from + (to - from) * p) end)
        if onToggle then onToggle(self.checked) end
    end)

    switch:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, 0.12, Paint)
    end)
    switch:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, 0.18, Paint)
    end)

    PlaceKnob(switch.checked and 1 or 0)
    Paint()
    JoinRow(parent, switch)
    return switch
end

--- A chip that turns on and off, for a row that picks several things
--- (Open Butler At: Vendors, Mailboxes, The Bank). Gold when on. It takes
--- CreateCheckbox's calls too; set the chips side by side with
--- Widgets.PlaceChips.
function Widgets.CreateToggleChip(parent, text, onToggle, initial)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(SWITCH_HEIGHT)

    local fill = PillSlices(chip, SWITCH_ART .. "Pill", "BACKGROUND", 0, SWITCH_HEIGHT)
    local edge = PillSlices(chip, SWITCH_ART .. "PillEdge", "BORDER", 0, SWITCH_HEIGHT)

    local label = Theme.CreateLabel(chip, "small", "text", "CENTER")
    label:SetPoint("CENTER", 0, 0)
    label:SetText(text or "")
    chip:SetWidth(math.ceil(LabelWidth(label, text or "")) + 22)

    chip.label = label
    chip.isSwitch = true
    chip.checked = initial and true or false
    chip.disabled = false

    local function Paint()
        local hover = chip.disabled and 0 or Motion:Value(chip, "hover")
        local fade = chip.disabled and 0.45 or 1
        if chip.checked then
            TintSlices(fill, Theme.Unpack("accent", fade))
            TintSlices(edge, Theme.Unpack("accentHi", fade))
            label:SetTextColor(Theme.Unpack("ink", fade))
        else
            TintSlices(fill, Theme.Unpack("well", fade))
            local r, g, b = Motion.Mix("borderLit", "accent", hover)
            TintSlices(edge, r, g, b, fade)
            label:SetTextColor(Motion.Mix(chip.disabled and "dim" or "muted", "accent", hover))
        end
    end

    function chip:SetChecked(value)
        self.checked = value and true or false
        Paint()
    end
    function chip:GetChecked() return self.checked end
    function chip:SetDisabled(disabled)
        self.disabled = disabled and true or false
        Paint()
    end

    chip:SetScript("OnClick", function(self)
        if self.disabled then return end
        self:SetChecked(not self.checked)
        if onToggle then onToggle(self.checked) end
    end)
    chip:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Paint) end)
    chip:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.18, Paint) end)

    Paint()
    return chip
end

--- Set chips in a line from `x`, `y` on `parent`, `gap` apart.
function Widgets.PlaceChips(parent, chips, x, y, gap)
    local left = x or 0
    for _, chip in ipairs(chips) do
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", parent, "TOPLEFT", left, y or 0)
        left = left + chip:GetWidth() + (gap or 6)
    end
    return left - (gap or 6)
end

-- How wide a pick bar may grow before it stays a drop-down.
Widgets.PICK_BAR_MAX = 150
local PICK_PAD = 8

local function PickWidth(text)
    local ok, width = pcall(Theme.TextWidth, "small", text or "")
    return math.ceil(ok and tonumber(width) or 0) + PICK_PAD * 2
end

--- Whether `words` fit a pick bar: two to four of them, no wider together
--- than `room`.
function Widgets.FitsPickBar(words, room)
    if #words < 2 or #words > 4 then return false end
    local total = 0
    for _, text in ipairs(words) do total = total + PickWidth(text) end
    return total <= (room or Widgets.PICK_BAR_MAX)
end

--- The bar itself: choices side by side, the picked one in gold. `onPick`
--- runs on a click on a choice not already picked. bar:SetChoices(list of
--- { text, value }) lays them out; bar:ShowPick(value) lights one (none
--- when no choice has that value).
local function NewPickBar(parent, onPick)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(20)
    bar.isPickBar = true
    local RealSetWidth = bar.SetWidth
    bar.options = {}
    bar.segments = {}
    bar.background = Theme.Fill(bar, "well")
    Theme.Border(bar, "metal")

    -- What a drop-down showed, for code that reads the pick's words.
    local words = bar:CreateFontString(nil, "OVERLAY")
    if words.SetFontObject and GameFontNormalSmall then pcall(words.SetFontObject, words, GameFontNormalSmall) end
    words:Hide()
    bar.text = words
    bar.label = words

    local function Paint()
        local greyed = rawget(bar, "greyed")
        for _, segment in ipairs(bar.segments) do
            if segment:IsShown() then
                local picked = segment.value == bar.picked
                local hover = greyed and 0 or Motion:Value(segment, "hover")
                segment.fill:SetShown(picked or hover > 0)
                local Glass = ns.GlassLook
                if picked and Glass and Glass.On() then
                    -- The glass look (UI/GlassLook.lua): a gold tint.
                    Glass.PaintPicked(segment.fill, segment.label, greyed)
                elseif picked then
                    segment.fill:SetColorTexture(Theme.Unpack("accent", greyed and 0.45 or 1))
                    segment.label:SetTextColor(Theme.Unpack("ink"))
                else
                    segment.fill:SetColorTexture(Theme.Unpack("accent", 0.15 * hover))
                    segment.label:SetTextColor(Motion.Mix(greyed and "dim" or "muted", "accentHi", hover))
                end
            end
        end
    end
    bar.Paint = Paint

    local function Segment(index)
        local segment = bar.segments[index]
        if segment then return segment end
        segment = CreateFrame("Button", nil, bar)
        segment.fill = segment:CreateTexture(nil, "BACKGROUND", nil, 1)
        segment.fill:SetAllPoints(segment)
        segment.line = segment:CreateTexture(nil, "BORDER")
        segment.line:SetPoint("TOPLEFT")
        segment.line:SetPoint("BOTTOMLEFT")
        segment.line:SetWidth(1)
        segment.line:SetColorTexture(Theme.Unpack("border"))
        segment.label = Theme.CreateLabel(segment, "small", "muted", "CENTER")
        segment.label:SetPoint("CENTER", 0, 0)
        segment:SetScript("OnClick", function(self)
            if rawget(bar, "greyed") or self.value == bar.picked then return end
            onPick(self.value, self.option)
        end)
        segment:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Paint) end)
        segment:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.18, Paint) end)
        bar.segments[index] = segment
        return segment
    end

    function bar:SetChoices(list)
        self.options = list
        local left = 1
        for index, option in ipairs(list) do
            local segment = Segment(index)
            segment.value, segment.option = option.value, option
            segment.label:SetText(option.text)
            local width = PickWidth(option.text)
            segment:ClearAllPoints()
            segment:SetPoint("TOPLEFT", self, "TOPLEFT", left, -1)
            segment:SetSize(width, 18)
            segment.line:SetShown(index > 1)
            segment:Show()
            left = left + width
        end
        for index = #list + 1, #self.segments do self.segments[index]:Hide() end
        self.naturalWidth = left + 1
        RealSetWidth(self, self.naturalWidth)
        Paint()
    end

    function bar:ShowPick(value)
        self.picked = value
        -- A value no choice has shows the drop-down's placeholder (Mixed).
        local text = rawget(self, "placeholder") or ""
        for _, option in ipairs(self.options) do
            if option.value == value then text = option.text end
        end
        words:SetText(text)
        Paint()
    end

    --- As wide as its words; a caller's width (FitStepper, EvenSteppers)
    --- is left alone so the choices never squeeze.
    function bar:SetWidth() end

    --- Greyed out: drawn dim in its place, and a click does nothing.
    function bar:SetEnabled(on)
        self.greyed = not on
        Paint()
    end

    function bar:IsEnabled()
        return not rawget(self, "greyed")
    end

    return bar
end

--- A stepper as wide as its longest word (moved here from the old
--- Settings pages, 2026-12-04).
function Widgets.FitStepper(stepper, words)
    local widest = 0
    for _, word in pairs(words) do
        local ok, width = pcall(Theme.TextWidth, "small", word)
        if ok and type(width) == "number" and width > widest then widest = width end
    end
    stepper:SetWidth(math.max(100, math.ceil(widest) + 22 * 2 + 4 * 2 + 12))
end

--- A pick bar for two to four short choices (Off, Shift, Always). It takes
--- CreateChoice's opts (min, max, step, value, format, onChange) and answers
--- its calls (SetValue(value, silent), GetValue(), Pick(value), SetEnabled,
--- IsEnabled, .text, .options), so a row swaps one for the other. More
--- choices, or words wider than `opts.maxWidth` (PICK_BAR_MAX), keep the
--- drop-down.
function Widgets.CreatePickBar(parent, opts)
    opts = opts or {}
    local step = opts.step or 1
    local low = opts.min or 0
    local high = opts.max or 100
    local function Words(value)
        return opts.format and opts.format(value) or tostring(value)
    end

    local list = {}
    for value = low, high, step do list[#list + 1] = Words(value) end
    if not Widgets.FitsPickBar(list, opts.maxWidth) then
        if Widgets.CreateChoice then return Widgets.CreateChoice(parent, opts) end
        local options = {}
        for value = low, high, step do options[#options + 1] = { text = Words(value), value = value } end
        local dropdown = Widgets.CreateDropdown(parent, options, function(value)
            if opts.onChange then opts.onChange(value) end
        end, { width = opts.width })
        dropdown:SetValue(opts.value or low)
        return dropdown
    end

    local function Clamp(value)
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end

    local bar
    bar = NewPickBar(parent, function(value) bar:Pick(value) end)

    function bar:SetValue(value, silent)
        self.value = Clamp(tonumber(value) or low)
        -- The words are read again each time, since some follow the game.
        local choices = {}
        for v = low, high, step do choices[#choices + 1] = { text = Words(v), value = v } end
        self:SetChoices(choices)
        self:ShowPick(self.value)
        if not silent and opts.onChange then opts.onChange(self.value) end
    end

    function bar:GetValue()
        return self.value
    end

    function bar:Pick(value)
        if Clamp(tonumber(value) or low) ~= self.value then self:SetValue(value) end
    end

    bar:SetValue(opts.value or low, true)
    return bar
end

--- A pick bar in a drop-down's place: the same arguments as CreateDropdown
--- (options of { text, value }, onSelect(value, option), opts) and its calls
--- (SetValue(value) without onSelect, GetValue, SetOptions, SetEnabled,
--- IsEnabled, .label, .options, .selected). A value no choice has lights
--- none, as the drop-down showed its placeholder. More than four choices,
--- words too wide, headers or a multi pick keep the drop-down.
function Widgets.CreatePickDropdown(parent, options, onSelect, opts)
    opts = opts or {}
    local list = {}
    local plain = not opts.multi
    for _, option in ipairs(options or {}) do
        if option.header then plain = false end
        list[#list + 1] = option.text
    end
    if not (plain and Widgets.FitsPickBar(list, opts.maxWidth)) then
        return Widgets.CreateDropdown(parent, options, onSelect, opts)
    end

    local bar
    bar = NewPickBar(parent, function(value, option)
        bar:SetValue(value)
        if onSelect then onSelect(value, option) end
    end)
    bar.placeholder = opts.placeholder

    function bar:SetValue(value)
        self.selected = value
        self:ShowPick(value)
    end

    function bar:GetValue()
        return rawget(self, "selected")
    end

    --- New options; the choice stays when it is still one of them.
    function bar:SetOptions(newOptions)
        self:SetChoices(newOptions or {})
        local value = self.options[1] and self.options[1].value
        for _, option in ipairs(self.options) do
            if option.value == self.selected then value = self.selected break end
        end
        self:SetValue(value)
    end

    bar:SetChoices(options)
    bar:SetValue(nil)
    return bar
end

--------------------------------------------------------------------------------
-- Stepper
--------------------------------------------------------------------------------

--- [-] value [+], for a number with a small sensible range such as a scale.
--
-- Chosen over a slider: a slider on this client needs a thumb texture and a
-- drag to land on a round number, and a stepper only ever holds values from
-- its own list of steps.
--
-- @param opts
--   min, max, step  the range, in the stored unit
--   format          function(value) -> text shown between the buttons
--   onChange        function(value)
--   typed           a click on the number types one, the wheel steps it
function Widgets.CreateStepper(parent, opts)
    opts = opts or {}

    local stepper = CreateFrame("Frame", nil, parent)
    stepper:SetSize(118, 20)

    local minus = Widgets.CreateButton(stepper, "-", nil, { width = 22, height = 20 })
    minus:SetPoint("LEFT")

    local plus = Widgets.CreateButton(stepper, "+", nil, { width = 22, height = 20 })
    plus:SetPoint("RIGHT")

    local well = Theme.CreatePanel(stepper, "panel", "border")
    well:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    well:SetPoint("RIGHT", plus, "LEFT", -4, 0)
    well:SetHeight(20)
    if Theme.Recess then Theme.Recess(well) end

    local text = Theme.CreateLabel(well, "small", "text", "CENTER")
    text:SetPoint("CENTER")

    stepper.minus = minus
    stepper.plus = plus
    stepper.text = text

    local step = opts.step or 1
    local low = opts.min or 0
    local high = opts.max or 100

    local function Clamp(value)
        -- Snapped to a whole number of steps, so repeated presses never drift
        -- to 0.8999999 and show a value that is not on the list.
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end

    -- With opts.exact a value set from outside is shown as it is (a size
    -- dragged to 87%), only kept in range; the buttons still step to the
    -- next value on the list.
    local function Bound(value)
        return math.max(low, math.min(high, math.floor(value + 0.5)))
    end

    function stepper:SetValue(value, silent)
        value = tonumber(value) or low
        self.value = opts.exact and Bound(value) or Clamp(value)
        text:SetText(opts.format and opts.format(self.value) or tostring(self.value))

        -- Dim at the end of the range; otherwise the buttons' own gold.
        minus:SetLabelColor(self.value <= low and "dim" or nil)
        plus:SetLabelColor(self.value >= high and "dim" or nil)

        if not silent and opts.onChange then opts.onChange(self.value) end
    end

    function stepper:GetValue()
        return self.value
    end

    local function Nudge(direction)
        local wanted = Clamp((stepper.value or low) + direction * step)
        if wanted ~= stepper.value then stepper:SetValue(wanted) end
    end

    minus:SetScript("OnClick", function() Nudge(-1) end)
    plus:SetScript("OnClick", function() Nudge(1) end)

    -- opts.typed: a click on the number lets you type one, and the mouse
    -- wheel steps it, for a number with a long range such as a level.
    -- Enter, Tab or clicking away keeps what was typed (in range), Escape
    -- puts the old one back.
    if opts.typed then
        local box = CreateFrame("EditBox", nil, well)
        box:SetAllPoints(well)
        box:SetAutoFocus(false)
        box:SetFont(Theme.FONT, Theme.sizes.small, "")
        box:SetTextColor(Theme.Unpack("text"))
        box:SetJustifyH("CENTER")
        box:SetMaxLetters(opts.letters or 3)
        box:SetNumeric(true)
        box:EnableMouse(false)
        box:Hide()
        stepper.box = box

        local function Done(keep)
            if not box:IsShown() then return end
            local typed = tonumber(box:GetText())
            box:Hide()
            text:Show()
            if keep and typed then
                local wanted = Bound(typed)
                if wanted ~= stepper.value then stepper:SetValue(wanted) return end
            end
            stepper:SetValue(stepper.value, true)
        end
        stepper.Done = Done

        function stepper:Edit()
            text:Hide()
            box:SetText(tostring(self.value or low))
            box:Show()
            box:SetFocus()
            box:HighlightText()
        end

        box:SetScript("OnEnterPressed", function() Done(true) box:ClearFocus() end)
        box:SetScript("OnTabPressed", function() Done(true) box:ClearFocus() end)
        box:SetScript("OnEscapePressed", function() Done(false) box:ClearFocus() end)
        box:SetScript("OnEditFocusLost", function() Done(true) end)

        well:EnableMouse(true)
        well:SetScript("OnMouseDown", function() stepper:Edit() end)

        stepper:EnableMouseWheel(true)
        stepper:SetScript("OnMouseWheel", function(_, delta)
            Done(true)
            Nudge(delta > 0 and 1 or -1)
        end)
    end

    stepper:SetValue(opts.value or low, true)
    return stepper
end

--------------------------------------------------------------------------------
-- Slider
--------------------------------------------------------------------------------

--- A gradient between two colors ({ r, g, b, a }), left to right or bottom
--- to top, or all `to` where the client has none.
local function Blend(texture, orientation, from, to)
    texture:SetColorTexture(1, 1, 1, 1)
    local ok = type(CreateColor) == "function" and type(texture.SetGradient) == "function"
        and pcall(texture.SetGradient, texture, orientation, CreateColor(unpack(from)), CreateColor(unpack(to)))
    if not ok then texture:SetColorTexture(unpack(to)) end
end

Widgets.SLIDER_TRACK = 120     -- the groove's length
Widgets.SLIDER_SNAP = 4        -- a drag this near the middle lands on it

--- Words, [-], a groove with a knob, [+]: for a number either side of a
--- middle (a count moved left or right of its spot). The knob is dragged, a
--- click on the groove moves it there, and the buttons go one step. At the
--- middle the knob is grey; off it, gold, with gold from the middle to it.
--- Drawn and dragged by hand like the scrollbar above, never with the
--- game's Slider, in the look of the switches.
--
-- @param opts
--   min, max, step  the range, in the stored unit, the same each way
--   value           where it starts
--   format          function(value) -> the words left of the buttons
--   widest          the words' longest values, so nothing moves as they change
--   onChange        function(value), told of each move the player makes
function Widgets.CreateSlider(parent, opts)
    local low, high, step = opts.min, opts.max, opts.step or 1
    local middle = (low + high) / 2
    local slider = CreateFrame("Frame", nil, parent)

    local function Words(value) return opts.format and opts.format(value) or tostring(value) end
    local text = Theme.CreateLabel(slider, "small", "text", "RIGHT")
    local wordsWidth = 0
    for _, value in ipairs(opts.widest or { low, high }) do
        wordsWidth = math.max(wordsWidth, math.ceil(LabelWidth(text, Words(value))) + 2)
    end

    local plus = Widgets.CreateButton(slider, "+", nil, { width = 22, height = 20 })
    plus:SetPoint("RIGHT")
    local track = CreateFrame("Frame", nil, slider)
    track:SetSize(Widgets.SLIDER_TRACK, 20)
    track:SetPoint("RIGHT", plus, "LEFT", -6, 0)
    track:EnableMouse(true)
    local minus = Widgets.CreateButton(slider, "-", nil, { width = 22, height = 20 })
    minus:SetPoint("RIGHT", track, "LEFT", -6, 0)
    text:SetPoint("RIGHT", minus, "LEFT", -10, 0)
    slider:SetSize(wordsWidth + 10 + 22 + 6 + Widgets.SLIDER_TRACK + 6 + 22, 20)
    slider.minus, slider.plus, slider.track, slider.text = minus, plus, track, text

    -- The switches' groove and knob: the diamond in glass, else the pill and
    -- the round knob.
    local Glass = ns.GlassLook
    local diamond = Glass and Glass.On and Glass.On() and Glass.HasArt("knob_on") and Glass.HasArt("knob_off")
    local knob = track:CreateTexture(nil, "ARTWORK")
    local fill = track:CreateTexture(nil, "BORDER", nil, 1)
    local edge, groove
    -- Half the knob as it shows: where its tip stops, and where it is held.
    local half = (diamond and SWITCH_HEIGHT or KNOB) / 2
    if diamond then
        groove = track:CreateTexture(nil, "BACKGROUND", nil, 1)
        groove:SetPoint("LEFT")
        groove:SetPoint("RIGHT")
        groove:SetHeight(SWITCH_HEIGHT / 3)
        local shade = track:CreateTexture(nil, "BACKGROUND", nil, 2)
        shade:SetPoint("TOPLEFT", groove, "TOPLEFT")
        shade:SetPoint("TOPRIGHT", groove, "TOPRIGHT")
        shade:SetHeight(SWITCH_HEIGHT / 10)
        local dark = Glass.COLORS.grooveShade
        Blend(shade, "VERTICAL", { dark[1], dark[2], dark[3], 0 }, dark)
        local lip = track:CreateTexture(nil, "BACKGROUND", nil, 2)
        lip:SetPoint("TOPLEFT", groove, "BOTTOMLEFT")
        lip:SetPoint("TOPRIGHT", groove, "BOTTOMRIGHT")
        lip:SetHeight(1)
        lip:SetColorTexture(unpack(Glass.COLORS.grooveLight))
        fill:SetHeight(SWITCH_HEIGHT / 5)
        knob:SetSize(SWITCH_HEIGHT * 4 / 3, SWITCH_HEIGHT * 4 / 3)
    else
        local pill = CreateFrame("Frame", nil, track)
        pill:SetPoint("LEFT")
        pill:SetPoint("RIGHT")
        pill:SetHeight(8)
        pill:SetFrameLevel(track:GetFrameLevel())
        TintSlices(PillSlices(pill, SWITCH_ART .. "Pill", "BACKGROUND", 0, 8), Theme.Unpack("well"))
        edge = PillSlices(pill, SWITCH_ART .. "PillEdge", "BACKGROUND", 1, 8)
        fill:SetHeight(4)
        knob:SetTexture(SWITCH_ROUND)
        knob:SetSize(KNOB, KNOB)
    end
    -- The gold runs pale toward the knob, as a switch's does.
    local function PaintFill(leftward)
        if not diamond then fill:SetColorTexture(Theme.Unpack("accent")) return end
        local deep, pale = Glass.COLORS.switchFillFrom, Glass.COLORS.switchFillTo
        Blend(fill, "HORIZONTAL", leftward and pale or deep, leftward and deep or pale)
    end
    -- The middle, where the count stands unmoved.
    local notch = track:CreateTexture(nil, "BORDER")
    notch:SetPoint("CENTER")
    notch:SetSize(1, 12)
    notch:SetColorTexture(Theme.Unpack("muted"))
    slider.knob, slider.fill = knob, fill

    --- How far the knob's middle can go each way from the groove's.
    local reach = Widgets.SLIDER_TRACK / 2 - half

    local function Paint()
        local off = slider.value ~= middle
        local hover = Motion:Value(slider, "hover")
        if diamond then
            local r, g, b, a = unpack(Glass.COLORS.groove)
            groove:SetColorTexture(r, g, b, a + 0.07 * hover)
            knob:SetTexture(Glass.MEDIA .. (off and "knob_on" or "knob_off"))
        else
            knob:SetVertexColor(Theme.Unpack(off and "accentHi" or "muted"))
            TintSlices(edge, Motion.Mix("metal", "accent", hover))
        end
    end

    function slider:SetValue(value, silent)
        value = tonumber(value) or middle
        value = math.max(low, math.min(high, low + math.floor((value - low) / step + 0.5) * step))
        local changed = value ~= self.value
        self.value = value
        text:SetText(Words(value))
        local x = (value - middle) / (high - middle) * reach
        knob:ClearAllPoints()
        knob:SetPoint("CENTER", track, "CENTER", x, 0)
        fill:ClearAllPoints()
        fill:SetPoint(x < 0 and "RIGHT" or "LEFT", track, "CENTER", 0, 0)
        fill:SetWidth(math.max(1, math.abs(x)))
        fill:SetShown(x ~= 0)
        PaintFill(x < 0)
        -- Only clear of the knob, or its ends stick out past the diamond.
        notch:SetShown(math.abs(x) > half + 2)
        minus:SetLabelColor(value <= low and "dim" or nil)
        plus:SetLabelColor(value >= high and "dim" or nil)
        Paint()
        if changed and not silent and opts.onChange then opts.onChange(value) end
    end

    function slider:GetValue() return self.value end

    minus:SetScript("OnClick", function() slider:SetValue(slider.value - step) end)
    plus:SetScript("OnClick", function() slider:SetValue(slider.value + step) end)

    --- How far right of the groove's middle the cursor is, or nil.
    local function CursorX()
        local left = track:GetLeft()
        if type(left) ~= "number" or type(GetCursorPosition) ~= "function" then return nil end
        local x = GetCursorPosition()
        local scale = track:GetEffectiveScale()
        if type(x) ~= "number" then return nil end
        if type(scale) ~= "number" or scale <= 0 then scale = 1 end
        return x / scale - left - Widgets.SLIDER_TRACK / 2
    end

    local function Follow()
        local x = CursorX()
        if not x then return end
        local value = middle + (x - (slider.grabAt or 0)) / reach * (high - middle)
        if math.abs(value - middle) <= Widgets.SLIDER_SNAP then value = middle end
        slider:SetValue(value)
    end

    local function LetGo()
        slider.grabAt = nil
        track:SetScript("OnUpdate", nil)
    end

    -- On the knob it is held where it was caught, so a click on it moves
    -- nothing; off it, the knob comes to the cursor. It follows until the
    -- button comes up (OnUpdate runs only then).
    track:SetScript("OnMouseDown", function(_, button)
        if button ~= nil and button ~= "LeftButton" then return end
        local x = CursorX()
        if not x then return end
        local at = (slider.value - middle) / (high - middle) * reach
        slider.grabAt = math.abs(x - at) <= half + 2 and x - at or 0
        if slider.grabAt == 0 then Follow() end
        local from = x
        track:SetScript("OnUpdate", function()
            local now = CursorX()
            if now and now ~= from then from = now Follow() end
        end)
    end)
    track:SetScript("OnMouseUp", LetGo)
    -- Hidden mid-drag, the mouse-up never comes.
    track:SetScript("OnHide", LetGo)
    track:SetScript("OnEnter", function() Motion:Blend(slider, "hover", 1, 0.12, Paint) end)
    track:SetScript("OnLeave", function() Motion:Blend(slider, "hover", 0, 0.18, Paint) end)

    slider:SetValue(opts.value, true)
    return slider
end

--------------------------------------------------------------------------------
-- Sortable column headings
--------------------------------------------------------------------------------

-- The house's gold sort arrow (Media/Frame/SortArrow.tga, drawn by
-- tools/make_frame_art.py, the same in every addon), pointing down; flipped
-- for smallest first.
local SORT_ARROW = [[Interface\AddOns\Blackthornes_Farmer\Media\Frame\SortArrow]]
Widgets.SORT_ARROW = SORT_ARROW

--- Make a list's column headings sort it when clicked, as Tradeskills' do.
--
-- The first click on a heading sorts by it, the way that heading starts
-- (`startsLow[key]`: lowest first, else highest first); a second click turns
-- it round; a third gives the list back its own order. The heading sorting
-- the list is lit gold with an arrow beside it. Under the mouse a heading
-- lights up, glows along its foot and says in a tooltip what clicking does.
--
-- @param labels    { [key] = fontString } the headings, as the window made them
-- @param tips      { [key] = "what sorting by this does" }; a heading with no
--   entry here is not made clickable
-- @param onChange  function(key, ascending) after a click; key nil = own order
-- @param opts      { startsLow = { [key] = true }, key, ascending } (the last
--   two: the sort to start with); usual, activeColor, idleColor (see Paint)
-- @return sorter with :Set(key, ascending) and :Paint()
function Widgets.SortableHeadings(labels, tips, onChange, opts)
    opts = opts or {}
    local startsLow = opts.startsLow or {}
    local sorter = { key = opts.key, ascending = opts.ascending and true or false, buttons = {} }
    -- Headings read in Title Case in the glass look.
    for _, label in pairs(labels or {}) do Theme.TitleWords(label) end

    -- A list may show which heading its own order follows (`opts.usual`,
    -- highest first, or a function that gives the key and whether lowest
    -- first) and colour the sorting heading (`opts.activeColor`)
    -- and the rest (`opts.idleColor`) its own way.
    local function Paint()
        local own, ownAscending = opts.usual, false
        if type(own) == "function" then own, ownAscending = own() end
        for key, button in pairs(sorter.buttons) do
            local usual = sorter.key == nil and own == key
            local active = sorter.key == key or usual
            local ascending = sorter.ascending
            if usual then ascending = ownAscending end
            local label = button.label

            if active then
                label:SetTextColor(Theme.Unpack(opts.activeColor or "text"))
            elseif button.hover then
                label:SetTextColor(Theme.Unpack("text"))
            else
                label:SetTextColor(Theme.Unpack(opts.idleColor or "heading"))
            end
            button.glow:SetAlpha(button.hover and 1 or (active and 0.55 or 0))

            local arrow = button.arrow
            arrow:SetShown(active)
            if active then
                if ascending then
                    arrow:SetTexCoord(0, 1, 1, 0)
                else
                    arrow:SetTexCoord(0, 1, 0, 1)
                end
                local width = Theme.TextWidth("tiny", label:GetText())
                if type(width) ~= "number" then width = 0 end
                arrow:ClearAllPoints()
                -- Beside the words, wherever the heading puts them: after
                -- them for a heading read from the left, before them for
                -- one set to the right (number columns), so it never sits
                -- on the words or runs into the next heading.
                local ok, justify = pcall(label.GetJustifyH, label)
                if ok and justify == "RIGHT" then
                    arrow:SetPoint("RIGHT", label, "RIGHT", -(math.ceil(width) + 3), 0)
                else
                    arrow:SetPoint("LEFT", label, "LEFT", math.ceil(width) + 3, 0)
                end
            end
        end
    end
    sorter.Paint = Paint

    for key, label in pairs(labels) do
        if tips[key] then
            local button = CreateFrame("Button", nil, label:GetParent())
            button:SetPoint("TOPLEFT", label, "TOPLEFT", -2, 3)
            button:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 2, -3)
            button.label = label

            -- A soft gold wash up from the heading's foot, lit on hover.
            local glow = button:CreateTexture(nil, "BACKGROUND")
            glow:SetPoint("BOTTOMLEFT")
            glow:SetPoint("BOTTOMRIGHT")
            glow:SetHeight(8)
            Theme.SetGradientAlpha(glow, "VERTICAL", "accent", 0.28, 0)
            pcall(glow.SetBlendMode, glow, "ADD")
            glow:SetAlpha(0)
            button.glow = glow

            local arrow = button:CreateTexture(nil, "OVERLAY")
            arrow:SetSize(10, 10)
            pcall(arrow.SetTexture, arrow, SORT_ARROW)
            arrow:SetVertexColor(Theme.Unpack("accent"))
            arrow:Hide()
            button.arrow = arrow

            button:SetScript("OnClick", function()
                local low = startsLow[key] and true or false
                if sorter.key ~= key then
                    sorter.key, sorter.ascending = key, low
                elseif sorter.ascending == low then
                    sorter.ascending = not low
                else
                    sorter.key = nil
                end

                Paint()
                if onChange then onChange(sorter.key, sorter.ascending) end
            end)
            button:SetScript("OnEnter", function(self)
                self.hover = true
                Paint()
                if GameTooltip then
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:AddLine(tips[key], 1, 1, 1, true)
                    -- A heading may say a little more (`opts.more[key]`, a
                    -- string or a function that returns one).
                    local more = opts and opts.more and opts.more[key]
                    if type(more) == "function" then more = more() end
                    if type(more) == "string" and more ~= "" then
                        GameTooltip:AddLine(more, Theme.Unpack("muted"))
                    end
                    GameTooltip:AddLine(L["Click again to reverse it, and a third time for the usual order."],
                        Theme.Unpack("muted"))
                    GameTooltip:Show()
                end
            end)
            button:SetScript("OnLeave", function(self)
                self.hover = false
                Paint()
                if GameTooltip then GameTooltip:Hide() end
            end)

            sorter.buttons[key] = button
        end
    end

    --- Sort by `key` (nil: the list's own order) without a click.
    function sorter:Set(key, ascending)
        self.key = key
        self.ascending = ascending and true or false
        Paint()
    end

    Paint()
    return sorter
end

--------------------------------------------------------------------------------
-- Size grip
--
-- The house size grip, as Tradeskills' window, Butler's window and the kills
-- panel wear it (the owner, 2026-10-11: every window gets it): a small square
-- with a gold edge and six gold dots in a stair, hung outside a window's
-- bottom right corner. Drag it and the whole window grows or shrinks from its
-- top left corner, text and all; right-click it for the normal size. Only the
-- window's scale moves while dragging, so nothing is filled or laid out
-- again and no line is cut that was whole before. The size is saved, in
-- percent, when the drag ends.
--------------------------------------------------------------------------------

Widgets.SIZE_MIN, Widgets.SIZE_MAX = 50, 150
Widgets.SIZE_GRIP = 20

--- The width of a small button that says `text`.
function Widgets.ButtonWidth(text)
    return math.ceil(Theme.TextWidth("small", text or "")) + 24
end

--- A size in percent, kept within bounds and whole; 100 for nothing.
function Widgets.ClampSize(value, low, high)
    value = tonumber(value)
    if not value or value ~= value then return 100 end
    low, high = low or Widgets.SIZE_MIN, high or Widgets.SIZE_MAX
    return math.floor(math.max(low, math.min(high, value)) + 0.5)
end

function Widgets.SizeText(percent)
    return ("%d%%"):format(math.floor((tonumber(percent) or 100) + 0.5))
end

--- A frame's own scale, or 1 when it cannot say.
local function ScaleOf(frame)
    local ok, scale = pcall(function() return frame:GetScale() end)
    if ok and type(scale) == "number" and scale > 0 then return scale end
    return 1
end
Widgets.ScaleOf = ScaleOf

--- The largest size, in percent, at which `frame` (its trim and the grip
--- included) fits on the screen. Never under 100: a window that was taller
--- than the screen at its normal size is still drawn that way.
function Widgets.FitSize(frame, high)
    high = high or Widgets.SIZE_MAX
    local ok, width, height, wide, tall = pcall(function()
        return UIParent:GetWidth(), UIParent:GetHeight(), frame:GetWidth(), frame:GetHeight()
    end)
    if not (ok and type(width) == "number" and type(height) == "number" and width > 0 and height > 0
        and type(wide) == "number" and wide > 0 and type(tall) == "number" and tall > 0) then
        return high
    end
    local fit = math.min(width / (wide + 40), height / (tall + 60))
    return math.max(100, math.min(high, math.floor(fit * 100)))
end

--- Draw `frame` at a saved size, kept on the screen.
function Widgets.ApplySize(frame, percent, low, high)
    if not frame then return end
    local size = math.min(Widgets.ClampSize(percent, low, high), Widgets.FitSize(frame, high))
    pcall(frame.SetScale, frame, size / 100)
end

--- The grip. `opts`:
---   get()            the saved size in percent (nil means 100)
---   save(percent)    keep a new size, account wide
---   min, max         bounds in percent (50 and 150 unless given)
---   below            how far the window's trim hangs under its bottom edge
---   beside           hang to the right of the corner instead of under it
---   onStart()        before a drag (hide what sits outside the window)
---   done(percent)    after a drag or a right-click: save the window's spot,
---                    put back what was hidden, dock it again
---   name             "window" or "panel", for the tooltip
---   default          the size a right-click puts back (100 unless given)
-- The grip's tooltip, whole for each window kind so a translation can put
-- its own article and word order round the noun.
local GRIP_TIPS = {
    window = L["Drag to make the window bigger or smaller."],
    panel = L["Drag to make the panel bigger or smaller."],
    picker = L["Drag to make the picker bigger or smaller."],
}

function Widgets.CreateSizeGrip(frame, opts)
    opts = opts or {}
    local low, high = opts.min or Widgets.SIZE_MIN, opts.max or Widgets.SIZE_MAX
    local name = opts.name or "window"

    local grip = Theme.CreatePanel(frame, "panel", "borderLit")
    grip:SetSize(Widgets.SIZE_GRIP, Widgets.SIZE_GRIP)
    if opts.beside then
        grip:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 3, 0)
    else
        grip:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -6, -((opts.below or 0) + 3))
    end
    grip:SetFrameLevel((frame:GetFrameLevel() or 0) + 20)
    grip:EnableMouse(true)
    if Theme.TopSheen then Theme.TopSheen(grip) end
    -- In the glass look the grip is bare gold dots on the glass, no box.
    local bare = Theme.Glass and Theme.Glass()
    if bare then
        if grip.background then grip.background:Hide() end
        for _, edge in ipairs(grip.borderTextures or {}) do edge:Hide() end
    end

    -- Six gold dots in a stair down to the bottom right corner, the shape
    -- every resizable window in the game wears, drawn from plain colour.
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
    grip.dots = dots

    local function Light(on)
        Theme.SetBorderColor(grip, on and "accent" or "borderLit")
        for _, dot in ipairs(dots) do
            dot:SetColorTexture(Theme.Unpack(on and "accentHi" or "accent"))
        end
    end

    local function Saved()
        return Widgets.ClampSize(opts.get and opts.get() or 100, low, high)
    end

    --- Put the window at `percent` with its top left corner where it is.
    local function Resize(percent)
        local old = ScaleOf(frame)
        local scale = percent / 100
        local ok, left, top = pcall(function() return frame:GetLeft(), frame:GetTop() end)
        frame:SetScale(scale)
        if ok and type(left) == "number" and type(top) == "number" then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / scale, top * old / scale)
        end
    end

    local function Track(self)
        local cx, cy = GetCursorPosition()
        local uiScale = UIParent:GetEffectiveScale()
        if not (cx and cy and type(uiScale) == "number" and uiScale > 0) then return end
        cx, cy = cx / uiScale, cy / uiScale

        -- The size that keeps the cursor where it took hold of the grip:
        -- the width's and the height's answers averaged, so a drag off the
        -- diagonal still feels right. Only the scale moves, and only when
        -- it moved a whole percent.
        local width = cx - self.grabX - self.anchorLeft
        local height = self.anchorTop - (cy + self.grabY)
        local percent = Widgets.ClampSize((width / self.wide + height / self.tall) / 2 * 100, low, high)
        percent = math.min(percent, self.fit)
        local scale = percent / 100
        if math.abs(scale - ScaleOf(frame)) < 0.005 then return end

        frame:SetScale(scale)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", self.anchorLeft / scale, self.anchorTop / scale)

        if GameTooltip:IsOwned(self) then
            GameTooltip:SetText(Widgets.SizeText(percent), Theme.Unpack("accentHi"))
            GameTooltip:Show()
        end
    end

    local function StopSizing(self)
        if not self.sizing then return end
        self.sizing = false
        self:SetScript("OnUpdate", nil)
        local percent = Widgets.ClampSize(ScaleOf(frame) * 100, low, high)
        if opts.save then opts.save(percent) end
        if opts.done then opts.done(percent) end
    end

    grip:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then
            local first = Widgets.ClampSize(opts.default or 100, low, high)
            Resize(first)
            if opts.save then opts.save(first) end
            if opts.done then opts.done(first) end
            return
        end
        if button ~= "LeftButton" then return end

        if ns.Motion and ns.Motion.Stop then pcall(ns.Motion.Stop, ns.Motion, frame, "open", true) end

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

        -- All in the screen's units, which do not change with the window's.
        self.wide, self.tall = wide, tall
        self.anchorLeft, self.anchorTop = left * scale, top * scale
        self.grabX = cx / uiScale - (self.anchorLeft + wide * scale)
        self.grabY = (self.anchorTop - tall * scale) - cy / uiScale
        self.fit = Widgets.FitSize(frame, high)

        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)

        if opts.onStart then opts.onStart() end
        self.sizing = true
        self:SetScript("OnUpdate", Track)
    end)
    grip:SetScript("OnMouseUp", StopSizing)
    grip:SetScript("OnHide", StopSizing)

    grip:SetScript("OnEnter", function(self)
        Light(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Widgets.SizeText(ScaleOf(frame) * 100), Theme.Unpack("accentHi"))
        GameTooltip:AddLine(GRIP_TIPS[name] or L.Format("Drag to make the %s bigger or smaller.", name),
            1, 1, 1, true)
        GameTooltip:AddLine(L["Right-click to go back to the normal size."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function()
        Light(false)
        GameTooltip:Hide()
    end)

    grip.Saved = Saved
    return grip
end

--------------------------------------------------------------------------------
-- Item rows answer the game's item clicks
--
-- Anywhere the game shows an item, Shift-click puts its link in the chat box
-- and Ctrl-click tries gear on. Every item row in the addon does the same
-- (the owner, 2026-11-21), through this one helper. Shift-click links only
-- while a chat box is open, so a row's own Shift job (if it has one) keeps
-- working when it is shut. The game's own click handler does the work where
-- it is there; every call is inside a pcall.
--------------------------------------------------------------------------------

--- The game's answer to IsModifiedClick(kind) (CHATLINK, DRESSUP), which
--- follows the player's own key choice; else the plain key.
local function ModifiedClick(kind, key)
    local modified = _G.IsModifiedClick
    if type(modified) == "function" then
        local ok, on = pcall(modified, kind)
        if ok then return on and true or false end
    end
    local down = _G[key]
    if type(down) ~= "function" then return false end
    local ok, on = pcall(down)
    return ok and on and true or false
end

--- True while the player has a chat box open to type in.
function Widgets.ChatBoxOpen()
    local util = _G.ChatFrameUtil
    local active = (type(util) == "table" and type(util.GetActiveWindow) == "function" and util.GetActiveWindow)
        or _G.ChatEdit_GetActiveWindow
    if type(active) ~= "function" then return false end
    local ok, box = pcall(active)
    return ok and box ~= nil and true or false
end

--- The item's full link, from the one given or the game's item cache; nil
--- while the game has not loaded the item yet (it is asked to).
function Widgets.ItemLink(itemID, link)
    if type(link) == "string" and link:find("item:", 1, true) then return link end
    itemID = tonumber(itemID)
    if not itemID then return nil end
    local items = type(_G.C_Item) == "table" and _G.C_Item or nil
    local info = (items and type(items.GetItemInfo) == "function" and items.GetItemInfo) or _G.GetItemInfo
    if type(info) == "function" then
        local ok, _, found = pcall(info, itemID)
        if ok and type(found) == "string" then return found end
    end
    if items and type(items.RequestLoadItemDataByID) == "function" then
        pcall(items.RequestLoadItemDataByID, itemID)
    end
    return nil
end

--- Shift-click or Ctrl-click on an item row, as the game's bags take them:
--- Shift with a chat box open puts the link in it, Ctrl tries gear on.
--- Anything else is left to the row.
-- @return true when the click was taken
function Widgets.ItemClick(itemID, link)
    local chat = ModifiedClick("CHATLINK", "IsShiftKeyDown")
    local dress = not chat and ModifiedClick("DRESSUP", "IsControlKeyDown")
    if not (chat or dress) then return false end
    if chat and not Widgets.ChatBoxOpen() then return false end

    link = Widgets.ItemLink(itemID, link)
    if not link then
        itemID = tonumber(itemID)
        -- Trying on needs only the number; a chat link needs the whole link.
        if chat or not itemID then return false end
        link = "item:" .. itemID
    end

    local handle = _G.HandleModifiedItemClick
    if type(handle) == "function" then
        local ok, taken = pcall(handle, link)
        if ok and taken then return true end
    end

    local call
    if chat then
        local util = _G.ChatFrameUtil
        call = (type(util) == "table" and type(util.InsertLink) == "function" and util.InsertLink)
            or _G.ChatEdit_InsertLink
    else
        call = _G.DressUpItemLink or _G.DressUpLink
    end
    if type(call) ~= "function" then return false end
    local ok, taken = pcall(call, link)
    return ok and taken and true or false
end

--- The game's own tooltip for an item, beside `owner`.
-- @return true when the game drew it
function Widgets.ItemTooltip(owner, itemID, link, anchor)
    local tip = _G.GameTooltip
    if not (tip and owner) then return false end
    link = Widgets.ItemLink(itemID, link)
    itemID = tonumber(itemID)
    if not (link or itemID) then return false end
    pcall(tip.SetOwner, tip, owner, anchor or "ANCHOR_RIGHT")
    local shown = false
    if link then shown = pcall(tip.SetHyperlink, tip, link) end
    if not shown and itemID and type(tip.SetItemByID) == "function" then
        shown = pcall(tip.SetItemByID, tip, itemID)
    end
    return shown and true or false
end

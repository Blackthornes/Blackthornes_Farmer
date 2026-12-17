-- Blackthornes Farmer -- UI/Theme.lua
-- Palette and panel construction.
--
-- The same palette as Blackthornes Tradeskills on purpose: the two addons are
-- worn together and should read as one set. Everything is built from plain
-- textures rather than Blizzard backdrops, which keeps the look consistent and
-- avoids depending on BackdropTemplate being present on this client.

local _, ns = ...

local Theme = {}
ns.Theme = Theme

Theme.colors = {
    window    = { 0.067, 0.055, 0.039 },   -- #110E0A outermost shell
    panel     = { 0.102, 0.086, 0.067 },   -- #1A1611
    header    = { 0.129, 0.106, 0.075 },   -- #211B13
    row       = { 0.165, 0.137, 0.094 },   -- #2A2318
    rowAlt    = { 0.133, 0.110, 0.075 },   -- #221C13
    rowHover  = { 0.204, 0.169, 0.114 },   -- #342B1D
    rowActive = { 0.220, 0.190, 0.110 },   -- a gold-tinted row, as in Tradeskills
    -- Dark glass (2026-10-10, asked to calm the gold glare behind list
    -- rows; Tradeskills' and Equipment's palettes have the same): rows sit
    -- in the dark, a faint band apart, with a fine line under each. Hover
    -- lifts a little and keeps the gold to the row's edge.
    glass       = { 0.090, 0.075, 0.055 },   -- #17130E
    glassAlt    = { 0.059, 0.047, 0.031 },   -- #0F0C08, the well itself
    glassHover  = { 0.125, 0.102, 0.071 },   -- #201A12
    glassActive = { 0.141, 0.122, 0.078 },   -- #241F14, gold in the dark

    border    = { 0.290, 0.235, 0.141 },   -- #4A3C24
    borderLit = { 0.420, 0.353, 0.227 },   -- #6B5A3A

    accent    = { 0.784, 0.643, 0.302 },   -- #C8A44D
    -- Titanforged (2026-10-04), as in Tradeskills: the lit gold of a hovered
    -- edge, the gold of a button's label, the dark ink on a gold button, the
    -- dark well a list sits recessed in, and the dim metal edge of a button
    -- at rest.
    accentHi  = { 0.945, 0.831, 0.533 },   -- #F1D488
    gilt      = { 0.941, 0.824, 0.494 },   -- #F0D27E
    ink       = { 0.110, 0.078, 0.024 },   -- #1C1406
    well      = { 0.059, 0.047, 0.031 },   -- #0F0C08
    metal     = { 0.541, 0.427, 0.180 },   -- #8A6D2E
    -- Bronze Plate buttons (2026-12-04): the main button's face fades from
    -- bronzeTop to bronzeBottom (bronzeLit* under the mouse) in a metal
    -- edge; every other button's face fades from plateTop to plateBottom.
    bronzeTop       = { 0.227, 0.184, 0.110 },   -- #3A2F1C
    bronzeBottom    = { 0.110, 0.086, 0.051 },   -- #1C160D
    bronzeLitTop    = { 0.290, 0.235, 0.133 },   -- #4A3C22
    bronzeLitBottom = { 0.141, 0.110, 0.063 },   -- #241C10
    plateTop        = { 0.149, 0.125, 0.086 },   -- #262016
    plateBottom     = { 0.078, 0.063, 0.039 },   -- #14100A
    plateShadow     = { 0, 0, 0 },               -- the words' drop shadow
    good      = { 0.310, 0.820, 0.545 },   -- #4FD18B
    warn      = { 0.910, 0.757, 0.353 },
    loss      = { 0.898, 0.376, 0.310 },   -- #E5604F, a close button under the mouse

    -- A fishing pool's name on the Grind tab's Fish view, so a pool reads
    -- apart from the open water of the same zone at a glance.
    pool      = { 0.424, 0.690, 0.941 },   -- #6CB0F0

    -- Column headings in the game's own yellow.
    heading   = { 1.000, 0.820, 0.000 },   -- #FFD100
    text      = { 1.000, 1.000, 1.000 },   -- #FFFFFF, plain values in white as the game draws them
    -- Tradeskills' greys: Farmer's had drifted darker, and its hints and
    -- column headings were hard to read on the window's near-black.
    muted     = { 0.608, 0.573, 0.486 },   -- #9B927C
    dim       = { 0.478, 0.443, 0.369 },   -- #7A715E
    -- Grey words while a panel is see-through (2026-12-04): light
    -- parchment, so they read over grass, snow or fire.
    mutedSeeThrough = { 0.937, 0.902, 0.812 },   -- #EFE6CF

    -- The game's own skill colors, for the Lockpicking a box needs against
    -- yours (UI/LockboxView.lua): a skill-up for sure, likely, rare, none.
    skillOrange = { 1.000, 0.502, 0.251 },   -- #FF8040
    skillYellow = { 1.000, 1.000, 0.000 },   -- #FFFF00
    skillGreen  = { 0.251, 0.749, 0.251 },   -- #40BF40
    skillGrey   = { 0.502, 0.502, 0.502 },   -- #808080
}

-- The house font, the game's own. The Font choice on the All Addons page
-- (UI/SharedChoices.lua) can swap it once the save is in, so Theme.FONT is
-- looked up as it is read rather than kept.
local HOUSE_FONT do
    local ok, path = pcall(function() return (GameFontNormal:GetFont()) end)
    HOUSE_FONT = (ok and path) or [[Fonts\FRIZQT__.TTF]]
end
Theme.HOUSE_FONT = HOUSE_FONT

--- The font to draw with. Also puts the Colors choice into the palette,
--- once, the first time it is asked after the save is in.
function Theme.Font()
    local Shared = ns.SharedChoices
    if Shared and Shared.FontPath then
        Shared:Recolor(Theme.colors)
        return Shared:FontPath(HOUSE_FONT)
    end
    return HOUSE_FONT
end

setmetatable(Theme, { __index = function(_, key)
    if key == "FONT" then return Theme.Font() end
end })

-- The sizes at Normal text size.
Theme.BASE_SIZES = {
    tiny = 10,
    small = 11,
    normal = 12,
    large = 14,
    title = 16,
}

-- Text size (Tradeskills' setting, asked for here 2026-10-09): Large and
-- Larger add a point or two to every size this addon draws.
Theme.TEXT_STEPS = { normal = 0, large = 1, larger = 2 }

-- Read once, the first time a size is asked for after the saved settings
-- are in: text drawn before a change and after it would not match, so a
-- change waits for /reload.
local textStep

--- The points added to every size: 0, 1 or 2.
function Theme.TextStep()
    if textStep then return textStep end
    if not ns.db then return 0 end
    textStep = Theme.TEXT_STEPS[ns.db.textSize] or 0
    return textStep
end

-- Looked up rather than stored, so the step is added wherever a size is
-- read: Theme.sizes.small is 11 at Normal, 13 at Larger.
Theme.sizes = setmetatable({}, {
    __index = function(_, key)
        local base = Theme.BASE_SIZES[key]
        if base then return base + Theme.TextStep() end
    end,
})

function Theme.Unpack(key, alpha)
    local Shared = ns.SharedChoices
    if Shared and Shared.Recolor then Shared:Recolor(Theme.colors) end
    local color = Theme.colors[key] or Theme.colors.text
    return color[1], color[2], color[3], alpha or 1
end

--- Flat filled texture covering a frame.
function Theme.Fill(frame, key, alpha, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints(frame)
    texture:SetColorTexture(Theme.Unpack(key, alpha))
    return texture
end

--- One-pixel border drawn as four edge textures, so it stays crisp at any size.
function Theme.Border(frame, key, alpha)
    local r, g, b, a = Theme.Unpack(key or "border", alpha)
    local edges = {}

    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(r, g, b, a)

        if side == "TOP" then
            edge:SetPoint("TOPLEFT")
            edge:SetPoint("TOPRIGHT")
            edge:SetHeight(1)
        elseif side == "BOTTOM" then
            edge:SetPoint("BOTTOMLEFT")
            edge:SetPoint("BOTTOMRIGHT")
            edge:SetHeight(1)
        elseif side == "LEFT" then
            edge:SetPoint("TOPLEFT")
            edge:SetPoint("BOTTOMLEFT")
            edge:SetWidth(1)
        else
            edge:SetPoint("TOPRIGHT")
            edge:SetPoint("BOTTOMRIGHT")
            edge:SetWidth(1)
        end

        edges[#edges + 1] = edge
    end

    frame.borderTextures = edges
    return edges
end

--- Recolour a border drawn by Theme.Border.
function Theme.SetBorderColor(frame, key, alpha)
    if not frame.borderTextures then return end

    local r, g, b, a = Theme.Unpack(key, alpha)
    for _, edge in ipairs(frame.borderTextures) do
        edge:SetColorTexture(r, g, b, a)
    end
end

--- A panel: filled background plus a border.
function Theme.CreatePanel(parent, backgroundKey, borderKey)
    local panel = CreateFrame("Frame", nil, parent)
    panel.background = Theme.Fill(panel, backgroundKey or "panel")

    if borderKey ~= false then
        Theme.Border(panel, borderKey or "border")
    end

    return panel
end

--- A text label.
function Theme.CreateLabel(parent, size, colorKey, justify)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(Theme.Font(), Theme.sizes[size] or size or Theme.sizes.normal, "")
    label:SetTextColor(Theme.Unpack(colorKey or "text"))
    label:SetJustifyH(justify or "LEFT")
    label:SetWordWrap(false)
    -- A heading reads in Title Case in the glass look (Theme.TitleWords).
    if colorKey == "heading" then Theme.TitleWords(label) end
    return label
end

--- True while the glass look is on (UI/GlassLook.lua).
function Theme.Glass()
    local glass = ns.GlassLook
    return glass and type(glass.On) == "function" and glass.On() == true or false
end

--- Words on `label` that read in Title Case in the glass look, not ALL
--- CAPS (Util.Heading in Core/Util.lua): its SetText is wrapped once.
--- Every other look draws the words as given.
function Theme.TitleWords(label)
    if type(label) ~= "table" or rawget(label, "titleWords") then return label end
    local glass = ns.GlassLook
    if not (glass and type(glass.On) == "function" and glass.On() == true) then return label end
    local setText = label.SetText
    if type(setText) ~= "function" or not (ns.Util and ns.Util.Heading) then return label end
    label.titleWords = true
    label.SetText = function(self, text, ...)
        return setText(self, ns.Util.Heading(text), ...)
    end
    local ok, now = pcall(label.GetText, label)
    if ok and type(now) == "string" and now ~= "" then label:SetText(now) end
    return label
end

--------------------------------------------------------------------------------
-- Words over the world (see-through panels, 2026-12-04)
--------------------------------------------------------------------------------

-- While a panel is see-through every word gets a thin black outline and the
-- grey ones (muted, dim) turn light parchment. What each word had is kept,
-- so the glass coming back puts it all back. A row's redraw sets its color
-- again: the word's own SetTextColor and SetFont are wrapped once, so a
-- redraw while see-through keeps the look and still updates what goes back.
local overWorld = setmetatable({}, { __mode = "k" })
local wrapped = setmetatable({}, { __mode = "k" })
-- Words that keep their own look while see-through: dark numbers on a
-- bright medal, which a black outline turns to a smudge.
local ownLook = setmetatable({}, { __mode = "k" })

local function Outlined(flags)
    return type(flags) == "string" and flags:find("OUTLINE") ~= nil
end

local function WithOutline(flags)
    if type(flags) ~= "string" or flags == "" then return "OUTLINE" end
    return flags .. ",OUTLINE"
end

local function Near(a, b) return math.abs(a - b) < 0.01 end

--- True for the house greys: the words that turn parchment.
function Theme.IsGreyWord(r, g, b)
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if not (r and g and b) then return false end
    for _, key in ipairs({ "muted", "dim" }) do
        local c = Theme.colors[key]
        if c and Near(r, c[1]) and Near(g, c[2]) and Near(b, c[3]) then return true end
    end
    return false
end

local function Wrap(label)
    if wrapped[label] then return end
    wrapped[label] = true
    local ownColor, ownFont = label.SetTextColor, label.SetFont
    label.SetTextColor = function(self, r, g, b, a)
        local was = overWorld[self]
        if was then
            was.r, was.g, was.b, was.a = r, g, b, a
            if not ownLook[self] and Theme.IsGreyWord(r, g, b) then
                local c = Theme.colors.mutedSeeThrough
                return ownColor(self, c[1], c[2], c[3], a)
            end
        end
        return ownColor(self, r, g, b, a)
    end
    label.SetFont = function(self, font, size, flags, ...)
        local was = overWorld[self]
        if was then
            was.flags = flags
            if not ownLook[self] and not Outlined(flags) then flags = WithOutline(flags) end
        end
        return ownFont(self, font, size, flags, ...)
    end
end

--- Turn one word's see-through look on or off.
function Theme.WordOverWorld(label, on)
    if type(label) ~= "table" or type(label.GetObjectType) ~= "function" then return end
    local ok, kind = pcall(label.GetObjectType, label)
    if not ok or kind ~= "FontString" then return end
    if on then
        if overWorld[label] then return end
        local okFont, font, size, flags = pcall(label.GetFont, label)
        if not okFont or not font or not size then return end
        -- Banners and floats with their own outline are left alone.
        if Outlined(flags) then return end
        local okColor, r, g, b, a = pcall(label.GetTextColor, label)
        if not okColor then r, g, b, a = nil, nil, nil, nil end
        Wrap(label)
        overWorld[label] = { flags = flags or "", r = r, g = g, b = b, a = a }
        pcall(label.SetFont, label, font, size, flags or "")
        if r and g and b then pcall(label.SetTextColor, label, r, g, b, a) end
    else
        local was = overWorld[label]
        if not was then return end
        overWorld[label] = nil
        local okFont, font, size = pcall(label.GetFont, label)
        if okFont and font and size then pcall(label.SetFont, label, font, size, was.flags or "") end
        if was.r and was.g and was.b then pcall(label.SetTextColor, label, was.r, was.g, was.b, was.a) end
    end
end

--- Keep `label`'s own font and color while see-through (`keep` true), or
--- let it take the see-through look again. Safe to call on every redraw.
function Theme.KeepOwnLook(label, keep)
    if type(label) ~= "table" then return end
    keep = keep and true or nil
    if ownLook[label] == keep then return end
    ownLook[label] = keep
    local was = overWorld[label]
    if not was then return end
    local shade = ns.SeeThrough and ns.SeeThrough.ShadeWord
    if shade then shade(label, not keep) end
    -- Draw it again through the wrapped setters, which read the mark.
    local okFont, font, size = pcall(label.GetFont, label)
    if okFont and font and size then pcall(label.SetFont, label, font, size, was.flags or "") end
    if was.r and was.g and was.b then pcall(label.SetTextColor, label, was.r, was.g, was.b, was.a) end
end

--- A rank number on a gold, silver or bronze medal (`onMedal` true): dark
--- ink that keeps its own look while see-through, since an outline and
--- shadow smudge it. Off a medal it takes the see-through look again and
--- the caller sets its color. Every ranked list draws its numbers this way.
function Theme.MedalNumber(label, onMedal)
    if type(label) ~= "table" then return end
    Theme.KeepOwnLook(label, onMedal)
    if onMedal then label:SetTextColor(0.06, 0.06, 0.07, 1) end
end

--- True while `label` keeps its own look (Theme.KeepOwnLook).
function Theme.HasOwnLook(label) return ownLook[label] == true end

--- The see-through look on every word in `frame` and the frames inside it.
function Theme.WordsOverWorld(frame, on)
    if type(frame) ~= "table" then return end
    if type(frame.GetRegions) == "function" then
        local regions = { pcall(frame.GetRegions, frame) }
        for i = 2, #regions do Theme.WordOverWorld(regions[i], on) end
    end
    if type(frame.GetChildren) == "function" then
        local children = { pcall(frame.GetChildren, frame) }
        for i = 2, #children do Theme.WordsOverWorld(children[i], on) end
    end
end

-- One unanchored, unbounded label per size, for measuring text: a label
-- anchored at both ends reports the width it was given, not the width its
-- text wants.
local measures = {}
-- Widths already measured: [size][text], for one font (Theme.TextWidth).
local measured = { font = nil, count = 0, sizes = {} }
Theme.MEASURED_MAX = 4000
-- Texts the game was asked to lay out, so a test can count them.
Theme.measuredTexts = 0

--- How wide `text` is in pixels at a label size, as the game draws it.
--
-- The game's font runs wider than any fixed width we could guess, which is
-- how "Loot a corpse and it shows up he..." happened. Measure instead.
function Theme.TextWidth(size, text)
    if type(text) ~= "string" or text == "" then return 0 end

    -- The same words at the same size and font are as wide as they were:
    -- a redraw of the Kills & Loot panel asked the game to lay out some
    -- 400 texts, most of them the last redraw's (smooth play).
    local font = Theme.Font()
    if measured.font ~= font or measured.count > Theme.MEASURED_MAX then
        measured.font, measured.count, measured.sizes = font, 0, {}
    end
    local kept = measured.sizes[size]
    if not kept then
        kept = {}
        measured.sizes[size] = kept
    end
    local known = kept[text]
    if known then return known end

    local label = measures[size]
    if not label then
        label = Theme.CreateLabel(UIParent, size, "text")
        label:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 0, -200)
        label:SetAlpha(0)
        measures[size] = label
    end

    -- Measured outlined: a see-through panel outlines its words, which
    -- makes them wider, and a column sized from the plain word cut
    -- "#16 of 300" to "#16 of 3..." with the mouse off the panel.
    pcall(label.SetFont, label, font, Theme.sizes[size] or tonumber(size) or Theme.sizes.normal, "OUTLINE")

    -- Colour codes take no room on screen.
    label:SetText(ns.Util and ns.Util.StripColor(text) or text)
    Theme.measuredTexts = Theme.measuredTexts + 1

    -- The unbounded width where the client has it, else the plain one.
    local width
    for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        if not width and type(label[method]) == "function" then
            local ok, value = pcall(label[method], label)
            width = ok and tonumber(value) or nil
        end
    end

    width = math.ceil(width or 0)
    -- A font the client has yet to load measures nothing: asked again.
    if width > 0 then
        kept[text] = width
        measured.count = measured.count + 1
    end
    return width
end

--- How tall a wrapping label is once its words fill `width`: what the
--- game says, never less than the lines its words take at that width, so
--- whatever sits under it can be placed below it and never on it.
function Theme.WrappedHeight(label, size, width)
    local line = (Theme.sizes[size] or tonumber(size) or Theme.sizes.normal) + 2
    local text = label and label.GetText and label:GetText()
    if type(text) ~= "string" or text == "" then return 0 end
    local lines = 1
    width = tonumber(width)
    if width and width > 0 then
        lines = math.max(1, math.ceil(Theme.TextWidth(size, text) / width))
    end
    local _, breaks = text:gsub("\n", "")
    local guess = (lines + breaks) * line
    local ok, height = pcall(label.GetStringHeight, label)
    height = ok and tonumber(height) or 0
    return math.ceil(math.max(guess, height))
end

--- Sink a panel into the window, as the game's inset panels sit: a darker
--- well, a shadow falling from its top edge and a faint light along its foot.
function Theme.Recess(frame)
    if frame.background then frame.background:SetColorTexture(Theme.Unpack("well")) end

    local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    shadow:SetPoint("TOPLEFT", 1, -1)
    shadow:SetPoint("TOPRIGHT", -1, -1)
    shadow:SetHeight(14)
    shadow:SetColorTexture(0, 0, 0, 1)
    local ok = type(CreateColor) == "function" and type(shadow.SetGradient) == "function"
        and pcall(shadow.SetGradient, shadow, "VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.6))
    if not ok then shadow:Hide() end

    local foot = frame:CreateTexture(nil, "BORDER", nil, 2)
    foot:SetPoint("BOTTOMLEFT", 1, 0)
    foot:SetPoint("BOTTOMRIGHT", -1, 0)
    foot:SetHeight(1)
    foot:SetColorTexture(1, 1, 1, 0.05)

    if frame.borderTextures then
        Theme.SetBorderColor(frame, "border", 0.8)
        -- The top edge in shadow, so the panel reads as sunk rather than raised.
        local top = frame.borderTextures[1]
        if top then top:SetColorTexture(0.024, 0.020, 0.012, 1) end
    end
    return shadow
end

--- A button's metal: a light along its top half and a shade along its
--- bottom, over whatever fill it has, so it reads as raised and pressable.
function Theme.Bevel(frame)
    local shine = frame:CreateTexture(nil, "BORDER", nil, -1)
    shine:SetPoint("TOPLEFT", 1, -1)
    shine:SetPoint("TOPRIGHT", -1, -1)
    shine:SetPoint("BOTTOM", frame, "CENTER")
    shine:SetColorTexture(1, 1, 1, 0.06)

    local shade = frame:CreateTexture(nil, "BORDER", nil, -1)
    shade:SetPoint("BOTTOMLEFT", 1, 1)
    shade:SetPoint("BOTTOMRIGHT", -1, 1)
    shade:SetPoint("TOP", frame, "CENTER")
    shade:SetColorTexture(0, 0, 0, 0.22)

    if type(CreateColor) == "function" and type(shine.SetGradient) == "function" then
        pcall(shine.SetGradient, shine, "VERTICAL", CreateColor(1, 1, 1, 0.02), CreateColor(1, 1, 1, 0.12))
        pcall(shade.SetGradient, shade, "VERTICAL", CreateColor(0, 0, 0, 0.35), CreateColor(0, 0, 0, 0.02))
    end
    return shine, shade
end

function Theme.CreateDivider(parent, key)
    local divider = parent:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(Theme.Unpack(key or "border"))
    divider:SetHeight(1)
    return divider
end

--------------------------------------------------------------------------------
-- House trim, shared with Blackthornes Tradeskills
--
-- The same few touches Tradeskills' Theme.lua draws, so the two windows read as
-- one set: a gold stripe down the left of a header, a faint sheen along the
-- top of a raised surface, and item icons trimmed the way the bags draw them.
--------------------------------------------------------------------------------

--- A gold stripe down the left edge of a header or band.
function Theme.AccentStripe(frame, width, alpha)
    local stripe = frame:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(width or 3)
    stripe:SetColorTexture(Theme.Unpack("accent", alpha))
    return stripe
end

--- A faint lighter line along the top edge, so a flat fill reads as a raised
--- surface rather than a hole.
function Theme.TopSheen(frame, alpha)
    local sheen = frame:CreateTexture(nil, "BORDER")
    sheen:SetPoint("TOPLEFT", 1, -1)
    sheen:SetPoint("TOPRIGHT", -1, -1)
    sheen:SetHeight(1)
    sheen:SetColorTexture(1, 1, 1, alpha or 0.05)
    return sheen
end

--- Shade `texture` from one alpha of a palette colour to another, along
--- "VERTICAL" (bottom to top) or "HORIZONTAL" (left to right). Where the
--- client cannot draw a gradient it gets one flat, fainter wash instead.
--- Returns true when the gradient was drawn.
function Theme.SetGradientAlpha(texture, orientation, key, fromAlpha, toAlpha)
    local r, g, b = Theme.Unpack(key or "accent")
    texture:SetColorTexture(1, 1, 1, 1)

    local ok = false
    if type(CreateColor) == "function" and type(texture.SetGradient) == "function" then
        ok = pcall(texture.SetGradient, texture, orientation,
            CreateColor(r, g, b, fromAlpha), CreateColor(r, g, b, toAlpha))
    end

    if not ok then
        texture:SetColorTexture(r, g, b, math.max(fromAlpha, toAlpha) * 0.4)
    end
    return ok
end

--- The house header's trim on `header`: the gold stripe down its left, the
--- soft glow and the sheen along its top. Returns the stripe.
function Theme.HouseHeader(header, glowHeight)
    local stripe = Theme.AccentStripe(header, 3)
    Theme.HeaderGlow(header, glowHeight or 16, 0.10)
    Theme.TopSheen(header)
    return stripe
end

--- Light a gradient made by Theme.SetGradientAlpha to `p` of its full
--- strength, hiding it at 0. The alpha goes into the gradient itself and the
--- texture hides when dark: faded with SetAlpha alone, the rows' hover wash
--- showed lit on every row of a list on Forever (seen 2026-10-10).
function Theme.LightGradient(texture, orientation, key, fromAlpha, toAlpha, p)
    p = math.max(0, math.min(1, tonumber(p) or 0))
    texture:SetShown(p > 0)
    if p > 0 then
        Theme.SetGradientAlpha(texture, orientation, key, fromAlpha * p, toAlpha * p)
    end
end

--- A soft gold glow fading down from the top of a header, drawn as a
--- gradient where the client has one and left out where it does not.
function Theme.HeaderGlow(frame, height, alpha)
    local glow = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetPoint("TOPLEFT")
    glow:SetPoint("TOPRIGHT")
    glow:SetHeight(height or 18)
    glow:SetColorTexture(1, 1, 1, 1)

    local r, g, b = Theme.Unpack("accent")
    local top, bottom = alpha or 0.10, 0

    local ok = false
    if type(CreateColor) == "function" and type(glow.SetGradient) == "function" then
        ok = pcall(glow.SetGradient, glow, "VERTICAL",
            CreateColor(r, g, b, bottom), CreateColor(r, g, b, top))
    end

    if not ok then glow:Hide() end
    return glow
end

--- A soft glow round the outside of a frame, fading out from its edge: the
--- neon edge the open card on the kills panel has, for whole windows.
--- Returns the four sides, so a caller can brighten or dim them together
--- with Theme.SetHalo. Where the client cannot draw a gradient the glow is
--- a flat, fainter band instead.
function Theme.Halo(frame, spread, alpha, key)
    spread = spread or 6
    local sides = {}

    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local halo = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        pcall(halo.SetBlendMode, halo, "ADD")

        if side == "TOP" or side == "BOTTOM" then
            local out = side == "TOP" and 1 or -1
            halo:SetPoint(side .. "LEFT", frame, side .. "LEFT", 0, out * spread)
            halo:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 0, out * spread)
            halo:SetHeight(spread)
        else
            local out = side == "LEFT" and -1 or 1
            halo:SetPoint("TOP" .. side, frame, "TOP" .. side, out * spread, 0)
            halo:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, out * spread, 0)
            halo:SetWidth(spread)
        end

        halo.side = side
        sides[#sides + 1] = halo
    end

    frame.haloTextures = sides
    -- Its colour, so a flare that names none keeps it.
    frame.haloKey = key
    -- Where it settles; Motion:Open flares it from brighter as a window opens.
    frame.haloRest = alpha or 0.12
    Theme.SetHalo(frame, frame.haloRest, key)
    return sides
end

--- Relight a halo drawn by Theme.Halo: `alpha` at the frame's edge, in the
--- palette colour `key` (gold unless given).
function Theme.SetHalo(frame, alpha, key)
    local sides = frame and frame.haloTextures
    if not sides then return end

    key = key or frame.haloKey or "accent"
    alpha = math.max(0, tonumber(alpha) or 0)

    for _, halo in ipairs(sides) do
        -- The bright end sits against the frame: the bottom of the band
        -- above it, the top of the band below, and so on.
        if halo.side == "TOP" then
            Theme.SetGradientAlpha(halo, "VERTICAL", key, alpha, 0)
        elseif halo.side == "BOTTOM" then
            Theme.SetGradientAlpha(halo, "VERTICAL", key, 0, alpha)
        elseif halo.side == "LEFT" then
            Theme.SetGradientAlpha(halo, "HORIZONTAL", key, 0, alpha)
        else
            Theme.SetGradientAlpha(halo, "HORIZONTAL", key, alpha, 0)
        end
        halo:SetShown(alpha > 0)
    end
end

local FALLBACK_ICON = [[Interface\Icons\INV_Misc_QuestionMark]]

--- An item's icon texture, or nil while the game has not sent it. Read in a
--- pcall: this is the client, and inside an instance it can hand back a
--- value that raises when touched.
function Theme.ItemIcon(itemID)
    if not itemID then return nil end

    local icon
    if type(C_Item) == "table" and type(C_Item.GetItemIconByID) == "function" then
        local ok, value = pcall(C_Item.GetItemIconByID, itemID)
        if ok then icon = value end
    end
    if not icon and type(GetItemIcon) == "function" then
        local ok, value = pcall(GetItemIcon, itemID)
        if ok then icon = value end
    end

    local readable = ns.Harvest and (ns.Harvest.ReadableNumber(icon) or ns.Harvest.Readable(icon))
    return readable or nil
end

--- A square item icon, trimmed of its built-in border.
function Theme.CreateItemIcon(parent, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size or 16, size or 16)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:Hide()
    if ns.ItemLook then ns.ItemLook.Attach(icon) end
    return icon
end

--- Show an item's icon, or the question mark while the game has not sent it.
--- Hidden when there is no item at all.
function Theme.SetItemIcon(icon, itemID)
    if not icon then return end

    if not itemID then
        icon:Hide()
        return
    end

    icon:SetTexture(Theme.ItemIcon(itemID) or FALLBACK_ICON)
    Theme.RingItem(icon, nil, itemID)
    icon:Show()
end

--- Ring an item's icon in its quality colour (UI/ItemLook.lua), by name or
--- item ID; nothing when the quality is not known yet.
function Theme.RingItem(icon, name, itemID)
    if not icon or not ns.ItemLook then return end
    local quality
    if ns.Util and ns.Util.ItemQuality then
        local ok, found = pcall(ns.Util.ItemQuality, name, itemID)
        if ok then quality = found end
    end
    if quality == nil and itemID then quality = ns.ItemLook.QualityOf(itemID) end
    ns.ItemLook.SetQuality(icon, quality)
end

--------------------------------------------------------------------------------
-- Bronze Plate buttons (2026-12-04)
--
-- The same in all five addons. A button's face is lighter at the top like
-- worn metal: bronze for the main button, a plain dark plate for the rest.
-- The colors live here, so Widgets.CreateButton never names one.
--------------------------------------------------------------------------------

--- How much darker a held button's face goes: one step toward black.
Theme.PLATE_PRESSED = 0.3

--- Paint a Bronze Plate face on `texture`. `primary` picks the bronze face;
--- `p` (0 to 1) lights the bronze face toward its hover colors (a plain
--- plate keeps its face under the mouse); `pressed` drops it one step
--- darker. Where the client cannot draw a gradient the face is one flat
--- color between the two.
function Theme.PaintPlate(texture, primary, p, pressed)
    if not texture then return end
    p = math.max(0, math.min(1, tonumber(p) or 0))

    local top = { Theme.Unpack(primary and "bronzeTop" or "plateTop") }
    local bottom = { Theme.Unpack(primary and "bronzeBottom" or "plateBottom") }
    if primary and p > 0 then
        local litTop = { Theme.Unpack("bronzeLitTop") }
        local litBottom = { Theme.Unpack("bronzeLitBottom") }
        for i = 1, 3 do
            top[i] = top[i] + (litTop[i] - top[i]) * p
            bottom[i] = bottom[i] + (litBottom[i] - bottom[i]) * p
        end
    end
    if pressed then
        local keep = 1 - Theme.PLATE_PRESSED
        for i = 1, 3 do
            top[i] = top[i] * keep
            bottom[i] = bottom[i] * keep
        end
    end

    texture:SetColorTexture(1, 1, 1, 1)
    local ok = false
    if type(CreateColor) == "function" and type(texture.SetGradient) == "function" then
        ok = pcall(texture.SetGradient, texture, "VERTICAL",
            CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
    end
    if not ok then
        texture:SetColorTexture((top[1] + bottom[1]) / 2, (top[2] + bottom[2]) / 2,
            (top[3] + bottom[3]) / 2, 1)
    end
    texture.plateTop, texture.plateBottom = top, bottom
    return ok
end

--- A Bronze Plate button's words: a black drop shadow, one pixel down and
--- right, so gold words stay sharp on the dark face.
function Theme.PlateLabel(label)
    if not label then return end
    pcall(label.SetShadowColor, label, Theme.Unpack("plateShadow"))
    pcall(label.SetShadowOffset, label, 1, -1)
end

--- The faint light line inside a main button's top edge.
function Theme.PlateSheen(sheen, primary)
    if not sheen then return end
    sheen:SetColorTexture(Theme.Unpack("accentHi", 0.18))
    sheen:SetShown(primary and true or false)
end

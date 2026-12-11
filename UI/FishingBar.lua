-- Blackthornes Farmer -- UI/FishingBar.lua
-- The Fishing window: Cast and Add Lure while a fishing pole is in the main
-- hand (the owner said build it 2026-10-26, from a mockup whose words he
-- approved). Both wear the gold plaque, Cast with the Fishing skill under
-- it; under them, the lure on the pole and its time left.
--
-- Addon code may not cast or use an item, but the player's own click on a
-- secure button may. So Cast is a secure button that casts Fishing by the
-- client's own name for it, and each row in the lure list is a secure
-- button whose macro uses the lure and then the main hand slot
-- ("/use item:ID", "/use 16"), which is how a lure goes on a pole. Their
-- attributes are only ever set out of combat.
--
-- The window holds those secure buttons, so it is hidden as a fight starts
-- (PLAYER_REGEN_DISABLED, the last moment the game lets addon code hide
-- one) and comes back when the fight ends. It is hidden too at a vendor,
-- the bank, a mailbox, the auction house or a trade, where a click on a
-- lure would do something else with it.
--
-- The lure list is the lures in the bags, best first (LURES), each greyed
-- with "Needs Fishing N" while the skill is short (read off the item's own
-- tooltip, kept per item); the game paints that line red while short and
-- its colour wins over the skill read either way. Add Lure names the best
-- lure the skill reaches and glows only when there is one. The
-- time left is the game's
-- (GetWeaponEnchantInfo), read once a second only while shown and a lure
-- is on; Legacy.LureOn reads the same call and is left as it was.
--
-- "Fishing Buttons:" under FISHING on the Loot page (`fishingBar`, off
-- unless ticked) and /farm fishbar. Its place and size: `fishingBarX`,
-- `fishingBarY` (its top left, nil for the first place) and
-- `fishingBarScale`. All account wide; never rename them.

local _, ns = ...
local L = ns.L

local FishingBar = ns.NewModule("FishingBar")

local Theme = ns.Theme
local Widgets = ns.Widgets

FishingBar.WIDTH = 300
FishingBar.HEIGHT = 148
FishingBar.BUTTON_HEIGHT = 46
FishingBar.PADDING = 14
FishingBar.ROW = 26
-- After the last bag, gear or skill event, how long before it reads again.
FishingBar.SETTLE = 0.2
-- Its first place, from the middle of the screen.
FishingBar.FIRST_X = 240
FishingBar.FIRST_Y = -80

-- Fishing (Apprentice). The client casts the rank the player knows by name.
FishingBar.SPELL = 7620
-- Its icon, on the Cast plaque.
FishingBar.FISHING_ICON = 136245
-- The main hand, and a fishing pole: weapon (2), fishing pole (20).
FishingBar.MAIN_HAND = 16
FishingBar.POLE_CLASS = 2
FishingBar.POLE_SUBCLASS = 20

-- Lures, best first. Each is in the Forever client's game tables.
FishingBar.LURES = {
    { id = 6533, bonus = 100, name = "Aquadynamic Fish Attractor" },
    { id = 6532, bonus = 75, name = "Bright Baubles" },
    { id = 7307, bonus = 75, name = "Flesh Eating Worm" },
    -- From a camp's Fishing Rack or Fishing Hut; lasts 5 minutes.
    { id = 291005, bonus = 60, name = "Camper's Lure" },
    { id = 6530, bonus = 50, name = "Nightcrawlers" },
    { id = 6811, bonus = 50, name = "Aquadynamic Fish Lens" },
    { id = 268880, bonus = 25, name = "\"Secret\" Bait" },
    { id = 6529, bonus = 25, name = "Shiny Bauble" },
}
-- What each lure's enchant on the pole adds, by the enchant's ID.
FishingBar.LURE_ENCHANTS = { [263] = 25, [264] = 50, [265] = 75, [266] = 100 }

local PLACES = {
    MERCHANT_SHOW = "MERCHANT_CLOSED",
    BANKFRAME_OPENED = "BANKFRAME_CLOSED",
    MAIL_SHOW = "MAIL_CLOSED",
    AUCTION_HOUSE_SHOW = "AUCTION_HOUSE_CLOSED",
    TRADE_SHOW = "TRADE_CLOSED",
}
-- The game's window for each, read only: a close the client never said
-- (walking away from a mailbox) left the window hidden until a /reload.
local PLACE_FRAMES = {
    MERCHANT_SHOW = { "MerchantFrame" },
    BANKFRAME_OPENED = { "BankFrame" },
    MAIL_SHOW = { "MailFrame" },
    AUCTION_HOUSE_SHOW = { "AuctionHouseFrame", "AuctionFrame" },
    TRADE_SHOW = { "TradeFrame" },
}
FishingBar.at = {}
-- The skill each lure needs, as its tooltip says: [itemID] = number, or
-- false when it needs none.
FishingBar.needs = {}

--------------------------------------------------------------------------------
-- Client calls
--------------------------------------------------------------------------------

local function Number(value)
    local ok, n = pcall(function()
        local n = tonumber(value)
        if n then return n + 0 end
    end)
    if ok and type(n) == "number" then return n end
    return nil
end

local function InCombat()
    local fn = rawget(_G, "InCombatLockdown")
    if type(fn) ~= "function" then return false end
    local ok, fighting = pcall(fn)
    return ok and fighting and true or false
end

--- Is a fishing pole in the main hand?
function FishingBar.HoldsPole()
    if type(GetInventoryItemID) ~= "function" then return false end
    local ok, id = pcall(GetInventoryItemID, "player", FishingBar.MAIN_HAND)
    id = ok and Number(id) or nil
    if not id then return false end

    local info = type(C_Item) == "table" and C_Item.GetItemInfoInstant or rawget(_G, "GetItemInfoInstant")
    if type(info) ~= "function" then return false end
    local results = { pcall(info, id) }
    if not results[1] then return false end
    local class, subclass = Number(results[7]), Number(results[8])
    return class == FishingBar.POLE_CLASS and subclass == FishingBar.POLE_SUBCLASS
end

--- The lure on the pole: on (true, false, or nil when the client won't
--- say), seconds left and what it adds (nil when not known).
function FishingBar.LureOnPole()
    if type(GetWeaponEnchantInfo) ~= "function" then return nil end
    local ok, has, expires, _, enchant = pcall(GetWeaponEnchantInfo)
    if not ok then return nil end
    local readable, on = pcall(function() return has == true or has == 1 end)
    if not readable then return nil end
    if not on then return false end
    local ms = Number(expires)
    return true, ms and math.max(0, math.floor(ms / 1000)) or nil,
        FishingBar.LURE_ENCHANTS[Number(enchant) or 0]
end

local function ItemCount(id)
    local fn = type(C_Item) == "table" and C_Item.GetItemCount or rawget(_G, "GetItemCount")
    if type(fn) ~= "function" then return 0 end
    local ok, count = pcall(fn, id)
    return ok and Number(count) or 0
end

local function ItemName(id, fallback)
    local fn = type(C_Item) == "table" and C_Item.GetItemNameByID or nil
    if type(fn) == "function" then
        local ok, name = pcall(fn, id)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    if type(GetItemInfo) == "function" then
        local ok, name = pcall(GetItemInfo, id)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return fallback
end

local function ItemIcon(id)
    if Theme.ItemIcon then
        local ok, icon = pcall(Theme.ItemIcon, id)
        if ok and icon then return icon end
    end
    return 134400
end

--- The client's name for Fishing, else its ID (a secure button casts
--- either).
function FishingBar.SpellName()
    local fn = type(C_Spell) == "table" and C_Spell.GetSpellName or nil
    if type(fn) == "function" then
        local ok, name = pcall(fn, FishingBar.SPELL)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    if type(GetSpellInfo) == "function" then
        local ok, name = pcall(GetSpellInfo, FishingBar.SPELL)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return FishingBar.SPELL
end

--- "Requires %s (%d)" as a pattern that gives the number.
local function SkillPattern()
    local format = rawget(_G, "ITEM_MIN_SKILL")
    if type(format) ~= "string" then format = "Requires %s (%d)" end
    -- Slots first ("%s", "%d", and numbered "%1$s", "%2$d" as the German
    -- client writes them), held as stand-ins while every other character
    -- the pattern reads as magic is escaped, then turned into captures.
    local pattern = format:gsub("%%%d*%$?s", "\1"):gsub("%%%d*%$?d", "\2")
    pattern = pattern:gsub("([%%%(%)%.%[%]%+%-%*%?%^%$])", "%%%1")
    pattern = pattern:gsub("\1", ".+"):gsub("\2", "(%%d+)")
    return pattern
end

--- The Fishing skill a lure needs, from its tooltip, or nil when none.
function FishingBar:Needs(id)
    local known = self.needs[id]
    if known ~= nil then return known or nil end

    local api = rawget(_G, "C_TooltipInfo")
    local get = type(api) == "table" and api.GetItemByID or nil
    if type(get) ~= "function" then return nil end
    local ok, data = pcall(get, id)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end

    local pattern, need = SkillPattern(), false
    for _, line in ipairs(data.lines) do
        local text = type(line) == "table" and ns.Harvest and ns.Harvest.Readable(line.leftText) or nil
        if text then
            local number = text:match(pattern)
            if number then need = Number(number) or false break end
        end
    end
    self.needs[id] = need
    return need or nil
end

--- Is a tooltip line's colour the game's red (a need not met)? Nil when
--- the colour can't be read.
local function LineRed(line)
    local ok, red, green, blue = pcall(function()
        local color = line.leftColor
        if type(color) ~= "table" then return nil end
        if type(color.GetRGB) == "function" then return color:GetRGB() end
        return color.r, color.g, color.b
    end)
    if not ok then return nil end
    red, green, blue = Number(red), Number(green), Number(blue)
    if not (red and green and blue) then return nil end
    return red > 0.9 and green < 0.3 and blue < 0.3
end

--- Does the lure's own tooltip say the skill is short? The game paints its
--- "Requires Fishing (N)" line red until the skill reaches it, in every
--- language. Nil when there is no such line or its colour can't be read.
--- Not kept, since the skill grows; read only to check a short skill.
function FishingBar:Short(id)
    local api = rawget(_G, "C_TooltipInfo")
    local get = type(api) == "table" and api.GetItemByID or nil
    if type(get) ~= "function" then return nil end
    local ok, data = pcall(get, id)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end

    local pattern = SkillPattern()
    for _, line in ipairs(data.lines) do
        local text = type(line) == "table" and ns.Harvest and ns.Harvest.Readable(line.leftText) or nil
        if text and text:match(pattern) then return LineRed(line) end
    end
    return nil
end

--------------------------------------------------------------------------------
-- What it shows
--------------------------------------------------------------------------------

--- The lures in the bags, best first: { id, bonus, name, count, need,
--- usable }.
function FishingBar:Lures(skill)
    local found = {}
    for _, lure in ipairs(self.LURES) do
        local count = ItemCount(lure.id)
        if count > 0 then
            local need = self:Needs(lure.id)
            -- The game's own line wins: red is short, any other colour is
            -- met (a skill read can come back wrong, as it did on a German
            -- client with Nightcrawlers, or not at all). With no colour to
            -- read, the skill read decides.
            local red = need and self:Short(lure.id)
            local short = red == true or (red == nil and need and skill and skill < need) or false
            found[#found + 1] = {
                id = lure.id, bonus = lure.bonus, count = count,
                name = ItemName(lure.id, lure.name),
                need = need,
                usable = not short,
            }
        end
    end
    return found
end

--- "8:42" for seconds left.
function FishingBar.Clock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds % 3600 / 60)
    local rest = seconds % 60
    if hours > 0 then return ("%d:%02d:%02d"):format(hours, minutes, rest) end
    return ("%d:%02d"):format(minutes, rest)
end

--- The lure line's words and colour, and whether Add Lure should glow.
function FishingBar:LureText(lures)
    local on, seconds, bonus = self.LureOnPole()
    if on then
        local left = seconds and L.Format("%s left", self.Clock(seconds)) or ""
        if bonus then
            if left ~= "" then return ("+%d, %s"):format(bonus, left), "good", false end
            return ("+%d"):format(bonus), "good", false
        end
        return left, "good", false
    end
    if #lures == 0 then return L["No lures in your bags"], "warn", false end
    -- Glows only when a lure the skill reaches is in the bags.
    local any = false
    for _, entry in ipairs(lures) do
        if entry.usable ~= false then any = true break end
    end
    return L["None on"], "warn", on == false and any
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

function FishingBar:Enabled()
    return ns.db ~= nil and ns.db.fishingBar == true
end

function FishingBar:SetEnabled(on)
    if not ns.db then return end
    ns.db.fishingBar = on and true or false
    self.closed = nil
    self:Update()
end

--- Is the game's window for a place still up? Nil when it has none to read.
function FishingBar.PlaceShown(open)
    local found
    for _, name in ipairs(PLACE_FRAMES[open] or {}) do
        local frame = rawget(_G, name)
        if type(frame) == "table" and type(frame.IsShown) == "function" then
            local ok, shown = pcall(frame.IsShown, frame)
            if ok and shown then return true end
            if ok then found = false end
        end
    end
    return found
end

--- Let go of a place whose window has closed without saying so.
function FishingBar:ForgetClosedPlaces()
    for open in pairs(self.at) do
        if self.PlaceShown(open) == false then self.at[open] = nil end
    end
end

function FishingBar.Busy()
    for _, open in pairs(FishingBar.at) do
        if open then return true end
    end
    return false
end

--- Should the window be up now?
function FishingBar:Wanted()
    return self:Enabled() and not self.closed and not self.fighting and not InCombat()
        and not self.Busy() and self.HoldsPole()
end

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

local function Tooltip(owner, text)
    owner:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    owner:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

function FishingBar:Build()
    if self.frame then return self.frame end
    local PAD = self.PADDING

    local frame = CreateFrame("Frame", "BlackthornesFarmerFishingFrame", UIParent)
    frame:SetSize(self.WIDTH, self.HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:Hide()

    Theme.Fill(frame, "window")
    local trim
    if ns.Titanforged then
        trim = ns.Titanforged:Dress(frame, {
            title = L["Fishing"],
            close = function() FishingBar:Close() end,
        })
        local left, right, top, bottom = ns.Titanforged.Reach(trim)
        if frame.SetClampRectInsets then
            pcall(frame.SetClampRectInsets, frame, -left, right, top, -bottom)
        end
    else
        Theme.Border(frame, "borderLit")
    end
    Theme.Halo(frame, 8, 0.10)
    self.trim = trim
    -- The box, for See-Through Window: the fill, the glow and the rim,
    -- taken before the plaques and words go on.
    local chrome = ns.PanelStyle and ns.PanelStyle.Chrome(frame) or {}
    if ns.PanelStyle and trim then ns.PanelStyle.Chrome(trim, chrome) end

    frame:SetScript("OnDragStart", function(self)
        if InCombat() then return end
        ns.Motion:Stop(self, "open", true)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        FishingBar:SavePlace()
    end)
    frame:SetScript("OnHide", function()
        FishingBar:StopClock()
        FishingBar.lureGlowing = nil
    end)
    self.frame = frame

    Widgets.ApplySize(frame, ns.db and ns.db.fishingBarScale)
    self.sizeGrip = Widgets.CreateSizeGrip(frame, {
        below = trim and select(4, ns.Titanforged.Reach(trim)) or 0,
        get = function() return ns.db and ns.db.fishingBarScale end,
        save = function(percent) if ns.db then ns.db.fishingBarScale = percent end end,
    })

    local half = math.floor((self.WIDTH - PAD * 2 - 8) / 2)

    -- The gold plaque (UI/Plaque.lua, the owner's pick, 2026-10-27): an
    -- icon, what the click does, and a second line under it. Cast is
    -- itself the secure button.
    local cast = ns.Plaque.Create(frame, {
        name = "BlackthornesFarmerFishingCast",
        template = "SecureActionButtonTemplate",
        width = half,
        height = self.BUTTON_HEIGHT,
        onResize = function(button) FishingBar:Resized(button) end,
    })
    cast:RegisterForClicks("AnyUp")
    cast:SetAttribute("useOnKeyDown", false)
    cast:SetPoint("TOPLEFT", PAD, -36)
    cast:SetIcon(self.FISHING_ICON)
    cast:SetLines(L["Cast"])
    Tooltip(cast, L["Cast your line."])
    self.cast = cast
    self.castSecure = cast

    local lure = ns.Plaque.Create(frame, {
        width = half,
        height = self.BUTTON_HEIGHT,
        onResize = function(button) FishingBar:Resized(button) end,
    })
    lure:SetScript("OnClick", function() FishingBar:ToggleList() end)
    lure:SetPoint("TOPRIGHT", -PAD, -36)
    lure:SetIcon(134400)
    lure:SetLines(L["Add Lure"])
    Tooltip(lure, L["Pick a lure to put on your pole."])
    self.lureButton = lure

    for _, button in ipairs({ cast, lure }) do
        button.natural = self.BUTTON_HEIGHT
    end

    local lureLabel = Theme.CreateLabel(frame, "small", "muted")
    lureLabel:SetPoint("TOPLEFT", PAD, -94)
    lureLabel:SetText(L["Lure:"])
    self.lureLabel = lureLabel
    local lureValue = Theme.CreateLabel(frame, "small", "good", "RIGHT")
    lureValue:SetPoint("TOPRIGHT", -PAD, -94)
    lureValue:SetPoint("LEFT", lureLabel, "RIGHT", 6, 0)
    lureValue:SetWordWrap(true)
    self.lureValue = lureValue

    -- "Use Lure:" On or Off (the owner asked, 2026-12-11): the same choice
    -- as Settings' "Key Skips Lures:" (`oneKeyFishingNoLure`), turned
    -- around, so the two never disagree. Off: the Fish key casts without a
    -- lure and Add Lure stops glowing. A click on Add Lure still works.
    local useLabel = Theme.CreateLabel(frame, "small", "muted")
    useLabel:SetPoint("TOPLEFT", PAD, -114)
    useLabel:SetText(L["Use Lure:"])
    self.useLureLabel = useLabel
    local useLure = Widgets.CreatePickDropdown(frame, {
        { text = L["On"], value = true },
        { text = L["Off"], value = false },
    }, function(value) FishingBar:SetUseLure(value) end)
    useLure:SetPoint("RIGHT", frame, "TOPRIGHT", -PAD, -120)
    useLure:SetValue(self:UsesLure())
    self.useLure = useLure

    if ns.FoldWindow then
        self.foldGem = ns.FoldWindow:Add(frame, {
            key = "FishingBar",
            canFold = function() return not InCombat() end,
            onToggle = function(folded) if folded then FishingBar:HideList() end end,
        })
    end

    self:BuildPanelStyle(frame, chrome)
    self:Place()
    self:FitButtons()
    return frame
end

--- "See-Through Window:" (`fishingBarBare`, off unless ticked): no box, the
--- name in the game's yellow over a thin line, every word outlined, and the
--- gems and size grip only under the mouse (UI/PanelStyle.lua). The plaques
--- keep their own look.
function FishingBar:BuildPanelStyle(frame, chrome)
    local PanelStyle = ns.PanelStyle
    if not PanelStyle then return end
    local plate = self.trim and rawget(self.trim, "plate")
    local title = plate and plate.label
    PanelStyle:Register("fishing", {
        frame = frame,
        chrome = chrome,
        title = title,
        lineRight = self.PADDING,
        noLine = title == nil,
        reach = true,
        buttons = function() return FishingBar:HoverButtons() end,
        refresh = function(on) FishingBar:PaintBare(on) end,
    })
end

--- What shows only while the mouse is on the see-through window.
function FishingBar:HoverButtons()
    local list = {}
    local close = self.trim and rawget(self.trim, "closeButton")
    if close then list[#list + 1] = close end
    if self.foldGem then list[#list + 1] = self.foldGem end
    if self.sizeGrip then list[#list + 1] = self.sizeGrip end
    return list
end

function FishingBar.Bare()
    return ns.PanelStyle ~= nil and ns.PanelStyle:IsBare("fishing")
end

function FishingBar:PaintBare(on)
    if not self.frame then return end
    -- Every word outlined, the greys in parchment, so they read over the world.
    Theme.WordsOverWorld(self.frame, on and true or false)
end

function FishingBar:SetBare(on)
    if not ns.db then return end
    ns.db.fishingBarBare = on and true or false
    if self.frame and ns.PanelStyle then ns.PanelStyle:Apply("fishing") end
end

--- A plaque whose second line wraps (a long lure name, or German) grows
--- taller; the Lure: line and the window move down with it, so nothing
--- sits on the words.
--- The plaque sets its own height to fit its words; keep that as the
--- height it wants, then size both buttons alike.
function FishingBar:Resized(button)
    if button then button.natural = tonumber(button:GetHeight()) or self.BUTTON_HEIGHT end
    self:FitButtons()
end

function FishingBar:FitButtons()
    local frame, label = self.frame, self.lureLabel
    if not (frame and label and self.cast and self.lureButton) then return end
    if InCombat() then return end
    local PAD = self.PADDING
    local tall = math.max(self.BUTTON_HEIGHT,
        self.cast.natural or self.BUTTON_HEIGHT, self.lureButton.natural or self.BUTTON_HEIGHT)
    -- Cast and Add Lure always match, so a two-line lure never leaves
    -- Cast looking short beside it.
    for _, button in ipairs({ self.cast, self.lureButton }) do
        if math.abs((tonumber(button:GetHeight()) or 0) - tall) >= 1 then button:SetHeight(tall) end
    end
    local grow = tall - self.BUTTON_HEIGHT
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", PAD, -94 - grow)
    local value = self.lureValue
    if value then
        value:ClearAllPoints()
        value:SetPoint("TOPRIGHT", -PAD, -94 - grow)
        value:SetPoint("LEFT", label, "RIGHT", 6, 0)
    end
    if self.useLureLabel then
        self.useLureLabel:ClearAllPoints()
        self.useLureLabel:SetPoint("TOPLEFT", PAD, -114 - grow)
        self.useLure:ClearAllPoints()
        self.useLure:SetPoint("RIGHT", frame, "TOPRIGHT", -PAD, -120 - grow)
    end
    -- The fishing panel's strip sits under the Lure: line while it is on.
    local strip = ns.FishingPanel and ns.FishingPanel:StripHeight() or 0
    local folded = ns.FoldWindow and ns.FoldWindow:IsFolded(frame)
    if ns.FishingPanel and not folded then ns.FishingPanel:PlaceStrip(frame, -138 - grow) end
    if not folded then frame:SetHeight(self.HEIGHT + grow + strip) end
end

--- Put it where it was left, else in its first place.
function FishingBar:Place()
    local frame = self.frame
    if not frame then return end
    frame:ClearAllPoints()
    local x, y = Number(ns.db and ns.db.fishingBarX), Number(ns.db and ns.db.fishingBarY)
    if x and y then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        frame:SetPoint("TOPLEFT", UIParent, "CENTER", self.FIRST_X, self.FIRST_Y)
    end
end

--- Keep where its top left corner is now.
function FishingBar:SavePlace()
    local frame = self.frame
    if not frame or not ns.db then return end
    local ok, left, top = pcall(function() return frame:GetLeft(), frame:GetTop() end)
    if ok and type(left) == "number" and type(top) == "number" then
        ns.db.fishingBarX, ns.db.fishingBarY = left, top
    end
    self:Place()
end

--- The close gem: put away until the pole comes off and on again.
function FishingBar:Close()
    if InCombat() then return end
    self.closed = true
    self:HideList()
    if self.frame then self.frame:Hide() end
end

--------------------------------------------------------------------------------
-- The lure list
--------------------------------------------------------------------------------

function FishingBar:BuildList()
    if self.list then return self.list end
    local frame = self:Build()

    local list = CreateFrame("Frame", nil, frame)
    list:SetWidth(self.WIDTH)
    local below = self.trim and select(4, ns.Titanforged.Reach(self.trim)) or 0
    list:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -(below + 6))
    list:EnableMouse(true)
    list:Hide()
    Theme.Fill(list, "window")
    Theme.Border(list, "accent")

    local heading = Theme.CreateLabel(list, "small", "gilt")
    heading:SetPoint("TOPLEFT", 10, -8)
    heading:SetText(L["Your Lures"])

    local empty = Theme.CreateLabel(list, "small", "dim")
    empty:SetPoint("TOPLEFT", 10, -30)
    empty:SetPoint("TOPRIGHT", -10, -30)
    empty:SetWordWrap(true)
    empty:SetText(L["No lures in your bags"])
    list.empty = empty

    list.rows = {}
    self.list = list
    return list
end

--- One row, a secure button: the lure's icon, its name in its rarity
--- colour, what it adds in green and how many.
function FishingBar:Row(index)
    local list = self:BuildList()
    local row = list.rows[index]
    if row then return row end

    row = CreateFrame("Button", "BlackthornesFarmerFishingLure" .. index, list, "SecureActionButtonTemplate")
    row:SetHeight(self.ROW)
    row:SetPoint("TOPLEFT", 6, -26 - (index - 1) * self.ROW)
    row:SetPoint("TOPRIGHT", -6, -26 - (index - 1) * self.ROW)
    row:RegisterForClicks("AnyUp")
    row:SetAttribute("useOnKeyDown", false)

    local stripe = row:CreateTexture(nil, "BACKGROUND")
    stripe:SetAllPoints(row)
    stripe:SetColorTexture(Theme.Unpack(index % 2 == 1 and "glass" or "glassAlt"))

    local rule = row:CreateTexture(nil, "BORDER")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)
    rule:SetColorTexture(Theme.Unpack("border", 0.6))

    -- Under the words: the game draws HIGHLIGHT above every layer, labels
    -- too, so a solid hover color there blanked the row.
    local hover = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    hover:SetAllPoints(row)
    hover:SetColorTexture(Theme.Unpack("glassHover"))
    hover:Hide()
    row.hoverLight = hover
    local edge = row:CreateTexture(nil, "ARTWORK", nil, 7)
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(2)
    edge:SetColorTexture(Theme.Unpack("accentHi"))
    edge:Hide()
    row.hoverEdge = edge

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", 4, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local count = Theme.CreateLabel(row, "small", "muted", "RIGHT")
    count:SetPoint("RIGHT", -6, 0)
    row.count = count

    local bonus = Theme.CreateLabel(row, "small", "good", "RIGHT")
    bonus:SetPoint("RIGHT", count, "LEFT", -6, 0)
    row.bonus = bonus

    local name = Theme.CreateLabel(row, "small", "text")
    name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    name:SetPoint("RIGHT", bonus, "LEFT", -6, 0)
    name:SetWordWrap(true)
    row.name = name

    row:HookScript("OnEnter", function(self)
        self.hoverLight:Show()
        self.hoverEdge:Show()
        local data = self.data
        if not (data and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not data.usable and data.need then
            GameTooltip:SetText(L.Format("Needs Fishing %d", data.need), 1, 0.4, 0.3, 1, true)
        elseif not pcall(GameTooltip.SetItemByID, GameTooltip, data.id) then
            GameTooltip:SetText(data.name, 1, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row:HookScript("OnLeave", function(self)
        self.hoverLight:Hide()
        self.hoverEdge:Hide()
        if GameTooltip then GameTooltip:Hide() end
    end)
    -- The list goes once a lure is picked.
    row:SetScript("PostClick", function(self)
        if self.data and self.data.usable and not InCombat() then FishingBar:HideList() end
    end)

    list.rows[index] = row
    return row
end

function FishingBar:DrawList()
    local list = self.list
    if not (list and list:IsShown()) or InCombat() then return end
    local lures = self:Lures(self.Skill())

    for index, data in ipairs(lures) do
        local row = self:Row(index)
        row.data = data
        row.icon:SetTexture(ItemIcon(data.id))
        row.icon:SetDesaturated(not data.usable)
        local name = data.usable and ns.Util.ColorItem(data.name, data.id) or data.name
        row.name:SetText(name)
        row.name:SetTextColor(Theme.Unpack(data.usable and "text" or "dim"))
        row.bonus:SetText(("+%d"):format(data.bonus))
        row.bonus:SetTextColor(Theme.Unpack(data.usable and "good" or "dim"))
        row.count:SetText(("x%d"):format(data.count))
        if data.usable then
            row:SetAttribute("type", "macro")
            row:SetAttribute("macrotext", ("/use item:%d\n/use %d"):format(data.id, self.MAIN_HAND))
        else
            row:SetAttribute("type", nil)
            row:SetAttribute("macrotext", nil)
        end
        row:Show()
    end
    for index = #lures + 1, #list.rows do
        local row = list.rows[index]
        row.data = nil
        row:SetAttribute("type", nil)
        row:SetAttribute("macrotext", nil)
        row:Hide()
    end

    if #lures == 0 then
        list.empty:Show()
        list:SetHeight(58)
    else
        list.empty:Hide()
        list:SetHeight(32 + #lures * self.ROW)
    end
end

function FishingBar:ToggleList()
    if InCombat() then return end
    local list = self:BuildList()
    if list:IsShown() then
        list:Hide()
    else
        list:Show()
        self:DrawList()
    end
end

function FishingBar:HideList()
    if self.list and not InCombat() then self.list:Hide() end
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

--- Your Fishing skill and its cap, or nil when the client won't say.
function FishingBar.Skill()
    local gather = ns.GatherToCap
    if not (gather and type(gather.ReadSkill) == "function") then return nil end
    local ok, skill, cap = pcall(gather.ReadSkill, "Fishing")
    if not ok then return nil end
    return skill, cap
end

--- What the game adds on top of the Fishing skill: lure, pole, gloves and
--- food together, as the client says; when it won't say, the lure on the
--- pole only. 0 when nothing is added.
function FishingBar.Bonus()
    local gather = ns.GatherToCap
    if gather and type(gather.ReadBonus) == "function" then
        local ok, bonus = pcall(gather.ReadBonus, "Fishing")
        if ok and type(bonus) == "number" then return math.max(0, bonus) end
    end
    local ok, on, _, bonus = pcall(FishingBar.LureOnPole)
    if ok and on and type(bonus) == "number" then return bonus end
    return 0
end

--- The Cast plaque's second line: "Fishing 150 / 300", or with a bonus
--- "Fishing 150 +100 / 300". Nil when the skill can't be read.
function FishingBar.SkillLine(skill, cap, bonus)
    if not skill then return nil end
    if bonus and bonus > 0 then
        return L.Format("Fishing %d +%d / %d", skill, bonus, cap or skill)
    end
    return L.Format("Fishing %d / %d", skill, cap or skill)
end

function FishingBar:DrawLines()
    if not (self.frame and self.frame:IsShown()) then return end
    local skill, cap = self.Skill()
    local lures = self:Lures(skill)
    self.shownLures = lures
    local text, color, glow = self:LureText(lures)
    self.lureValue:SetText(text)
    self.lureValue:SetTextColor(Theme.Unpack(color))
    self:Glow(glow)
    -- The best lure the skill reaches; one it's short for is never offered.
    local best
    for _, entry in ipairs(lures) do
        if entry.usable then best = entry break end
    end
    local button = self.lureButton
    -- With none in the bags it wears a lure's look, dimmed, never a "?".
    local looks = FishingBar.LURES[#FishingBar.LURES]
    button:SetIcon(ItemIcon(best and best.id or looks.id))
    button:SetLines(L["Add Lure"], best and L.Format("%s, %d left", best.name, best.count) or nil)
    button:SetAlpha(best and 1 or 0.55)

    -- The skill sits on the Cast plaque.
    self.cast:SetLines(L["Cast"], self.SkillLine(skill, cap, skill and self.Bonus()))

    -- The time left moves once a second, only while a lure is on.
    if self.LureOnPole() then self:StartClock() else self:StopClock() end
end

function FishingBar:StartClock()
    if self.clock or type(C_Timer) ~= "table" or type(C_Timer.NewTicker) ~= "function" then return end
    self.clock = C_Timer.NewTicker(1, function()
        if not (FishingBar.frame and FishingBar.frame:IsShown()) then
            FishingBar:StopClock()
            return
        end
        local text, color, glow = FishingBar:LureText(FishingBar.shownLures or {})
        FishingBar.lureValue:SetText(text)
        FishingBar.lureValue:SetTextColor(Theme.Unpack(color))
        FishingBar:Glow(glow)
        if color ~= "good" then FishingBar:StopClock() end
    end)
end

--- "Use Lure:" is on unless Key Skips Lures is.
function FishingBar:UsesLure()
    return not (ns.db and ns.db.oneKeyFishingNoLure == true)
end

function FishingBar:SetUseLure(on)
    if not ns.db then return end
    if ns.OneKeyFishing then
        ns.OneKeyFishing:SetSkipsLures(not on)
    else
        ns.db.oneKeyFishingNoLure = not on
        self:ShowUseLure()
    end
end

--- Show the choice as saved, from either place it is changed.
function FishingBar:ShowUseLure()
    local useLure = rawget(self, "useLure")
    if not useLure then return end
    useLure:SetValue(self:UsesLure())
    if self.frame and self.frame:IsShown() then self:DrawLines() end
end

--- Add Lure's glow breathes while no lure is on and one is in the bags,
--- and only while Use Lure is on.
function FishingBar:Glow(on)
    on = (on and self:UsesLure()) and true or false
    if on == self.lureGlowing then return end
    self.lureGlowing = on
    self.lureButton:SetGlowing(on)
end

--- A catch came in: the Cast plaque flashes gold, a small cheer.
function FishingBar:Caught()
    local cast = rawget(self, "cast")
    if cast and self.frame and self.frame:IsShown() then cast:Flash() end
end

function FishingBar:StopClock()
    if self.clock then
        pcall(function() self.clock:Cancel() end)
        self.clock = nil
    end
end

--- Show or hide it for how things stand, and draw what shows.
function FishingBar:Update()
    if self.fighting or InCombat() then return end
    self:ForgetClosedPlaces()
    local holds = self.HoldsPole()
    -- Taking the pole off lets the close gem's choice go.
    if not holds then self.closed = nil end

    if not self:Wanted() then
        self:HideList()
        if self.frame then self.frame:Hide() end
        return
    end

    local frame = self:Build()
    self.castSecure:SetAttribute("type", "spell")
    self.castSecure:SetAttribute("spell", self.SpellName())
    if not frame:IsShown() then frame:Show() end
    self:DrawLines()
    self:DrawList()
    self:FitButtons()
end

--- Bag, gear and skill events come in bursts: one read after they settle.
function FishingBar:Changed()
    if self.pending then return end
    self.pending = true
    C_Timer.After(self.SETTLE, function()
        FishingBar.pending = nil
        -- A fight's end the client never said leaves no lock behind.
        if not InCombat() then FishingBar.fighting = false end
        FishingBar:Update()
    end)
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

function FishingBar:OnEnable()
    local function Changed() FishingBar:Changed() end
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", Changed)
    ns.RegisterEvent(self, "PLAYER_EQUIPMENT_CHANGED", Changed)
    ns.RegisterPlayerEvent(self, "UNIT_INVENTORY_CHANGED", function(_, _, unit)
        if unit == nil or unit == "player" then Changed() end
    end)
    ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", Changed)
    ns.RegisterEvent(self, "SKILL_LINES_CHANGED", Changed)
    -- Walking away from a mailbox or shop; nothing on a client without it.
    ns.RegisterEvent(self, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Changed)

    -- Just before combat locks secure frames: hidden while it still may be.
    ns.RegisterEvent(self, "PLAYER_REGEN_DISABLED", function()
        FishingBar.fighting = true
        if FishingBar.list then FishingBar.list:Hide() end
        if FishingBar.frame then FishingBar.frame:Hide() end
    end)
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        FishingBar.fighting = false
        FishingBar:Update()
    end)

    for open, close in pairs(PLACES) do
        ns.RegisterEvent(self, open, function()
            FishingBar.at[open] = true
            FishingBar:Update()
        end)
        ns.RegisterEvent(self, close, function()
            FishingBar.at[open] = nil
            FishingBar:Update()
        end)
    end
end

ns.RegisterCommand("fishbar", L["Cast and lure buttons while you hold a fishing pole."], function(rest)
    local word = ns.Util.Trim(rest or ""):lower()
    local on
    if word == "on" then on = true elseif word == "off" then on = false else on = not FishingBar:Enabled() end
    FishingBar:SetEnabled(on)
    ns.Print(L["Fishing Buttons:"] .. " " .. (on and L["On"] or L["Off"]))
end)

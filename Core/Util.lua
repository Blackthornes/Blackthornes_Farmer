-- Blackthornes Farmer -- Core/Util.lua
-- Small text helpers shared by the search and the window.

local _, ns = ...

local Util = {}
ns.Util = Util

function Util.Trim(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Is the client in English? The data names items, zones and skills in
--- English, so only another language needs the client's own names looked
--- up. A client that will not say counts as English, as before.
function Util.EnglishClient()
    if type(GetLocale) ~= "function" then return true end
    local ok, locale = pcall(GetLocale)
    if not ok or type(locale) ~= "string" then return true end
    return locale == "enUS" or locale == "enGB"
end

--- Strip the |cffffffff ... |r escapes, so text can be measured or compared.
function Util.StripColor(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function Util.Colored(colorKey, text)
    return ("|c%s%s|r"):format(ns.COLORS[colorKey] or ns.COLORS.text, text)
end

--- The colour key of a drop chance: common, fair or rare.
function Util.RateColor(chance)
    if chance >= 40 then return "good" end
    if chance >= 15 then return "accent" end
    return "muted"
end

--- A "ffrrggbb" colour as the four numbers SetTextColor takes.
function Util.HexColor(hex)
    if type(hex) ~= "string" or #hex ~= 8 then return nil end

    local r = tonumber(hex:sub(3, 4), 16)
    local g = tonumber(hex:sub(5, 6), 16)
    local b = tonumber(hex:sub(7, 8), 16)
    if not (r and g and b) then return nil end

    return r / 255, g / 255, b / 255, 1
end

--- "1 spot" / "4 spots", because "1 spots" reads as a bug.
function Util.Plural(count, singular, plural)
    if count == 1 then return "1 " .. singular end
    return ("%d %s"):format(count, plural or (singular .. "s"))
end

--- A copy of `items` in the order a sortable heading asks for: by
--- `valueOf(item)` (a number or a string), lowest first when `ascending`,
--- else highest first. Items with nothing to sort by (nil) go last either
--- way, and ties keep the order they came in, so a heading never shuffles
--- rows it cannot tell apart.
function Util.SortBy(items, ascending, valueOf)
    local keyed = {}
    for index, item in ipairs(items or {}) do
        local value = valueOf(item)
        if type(value) == "string" then value = value:lower() end
        if value ~= nil and type(value) ~= "number" and type(value) ~= "string" then value = nil end
        keyed[index] = { item = item, value = value, position = index }
    end

    table.sort(keyed, function(a, b)
        if (a.value == nil) ~= (b.value == nil) then return b.value == nil end
        if a.value ~= nil and type(a.value) == type(b.value) and a.value ~= b.value then
            if ascending then return a.value < b.value end
            return a.value > b.value
        end
        return a.position < b.position
    end)

    local sorted = {}
    for index, entry in ipairs(keyed) do sorted[index] = entry.item end
    return sorted
end

--------------------------------------------------------------------------------
-- Item names in their rarity colour
--
-- The owner asked (2026-10-18) for item names to show in their rarity colour
-- everywhere: grey, white, green, blue, purple, orange, as the bags draw
-- them. An item's quality comes from the colour its loot link carried (kept
-- in the tracker's looks), else the client, by its ID (the database's, else
-- the one the loot link gave). A quality is kept once found, by ID and by
-- name; a miss stays a miss and asks the client to load the item once, so
-- nothing is asked every draw. When an item asked for arrives, the lists
-- that name items are told once (a short wait gathers a burst), and redraw.
--------------------------------------------------------------------------------

local qualityByID = {}
local qualityByName = {}
local requested = {}
local missedAt = {}
local hexOfQuality = {}
-- A miss is asked of the client again only after this long (or once the
-- item arrives), so a label drawn every frame never asks every frame.
Util.RARITY_RETRY = 5

-- What redraws when a late quality comes in: [key] = function, each called
-- in a pcall.
Util.rarityWatchers = {}

-- The game's own colours, for a client that will not say.
local FALLBACK_HEX = {
    [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd",
    [4] = "ffa335ee", [5] = "ffff8000", [6] = "ffe6cc80", [7] = "ff00ccff",
}

local function Number(value)
    return ns.Harvest.ReadableNumber(value)
end

local function Channel(value)
    value = Number(value)
    if not value then return nil end
    return math.max(0, math.min(255, math.floor(value * 255 + 0.5)))
end

--- "ff1eff00" for a quality, 0 to 7; nil for anything else.
function Util.QualityHex(quality)
    quality = tonumber(quality)
    if not quality then return nil end
    local known = hexOfQuality[quality]
    if known then return known end

    local hex
    local colors = _G.ITEM_QUALITY_COLORS
    local color = type(colors) == "table" and colors[quality] or nil
    if type(color) == "table" then
        local r, g, b = Channel(color.r), Channel(color.g), Channel(color.b)
        if r and g and b then hex = ("ff%02x%02x%02x"):format(r, g, b) end
    end
    if not hex and type(C_Item) == "table" and type(C_Item.GetItemQualityColor) == "function" then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
        r, g, b = ok and Channel(r), ok and Channel(g), ok and Channel(b)
        if r and g and b then hex = ("ff%02x%02x%02x"):format(r, g, b) end
    end
    hex = hex or FALLBACK_HEX[quality]
    if hex then hexOfQuality[quality] = hex end
    return hex
end

local function QualityOfColor(color)
    if type(color) ~= "string" then return nil end
    color = color:lower()
    for quality, hex in pairs(FALLBACK_HEX) do
        if hex == color then return quality end
    end
    return nil
end

local function AskClient(id)
    local item = type(C_Item) == "table" and C_Item or nil
    if item and type(item.GetItemQualityByID) == "function" then
        local ok, quality = pcall(item.GetItemQualityByID, id)
        quality = ok and Number(quality) or nil
        if quality then return quality end
    end
    local getInfo = (item and item.GetItemInfo) or _G.GetItemInfo
    if type(getInfo) == "function" then
        local ok, quality = pcall(function() return select(3, getInfo(id)) end)
        quality = ok and Number(quality) or nil
        if quality then return quality end
    end
    return nil
end

local notifying = false

local function Notify()
    notifying = false
    for _, fn in pairs(Util.rarityWatchers) do pcall(fn) end
end

local function Arrived(itemID)
    local id = Number(itemID)
    if not (id and requested[id]) then return end
    requested[id] = nil
    missedAt[id] = nil
    local quality = AskClient(id)
    if not quality then return end
    qualityByID[id] = quality
    if notifying then return end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        notifying = true
        C_Timer.After(0.3, Notify)
    else
        Notify()
    end
end

local listening = false

local function Request(id)
    if requested[id] then return end
    requested[id] = true
    if not listening and ns.RegisterEvent then
        listening = true
        ns.RegisterEvent(Util, "GET_ITEM_INFO_RECEIVED", function(_, _, itemID) Arrived(itemID) end)
    end
    ns.DB.AskForItem(id)
end

--- The ID that goes with an item's name: the database's, else its loot link's.
function Util.ItemIDOf(name)
    if type(name) ~= "string" then return nil end
    local DB = ns.DB
    if DB and DB.items then
        local item = DB.items[name:lower()]
        if not item and type(DB.GetItem) == "function" then
            local ok, found = pcall(DB.GetItem, DB, name)
            item = ok and found or nil
        end
        if type(item) == "table" and tonumber(item.id) then return tonumber(item.id) end
    end
    local looks = ns.db and type(ns.db.tracker) == "table" and ns.db.tracker.looks
    local look = type(looks) == "table" and looks[name]
    if type(look) ~= "table" and ns.Tracker and ns.Tracker.rollLooks then
        local suffix = ns.Tracker.rollLooks[name]
        look = suffix and looks and looks[suffix]
    end
    return type(look) == "table" and tonumber(look.id) or nil
end

--- An item's quality, 0 to 7, by name and/or ID; nil while nobody knows.
function Util.ItemQuality(name, id)
    if type(name) ~= "string" then name = nil end
    id = tonumber(id)

    if id and qualityByID[id] then return qualityByID[id] end
    if name and qualityByName[name] then return qualityByName[name] end

    -- The colour its own loot link carried.
    if name then
        local looks = ns.db and type(ns.db.tracker) == "table" and ns.db.tracker.looks
        local look = type(looks) == "table" and looks[name]
        if type(look) ~= "table" and ns.Tracker and ns.Tracker.rollLooks and looks then
            local suffix = ns.Tracker.rollLooks[name]
            look = suffix and looks[suffix]
        end
        if type(look) == "table" then
            local quality = QualityOfColor(look.color)
            if quality then
                qualityByName[name] = quality
                return quality
            end
            id = id or tonumber(look.id)
        end
    end

    id = id or Util.ItemIDOf(name)
    if not id then return nil end
    if qualityByID[id] then return qualityByID[id] end

    local now = type(GetTime) == "function" and tonumber((select(2, pcall(GetTime)))) or 0
    local missed = missedAt[id]
    if missed and now >= missed and now - missed < Util.RARITY_RETRY then return nil end

    local quality = AskClient(id)
    if quality then
        qualityByID[id] = quality
        missedAt[id] = nil
        return quality
    end
    missedAt[id] = now
    Request(id)
    return nil
end

--- "ff1eff00" for an item, or nil while its quality is not known.
function Util.ItemHex(name, id)
    return Util.QualityHex(Util.ItemQuality(name, id))
end

--- An item's rarity colour as three numbers, or nil while not known.
function Util.ItemRGB(name, id)
    local hex = Util.ItemHex(name, id)
    if not hex then return nil end
    return tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
        tonumber(hex:sub(7, 8), 16) / 255
end

--- `text` (the item's name when nil) wrapped in the item's rarity colour,
--- or as it is while the quality is not known. For showing only: never
--- save, compare or share what it gives.
function Util.ColorItem(name, id, text)
    text = text or name
    if type(text) ~= "string" or text == "" then return text end
    local hex = Util.ItemHex(name, id)
    if not hex then return text end
    return ("|c%s%s|r"):format(hex, text)
end

--- The item's rarity colour as hex, else the colour `colorKey` names
--- (ns.COLORS), for text that had one of its own before.
function Util.ItemHexOr(colorKey, name, id)
    return Util.ItemHex(name, id) or ns.COLORS[colorKey] or ns.COLORS.text
end

--- `text` (the name when nil) in the item's rarity colour, else in the
--- colour `colorKey` names.
function Util.ColorItemOr(colorKey, name, id, text)
    text = text or name
    if type(text) ~= "string" then return text end
    return ("|c%s%s|r"):format(Util.ItemHexOr(colorKey, name, id), text)
end

--- Redraw `fn` (in a pcall) when a quality comes in late.
function Util.OnRarity(key, fn)
    Util.rarityWatchers[key] = fn
end

--- For the tests: forget what was learned.
function Util.ForgetRarity()
    qualityByID, qualityByName, requested, missedAt = {}, {}, {}, {}
    hexOfQuality = {}
end

--------------------------------------------------------------------------------
-- Whole days
--------------------------------------------------------------------------------

--- About noon on the day `at` (wall clock seconds) falls on, to count
--- whole days from. A day is 23 or 25 hours long when the clocks change, so
--- 24 hours back from late evening or just after midnight can land on the
--- wrong day; from noon it never does. `at` itself when the clock can't be
--- read.
function Util.Noon(at)
    local fn = _G.date or (os and os.date)
    if type(at) ~= "number" or type(fn) ~= "function" then return at end
    local ok, parts = pcall(fn, "*t", at)
    if not ok or type(parts) ~= "table" then return at end
    local hour, minute, second = tonumber(parts.hour), tonumber(parts.min), tonumber(parts.sec)
    if not (hour and minute and second) then return at end
    return at - (hour * 3600 + minute * 60 + second) + 12 * 3600
end

--- Places where the bags fill on purpose: [event that opens] = event that
--- closes.
Util.PLACES = {
    MERCHANT_SHOW = "MERCHANT_CLOSED",
    BANKFRAME_OPENED = "BANKFRAME_CLOSED",
    MAIL_SHOW = "MAIL_CLOSED",
    AUCTION_HOUSE_SHOW = "AUCTION_HOUSE_CLOSED",
    TRADE_SHOW = "TRADE_CLOSED",
}

--- Stop `owner`'s ticker and, given `fn`, start one that calls it every
--- `seconds`.
function Util.Watch(owner, seconds, fn)
    if owner.ticker then
        pcall(owner.ticker.Cancel, owner.ticker)
        owner.ticker = nil
    end
    if fn and type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        owner.ticker = C_Timer.NewTicker(seconds, fn)
    end
end

--- A fight is on.
function Util.InCombat()
    local ok, fighting = pcall(InCombatLockdown)
    return ok and fighting and true or false
end

--- One of the game's bag functions, by name, called with the rest; nil when
--- it is missing or fails.
function Util.Container(name, ...)
    local api = rawget(_G, "C_Container")
    local fn = type(api) == "table" and api[name] or rawget(_G, name)
    if type(fn) ~= "function" then return nil end
    local results = { pcall(fn, ...) }
    if not results[1] then return nil end
    return unpack(results, 2)
end

--- A client number as a plain one; a secret value reads as nil.
function Util.Number(value)
    local ok, n = pcall(function()
        local n = tonumber(value)
        if n then return n + 0 end
    end)
    if ok and type(n) == "number" then return n end
    return nil
end

--- object[key], or nil when the client will not let us read it.
function Util.Field(object, key)
    if type(object) ~= "table" then return nil end
    local ok, value = pcall(function() return object[key] end)
    if ok then return value end
    return nil
end

--------------------------------------------------------------------------------
-- Letting old entries go
--
-- Tables of corpses opened this session grew all session long. A corpse is
-- gone from the world long before half an hour, so an entry that old can go.
-- Each new entry looks at a few of the oldest and lets go of those past the
-- age, so nothing runs on a timer and no frame does much. Session tables only:
-- nothing saved goes through this.
--------------------------------------------------------------------------------

--- The game's clock, or nil when the client won't say.
function Util.Now()
    if type(GetTime) ~= "function" then return nil end
    local ok, now = pcall(GetTime)
    if ok and type(now) == "number" then return now end
    return nil
end

--- A first in, first out list of keys with when each came in.
-- forget(key) is called for each key let go.
function Util.NewAging(seconds, forget, perStep)
    local aging = { keys = {}, times = {}, head = 1, seconds = seconds,
        perStep = perStep or 4, forget = forget }

    function aging:Add(key, now)
        now = now or Util.Now()
        if key == nil or not now then return end
        local n = #self.keys + 1
        self.keys[n], self.times[n] = key, now
        self:Sweep(now)
    end

    function aging:Sweep(now)
        now = now or Util.Now()
        if not now then return end
        local done = 0
        while done < self.perStep do
            local at = self.times[self.head]
            if not at or now - at < self.seconds then break end
            local key = self.keys[self.head]
            self.keys[self.head], self.times[self.head] = false, false
            self.head = self.head + 1
            done = done + 1
            pcall(self.forget, key)
        end
        -- Shift down now and then, so the lists don't keep their dead front.
        if self.head > 64 and self.head * 2 > #self.keys then
            local keys, times = {}, {}
            for i = self.head, #self.keys do
                keys[#keys + 1], times[#times + 1] = self.keys[i], self.times[i]
            end
            self.keys, self.times, self.head = keys, times, 1
        end
    end

    function aging:Clear()
        self.keys, self.times, self.head = {}, {}, 1
    end

    return aging
end


--------------------------------------------------------------------------------
-- Headings in the glass look (2026-12-17)
--------------------------------------------------------------------------------

-- The glass look writes headings, chips and tags in Title Case, not ALL
-- CAPS: "PER KILL" reads "Per Kill". Every other look keeps the capitals.
-- Each language follows its own habit: English and German start every word
-- big but a few small ones, French, Spanish and Russian start only the
-- first, and Chinese has no case. Short words kept in capitals in every
-- language (XP and the like) stay so.

local KEEP = {
    XP = true, EP = true, PE = true, AH = true, HV = true, NPC = true, PNJ = true, PNG = true,
    PNJS = true, ID = true, ["ОП"] = true,
}
local SMALL = {
    en = { a = true, an = true, ["and"] = true, ["or"] = true, of = true, the = true, to = true,
        by = true, ["for"] = true, at = true },
    de = { pro = true, je = true, bei = true, von = true, mit = true, ["für"] = true, und = true,
        oder = true, im = true, am = true, zu = true, ["über"] = true, der = true, die = true, das = true, den = true,
        dem = true, des = true, ein = true, eine = true },
}

-- One UTF-8 letter in the other case: A to Z, the accented Latin letters
-- and the Cyrillic ones. Anything else stays as it is.
local function Lower(char)
    local a, b = char:byte(1, 2)
    if #char == 1 then return char:lower() end
    if a == 0xC3 and b >= 0x80 and b <= 0x9E and b ~= 0x97 then return string.char(a, b + 32) end
    if a == 0xD0 and b >= 0x90 and b <= 0x9F then return string.char(0xD0, b + 32) end
    if a == 0xD0 and b >= 0xA0 and b <= 0xAF then return string.char(0xD1, b - 32) end
    if a == 0xD0 and b == 0x81 then return string.char(0xD1, 0x91) end
    return char
end

local function Upper(char)
    local a, b = char:byte(1, 2)
    if #char == 1 then return char:upper() end
    if a == 0xC3 and b >= 0xA0 and b <= 0xBE and b ~= 0xB7 then return string.char(a, b - 32) end
    if a == 0xD0 and b >= 0xB0 and b <= 0xBF then return string.char(0xD0, b - 32) end
    if a == 0xD1 and b >= 0x80 and b <= 0x8F then return string.char(0xD0, b + 32) end
    if a == 0xD1 and b == 0x91 then return string.char(0xD0, 0x81) end
    return char
end

local function Each(text, fn)
    return (text:gsub("[%z\1-\127\194-\244][\128-\191]*", fn))
end

--- The client's language family for headings: "en", "de", "sentence"
--- (French, Spanish, Russian and the rest) or "none" (no letter case).
local headingStyle

function Util.HeadingStyle()
    if headingStyle then return headingStyle end
    local locale = "enUS"
    if type(GetLocale) == "function" then
        local ok, value = pcall(GetLocale)
        if ok and type(value) == "string" then locale = value end
    end
    headingStyle = locale:find("^en") and "en" or locale == "deDE" and "de"
        or (locale == "zhCN" or locale == "zhTW" or locale == "koKR") and "none" or "sentence"
    return headingStyle
end

--- `text` in Title Case if it is all capitals now, as the client's
--- language writes a heading; anything with a small letter in it is left
--- alone. `style` is for tests (see Util.HeadingStyle).
function Util.TitleCase(text, style)
    if type(text) ~= "string" or text == "" then return text end
    style = style or Util.HeadingStyle()
    if style == "none" then return text end
    if Each(text, Upper) ~= text then return text end
    local first = true
    return (text:gsub("[^%s/]+", function(word)
        local was = first
        first = false
        local bare = word:gsub("[%p%d]+$", "")
        if KEEP[bare] then return word end
        local low = Each(word, Lower)
        local small = SMALL[style]
        if not was and (style == "sentence" or (small and small[low])) then return low end
        local head, rest = low:match("^([%z\1-\127\194-\244][\128-\191]*)(.*)$")
        if not head then return low end
        return Upper(head) .. rest
    end))
end

--- A heading as drawn: Title Case in the glass look, as given in every
--- other look.
function Util.Heading(text)
    local glass = ns.GlassLook
    if glass and type(glass.On) == "function" and glass.On() == true then
        return Util.TitleCase(text)
    end
    return text
end

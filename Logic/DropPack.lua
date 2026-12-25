-- Blackthornes Farmer -- Logic/DropPack.lua
-- The drops players sent, kept in the save as short lines of text.
--
-- Only an account that plays a receiving character holds them
-- (Logic/Contribute.lua): `sharedDrops` has one record a mob and spot, and
-- `sharedIn` a ledger a sender of what was taken. As tables they were most
-- of the save, 66 MB of memory; as text they are about a tenth. A record in
-- either is a table or a line of text. Text is opened when its sender sends
-- that record again, and packed again afterwards.
--
-- Nothing is ever guessed: a line takes a table's place only when opening
-- it gives back the very same table. Anything else stays a table. A line
-- that can't be opened is left as it is and nothing is added to it.
--
-- A record:  1|c30|mGray Wolf|zElwynn Forest|n299|i|12:14:2589:=Linen Cloth|;
--   A field is a letter and its value. An item is corpses:count:id:name,
--   the count left out when it is the same, the id when there is none, and
--   "=" before the name when the item holds its name itself.
-- A ledger's hashes:  2|short=hash|short=hash|;
-- Every line ends in ";", so one that was cut short can't be read.
--
-- `tools/harvest_import.py` opens both kinds with OpenAll, so this file must
-- load with nothing but its namespace.

local _, ns = ...

local DropPack = {}
ns.DropPack = DropPack

local FIELDS = { -- letter, field, is it a number
    { "c", "corpses", true }, { "m", "mob" }, { "z", "zone" }, { "l", "location" },
    { "n", "npc", true }, { "a", "minLevel", true }, { "b", "maxLevel", true },
}
local BY_LETTER = {}
for _, field in ipairs(FIELDS) do BY_LETTER[field[1]] = field end

local concat, format, floor = table.concat, string.format, math.floor

--- A number as text that reads back the same, or nil.
local function Number(value)
    if type(value) ~= "number" then return nil end
    local text = value == floor(value) and value >= 0 and value < 2 ^ 31 and format("%d", value)
        or format("%.17g", value)
    return tonumber(text) == value and text or nil
end

--- The same all the way down, both ways round.
local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do
        if not Same(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end
DropPack.Same = Same

local function PackRecord(record)
    local out = { "1" }
    for _, field in ipairs(FIELDS) do
        local value = record[field[2]]
        if value ~= nil then
            value = field[3] and Number(value) or not field[3] and type(value) == "string" and value or nil
            if not value then return nil end
            out[#out + 1] = field[1] .. value
        end
    end
    if type(record.coords) == "table" then
        local x, y = Number(record.coords[1]), Number(record.coords[2])
        if not (x and y) then return nil end
        out[#out + 1] = "x" .. x
        out[#out + 1] = "y" .. y
    end
    if type(record.items) == "table" then
        out[#out + 1] = "i"
        for name, item in pairs(record.items) do
            if type(name) ~= "string" or type(item) ~= "table" then return nil end
            local corpses, count = Number(item.corpses), Number(item.count)
            local id = item.id ~= nil and Number(item.id) or ""
            if not (corpses and count) then return nil end
            -- A ledger's items hold no name of their own; a record's do.
            out[#out + 1] = concat({ corpses, count == corpses and "" or count, id,
                (item.name == nil and "" or "=") .. name }, ":")
        end
    end
    return concat(out, "|")
end

local function OpenRecord(text)
    local record = {}
    for part in text:gmatch("[^|]+") do
        local letter = part:sub(1, 1)
        local field = BY_LETTER[letter]
        if field then
            local value = part:sub(2)
            if field[3] then value = tonumber(value) end
            if value == nil then return nil end
            record[field[2]] = value
        elseif letter == "x" or letter == "y" then
            local value = tonumber(part:sub(2))
            if not value then return nil end
            record.coords = record.coords or {}
            record.coords[letter == "x" and 1 or 2] = value
        elseif part == "i" then
            record.items = {}
        else
            local corpses, count, id, own, name = part:match("^([^:]+):([^:]*):([^:]*):(=?)(.*)$")
            corpses = tonumber(corpses)
            count = count == "" and corpses or tonumber(count)
            if not (corpses and count and record.items) then return nil end
            local item = { corpses = corpses, count = count }
            if id ~= "" then
                item.id = tonumber(id)
                if not item.id then return nil end
            end
            if own == "=" then item.name = name end
            record.items[name] = item
        end
    end
    return record
end

local function PackHashes(hashes)
    local out = { "2" }
    for short, hash in pairs(hashes) do
        if type(short) ~= "string" or type(hash) ~= "string" then return nil end
        out[#out + 1] = short .. "=" .. hash
    end
    return concat(out, "|")
end

local function OpenHashes(text)
    local hashes = {}
    for part in text:gmatch("[^|]+") do
        local short, hash = part:match("^([^=]*)=(.*)$")
        if not short then return nil end
        hashes[short] = hash
    end
    return hashes
end

--- What a line of text holds, as a table; a table is handed back as it is.
--- Nil when the line can't be read.
function DropPack.Open(value)
    if type(value) ~= "string" then return value end
    local kind, inside = value:match("^([12])|(.*);$")
    if not kind or (inside ~= "" and inside:sub(-1) ~= "|") then return nil end
    local ok, opened = pcall(kind == "1" and OpenRecord or OpenHashes, inside)
    return ok and opened or nil
end

--- `value` as a line of text, or `value` itself when the line would not
--- open to the very same table.
function DropPack.Pack(value, hashes)
    if type(value) ~= "table" then return value end
    local ok, text = pcall(hashes and PackHashes or PackRecord, value)
    -- A control character (a zero byte could cut the line in the save file)
    -- is no part of a real name: the table stays.
    if not ok or type(text) ~= "string" or text:find("[%c%z]") then return value end
    text = text .. "|;"
    return Same(value, DropPack.Open(text)) and text or value
end

--- Keys are listed before they are walked: the work is laid over frames,
--- and a sender's record may join a table in between.
local function Walk(holder, fn, hashes)
    if type(holder) ~= "table" then return end
    local keys = {}
    for key in pairs(holder) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do fn(holder, key, hashes) end
end

--- Calls `fn(table, key, hashes)` for every record and hash list kept. With
--- `skip`, the ledger with that key is left out.
local function Each(db, fn, skip)
    Walk(db.sharedDrops, fn)
    if type(db.sharedIn) ~= "table" then return end
    -- The ledgers are listed first: one may be made or dropped between frames.
    local ledgers = {}
    for key, held in pairs(db.sharedIn) do
        if type(held) == "table" and key ~= skip then ledgers[#ledgers + 1] = held end
    end
    for _, held in ipairs(ledgers) do
        for _, records in pairs(type(held.credit) == "table" and held.credit or {}) do
            Walk(records, fn)
        end
        Walk(held.hashes, fn, true)
    end
end

--- Pack all of `db`'s. Returns how many lines were made and how many tables
--- had to stay.
function DropPack.PackAll(db, tick, skip)
    local made, stayed = 0, 0
    Each(db, function(holder, key, hashes)
        if type(holder[key]) == "table" then
            holder[key] = DropPack.Pack(holder[key], hashes)
            if type(holder[key]) == "table" then stayed = stayed + 1 else made = made + 1 end
        end
        if tick then tick() end
    end, skip)
    return made, stayed
end

--- Open all of `db`'s, back to the tables an older Farmer reads. Returns how
--- many were opened and how many could not be.
function DropPack.OpenAll(db, tick)
    local opened, failed = 0, 0
    Each(db, function(holder, key)
        if type(holder[key]) == "string" then
            local value = DropPack.Open(holder[key])
            if value then holder[key] = value opened = opened + 1 else failed = failed + 1 end
        end
        if tick then tick() end
    end)
    return opened, failed
end

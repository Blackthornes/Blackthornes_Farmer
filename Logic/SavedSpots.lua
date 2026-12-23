local _, ns = ...

-- Herb and ore spots another gathering addon saved on this PC, for Gather
-- Route only (2026-12-23). Read while the game runs and never kept: they are
-- not in your gathers, your map marks, your worth an hour, your save, or
-- anything shared. On unless switched off (gatherRouteOtherSpots, saved
-- false), and nothing happens while that addon isn't running.
--
-- What it keeps, by kind and then by the game's map ID: a table of packed
-- place = node ID. Its own calls unpack a place and name a node, so a change
-- to how it packs them needs nothing here. Every read is type-checked and
-- inside a pcall: anything missing or in a new shape gives no spots.

local SavedSpots = ns.NewModule("SavedSpots")

-- Its name for each kind, and the global that kind is saved in.
SavedSpots.SOURCES = {
    herb = { type = "Herb Gathering", store = "GatherMate2HerbDB" },
    ore = { type = "Mining", store = "GatherMate2MineDB" },
}

-- Yards: two spots of one kind this close are one stop, as a gather this
-- close to a stop counts for it (GatherRoute.PICK_NEAR).
SavedSpots.JOIN = 15

-- By map: goes up when the spots that map gives change, so the loop kept for
-- it is laid out again.
SavedSpots.versions = {}
-- Your own spots that stand where a saved one does, by spot table.
SavedSpots.stoodHere = setmetatable({}, { __mode = "k" })

-- The same place is the same table each time: a running route knows its
-- stops by table.
SavedSpots.kept = {}
SavedSpots.reads = {}

local function Number(value) return ns.Harvest.ReadableNumber(value) end

local function Count(list)
    local count = 0
    for _ in pairs(list) do count = count + 1 end
    return count
end

--- The addon's own table, or nil while it isn't running or lacks what we
--- call.
function SavedSpots.Addon()
    local addon = _G.GatherMate2
    if type(addon) ~= "table" then return nil end
    local ok, ready = pcall(function()
        return type(addon.DecodeLoc) == "function" and type(addon.GetNameForNode) == "function"
    end)
    return ok and ready and addon or nil
end

function SavedSpots.Present()
    return SavedSpots.Addon() ~= nil
end

function SavedSpots.IsOn()
    return not (ns.db and ns.db.gatherRouteOtherSpots == false)
end

function SavedSpots:SetOn(on)
    if on then ns.db.gatherRouteOtherSpots = nil else ns.db.gatherRouteOtherSpots = false end
    ns.GatherRoute:Changed()
    local grind = ns.GrindingUI
    if grind and grind.view and grind.Refresh then pcall(grind.Refresh, grind) end
end

--- The packed places of `kind` on `map`, or nil. The addon's own list
--- first: it also finds places kept in an add-on store of its own.
local function Places(addon, source, map)
    local ok, places = pcall(function() return addon.gmdbs[source.type][map] end)
    if ok and type(places) == "table" then return places end
    ok, places = pcall(function() return _G[source.store][map] end)
    return ok and type(places) == "table" and places or nil
end

local english

--- The English name of a node on a client in another language, from the
--- addon's own word list: Farmer's data names ore only in English.
local function EnglishName(name)
    if ns.Util.EnglishClient() then return name end
    if not english then
        local words = {}
        local ok = pcall(function()
            local locales = _G.LibStub("AceLocale-3.0", true)
            for _, app in ipairs({ "GatherMate2Nodes", "GatherMate2NodesVanilla" }) do
                for key, word in pairs(locales:GetLocale(app, true) or {}) do
                    if type(key) == "string" and type(word) == "string" and word ~= key then words[word] = key end
                end
            end
        end)
        if not ok then return name end
        english = words
    end
    return english[name] or name
end

--- Can you gather node `name` of `kind` now? Its need comes from Farmer's
--- data. A node the data doesn't know counts only once you gathered one
--- (`known`, by name), so a route never leads to a node out of your reach.
local function InReach(name, kind, known)
    if type(name) ~= "string" or name == "" then return false end
    local source = EnglishName(name)
    if ns.DB:IsHiddenSource(name) or ns.DB:IsHiddenSource(source) then return false end
    local skill = Number(ns.GatherRoute.SkillFor(kind))
    if not skill then return false end
    local ok, needs, need = pcall(function() return ns.NodeSparkle:NodeNeeds(source) end)
    need = ok and Number(need) or nil
    if not need then return known[name] == true end
    return needs == ns.GatherRoute.KINDS[kind].skill and need <= skill, need
end

--- `sorted` without the spots that stand within JOIN yards of one of the same
--- kind before them, and a call that hands each kept spot that close to a
--- place to `found`. Spots are kept in squares JOIN yards wide, so a place is
--- held against the few around it and not the whole map.
local function Spread(map, sorted)
    local width, height = ns.Gathering.MapSize(map)
    -- Without the map's size, GatherRoute.Yards counts it as 1000 across.
    width, height = width or 1000, height or 1000
    local join, squares, list = SavedSpots.JOIN, {}, {}
    local function Near(spot, found)
        local column, row = math.floor(spot.x * width / join), math.floor(spot.y * height / join)
        for c = column - 1, column + 1 do
            for r = row - 1, row + 1 do
                for _, other in ipairs(squares[c * 100000 + r] or {}) do
                    if other.kind == spot.kind
                        and ns.GatherRoute.Yards(map, spot.x, spot.y, other.x, other.y) <= join then
                        found(other)
                    end
                end
            end
        end
        return column * 100000 + row
    end
    local taken
    local function Found() taken = true end
    for _, spot in ipairs(sorted) do
        taken = false
        local square = Near(spot, Found)
        if not taken then
            squares[square] = squares[square] or {}
            table.insert(squares[square], spot)
            list[#list + 1] = spot
        end
    end
    return list, Near
end

--- What the spots hang on besides Gather Route's own settings: whether they
--- are in use, and your skills.
function SavedSpots.Stamp()
    if not (SavedSpots.IsOn() and SavedSpots.Present()) then return "" end
    return tostring(ns.GatherRoute.SkillFor("herb")) .. "/" .. tostring(ns.GatherRoute.SkillFor("ore"))
end

--- Every spot of `kinds` on `map` you can gather, one table a place, in a
--- set order, and the call that finds those near a place (Spread).
function SavedSpots:Read(map, kinds)
    local addon = SavedSpots.Addon()
    if not addon then return {}, function() end end
    local known = {}
    for _, spot in ipairs(ns.Gathering:Spots()) do
        if type(spot) == "table" and type(spot.node) == "string" then known[spot.node] = true end
    end
    -- The list from last time holds while the places, your skills, the hide
    -- list and the nodes you know are as many as they were: unpacking a big
    -- imported map at every gather would be felt.
    local lists, parts = {}, { SavedSpots.Stamp(), tostring(ns.DB.hiddenVersion or 0), Count(known) }
    for _, kind in ipairs({ "herb", "ore" }) do
        lists[kind] = kinds[kind] and Places(addon, SavedSpots.SOURCES[kind], map) or {}
        parts[#parts + 1] = tostring(lists[kind]) .. Count(lists[kind])
    end
    local key = table.concat(parts, "|")
    local read = self.reads[map]
    if read and read.key == key then return read.list, read.near end

    local old, now, list = self.kept[map] or {}, {}, {}
    for kind, source in pairs(SavedSpots.SOURCES) do
        local places = lists[kind]
        local nodes = {}
        for place, id in pairs(places) do
            local node = nodes[id]
            if node == nil then
                local ok, name = pcall(addon.GetNameForNode, addon, source.type, id)
                name = ok and ns.Harvest.Readable(name) or nil
                local reach, need = InReach(name, kind, known)
                node = reach and { name = name, need = need } or false
                nodes[id] = node
            end
            if node then
                local ok, x, y = pcall(addon.DecodeLoc, addon, place)
                x, y = ok and Number(x) or nil, ok and Number(y) or nil
                if x and y and x > 0 and x <= 1 and y > 0 and y <= 1 then
                    local key = ("%s|%.4f|%.4f"):format(kind, x, y)
                    local spot = old[key]
                    if not (spot and spot.node == node.name) then
                        spot = { map = map, x = x, y = y, node = node.name, kind = kind, need = node.need, saved = true }
                    end
                    if not now[key] then list[#list + 1] = { key = key, spot = spot } end
                    now[key] = spot
                end
            end
        end
    end
    self.kept[map] = now
    -- The node that asks the most first, so it is the one kept where two
    -- were saved at one place.
    table.sort(list, function(a, b)
        local needA, needB = a.spot.need or 0, b.spot.need or 0
        if needA ~= needB then return needA > needB end
        return a.key < b.key
    end)
    for index, entry in ipairs(list) do list[index] = entry.spot end
    local near
    list, near = Spread(map, list)
    self.reads[map] = { key = key, list = list, near = near }
    return list, near
end

local last = {}

--- The saved spots to add on `map` beside `own` (your spots there): none
--- within JOIN yards of a spot of the same kind already in.
function SavedSpots:For(map, kinds, own)
    if not (map and SavedSpots.IsOn() and SavedSpots.Present()) then return {} end
    local spots, near = self:Read(map, kinds)
    local taken = {}
    for _, spot in ipairs(own or {}) do
        near(spot, function(other)
            taken[other] = true
            self.stoodHere[spot] = true
        end)
    end
    local list = {}
    for _, spot in ipairs(spots) do
        if not taken[spot] then list[#list + 1] = spot end
    end

    local before = last[map] or {}
    local same = #before == #list
    for index, spot in ipairs(list) do same = same and before[index] == spot end
    if not same then self.versions[map] = (self.versions[map] or 0) + 1 end
    last[map] = list
    return list
end

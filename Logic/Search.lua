-- Blackthornes Farmer -- Logic/Search.lua
-- Ranked search over the database, and the display lines the window and the
-- chat output both print.
--
-- The ranking is the whole feature. One box has to answer two questions --
-- "where do I get this" and "what is worth farming here" -- without the second
-- ever burying the first, so an item whose *name* matches always outranks one
-- that merely happens to drop in a zone you named.

local _, ns = ...
local L = ns.L

local Search = ns.NewModule("Search")

local Util = ns.Util

local SCORE = {
    exact    = 100,
    prefix   = 60,
    infix    = 30,
    category = 20,
    zone     = 15,
    source   = 10,
}

--- How well `needle` matches `haystack`. Higher is better; 0 is no match.
local function MatchScore(haystack, needle)
    if not haystack or haystack == "" then return 0 end
    if haystack == needle then return SCORE.exact end

    local start = haystack:find(needle, 1, true)
    if start == 1 then return SCORE.prefix end
    if start then return SCORE.infix end

    return 0
end

--- "crates" as "crate", "boxes" as "box": the query with a plural ending
--- taken off, or nil when it has none. Short words are left alone.
function Search.Singular(query)
    if type(query) ~= "string" or #query < 4 then return nil end
    local single = query:match("^(.-[^aeiou])es$") and query:match("^(.-)es$")
    if single and (single:match("[sx]$") or single:match("[cs]h$") or single:match("z$")) then
        return single
    end
    single = query:match("^(.-[^s])s$")
    return single
end

--- A name's score for the query, or for its singular when that is better.
local function NameScore(name, query, single)
    if type(name) ~= "string" then return 0 end
    local lower = name:lower()
    local score = MatchScore(lower, query)
    if single then
        local other = MatchScore(lower, single)
        if other > score then score = other end
    end
    return score
end

--- True when every spot of `item` is a lead for the search only
--- (Data/Data_ClassicDrops.lua, Data/Data_KnownDrops.lua): nobody has
--- looted it yet.
function Search.LeadsOnly(item)
    for _, source in ipairs(item.sources or {}) do
        if not source.searchOnly then return false end
    end
    return true
end

--- One row for every spot the data names, and the items with a row that is
--- no mob's: { at, rows = { source, ... }, mixed = { [item] = true },
--- keys = { an item's place in DB.items, ... in order of the items' names } }.
--
-- 66,000 rows name fewer than 10,000 spots (DB.SpotOf), so a search asks each
-- spot once, before it looks at any item, and most words match none. The
-- items are walked by name, so what a search finds needs no sorting. Laid
-- out again only when an item or a row was added or taken out.
function Search:SpotList()
    local DB = ns.DB
    local kept = self.spotList
    if kept and kept.at == DB.changes then return kept end
    local SpotOf = DB.SpotOf
    local seen, rows, mixed, keys = {}, {}, {}, {}
    for item in DB:Iterate() do
        keys[#keys + 1] = item.name
        for _, source in ipairs(item.sources) do
            local spot = SpotOf(source)
            if not seen[spot] then
                seen[spot] = true
                rows[#rows + 1] = source
            end
            if source.kind then mixed[item] = true end
        end
    end
    table.sort(keys)
    for index, name in ipairs(keys) do keys[index] = name:lower() end
    kept = { at = DB.changes, rows = rows, mixed = mixed, keys = keys }
    self.spotList = kept
    return kept
end

-- A result found through some of its spots, or with some hidden, picks its
-- `sources` out when they are first read: "s" matches spots of thousands of
-- items, and the window lists forty. `takes` is the test a spot passes, and
-- `matched` says the item was found by a spot, not by its name. Both sit on
-- the metatable, one for all of a search's results of a kind.
local function PicksSources(takes, matched)
    return {
        takes = takes,
        __index = function(result, key)
            if key ~= "sources" then return nil end
            local all, kept = result.item.sources, {}
            for _, source in ipairs(all) do
                if takes(source) then kept[#kept + 1] = source end
            end
            -- With none left out there is nothing to say: the item's own.
            local sources = (matched or #kept < #all) and kept or false
            rawset(result, "sources", sources)
            return sources
        end,
    }
end

--- The test a result's spots pass, nil when all of the item's do.
local function TakesOf(result)
    local meta = getmetatable(result)
    return meta and meta.takes or nil
end

-- A search that matched more than this many items and spots keeps no list of
-- them for the next letter: there is little to save, and much to hold.
Search.NARROW_MOST = 6000

--- Ranked search. Returns an array of { item, score, why, sources }.
--
-- `sources` is set when the item was found through some of its sources (a
-- zone, a landmark or a mob) and holds just those. A search for "defias"
-- wants the Defias, not every mob in the game that drops linen.
function Search:Run(query)
    local results = {}

    query = Util.Trim(query):lower()
    if query == "" then return results end

    -- A keystroke asks twice, once for the chips and once for the rows, so
    -- the last answer is kept while the data it came from stands. Callers
    -- never change what comes back.
    -- On a client in another language the names it gives the items are
    -- searched too ("leinen" finds Linen Cloth), read as they come in.
    ns.DB:LearnClientNames()

    -- "greens" or "world drops" leads with the mobs best for green gear
    -- (Logic/WorldDrops.lua), which move with every corpse.
    local WorldDrops = ns.WorldDrops
    local world = WorldDrops and WorldDrops:IsEnabled() and WorldDrops.IsQuery(query)
    local harvest = world and (ns.Harvest and ns.Harvest.changes or 0) or nil

    local found = self:FoundVersion()

    local last = self.lastRun
    if last and last.query == query and last.changes == ns.DB.changes
        and last.found == found
        and last.names == ns.DB.namesVersion and last.hidden == ns.DB.hiddenVersion
        and last.harvest == harvest then
        self.hidHit = last.hidHit
        return last.results
    end

    -- An item on the hide list is no result; a mob or node on it is not
    -- among an item's spots, and an item left with none is no result.
    -- "Hide skinning" leaves skinning out of a mob's worth and the other
    -- lists, never out of the search: leather is still something you can
    -- look up (the owner, 2026-10-15). `hidHit` says something matched and
    -- was hidden, for what an empty search says.
    self.hidHit = false
    local DB = ns.DB
    local hidesSources, hidesItems = DB:HidesAny("source"), DB:HidesAny("item")

    -- "crates" finds Crate too. Only names are matched the shorter way: a
    -- zone or a mob would turn "crates" into Un'Goro Crater.
    local single = Search.Singular(query)

    -- Each name in a spot is matched once a search and the answer kept.
    local function Once(matches)
        local kept = {}
        return function(name)
            local hit = kept[name]
            if hit == nil then
                hit = matches(name)
                kept[name] = hit
            end
            return hit
        end
    end
    local Matches = Once(function(name) return MatchScore(name:lower(), query) > 0 end)
    -- The zone as the client names it too ("Wald von Elwynn").
    local ZoneMatches = Once(function(zone)
        if Matches(zone) then return true end
        local shown = ns.Spots and ns.Spots.Show(zone)
        return shown and shown ~= zone and Matches(shown) or false
    end)
    local SpotOf, spotHow = DB.SpotOf, {}
    local function HowSpot(source)
        if ZoneMatches(source.zone) then return "zone" end
        -- A landmark is how people actually name a farming spot to
        -- each other: "Durnholde", "Raven Hill". Worth matching.
        if source.location and Matches(source.location) then return "location" end
        if source.name and Matches(source.name) then return "source" end
        return nil
    end

    -- The spots that match, before any item is looked at. None is common
    -- ("linen"), and then only the items' own names are left to ask.
    local foundItems = self:FoundItems()
    local hits = {}
    local function Ask(sources)
        for _, source in ipairs(sources) do
            local how = HowSpot(source)
            if how then
                spotHow[SpotOf(source)] = how
                hits[#hits + 1] = source
            end
        end
    end
    -- One letter more than the last search ("sil" after "si") can only find
    -- fewer: what the last one matched is all there is to look through.
    local keys = self:SpotList().keys
    local from = last and last.from
    if from and last.changes == DB.changes and last.found == found
        and last.names == DB.namesVersion and last.hidden == DB.hiddenVersion
        and query:find(last.query, 1, true)
        and (not single or single:find(last.query, 1, true)) then
        keys, foundItems = from.keys, from.items
        Ask(from.hits)
    else
        Ask(self:SpotList().rows)
        for _, item in ipairs(foundItems) do Ask(item.sources) end
        for _, entry in pairs(self.found.extra) do Ask(entry.sources) end
    end
    local anySpot = #hits > 0

    local Shows = Once(function(name) return not DB:IsHiddenSource(name) end)
    local function Shown(source) return source.name == nil or Shows(source.name) end
    local ByName = PicksSources(Shown)
    local BySpot = PicksSources(function(source)
        return spotHow[SpotOf(source)] ~= nil and (not hidesSources or Shown(source))
    end, true)

    local InCategory = Once(function(category) return MatchScore(category:lower(), query) > 0 end)
    local named = next(DB.clientNameOf) ~= nil

    -- What is found, by how well it matched, each lot by name.
    local lots, ranks = {}, {}

    -- `lower` is the item's name in lower case. False when it is no match;
    -- true for a match, one left out too.
    local function Consider(item, lower)
        local score, why = 0, "name"
        if lower:find(query, 1, true) or single and lower:find(single, 1, true) then
            score = NameScore(item.name, query, single)
        end

        local aliases = item.aliases
        for index = 1, #aliases do
            local aliasScore = NameScore(aliases[index], query, single)
            if aliasScore > score then
                score, why = aliasScore, "name"
            end
        end

        local clientName = named and DB:ClientName(item)
        if clientName then
            local clientScore = NameScore(clientName, query, single)
            if clientScore > score then score, why = clientScore, "name" end
        end

        if score == 0 and InCategory(item.category) then
            score, why = SCORE.category, "category"
        end

        local meta
        local sources = item.sources
        if score == 0 then
            if not anySpot then return false end
            for index = 1, #sources do
                local source = sources[index]
                -- DB.SpotOf, without a call for each of the rows.
                local how = spotHow[getmetatable(source) or source]
                if how then
                    -- The first source that matches ranks the item; the
                    -- rest are only listed under it.
                    if score == 0 then
                        score, why = how == "source" and SCORE.source or SCORE.zone, how
                    end
                    if not hidesSources or Shown(source) then
                        meta = BySpot
                        break
                    end
                end
            end
            if score == 0 then return false end
        elseif hidesSources then
            for index = 1, #sources do
                if Shown(sources[index]) then
                    meta = ByName
                    break
                end
            end
        end

        -- Every spot it was found by is hidden, or the item is.
        if hidesSources and not meta or hidesItems and DB:IsHiddenItem(item) then
            self.hidHit = true
            return true
        end
        local leadsOnly = Search.LeadsOnly(item)
        local result = { item = item, score = score, why = why, leadsOnly = leadsOnly }
        if meta then setmetatable(result, meta) end

        -- Items someone has looted come before those known only as leads.
        local rank = score * 2 + (leadsOnly and 0 or 1)
        local lot = lots[rank]
        if not lot then
            lot = {}
            lots[rank] = lot
            ranks[#ranks + 1] = rank
        end
        lot[#lot + 1] = result
        return true
    end

    -- An item the data knows also lists the spots you found it that the
    -- data does not have yet (Search:FoundItems' `extra`).
    local extra = self.found.extra
    local matched = { keys = {}, items = {}, hits = hits }
    for _, key in ipairs(keys) do
        local item = DB.items[key]
        if Consider(extra[item.name] and self:WithYourSpots(item) or item, key) then
            matched.keys[#matched.keys + 1] = key
        end
    end
    local own = {}
    for rank, lot in pairs(lots) do own[rank] = #lot end

    -- What you looted, gathered or fished that the data has never heard of
    -- (Search:FoundItems): found the same way, and by name too.
    for _, item in ipairs(foundItems) do
        if Consider(item, item.name:lower()) then matched.items[#matched.items + 1] = item end
    end
    if #matched.keys + #hits > Search.NARROW_MOST then matched = nil end

    table.sort(ranks, function(a, b) return a > b end)
    for _, rank in ipairs(ranks) do
        local lot = lots[rank]
        local data, last = own[rank] or 0, #lot
        local at, found = 1, data + 1
        while at <= data or found <= last do
            if found > last or at <= data and lot[at].item.name < lot[found].item.name then
                results[#results + 1] = lot[at]
                at = at + 1
            else
                results[#results + 1] = lot[found]
                found = found + 1
            end
        end
    end

    local worldItem = world and WorldDrops:SearchItem()
    if worldItem then table.insert(results, 1, { item = worldItem, score = math.huge, why = "name" }) end

    self.lastRun = { query = query, changes = ns.DB.changes, names = ns.DB.namesVersion,
        hidden = ns.DB.hiddenVersion, harvest = harvest, found = found, hidHit = self.hidHit,
        results = results, from = matched }
    return results
end

--------------------------------------------------------------------------------
-- Names as you type
--
-- The owner said build it (2026-11-26, Docs/mockups/farmer-improve-8 in the
-- project files). A German player typed "Wollstoff" and thought Farmer only
-- knew English, and another thought it could only search items. So under
-- the search box the best few names that match what you typed show as you
-- type: items (by the name your own game shows, the English one too), mobs
-- and zones, each tagged with what it is. Picking one searches for it.
--
-- The names come from the data and your own finds, read once a data
-- version (Search:SuggestIndex) and kept for the session; nothing is saved.
-- A keystroke only walks the list of names, and the same word asks once.
-- "Names As You Type:" on the Panels page turns it off (`searchNames`,
-- false when off; never rename it).
--------------------------------------------------------------------------------

Search.SUGGEST_MAX = 8
Search.SUGGEST_LEAST = 2
local SUGGEST_ORDER = { item = 1, mob = 2, zone = 3 }

--- Is the list under the search box on? On unless unticked.
function Search.SuggestOn()
    return not (ns.db and ns.db.searchNames == false)
end

function Search.SetSuggestOn(on)
    if not ns.db then return end
    if on then ns.db.searchNames = nil else ns.db.searchNames = false end
end

--- What the list can offer besides the data's items, which are read where
--- they are: { version, mobs = { names, lowered names, zones, one after the
--- other }, zones = { { shown, zone, keys }, ... }, aliases = { [the item's
--- place in DB.items] = { lowered } }, twice = { [item] = true }, items =
--- { your own finds } }.
--
-- The data's part stands until the data, the hide list or the client's names
-- move; your own finds are added again when a kill or a gather moves them.
function Search:SuggestIndex()
    local DB = ns.DB
    DB:LearnClientNames()
    local version = ("%s:%d"):format(self:FoundVersion(), DB.hiddenVersion or 0)
    local built = self.suggestIndex
    if built and built.version == version then return built end

    local Show = ns.Spots and ns.Spots.Show
    local hidesItems = DB:HidesAny("item")

    -- `into` gains the mobs and zones of `item` it does not have.
    local function AddSpots(into, item)
        for _, source in ipairs(item.sources or {}) do
            local spot = DB.SpotOf(source)
            if not into.spots[spot] then
                into.spots[spot] = true
                local name, zone = source.name, source.zone
                if type(name) == "string" and DB.KindOf(source) == "mob"
                    and not into.named[name] and not DB:IsHiddenSource(name) then
                    into.named[name] = true
                    local mobs = into.mobs
                    mobs[#mobs + 1] = name
                    mobs[#mobs + 1] = name:lower()
                    mobs[#mobs + 1] = zone or false
                end
                if type(zone) == "string" and zone ~= "" and not into.zoned[zone] then
                    into.zoned[zone] = true
                    local shown = Show and Show(zone) or zone
                    local keys = { shown:lower() }
                    if shown ~= zone then keys[2] = zone:lower() end
                    into.zones[#into.zones + 1] = { shown, zone, keys }
                end
            end
        end
    end

    local at = ("%d:%d:%d"):format(DB.changes or 0, DB.hiddenVersion or 0, DB.namesVersion or 0)
    local data = self.suggestData
    if not (data and data.at == at) then
        data = { at = at, mobs = {}, zones = {}, aliases = {}, twice = {} }
        local into = { spots = {}, named = {}, zoned = {}, mobs = data.mobs, zones = data.zones }
        local shownAs = next(DB.clientNameOf) ~= nil and {} or nil
        for _, key in ipairs(DB.order) do
            local item = DB.items[key]
            if not (hidesItems and DB:IsHiddenItem(item)) then
                -- Two items the client gives one name: the first is offered.
                if shownAs then
                    local lower = (DB:ClientName(item) or item.name):lower()
                    if shownAs[lower] then data.twice[item] = true end
                    shownAs[lower] = true
                end
                for _, alias in ipairs(item.aliases or {}) do
                    if type(alias) == "string" then
                        data.aliases[key] = data.aliases[key] or {}
                        table.insert(data.aliases[key], alias:lower())
                    end
                end
                AddSpots(into, item)
            end
        end
        self.suggestData = data
    end

    -- Your own finds: the items, and the mobs and zones only they name.
    local own = { spots = {}, named = {}, zoned = {}, mobs = {}, zones = {} }
    local items, taken = {}, {}
    for index = 1, #data.mobs, 3 do own.named[data.mobs[index]] = true end
    for _, zone in ipairs(data.zones) do own.zoned[zone[2]] = true end
    for _, item in ipairs(self:FoundItems()) do
        if not DB:IsHiddenItem(item) then
            local lower = (DB:ClientName(item) or item.name):lower()
            if not (taken[lower] or DB.items[lower] or DB.clientNames[lower]) then
                taken[lower] = true
                items[#items + 1] = item
            end
            AddSpots(own, item)
        end
    end

    built = { version = version, data = data, items = items, mobs = own.mobs, zones = own.zones }
    self.suggestIndex = built
    return built
end

--- How well `query` starts a name in lower case: 3 the whole name, 2 a word
--- in it, 1 anywhere inside it; 0 no match. `keys` are more names it answers
--- to, or nil.
local function SuggestScore(name, keys, query)
    local best = 0
    for index = 0, keys and #keys or 0 do
        local key = index == 0 and name or keys[index]
        local at = key:find(query, 1, true)
        if at == 1 then return 3 end
        if at then
            local before = key:sub(at - 1, at - 1)
            local score = (before == " " or before == "-" or before == "'") and 2 or 1
            if score > best then best = score end
        end
    end
    return best
end

--- The best few names for what was typed, best first: { kind, name, id or
--- zone, score }. An empty list for fewer than SUGGEST_LEAST letters, or when
--- the one match is the word itself.
function Search:Suggest(query, max)
    query = Util.Trim(query or ""):lower()
    max = max or self.SUGGEST_MAX
    if #query < self.SUGGEST_LEAST then return {} end

    local index = self:SuggestIndex()
    local last = self.suggestLast
    if last and last.query == query and last.max == max and last.index == index then
        return last.found
    end

    -- Only the best `max` are kept as the names go by, each put in its place:
    -- "li" is in thousands.
    local found = {}
    local function Offer(score, kind, name, id, zone)
        local place = #found + 1
        while place > 1 do
            local other = found[place - 1]
            local before
            if score ~= other.score then
                before = score > other.score
            elseif #name ~= #other.name then
                before = #name < #other.name
            elseif kind ~= other.kind then
                before = SUGGEST_ORDER[kind] < SUGGEST_ORDER[other.kind]
            else
                before = name < other.name
            end
            if not before then break end
            place = place - 1
        end
        if place > max then return end
        table.insert(found, place, { kind = kind, name = name, id = id, zone = zone, score = score })
        found[max + 1] = nil
    end

    local DB = ns.DB
    local data = index.data
    local hidesItems = DB:HidesAny("item")
    local named = next(DB.clientNameOf) ~= nil
    local aliases = data.aliases

    for _, key in ipairs(DB.order) do
        local item = named and DB.items[key]
        local client = item and DB:ClientName(item)
        local score = 0
        if client or aliases[key] or key:find(query, 1, true) then
            score = SuggestScore(key, aliases[key], query)
            if client then score = math.max(score, SuggestScore(client:lower(), nil, query)) end
        end
        if score > 0 then
            item = item or DB.items[key]
            if not (data.twice[item] or hidesItems and DB:IsHiddenItem(item)) then
                Offer(score, "item", client or item.name, item.id)
            end
        end
    end
    for _, item in ipairs(index.items) do
        local client = DB:ClientName(item)
        local score = SuggestScore(item.name:lower(), client and { client:lower() }, query)
        if score > 0 then Offer(score, "item", client or item.name, item.id) end
    end
    for _, part in ipairs({ data, index }) do
        local mobs = part.mobs
        for at = 1, #mobs, 3 do
            local score = SuggestScore(mobs[at + 1], nil, query)
            if score > 0 then Offer(score, "mob", mobs[at], nil, mobs[at + 2] or nil) end
        end
        for _, zone in ipairs(part.zones) do
            local score = SuggestScore(zone[3][1], zone[3], query)
            if score > 0 then Offer(score, "zone", zone[1], nil, zone[2]) end
        end
    end

    if #found == 1 and found[1].name:lower() == query then found = {} end

    self.suggestLast = { query = query, max = max, index = index, found = found }
    return found
end

--- The words on the right of a line: "Item", "Mob, Westfall", "Zone".
function Search.SuggestTag(entry)
    if entry.kind == "mob" then
        if entry.zone then
            local Show = ns.Spots and ns.Spots.Show
            return L.Format("Mob, %s", Show and Show(entry.zone) or entry.zone)
        end
        return L["Mob"]
    elseif entry.kind == "zone" then
        return L["Zone"]
    end
    return L["Item"]
end

--------------------------------------------------------------------------------
-- Your own finds
--
-- The search reads the database: what ships with the addon, folded in from
-- the owner's own play at each release, and the guild's rows. Anything a
-- player loots, gathers or fishes that the data has never heard of (a crate
-- Forever added, a drop off a new mob) was in their records but no search
-- found it. So every item in the player's own harvest, gathering and
-- fishing records that the database does not know becomes a result of its
-- own, with the spots it came from. An item the data does know keeps its
-- rows and gains the spots you found it that the data does not list (a
-- player looted clams off a mob the data never named for them). Built only
-- when a search runs and the records moved, at most every FOUND_GAP
-- seconds; nothing is saved and
-- nothing is added to the database, so Rankings, the tooltips and the Grind
-- tab never see it. Guild data never reaches it.
--------------------------------------------------------------------------------

Search.FOUND_GAP = 5
-- A rate shows once this many corpses, gathers or casts are behind it, as
-- the harvest's own export has it.
Search.FOUND_SAMPLE = 20

--- What the found items are built from: moves when a corpse, a gather or
--- a cast is recorded, or the data or the client's names change.
function Search:FoundVersion()
    local key = ("%d:%d:%d:%d:%d:%d"):format(
        ns.Containers and ns.Containers.changes or 0,
        ns.Harvest and ns.Harvest.changes or 0,
        ns.Gathering and ns.Gathering.clock or 0,
        ns.Fishing and ns.Fishing.clock or 0,
        ns.DB.changes or 0, ns.DB.namesVersion or 0)
    local now = GetTime and GetTime() or 0
    local built = self.found
    if built and built.key ~= key and now - built.at < self.FOUND_GAP then
        return built.key
    end
    return key
end

-- Gathering's kinds as the database names them.
local GATHER_KIND = { herb = "herb", ore = "node" }

local function Rate(part, whole)
    part, whole = tonumber(part), tonumber(whole)
    if not (part and whole and whole >= Search.FOUND_SAMPLE and part > 0) then return nil end
    return math.min(100, part / whole * 100)
end

-- Under FOUND_SAMPLE there is no rate yet, so the drop column says how
-- many it came from instead ("7 in 12"), as the World drops rows do.
local function Count(part, whole)
    part, whole = tonumber(part), tonumber(whole)
    if not (part and whole and part > 0 and whole > 0) or whole >= Search.FOUND_SAMPLE then return nil end
    return L.Format("%1$d in %2$d", part, whole)
end

local function Coords(coords)
    if type(coords) ~= "table" then return nil end
    local x, y = tonumber(coords[1]), tonumber(coords[2])
    if not (x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100) then return nil end
    return { x, y }
end

local function Text(value)
    return type(value) == "string" and value ~= "" and value or nil
end

--- Every item in your own records the database does not know, as search
--- items: { name, id, category, aliases, sources, found = true }.
function Search:FoundItems()
    local key = self:FoundVersion()
    local built = self.found
    if built and built.key == key then return built.items end

    local items, byName = {}, {}
    -- [the data's name] = { known item, spots the data already has, extra spots }
    local extra, knownOf = {}, {}
    local DB = ns.DB
    local Harvest = ns.Harvest

    local function SpotKey(kind, name, zone)
        return ("%s|%s|%s"):format(kind or "", (name or ""):lower(), (zone or ""):lower())
    end
    -- A spot of the data's, put together once for all the items it drops.
    local keyOf = {}
    local function KeyOf(source)
        local spot = DB.SpotOf(source)
        local key = keyOf[spot]
        if not key then
            key = SpotKey(DB.KindOf(source), source.name, source.zone)
            keyOf[spot] = key
        end
        return key
    end

    -- One spot of yours: `place` is the record, node or school it is from,
    -- and `part` in `whole` how often it gave the item. Only a mob's and a
    -- clam's have `levels`.
    local function Source(kind, name, zone, place, part, whole, levels)
        return { kind = kind, name = name, zone = zone, location = Text(place.location),
            coords = Coords(place.coords), minLevel = levels and tonumber(place.minLevel) or nil,
            maxLevel = levels and tonumber(place.maxLevel) or nil,
            chance = Rate(part, whole), dropText = Count(part, whole), provenance = "forever" }
    end

    local function AddKnown(known, kind, name, zone, ...)
        local entry = extra[known.name]
        if not entry then
            entry = { item = known, has = {}, sources = {}, mine = {} }
            for _, have in ipairs(type(known.sources) == "table" and known.sources or {}) do
                -- A Classic row is no reason to leave your own spot out:
                -- yours shows and the Classic one goes (WithYourSpots).
                if type(have) == "table" and have.provenance ~= "classic" then
                    entry.has[KeyOf(have)] = true
                end
            end
            extra[known.name] = entry
        end
        local key = SpotKey(kind, name, zone)
        if entry.has[key] then return end
        entry.has[key] = true
        entry.mine[key] = true
        entry.sources[#entry.sources + 1] = Source(kind, name, zone, ...)
    end

    -- `name` (item `id`) came from a spot of yours; the rest is Source's.
    local function Add(name, id, kind, spot, zone, ...)
        if type(name) ~= "string" or name == "" or not zone then return end
        local item = byName[name]
        if item == nil then
            local known = DB:GetItem(name)
            if known then
                byName[name] = false
                knownOf[name] = known
                return AddKnown(known, kind, spot, zone, ...)
            end
            if Harvest and Harvest.NameLooksLikeMoney and Harvest:NameLooksLikeMoney(name) then
                byName[name] = false
                return
            end
            item = { name = name, id = tonumber(id), category = L["Your finds"],
                aliases = {}, sources = {}, found = true }
            byName[name] = item
            items[#items + 1] = item
        elseif item == false then
            local known = knownOf[name]
            if known then AddKnown(known, kind, spot, zone, ...) end
            return
        end
        item.id = item.id or tonumber(id)
        item.sources[#item.sources + 1] = Source(kind, spot, zone, ...)
    end

    for _, record in pairs(Harvest and Harvest.records or {}) do
        if type(record) == "table" and type(record.items) == "table" then
            local mob = Text(Harvest.ShowName and Harvest.ShowName(record.mob) or record.mob)
            local zone = Text(record.zone)
            -- An item's random suffixes count as the item (Harvest:GroupedItems).
            local grouped = Harvest.GroupedItems and Harvest:GroupedItems(record) or record.items
            for name, entry in pairs(grouped) do
                if type(entry) == "table" then
                    Add(name, entry.id, "mob", mob, zone, record, entry.corpses, record.corpses, true)
                end
            end
        end
    end

    local gathering = ns.db and type(ns.db.gathering) == "table" and ns.db.gathering.nodes
    for _, node in pairs(type(gathering) == "table" and gathering or {}) do
        if type(node) == "table" and type(node.items) == "table" then
            for name, entry in pairs(node.items) do
                if type(entry) == "table" then
                    Add(name, entry.id, GATHER_KIND[node.kind] or "container", Text(node.node),
                        Text(node.zone), node, entry.gathers, node.gathers)
                end
            end
        end
    end

    local fishing = ns.db and type(ns.db.fishing) == "table" and ns.db.fishing.spots
    for _, spot in pairs(type(fishing) == "table" and fishing or {}) do
        if type(spot) == "table" and type(spot.items) == "table" then
            local school = ns.Fishing and ns.Fishing.SpotName and ns.Fishing.SpotName(spot) or spot.school
            for name, entry in pairs(spot.items) do
                if type(entry) == "table" then
                    Add(name, entry.id, "fishing", Text(school), Text(spot.zone), spot,
                        entry.casts, spot.casts)
                end
            end
        end
    end

    -- What came out of the clams and sacks you opened from your bags: where
    -- you got the clam, from your own kills, and how often one held it.
    local Containers = ns.Containers
    local opened = Containers and ns.db and type(ns.db.containers) == "table"
        and ns.db.containers.opened
    for container, entry in pairs(type(opened) == "table" and opened or {}) do
        entry = Containers:Entry(container)
        if entry and type(entry.items) == "table" then
            local seen = {}
            for _, record in pairs(Harvest and Harvest.records or {}) do
                local dropped = type(record) == "table" and type(record.items) == "table"
                    and record.items[container]
                local zone = type(dropped) == "table" and Text(record.zone)
                if zone and not seen[zone:lower()] then
                    seen[zone:lower()] = true
                    for name, got in pairs(entry.items) do
                        if type(got) == "table" then
                            Add(name, got.id, "container", container, zone, record,
                                got.opens, entry.opens, true)
                        end
                    end
                end
            end
        end
    end

    -- Only an item with spots of yours to add is asked about again.
    for name, entry in pairs(extra) do
        entry.has = nil
        if #entry.sources == 0 then extra[name] = nil end
    end

    table.sort(items, function(a, b) return a.name < b.name end)
    self.found = { key = key, at = GetTime and GetTime() or 0, items = items,
        extra = extra, merged = {} }
    return items
end

--- `item` as the search shows it: the data's item, or, when you found it
--- somewhere the data does not list, a copy with those spots added after
--- the data's own. The database item itself is never changed. Reads what
--- the last Search:FoundItems built.
function Search:WithYourSpots(item)
    local built = self.found
    local entry = built and built.extra and built.extra[item.name]
    if not (entry and entry.item == item and #entry.sources > 0) then return item end
    local copy = built.merged[item.name]
    if copy then return copy end
    copy = {}
    for k, v in pairs(item) do copy[k] = v end
    -- Read by name: a plain item keeps no field for them (DB:RegisterItem).
    copy.category, copy.aliases = item.category, item.aliases
    local sources = {}
    for _, source in ipairs(item.sources or {}) do
        local key = ("%s|%s|%s"):format(ns.DB.KindOf(source), (source.name or ""):lower(), (source.zone or ""):lower())
        if not (source.provenance == "classic" and entry.mine[key]) then sources[#sources + 1] = source end
    end
    for _, source in ipairs(entry.sources) do sources[#sources + 1] = source end
    copy.sources = sources
    built.merged[item.name] = copy
    return copy
end

--- An item's sources (or only `sources`, some of them), lowest level first;
--- a source with no level known goes last.
function Search:SortedSources(item, sources)
    local sorted = {}
    for index, source in ipairs(sources or item.sources) do
        sorted[index] = source
    end
    -- The best mobs for green gear are already best first.
    if item.keepOrder then return sorted end

    table.sort(sorted, function(a, b)
        local aLow, bLow = a.minLevel or math.huge, b.minLevel or math.huge
        if aLow ~= bLow then return aLow < bLow end

        local aHigh, bHigh = a.maxLevel or aLow, b.maxLevel or bLow
        if aHigh ~= bHigh then return aHigh < bHigh end

        return (a.zone or "") < (b.zone or "")
    end)

    return sorted
end

--- An item's sources as the search lists them: the ones worth going to
--- first. The nearest level to yours, then your own zone before other
--- zones, then the best drop rate. No level known goes last. While your
--- level can't be read, lowest level first.
function Search:NearSources(item, sources)
    sources = sources or item.sources
    local level, zone = self:Here()
    -- The best mobs for green gear are already best first.
    if item.keepOrder or not level then return self:SortedSources(item, sources) end

    local keyed, homes = {}, {}
    for index, source in ipairs(sources) do
        local name = source.zone or ""
        if homes[name] == nil then homes[name] = zone ~= nil and Search.InZone(source, zone) end
        local low = tonumber(source.minLevel)
        keyed[index] = { source = source, position = index, low = low,
            gap = low and Search.LevelGap(source, level) or math.huge,
            home = homes[name], chance = tonumber(source.chance) or -1 }
    end
    table.sort(keyed, function(a, b)
        if (a.low == nil) ~= (b.low == nil) then return b.low == nil end
        if a.gap ~= b.gap then return a.gap < b.gap end
        if a.home ~= b.home then return a.home end
        if a.chance ~= b.chance then return a.chance > b.chance end
        if a.low ~= b.low then return a.low < b.low end
        return a.position < b.position
    end)

    local sorted = {}
    for index, entry in ipairs(keyed) do sorted[index] = entry.source end
    return sorted
end

--------------------------------------------------------------------------------
-- Sorting and grouping a search's spots
--
-- A player asked (2026-10-05) to sort by drop rate and by what a kill is
-- worth, to section by zone, and for the spots closest to them. The window's
-- column headings sort each item's spots (UI/Main.lua); with no heading
-- chosen they stay as NearSources has them.
--
-- "Closest" knows no map distances, so it means: your own zone first, then
-- zones by how near their levels are to yours. A spot with nothing to sort
-- by (no drop rate, no worth) is never guessed at: it goes last, whichever
-- way round the sort runs.
--------------------------------------------------------------------------------

--- The player's level and zone, each nil when the client will not say.
function Search:Here()
    local level
    if UnitLevel then
        local ok, value = pcall(UnitLevel, "player")
        level = ok and ns.Harvest.ReadableNumber(value) or nil
        if level and level <= 0 then level = nil end
    end

    local zone = ns.Harvest and (ns.Harvest:Where()) or nil
    return level, zone
end

--- Is the spot in `zone`, as the client names it? The data's names are in
--- English (Spots.English knows the client's name once the map has told it).
function Search.InZone(source, zone)
    local Spots = ns.Spots
    return source.zone == zone
        or (Spots and Spots.English(source.zone) == Spots.English(zone)) or false
end

--- How many levels the spot's band is from `level`, 0 inside it. The spot
--- has a level.
function Search.LevelGap(source, level)
    local low = tonumber(source.minLevel)
    local high = tonumber(source.maxLevel) or low
    if level < low then return low - level end
    if level > high then return level - high end
    return 0
end

--- How far a spot is from you, for "closest": 0 up in your own zone, 1000 up
--- anywhere else, and within either, how many levels its band is from yours
--- (0 inside it). Nil when nothing is known: no zone or level of yours, and
--- no level on the spot.
function Search.Distance(source, level, zone)
    local away = zone and Search.InZone(source, zone) and 0 or 1000

    local gap = 50
    if level and tonumber(source.minLevel) then
        gap = Search.LevelGap(source, level)
    elseif not zone then
        return nil
    end

    return away + gap
end

--- What a kill of the spot's mob is worth, and how sure: 2 your own tally,
--- 1 an estimate from the database's rates, nil no worth (not a mob, or
--- nothing priced). `cache` keeps each mob's answer for one draw.
function Search:Worth(source, cache)
    if not (source.name and (source.kind or "mob") == "mob" and ns.Value) then return nil end

    cache = cache or {}
    local known = cache[source.name]
    if known == nil then
        local worth, details = ns.Value:ForMob(source.name)
        known = worth and { worth = worth, sure = details and details.basis == "tally" and 2 or 1 } or false
        cache[source.name] = known
    end

    if not known then return nil end
    return known.worth, known.sure
end

-- The headings a search can be sorted by, and which way each starts:
-- names A to Z, levels and distance lowest first, rates and worth highest.
Search.SORT_KEYS = { name = true, where = true, level = true, drop = true, value = true }
Search.SORT_STARTS_LOW = { name = true, where = true, level = true }

--- `sources` (already as NearSources has them) in the order `sort` asks for:
--- { key = one of SORT_KEYS, ascending = true or false }, or nil to leave
--- them as they are. Ties, and spots with nothing to sort by, keep the order
--- they came in, the second lot after the rest.
function Search:SortSources(sources, sort, cache)
    local key = sort and sort.key
    if not (key and Search.SORT_KEYS[key]) then return sources end

    local level, zone = self:Here()
    local ascending = sort.ascending and true or false

    local keyed = {}
    for index, source in ipairs(sources) do
        local value, rank
        if key == "name" then
            value = (source.name or source.requires or ns.DB:KindLabel(source.kind) or ""):lower()
        elseif key == "where" then
            value = Search.Distance(source, level, zone)
        elseif key == "level" then
            value = tonumber(source.minLevel)
        elseif key == "drop" then
            value = tonumber(source.chance)
        elseif key == "value" then
            value, rank = self:Worth(source, cache)
        end
        keyed[index] = { source = source, value = value, rank = rank or 0, position = index }
    end

    table.sort(keyed, function(a, b)
        if (a.value == nil) ~= (b.value == nil) then return b.value == nil end
        if a.value == nil then return a.position < b.position end

        -- Your own tally's worth is never ranked in with an estimate's:
        -- estimates leave out coin and run low (Rankings keeps them apart
        -- the same way). Measured ones come first either way round.
        if a.rank ~= b.rank then return a.rank > b.rank end

        if a.value ~= b.value then
            if ascending then return a.value < b.value end
            return a.value > b.value
        end
        return a.position < b.position
    end)

    local sorted = {}
    for index, entry in ipairs(keyed) do sorted[index] = entry.source end
    return sorted
end

--- `sources` sectioned by zone: { { zone, sources = {...} }, ... }, the zones
--- in the order their first spot comes in, so whatever the spots are sorted
--- by, the zone with the best of them leads.
function Search.ByZone(sources)
    local groups, index = {}, {}
    for _, source in ipairs(sources) do
        local zone = source.zone or "?"
        local group = index[zone]
        if not group then
            group = { zone = zone, sources = {} }
            index[zone] = group
            groups[#groups + 1] = group
        end
        group.sources[#group.sources + 1] = source
    end
    return groups
end

function Search:LevelText(source)
    if not source.minLevel then return "??" end

    if source.maxLevel and source.maxLevel ~= source.minLevel then
        return ("%d-%d"):format(source.minLevel, source.maxLevel)
    end

    return tostring(source.minLevel)
end

--- A database drop rate as a line gives it: "~4%", or "<1%" for a rare
--- drop, which "%d" printed as "0%".
function Search:ChanceText(chance)
    local text = ns.Tracker.FormatChance(chance)
    if chance < 1 then return text end
    return "~" .. text
end

--- "12 spots", or "3 of 12 spots" when only some of them are shown.
function Search:SpotsText(shown, total)
    if shown < total then
        return L.Format("%d of %d spots", shown, total)
    end
    return Util.Plural(total, L["spot"], L["spots"])
end

--- One source as a line, e.g.
---   [10-20] Westfall - Copper Vein (mining node, needs Mining 1)
--- A source with no name of its own -- a herb node, which is just called after
--- the herb -- drops the name rather than printing the kind twice.
function Search:SourceLine(source)
    local detail = ns.DB:KindLabel(source.kind)

    if source.requires then
        detail = L.Format("%s, needs %s", detail, source.requires)
    end

    if source.chance then
        detail = ("%s, %s"):format(detail, self:ChanceText(source.chance))
    elseif source.dropText then
        detail = ("%s, %s"):format(detail, source.dropText)
    end

    local line = ("%s %s"):format(
        Util.Colored("muted", "[" .. self:LevelText(source) .. "]"), source.zone)

    if source.name then
        line = line .. Util.Colored("muted", " - ") .. source.name
    end

    local where = ns.DB:WhereText(source)
    if where then
        line = line .. Util.Colored("muted", " @ ") .. where
    end

    line = line .. " " .. Util.Colored("accent", "(" .. detail .. ")")

    if source.note then
        line = line .. " " .. Util.Colored("muted", source.note)
    end

    return line
end

--- `shown` is how many of its spots are listed under it, when not all.
function Search:ItemHeader(item, shown)
    return ("%s %s"):format(
        Util.Colored("text", item.name),
        Util.Colored("muted", ("(%s, %s)"):format(
            item.category, self:SpotsText(shown or #item.sources, #item.sources))))
end

--- What an empty search says. When the hide list is what emptied it, it
--- says so, rather than that nothing is known.
function Search:NothingFoundText(query)
    if self.hidHit then
        return L.Format("Everything that matches \"%s\" is on your hide list (/farm hidden).", query)
    end
    return L.Format('Nothing found for "%s". Try part of a name, a zone, or a category.', query)
end

--- Flat display lines for a query, shared by the window and `/farm chat`.
-- @return lines, total number of matching items
function Search:BuildLines(query, maxItems)
    local results = self:Run(query)
    local total = #results
    local lines = {}

    maxItems = maxItems or 12

    if total == 0 then
        lines[1] = Util.Colored("muted", self:NothingFoundText(query))
        return lines, 0
    end

    local shown = math.min(total, maxItems)

    for index = 1, shown do
        local result = results[index]
        local item = result.item
        local sources = self:NearSources(item, result.sources)

        lines[#lines + 1] = self:ItemHeader(item, #sources)

        if item.note then
            lines[#lines + 1] = "  " .. Util.Colored("muted", item.note)
        end

        for _, source in ipairs(sources) do
            lines[#lines + 1] = "  " .. self:SourceLine(source)
        end

        if index < shown then
            lines[#lines + 1] = " "
        end
    end

    if total > shown then
        lines[#lines + 1] = " "
        lines[#lines + 1] = Util.Colored("muted",
            L.Format("... and %d more. Narrow the search to see them.", total - shown))
    end

    return lines, total
end

--------------------------------------------------------------------------------
-- Rows for the window
--
-- The window draws columns rather than sentences, so it needs the parts, not a
-- formatted string. Chat still gets BuildLines above, because a chat frame has
-- no columns to draw into.
--------------------------------------------------------------------------------

--- @param opts { max = item cap, kind = only this source kind, sort = { key,
---   ascending } (SortSources), byZone = a "zone" row over each zone's spots }
-- @return rows, matching item count, total sources drawn
function Search:BuildRows(query, opts)
    opts = opts or {}

    local maxItems = opts.max or 40
    local rows = {}
    local total, drawn = 0, 0
    -- The caller's per-draw worth cache, when it has one, so a mob priced
    -- for the sort is not priced again for the row.
    local worth = opts.worth or {}

    -- The kind filter comes before the cap. Capped first, a chip could show
    -- nothing but "and 55 more items" while its kind sat further down.
    for _, result in ipairs(self:Run(query)) do
        local item = result.item
        -- Past the cap an item is only counted, and one with a list to pick
        -- out has a spot in it: that list is never put together.
        local sources
        if total >= maxItems and not opts.kind and TakesOf(result) then
            total = total + 1
            sources = {}
        else
            sources = result.sources or item.sources
        end

        -- A kind filter that empties an item hides the item too, rather than
        -- leaving a heading with nothing under it.
        if opts.kind then
            local kept = {}
            for _, source in ipairs(sources) do
                if ns.DB.KindOf(source) == opts.kind then
                    kept[#kept + 1] = source
                end
            end
            sources = kept
        end

        if #sources > 0 then
            total = total + 1
        end

        -- Past the cap an item is only counted, for the "more" line.
        if #sources > 0 and total <= maxItems then
            rows[#rows + 1] = { type = "item", item = item, count = #sources }

            if item.note then
                rows[#rows + 1] = { type = "note", text = item.note }
            end

            -- Put in order only now: a broad search only counts the rest.
            sources = self:SortSources(self:NearSources(item, sources), opts.sort, worth)

            if opts.byZone then
                for _, group in ipairs(Search.ByZone(sources)) do
                    rows[#rows + 1] = { type = "zone", item = item, zone = group.zone,
                        count = #group.sources }
                    for _, source in ipairs(group.sources) do
                        rows[#rows + 1] = { type = "source", item = item, source = source }
                        drawn = drawn + 1
                    end
                end
            else
                for _, source in ipairs(sources) do
                    rows[#rows + 1] = { type = "source", item = item, source = source }
                    drawn = drawn + 1
                end
            end
        end
    end

    if total > maxItems then
        rows[#rows + 1] = {
            type = "more",
            text = L.Format("and %d more items. Narrow the search to see them.", total - maxItems),
        }
    end

    return rows, total, drawn
end

--- Which source kinds a query actually turns up, so the filter chips can show
--- only the ones worth clicking.
function Search:KindsInResults(query)
    local seen, order = {}, {}

    local results = self:Run(query)
    local mixed = self:SpotList().mixed
    local merged = self.found and self.found.merged or {}
    for _, result in ipairs(results) do
        -- Most items come from mobs alone, and a mob is seen soon.
        local item = result.item
        if not seen.mob or mixed[item] or item.found or item.worldDrops or merged[item.name] == item then
            local takes = TakesOf(result)
            for _, source in ipairs(item.sources) do
                local kind = ns.DB.KindOf(source)
                if not seen[kind] and (not takes or takes(source)) then
                    seen[kind] = true
                    order[#order + 1] = kind
                end
            end
        end
    end

    table.sort(order)
    return order
end

--------------------------------------------------------------------------------
-- Commands
--------------------------------------------------------------------------------

--- `/farm <text>`: search, and show the results in the window.
function ns.RunSearch(query)
    query = Util.Trim(query)
    if query == "" then return end

    if ns.UI and ns.UI.Search then
        ns.UI:Search(query)
    else
        ns.Search:PrintResults(query)
    end
end

-- The kinds of material the search window suggests for your level, in the
-- order it shows them.
Search.SUGGEST_CATEGORIES = { "Cloth", "Leatherworking", "Mining", "Herbalism" }

--- One item per suggested category that suits a character of `level`: the
--- one with the most places whose level band takes it in. Nothing for a
--- category where no band does. For the empty search window. With your
--- gathering skills (`skills`, Spots.Skills; read here when not given), a
--- node or herb a profession you have cannot take yet is not counted, so a 20-Mining
--- miner is never offered Mithril.
function Search:ForLevel(level, skills)
    level = tonumber(level) or 0
    if level <= 0 then return {} end
    local own = skills == nil
    if own and ns.Spots and ns.Spots.Skills then
        local ok, read = pcall(ns.Spots.Skills)
        skills = ok and read or nil
    end

    -- The empty Search tab asks on every switch to it, and the answer walks
    -- every spot in the data: kept until the level, the data, the hide
    -- list, Hide skinning or the skills read (Spots.Skills) move.
    local DB = ns.DB
    local kept = self.forLevel
    if own and kept and kept.level == level and kept.changes == DB.changes
        and kept.hidden == DB.hiddenVersion and kept.skinning == DB:ShowsSkinning()
        and kept.skills == skills then
        return kept.picks
    end
    local picks = self:ForLevelNow(level, skills)
    if own then
        self.forLevel = { level = level, changes = DB.changes, hidden = DB.hiddenVersion,
            skinning = DB:ShowsSkinning(), skills = skills, picks = picks }
    end
    return picks
end

--- ForLevel, worked out now.
function Search:ForLevelNow(level, skills)
    local player = skills and { skills = skills } or nil

    -- Only what can be suggested is counted: a few hundred of the items.
    local best, offered = {}, {}
    for _, category in ipairs(self.SUGGEST_CATEGORIES) do offered[category] = true end

    for item in ns.DB:Iterate() do
        if offered[item.category] and not ns.DB:HidesItem(item) then
            local fits = 0
            for _, source in ipairs(item.sources) do
                local low = tonumber(source.minLevel)
                local high = tonumber(source.maxLevel) or (low and low + 10)
                if low and low <= level and level <= high then
                    local profession, needed, have
                    if player then profession, needed, have = ns.Spots.SkillNeed(source, player) end
                    if not profession or have == nil or have >= needed then fits = fits + 1 end
                end
            end

            local pick = best[item.category]
            if fits > 0 and (not pick or fits > pick.fits) then
                best[item.category] = { item = item, fits = fits }
            end
        end
    end

    local picks = {}
    for _, category in ipairs(self.SUGGEST_CATEGORIES) do
        if best[category] then picks[#picks + 1] = best[category].item end
    end
    return picks
end

function Search:PrintResults(query)
    local lines, total = self:BuildLines(query, 5)

    ns.Print(L.Format("results for %s (%s):",
        Util.Colored("accent", query), Util.Plural(total, L["item"], L["items"])))

    for _, line in ipairs(lines) do
        if Util.Trim(Util.StripColor(line)) ~= "" then
            ns.PrintRaw(line)
        end
    end
end

ns.RegisterCommand("chat", L["print results to chat instead of the window"], function(rest)
    if Util.Trim(rest) == "" then
        ns.Print(L["usage: /farm chat <text>"])
        return
    end
    ns.Search:PrintResults(rest)
end)

-- Skinning shown or left out (DB:SetShowSkinning, the Settings row "Show
-- skinning").
ns.RegisterCommand("skinning", L["show skinning, or leave it out and show only drops: on or off"], function(rest)
    local word = Util.Trim(rest or ""):lower()
    local on
    if word == "on" or word == "show" then
        on = true
    elseif word == "off" or word == "hide" then
        on = false
    else
        on = not ns.DB:ShowsSkinning()
    end
    ns.DB:SetShowSkinning(on)
    ns.Print(on and L["skinning is shown again."]
        or L["skinning is hidden, so you only see drops. /farm skinning brings it back."])
    if ns.SettingsUI then ns.SettingsUI:Refresh() end
end)

ns.RegisterCommand("stats", L["how much data is loaded"], function()
    ns.Print(L.Format("%s, %s loaded",
        Util.Plural(ns.DB:CountItems(), L["item"], L["items"]),
        Util.Plural(ns.DB:CountSources(), L["farming spot"], L["farming spots"])))
end)

ns.RegisterCommand("data", L["where the data came from"], function()
    local counts = ns.DB:CountByProvenance()

    ns.Print(L["data sources:"])

    for key, label in pairs(ns.DB.PROVENANCE) do
        ns.PrintRaw(("  %s  %s"):format(
            Util.Colored(key == "forever" and "good" or "muted",
                Util.Plural(counts[key] or 0, L["spot"], L["spots"])),
            Util.Colored("muted", label)))
    end

    ns.PrintRaw(Util.Colored("muted",
        L["  Spots no one has seen yet are only a guide."]))
end)

ns.RegisterCommand("list", L["list every item in the database"], function()
    ns.Print(L.Format("Farmer knows %s:", Util.Plural(ns.DB:CountItems(), L["item"], L["items"])))

    local row = {}
    for item in ns.DB:Iterate() do
        row[#row + 1] = item.name

        if #row == 4 then
            ns.PrintRaw("  " .. table.concat(row, ", "))
            row = {}
        end
    end

    if #row > 0 then
        ns.PrintRaw("  " .. table.concat(row, ", "))
    end
end)

-- The drops players sent, kept as text (Logic/DropPack.lua).
--
-- What matters: a line takes a table's place only when it opens to the very
-- same table; anything odd stays a table; a line that can't be read is left
-- alone and nothing is added to it; new counts on a packed record add up as
-- they do on a table; and all of it can be opened again for an older Farmer.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("droppack")
local check = suite.check

local ns = env.Load({ ui = true })
local Pack, Share, Contribute = ns.DropPack, ns.Share, ns.Contribute
local Same = Pack.Same

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, inner in pairs(value) do out[key] = Copy(inner) end
    return out
end

local function Wolf(corpses, pelts)
    return { mob = "Wolf", zone = "Elwynn Forest", location = "Northshire", npc = 299, minLevel = 1, maxLevel = 3,
        corpses = corpses, coords = { 41.23456789012345, 50.1 }, items = {
            ["Wolf Pelt"] = { name = "Wolf Pelt", count = pelts + 3, corpses = pelts, id = 2589 },
            ["Pattern: Blue: Cape"] = { name = "Pattern: Blue: Cape", count = 1, corpses = 1 },
        } }
end
local LEDGER = { corpses = 30, items = { ["Wolf Pelt"] = { count = 12, corpses = 12 }, Tooth = { count = 0, corpses = 0 } } }

_G.time = function() return 1000 end

-- There and back --------------------------------------------------------------
for name, value in pairs({
    record = Wolf(30, 12), ledger = LEDGER, bare = { corpses = 4, items = {} }, noitems = { corpses = 4 },
    empty = {}, plainname = { corpses = 1, items = { ["=5"] = { corpses = 1, count = 2, name = "=5" } } },
}) do
    local text = Pack.Pack(value)
    check(name .. " becomes text", type(text) == "string", text)
    check(name .. " opens to the same", Same(Pack.Open(text), value))
end
local hashes = { abc = "1f", ["9z"] = "0" }
check("a hash list too", type(Pack.Pack(hashes, true)) == "string" and Same(Pack.Open(Pack.Pack(hashes, true)), hashes))
check("an empty one too", type(Pack.Pack({}, true)) == "string" and next(Pack.Open(Pack.Pack({}, true))) == nil)

-- What a line can't hold stays a table ----------------------------------------
for name, value in pairs({
    ["a field it does not know"] = { corpses = 3, items = {}, extra = true },
    ["a bar in a name"] = { corpses = 3, mob = "A|B", items = {} },
    ["another name inside"] = { corpses = 3, items = { Pelt = { corpses = 1, count = 1, name = "Hide" } } },
    ["a count that is text"] = { corpses = "3", items = {} },
    ["an item with more in it"] = { corpses = 3, items = { Pelt = { corpses = 1, count = 1, quality = 2 } } },
    ["an item with no count"] = { corpses = 3, items = { Pelt = { corpses = 1 } } },
    ["an item with no name"] = { corpses = 3, items = { [""] = { corpses = 1, count = 1, name = 4 } } },
    ["a zero byte in a name"] = { corpses = 3, items = { ["a\0b"] = { corpses = 1, count = 1 } } },
    ["not a number"] = { corpses = 0 / 0, items = {} },
}) do
    check(name .. " stays a table", Pack.Pack(value) == value)
end
check("odd hashes stay a table", type(Pack.Pack({ a = 5 }, true)) == "table" and type(Pack.Pack({ ["a=b"] = "c|d" }, true)) == "table")
check("odd hash text stays a table", type(Pack.Pack({ ["a\0"] = "b" }, true)) == "table")
do
    local text, cut = Pack.Pack(Wolf(30, 12)), 0
    for length = 0, #text - 1 do
        if Pack.Open(text:sub(1, length)) ~= nil then cut = cut + 1 end
    end
    check("a line cut short anywhere can't be read", cut == 0, cut)
end
for _, bad in ipairs({ "", "0", ";", "junk", "1", "1|;x", "3|c4|;", "1|cfour|;", "1|x|;", "1|c4;", "1|i|?q:1:2:Pelt|;", "1|12:1:2:Pelt|;", "2|abc|;" }) do
    check("unreadable: " .. bad, Pack.Open(bad) == nil)
end

-- A whole save ----------------------------------------------------------------
local KEY = "Wolf|Elwynn Forest|Northshire"
local function Save()
    return { sharedDrops = { [KEY] = Wolf(30, 12), ["A|B|"] = { corpses = 3, mob = "A|B", items = {} } },
        sharedIn = { ["player:0a"] = { name = "Ana Smith", at = 5, top = "x", hashes = { h = { ab = "cd" } },
            credit = { h = { [KEY] = Copy(LEDGER) } } } } }
end
local db = Save()
local made, stayed = Pack.PackAll(db)
check("a save is packed", made == 3 and stayed == 1, made .. " " .. stayed)
check("the sender's own fields stay", db.sharedIn["player:0a"].name == "Ana Smith" and db.sharedIn["player:0a"].top == "x")
check("a second pass changes nothing", Pack.PackAll(db) == 0)
local opened, failed = Pack.OpenAll(db)
check("and opens to what it was", opened == 3 and failed == 0 and Same(db, Save()))
db.sharedDrops[KEY] = "1|cbroken|;"
opened, failed = Pack.OpenAll(db)
check("a broken line is counted and left", failed == 1 and db.sharedDrops[KEY] == "1|cbroken|;")

-- New counts on a packed record -----------------------------------------------
local function State(save)
    return { key = "player:0a", name = "Ana Smith", apart = true, sections = { h = true },
        store = function() return save.sharedDrops end, book = function() return save.sharedIn end }
end
local function More()
    local record = Wolf(41, 15)
    return { s = "h", k = KEY, h = "newhash", d = record }
end
local tables, texts = Save(), Save()
Pack.PackAll(texts)
check("a record joins tables", Share:Accept(State(tables), More()))
check("and text", Share:Accept(State(texts), More()))
Pack.OpenAll(texts)
check("with the same sums", Same(tables, texts) and texts.sharedDrops[KEY].corpses == 41)

for _, where in ipairs({ "drops", "ledger" }) do
    local save = Save()
    Pack.PackAll(save)
    if where == "drops" then save.sharedDrops[KEY] = "1|cbroken|;" else save.sharedIn["player:0a"].credit.h[KEY] = "1|cbroken|;" end
    local before = Copy(save.sharedDrops)
    check("an unreadable line in the " .. where .. " takes nothing", not Share:Accept(State(save), More()))
    check("and stays as it was", save.sharedDrops[KEY] == before[KEY]
        and (where == "drops" or save.sharedIn["player:0a"].credit.h[KEY] == "1|cbroken|;"))
end

-- Over frames, and back again -------------------------------------------------
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = function() return { Cancel = function() end } end }
local function Run(most)
    for _ = 1, most or 1000 do
        local fn = table.remove(timers, 1)
        if not fn then return end
        fn()
    end
end
local said = {}
ns.Print = function(text) said[#said + 1] = text end
_G.debugprofilestop = nil
Contribute.PACK_COUNT = 1
local save = Save()
for key, value in pairs(save) do ns.db[key] = value end
_G.InCombatLockdown = function() return true end
Contribute:PackSoon()
Run(5)
check("nothing is packed in a fight", type(ns.db.sharedDrops[KEY]) == "table")
check("and the note says it waits", ns.db.sharedPacked.asked == 1000 and ns.db.sharedPacked.began == nil)
_G.InCombatLockdown = function() return false end
Run(2)
check("one frame does not do it all", Contribute.packing == true)
-- One sender after another kept a sync under way for a whole session, and
-- nothing was packed (2026-12-25): packing goes on beside a sync, and only
-- the ledger of the sender being heard waits for its end.
Contribute.current = { key = "player:0a", name = "Ana Smith", online = true, syncStart = time() }
Run()
check("a sync does not hold it up", type(ns.db.sharedDrops[KEY]) == "string" and not Contribute.packing)
Contribute.current = { key = "player:0b", name = "Bob Smith", online = true, syncStart = time() }
ns.db.sharedDrops[KEY] = Pack.Open(ns.db.sharedDrops[KEY])
ns.db.sharedIn["player:0a"] = Save().sharedIn["player:0a"]
Contribute:PackSoon()
Run()
check("nor one that began before it", type(ns.db.sharedDrops[KEY]) == "string"
    and type(ns.db.sharedIn["player:0a"].credit.h[KEY]) == "string")
Contribute.current = { key = "player:0a", name = "Ana Smith", online = true, syncStart = time() }
ns.db.sharedIn["player:0a"] = Save().sharedIn["player:0a"]
Contribute:PackSoon()
Run()
check("the ledger of the sender being heard waits", type(ns.db.sharedIn["player:0a"].hashes.h) == "table")
Contribute:PackSoon()
check("a sync that ends while it runs", Contribute.packing == true)
Contribute:Finish(Contribute.current)
Run()
check("and has its ledger packed after", type(ns.db.sharedDrops[KEY]) == "string" and type(ns.db.sharedIn["player:0a"].hashes.h) == "string"
    and not Contribute.packing)
check("what was packed is noted", type(ns.db.sharedPacked) == "table" and ns.db.sharedPacked.at == 1000
    and ns.db.sharedPacked.loaded and ns.db.sharedPacked.began == 1000 and ns.db.sharedPacked.stayed == 1 and ns.db.sharedPacked.failed == nil)

ns.HandleSlash("share drops unpack")
Run(2)
check("unpacking takes frames too, and says nothing yet", #said == 0)
Run()
check("typing unpack puts the tables back", Same(ns.db.sharedDrops, Save().sharedDrops) and Same(ns.db.sharedIn, Save().sharedIn))
check("and says so", said[#said] == "The drops players sent you are stored the old way again.", said[#said])
Contribute:PackSoon()
Run()
check("they stay so", type(ns.db.sharedDrops[KEY]) == "table")
ns.HandleSlash("share drops pack")
Run()
check("until pack is typed", type(ns.db.sharedDrops[KEY]) == "string" and ns.db.sharedUnpacked == nil)

ns.db.sharedDrops, ns.db.sharedIn = nil, nil
Contribute:PackSoon()
ns.HandleSlash("share drops unpack")
check("a player with none gets nothing made", ns.db.sharedDrops == nil and ns.db.sharedIn == nil and ns.db.sharedUnpacked == nil)

suite.done()

-- Gear with a random suffix ("Lead Band of the Monkey", "... of the Owl")
-- drops under its whole name, so one green was spread over its suffixes
-- and took far longer to reach a rate (asked 2026-10-15). The readers count
-- the suffixes as the item; the saved records are never rewritten.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("suffixdrops")

local ns = env.Load()
local Harvest, Tracker = ns.Harvest, ns.Tracker

local BAND = 990101
C_Item = {
    GetItemNameByID = function(id) if id == BAND then return "Lead Band" end end,
}

--------------------------------------------------------------------------------
-- The item's own name
--------------------------------------------------------------------------------

suite.check("the client names the item", Harvest.RollBase("Lead Band of the Monkey", BAND) == "Lead Band")
suite.check("a stat suffix too", Harvest.RollBase("Lead Band of Stamina", BAND) == "Lead Band")
suite.check("the item's own name is no suffix", Harvest.RollBase("Lead Band", BAND) == nil)
suite.check("no ID, no guess", Harvest.RollBase("Claw of the Bear", nil) == nil)
suite.check("an item the client has not loaded reads its animal suffix off the name",
    Harvest.RollBase("Staff of the Wolf", 990102) == "Staff")
C_Item.GetItemNameByID = function(id)
    if id == BAND then return "Lead Band" end
    if id == 990103 then return "Heart of the Wolf" end
end
Harvest.rollBase = {}
suite.check("the client's own name wins over the name's ending",
    Harvest.RollBase("Heart of the Wolf", 990103) == nil)
suite.check("with no client, the animal suffixes are read off the name",
    Harvest.RollBase("Priest's Mace of the Tiger", 990104) == "Priest's Mace")
suite.check("but not the one-stat ones", Harvest.RollBase("Robe of Power", 990105) == nil)

--------------------------------------------------------------------------------
-- Harvest records
--------------------------------------------------------------------------------

local record = {
    mob = "Defias Thug", zone = "Westfall", minLevel = 10, maxLevel = 11, corpses = 100,
    items = {
        ["Lead Band of the Monkey"] = { name = "Lead Band of the Monkey", corpses = 3, count = 3, id = BAND },
        ["Lead Band of the Owl"] = { name = "Lead Band of the Owl", corpses = 2, count = 2, id = BAND },
        ["Lead Band of Stamina"] = { name = "Lead Band of Stamina", corpses = 1, count = 1, id = BAND },
        ["Linen Cloth"] = { name = "Linen Cloth", corpses = 40, count = 55, id = 2589 },
    },
}
ns.Harvest.records["Defias Thug|Westfall|"] = record

local grouped = Harvest:GroupedItems(record)
suite.check("the suffixes are one item", grouped["Lead Band"] and grouped["Lead Band"].corpses == 6,
    grouped["Lead Band"] and grouped["Lead Band"].corpses)
suite.check("each suffix is gone from the grouped view", grouped["Lead Band of the Monkey"] == nil)
suite.check("other items are as they were", grouped["Linen Cloth"].count == 55)
suite.check("the saved record is untouched", record.items["Lead Band of the Owl"].corpses == 2
    and record.items["Lead Band"] == nil)

local rows = Harvest:ForItem("Lead Band")
suite.check("the item's rate counts every suffix", rows[1] and math.abs(rows[1].chance - 6) < 0.001,
    rows[1] and rows[1].chance)

local plain = { corpses = 5, items = { ["Linen Cloth"] = { corpses = 3, count = 3, id = 2589 } } }
suite.check("a record with no suffix is read as it is", Harvest:GroupedItems(plain) == plain.items)

-- Skinned after it was looted: the same corpse, one more item.
do
    local kept = {}
    for _, name in ipairs({ "GetNumLootItems", "GetLootSlotInfo", "GetLootSlotLink", "GetLootSourceInfo" }) do
        kept[name] = _G[name]
    end
    local real = { Corpse = Harvest.Corpse, Where = Harvest.Where, IsNodeLoot = Harvest.IsNodeLoot,
        Capabilities = Harvest.Capabilities, enabled = Harvest.enabled }
    local guid, loot = "Creature-0-1-2-3-94-77", nil
    Harvest.enabled = true
    Harvest.Corpse = function() return "Defias Pillager", 14, guid end
    Harvest.Where = function() return "Westfall", "Moonbrook" end
    Harvest.IsNodeLoot = function() return false end
    Harvest.Capabilities = function() return { usable = true, lootSlotLink = true } end
    _G.GetNumLootItems = function() return #loot end
    _G.GetLootSlotInfo = function(slot) return nil, loot[slot][1], 1 end
    _G.GetLootSlotLink = function(slot) return "item:" .. loot[slot][2] end
    _G.GetLootSourceInfo = function() return guid, 1 end

    loot = { { "Lead Band of the Owl", BAND } }
    Harvest:RecordCorpse()
    suite.check("the band is found", #Harvest:ForItem("Lead Band") == 2, #Harvest:ForItem("Lead Band"))
    loot = { { "Light Leather", 2318 } }
    Harvest:RecordCorpse()
    local leather = Harvest:ForItem("Light Leather")
    suite.check("what a later look at the corpse gives is found too", #leather == 1
        and leather[1].record.corpses == 1, #leather)

    for name, value in pairs(real) do Harvest[name] = value end
    for _, name in ipairs({ "GetNumLootItems", "GetLootSlotInfo", "GetLootSlotLink", "GetLootSourceInfo" }) do
        _G[name] = kept[name]
    end
    for key, held in pairs(Harvest.records) do
        if held.mob == "Defias Pillager" then Harvest.records[key] = nil end
    end
end

local export = Harvest:ExportItem("Lead Band")
suite.check("the export names the item once", export and export:find('name = "Lead Band"', 1, true) ~= nil)
suite.check("with every suffix's corpses", export and export:find("6 of 100 corpses", 1, true) ~= nil)

--------------------------------------------------------------------------------
-- The kill tally
--------------------------------------------------------------------------------

local mob = Tracker:GetMob("Defias Thug")
mob.kills = 50
mob.items["Lead Band of the Monkey"] = 2
mob.items["Lead Band of the Owl"] = 1
mob.items["Linen Cloth"] = 20
local looks = Tracker:Looks()
looks["Lead Band of the Monkey"] = { id = BAND, color = "ff1eff00", icon = 1 }
looks["Lead Band of the Owl"] = { id = BAND, color = "ff1eff00", icon = 1 }

local summary = Tracker:Summary("Defias Thug")
local band
for _, item in ipairs(summary.items) do
    if item.name == "Lead Band" then band = item end
    suite.check("no suffix listed on its own", not item.name:find(" of the ", 1, true), item.name)
end
suite.check("the panel counts the suffixes as one", band and band.corpses == 3, band and band.corpses)
suite.check("with the item's rate", band and math.abs(band.chance - 6) < 0.001, band and band.chance)
suite.check("its look comes from a suffix", Tracker:LookOf("Lead Band").id == BAND)
suite.check("the tally keeps each suffix", mob.items["Lead Band of the Owl"] == 1 and mob.items["Lead Band"] == nil)

local folded = ns.Value.FoldSuffixes({
    { name = "Lead Band of the Monkey", perKill = 4, unit = 100, chance = 4 },
    { name = "Lead Band of the Owl", perKill = 2, unit = 100, chance = 2 },
    { name = "Linen Cloth", perKill = 10, unit = 25, chance = 40 },
})
suite.check("best drops name the item once", #folded == 2 and folded[1].name == "Lead Band", #folded)
suite.check("with the suffixes' worth together", folded[1].perKill == 6 and folded[1].chance == 6)

--------------------------------------------------------------------------------
-- Hiding the item hides every suffix (2026-10-24: a hidden green still made
-- a mob's worth per kill and best drop, since the tally keeps it by suffix)
--------------------------------------------------------------------------------

local Value, DB = ns.Value, ns.DB
Value.UnitPrice = function(_, id)
    if id == BAND then return 5000000, "auction" end
    return 10, "vendor"
end
local function Names(details)
    local names = {}
    for _, entry in ipairs(details and details.priced or {}) do names[entry.name] = true end
    return names
end

local before, beforeDetails = Value:FromTally("Defias Thug")
suite.check("shown, the band counts in the worth", Names(beforeDetails)["Lead Band"] == true)

DB:Hide("item", "Lead Band")
suite.check("a suffix is hidden with its item", DB:IsHiddenItem("Lead Band of the Owl"))
suite.check("and so left out", DB:HidesItem("Lead Band of the Monkey"))
suite.check("other items are not", not DB:IsHiddenItem("Linen Cloth"))

local after, afterDetails = Value:FromTally("Defias Thug")
suite.check("hidden, the band is out of the worth per kill", not Names(afterDetails)["Lead Band"]
    and not Names(afterDetails)["Lead Band of the Owl"] and not Names(afterDetails)["Lead Band of the Monkey"])
suite.check("and the worth drops with it", after and before and after < before, tostring(after))
suite.check("the best drop is something else", afterDetails.priced[1].name == "Linen Cloth",
    afterDetails.priced[1] and afterDetails.priced[1].name)
local hiddenSummary = Tracker:Summary("Defias Thug")
for _, item in ipairs(hiddenSummary.items) do
    suite.check("the panel leaves it out", item.name ~= "Lead Band", item.name)
end
suite.check("the tally still keeps it", mob.items["Lead Band of the Owl"] == 1)

DB:Unhide("item", "Lead Band")
suite.check("shown again, it counts again", Names(select(2, Value:FromTally("Defias Thug")))["Lead Band"] == true)

suite.done()

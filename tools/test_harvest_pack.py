"""Tests tools/harvest_pack.py: the packed drop list reads back to the letter.

    python tools/test_harvest_pack.py
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harvest_pack  # noqa: E402

PLAIN = r'''-- Harvested on WoW: Forever by Blackthornes Farmer.

local _, ns = ...

local DB = ns.DB

DB:RegisterItem({
    name = "Linen Cloth",
    id = 2589,
    sources = {
        { name = "Al'Aketh \"Storm\"", zone = "Westfall", location = "The Dead Acre", coords = { 75.8, 46.9 }, minLevel = 9, maxLevel = 10, chance = 4, provenance = "forever" },
        { name = "Old Owl", zone = "Westfall", provenance = "forever" },
    },
})

DB:RegisterItem({
    name = "No \"ID\" Yet",
    sources = {
        { name = "Old Owl", zone = "Westfall", chance = 0.5, provenance = "forever" },
        { name = "Old Owl", zone = "Westfall", minLevel = 5, maxLevel = 5, provenance = "forever" },
        { name = "Al'Aketh \"Storm\"", zone = "Westfall", location = "The Dead Acre", coords = { 75.8, 46.9 }, minLevel = 9, maxLevel = 10, provenance = "forever" },
    },
})

-- Fishing
DB:RegisterItem({
    name = "Raw Fish",
    id = 6291,
    sources = {
        { kind = "fishing", name = "Open water", zone = "Westfall", coords = { 40, 40 }, provenance = "forever" },
            -- 3 of 9 casts: too few for a rate; fishing skill 12
    },
})

if DB.CreatureTypes then DB:CreatureTypes({
}) end
'''

failed = 0


def check(label, ok, detail=""):
    global failed
    print("%s  %s %s" % ("ok  " if ok else "FAIL", label, "" if ok else detail))
    failed += not ok


small = harvest_pack.pack(PLAIN)
check("each spot is listed once", small.count("Old Owl") == 2, small)
check("a chance stands after its spot", 'DB:HarvestItem("Linen Cloth", 2589, "3:4 1")' in small, small)
check("an item with no ID packs too", 'DB:HarvestItem("No \\"ID\\" Yet", nil, "1:0.5 2 3")' in small, small)
check("fishing rows stay as they are", PLAIN[PLAIN.index("-- Fishing"):] in small)
check("it reads back to the letter", harvest_pack.unpack(small) == PLAIN)
check("packing twice changes nothing", harvest_pack.pack(small) == small)
check("plain text reads as it is", harvest_pack.unpack(PLAIN) == PLAIN)
check("nothing to pack is left alone", harvest_pack.pack("local x = 1\n") == "local x = 1\n")

if os.path.isfile(harvest_pack.DATA):
    with open(harvest_pack.DATA, encoding="utf-8") as handle:
        shipped = handle.read()
    plain = harvest_pack.unpack(shipped)
    check("the shipped file is packed", shipped != plain)
    check("and reads back the same", harvest_pack.pack(plain) == shipped)

sys.exit(1 if failed else 0)

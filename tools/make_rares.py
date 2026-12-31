"""Writes Data/Data_Rares.lua: Forever's rare mobs and treasure chests.

Run from the repository root:

    python tools/make_rares.py <rare list> <Classic data> <Forever tables folder>
    python tools/make_rares.py --chests <Forever tables folder>

  --chests                writes only the chests' search rows again, from the
                          treasures already in the file, with nothing else
                          changed
  rare list               a JSON file with `rares` (mob ID, map spots by
                          map ID, the items it can drop) and `treasures`
                          (object ID, map spots, the items inside)
  Classic data            Classic 1.12's spawns and names, the same folder
                          tools/make_known_drops.py reads
  Forever tables folder   the Forever client's game tables as CSV: Item.csv,
                          ItemSparse.csv and Creature.csv

For the Grind tab's Rares and Treasures views, their map pins and the search.
Only rares and chests with a name and a spot on a zone map we know are
written. No drop rates: the list names items, not how often they drop.

A rare's levels come from our own looted rows for its name, else Classic's.
Each item a rare drops also gets a `searchOnly` row, so the search names the
rare; a looted row or any other row for that mob in that zone wins. So does
each item a treasure holds, a thing picked up off the ground included, one row
a zone, with the zone's levels (Data/TravelZones.lua).

Never edit the output by hand; rerun this.
"""

import csv
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_package import PRIVATE  # noqa: E402
from make_classic_drops import NAME, category, lua_string  # noqa: E402
from make_known_drops import (  # noqa: E402
    CHEST_ROWS, QUEST_ITEMS, RECIPES, TRADE_GOODS, classic_units, item_names, looted_spots, mob_names,
    unescape, zone_tables)

OUT = Path("Data/Data_Rares.lua")
MAX_SPOTS = 12
MAX_ITEMS = 8


def private(name):
    return any(p.search(name) for _, p in PRIVATE)


def spots_of(coords, by_id):
    """[(map ID, zone, x, y)] on zone maps we know, at most MAX_SPOTS."""
    out = []
    for map_id, points in (coords or {}).items():
        map_id = int(map_id)
        if map_id not in by_id:
            continue
        for point in points or []:
            if len(point) < 2:
                continue
            x, y = float(point[0]), float(point[1])
            if 0 < x < 100 and 0 < y < 100:
                out.append((map_id, by_id[map_id], round(x, 1), round(y, 1)))
    return out[:MAX_SPOTS]


def levels(name, mob, looted, units):
    for _, _, _, low, high in looted.get(name, []):
        return low, high
    if mob in units:
        return units[mob][1], units[mob][2]
    return None


def lua_spots(spots):
    return "{ %s }" % ", ".join("{ %d, %.1f, %.1f }" % (m, x, y) for m, _, x, y in spots)


def lua_ids(ids):
    return "{ %s }" % ", ".join(str(i) for i in ids) if ids else "{}"


def zone_levels():
    """{ zone: (low, high) } from Data/TravelZones.lua, a city's the zone it
    sits in."""
    text = Path("Data/TravelZones.lua").read_text(encoding="utf-8")
    inside = text[text.index("    inside = {"):text.index("    aliases = {")]
    text = text[text.index("    levels = {"):]
    bands = {z: (int(low), int(high)) for z, low, high in re.findall(
        r'\["([^"]+)"\] = \{ (\d+), (\d+) \}', text)}
    for city, zone in re.findall(r'\["([^"]+)"\] = "([^"]+)"', inside):
        bands.setdefault(city, bands[zone])
    return bands


def chest_rows(treasures, items, by_id):
    """The search rows of what the treasures hold, as lines, and how many.
    `treasures` is [(name or None, [(map ID, x, y)], item IDs)], `items`
    { item ID: (name, category or None) }."""
    by_item, bands = {}, zone_levels()
    for name, spots, contents in treasures:
        for item in contents:
            rows = by_item.setdefault(item, {})
            for map_id, x, y in spots:
                rows.setdefault((by_id[map_id], name or ""), (x, y))
    out, leads = [CHEST_ROWS], 0
    for item in sorted(by_item, key=lambda i: (items[i][0], i)):
        name, kind = items[item]
        # What no other kind fits is a "Mob drop" there, which a chest's is not.
        kind = "category = %s, " % lua_string(kind) if kind and kind != "Mob drop" else ""
        out.append("DB:RegisterItem({ name = %s, id = %d, %ssources = {" % (lua_string(name), item, kind))
        for (zone, chest), (x, y) in sorted(by_item[item].items()):
            chest = "name = %s, " % lua_string(chest) if chest else ""
            if zone not in bands:
                sys.exit("%s has no levels in Data/TravelZones.lua" % zone)
            band = "minLevel = %d, maxLevel = %d, " % bands[zone]
            out.append('    { kind = "container", %szone = %s, coords = { %.1f, %.1f }, %ssearchOnly = true },' % (
                chest, lua_string(zone), x, y, band))
            leads += 1
        out.append("} })")
    return out, leads


def only_chests(tables):
    """Write the chests' search rows again from the treasures in the file."""
    text = OUT.read_text(encoding="utf-8")
    listed = text[text.index("    treasures = {"):text.index("    items = {")]
    quoted = r'"((?:[^"\\]|\\.)*)"'
    treasures = []
    for line in listed.splitlines():
        m = re.match(r"        \{ \d+, (?:false|%s), \{ (.*) \}, \{([\d, ]*)\} \},$" % quoted, line)
        if m:
            spots = [(int(z), float(x), float(y)) for z, x, y in re.findall(
                r"\{ (\d+), ([\d.]+), ([\d.]+) \}", m.group(2))]
            treasures.append((m.group(1) and unescape(m.group(1)), spots,
                              [int(i) for i in re.findall(r"\d+", m.group(3))]))
    if len(treasures) != len(re.findall(r"^        \{", listed, re.M)):
        sys.exit("%s: unexpected layout, rerun the full build" % OUT)
    with open(tables / "Item.csv", encoding="utf-8", newline="") as f:
        kinds = {int(row["ID"]): category(row["ClassID"], row["SubclassID"]) for row in csv.DictReader(f)
                 if row["ClassID"] in (QUEST_ITEMS, RECIPES, TRADE_GOODS)}
    names = text[text.index("    items = {"):text.index("\n}\n")]
    items = {int(i): (unescape(n), kinds.get(int(i)))
             for i, n in re.findall(r"\[(\d+)\] = %s" % quoted, names)}
    rows, leads = chest_rows(treasures, items, zone_tables()[0])
    head = text.split(CHEST_ROWS)[0].rstrip("\n")
    OUT.write_text("\n".join([head] + rows + [""]), encoding="utf-8", newline="\n")
    print("%s: %d treasures, %d chest search rows" % (OUT, len(treasures), leads))


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--chests":
        only_chests(Path(sys.argv[2]))
        return
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    classic, tables = Path(sys.argv[2]) / "db", Path(sys.argv[3])

    by_id, _ = zone_tables()
    items = item_names(tables, classic)
    mobs = mob_names(classic, tables)
    units = classic_units(classic)
    looted = looted_spots()
    objects = {int(i): unescape(n) for i, n in NAME.findall(
        (classic / "enUS" / "objects.lua").read_text(encoding="utf-8"))}

    def named_items(ids):
        out = []
        for item in ids or []:
            if item in items and item not in out and not private(items[item][0]):
                out.append(item)
        return out[:MAX_ITEMS]

    rares, used = [], set()
    for row in data.get("rares", []):
        mob = int(row["id"])
        name = mobs.get(mob)
        if not name or name.startswith("[") or private(name):
            continue
        spots = spots_of(row.get("coords"), by_id)
        if not spots:
            continue
        drops = named_items(row.get("drops"))
        used.update(drops)
        rares.append((name, mob, spots, levels(name, mob, looted, units), drops,
                      len(row.get("drops") or []) > len(drops)))

    treasures = []
    for row in data.get("treasures", []):
        thing = int(row["id"])
        spots = spots_of(row.get("coords"), by_id)
        if not spots:
            continue
        contents = named_items(row.get("items"))
        name = objects.get(thing)
        if not name or private(name):
            name = None
        if not name and not contents:
            continue
        used.update(contents)
        treasures.append((name, thing, spots, contents))

    out = [
        "-- Blackthornes Farmer -- Data/Data_Rares.lua",
        "-- Generated by tools/make_rares.py; never edit by hand. Forever's rare",
        "-- mobs and treasure chests with their spots (map ID, x, y) and what",
        "-- they can give, with no drop rates.",
        "",
        "local _, ns = ...",
        "",
        "local DB = ns.DB",
        "",
        "ns.RareData = {",
        "    -- { mob ID, name, low, high, spots, drops, more }: `more` when it",
        "    -- also drops items with no English name.",
        "    rares = {",
    ]
    for name, mob, spots, lv, drops, more in sorted(rares, key=lambda r: (r[2][0][1], r[0], r[1])):
        low, high = lv or (0, 0)
        out.append("        { %d, %s, %d, %d, %s, %s%s }," % (
            mob, lua_string(name), low, high, lua_spots(spots), lua_ids(drops), ", true" if more else ""))
    out += [
        "    },",
        "    -- { object ID, name or false, spots, items }",
        "    treasures = {",
    ]
    for name, thing, spots, contents in sorted(treasures, key=lambda r: (r[2][0][1], r[0] or "", r[1])):
        out.append("        { %d, %s, %s, %s }," % (
            thing, lua_string(name) if name else "false", lua_spots(spots), lua_ids(contents)))
    out += [
        "    },",
        "    -- English item names, for a client that has not seen the item yet.",
        "    items = {",
    ]
    for item in sorted(used):
        out.append("        [%d] = %s," % (item, lua_string(items[item][0])))
    out += ["    },", "}", ""]

    # Search leads: each item a rare drops names the rare, one row a zone.
    leads = 0
    by_item = {}
    for name, mob, spots, lv, drops, _ in rares:
        if not lv:
            continue
        for item in drops:
            for map_id, zone, x, y in spots:
                rows = by_item.setdefault(item, [])
                if not any(r[0] == name and r[1] == zone for r in rows):
                    rows.append((name, zone, x, y, lv[0], lv[1]))
    for item in sorted(by_item, key=lambda i: (items[i][0], i)):
        name, category = items[item]
        kind = "category = %s, " % lua_string(category) if category else ""
        out.append("DB:RegisterItem({ name = %s, id = %d, %ssources = {" % (lua_string(name), item, kind))
        for mob, zone, x, y, low, high in sorted(by_item[item], key=lambda r: (r[4], r[0], r[1])):
            out.append("    { name = %s, zone = %s, coords = { %.1f, %.1f }, minLevel = %d, maxLevel = %d, "
                       "searchOnly = true, rare = true }," % (lua_string(mob), lua_string(zone), x, y, low, high))
            leads += 1
        out.append("} })")
    rows, chests = chest_rows(
        [(name, [(m, x, y) for m, _, x, y in spots], contents)
         for name, _, spots, contents in sorted(treasures, key=lambda r: (r[2][0][1], r[0] or "", r[1]))],
        items, by_id)
    out += rows + [""]
    OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")
    print("%s: %d rares, %d treasures, %d items, %d search rows" % (
        OUT, len(rares), len(treasures), len(used), leads + chests))


if __name__ == "__main__":
    main()

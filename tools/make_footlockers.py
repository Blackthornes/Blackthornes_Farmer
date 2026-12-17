"""Writes Data/Data_Footlockers.lua: world chests that need Lockpicking.

Run from the repository root:

    python tools/make_footlockers.py <world database> <Classic data> <Forever tables folder>

  world database          a Classic 1.12 world database's World/Setup/FullDB
                          folder: gameobject_template.sql says which lock
                          each chest has
  Classic data            Classic 1.12's spawns and names, the same folder
                          tools/make_rares.py reads (db/objects.lua and each
                          language's objects.lua and zones.lua)
  Forever tables folder   the Forever client's game tables as CSV: Lock.csv
                          says the Lockpicking each lock needs

For Route Mode on the Grind tab's Lockboxes page (Logic/GatherRoute.lua): the
footlockers and chests a rogue picks out in the world, like herb spots, with
the Lockpicking each spawn needs. Kept:

  - chests (object type 3) whose lock, in Forever's own Lock.csv, asks for
    Lockpicking;
  - that come back on a timer of RESPAWN seconds or more, so a loop can
    visit them again (quest chests come back at once and are left out);
  - whose name is no one's own (no "'s"): those are quest chests;
  - at spots on a zone map Forever has (Data/Zones.lua), never inside an
    instance.

Mob lockboxes and Pick Pocket are never here: only chests that stand in the
world. The names in the other languages come from the same Classic data, so
a German client matches its own chest names. Nothing is sent anywhere.

Never edit the output by hand; rerun this.
"""

import csv
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from classic_maps import forever_spot  # noqa: E402
from make_classic_drops import NAME, lua_string  # noqa: E402

OUT = Path("Data/Data_Footlockers.lua")
ZONES = Path("Data/Zones.lua")

CHEST = 3
RESPAWN = 300
LOCKPICKING_TYPE, LOCKPICKING_INDEX = "2", "1"
LANGUAGES = ["deDE", "esES", "frFR", "ruRU", "zhCN"]

TEMPLATE = re.compile(r"^\((\d+),(\d+),\d+,'((?:[^'\\]|\\.)*)',\d+,\d+,[-\d.]+,(\d+),", re.M)
BLOCK = re.compile(r"\n  \[(\d+)\] = \{\n(.*?)\n  \},", re.S)
POINT = re.compile(r"\{ (-?[\d.]+), (-?[\d.]+), (\d+), (\d+) \}")


def unescape(text):
    return text.replace("\\'", "'").replace('\\"', '"').replace("\\\\", "\\")


def lock_skills(tables):
    """{ lock ID: Lockpicking it needs } from Forever's Lock.csv."""
    out = {}
    with open(tables / "Lock.csv", encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            for i in range(8):
                if row["Type_%d" % i] == LOCKPICKING_TYPE and row["_Index_%d" % i] == LOCKPICKING_INDEX:
                    skill = int(row["Skill_%d" % i] or 0)
                    if skill > 0:
                        out[int(row["ID"])] = skill
    return out


def chests(world, locks):
    """{ object ID: Lockpicking } for every chest with a Lockpicking lock."""
    text = (world / "gameobject_template.sql").read_text(encoding="utf-8", errors="replace")
    out = {}
    for entry, kind, _, lock in TEMPLATE.findall(text):
        if int(kind) == CHEST and int(lock) in locks:
            out[int(entry)] = locks[int(lock)]
    return out


def names(db, language):
    path = db / language / "objects.lua"
    if not path.exists():
        return {}
    return {int(i): unescape(n) for i, n in NAME.findall(path.read_text(encoding="utf-8"))}


def zone_maps():
    """{ English zone: map ID } and the instance names, from Data/Zones.lua."""
    text = ZONES.read_text(encoding="utf-8")
    maps = re.search(r"maps = \{(.*?)\n    \}", text, re.S).group(1)
    inside = re.search(r"instances = \{(.*?)\n    \}", text, re.S).group(1)
    return ({n: int(i) for n, i in re.findall(r'\["([^"]+)"\] = (\d+),', maps)},
            set(re.findall(r'\["([^"]+)"\] = "', inside)))


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    world, db, tables = Path(sys.argv[1]), Path(sys.argv[2]) / "db", Path(sys.argv[3])

    needs = chests(world, lock_skills(tables))
    english = names(db, "enUS")
    zones = {int(i): unescape(n) for i, n in NAME.findall((db / "enUS" / "zones.lua").read_text(encoding="utf-8"))}
    maps, inside = zone_maps()

    # (name, need, map) -> spots
    found = defaultdict(set)
    ids = defaultdict(set)
    for thing, body in BLOCK.findall((db / "objects.lua").read_text(encoding="utf-8")):
        thing = int(thing)
        name = english.get(thing)
        if thing not in needs or not name or "'s " in name + " ":
            continue
        for x, y, zone, respawn in POINT.findall(body):
            zone = zones.get(int(zone))
            if int(respawn) < RESPAWN or zone not in maps or zone in inside:
                continue
            x, y = forever_spot(zone, float(x), float(y))
            if 0 < x < 100 and 0 < y < 100:
                found[(name, needs[thing], maps[zone])].add((round(x, 1), round(y, 1)))
                ids[name].add(thing)

    out = [
        "-- Blackthornes Farmer -- Data/Data_Footlockers.lua",
        "-- Generated by tools/make_footlockers.py; never edit by hand. World",
        "-- chests that need Lockpicking, where they spawn (map ID, x, y on the",
        "-- zone map, 0 to 100) and the Lockpicking each needs, for Route Mode",
        "-- on the Lockboxes page.",
        "",
        "local _, ns = ...",
        "",
        "ns.FootlockerData = {",
        "    -- { English name, Lockpicking, map ID, { x, y, x, y, ... } }",
        "    chests = {",
    ]
    total = 0
    for (name, need, map_id) in sorted(found, key=lambda k: (k[1], k[0], k[2])):
        spots = sorted(found[(name, need, map_id)])
        total += len(spots)
        flat = ", ".join("%.1f, %.1f" % xy for xy in spots)
        out.append("        { %s, %d, %d, { %s } }," % (lua_string(name), need, map_id, flat))
    out += ["    },", "    -- The names a client in another language shows: names[locale][English].",
            "    names = {"]
    for language in LANGUAGES:
        local = names(db, language)
        pairs = {}
        for name in sorted({k[0] for k in found}):
            for thing in sorted(ids[name]):
                there = local.get(thing)
                if there and there != name:
                    pairs[name] = there
                    break
        out.append("        %s = {" % language)
        for name in sorted(pairs):
            out.append("            [%s] = %s," % (lua_string(name), lua_string(pairs[name])))
        out.append("        },")
    out += ["    },", "}", ""]
    OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")
    print("%s: %d chests in %d groups" % (OUT, total, len(found)))


if __name__ == "__main__":
    main()

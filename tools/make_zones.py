"""Writes Data/Zones.lua: Forever's zones by map ID, and their names in each
client language.

Run from the repository root with the Forever client's game tables exported
as CSV, one file per table, the English ones in one folder and each other
language's in a folder of its own:

    python tools/make_zones.py <tables> <build> deDE=<folder> frFR=<folder> ...

Give every language a client can run in that the tables have: deDE, frFR,
esES, esMX, ruRU and zhCN. A shared text from a client in one language must
find its zones on a client in any other (Share.EnglishZone).

It reads AreaTable (each zone and dungeon as GetRealZoneText names it),
Map (each instance) and UiMap (each zone's map ID, as C_Map numbers it).
What it writes:

- ns.ZONE_DATA.maps: each zone's map ID by its English name, so a client in
  another language is told its zone by the map it stands on (Spots.ZONE_MAPS).
- ns.ZONE_DATA.names[locale]: each zone, dungeon and raid's name in that
  language by its English one, for showing (Spots.Show).
- ns.ZONE_DATA.english[locale]: the English name of every name a client in
  that language can give, so a record kept under it finds its zone without
  the player standing in it first (Spots.English), and data shared from that
  client finds its zones anywhere (Share.EnglishZone).
- ns.ZONE_DATA.instances: "dungeon" or "raid" by each instance's English
  name, as the map and GetRealZoneText inside it give it, for Rankings'
  "Outside dungeons only" (Spots.IsInstance). A name that is also an open
  world zone ("Deadwind Pass") is left out.

Only names: the client's tables carry no drop rates or spawn spots. Rows the
client keeps for tests and cut content are left out, and so is any name the
clear-to-post scan (tools/check_package.py's PRIVATE list) would refuse.

Never edit the output by hand; rerun this when the client's tables change.
A name an older build gave, read back in the file already there, is kept in
english[locale] when the new tables dropped it, so records kept under it
stay readable.
"""

import csv
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_package import PRIVATE  # noqa: E402

OUT = Path("Data/Zones.lua")

# The world: Eastern Kingdoms (0) and Kalimdor (1).
CONTINENTS = {"0", "1"}

# Instance types worth naming: dungeons (1), raids (2), battlegrounds (3).
INSTANCES = {"1", "2", "3"}

# Instance types that are dungeons or raids, and what the data calls them.
DUNGEON_KINDS = {"1": "dungeon", "2": "raid"}

# Rows the client keeps for tests, cut content and its own lists.
JUNK = re.compile(
    r"unused|delete me|test|\*\*\*|prototype|^nine$|^city$|^crafting$|"
    r"programmer|designer|gm island|nothing to see|barracks|preserved|"
    r"scarlet raid phase|\(winter\)",
    re.I)


def read(folder, table):
    path = Path(folder) / f"{table}.csv"
    with path.open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def usable(name):
    return (bool(name) and not JUNK.search(name)
            and not any(pattern.search(name) for _, pattern in PRIVATE))


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def build(english, locales):
    """Return (maps, show, back, instances) from the English folder and
    {locale: folder}; show and back hold one table per locale."""
    areas = read(english, "AreaTable")
    instances = {row["ID"]: row for row in read(english, "Map")}
    ui_maps = read(english, "UiMap")

    # (English, area ID, map ID, UiMap ID, rank): a lower rank wins when an
    # English name has more than one name in another language. The zone's
    # own area beats the world map's name, and the open world beats an
    # instance's copy of it.
    pairs = []

    for row in areas:
        if row["ParentAreaID"] != "0":
            continue
        continent = row["ContinentID"]
        if continent in CONTINENTS:
            rank = 0
        elif instances.get(continent, {}).get("InstanceType") in INSTANCES:
            rank = 2
        else:
            continue
        pairs.append((row["AreaName_lang"], "AreaTable", row["ID"], rank))

    for row in instances.values():
        if row["InstanceType"] in INSTANCES:
            pairs.append((row["MapName_lang"], "Map", row["ID"], 3))

    maps = {}
    for row in ui_maps:
        # Zones (3) and battlegrounds (6), on a continent or the world map.
        if row["Type"] not in ("3", "6") or row["ParentUiMapID"] == "0":
            continue
        name = row["Name_lang"]
        if row["Type"] == "3" and usable(name):
            maps.setdefault(name, int(row["ID"]))
        pairs.append((name, "UiMap", row["ID"], 1))

    show, back = {}, {}
    for locale, folder in locales.items():
        local_names = {
            "AreaTable": {row["ID"]: row["AreaName_lang"] for row in read(folder, "AreaTable")},
            "Map": {row["ID"]: row["MapName_lang"] for row in read(folder, "Map")},
            "UiMap": {row["ID"]: row["Name_lang"] for row in read(folder, "UiMap")},
        }
        shown, read_back = show.setdefault(locale, {}), back.setdefault(locale, {})
        for name, table, row_id, _ in sorted(pairs, key=lambda pair: pair[3]):
            local = local_names[table].get(row_id, "")
            if not (usable(name) and usable(local)) or name == local:
                continue
            shown.setdefault(name, local)
            read_back.setdefault(local, name)

    return maps, show, back, dungeons(areas, instances, maps)


# AreaTable's flag for an area that is a zone of the open world. Blackrock
# Depths and Onyxia's Lair have a top level area on the continent too, but
# without it.
ZONE_FLAG = 64


def dungeons(areas, instances, maps):
    """Each dungeon and raid by its English name: "dungeon" or "raid"."""
    world_zones = set(maps)
    for row in areas:
        if (row["ContinentID"] in CONTINENTS and row["ParentAreaID"] == "0"
                and int(row.get("Flags_0") or 0) & ZONE_FLAG):
            world_zones.add(row["AreaName_lang"])

    found = {}

    def add(name, kind):
        # A name the open world has as a zone ("Deadwind Pass") is never
        # taken for an instance.
        if usable(name) and name not in world_zones:
            found.setdefault(name, kind)

    for row in instances.values():
        kind = DUNGEON_KINDS.get(row["InstanceType"])
        if kind:
            add(row["MapName_lang"], kind)
    for row in areas:
        kind = DUNGEON_KINDS.get(instances.get(row["ContinentID"], {}).get("InstanceType"))
        if kind and row["ParentAreaID"] == "0":
            add(row["AreaName_lang"], kind)

    return found


def write(maps, show, back, instances, build_name):
    out = [
        "-- Blackthornes Farmer -- Data/Zones.lua",
        f"-- Generated by tools/make_zones.py from the Forever client's game tables",
        f"-- (build {build_name}); never edit by hand. Zone names and map IDs only.",
        "",
        "local _, ns = ...",
        "",
        "ns.ZONE_DATA = {",
        f"    build = {lua_string(build_name)},",
        "",
        "    -- Each zone's map ID (C_Map), by its English name.",
        "    maps = {",
    ]
    for name, map_id in sorted(maps.items(), key=lambda item: item[1]):
        out.append(f"        [{lua_string(name)}] = {map_id},")
    out += ["    },", "", "    -- Each zone, dungeon and raid's name in a client's language, by its",
            "    -- English one.", "    names = {"]
    for locale in sorted(show):
        out.append(f"        {locale} = {{")
        for name in sorted(show[locale]):
            out.append(f"            [{lua_string(name)}] = {lua_string(show[locale][name])},")
        out.append("        },")
    out += ["    },", "",
            "    -- The English name of each name a client in that language gives.",
            "    english = {"]
    for locale in sorted(back):
        out.append(f"        {locale} = {{")
        for local in sorted(back[locale]):
            out.append(f"            [{lua_string(local)}] = {lua_string(back[locale][local])},")
        out.append("        },")
    out += ["    },", "",
            "    -- Each dungeon and raid, by its English name: \"dungeon\" or \"raid\".",
            "    instances = {"]
    for name in sorted(instances):
        out.append(f"        [{lua_string(name)}] = {lua_string(instances[name])},")
    out += ["    },", "}", ""]
    OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")


LOCALE = re.compile(r"^[a-z]{2}[A-Z]{2}$")

LUA_PAIR = re.compile(r'^\s*\["((?:[^"\\]|\\.)*)"\] = "((?:[^"\\]|\\.)*)",$')


def unescape(text):
    return re.sub(r"\\(.)", r"\1", text)


def kept_read_backs():
    """{locale: {name: English}} from the english tables of the file there now."""
    if not OUT.exists():
        return {}
    kept, section, locale = {}, None, None
    for line in OUT.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if line.startswith("    ") and not line.startswith("     "):
            section = stripped.split(" ")[0]
            locale = None
        elif section == "english" and LOCALE.match(stripped.split(" ")[0]) and stripped.endswith("{"):
            locale = stripped.split(" ")[0]
        elif section == "english" and locale:
            match = LUA_PAIR.match(line)
            if match:
                kept.setdefault(locale, {})[unescape(match.group(1))] = unescape(match.group(2))
    return kept


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    locales = {}
    for arg in sys.argv[3:]:
        locale, _, folder = arg.partition("=")
        if not LOCALE.match(locale) or not folder or locale == "enUS":
            sys.exit(f"not a language and folder: {arg}\n\n{__doc__}")
        locales[locale] = folder
    maps, show, back, instances = build(sys.argv[1], locales)
    for locale, names in kept_read_backs().items():
        if locale in back:
            for local, english in names.items():
                back[locale].setdefault(local, english)
    write(maps, show, back, instances, sys.argv[2])
    names = ", ".join(f"{locale} {len(show[locale])}" for locale in sorted(show))
    print(f"{OUT}: {len(maps)} zone maps, names ({names}), "
          f"{len(instances)} dungeons and raids")


if __name__ == "__main__":
    main()

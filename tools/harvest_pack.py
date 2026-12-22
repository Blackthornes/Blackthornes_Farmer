"""The drop rows of Data/Data_Harvested.lua, packed small and read back.

The same mob at the same spot drops dozens of items, so the plain rows say its
name, zone, place, spot and levels dozens of times over. The packed file lists
each spot once (DB:HarvestSpots) and gives every item its spots by number, with
the drop chance after a colon (DB:HarvestItem):

    DB:HarvestItem("Linen Cloth", 2589, "1:4 2:29 3")

`pack` turns the plain text into that, and `unpack` gives the plain text back
to the letter. Anything `pack` doesn't know (the fishing rows, with their
notes) stays as it is.

    python tools/harvest_pack.py                 packs Data/Data_Harvested.lua
    python tools/harvest_pack.py --plain         prints it with plain rows
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "Data", "Data_Harvested.lua")

STRING = r'"(?:[^"\\]|\\.)*"'
ITEM = re.compile(
    r"^DB:RegisterItem\(\{\n    name = (" + STRING + r"),\n(?:    id = (\d+),\n)?"
    r"    sources = \{\n((?:        \{ name = [^\n]*\n)+)    \},\n\}\)\n", re.M)
ROW = re.compile(
    r"^        (\{ name = " + STRING + r", zone = " + STRING + r"(?:, location = " + STRING + r")?"
    r"(?:, coords = \{ [\d.]+, [\d.]+ \})?(?:, minLevel = \d+, maxLevel = \d+)?)"
    r"(?:, chance = ([\d.]+))?(, provenance = \"forever\" \},)$")

START = "-- Each mob's spot once: the items below name them by number.\n"
SPOTS = re.compile(re.escape(START) + r"local spots = \{\n(.*?)^\}\n(.*?)^DB:HarvestSpots\(spots\)\n\n", re.M | re.S)
PACKED = re.compile(r"^DB:HarvestItem\((" + STRING + r"), (\d+|nil), \"([\d:. ]*)\"\)\n", re.M)
DONE = "DB:HarvestDone()\n"

# Tools (here and in the other addons) run this file with a DB that only has
# RegisterItem; they get whole rows from it.
PLAIN = """if not DB.HarvestSpots then
    function DB:HarvestSpots() end
    function DB:HarvestDone() end
    function DB:HarvestItem(name, id, rows)
        local sources = {}
        for spot, chance in rows:gmatch("(%d+):?(%S*)") do
            local row = { chance = tonumber(chance) }
            for key, value in pairs(spots[tonumber(spot)]) do row[key] = value end
            sources[#sources + 1] = row
        end
        self:RegisterItem({ name = name, id = id, sources = sources })
    end
end
"""


def pack(text):
    """The data file's text with its drop rows packed. Packed text and text
    with nothing to pack come back as they are."""
    if START in text:
        return text

    def rows_of(match):
        """The item's rows as (spot, chance), or None if one is unlike the rest."""
        rows = []
        for line in match.group(3).rstrip("\n").split("\n"):
            row = ROW.match(line)
            if not row:
                return None
            rows.append((row.group(1) + row.group(3), row.group(2)))
        return rows

    # The spots stand in the order they are last named: a tool that reads the
    # file by eye and lets a mob's last row win (tools/make_travel_zones.py, in
    # every addon) then finds the same one.
    last = {}
    for match in ITEM.finditer(text):
        for spot, _ in rows_of(match) or []:
            last.pop(spot, None)
            last[spot] = True
    spots = list(last)
    number = {spot: index + 1 for index, spot in enumerate(spots)}

    def packed(match):
        rows = rows_of(match)
        if rows is None:
            return match.group(0)
        said = [str(number[spot]) + (":" + chance if chance else "") for spot, chance in rows]
        return 'DB:HarvestItem(%s, %s, "%s")\n' % (match.group(1), match.group(2) or "nil", " ".join(said))

    if not spots:
        return text

    body = ITEM.sub(packed, text)
    found = list(PACKED.finditer(body))
    at, end = found[0].start(), found[-1].end()
    head = START + "local spots = {\n" + "".join("    %s\n" % spot for spot in spots) + "}\n" + PLAIN \
        + "DB:HarvestSpots(spots)\n\n"
    return body[:at] + head + body[at:end] + DONE + body[end:]


def unpack(text):
    """The plain text `pack` was given. Plain text comes back as it is."""
    found = SPOTS.search(text)
    if not found:
        return text
    spots = [line.strip() for line in found.group(1).rstrip("\n").split("\n")]
    ending = ', provenance = "forever" },'

    def plain(match):
        lines = ["DB:RegisterItem({", "    name = %s," % match.group(1)]
        if match.group(2) != "nil":
            lines.append("    id = %s," % match.group(2))
        lines.append("    sources = {")
        for said in match.group(3).split():
            spot, _, chance = said.partition(":")
            row = spots[int(spot) - 1]
            if chance:
                row = row[:-len(ending)] + ", chance = " + chance + ending
            lines.append("        " + row)
        lines += ["    },", "})", ""]
        return "\n".join(lines)

    text = text[:found.start()] + text[found.end():]
    return PACKED.sub(plain, text).replace(DONE, "", 1)


def read_plain(path):
    """The data file at `path` as plain text, packed or not."""
    with open(path, encoding="utf-8") as handle:
        return unpack(handle.read())


def main(argv):
    if "--plain" in argv:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(read_plain(DATA))
        return 0
    with open(DATA, encoding="utf-8") as handle:
        text = handle.read()
    small = pack(text)
    if unpack(small) != unpack(text):
        raise SystemExit("the packed file does not read back the same; nothing was written")
    with open(DATA, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(small)
    print("%s: %.1f MB, was %.1f MB" % (os.path.basename(DATA), len(small.encode("utf-8")) / 1e6,
                                       len(text.encode("utf-8")) / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

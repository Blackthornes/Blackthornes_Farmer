"""Checks for tools/make_known_drops.py --prune.

    python tools/test_make_known_drops.py

After a fold-in, an item looted on Forever lands in Data/Data_Harvested.lua.
--prune takes it out of Data/Data_KnownDrops.lua, by ID or by name, and
leaves every other entry as it was.
"""

import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_known_drops as tool  # noqa: E402

HEAD = """-- Blackthornes Farmer -- Data/Data_KnownDrops.lua

local _, ns = ...

local DB = ns.DB

"""
KNOWN = HEAD + """DB:RegisterItem({ name = "Magic Dust", id = 2091, sources = {
    { name = "Ogre", zone = "Duskwood", minLevel = 20, maxLevel = 21, searchOnly = true },
} })
DB:RegisterItem({ name = "Mo'grosh Masher", id = 1, sources = {
    { name = "Mo'grosh Ogre", zone = "Loch Modan", minLevel = 20, maxLevel = 21, searchOnly = true },
} })
DB:RegisterItem({ name = "Stays Here", id = 3, category = "Quest item", sources = {
    { name = "Kobold", zone = "Elwynn Forest", minLevel = 5, maxLevel = 6, searchOnly = true },
} })
"""
# A chest's row in Data_Rares.lua must not take out the mob that drops it too.
RARES = """DB:RegisterItem({ name = "Of A Rare", id = 8, sources = {} })
%s
DB:RegisterItem({ name = "Stays Here", id = 3, sources = {} })
""" % tool.CHEST_ROWS
HARVESTED = """DB:RegisterItem({ name = "Magic Dust", id = 2091, sources = {} })
DB:RegisterItem({ name = "Mo'grosh Masher", id = 9999, sources = {} })
"""

failures = 0


def check(label, ok):
    global failures
    print(("ok   " if ok else "FAIL ") + label)
    if not ok:
        failures += 1


old = os.getcwd()
with tempfile.TemporaryDirectory() as root:
    os.chdir(root)
    try:
        Path("Data").mkdir()
        Path("Data/Data_KnownDrops.lua").write_text(KNOWN, encoding="utf-8")
        Path("Data/Data_Harvested.lua").write_text(HARVESTED, encoding="utf-8")
        Path("Data/Data_Rares.lua").write_text(RARES, encoding="utf-8")
        tool.prune()
        check("a rare's own row still counts", 8 in tool.registered()[0])
        text = Path("Data/Data_KnownDrops.lua").read_text(encoding="utf-8")
        check("an item looted by ID is taken out", "Magic Dust" not in text)
        check("an item looted by name is taken out", "Masher" not in text)
        check("the rest stays word for word", text == HEAD + KNOWN.split('Masher', 1)[1].split("} })\n", 1)[1])
        tool.prune()
        check("a second run changes nothing",
              Path("Data/Data_KnownDrops.lua").read_text(encoding="utf-8") == text)
    finally:
        os.chdir(old)

print("%d failure(s)" % failures)
sys.exit(1 if failures else 0)

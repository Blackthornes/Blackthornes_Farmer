"""Checks for tools/harvest_import.py.

    python tools/test_harvest_import.py

The import script is the only thing in this repository that writes a tracked
file on its own -- it generates Data/Data_Harvested.lua and edits the TOC. A
file missing from the TOC never loads and the client says nothing about it, so
that edit is worth checking rather than trusting.

Everything runs against a throwaway copy of the repository in a temp directory,
so a failing test cannot leave edits behind in the real one.
"""

import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harvest_pack  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SAVED = """
BlackthornesFarmerDB = {
\t["minimapAngle"] = 3.4906585039887,
\t["harvest"] = {
\t\t["Dalaran Apprentice|Silverpine Forest|The Sepulcher"] = {
\t\t\t["mob"] = "Dalaran Apprentice",
\t\t\t["zone"] = "Silverpine Forest",
\t\t\t["location"] = "The Sepulcher",
\t\t\t["minLevel"] = 21,
\t\t\t["maxLevel"] = 23,
\t\t\t["corpses"] = 47,
\t\t\t["coords"] = { 45.2, 68.1 },
\t\t\t["items"] = {
\t\t\t\t["Wool Cloth"] = {
\t\t\t\t\t["name"] = "Wool Cloth",
\t\t\t\t\t["count"] = 41,
\t\t\t\t\t["corpses"] = 29,
\t\t\t\t\t["id"] = 2592,
\t\t\t\t},
\t\t\t},
\t\t},
\t\t["Rot Hide Gnoll|Silverpine Forest|"] = {
\t\t\t["mob"] = "Rot Hide Gnoll",
\t\t\t["zone"] = "Silverpine Forest",
\t\t\t["minLevel"] = 20,
\t\t\t["maxLevel"] = 22,
\t\t\t["corpses"] = 8,
\t\t\t["items"] = {
\t\t\t\t["Wool Cloth"] = {
\t\t\t\t\t["name"] = "Wool Cloth",
\t\t\t\t\t["count"] = 3,
\t\t\t\t\t["corpses"] = 3,
\t\t\t\t},
\t\t\t},
\t\t},
\t},
}
"""

CARRYOVER_ID = re.search(
    r'id = "([^"]+)"',
    open(os.path.join(ROOT, "Data", "Harvest_Carryover.lua"), encoding="utf-8").read()
).group(1)


def stamped(text):
    """`text` as saved by a login that has already added the carryover."""
    return text.replace(
        "BlackthornesFarmerDB = {",
        'BlackthornesFarmerDB = {\n\t["harvestCarryover"] = "%s",' % CARRYOVER_ID, 1)


NO_HARVEST = stamped('BlackthornesFarmerDB = { ["minimapAngle"] = 3.49 }\n')

# A smaller harvest than SAVED, with coins in its loot recorded by an old
# version: what the import has to refuse to publish over a bigger one, and the
# coin filter in one file.
LATER = """
BlackthornesFarmerDB = {
\t["harvest"] = {
\t\t["Dalaran Apprentice|Silverpine Forest|The Sepulcher"] = {
\t\t\t["mob"] = "Dalaran Apprentice",
\t\t\t["zone"] = "Silverpine Forest",
\t\t\t["location"] = "The Sepulcher",
\t\t\t["minLevel"] = 19,
\t\t\t["maxLevel"] = 24,
\t\t\t["corpses"] = 10,
\t\t\t["items"] = {
\t\t\t\t["Wool Cloth"] = {
\t\t\t\t\t["name"] = "Wool Cloth",
\t\t\t\t\t["count"] = 6,
\t\t\t\t\t["corpses"] = 5,
\t\t\t\t\t["id"] = 2592,
\t\t\t\t},
\t\t\t\t["14 Copper"] = {
\t\t\t\t\t["name"] = "14 Copper",
\t\t\t\t\t["count"] = 3,
\t\t\t\t\t["corpses"] = 3,
\t\t\t\t},
\t\t\t},
\t\t},
\t\t["Moonrage Whitescalp|Silverpine Forest|"] = {
\t\t\t["mob"] = "Moonrage Whitescalp",
\t\t\t["zone"] = "Silverpine Forest",
\t\t\t["minLevel"] = 18,
\t\t\t["maxLevel"] = 19,
\t\t\t["corpses"] = 6,
\t\t\t["items"] = {
\t\t\t\t["Wolf Meat"] = {
\t\t\t\t\t["name"] = "Wolf Meat",
\t\t\t\t\t["count"] = 4,
\t\t\t\t\t["corpses"] = 4,
\t\t\t\t\t["id"] = 1015,
\t\t\t\t},
\t\t\t},
\t\t},
\t},
}
"""



def with_fishing(text, casts, fish):
    """`text` with a fishing record: one open-water spot in Elwynn Forest,
    `casts` casts, `fish` of them landing Raw Brilliant Smallfish."""
    return text.replace(
        "BlackthornesFarmerDB = {",
        """BlackthornesFarmerDB = {
\t["fishing"] = { ["spots"] = {
\t\t["Elwynn Forest|Crystal Lake|"] = {
\t\t\t["zone"] = "Elwynn Forest", ["location"] = "Crystal Lake",
\t\t\t["casts"] = %d, ["minSkill"] = 40, ["maxSkill"] = 52,
\t\t\t["items"] = { ["Raw Brilliant Smallfish"] = {
\t\t\t\t["casts"] = %d, ["count"] = %d, ["id"] = 6291 } },
\t\t},
\t} },""" % (casts, fish, fish), 1)


def with_herb(text):
    """`text` with Peacebloom on the first mob, as a version before
    Logic/Gathering.lua recorded a herb picked with a corpse targeted."""
    return text.replace(
        '\t\t\t\t["Wool Cloth"] = {',
        """\t\t\t\t["Peacebloom"] = {
\t\t\t\t\t["name"] = "Peacebloom",
\t\t\t\t\t["count"] = 30,
\t\t\t\t\t["corpses"] = 25,
\t\t\t\t\t["id"] = 2447,
\t\t\t\t},
\t\t\t\t["Wool Cloth"] = {""", 1)


checks = 0
failures = []


def check(label, ok, detail=None):
    global checks
    checks += 1
    if not ok:
        failures.append("%s%s" % (label, "  -> %s" % detail if detail else ""))


def build_sandbox(saved_text):
    """A copy of the repo plus a fake WoW install holding `saved_text`."""
    sandbox = tempfile.mkdtemp(prefix="farmer-import-")

    repo = os.path.join(sandbox, "repo")

    # The generated data file is deliberately left behind. It is the owner's real
    # harvest, and a sandbox that inherited it would be testing against his
    # data instead of its own.
    shutil.copytree(ROOT, repo,
                    ignore=shutil.ignore_patterns(".git", "Data_Harvested.lua",
                                                  "Data_Harvested_corpses.txt"))

    # A real install nests the flavour folder and the account name, which is
    # what the script has to search through.
    saved_dir = os.path.join(
        sandbox, "client", "_forever_", "WTF", "Account", "BLACKTHORNES",
        "SavedVariables")
    os.makedirs(saved_dir)

    with open(os.path.join(saved_dir, "Blackthornes_Farmer.lua"), "w",
              encoding="utf-8") as handle:
        handle.write(saved_text)

    return sandbox, repo, os.path.join(sandbox, "client")


def side_notes(repo):
    """The corpse notes the import keeps beside the data, in tools/."""
    path = os.path.join(repo, "tools", "Data_Harvested_corpses.txt")
    if not os.path.isfile(path):
        return ""
    return open(path, encoding="utf-8").read()


def run_import(repo, client, *extra):
    return subprocess.run(
        [sys.executable, os.path.join(repo, "tools", "harvest_import.py"),
         "--client", client] + list(extra),
        capture_output=True, text=True, cwd=repo)


def write_saved(client, text):
    """Replace what the fake client last wrote at logout."""
    path = os.path.join(
        client, "_forever_", "WTF", "Account", "BLACKTHORNES",
        "SavedVariables", "Blackthornes_Farmer.lua")

    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)

    return path


def main():
    # -- A normal import ------------------------------------------------------
    sandbox, repo, client = build_sandbox(stamped(SAVED))
    try:
        result = run_import(repo, client)
        check("the import succeeds", result.returncode == 0, result.stderr)

        generated = os.path.join(repo, "Data", "Data_Harvested.lua")
        check("it writes the data file", os.path.isfile(generated))
        check("with the drops packed", "DB:HarvestItem(\"Wool Cloth\"" in
              open(generated, encoding="utf-8").read())

        text = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""

        check("the file says it is generated",
              "tools/harvest_import.py" in text, text[:200])
        check("and warns against hand-editing", "Do not edit by hand" in text)
        check("it registers the item", 'name = "Wool Cloth"' in text)
        check("measured rows are marked Forever",
              'provenance = "forever"' in text)
        check("55 corpses are recorded", "55 corpses" in result.stdout,
              result.stdout)
        check("the listing says it is the running total",
              "everything harvested so far" in result.stdout, result.stdout)

        # 29 of 47 corpses is 62%, and the eight-corpse mob is under the
        # twenty-corpse floor, so exactly one rate should appear.
        check("a well-sampled mob gets its rate", "chance = 62" in text, text)
        notes = open(os.path.join(repo, "tools", "Data_Harvested_corpses.txt"),
                     encoding="utf-8").read()
        check("a thin sample gets none", "too few for a rate" in notes, notes)
        check("exactly one rate is published",
              text.count("chance = ") == 1, text.count("chance = "))

        # The carryover is already inside the saved harvest; the import must
        # not add it a second time.
        check("the carryover is not added again", "Baron Longshore" not in text)

        toc = open(os.path.join(repo, "Blackthornes_Farmer.toc"),
                   encoding="utf-8").read()
        check("the TOC lists the generated file",
              "Data\\Data_Harvested.lua" in toc, toc)
        check("exactly once",
              toc.count("Data_Harvested") == 1, toc.count("Data_Harvested"))

        # -- Running it twice --------------------------------------------------
        #
        # The saved file is the total, so reading it twice writes the same
        # thing twice. Double-clicking the desktop shortcut again is harmless.
        again = run_import(repo, client)
        check("a second import succeeds", again.returncode == 0, again.stderr)
        check("and regenerates the same file",
              harvest_pack.read_plain(generated) == text)
        check("and leaves the TOC unchanged",
              open(os.path.join(repo, "Blackthornes_Farmer.toc"),
                   encoding="utf-8").read() == toc)

        # -- The generated data actually loads ---------------------------------
        tests = subprocess.run(
            [sys.executable, os.path.join(repo, "tools", "runtests.py")],
            capture_output=True, text=True, cwd=repo)
        check("the addon's own tests pass against the generated data",
              tests.returncode == 0, tests.stderr[-800:])

        syntax = subprocess.run(
            [sys.executable, os.path.join(repo, "tools", "syntaxcheck.py")],
            capture_output=True, text=True, cwd=repo)
        check("the generated file parses as Lua 5.1",
              syntax.returncode == 0, syntax.stdout[-400:])

        # -- A smaller harvest is not published over a bigger one --------------
        #
        # The saved harvest only grows. A smaller one means a reset or a client
        # that has stopped reading saved variables back, and the repository
        # keeps what it has until somebody says otherwise.
        write_saved(client, stamped(LATER))
        smaller = run_import(repo, client)

        check("a smaller harvest is refused", smaller.returncode != 0,
              smaller.stdout)
        check("and says why",
              "was built from 55" in (smaller.stdout + smaller.stderr),
              smaller.stderr)
        check("THE PUBLISHED DATA SURVIVES IT",
              harvest_pack.read_plain(generated) == text)

        allowed = run_import(repo, client, "--allow-smaller")
        check("--allow-smaller writes it anyway", allowed.returncode == 0,
              allowed.stderr)

        written = harvest_pack.read_plain(generated)
        check("the smaller harvest is what was written", "Wolf Meat" in written)
        check("coins never reach the data file", "14 Copper" not in written,
              written)
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- Drops players sent ------------------------------------------------------
    #
    # Kept apart in the save (sharedDrops, Logic/Contribute.lua) and folded in
    # only with --shared. Twelve more Rot Hide Gnoll corpses lift it to the
    # twenty a rate needs; the sender's name, kept in the ledger, never shows.
    shared_text = SAVED.rstrip().rstrip("}") + """\t["sharedDrops"] = {
\t\t["Rot Hide Gnoll|Silverpine Forest|"] = {
\t\t\t["mob"] = "Rot Hide Gnoll",
\t\t\t["zone"] = "Silverpine Forest",
\t\t\t["minLevel"] = 19,
\t\t\t["maxLevel"] = 22,
\t\t\t["corpses"] = 12,
\t\t\t["items"] = {
\t\t\t\t["Wool Cloth"] = {
\t\t\t\t\t["name"] = "Wool Cloth",
\t\t\t\t\t["count"] = 7,
\t\t\t\t\t["corpses"] = 5,
\t\t\t\t\t["id"] = 2592,
\t\t\t\t},
\t\t\t},
\t\t},
\t},
\t["sharedIn"] = {
\t\t["player:abcdef123456"] = { ["name"] = "Zed Sender" },
\t},
}
"""
    sandbox, repo, client = build_sandbox(stamped(shared_text))
    try:
        generated = os.path.join(repo, "Data", "Data_Harvested.lua")
        plain = run_import(repo, client)
        check("without --shared the sent drops stay out", plain.returncode == 0
              and "55 corpses" in plain.stdout, plain.stdout + plain.stderr)

        result = run_import(repo, client, "--shared")
        check("an import with --shared succeeds", result.returncode == 0, result.stderr)
        check("it says how many came from players",
              "folded in 1 records players sent" in result.stdout, result.stdout)
        text = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""
        check("their corpses join the total", "67 corpses" in result.stdout, result.stdout)
        check("so the thin mob reaches a rate (8 of 20 corpses is 40%)",
              "chance = 40" in text, text)
        check("no sender's name reaches the data", "Zed Sender" not in text)
        saved_now = open(os.path.join(
            client, "_forever_", "WTF", "Account", "BLACKTHORNES",
            "SavedVariables", "Blackthornes_Farmer.lua"), encoding="utf-8").read()
        check("the save itself is not changed", saved_now == stamped(shared_text))
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # The same drops kept as a line of text (Logic/DropPack.lua) write the
    # very same file; a line that can't be read stops the run.
    start = shared_text.index('\t["sharedDrops"]')
    for line, reads in (("1|c12|mRot Hide Gnoll|zSilverpine Forest|a19|b22|i|5:7:2592:=Wool Cloth|;", True),
                        ("1|cbroken|;", False)):
        packed_text = shared_text[:start] + """\t["sharedDrops"] = {
\t\t["Rot Hide Gnoll|Silverpine Forest|"] = "%s",
\t},
\t["sharedIn"] = {
\t\t["player:abcdef123456"] = { ["name"] = "Zed Sender" },
\t},
}
""" % line
        sandbox, repo, client = build_sandbox(stamped(packed_text))
        try:
            generated = os.path.join(repo, "Data", "Data_Harvested.lua")
            before = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""
            result = run_import(repo, client, "--shared")
            now = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""
            if reads:
                check("drops kept as text import too", result.returncode == 0, result.stderr)
                check("and write the same file", now == text)
            else:
                check("a line that can't be read stops the run", result.returncode != 0
                      and "could not be read" in result.stderr, result.stderr)
                check("and nothing is written", now == before)
        finally:
            shutil.rmtree(sandbox, ignore_errors=True)

    # -- Fishing ----------------------------------------------------------------
    #
    # Catches go into the same file as fishing rows, and their casts are held
    # to the same never-shrink rule as corpses.
    sandbox, repo, client = build_sandbox(stamped(with_fishing(SAVED, 25, 20)))
    try:
        generated = os.path.join(repo, "Data", "Data_Harvested.lua")
        result = run_import(repo, client)
        check("an import with fishing succeeds", result.returncode == 0, result.stderr)

        text = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""

        check("the header counts the casts", "-- 25 fishing casts." in text, text[:300])
        check("the listing mentions them", "25 fishing casts" in result.stdout, result.stdout)
        check("the catch is a fishing row",
              'kind = "fishing", name = "open water", zone = "Elwynn Forest", '
              'location = "Crystal Lake"' in text, text)
        check("with the item id", "id = 6291" in text, text)
        check("20 of 25 casts is 80%", "chance = 80" in text, text)
        check("the skill is noted", "fishing skill 40-52" in text, text)
        check("the mob rows are still there", "chance = 62" in text, text)

        write_saved(client, stamped(with_fishing(SAVED, 10, 4)))
        fewer = run_import(repo, client)

        check("fewer casts are refused", fewer.returncode != 0, fewer.stdout)
        check("and it says why",
              "was built from 25" in (fewer.stdout + fewer.stderr), fewer.stderr)
        check("THE PUBLISHED FISHING SURVIVES IT",
              harvest_pack.read_plain(generated) == text)

        check("--allow-smaller still writes it",
              run_import(repo, client, "--allow-smaller").returncode == 0)
        check("and the smaller record is what was written",
              "-- 10 fishing casts." in harvest_pack.read_plain(generated))

        tests = subprocess.run(
            [sys.executable, os.path.join(repo, "tools", "runtests.py")],
            capture_output=True, text=True, cwd=repo)
        check("the addon's tests pass with fishing rows in the data",
              tests.returncode == 0, tests.stderr[-800:])
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- Creature types ---------------------------------------------------------
    #
    # Types read off mobs in game go into the same file for the Grind tab:
    # only for mobs the data knows, never a guard you moused over in town.
    typed = SAVED.replace(
        "BlackthornesFarmerDB = {",
        """BlackthornesFarmerDB = {
\t["creatureTypes"] = {
\t\t["Dalaran Apprentice"] = "Humanoid",
\t\t["Town Guard"] = "Humanoid",
\t},""", 1)
    sandbox, repo, client = build_sandbox(stamped(typed))
    try:
        generated = os.path.join(repo, "Data", "Data_Harvested.lua")
        result = run_import(repo, client)
        check("an import with creature types succeeds", result.returncode == 0, result.stderr)

        text = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""
        check("the types are written", 'DB:CreatureTypes({' in text
              and '["Dalaran Apprentice"] = "Humanoid"' in text, text[-400:])
        check("not for a mob outside the data", "Town Guard" not in text, text[-400:])

        tests = subprocess.run(
            [sys.executable, os.path.join(repo, "tools", "runtests.py")],
            capture_output=True, text=True, cwd=repo)
        check("the addon's tests pass with types in the data",
              tests.returncode == 0, tests.stderr[-800:])
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- A herb credited to a mob -----------------------------------------------
    #
    # Herbs and ore count per node. One an older version recorded on a mob is
    # left out of the data file, and the mob's own drops are still written.
    sandbox, repo, client = build_sandbox(stamped(with_herb(SAVED)))
    try:
        generated = os.path.join(repo, "Data", "Data_Harvested.lua")
        result = run_import(repo, client)
        check("an import with a herb on a mob succeeds", result.returncode == 0,
              result.stderr)

        text = harvest_pack.read_plain(generated) if os.path.isfile(generated) else ""

        check("the herb is not written as a mob's drop",
              'name = "Peacebloom"' not in text, text)
        check("the mob's own drop still is", "chance = 62" in text, text)
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- A save from before the carryover was added ---------------------------
    #
    # Until the addon's first login after the SavedVariables fix, the saved
    # file holds one session and none of the history in the carryover.
    # Publishing it would drop that history out of the repository.
    sandbox, repo, client = build_sandbox(SAVED)
    try:
        data_file = os.path.join(repo, "Data", "Data_Harvested.lua")
        result = run_import(repo, client)

        check("a save without the carryover stamp is refused",
              result.returncode != 0, result.stdout)
        check("and says to log in once first",
              "Log in to WoW once" in (result.stderr + result.stdout),
              result.stderr)
        check("and writes nothing", not os.path.isfile(data_file))
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- Nothing harvested yet ------------------------------------------------
    sandbox, repo, client = build_sandbox(NO_HARVEST)
    try:
        data_file = os.path.join(repo, "Data", "Data_Harvested.lua")
        toc_file = os.path.join(repo, "Blackthornes_Farmer.toc")
        before_toc = open(toc_file, encoding="utf-8").read()

        result = run_import(repo, client)
        check("an empty harvest is refused", result.returncode != 0)
        check("and says what to do about it",
              "Loot some corpses" in (result.stderr + result.stdout),
              result.stderr)
        check("it writes no data file", not os.path.isfile(data_file))
        check("and does not touch the TOC",
              open(toc_file, encoding="utf-8").read() == before_toc)
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- No saved file at all -------------------------------------------------
    empty = tempfile.mkdtemp(prefix="farmer-empty-")
    sandbox, repo, _ = build_sandbox(SAVED)
    try:
        result = run_import(repo, empty)
        check("a missing saved file is refused", result.returncode != 0)
        check("and explains how to produce one",
              "Log out of WoW" in (result.stderr + result.stdout), result.stderr)
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)
        shutil.rmtree(empty, ignore_errors=True)

    # -- The Windows launcher and its shortcut --------------------------------
    #
    # None of this can be executed here or in CI, so it is checked structurally
    # instead. The point is to catch the things that rot silently: a renamed
    # script the batch file still calls, or line endings normalised to LF,
    # which makes a batch file with labels misbehave in ways that look like the
    # import itself is broken.

    launcher = os.path.join(ROOT, "Import Harvest.bat")
    shortcut = os.path.join(ROOT, "tools", "make_shortcut.ps1")
    icon = os.path.join(ROOT, "tools", "farmer.ico")

    check("the launcher exists", os.path.isfile(launcher))
    check("the shortcut maker exists", os.path.isfile(shortcut))
    check("the icon exists", os.path.isfile(icon))

    if os.path.isfile(launcher):
        raw = open(launcher, "rb").read()
        text = raw.decode("utf-8")

        check("the launcher has CRLF endings",
              b"\r\n" in raw and b"\n" not in raw.replace(b"\r\n", b""))
        check("the launcher calls the import script",
              "tools\\harvest_import.py" in text)
        check("the launcher waits before closing",
              re.search(r"(?mi)^\s*pause\s*$", text) is not None)

        # Every goto has to land somewhere. Comments are stripped first: "goto"
        # appears in the prose at the top explaining why this file uses it.
        code = "\n".join(line for line in text.splitlines()
                          if not re.match(r"(?i)^\s*rem\b", line))
        labels = set(m.group(1).lower() for m in
                     re.finditer(r"(?mi)^\s*:([A-Za-z_]\w*)\s*$", code))
        gotos = [m.group(1).lower() for m in
                 re.finditer(r"(?mi)\bgoto\s+([A-Za-z_]\w*)", code)]
        missing = sorted(set(g for g in gotos if g not in labels))

        check("every goto in the launcher has a label", not missing, missing)
        check("the launcher actually branches", len(labels) > 3, len(labels))

    if os.path.isfile(shortcut):
        raw = open(shortcut, "rb").read()
        text = raw.decode("utf-8")

        check("the shortcut maker has CRLF endings",
              b"\r\n" in raw and b"\n" not in raw.replace(b"\r\n", b""))
        check("it points at the launcher by its real name",
              "Import Harvest.bat" in text)
        check("it points at the icon by its real name", "farmer.ico" in text)

    if os.path.isfile(icon):
        data = open(icon, "rb").read()
        reserved, kind, count = struct.unpack("<HHH", data[:6])

        check("the icon is a real .ico", reserved == 0 and kind == 1,
              (reserved, kind))
        check("it carries several sizes", count >= 4, count)

        sizes, in_bounds = [], True

        for index in range(count):
            entry = 6 + 16 * index
            width, _, _, _, _, _, length, offset = struct.unpack(
                "<BBBBHHII", data[entry:entry + 16])
            sizes.append(width or 256)
            if offset + length > len(data):
                in_bounds = False

        check("every icon entry is inside the file", in_bounds)
        check("it has a 16 pixel size for the taskbar", 16 in sizes, sizes)
        check("it has a 256 pixel size for large views", 256 in sizes, sizes)

        # The generator and the committed file must not drift apart.
        sandbox, repo, _ = build_sandbox(SAVED)
        try:
            regenerated = subprocess.run(
                [sys.executable, os.path.join(repo, "tools", "make_icon.py")],
                capture_output=True, text=True, cwd=repo)
            check("the icon generator runs", regenerated.returncode == 0,
                  regenerated.stderr[-400:])
            check("and reproduces the committed icon exactly",
                  open(os.path.join(repo, "tools", "farmer.ico"), "rb").read() == data)
        finally:
            shutil.rmtree(sandbox, ignore_errors=True)

    # -- Keeping what the shipped file knows -----------------------------------
    sandbox, repo, client = build_sandbox(stamped(SAVED))
    try:
        data = os.path.join(repo, "Data", "Data_Harvested.lua")
        first = run_import(repo, client)
        check("keep: the first import works", first.returncode == 0, first.stderr)
        original = harvest_pack.read_plain(data)
        total = int(re.search(r"(\d+) corpses looted", original).group(1))

        # A shipped spot this save does not have.
        extra = ('DB:RegisterItem({\n    name = "Old Tooth",\n    id = 777,\n    sources = {\n'
                 '        { name = "Old Wolf", zone = "Durotar", provenance = "forever" },\n'
                 '            -- 3 of 40 corpses\n    },\n})\n\n')
        marked = original.replace("DB:RegisterItem(", extra + "DB:RegisterItem(", 1)
        marked = re.sub(r"(\d+) corpses looted", "%d corpses looted" % (total + 40), marked, count=1)
        with open(data, "w", encoding="utf-8") as handle:
            handle.write(marked)

        refused = run_import(repo, client)
        check("keep: without the flag a smaller save is refused",
              refused.returncode != 0 and "--keep-published" in refused.stderr, refused.stderr)

        kept = run_import(repo, client, "--keep-published")
        check("keep: with the flag it works", kept.returncode == 0, kept.stderr)
        merged = harvest_pack.read_plain(data)
        check("keep: the shipped spot is still there",
              'name = "Old Wolf"' in merged and "-- 3 of 40 corpses" in side_notes(repo))
        check("keep: the notes leave the data file", "corpses\n" not in merged.replace("corpses looted", ""))
        check("keep: the item keeps its id", "id = 777," in merged)
        check("keep: the header counts both sides",
              "%d corpses looted" % (total + 40) in merged, merged[:120])

        again = run_import(repo, client, "--keep-published")
        check("keep: a second run changes nothing",
              again.returncode == 0 and harvest_pack.read_plain(data) == merged)
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # -- A mob sent by number and by name ---------------------------------------
    #
    # In a dungeon the game names no mob, so players' drops for one mob come
    # as "Creature #<id>" and, once their game knows it, by name. Each run
    # added the "Creature #" record to the file's own count again
    # (2026-12-23: 372 corpses became 1768).
    names = open(os.path.join(ROOT, "Data", "NpcNames.lua"), encoding="utf-8").read()
    number, mob = re.search(r'\[(\d+)\]\s*=\s*"([A-Za-z ]+)"', names).groups()
    unnamed = "Creature #" + number

    def drops(name, corpses, cloth):
        return ('\t\t["%s|Uldaman|"] = { ["mob"] = "%s", ["zone"] = "Uldaman", ["npc"] = %s, '
                '["corpses"] = %d, ["items"] = { ["Silk Cloth"] = { ["name"] = "Silk Cloth", '
                '["id"] = 4306, ["count"] = %d, ["corpses"] = %d } } },\n'
                % (name, name, number, corpses, cloth, cloth))

    def sent(total, *ledgers):
        """A save with `total` in sharedDrops, and what each sender gave."""
        text = '\t["sharedDrops"] = {\n%s\t},\n\t["sharedIn"] = {\n' % "".join(
            drops(*row) for row in total)
        for at, ledger in enumerate(ledgers):
            text += ('\t["player:%d"] = { ["name"] = "Zed Sender", ["credit"] = { ["h"] = {\n%s\t} } },\n'
                     % (at, "".join(drops(*row) for row in ledger)))
        return stamped(SAVED.rstrip().rstrip("}") + text + "\t},\n}\n")

    # One player sent the same 10 corpses under both. Another sent 30 more by
    # name and a third 5 by number: 45 corpses in all, 9 with cloth.
    both = sent([(mob, 40, 8), (unnamed, 15, 3)],
                [(mob, 10, 2), (unnamed, 10, 2)], [(mob, 30, 6)], [(unnamed, 5, 1)])
    sandbox, repo, client = build_sandbox(both)
    try:
        data = os.path.join(repo, "Data", "Data_Harvested.lua")
        first = run_import(repo, client, "--shared")
        check("unnamed: the first run works", first.returncode == 0, first.stderr)
        original = harvest_pack.read_plain(data)
        check("unnamed: what one player sent under both counts once",
              "-- 9 of 45 corpses" in side_notes(repo), side_notes(repo))
        check("unnamed: the number is gone from the data", unnamed not in original)
        check("unnamed: no sender's name reaches the data", "Zed Sender" not in original)
        for turn in ("second", "third"):
            again = run_import(repo, client, "--shared", "--keep-published")
            check("unnamed: a %s run of the same save changes nothing" % turn,
                  again.returncode == 0 and harvest_pack.read_plain(data) == original
                  and "-- 9 of 45 corpses" in side_notes(repo), again.stderr + side_notes(repo))
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    # A mob nobody could name is left out of the file; named since, its
    # corpses go in once.
    sandbox, repo, client = build_sandbox(sent([(unnamed, 25, 5)], [(unnamed, 25, 5)]))
    try:
        data = os.path.join(repo, "Data", "Data_Harvested.lua")
        listed = [os.path.join(repo, "Data", f) for f in ("NpcNames.lua", "ForeverNpcNames.lua")]
        kept = [open(f, encoding="utf-8").read() for f in listed]
        for f, text in zip(listed, kept):
            with open(f, "w", encoding="utf-8") as handle:
                handle.write(re.sub(r'\[%s\]\s*=\s*"[^"]*",?' % number, "", text))
        first = run_import(repo, client, "--shared")
        check("named since: with no name it is left out",
              first.returncode == 0 and "Silk Cloth" not in harvest_pack.read_plain(data), first.stderr)
        for f, text in zip(listed, kept):
            with open(f, "w", encoding="utf-8") as handle:
                handle.write(text)
        for turn in ("first", "second"):
            again = run_import(repo, client, "--shared", "--keep-published")
            text = harvest_pack.read_plain(data)
            check("named since: the %s run after has it by name, counted once" % turn,
                  again.returncode == 0 and unnamed not in text and 'name = "%s"' % mob in text
                  and "-- 5 of 25 corpses" in side_notes(repo), again.stderr + side_notes(repo))
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)

    for failure in failures:
        print("FAIL -- %s" % failure, file=sys.stderr)

    print("  harvest_import: %d checks, %d failure(s)" % (checks, len(failures)))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

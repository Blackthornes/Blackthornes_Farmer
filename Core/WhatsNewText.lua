-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.50.0", lines = {
        "Grind to 60 has an All Zones switch that adds mobs near your level from every zone.",
        "Grind Style splits Most Gold into Gold Per Hour and Gold Per Kill.",
    } },
    { version = "1.49.0", lines = {
        "Grind to 60 has a Grind Style choice: New Mobs First, Most Gold, Fastest Leveling or Easy Kills.",
        "Right-click a mob on Rankings and pick Take Me There to get an arrow to it.",
    } },
    { version = "1.48.0", lines = {
        "Right-click a Grind to 60 row and click Show Skipped. A small window lists every mob and zone you skipped, each with Bring Back.",
    } },
}

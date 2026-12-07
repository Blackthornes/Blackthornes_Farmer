-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.49.0", lines = {
        "Grind to 60 has a Grind Style choice: New Mobs First, Most Gold, Fastest Leveling or Easy Kills.",
        "Right-click a mob on Rankings and pick Take Me There to get an arrow to it.",
    } },
    { version = "1.48.0", lines = {
        "Right-click a Grind to 60 row and click Show Skipped. A small window lists every mob and zone you skipped, each with Bring Back.",
    } },
    { version = "1.47.0", lines = {
        "With Polestar picked, your goals go in a Goals tab in Polestar, and Grind to 60 gets its own tab with the kill count and the next mobs. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:.",
        "Grind to 60 remembers the mobs and zones you skip. Right-click a row and click Bring Back to put one back.",
        "The Grind to 60 small panel resizes, and its long names fit.",
        "A goal leads with the place that drops the item most.",
    } },
}

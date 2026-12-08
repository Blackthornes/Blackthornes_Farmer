-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.52.0", lines = {
        "The Gather Route window has no border now. Its buttons show when your mouse is over it.",
        "The Gather Route window has a lock gem to keep it in place.",
        "With Polestar as your arrow, Gather Route follows the walk between stops, not a straight line.",
        "With Polestar as your arrow, Gather Route gets its own tab in Polestar.",
    } },
    { version = "1.51.0", lines = {
        "The Zone Board and the Grind to 60 mini panel have no border now. Their buttons show when your mouse is over them.",
        "The Grind to 60 mini panel shows the mob to kill now. Show More opens the rest.",
        "A new lock gem keeps Kills & Loot, the Zone Board or the Grind to 60 mini panel in place.",
    } },
    { version = "1.50.0", lines = {
        "Grind to 60 has an All Zones switch that adds mobs near your level from every zone.",
        "Grind Style splits Most Gold into Gold Per Hour and Gold Per Kill.",
    } },
}

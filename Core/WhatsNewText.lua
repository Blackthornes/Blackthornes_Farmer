-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.58.0", lines = {
        "Kill spots on the map show as a gold wash in three steps, the busiest brightest. The minimap shows it too, fainter.",
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
    { version = "1.57.0", lines = {
        "World Drops on Rankings: click Uncommon, Rare, Epic or Legendary at the top, and open a level band to see those items.",
    } },
    { version = "1.56.0", lines = {
        "The Fishing window has a Use Lure: row. Turn it Off and the Fish key casts without a lure.",
    } },
}

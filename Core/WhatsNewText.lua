-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.54.0", lines = {
        "The Cast plaque shows your fishing bonus from lures, poles and gear.",
        "New fishing switches: See-Through Window and Key Skips Lures. Both start off.",
        "Middle-click the minimap button to bring back Kills & Loot.",
        "On a Deutsch client, a mob with a male and a female name counts as one mob.",
    } },
    { version = "1.53.0", lines = {
        "The Rankings tab has a search box. Type a mob, zone, drop or level to find it.",
    } },
    { version = "1.52.0", lines = {
        "The Gather Route window has no border now. Its buttons show when your mouse is over it.",
        "The Gather Route window has a lock gem to keep it in place.",
        "With Polestar as your arrow, Gather Route follows the walk between stops, not a straight line.",
        "With Polestar as your arrow, Gather Route gets its own tab in Polestar.",
    } },
}

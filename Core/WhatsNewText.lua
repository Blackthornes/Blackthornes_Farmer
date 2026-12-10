-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.55.0", lines = {
        "Rogues get a Lockboxes chip on the Grind tab. It shows where to find lockboxes and how much Lockpicking each needs.",
        "Chests that need Lockpicking get a map pin once you open one.",
        "Kills & Loot and the Zone Board have a round See-Through button to turn it off and on.",
    } },
    { version = "1.54.0", lines = {
        "The Cast plaque shows your fishing bonus from lures, poles and gear.",
        "New fishing switches: See-Through Window and Key Skips Lures. Both start off.",
        "Middle-click the minimap button to bring back Kills & Loot.",
        "On a Deutsch client, a mob with a male and a female name counts as one mob.",
    } },
    { version = "1.53.0", lines = {
        "The Rankings tab has a search box. Type a mob, zone, drop or level to find it.",
    } },
}

-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.57.0", lines = {
        "World Drops on Rankings: click Uncommon, Rare, Epic or Legendary at the top, and open a level band to see those items.",
    } },
    { version = "1.56.0", lines = {
        "The Fishing window has a Use Lure: row. Turn it Off and the Fish key casts without a lure.",
    } },
    { version = "1.55.0", lines = {
        "Rogues get a Lockboxes chip on the Grind tab. It shows where to find lockboxes and how much Lockpicking each needs.",
        "Chests that need Lockpicking get a map pin once you open one.",
        "Kills & Loot and the Zone Board have a round See-Through button to turn it off and on.",
    } },
}

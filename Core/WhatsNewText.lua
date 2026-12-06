-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.47.0", lines = {
        "With Polestar picked, your goals go in a Goals tab in Polestar, and Grind to 60 gets its own tab with the kill count and the next mobs. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:.",
        "Grind to 60 remembers the mobs and zones you skip. Right-click a row and click Bring Back to put one back.",
        "The Grind to 60 small panel resizes, and its long names fit.",
        "A goal leads with the place that drops the item most.",
    } },
    { version = "1.46.0", lines = {
        "The Grind tab has Grind to 60. It lists the mobs near your level in the zone you stand in, best gold a kill first, with a Move On line and a small panel. When no mob here fits, it lists zones that do, each with Take Me There. To turn it off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Grind to 60 Tab:. 4. Turn it off.",
        "Farmer can hand its arrow to Polestar. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.",
        "The goal arrow shows \"You're there\" for about 3 seconds after you arrive, then puts itself away. On a gathering walk it moves on to the next spot.",
    } },
    { version = "1.45.0", lines = {
        "Settings for all five addons open in one window. To open it: 1. Open Farmer. 2. Click Settings.",
        "Buttons are dark metal plates with gold words, and the main button is bronze.",
        "See-through panels get a thin black outline on their words and lighter grey words while the mouse is off them.",
        "Kills & Loot, Run Recap, the XP bar, Rankings, Stats, the loot table, Rares, the Zone Board, Goals, Saved Farms, Fishing and Gather show fewer extra lines. The numbers that matter are larger.",
    } },
}

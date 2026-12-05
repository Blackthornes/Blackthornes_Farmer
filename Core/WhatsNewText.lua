-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.45.0", lines = {
        "Settings for all five addons open in one window. To open it: 1. Open Farmer. 2. Click Settings.",
        "Buttons are dark metal plates with gold words, and the main button is bronze.",
        "See-through panels get a thin black outline on their words and lighter grey words while the mouse is off them.",
        "Kills & Loot, Run Recap, the XP bar, Rankings, Stats, the loot table, Rares, the Zone Board, Goals, Saved Farms, Fishing and Gather show fewer extra lines. The numbers that matter are larger.",
    } },
    { version = "1.44.0", lines = {
        "Mob tooltips show how long you take to kill that mob, once you have five fights on it. Rankings has a Kill Time column. To change the tooltip line: 1. Open Farmer. 2. Click Settings. 3. Open the Tooltips page and find Kill Time:. 4. Pick Off, Shift or Always.",
        "Rankings has a new My Data Only box that counts only kills you made yourself. It starts off. To turn it on: 1. Open Farmer. 2. Click the Rankings tab. 3. Tick My Data Only.",
    } },
    { version = "1.43.0", lines = {
        "Your Run can show as a card, as one chat line, or not at all. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Kills page and find Run Recap:. 4. Pick Card, Chat Line or Off.",
    } },
}

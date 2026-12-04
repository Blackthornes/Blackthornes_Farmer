-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.44.0", lines = {
        "Mob tooltips show how long you take to kill that mob, once you have five fights on it. Rankings has a Kill Time column. To change the tooltip line: 1. Open Farmer. 2. Click Settings. 3. Open the Tooltips page and find Kill Time:. 4. Pick Off, Shift or Always.",
        "Rankings has a new My Data Only box that counts only kills you made yourself. It starts off. To turn it on: 1. Open Farmer. 2. Click the Rankings tab. 3. Tick My Data Only.",
    } },
    { version = "1.43.0", lines = {
        "Your Run can show as a card, as one chat line, or not at all. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Kills page and find Run Recap:. 4. Pick Card, Chat Line or Off.",
    } },
    { version = "1.42.0", lines = {
        "Each rare on the Grind tab's Rares list shows its small moving face. To turn faces off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Zone Board. 4. Switch off Mob Faces:.",
    } },
}

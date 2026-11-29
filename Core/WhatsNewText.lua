-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.38.0", lines = {
        "Click a mob on the Zone Board to target it and put a skull on it.",
        "Each Zone Board row shows a ring of kills and a small moving face of the mob. To turn the faces off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page. 4. Switch off Mob Faces:.",
        "Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.",
    } },
    { version = "1.37.0", lines = {
        "Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.",
    } },
    { version = "1.36.0", lines = {
        "Pasting another player's data no longer freezes the game, and you can paste every part in a row.",
        "Data from a game in another language joins your own zones, veins and mobs.",
    } },
}

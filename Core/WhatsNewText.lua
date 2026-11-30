-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.40.0", lines = {
        "The Kills & Loot panel can keep its bottom edge where you put it and grow up as it fills. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open the Kills page. 4. Switch on Grow Upward:.",
        "Type /farm charts reset confirm to clear the Stats tab. Kill tallies and drop records stay.",
    } },
    { version = "1.39.0", lines = {
        "A Zone Board click that targets a mob plays a short sound and writes \"Next target:\" and the mob's name in chat. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Zone Board. 4. Use Alert Sound: and Alert in Chat:.",
    } },
    { version = "1.38.0", lines = {
        "Click a mob on the Zone Board to target it and put a skull on it.",
        "Each Zone Board row shows a ring of kills and a small moving face of the mob. To turn the faces off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page. 4. Switch off Mob Faces:.",
        "Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.",
    } },
}

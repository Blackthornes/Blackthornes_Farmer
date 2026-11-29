-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.39.0", lines = {
        "A Zone Board click that targets a mob plays a short sound and writes \"Next target:\" and the mob's name in chat. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Zone Board. 4. Use Alert Sound: and Alert in Chat:.",
    } },
    { version = "1.38.0", lines = {
        "Click a mob on the Zone Board to target it and put a skull on it.",
        "Each Zone Board row shows a ring of kills and a small moving face of the mob. To turn the faces off: 1. Open Farmer. 2. Click Settings. 3. Open the Map page. 4. Switch off Mob Faces:.",
        "Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.",
    } },
    { version = "1.37.0", lines = {
        "Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.",
    } },
}

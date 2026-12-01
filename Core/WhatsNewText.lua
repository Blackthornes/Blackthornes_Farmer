-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.41.0", lines = {
        "The Zone Board starts short. Show More opens the whole board.",
        "The arrow keeps the way you are on unless a new one is clearly quicker, takes the Deeprun Tram, starts with a Mage or Druid teleport you know, and goes around zones far above your level and the other side's towns.",
        "Boat and zeppelin steps tell you when the next one leaves, after your first ride. Walks over a zone line follow the roads and tunnels you have walked.",
        "When you die, the arrow points to your body, and gold dots on the minimap show the walk ahead.",
        "To change any of these: 1. Open Farmer. 2. Click Settings. 3. Open the Goals page. 4. Find Use Teleports:, Walk Around Danger:, Trail on Minimap: and Lead Me to My Body: next to Guide Me:.",
    } },
    { version = "1.40.0", lines = {
        "The Kills & Loot panel can keep its bottom edge where you put it and grow up as it fills. To turn it on: 1. Open Farmer. 2. Click Settings. 3. Open the Kills page. 4. Switch on Grow Upward:.",
        "Type /farm charts reset confirm to clear the Stats tab. Kill tallies and drop records stay.",
    } },
    { version = "1.39.0", lines = {
        "A Zone Board click that targets a mob plays a short sound and writes \"Next target:\" and the mob's name in chat. To change it: 1. Open Farmer. 2. Click Settings. 3. Open the Map page and find Zone Board. 4. Use Alert Sound: and Alert in Chat:.",
    } },
}

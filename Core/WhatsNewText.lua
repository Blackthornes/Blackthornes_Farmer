-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.64.1", lines = {
        "Memory: On a fresh install, Farmer uses about 45% less memory.",
        "Login: Farmer's part of logging in takes about 70% less time.",
        "Kills: Kills & Loot redraws in about 50% less time after each kill.",
        "Windows: Farmer's window and the Stats tab open in about 50% less time.",
        "Search: Results show in about 50% less time as you type.",
    } },
    { version = "1.64.0", lines = {
        "Kills & Loot Key: Set a key to open and close Kills & Loot. It is Open or Close Kills & Loot, under Blackthornes Farmer in the game's Options, Keybindings. No key is set to start.",
        "Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.",
    } },
    { version = "1.63.0", lines = {
        "Two more pop-ups have an off switch in Settings. Goal Done Window, for kill goals, is on the Goals page, and Mob Unlocked Banner is on the Zone Board page.",
        "With the kill goal window off, you still get the chat line and the sound.",
        "Both are on to start.",
    } },
}

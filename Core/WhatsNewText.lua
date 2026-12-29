-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.66.0", lines = {
        "Drop Sound: Pick Off, Green, Blue or Epic on the Sounds page in Settings. The sound plays for drops that rare or better. It takes the place of the Green or Better Drop switch, and your old choice stays.",
    } },
    { version = "1.65.0", lines = {
        "Loading Bar: When Rankings or Grind to 60 takes a moment to load, a bar shows how far along the list is, like \"Loading: 53%\".",
        "Rankings: The first list after you log in takes about 90% less time with Near My Level on, and about 50% less with it off.",
        "Grind to 60: The first list after you log in takes about 80% less time.",
    } },
    { version = "1.64.1", lines = {
        "Memory: On a fresh install, Farmer uses about 45% less memory.",
        "Login: Farmer's part of logging in takes about 70% less time.",
        "Kills: Kills & Loot redraws in about 50% less time after each kill.",
        "Windows: Farmer's window and the Stats tab open in about 50% less time.",
        "Search: Results show in about 50% less time as you type.",
    } },
}

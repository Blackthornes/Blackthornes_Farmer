-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.61.0", lines = {
        "Search: Search lists the spots nearest your level first, then your own zone, then the best drop. Goals pick a spot with a known level when there is one.",
        "Speed: Farmer loads faster at login and uses less memory. The Grind tab opens at once after a kill, and Search answers faster.",
        "Grind to 60: The arrow stands on the heading the list follows. A click on Per Kill puts the best mobs on top.",
        "Grind tab: The pages come first and stay put. The mob types show only on the pages that use them.",
        "Farms tab: Recent Runs has more rows, and dates fit in every language.",
    } },
    { version = "1.60.0", lines = {
        "Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.",
        "In the glass look, money shows as coin pictures.",
    } },
    { version = "1.59.0", lines = {
        "Rogues can turn on Route Mode on the Lockboxes page. It walks you from chest to chest to level Lockpicking.",
        "Footlockers you haven't opened yet show on the Lockboxes list while they still give you skill.",
    } },
}

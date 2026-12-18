-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.60.0", lines = {
        "Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.",
        "In the glass look, money shows as coin pictures.",
    } },
    { version = "1.59.0", lines = {
        "Rogues can turn on Route Mode on the Lockboxes page. It walks you from chest to chest to level Lockpicking.",
        "Footlockers you haven't opened yet show on the Lockboxes list while they still give you skill.",
    } },
    { version = "1.58.0", lines = {
        "Kill spots on the map show as a gold wash in three steps, the busiest brightest. The minimap shows it too, fainter.",
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
}

-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.68.0", lines = {
        "Move Your Kill Count: Two new sliders in Settings, on the Tooltips page under Farmer Nameplates, move the kill count on a mob's nameplate: Move Count Left or Right and Move Count Up or Down. Kill Worth moves with it. Both start at 0.",
    } },
    { version = "1.67.0", lines = {
        "Hide Count After 20 Kills: A new switch in Settings, on the Tooltips page under Farmer Nameplates. With it on, a mob's nameplate stops showing your kill count once your characters have killed 20 of that mob. It starts off.",
    } },
    { version = "1.66.0", lines = {
        "Drop Sound: Pick Off, Green, Blue or Epic on the Sounds page in Settings. The sound plays for drops that rare or better. It takes the place of the Green or Better Drop switch, and your old choice stays.",
    } },
}

-- Words over the world (the owner picked Brighter Words, Thin Outline,
-- 2026-12-04): while a panel is see-through every word gets a thin black
-- outline and the grey ones turn light parchment. Once the glass comes back
-- (the mouse on it, or see-through off) each word gets its own font flags
-- and color back, exactly. A redraw while see-through keeps the look.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("seethroughwords")

local ns = env.Load({ ui = true })
local Theme, SeeThrough = ns.Theme, ns.SeeThrough

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end
local function Same(c, key)
    local want = Theme.colors[key]
    return c and Near(c[1], want[1]) and Near(c[2], want[2]) and Near(c[3], want[3])
end

-- A word as the game keeps one: its font, flags, color and shadow.
local function Word(colorKey, flags)
    local c = Theme.colors[colorKey]
    local word = {
        font = "Fonts\\FRIZQT__.TTF", size = 12, flags = flags or "",
        color = { c[1], c[2], c[3], 1 }, shadow = { 0, 0 },
    }
    function word:GetObjectType() return "FontString" end
    function word:GetFont() return self.font, self.size, self.flags end
    function word:SetFont(font, size, f) self.font, self.size, self.flags = font, size, f end
    function word:GetTextColor() return self.color[1], self.color[2], self.color[3], self.color[4] end
    function word:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
    function word:GetShadowOffset() return self.shadow[1], self.shadow[2] end
    function word:GetShadowColor() return 0, 0, 0, 1 end
    function word:SetShadowColor() end
    function word:SetShadowOffset(x, y) self.shadow = { x, y } end
    return word
end

local function Holder(...)
    local words = { ... }
    return { GetRegions = function() return (table.unpack or unpack)(words) end }
end

-- One word, on and off.
local grey, gold, banner, dim = Word("muted"), Word("accent"), Word("muted", "THICKOUTLINE"), Word("dim")
local box = Holder(grey, gold, banner, dim)
Theme.WordsOverWorld(box, true)
suite.check("a grey word turns parchment", Same(grey.color, "mutedSeeThrough"))
suite.check("a dim word turns parchment too", Same(dim.color, "mutedSeeThrough"))
suite.check("every word gets a thin outline", grey.flags == "OUTLINE" and gold.flags == "OUTLINE")
suite.check("gold stays gold", Same(gold.color, "accent"))
suite.check("a word with its own outline is left alone", banner.flags == "THICKOUTLINE"
    and Same(banner.color, "muted"))

-- A redraw while see-through: the row sets its grey again.
grey:SetTextColor(Theme.Unpack("muted"))
suite.check("a redraw keeps the parchment", Same(grey.color, "mutedSeeThrough"))
gold:SetTextColor(Theme.Unpack("good"))
suite.check("a redraw to green stays green", Same(gold.color, "good"))
grey:SetFont("Fonts\\FRIZQT__.TTF", 14, "")
suite.check("a new text size keeps the outline", grey.flags == "OUTLINE" and grey.size == 14)

Theme.WordsOverWorld(box, false)
suite.check("off, the grey word is grey again", Same(grey.color, "muted"))
suite.check("off, its flags come back", grey.flags == "" and grey.size == 14)
suite.check("off, a word recolored while on keeps that color", Same(gold.color, "good")
    and gold.flags == "")
suite.check("off, the dim word is dim again", Same(dim.color, "dim") and dim.flags == "")
grey:SetTextColor(Theme.Unpack("muted"))
suite.check("after, a redraw is plain grey", Same(grey.color, "muted"))

-- Through a panel: on, the mouse on it, away again, and off.
ns.GoalsUI:Build()
local word = Word("muted")
local state = SeeThrough.states.goals
local over = false
state.frame.IsMouseOver = function() return over end
SeeThrough:Set("goals", 2)
SeeThrough:Grew("goals", Holder(word))
suite.check("a row made while see-through gets the look", Same(word.color, "mutedSeeThrough")
    and word.flags == "OUTLINE" and word.shadow[1] == 1 and word.shadow[2] == -1)

-- The panel's own walk finds the word through the frame.
state.frame.GetRegions = function() return word end
over = true
state.watch:GetScript("OnUpdate")(state.watch, 1)
ns.Motion:FinishAll()
suite.check("the mouse on the panel brings the word's own look back", Same(word.color, "muted")
    and word.flags == "")
over = false
state.watch:GetScript("OnUpdate")(state.watch, 1)
ns.Motion:FinishAll()
suite.check("away again, the look comes back", Same(word.color, "mutedSeeThrough")
    and word.flags == "OUTLINE")
SeeThrough:Set("goals", 0)
suite.check("see-through off: color, flags and shadow come back exactly", Same(word.color, "muted")
    and word.flags == "" and word.shadow[1] == 0 and word.shadow[2] == 0)

-- The Kills & Loot panel does the same.
local TUI = ns.TrackerUI
TUI:OnEnable()
TUI:Build()
local line = Word("muted")
TUI.frame.GetRegions = function() return line end
TUI.frame.IsMouseOver = function() return false end
TUI:SetSeeThrough(true)
ns.Motion:FinishAll()
suite.check("Kills & Loot: grey words turn parchment", Same(line.color, "mutedSeeThrough")
    and line.flags == "OUTLINE")
TUI.frame.IsMouseOver = function() return true end
TUI.seeThroughWatch:GetScript("OnUpdate")(TUI.seeThroughWatch, 1)
suite.check("Kills & Loot: the mouse brings them back", Same(line.color, "muted") and line.flags == "")
TUI.frame.IsMouseOver = function() return false end
TUI.seeThroughWatch:GetScript("OnUpdate")(TUI.seeThroughWatch, 1)
TUI:SetSeeThrough(false)
suite.check("Kills & Loot off: grey again", Same(line.color, "muted") and line.flags == "")

-- Your Top 15 (2026-12-05): the dark numbers on the gold, silver and bronze
-- medals looked smudged while see-through, sharp only once the mouse came
-- on. On a medal the number keeps its own look; off a medal it takes the
-- see-through look like any word.
local RankUpUI = ns.RankUpUI
RankUpUI:Build()
RankUpUI.layout = RankUpUI.layout or { width = 360 }
local rankRow = RankUpUI:Row(1)
local number = Word("dim")
function number:SetText(text) self.text = text end
rankRow.rank = number
local numberBox = Holder(number)
Theme.WordsOverWorld(numberBox, true)
SeeThrough.ShadeAll(numberBox, true)
rankRow.place = nil
RankUpUI:DrawRow(rankRow, { mob = "Mob" }, 0, 0, 100)
suite.check("a number on a medal has no outline while see-through", number.flags == "", number.flags)
suite.check("a number on a medal keeps its dark color", Near(number.color[1], 0.06)
    and Near(number.color[2], 0.06) and Near(number.color[3], 0.07))
suite.check("a number on a medal has no shadow", number.shadow[1] == 0 and number.shadow[2] == 0)
RankUpUI:DrawRow(rankRow, { mob = "Mob" }, 4, 0, 100)
suite.check("off the medals the number takes the see-through look", number.flags == "OUTLINE"
    and Same(number.color, "mutedSeeThrough") and number.shadow[1] == 1)
RankUpUI:DrawRow(rankRow, { mob = "Mob" }, 1, 0, 100)
suite.check("back on a medal it is plain again", number.flags == "" and number.shadow[1] == 0)
Theme.WordsOverWorld(numberBox, false)
SeeThrough.ShadeAll(numberBox, false)
suite.check("see-through off: the medal number is unchanged", number.flags == ""
    and Near(number.color[1], 0.06) and number.shadow[1] == 0)

-- The Loot tab (2026-12-05): the same dark numbers on its gold, silver and
-- bronze medals smudged while see-through, sharp only under the mouse.
ns.db.trackerLootSort = "value"
local lootRow = TUI:CreateLine(TUI.list or TUI.frame, 99)
local lootNumber = Word("muted")
function lootNumber:SetText(text) self.text = text end
function lootNumber:ClearAllPoints() end
function lootNumber:SetPoint() end
function lootNumber:Show() end
lootRow.rank = lootNumber
local lootBox = Holder(lootNumber)
Theme.WordsOverWorld(lootBox, true)
SeeThrough.ShadeAll(lootBox, true)
TUI:DrawLootParts(lootRow, { item = "Raptor Flesh", rank = 1, count = 3 })
suite.check("Loot tab: a number on a medal has no outline while see-through",
    lootNumber.flags == "", lootNumber.flags)
suite.check("Loot tab: a number on a medal has no shadow", lootNumber.shadow[1] == 0)
suite.check("Loot tab: a number on a medal stays dark", lootNumber.color[1] < 0.2
    and lootNumber.color[2] < 0.2 and lootNumber.color[3] < 0.2)
TUI:DrawLootParts(lootRow, { item = "Raptor Flesh", rank = 4, count = 3 })
suite.check("Loot tab: off the medals the number takes the see-through look",
    lootNumber.flags == "OUTLINE" and Same(lootNumber.color, "mutedSeeThrough"))
Theme.WordsOverWorld(lootBox, false)
SeeThrough.ShadeAll(lootBox, false)

-- Button words (2026-12-10): the Your Run card's Save This Farm and Close
-- words took the see-through outline with the mouse off, so they looked
-- smudged until the mouse came on. A button's words sit on its own face:
-- they keep their own look. A face that fades with the panel's glass (the
-- Zone Board's buttons) gives its words the see-through look again.
local Widgets = ns.Widgets
local function ButtonWithWord(text, opts)
    local createLabel = Theme.CreateLabel
    local word
    Theme.CreateLabel = function(parent, size, key, justify)
        word = Word(key)
        function word:SetText(value) self.text = value end
        function word:SetPoint() end
        function word:ClearAllPoints() end
        function word:SetJustifyH() end
        function word:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
        return word
    end
    local ok, button = pcall(Widgets.CreateButton, UIParent, text, function() end, opts)
    Theme.CreateLabel = createLabel
    if not ok then error(button) end
    button.GetRegions = function() return word end
    return button, word
end

local save, saveWord = ButtonWithWord("Save This Farm", { primary = true })
local close, closeWord = ButtonWithWord("Close")
local card = { GetChildren = function() return save, close end }
Theme.WordsOverWorld(card, true)
SeeThrough.ShadeAll(card, true)
suite.check("a main button's words have no outline while see-through", saveWord.flags == "", saveWord.flags)
suite.check("a plain button's words have no outline while see-through", closeWord.flags == "", closeWord.flags)
suite.check("a button's words keep their gold while see-through", Same(closeWord.color, "accent"))
Theme.WordsOverWorld(card, false)
SeeThrough.ShadeAll(card, false)

local faded, fadedWord = ButtonWithWord("Zone Board")
SeeThrough:AddGlass("zoneboard", faded.background, 0.4, true)
Theme.WordsOverWorld(faded, true)
suite.check("a button whose face fades with the glass gets the outline", fadedWord.flags == "OUTLINE", fadedWord.flags)
Theme.WordsOverWorld(faded, false)
suite.check("and loses it with the glass back", fadedWord.flags == "", fadedWord.flags)

suite.done()

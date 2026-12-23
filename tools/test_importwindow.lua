-- The Take data window (UI/Import.lua): paste, read, Apply, Remove; and the
-- Give window's Next part button for a handout in parts.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("importwindow")

local ns = env.Load({ ui = true })
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
_G.time = _G.time or function() return 1000000 end
_G.date = _G.date or function() return "11 Oct" end
_G.InCombatLockdown = function() return false end

local UI, Transfer = ns.UI, ns.Transfer

-- A string from another Farmer.
local other = { records = {}, db = {} }
ns.db.tracker = ns.db.tracker or { mobs = {} }
local mine = ns.db.exportId
ns.db.exportId = "aaaaaaaaaaaa"
ns.db.tracker.mobs.Fox = { kills = 9, copper = 90, coinKills = 9, items = {}, qty = {}, stacks = {}, places = {} }
local text
Transfer:Make(function(parts) text = parts and parts[1] end)
ns.db.exportId = "bbbbbbbbbbbb"
ns.db.tracker.mobs = {}
suite.check("a string to paste", text ~= nil)

-- One paste, by the ways the game may do it. By default it puts the letters
-- in one at a time and OnChar hears each one, even past the box's limit.
--   stops:  OnChar goes quiet once the box holds its limit
--   at:     the limit counts one letter off (-1 or 1), with `stops`
--   whole:  the box gets all it can hold first, then OnChar hears it
--   before: OnChar hears a letter before the box gets it
--   silent: OnChar is never called
--   frames: the letters come in over this many frames
-- `most` is the most letters the box held while they came in one at a time.
local most = 0
local function Frame()
    local update = UI.importCatcher:GetScript("OnUpdate")
    if update then update(UI.importCatcher, 0) end
end
local function Paste(body, how)
    how = how or {}
    local edit = UI.importEdit
    local onChar = how.silent and function() end or edit:GetScript("OnChar")
    local limit = rawget(edit, "_maxLetters") or 0
    if limit == 0 then limit = math.huge end
    local hears = limit + (how.at or 0)
    most = 0
    local per = math.ceil(#body / (how.frames or 1))
    for from = 1, #body, per do
        local slice = body:sub(from, from + per - 1)
        if how.whole or how.silent then
            slice = slice:sub(1, math.min(#slice, limit))
            edit._text = edit._text .. slice
            for i = 1, #slice do onChar(edit, slice:sub(i, i)) end
        else
            for i = 1, #slice do
                if how.before then onChar(edit, slice:sub(i, i)) end
                local fits = #edit._text < limit
                if fits then edit._text = edit._text .. slice:sub(i, i) end
                most = math.max(most, #edit._text)
                if not how.before and (not how.stops or i <= hears) then onChar(edit, slice:sub(i, i)) end
            end
        end
        edit:GetScript("OnTextChanged")(edit, true)
        Frame()
    end
    -- The paste is over once a frame brings nothing new.
    Frame()
    Frame()
end
local function Preview() return UI.importPreview:GetText() or "" end
local function Note() return UI.importNote:GetText() or "" end
local function Status() return UI.importStatus:GetText() or "" end

UI:ShowImport()
suite.check("the window opens with nothing taken in yet", UI.importFrame:IsShown() and UI.importNone:IsShown())
suite.check("and no Apply button", not UI.importApply:IsShown())
suite.check("the paste is caught letter by letter", UI.importEdit:GetScript("OnChar") ~= nil)

Paste(text)
suite.check("pasting reads it and shows what it adds", Preview():find("kills", 1, true) ~= nil, Preview())
suite.check("the box is empty again", UI.importEdit:GetText() == "")
suite.check("and says it got the part", Status():find("Got part 1 of 1.", 1, true) ~= nil, Status())
suite.check("and nothing is added yet", next(ns.db.tracker.mobs) == nil)
suite.check("Apply shows", UI.importApply:IsShown())

UI:ImportApply()
suite.check("Apply adds it", ns.db.tracker.mobs.Fox and ns.db.tracker.mobs.Fox.kills == 9)
suite.check("it is listed with a Remove button", UI.importRows[1]:IsShown() and not UI.importNone:IsShown())
suite.check("Done no longer asks for another part",
    Preview():find("Done.", 1, true) ~= nil and not Preview():find("another part", 1, true), Preview())

Paste("junk")
suite.check("junk is explained, not taken", not UI.importApply:IsShown() and Note() ~= "", Note())

local after = C_Timer.After
C_Timer.After = function() end
UI:ImportRemove(UI.importRows[1])
suite.check("one click only asks", ns.db.tracker.mobs.Fox ~= nil)
UI:ImportRemove(UI.importRows[1])
suite.check("the second takes it back out", ns.db.tracker.mobs.Fox == nil and not UI.importRows[1]:IsShown())
C_Timer.After = after
UI:ImportClear()

--------------------------------------------------------------------------------
-- Every part pasted in a row
--------------------------------------------------------------------------------

local function Beasts(count)
    local mobs = {}
    for i = 1, count do
        mobs["Beast" .. i] = { kills = i, copper = i, coinKills = i, items = {}, qty = {}, stacks = {}, places = {} }
    end
    return mobs
end
local function Handout(id, count, raw)
    local keep, keepId = ns.db.tracker.mobs, ns.db.exportId
    ns.db.exportId = id
    ns.db.tracker.mobs = Beasts(count)
    local saved = Transfer.PART_RAW
    Transfer.PART_RAW = raw or 300
    local parts
    Transfer:Make(function(p) parts = p end)
    Transfer.PART_RAW = saved
    ns.db.tracker.mobs, ns.db.exportId = keep, keepId
    return parts
end
local parts = Handout("cccccccccccc", 20)
local others = Handout("dddddddddddd", 3)
local N = #parts
suite.check("a handout in several parts", N >= 3, N)
ns.db.tracker.mobs = {}

-- The bar moves while a part is read.
local said = {}
local setText = UI.importBarLabel.SetText
UI.importBarLabel.SetText = function(self, value) said[#said + 1] = value setText(self, value) end

Paste(parts[1])
suite.check("the first part is got", Status():find(("Got part 1 of %d."):format(N), 1, true) ~= nil, Status())
suite.check("the bar said which part it read", said[#said - 1] == ("Reading part 1 of %d..."):format(N)
    or said[#said] == ("Reading part 1 of %d..."):format(N), table.concat(said, " | "))
suite.check("and got to the end", UI.importBar.share == 1, UI.importBar.share)
suite.check("one chip a part", UI.importChipList[N] and UI.importChipList[N]:IsShown())
suite.check("the read part has its check", UI.importChipList[1].label:GetText():find("Arrow\\Check", 1, true) ~= nil)
suite.check("a part not here has none", not UI.importChipList[2].label:GetText():find("Arrow\\Check", 1, true))

Paste(parts[3])
suite.check("a missing part is named",
    Note():find("Part 2 isn't here yet. Paste it, or press Apply to add the 2 parts you have.", 1, true) ~= nil, Note())
suite.check("and Apply still shows", UI.importApply:IsShown())
suite.check("nothing is added before Apply", next(ns.db.tracker.mobs) == nil)

Paste(parts[1])
suite.check("a part twice counts once", Note():find("You pasted part 1 twice. It only counts once.", 1, true) ~= nil, Note())

Paste(others[1])
suite.check("another player's part is left out",
    Note():find("That part is from someone else's data, so it's left out.", 1, true) ~= nil, Note())

-- A part cut short in copying is left out and can be pasted again.
local broken = parts[2]:sub(1, -6) .. "AAAA" .. parts[2]:sub(-1)
Paste(broken)
suite.check("a damaged part is explained", Note():find("got lost in copying", 1, true) ~= nil, Note())
suite.check("and not counted", not UI.importSet.parts[2])

-- The rest, several in one paste, with line breaks between.
local rest = {}
for i = 2, N do rest[#rest + 1] = parts[i] end
Paste(table.concat(rest, "\n"))
suite.check("every part is got", Status():find(("Got all %d parts."):format(N), 1, true) ~= nil, Status())
suite.check("the preview adds them all up", Preview():find(("all %d parts."):format(N), 1, true) ~= nil
    and Preview():find("20 entries", 1, true) ~= nil, Preview())
suite.check("still nothing added", next(ns.db.tracker.mobs) == nil)

said = {}
UI:ImportApply()
UI.importBarLabel.SetText = setText
local added = 0
for _ in pairs(ns.db.tracker.mobs) do added = added + 1 end
suite.check("Apply adds every part", added == 20, added)
suite.check("part by part, with the bar", said[1] == ("Adding part 1 of %d..."):format(N), said[1])
suite.check("Done counts them all", Preview():find("Done. 20 entries added to your own.", 1, true) ~= nil, Preview())
local list = Transfer:List()
suite.check("into one Imported entry", #list == 1 and list[1].id == "cccccccccccc" and list[1].records == 20, #list)

local removed
Transfer:Remove("cccccccccccc", function(n) removed = n end)
suite.check("Remove takes every part back out", removed == 20 and next(ns.db.tracker.mobs) == nil, removed)
UI:ImportList()

-- Pasted while parts go in: kept, and read after.
UI:ImportClear()
Paste(parts[1])
local apply, waiting = Transfer.Apply, nil
Transfer.Apply = function(self, plan, done, progress) waiting = function() apply(self, plan, done, progress) end end
UI:ImportApply()
Paste(parts[2])
suite.check("a paste while adding waits", UI.importSet.parts[2] == nil)
Transfer.Apply = apply
waiting()
suite.check("and is read once the first is in", UI.importSet and UI.importSet.parts[2] and UI.importSet.parts[2].plan ~= nil)
UI:ImportClear()
Transfer:Remove("cccccccccccc", function() end)
ns.db.tracker.mobs = {}

-- A whole part goes in the first time, whichever way the game pastes.
local long = Handout("eeeeeeeeeeee", 40, 3000)[1]
suite.check("a part longer than the box is meant to hold", #long > 2 * 256, #long)
for _, case in ipairs({
    { "every letter is heard", {} },
    { "letters stop at the box's limit", { stops = true } },
    { "letters stop one short of the limit", { stops = true, at = -1 } },
    { "letters stop one past the limit", { stops = true, at = 1 } },
    { "the box fills first", { whole = true } },
    { "a letter is heard before the box gets it", { before = true } },
    { "no letter is heard", { silent = true } },
    { "the paste takes three frames", { frames = 3 } },
    { "the box fills over three frames", { frames = 3, whole = true } },
}) do
    local name, how = case[1], case[2]
    local reads, getText = 0, UI.importEdit.GetText
    UI.importEdit.GetText = function(self)
        if #self._text > 256 then reads = reads + 1 end
        return getText(self)
    end
    Paste(long, how)
    UI.importEdit.GetText = getText
    suite.check("a long text in the box is read only twice a frame: " .. name, reads <= 2 * (how.frames or 1), reads)
    local part = UI.importSet and UI.importSet.parts[1]
    suite.check("first paste is read: " .. name, part and part.plan ~= nil, Note())
    suite.check("with no complaint: " .. name, not Note():find("got lost in copying", 1, true), Note())
    suite.check("and the box is empty after: " .. name, UI.importEdit:GetText() == "")
    if not (how.whole or how.silent) then
        -- The long text in the box is what froze the game.
        suite.check("the box never fills up: " .. name, most <= 256, most)
    end
    UI:ImportClear()
end

-- However many letters there are, each one is kept once.
local take, taken = UI.ImportTake, nil
UI.ImportTake = function(_, body) taken = body end
for _, how in ipairs({ {}, { before = true }, { whole = true } }) do
    for _, count in ipairs({ 1, 255, 256, 257, 511, 512, 513 }) do
        local body = long:sub(1, count)
        taken = nil
        Paste(body, how)
        suite.check("every letter is kept once", taken == body, count .. " " .. #(taken or ""))
    end
end
UI.ImportTake = take

-- A line with letters of more than one byte copied along with the part: the
-- box is emptied all the same.
do
    local edit = UI.importEdit
    local held = 0
    for letter in ("d\195\169j\195\160 \226\128\156vu\226\128\157 " .. long):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        edit._text = edit._text .. letter
        held = math.max(held, #edit._text)
        edit:GetScript("OnChar")(edit, letter)
    end
    Frame()
    Frame()
    suite.check("letters of several bytes don't fill the box", held <= 2 * 256, held)
    suite.check("and the part after them is read", UI.importSet and UI.importSet.parts[1]
        and UI.importSet.parts[1].plan ~= nil, Note())
    UI:ImportClear()
end

-- Text that was cut before the paste is still turned away.
Paste(long:sub(1, -9))
suite.check("a text cut in copying is explained", Note():find("got lost in copying", 1, true) ~= nil, Note())
suite.check("and not counted", UI.importSet == nil)
Frame()
UI.importEdit:GetScript("OnTextChanged")(UI.importEdit, true)
Frame()
Frame()
suite.check("the line stays when the box only empties", Note():find("got lost in copying", 1, true) ~= nil, Note())

-- Clear drops a paste that is still coming in.
UI.importEdit:GetScript("OnChar")(UI.importEdit, "B")
UI:ImportClear()
Paste(long)
suite.check("nothing is left over for the next paste", UI.importSet and UI.importSet.parts[1]
    and UI.importSet.parts[1].plan ~= nil, Note())
UI:ImportClear()

-- A handout in parts.
local shown
UI.ShowExport = function(_, body, title, nav) shown = { body = body, title = title, nav = nav } end
local saved = Transfer.PART_RAW
Transfer.PART_RAW = 300
for i = 1, 20 do ns.db.tracker.mobs["Beast" .. i] = { kills = i, copper = i, coinKills = i, items = {}, qty = {}, stacks = {}, places = {} } end
Transfer:Give()
Transfer.PART_RAW = saved
suite.check("a handout in parts has Next", shown and shown.nav and shown.nav.count > 1 and shown.nav.index == 1, shown and shown.title)
local first = shown.body
shown.nav.step(1)
suite.check("Next shows the next part", shown.body ~= first and shown.nav.index == 2, shown.title)
ns.db.exportId = mine

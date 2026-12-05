-- The About page with less clutter (the owner, 2026-12-04).
--
-- What must hold:
--   1. Headings read in Title Case: Discord, Report a Bug, Thank You,
--      Blackthornes Addons.
--   2. The Ctrl+C help is the Discord box's hover, not a line under it.
--   3. What each sister addon does is its hover, not a second line.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("about")

local ns = env.Load({ ui = true })
local About = ns.About

-- Every label the column draws, kept as it is made.
local labels = {}
local makeLabel = ns.Theme.CreateLabel
ns.Theme.CreateLabel = function(...)
    local label = makeLabel(...)
    labels[#labels + 1] = label
    return label
end
local ok, holder = pcall(About.Info, About, CreateFrame("Frame"), 300)
ns.Theme.CreateLabel = makeLabel
suite.check("the Info column builds", ok, holder)
local words = ok and holder.words or ""
suite.check("headings in Title Case", words:find("Report a Bug", 1, true) and words:find("Thank You", 1, true)
    and words:find("Blackthornes Addons", 1, true) and not words:find("REPORT A BUG", 1, true), words)

local drawn = {}
for _, label in ipairs(labels) do
    local text = label:GetText()
    if text then drawn[text] = label end
end
suite.check("the walk finds the labels", drawn["Discord"] ~= nil)
suite.check("no Ctrl+C line under the box",
    drawn["Click the box, then press Ctrl+C to copy the link."] == nil)
local sisterLine = false
for _, entry in ipairs(ns.SisterNote and ns.SisterNote.ADDONS or {}) do
    if entry.adds and drawn[entry.adds] then sisterLine = true end
end
suite.check("no second line under each addon", not sisterLine)

suite.done()

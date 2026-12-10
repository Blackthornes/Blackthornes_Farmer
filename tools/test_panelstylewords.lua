-- The Panel Style menu's words (Settings > Panels, Layout): Blackthornes
-- or Transparent (the owner, 2026-12-10). "Quest List" was confusing and
-- came back once after a rename, so this guards it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("panelstylewords")
local check = suite.check

local ns = env.Load({ ui = true })
local names = ns.PanelStyle.Names()
check("two styles", #names == 2)
check("the first is Blackthornes", names[1] == "Blackthornes")
check("the second is Transparent", names[2] == "Transparent")

local f = io.open(lfs_cwd .. "/UI/Settings.lua", "r")
local source = f:read("*a")
f:close()
check("the Settings menu reads the names from Panel Style", source:find("ns.PanelStyle.Names()", 1, true) ~= nil)
check("no \"Quest List\" in the menu", source:find('L["Quest List"]', 1, true) == nil)

for _, lang in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local lf = io.open(lfs_cwd .. "/Locale/" .. lang .. ".lua", "r")
    local text = lf:read("*a")
    lf:close()
    check(lang .. " has Transparent", text:find('L["Transparent"] = "', 1, true) ~= nil)
end

suite.done()

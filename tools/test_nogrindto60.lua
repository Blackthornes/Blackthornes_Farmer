-- Grind to 60 taken out again (the owner, 2026-12-01: FINISH on the Zone
-- Board does the same job).
--
-- What must hold:
--   1. Its files are gone from the TOC and the addon loads without them:
--      no ns.GrindPlan, no Grind to 60 rows on Settings.
--   2. The Zone Board has FINISH and BEST only. A save left on the old tab
--      (zoneBoardTab = "grind") opens on FINISH, and the board still draws,
--      scrolls and runs Take Me There.
--   3. "/farm zone grind" does nothing it used to: it never sets the tab.
--   4. Its saved keys are left in the save untouched, and Restore Defaults
--      does not list them.
--   5. Its words are out of every language file.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("nogrindto60")
local check = suite.check

local function Read(path)
    local file = io.open(lfs_cwd .. "/" .. path, "rb")
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

-- 1.
local toc = Read("Blackthornes_Farmer.toc") or ""
check("the TOC lists no Grind to 60 files", not toc:find("GrindPlan", 1, true))
check("its files are gone", Read("Logic/GrindPlan.lua") == nil and Read("UI/GrindPlanView.lua") == nil)

local ns = env.Load({ ui = true })
local L = ns.L
check("no GrindPlan module", rawget(ns, "GrindPlan") == nil)

-- A save from before, with every Grind to 60 key still in it.
ns.db.grindPlan, ns.db.grindPlanOrder = true, "zone"
ns.db.grindPlanMoveOn, ns.db.grindPlanAsk = false, false
ns.db.grindPlanElites = { ["Test Ogre"] = true }
ns.db.grindPlanKeep = { ["Testwood Vale"] = { ["Test Ogre"] = true } }
ns.db.zoneBoardTab = "grind"

local ZoneBoard, UI, Tracker = ns.ZoneBoard, ns.ZoneBoardUI, ns.Tracker
local ZONE = "Testwood Vale"
env.world.zone = ZONE

ns.DB:RegisterItem({ name = "Wolf Pelt Test", id = 99201, category = "misc",
    sources = { { name = "Test Wolf", zone = ZONE, location = "North Tide", minLevel = 10, maxLevel = 11,
        chance = 10, coords = { 40, 30 }, provenance = "forever" } } })
ns.DB:RegisterItem({ name = "Spider Silk Test", id = 99202, category = "misc",
    sources = { { name = "Test Spider", zone = ZONE, location = "Fenris Isle", minLevel = 12, maxLevel = 13,
        chance = 10, coords = { 60, 70 }, provenance = "forever" } } })

local serial = 0
local function Loot(mob, kills)
    for _ = 1, kills do
        serial = serial + 1
        env.world.target = { name = mob, level = 10, dead = true, guid = "NG-" .. serial }
        env.world.loot = { { name = "12 Copper", money = true } }
        Tracker:OnLoot()
    end
end

ZoneBoard:SetOn(true)
Loot("Test Spider", 8)
Loot("Test Wolf", 4)
ZoneBoard:List(ZONE, true)

-- 2.
check("an old save on the gone tab opens on FINISH", ZoneBoard.Tab() == "finish", ZoneBoard.Tab())
ZoneBoard:SetTab("grind")
check("the gone tab can't be set", ZoneBoard.Tab() == "finish" and ns.db.zoneBoardTab == nil)

local ok, err = pcall(function()
    UI:Build()
    UI:Show()
    UI:Draw()
end)
check("the board builds and draws", ok, err)
local keys = {}
for _, tab in ipairs(UI.tabs.tabs) do keys[#keys + 1] = tab.key end
check("FINISH and BEST only", #keys == 2 and keys[1] == "finish" and keys[2] == "best", table.concat(keys, ","))

local rows = 0
for _, row in ipairs(UI.rows) do
    if row:IsShown() and row.data then rows = rows + 1 end
end
check("FINISH shows its mobs", rows >= 1, rows)
ok, err = pcall(function() UI:Scroll(1); UI:Scroll(-1); UI:Tick() end)
check("scroll and tick still work", ok, err)
ok, err = pcall(function() UI:Go() end)
check("Take Me There still works", ok, err)
ZoneBoard:StopHunt()
ZoneBoard:SetTab("best")
ok, err = pcall(function() UI:Draw() end)
check("BEST draws", ok and ZoneBoard.Tab() == "best", err)
ZoneBoard:SetTab("finish")

-- 3.
ns.db.zoneBoardTab = nil
ok, err = pcall(ns.commands.zone.fn, "grind on")
check("/farm zone grind runs without an error", ok, err)
check("and never picks the gone tab", ns.db.zoneBoardTab == nil)

-- 4.
check("its saved keys are left as they were", ns.db.grindPlan == true and ns.db.grindPlanOrder == "zone"
    and ns.db.grindPlanMoveOn == false and ns.db.grindPlanAsk == false
    and ns.db.grindPlanElites["Test Ogre"] == true and ns.db.grindPlanKeep[ZONE]["Test Ogre"] == true)
local listed = false
for _, key in ipairs(ns.SettingsUI and ns.SettingsUI.SETTING_KEYS or {}) do
    if key:find("^grindPlan") then listed = true end
end
check("Restore Defaults leaves them out", not listed)

-- 5.
local settings = Read("UI/Settings.lua") or ""
check("no Grind to 60 rows on Settings", not settings:find('L["Grind to 60:"]', 1, true)
    and not settings:find('L["GRIND TO 60"]', 1, true))
for _, lang in ipairs({ "deDE", "esES", "frFR", "ruRU", "zhCN" }) do
    local text = Read("Locale/" .. lang .. ".lua") or ""
    check(lang .. " has no Grind to 60 words", not text:find('L["GRIND TO 60"]', 1, true)
        and not text:find('L["Grind to 60:"]', 1, true) and not text:find('L["Grind Order:"]', 1, true))
end

-- 6. The Level Up view (the owner, 2026-12-05) may live in the Grind tab,
-- but it never reads or writes the old keys.
check("the Level Up view is there", ns.LevelUp ~= nil and ns.LevelUpView ~= nil)
for _, path in ipairs({ "Logic/LevelUp.lua", "UI/LevelUpView.lua", "UI/LevelUpMini.lua", "UI/LevelUpSkipped.lua" }) do
    local text = Read(path) or ""
    local code = text:gsub("%-%-[^\n]*", "")
    check(path .. " uses none of the old keys", not code:find("grindTo60", 1, true)
        and not code:find("grindPlan", 1, true) and not code:find("grindElites", 1, true))
end

suite.done()

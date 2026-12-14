-- A goal's count moving redraws only the search's Goal buttons (bug pass,
-- 2026-12-14).
--
-- With the Search tab showing, each loot of a goal item ran the whole
-- search again: every corpse moves what the search is kept on
-- (Harvest.changes), so GoalsUI:RedrawSearch's full Render walked all the
-- data, over 100 ms a loot with a big save. Now a count that moves draws
-- the rows on screen again from the results they hold; the search runs
-- again only when something else made it stale.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("goalsearchredraw")

local ns = env.Load({ ui = true })
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local clock = 1000
_G.GetTime = function() return clock end
local have = 3
_G.GetItemCount = function() return have end

ns.DB:RegisterItem({ name = "Redraw Cloth", id = 990101, category = "Cloth", sources = {
    { name = "Redraw Bandit", zone = "Westfall", minLevel = 12, maxLevel = 14, chance = 30, provenance = "forever" },
} })

local UI, Goals, Search = ns.UI, ns.Goals, ns.Search
UI:Search("redraw cloth")
suite.check("the Search tab shows", UI.frame:IsShown() and UI.tab == "search")

Goals.quietUntil, Goals.awayUntil = 0, 0
local goal = Goals:Set("Redraw Cloth", 40)
suite.check("a goal for the item", goal ~= nil)

local function GoalButton()
    for _, row in ipairs(UI.list.rows or {}) do
        if row:IsShown() and row.data and row.data.type == "item"
            and row.data.item and row.data.item.name == "Redraw Cloth" then
            return row.goal.label:GetText()
        end
    end
end

local runs = 0
local run = Search.Run
Search.Run = function(...) runs = runs + 1 return run(...) end

for loot = 1, 3 do
    -- A corpse looted, past the found items' wait: what the search is kept
    -- on moved, and the bags hold one more.
    clock = clock + Search.FOUND_GAP + 1
    ns.Harvest.changes = (ns.Harvest.changes or 0) + 1
    have = have + 1
    Goals:Update()
    suite.check(("loot %d runs no search"):format(loot), runs == 0, runs)
    suite.check(("loot %d: the Goal button reads the count"):format(loot),
        GoalButton() == ("%d/40"):format(have), tostring(GoalButton()))
end

-- Out of sight, a count that moves marks the list stale; it is drawn in
-- full when the Search tab shows again.
UI:ShowTab("rankings")
clock = clock + Search.FOUND_GAP + 1
have = have + 1
Goals:Update()
suite.check("behind another tab, marked stale", UI.searchStale == true)
UI:ShowTab("search")
suite.check("shown again, drawn in full", UI.searchStale == nil and runs > 0, runs)
suite.check("with the count", GoalButton() == ("%d/40"):format(have), tostring(GoalButton()))

Search.Run = run
suite.done()

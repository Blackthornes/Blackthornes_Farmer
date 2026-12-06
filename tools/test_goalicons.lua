-- A goal from Tradeskills' Gather tab shows its own icon (2026-12-06, the
-- owner's screenshot): Rune Thread, Silken Thread, Fine Thread and Empty
-- Vial showed the question mark. They are vendor items this addon never
-- looted and its data never lists, so the icon was asked by name and the
-- name led nowhere. Tradeskills knows the item ID and hands it over; the
-- goal keeps it as `id`, and the icon and count come from it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("goalicons")

local ns = env.Load({ ui = true })
local Goals, GoalsUI = ns.Goals, ns.GoalsUI

local RUNE_THREAD, ICON = 14341, 132912
local counted
_G.C_Item = {
    GetItemCount = function(item) counted = item return 0 end,
    GetItemInfoInstant = function() return nil end,
    GetItemNameByID = function() return nil end,
    GetItemIconByID = function(id) return id == RUNE_THREAD and ICON or nil end,
}

suite.check("the data has no Rune Thread", ns.DB:GetItem("Rune Thread") == nil)

local goal = Goals:Set("Rune Thread", 5, RUNE_THREAD)
suite.check("the goal is made", goal and goal.item == "Rune Thread")
suite.check("it keeps the item ID", goal and goal.id == RUNE_THREAD)
suite.check("its count is asked by the ID", counted == RUNE_THREAD, tostring(counted))
suite.check("its card shows the item's own icon",
    GoalsUI.IconOf(goal.item, goal.id) == ICON, tostring(GoalsUI.IconOf(goal.item, goal.id)))

-- Set by name alone, as "/farm goal" does: still made, the question mark
-- only while nothing knows the item.
Goals:Remove("Rune Thread")
local plain = Goals:Set("Rune Thread", 5)
suite.check("a goal by name alone still works", plain and plain.id == nil)

counted = nil
Goals:Remove("Rune Thread")
Goals:Set("Rune Thread", 5, RUNE_THREAD)
Goals:Update(true)
suite.check("later counts ask by the ID too", counted == RUNE_THREAD, tostring(counted))

suite.done()

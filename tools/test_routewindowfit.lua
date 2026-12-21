-- The route window's gems and words never sit on each other (the owner's
-- screenshot, 2026-12-21: the close, fold and lock gems covered the first
-- stop's "Go here next", and the words were cut short).
--
-- What must hold, in the glass look and the house frame:
--   1. The first stop's row starts below the close gem.
--   2. The status column is wide enough for every status word it shows.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("routewindowfit")
local check = suite.check

local glass = (arg and arg[1]) ~= "house"
local ns = env.Load({ ui = true, glass = glass })
local L, Theme = ns.L, ns.Theme
local RouteWindow, GatherRoute = ns.RouteWindow, ns.GatherRoute

local stops = {
    { n = 1, next = true, yards = 55, spot = { node = "Silver Vein", kind = "ore" } },
    { n = 2, yards = 103, spot = { node = "Tin Vein", kind = "ore" } },
    { n = 3, yards = 124, spot = { node = "Tin Vein", kind = "ore" } },
    { n = 4, yards = 248, spot = { node = "Tin Vein", kind = "ore" } },
}
local plan = { zone = "Badlands", stops = stops, nextStop = stops[1] }
local realRunning, realPlan, realStatus = GatherRoute.Running, GatherRoute.Plan, GatherRoute.Status
GatherRoute.Running = function() return true end
GatherRoute.Plan = function() return plan end
GatherRoute.Status = function(stop)
    if stop.next then return L["Go here next"], "accentHi" end
    return L["Should be up"], "good"
end
GatherRoute.page = "ore"
RouteWindow:SetOn(true)
RouteWindow.key = nil
RouteWindow:Refresh()
local frame = RouteWindow.frame
check("the window shows", frame ~= nil and frame:IsShown())

local function Y(region) local p = rawget(region, "_point"); return p and p[#p] end
local close = RouteWindow.trim and rawget(RouteWindow.trim, "closeButton")
check("it has a close gem", close ~= nil)
local cy = close and Y(close) or 0
local gemBottom = -cy + (close and close:GetHeight() or 0) / 2
local row = RouteWindow.rows[1]
check("the first row is drawn", row:IsShown())
check("the first row starts below the gems", type(Y(row)) == "number" and -Y(row) >= gemBottom)
local widest = math.max(Theme.TextWidth("small", L["Go here next"]), Theme.TextWidth("small", L["Should be up"]))
check("the status words fit", (row.status:GetWidth() or 0) >= widest)

GatherRoute.Running, GatherRoute.Plan, GatherRoute.Status = realRunning, realPlan, realStatus
RouteWindow:Refresh()
RouteWindow:SetOn(false)
GatherRoute.page = nil
suite.done()

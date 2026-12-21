-- The Grind tab's column headings stay hidden under a view that covers the
-- list. Going from Rares, Treasures, Lockboxes or Grind to 60 straight to
-- Ore, Herbs or Leather with Route Mode on put the list's "MOB" heading
-- back on top of "Gather Route:" (found 2026-12-21): the view going away
-- laid the headings out again after the route had hidden them.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("routeheadings")
local check = suite.check

local ns = env.Load({ ui = true })
local Grinding, GrindingUI, GatherRoute = ns.Grinding, ns.GrindingUI, ns.GatherRoute

ns.UI:ShowTab("grind")
check("the Grind tab is built", GrindingUI.headings ~= nil and GrindingUI.view ~= nil)

local function AnyHeadingShown()
    for key, label in pairs(GrindingUI.headings) do
        if label:IsShown() then return key end
    end
    local buttons = GrindingUI.sorter and GrindingUI.sorter.buttons or {}
    for key, button in pairs(buttons) do
        if button:IsShown() then return "sort " .. key end
    end
    return nil
end

GatherRoute:SetOn(true)
GatherRoute:SetRouteMode("ore", true)

for _, from in ipairs({ "rares", "treasures", "lockbox", "levelup", "herbs", "mobs" }) do
    Grinding:SetGives(from ~= "mobs" and from or nil)
    GrindingUI:Render()
    Grinding:SetGives("ore")
    GrindingUI:Render()
    check("route from " .. tostring(from) .. " shows", GrindingUI.Layout() == "route" and GrindingUI.routeShown)
    local shown = AnyHeadingShown()
    check("no list heading over the route, from " .. tostring(from), shown == nil, tostring(shown))
    GrindingUI:PlaceHeadings()
    check("laying out again keeps them hidden, from " .. tostring(from), AnyHeadingShown() == nil)
end

-- Back to a plain list: its headings come back.
Grinding:SetGives("rares")
GrindingUI:Render()
Grinding:SetGives(nil)
GrindingUI:Render()
check("the mob list's headings come back", GrindingUI.headings.mob:IsShown())

GatherRoute:SetRouteMode("ore", false)
Grinding:SetGives(nil)
suite.done()

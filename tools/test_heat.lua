-- The kill heat map (a test feature, 2026-10-17).
--
-- What must hold:
--   1. Off by default, and nothing is recorded while both switches are off.
--   2. A kill adds one to its map cell for its mob; a spot the client will
--      not give adds nothing, and the kill still counts.
--   3. The save stays small: cell and mob caps.
--   4. Hidden mobs are left out, and one mob can be picked.
--   5. /farm heat turns it on and off and forgets only on "clear confirm".
--   6. The Settings rows exist.
--   7. Show on Map: a mob or an item from the search aims the glow, an
--      item's mobs weighted by your own drop rate; the map opens where the
--      glow is; the same row again, or the card's button, stops tracking.
--   8. The maps glow only while a mob or an item is tracked, and the glow's
--      outer edge has an outline that closes round it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("heat")

local ns = env.Load({ ui = true })
env.Enable(ns)

local Heat = ns.Heat

-- 1.
suite.check("world map is off by default", ns.db.heatWorld == false)
suite.check("minimap is off by default", ns.db.heatMinimap == false)
suite.check("nothing is asking for it", not Heat.Recording())

local where = { 1411, 0.5, 0.5 }
ns.Harvest.PlayerMapPosition = function()
    if where then return where[1], where[2], where[3] end
end

Heat:Kill("Plainstrider")
suite.check("nothing recorded while off", select(3, Heat:Summary()) == 0)

-- 2.
Heat:SetWorld(true)
Heat:Kill("Plainstrider")
Heat:Kill("Plainstrider")
local list, most = Heat:Cells(1411)
suite.check("two kills share a cell", #list == 1 and most == 2)
suite.check("the cell is the middle of the map", list[1].cell == Heat.CellOf(0.5, 0.5))

where = nil
Heat:Kill("Plainstrider")
suite.check("an unreadable spot adds nothing", select(3, Heat:Summary()) == 1)

suite.check("cell maths keeps to the edges", Heat.CellOf(-1, 2) == 99 * 100 and Heat.CellOf(1, 1) == 9999)
local cx, cy = Heat.CellCentre(Heat.CellOf(0.255, 0.755))
suite.check("a cell's middle is inside it", math.abs(cx - 0.255) < 0.01 and math.abs(cy - 0.755) < 0.01)

-- 3.
for i = 0, Heat.MAX_CELLS + 20 do
    Heat:Note(1, (i % 100) / 100 + 0.001, math.floor(i / 100) / 100 + 0.001, "Boar")
end
local _, _, cells = Heat:Summary()
suite.check("a mob keeps at most MAX_CELLS cells", cells <= 1 + Heat.MAX_CELLS)
suite.check("a full mob still counts a cell it has", Heat:Note(1, 0.001, 0.001, "Boar"))
suite.check("but not a new one", not Heat:Note(1, 0.999, 0.999, "Boar"))
for i = 1, Heat.MAX_MOBS + 5 do Heat:Note(2, 0.5, 0.5, "Mob" .. i) end
local _, lines = Heat:Summary()
suite.check("a map keeps at most MAX_MOBS mobs", lines <= 2 + Heat.MAX_MOBS)
suite.check("bad input is refused", not Heat:Note("x", 0.5, 0.5, "A") and not Heat:Note(1, 0.5, 0.5, ""))

-- 4.
Heat:Clear()
Heat:Note(7, 0.1, 0.1, "Wolf")
Heat:Note(7, 0.9, 0.9, "Bear")
suite.check("all mobs shows both", #Heat:Cells(7) == 2)
Heat:SetMob("Wolf")
suite.check("one mob shows only its own", #Heat:Cells(7) == 1)
Heat:SetMob("")
suite.check("empty name means every mob", Heat:Mob() == nil)
ns.DB:Hide("source", "Bear")
suite.check("a hidden mob is left out", #Heat:Cells(7) == 1)

-- 5.
ns.HandleSlash("heat off")
suite.check("/farm heat off", not Heat.WorldOn() and not Heat.MinimapOn())
ns.HandleSlash("heat minimap on")
suite.check("/farm heat minimap on", Heat.MinimapOn() and not Heat.WorldOn())
ns.HandleSlash("heat strength most")
suite.check("/farm heat strength most", Heat:Level() == 3)
ns.HandleSlash("heat mob Wolf")
suite.check("/farm heat mob", Heat:Mob() == "Wolf")
ns.HandleSlash("heat mob all")
suite.check("/farm heat mob all", Heat:Mob() == nil)
ns.HandleSlash("heat clear")
suite.check("clear alone forgets nothing", select(3, Heat:Summary()) > 0)
ns.HandleSlash("heat clear confirm")
suite.check("clear confirm forgets", select(3, Heat:Summary()) == 0)

-- 7.
Heat:SetWorld(true)
ns.DB:Unhide("source", "Bear")
Heat:Note(7, 0.1, 0.1, "Wolf")
Heat:Note(7, 0.1, 0.1, "Wolf")
Heat:Note(7, 0.9, 0.9, "Bear")
Heat:Note(8, 0.5, 0.5, "Bear")
local keptRecords = ns.Harvest.records
ns.Harvest.records = {
    ["Wolf|Mulgore|"] = { mob = "Wolf", zone = "Mulgore", corpses = 10, items = {
        ["Wolf Fang"] = { name = "Wolf Fang", id = 900, count = 5, corpses = 5 },
    } },
    ["Bear|Mulgore|"] = { mob = "Bear", zone = "Mulgore", corpses = 10, items = {
        ["Wolf Fang"] = { name = "Wolf Fang", id = 900, count = 1, corpses = 1 },
    } },
    ["Boar|Mulgore|"] = { mob = "Boar", zone = "Mulgore", corpses = 10, items = {} },
}

local mobs = Heat:ItemMobs("Wolf Fang")
suite.check("an item's mobs, likeliest first", #mobs == 2 and mobs[1].mob == "Wolf"
    and math.abs(mobs[1].chance - 0.5) < 1e-9 and math.abs(mobs[2].chance - 0.1) < 1e-9)
suite.check("a mob with spots has them", Heat:HasSpots("Wolf") and not Heat:HasSpots("Boar"))
suite.check("an item with a spotted mob has spots", Heat:ItemHasSpots("Wolf Fang")
    and not Heat:ItemHasSpots("Nothing"))

local opened
_G.OpenWorldMap = function(mapID) opened = mapID end
suite.check("Map on an item aims the glow", Heat:ShowOnMap("item", "Wolf Fang")
    and Heat:Item() == "Wolf Fang" and Heat:Mob() == nil)
local itemCells = Heat:Cells(7)
local wolfCell, bearCell
for _, entry in ipairs(itemCells) do
    if entry.cell == Heat.CellOf(0.1, 0.1) then wolfCell = entry.count end
    if entry.cell == Heat.CellOf(0.9, 0.9) then bearCell = entry.count end
end
suite.check("an item's glow is weighted by drop rate", wolfCell == 2 and math.abs(bearCell - 0.2) < 1e-9)
suite.check("the map opens where the glow is most", opened == 7)
suite.check("nothing new is saved for an item", ns.db.heatMob == nil)

local shows = ns.HeatUI.CardText()
suite.check("the card says what it shows", shows.name == "Wolf Fang" and shows.item)
suite.check("the card lists the mobs with their rate", shows.rows[1].mob == "Wolf"
    and shows.rows[1].rate == "50% a kill" and shows.rows[2].mob == "Bear" and shows.rows[2].rate == "10% a kill")

suite.check("the same row again shows all", not Heat:ShowOnMap("item", "Wolf Fang") and Heat:Item() == nil)

opened = nil
suite.check("Map on a mob picks the mob", Heat:ShowOnMap("mob", "Bear") and Heat:Mob() == "Bear")
suite.check("a mob's map is where it was killed most", opened == 7 or opened == 8)
local mobShows = ns.HeatUI.CardText()
suite.check("a mob's card has no rate lines", #mobShows.rows == 0 and not mobShows.item)
Heat:ShowAll()
suite.check("Stop Tracking goes back to every mob", Heat:Mob() == nil and Heat:Item() == nil
    and Heat:TargetKey() == "all")

ns.DB:Hide("source", "Bear")
suite.check("a hidden mob is left out of an item", #Heat:ItemMobs("Wolf Fang") == 1)
ns.DB:Unhide("source", "Bear")

local inFight = _G.InCombatLockdown
_G.InCombatLockdown = function() return true end
opened = nil
Heat:ShowOnMap("mob", "Wolf")
suite.check("the map is not opened in a fight", opened == nil and Heat:Mob() == "Wolf")
_G.InCombatLockdown = inFight
Heat:ShowAll()

-- The search's Map button.
suite.check("a mob row gets a Map button", ns.UI.MapTarget({ type = "source",
    source = { name = "Wolf", kind = "mob" } }) == "mob")
suite.check("a node row does not", ns.UI.MapTarget({ type = "source",
    source = { name = "Copper Vein", kind = "mining" } }) == nil)
suite.check("an item row does", ns.UI.MapTarget({ type = "item", item = { name = "Wolf Fang" } }) == "item")
suite.check("world drops do not", ns.UI.MapTarget({ type = "item",
    item = { name = "World drops", worldDrops = true } }) == nil)
-- Drawn in a real search: the mob rows get the button in a slot of its own.
local mobName
for _, source in ipairs(ns.DB:GetItem("Wool Cloth").sources) do
    if (source.kind or "mob") == "mob" and source.name then mobName = source.name break end
end
Heat:Note(9, 0.3, 0.3, mobName)
local searched = pcall(function() ns.UI:Search("wool cloth") end)
suite.check("a search with the heat map on draws", searched)
suite.check("the Map slot opens up", ns.UI.columns.map.w > 0)
local shownMob, shownItem
for index = 1, #ns.UI.list.rows do
    local r = ns.UI.list.rows[index]
    if r:IsShown() and r.data and r.map:IsShown() then
        if r.data.type == "source" then shownMob = true end
        if r.data.type == "item" then shownItem = true end
    end
end
suite.check("mob rows and the item heading show Map", shownMob and shownItem)
Heat:SetWorld(false)
ns.UI:Search("wool cloth")
local anyMap = false
for index = 1, #ns.UI.list.rows do
    local r = ns.UI.list.rows[index]
    if r:IsShown() and r.map:IsShown() then anyMap = true end
end
suite.check("no Map buttons with the heat map off", not anyMap and ns.UI.columns.map.w == 0)
suite.check("no Map button while the heat map is off", ns.UI.MapTarget({ type = "source",
    source = { name = "Wolf", kind = "mob" } }) == nil)
ns.Harvest.records = keptRecords

-- Drawing never fails, in a fight or out.
local ok = pcall(function() ns.HeatUI:Refresh() end)
suite.check("drawing does not raise", ok)

-- 8. The shape (Painted Wash, 2026-12-15): the cells joined, corners round,
-- never grown past the cells, in three steps, its edge one closed line.
local HeatUI = ns.HeatUI
local CW, CH = 45, 28
local function C(x, y) return y * Heat.GRID + x end
local function Fills(shape, step, kind)
    local n = 0
    for _, fill in ipairs(shape.fills) do
        if fill.step == step and (not kind or fill.kind == kind) then n = n + 1 end
    end
    return n
end
local function Area(shape, step)
    local area = 0
    for _, fill in ipairs(shape.fills) do
        if fill.step == step and fill.kind ~= "fade" and fill.kind ~= "soft" then
            local box = (fill.x2 - fill.x1) * (fill.y2 - fill.y1)
            if fill.kind == "rect" then area = area + box
            elseif fill.kind == "corner" then area = area + box * math.pi / 4
            else area = area + box * (1 - math.pi / 4) end
        end
    end
    return area
end
-- Every end of the edge meets exactly one other: the line closes.
local function Closes(shape, busy)
    local ends = {}
    local function Mark(x, y)
        local k = ("%.3f,%.3f"):format(x, y)
        ends[k] = (ends[k] or 0) + 1
    end
    for _, stroke in ipairs(shape.strokes) do
        if (stroke.busy == true) == (busy == true) then
            if stroke.kind == "seg" then
                Mark(stroke.x1, stroke.y1)
                Mark(stroke.x2, stroke.y2)
            else
                Mark(stroke.cx + math.cos(stroke.a1) * stroke.rx, stroke.cy + math.sin(stroke.a1) * stroke.ry)
                Mark(stroke.cx + math.cos(stroke.a2) * stroke.rx, stroke.cy + math.sin(stroke.a2) * stroke.ry)
            end
        end
    end
    local any = false
    for _, n in pairs(ends) do
        any = true
        if n ~= 2 then return false end
    end
    return any
end
local function Count(shape, kind, busy)
    local n = 0
    for _, stroke in ipairs(shape.strokes) do
        if stroke.kind == kind and (stroke.busy == true) == (busy == true) then n = n + 1 end
    end
    return n
end

local one = HeatUI.Shape({ { cell = C(50, 50), count = 5 } }, 5, CW, CH)
suite.check("one cell: a round-cornered box, four corners", Fills(one, 1, "corner") == 4
    and Fills(one, 1, "fillet") == 0)
suite.check("a lone cell takes the middle step", Fills(one, 2) == Fills(one, 1) and Fills(one, 3) == 0)
local RX, RY = HeatUI.LONE * CW, HeatUI.LONE * CH
suite.check("its pieces cover the cell less the corners, never twice",
    math.abs(Area(one, 1) - (CW * CH - 4 * RX * RY * (1 - math.pi / 4))) < 0.01, Area(one, 1))
suite.check("a lone cell rounds to a full oval with round corners", (function()
    for _, stroke in ipairs(one.strokes) do
        if stroke.kind == "arc" and (math.abs(stroke.rx - RX) > 1e-6 or math.abs(stroke.ry - RY) > 1e-6) then
            return false
        end
    end
    return true
end)())
suite.check("one cell's edge: four round corners joined by short sides", Count(one, "seg") == 4 and Count(one, "arc") == 4)
suite.check("the edge closes round it", Closes(one))
suite.check("a lone cell has no pale edge", Count(one, "seg", true) + Count(one, "arc", true) == 0)
local inside = true
for _, stroke in ipairs(one.strokes) do
    local xs = stroke.kind == "seg" and { stroke.x1, stroke.x2 } or { stroke.cx - stroke.rx, stroke.cx + stroke.rx }
    local ys = stroke.kind == "seg" and { stroke.y1, stroke.y2 } or { stroke.cy - stroke.ry, stroke.cy + stroke.ry }
    for _, x in ipairs(xs) do if x < 50 * CW - 1e-6 or x > 51 * CW + 1e-6 then inside = false end end
    for _, y in ipairs(ys) do if y < 50 * CH - 1e-6 or y > 51 * CH + 1e-6 then inside = false end end
end
suite.check("the edge is never grown past the cell", inside)

local pair = HeatUI.Shape({ { cell = C(10, 10), count = 2 }, { cell = C(11, 10), count = 2 } }, 2, CW, CH)
suite.check("two cells side by side: one straight line along top and bottom, round ends",
    Count(pair, "seg") == 2 and Count(pair, "arc") == 4 and Closes(pair))
suite.check("and joined, with no corner between them", Fills(pair, 1, "corner") == 4)

local ell = HeatUI.Shape({ { cell = C(20, 20), count = 1 }, { cell = C(21, 20), count = 1 },
    { cell = C(20, 21), count = 1 } }, 9, CW, CH)
suite.check("an L shape turns in once, round", Fills(ell, 1, "fillet") == 1
    and Count(ell, "arc") == 6 and Closes(ell))
local concave = 0
for _, stroke in ipairs(ell.strokes) do
    if stroke.kind == "arc" and not stroke.convex then concave = concave + 1 end
end
suite.check("its inner corner curves the other way", concave == 1)
suite.check("few kills are the faint step only", Fills(ell, 2) == 0 and Fills(ell, 3) == 0)

local kiss = HeatUI.Shape({ { cell = C(30, 30), count = 1 }, { cell = C(31, 31), count = 1 } }, 1, CW, CH)
suite.check("cells touching at a corner stay two round boxes", Fills(kiss, 1, "fillet") == 0
    and Fills(kiss, 1, "corner") == 8 and Closes(kiss))

local camp = HeatUI.Shape({
    { cell = C(50, 50), count = 17 }, { cell = C(51, 50), count = 6 }, { cell = C(50, 51), count = 4 },
    { cell = C(49, 50), count = 2 }, { cell = C(51, 51), count = 3 }, { cell = C(52, 51), count = 1 },
    { cell = C(49, 51), count = 1 }, { cell = C(51, 49), count = 1 },
}, 17, CW, CH)
suite.check("a camp: the busiest cell gets its own pale edge", Count(camp, "arc", true) == 4)
suite.check("its pale edge sits inside the pooled gold, so it never doubles the edge",
    HeatUI.STROKES.busy.out - HeatUI.INSET * 28 < HeatUI.STROKES.band3.out)
suite.check("and the deepest wash stops at it", (function()
    for _, fill in ipairs(camp.fills) do
        if fill.step == 3 and (fill.y1 < 50 * CH + HeatUI.INSET * CH - 1e-6
            or fill.x1 < 50 * CW + HeatUI.INSET * CH - 1e-6) then
            return false
        end
    end
    return true
end)())
local fades = Fills(camp, 2, "fade")
suite.check("the middle step fades out where it meets the faint one", fades > 0)
suite.check("and the deepest step is one round shape", Fills(camp, 3, "corner") == 4
    and Fills(camp, 3) >= 4 and Fills(camp, 3) <= 7, Fills(camp, 3))
suite.check("cells at 30% or more take the middle step", Fills(camp, 2) > Fills(camp, 3))
suite.check("the camp's edge closes", Closes(camp))

local edge = HeatUI.Shape({ { cell = 0, count = 1 } }, 1, CW, CH)
suite.check("a corner cell stays on the map", (function()
    for _, fill in ipairs(edge.fills) do
        if fill.x1 < 0 or fill.y1 < 0 then return false end
    end
    return true
end)())
suite.check("no cells, no shape", #HeatUI.Shape({}, 0, CW, CH).fills == 0
    and #HeatUI.Shape({}, 0, CW, CH).strokes == 0)

-- The steps, drawn one over another, add up to each step's own colour.
local colours = HeatUI.StepColours(2)
local function Over(base, c) return base * (1 - c[4]) + c[1] * c[4] end
local function Alone(step)
    local Theme = ns.Theme
    local dark = HeatUI.DARK_SHARE * step
    local pr = Theme.Unpack("panel")
    local gr = Theme.Unpack("accent")
    return (0.5 * (1 - dark) + pr * dark) * (1 - step) + gr * step
end
local laid = Over(Over(Over(0.5, colours[1]), colours[2]), colours[3])
suite.check("the busiest step over the others is the 0.48 wash", math.abs(laid - Alone(0.48)) < 0.002, laid)
suite.check("the middle step is the 0.28 wash", math.abs(Over(Over(0.5, colours[1]), colours[2]) - Alone(0.28)) < 0.002)
suite.check("a stronger setting washes deeper", HeatUI.StepColours(3)[1][4] > colours[1][4]
    and HeatUI.StepColours(1)[1][4] < colours[1][4])

-- Lines fit under the cap, fewer pieces to a corner first.
local lines = HeatUI.Lines(camp, 4000)
local styles = {}
for _, spec in ipairs(lines) do styles[spec.style] = (styles[spec.style] or 0) + 1 end
suite.check("the camp draws its rim, its pooled gold, its edge and the pale edge",
    styles.halo1 and styles.halo2 and styles.band1 and styles.band3 and styles.edge and styles.busy)
local tight = HeatUI.Lines(camp, 60)
suite.check("a map with too many edges draws fewer, never past the cap", #tight <= 60 and #tight > 0)

local keptView = ns.MapMarkers.WorldView
local worldCanvas = CreateFrame("Frame")
worldCanvas:SetFrameLevel(5)
ns.MapMarkers.WorldView = function()
    return { mapID = 9, width = 1000, height = 700, canvas = worldCanvas }
end
Heat:SetWorld(true)
Heat:ShowAll()
ns.HeatUI:Refresh()
suite.check("nothing tracked, no glow on the map", ns.HeatUI.job == nil
    and (not ns.HeatUI.world or ns.HeatUI.world.used == 0))
Heat:SetMob(mobName)
ns.HeatUI:Refresh()
for _ = 1, 20 do ns.HeatUI:Slice() end
suite.check("tracking a mob, the map glows", ns.HeatUI.world and ns.HeatUI.world.used > 0)
suite.check("and its edge is outlined", (ns.HeatUI.world.edgesUsed or 0) > 0)
-- The lines keep their width at any zoom: a zoom places them again at the
-- new scale, and nothing else.
do
    local world = ns.HeatUI.world
    local widths = {}
    for _, line in ipairs(world.edges) do
        line.SetThickness = function(_, w) widths[#widths + 1] = w end
    end
    local placedPieces = 0
    for _, piece in ipairs(world.pieces) do
        piece.SetPoint = function() placedPieces = placedPieces + 1 end
    end
    world.frame.GetEffectiveScale = function() return 2 end
    ns.HeatUI:DrawWorld()
    for _ = 1, 40 do ns.HeatUI:Slice() end
    local dark = HeatUI.STROKES.halo1.width * 768 / (2160 * 2)
    suite.check("a zoom places the lines again at the new width", widths[1]
        and math.abs(widths[1] - dark) < 1e-6, widths[1])
    suite.check("and leaves the wash where it was", placedPieces == 0)
    world.frame.GetEffectiveScale = nil
    ns.HeatUI:DrawWorld()
    for _ = 1, 40 do ns.HeatUI:Slice() end
end
-- The map's art is a frame one level over the canvas: a glow at the
-- canvas's own level was drawn under it and never showed.
suite.check("the glow sits over the map's art",
    ns.HeatUI.world.frame:GetFrameLevel() >= worldCanvas:GetFrameLevel() + 2)
suite.check("and under the node markers",
    ns.MapMarkers.WORLD_ABOVE > ns.HeatUI.WORLD_ABOVE
    and ns.MapMarkers.MINIMAP_ABOVE > ns.HeatUI.MINIMAP_ABOVE)
-- On a zone map the explored parts are pins over the art (the glow showed
-- on Kalimdor, not Ashenvale, 2026-10-18): the glow goes over them too.
local keptMap = _G.WorldMapFrame
local explored = CreateFrame("Frame")
explored:SetFrameLevel(9)
_G.WorldMapFrame = {
    -- As the game's pin pools give them: pairs over the active pins.
    EnumeratePinsByTemplate = function(_, template)
        if template ~= "MapExplorationPinTemplate" then return pairs({}) end
        return pairs({ [explored] = true })
    end,
}
Heat.version = Heat.version + 1
ns.HeatUI:Refresh()
local glowLevel = ns.HeatUI.world.frame:GetFrameLevel()
suite.check("the glow sits over a zone's explored parts", glowLevel > explored:GetFrameLevel(), glowLevel)
suite.check("and the node markers over the glow",
    ns.MapMarkers.BaseLevel(worldCanvas) + ns.MapMarkers.WORLD_ABOVE > glowLevel)
_G.WorldMapFrame = {
    GetPinFrameLevelsManager = function()
        return { GetValidFrameLevel = function(_, kind)
            return kind == "PIN_FRAME_LEVEL_MAP_EXPLORATION" and 12 or nil
        end }
    end,
}
suite.check("with no explored pins out yet, the level the map keeps for them counts",
    ns.MapMarkers.BaseLevel(worldCanvas) == 11)
_G.WorldMapFrame = {}
suite.check("a map with neither counts from the canvas", ns.MapMarkers.BaseLevel(worldCanvas) == 5)
_G.WorldMapFrame = keptMap
Heat:ShowAll()
suite.check("stop tracking, the glow goes", ns.HeatUI.world.used == 0
    and ns.HeatUI.world.edgesUsed == 0)
ns.MapMarkers.WorldView = keptView

-- The card says when there is nothing to show yet, and stays inside the map.
Heat:SetMob(mobName)
suite.check("a mob with spots has glow", ns.HeatUI.HasGlow())
Heat:SetMob("Never Killed Here")
suite.check("a mob with no spots has none yet", not ns.HeatUI.HasGlow())
Heat:ShowAll()
ns.db.heatCardX, ns.db.heatCardY = 5000, -50
local okPlace = pcall(function()
    _G.WorldMapFrame = _G.WorldMapFrame or env.Stub()
    Heat:SetMob(mobName)
    ns.HeatUI:UpdateCard()
    ns.HeatUI:PlaceCard()
    ns.HeatUI:KeepCardPlace()
end)
suite.check("placing and dragging the card does not raise", okPlace)
local mapShown = _G.WorldMapFrame.IsShown
_G.WorldMapFrame.IsShown = function() return true end
local okItem = pcall(function()
    Heat.item = { name = "Wolf Fang", mobs = { { mob = "Wolf", chance = 0.5 } }, weights = { Wolf = 1 } }
    ns.HeatUI:UpdateCard()
end)
_G.WorldMapFrame.IsShown = mapShown
suite.check("an item's card draws its mob rows", okItem and ns.HeatUI.card ~= nil
    and #ns.HeatUI.card.rows >= 1)
Heat:ShowAll()
ns.db.heatCardX, ns.db.heatCardY = nil, nil

-- The card starts smaller and wears the house size grip (the owner,
-- 2026-11-18: too big on the small map and no way to size it).
ns.db.heatCardScale = nil
suite.check("the card starts at 70%", ns.HeatUI.CardSize() == 70)
suite.check("the card wears a size grip", ns.HeatUI.card.sizeGrip ~= nil)
ns.db.heatCardScale = 120
suite.check("a dragged size is kept", ns.HeatUI.CardSize() == 120)
ns.db.heatCardScale = 400
suite.check("a size past the grip's reach is held to 150%", ns.HeatUI.CardSize() == 150)
ns.db.heatCardScale = 120
local grip = ns.HeatUI.card.sizeGrip
local okRight = pcall(grip:GetScript("OnMouseDown"), grip, "RightButton")
suite.check("a right-click on the grip puts the card back at 70%", okRight
    and ns.db.heatCardScale == 70)
ns.db.heatCardX, ns.db.heatCardY, ns.db.heatCardScale = 40, 30, 120
local okReset = pcall(ns.SharedWindow.ResetAllSpots)
suite.check("Set Default puts the card back in its corner at 70%", okReset
    and ns.db.heatCardX == nil and ns.db.heatCardY == nil and ns.db.heatCardScale == nil
    and ns.HeatUI.CardSize() == 70)

-- The loot table's Map button, for the mob it shows.
local LTU = ns.LootTableUI
LTU:Build()
LTU.mob = mobName .. "\tSomewhere"
suite.check("the loot table maps a mob by its name", LTU:MapName() == mobName)
LTU:DressMap()
suite.check("the loot table's Map button shows with the heat map on", LTU.mapButton:IsShown())
LTU.mapButton:GetScript("OnClick")(LTU.mapButton, "LeftButton")
suite.check("and tracks that mob", Heat:Mob() == mobName)
LTU.mapButton:GetScript("OnClick")(LTU.mapButton, "LeftButton")
suite.check("a second click stops tracking", Heat:Mob() == nil)
Heat:SetWorld(false)
LTU:DressMap()
suite.check("it hides with the heat map off the world map", not LTU.mapButton:IsShown()
    and LTU:MapName() == nil)
LTU.mob = nil

-- 6.
-- Kill Heat's rows come after the markers' World Map and Minimap.
suite.check("Settings has the controls", env.SettingsControl(ns, "farmer", "map", "World Map:", 2) ~= nil
    and env.SettingsControl(ns, "farmer", "map", "Minimap:", 2) ~= nil
    and env.SettingsControl(ns, "farmer", "map", "Strength:") ~= nil)
ns.SettingsUI:Hide()

-- 7. Kills kept under a map inside the one shown (the owner saw no glow on
-- Ashenvale, 2026-10-18): the game can name a smaller map where you stood.
ns.db.killHeat = {}
Heat.version = Heat.version + 1
local realRect = C_Map.GetMapRectOnMap
C_Map.GetMapRectOnMap = function(inner, outer)
    if inner == 9001 and outer == 1440 then return 0.2, 0.4, 0.5, 0.7 end
    return nil
end
Heat:Note(9001, 0.5, 0.5, "Clattering Crawler")
Heat:SetMob("Clattering Crawler")
local carried = Heat:Cells(1440)
suite.check("a kill on a map inside shows on the zone", #carried == 1
    and carried[1].cell == Heat.CellOf(0.3, 0.6))
local back = Heat:Cells(9001)
suite.check("and still on its own map", #back == 1 and back[1].cell == Heat.CellOf(0.5, 0.5))
Heat:Note(1440, 0.9, 0.9, "Clattering Crawler")
local out = Heat:Cells(9001)
suite.check("a zone kill off the smaller map is left off it", #out == 1)
suite.check("maps that don't hold each other share nothing", #Heat:Cells(1411) == 0)
ns.KeepCheck("heat check", Heat.Check)
local probe = ns.db.lastProbe
local saysMap = false
for _, line in ipairs(probe and probe.lines or {}) do
    if line:find("kept on map 9001", 1, true) then saysMap = true end
end
suite.check("/farm heat check names the map kills are kept on", probe and probe.check == "heat check" and saysMap)
C_Map.GetMapRectOnMap = realRect
Heat:SetMob(nil)

-- 8. Kills kept under the continent, or a map beside the zone, show on the
-- zone too, placed by where each map's corners lie in the world (the owner
-- saw the glow on Kalimdor but not on Ashenvale, 2026-10-18).
ns.db.killHeat = {}
Heat.version = Heat.version + 1
local realWorld, realVector = C_Map.GetWorldPosFromMapPos, _G.CreateVector2D
-- Each map's corners in the world: { north, west } at (0, 0), then at (1, 1).
local corners = {
    [8414] = { 1000, 1000, 0, 0 },     -- the continent
    [8440] = { 600, 600, 400, 400 },   -- a zone on it
    [8441] = { 600, 650, 400, 550 },   -- a strip beside the zone, half on it
    [8999] = { 600, 600, 400, 400 },   -- another continent
}
_G.CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetWorldPosFromMapPos = function(mapID, at)
    local c = corners[mapID]
    if not c then return nil end
    local north = c[1] + (c[3] - c[1]) * at.y
    local west = c[2] + (c[4] - c[2]) * at.x
    return mapID == 8999 and 2 or 1, { GetXY = function() return north, west end }
end
Heat:Note(8414, 0.5, 0.5, "Clattering Crawler")
Heat:SetMob("Clattering Crawler")
local onZone = Heat:Cells(8440)
-- One continent cell is five zone cells wide, so its centre lands a little off.
suite.check("a kill kept on the continent shows on the zone", #onZone == 1
    and onZone[1].cell == Heat.CellOf(Heat.Carry(8414, 8440, Heat.CellCentre(Heat.CellOf(0.5, 0.5))))
    and math.abs(onZone[1].cell - Heat.CellOf(0.5, 0.5)) <= 202)
suite.check("but not on another continent's map", #Heat:Cells(8999) == 0)
ns.db.killHeat = {}
Heat.version = Heat.version + 1
Heat:Note(8441, 0.25, 0.5, "Clattering Crawler")
Heat:Note(8441, 0.75, 0.5, "Clattering Crawler")
local beside = Heat:Cells(8440)
suite.check("a kill on a map beside the zone shows where they meet", #beside == 1
    and beside[1].cell == Heat.CellOf(0.125, 0.5))
local wide = Heat:Cells(8414)
suite.check("and both show on the continent", #wide == 2)
C_Map.GetWorldPosFromMapPos, _G.CreateVector2D = realWorld, realVector
Heat:SetMob(nil)

-- /farm heat says what the glow is for: an item followed from a search row.
Heat:SetItem("Lead Band")
suite.check("an item's glow is said to be for the item", Heat.ForWhat() == "Lead Band", Heat.ForWhat())
Heat:SetItem(nil)
suite.check("with nothing picked it is every mob", Heat.ForWhat() == ns.L["all mobs"], Heat.ForWhat())

-- The minimap: the same wash and edge, cut at its rim.
do
    local x1, y1, x2, y2 = HeatUI.ClipToMinimap(-200, 0, 200, 0, 50, false)
    suite.check("a line across the minimap is cut at its rim", math.abs(x1 + 50) < 1e-6
        and math.abs(x2 - 50) < 1e-6 and y1 == 0 and y2 == 0)
    suite.check("a line wholly outside is dropped", HeatUI.ClipToMinimap(60, 60, 90, 90, 50, false) == nil)
    local sx1, _, sx2 = HeatUI.ClipToMinimap(-200, 10, 200, 10, 50, true)
    suite.check("a square minimap cuts at its sides", math.abs(sx1 + 50) < 1e-6 and math.abs(sx2 - 50) < 1e-6)

    local kept = {
        pos = ns.Harvest.PlayerMapPosition, radius = ns.MapMarkers.MinimapRadius,
        size = ns.Gathering.MapSize,
    }
    Heat:Clear()
    Heat:Note(1411, 0.505, 0.505, "Plainstrider")
    Heat:Note(1411, 0.515, 0.505, "Plainstrider")
    Heat:SetMob("Plainstrider")
    Heat:SetMinimap(true)
    ns.Harvest.PlayerMapPosition = function() return 1411, 0.5, 0.5 end
    ns.MapMarkers.MinimapRadius = function() return 200 end
    ns.Gathering.MapSize = function() return 3000, 2000 end
    ns.HeatUI.minimapKey = nil
    ns.HeatUI:DrawMinimap()
    local mini = ns.HeatUI.minimap
    suite.check("the minimap shows the wash", mini and mini.used > 0)
    suite.check("and its edge", mini and mini.edgesUsed > 0)
    Heat:SetMinimap(false)
    ns.HeatUI:DrawMinimap()
    suite.check("off, the minimap's wash goes", mini.used == 0 and mini.edgesUsed == 0)
    ns.Harvest.PlayerMapPosition = kept.pos
    ns.MapMarkers.MinimapRadius = kept.radius
    ns.Gathering.MapSize = kept.size
    Heat:SetMob(nil)
end

suite.done()

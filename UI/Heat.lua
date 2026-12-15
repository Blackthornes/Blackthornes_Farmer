-- Blackthornes Farmer -- UI/Heat.lua
-- Draws Logic/Heat.lua's kill cells on the world map and the minimap. A test
-- feature, off unless ticked.
--
-- The look (the owner picked "Painted Wash", 2026-12-15): the cells you
-- killed in, joined into one shape with round corners and never grown past
-- them, washed in gold. The wash has three steps: faint where you killed a
-- little, deeper where you killed more, deepest at your busiest cells, and
-- a dark layer sits under the gold so it reads on snow and sand too. The
-- shape has a thin gold edge with a little gold pooled just inside it and a
-- dark rim just outside, and the busiest cells get a pale gold edge of
-- their own. The lines stay the same width at any zoom.
--
-- How it is drawn (HeatUI.Shape): each step is the shape of its own cells,
-- laid in flat pieces that meet edge to edge with no seam: plain rects, a
-- quarter disc (Media/Frame/HeatCorner.tga) at an outer corner and its
-- opposite (HeatFillet.tga) where the shape turns in. The edges are lines
-- along the cell sides and round each corner. Each step is drawn over the
-- last in the colour that brings the total to the step's own.
--
-- The world map's pieces sit on a frame of their own two levels over the
-- canvas (HeatUI.WORLD_ABOVE): the map's own art is a frame one level over
-- it, and anything at the canvas's level was drawn under the art (2026-10-18).
-- On a zone map the parts you have explored are pins over the art, so the
-- levels count up from those (MapMarkers.BaseLevel; Ashenvale, 2026-10-18).
-- The gathered-node markers and the game's pins sit higher still, so a live
-- node and the game's icons always show over the wash. The minimap's is
-- fainter, since its blips are part of the minimap and every addon frame
-- draws over them. Nothing here touches a Blizzard frame, and the world map
-- is left alone in a fight.
--
-- Smooth play: a map is drawn again only when what it depends on changes,
-- and a long list of pieces is placed a few a frame (SLICE). A zoom places
-- only the lines again, once it has settled. The minimap is placed again
-- only when you have moved a little, turned, or its zoom changed.
--
-- Only while something is tracked (a mob or an item from the Map button, or
-- /farm heat mob): with nothing picked, neither map shows it.

local _, ns = ...

local HeatUI = ns.NewModule("HeatUI")

local Heat = ns.Heat

local MEDIA = [[Interface\AddOns\Blackthornes_Farmer\Media\Frame\]]
local CORNER = MEDIA .. "HeatCorner.tga"
local FILLET = MEDIA .. "HeatFillet.tga"
local SOFT = MEDIA .. "HeatSoft.tga"
local ROUND = [[Interface\CharacterFrame\TempPortraitAlphaMask]]

-- Pieces placed a frame while a long list is laid out.
local SLICE = 150

-- Most cells drawn on the world map (the busiest win), and at most this
-- many pieces and lines on each map.
local MAX_WORLD = 2500
local MAX_WORLD_PIECES = 6000
local MAX_WORLD_EDGES = 4000
local MAX_MINIMAP_PIECES = 400
local MAX_MINIMAP_EDGES = 400

-- How often the minimap looks again while you move, in seconds.
local MINIMAP_STEP = 0.2

-- The minimap's share of the wash and of the lines.
local MINIMAP_SHARE = 0.5
local MINIMAP_LINE_SHARE = 0.7

-- A zoom that changes the map's scale by more than this places the lines
-- again, so they stay the same width.
local RESCALE = 0.03

-- Round corners, as shares of a cell. An outer corner rounds by ROUND of a
-- cell's height where its sides are long enough; where a side is only one
-- cell long it rounds by SHORT of the cell's width. A lone spot rounds by
-- LONE of the cell each way, a full oval with round corners. Where the shape
-- turns in, it sweeps round by half a cell each way.
HeatUI.ROUND = 0.8
HeatUI.SHORT = 0.5
HeatUI.LONE = 0.4
HeatUI.SWEEP = 0.5

-- Where the middle step meets the faint one, it fades out over this share
-- of a cell, the same as a sweep (the deepest step has its own pale edge
-- instead).
HeatUI.SOFT = 0.5

-- The wash's three steps, as the gold's alpha at the usual strength:
-- under MORE_FROM of the busiest, from it, and the busiest. A lone cell
-- takes the middle step. The dark layer under the gold is DARK_SHARE of it.
HeatUI.STEPS = { 0.20, 0.28, 0.48 }
HeatUI.MORE_FROM = 0.3
HeatUI.DARK_SHARE = 0.35

-- The lines, in 4K screen pixels: how far out from the edge the middle of
-- the line sits (less than 0 is inside), how wide, the colour, its alpha
-- and the order they are drawn in. The edge is never under one real pixel.
-- The dark rim fades out over two pixels, the pooled gold in over three,
-- and the busiest cells' pale edge sits just inside the pooled gold.
HeatUI.STROKES = {
    halo1 = { out = 0.5, width = 1, colour = "panel", alpha = 0.68, order = 1 },
    halo2 = { out = 1.5, width = 1, colour = "panel", alpha = 0.30, order = 1 },
    band1 = { out = -0.5, width = 1, colour = "accent", alpha = 0.72, order = 2 },
    band2 = { out = -1.5, width = 1, colour = "accent", alpha = 0.40, order = 2 },
    band3 = { out = -2.5, width = 1, colour = "accent", alpha = 0.15, order = 2 },
    edge = { out = 0, width = 1, colour = "accent", alpha = 0.85, order = 3 },
    busy = { out = 0, width = 1, colour = "accentHi", alpha = 0.80, order = 4 },
}

-- How far in the busiest cells' pale edge and their deepest wash sit, as a
-- share of a cell's height (3 pixels at the usual zoom).
HeatUI.INSET = 0.11

-- What to drop first when a map has more edges than it can draw.
local OUTER_PLANS = {
    { "halo1", "halo2", "band1", "band2", "band3", "edge" },
    { "halo1", "band1", "band2", "edge" },
    { "halo1", "band1", "edge" },
    { "edge" },
}

-- Line pieces in a quarter circle, the most first; fewer when a map has
-- more edges than it can draw.
local ARC_STEPS = { 8, 4, 2, 1 }

-- How many frame levels over the world map's canvas and over the minimap
-- it sits. The map's art is one over the canvas, so this must be higher;
-- MapMarkers keeps the node markers higher again.
HeatUI.WORLD_ABOVE = 2
HeatUI.MINIMAP_ABOVE = 1

--------------------------------------------------------------------------------
-- The shape
--------------------------------------------------------------------------------

local HALF_PI = math.pi / 2

-- Where a quarter circle runs, by which way its corner points from the
-- middle: { start, finish } in radians, y down the screen.
local function Quarter(sx, sy)
    if sx < 0 and sy < 0 then return math.pi, math.pi + HALF_PI end
    if sx > 0 and sy < 0 then return math.pi + HALF_PI, 2 * math.pi end
    if sx > 0 and sy > 0 then return 0, HALF_PI end
    return HALF_PI, math.pi
end

-- The corners of a cell: which way each points, and its name.
local CORNERS = {
    { -1, -1, "TL" }, { 1, -1, "TR" }, { -1, 1, "BL" }, { 1, 1, "BR" },
}

--- The step a cell's count is in: 1, 2 or 3.
function HeatUI.StepOf(count, highest, lone)
    if lone then return 2 end
    if count >= highest then return 3 end
    if count >= HeatUI.MORE_FROM * highest then return 2 end
    return 1
end

local function Tester(set)
    local grid = Heat.GRID
    return function(x, y)
        return x >= 0 and x < grid and y >= 0 and y < grid and set[y * grid + x] == true
    end
end

--- How far a turn-in sweeps round, across and down.
local function Sweep(cw, ch)
    return math.min(HeatUI.SWEEP * cw, cw / 2), math.min(HeatUI.SWEEP * ch, ch / 2)
end

--- How far an outer corner rounds, across and down: rx, ry. ROUND of a
--- cell's height, less where the side it rounds into is short: a side one
--- cell long that is round at both ends is shared half and half (a lone
--- cell is an oval), and one that turns in at its other end leaves room for
--- the sweep there.
local function Rounding(In, cx, cy, sx, sy, cw, ch, single)
    -- A lone cell is a full, round-cornered oval.
    if single then return HeatUI.LONE * cw, HeatUI.LONE * ch end
    local round = HeatUI.ROUND * ch
    local sweepX, sweepY = Sweep(cw, ch)
    local rx, ry
    -- Along the top or bottom side, to its other end.
    if not In(cx - sx, cy) then
        rx = math.min(cw / 2, math.max(round, HeatUI.SHORT * cw))
    elseif In(cx - sx, cy + sy) then
        rx = math.min(round, cw - sweepX)
    else
        rx = math.min(round, cw)
    end
    -- Down or up the side, to its other end.
    if not In(cx, cy - sy) then
        ry = math.min(round, ch / 2)
    elseif In(cx + sx, cy - sy) then
        ry = math.min(round, ch - sweepY)
    else
        ry = math.min(round, ch)
    end
    return rx, ry
end

--- A cell's fill less its round corners, as flat pieces and corner pieces.
--- `boxes` holds each round corner's { rx, ry } by name.
local function CellPieces(Add, step, x0, y0, x1, y1, boxes)
    local cuts = { x0, x1 }
    for name, box in pairs(boxes) do
        Add("corner", step, name:sub(2) == "L" and x0 or x1 - box[1], name:sub(1, 1) == "T" and y0 or y1 - box[2],
            name:sub(2) == "L" and x0 + box[1] or x1, name:sub(1, 1) == "T" and y0 + box[2] or y1, name)
        cuts[#cuts + 1] = name:sub(2) == "L" and x0 + box[1] or x1 - box[1]
    end
    table.sort(cuts)
    -- Upright slabs between the corners' sides, each as tall as the corners
    -- above and below it leave; slabs of the same height are joined.
    local slabs = {}
    for index = 1, #cuts - 1 do
        local a, b = cuts[index], cuts[index + 1]
        if b - a > 1e-9 then
            local mid = (a + b) / 2
            local top, bottom = y0, y1
            for name, box in pairs(boxes) do
                local left = name:sub(2) == "L"
                local inside = left and mid < x0 + box[1] or (not left and mid > x1 - box[1])
                if inside then
                    if name:sub(1, 1) == "T" then top = math.max(top, y0 + box[2])
                    else bottom = math.min(bottom, y1 - box[2]) end
                end
            end
            local last = slabs[#slabs]
            if last and last.top == top and last.bottom == bottom and math.abs(last.b - a) < 1e-9 then
                last.b = b
            else
                slabs[#slabs + 1] = { a = a, b = b, top = top, bottom = bottom }
            end
        end
    end
    for _, slab in ipairs(slabs) do Add("rect", step, slab.a, slab.top, slab.b, slab.bottom) end
end

--- The shape a list of cells makes, in units where a cell is `cw` across and
--- `ch` down, y down from the map's top left. `fills` are pieces
--- { kind = "rect"|"corner"|"fillet"|"soft"|"fade", step, x1, y1, x2, y2,
--- quad, fade }: a corner, fillet or soft piece's quad names the corner of
--- the piece the cell corner is at, and a fade runs from full at its `fade`
--- side ("L", "R", "T", "B") to nothing. `strokes` are the edges:
--- { kind = "seg", x1, y1, x2, y2, nx, ny, busy } with nx, ny pointing out
--- of the shape, and { kind = "arc", cx, cy, rx, ry, a1, a2, convex, busy }.
--- Busy strokes go round the busiest cells.
function HeatUI.Shape(list, highest, cw, ch)
    local shape = { fills = {}, strokes = {}, arcs = 0, segs = 0, busySegs = 0, busyArcs = 0 }
    highest = tonumber(highest) or 0
    if type(list) ~= "table" or #list == 0 or highest <= 0 then return shape end
    cw, ch = cw or 1, ch or 1
    local grid = Heat.GRID
    local sweepX, sweepY = Sweep(cw, ch)
    -- The fades run as far as the sweeps, so where they meet they match.
    local softX, softY = math.min(HeatUI.SOFT * cw, cw / 2), math.min(HeatUI.SOFT * ch, ch / 2)
    shape.sweepX, shape.sweepY = sweepX, sweepY

    local lone = #list == 1
    local sets = { {}, {}, {} }
    local order = {}
    for _, entry in ipairs(list) do
        local cell = entry.cell
        if not sets[1][cell] then
            order[#order + 1] = cell
            local step = HeatUI.StepOf(entry.count or 0, highest, lone)
            for s = 1, step do sets[s][cell] = true end
        end
    end
    local Outer = Tester(sets[1])

    local fills = shape.fills
    local function Add(kind, step, x1, y1, x2, y2, quad, fade)
        if x2 - x1 <= 1e-9 or y2 - y1 <= 1e-9 then return end
        fills[#fills + 1] = { kind = kind, step = step, x1 = x1, y1 = y1, x2 = x2, y2 = y2,
            quad = quad, fade = fade }
    end

    for step = 1, 3 do
        local set = sets[step]
        local In = Tester(set)
        -- The middle step meets the faint one softly: its corners round only
        -- where the whole shape's do, and it fades out over the faint cells.
        local fading = step == 2 and not lone
        -- A step of one cell, rounding by itself, is drawn as the lone oval.
        local cells = 0
        for _ in pairs(set) do cells = cells + 1 end
        local single = not fading and cells == 1
        local plain = {}
        for _, cell in ipairs(order) do
            if set[cell] then
                local cx = cell % grid
                local cy = (cell - cx) / grid
                local x0, x1, y0, y1 = cx * cw, (cx + 1) * cw, cy * ch, (cy + 1) * ch
                local Round = fading and Outer or In
                -- The deepest step stops at its pale edge, INSET in from the cell.
                local inset = step == 3 and not lone and HeatUI.INSET * ch or 0
                local boxes = {}
                for _, corner in ipairs(CORNERS) do
                    local sx, sy, name = corner[1], corner[2], corner[3]
                    if not Round(cx + sx, cy) and not Round(cx, cy + sy) then
                        local rx, ry = Rounding(Round, cx, cy, sx, sy, cw, ch, single)
                        boxes[name] = { math.max(0, rx - inset), math.max(0, ry - inset) }
                    end
                end

                if inset > 0 then
                    local ix0 = Round(cx - 1, cy) and x0 or x0 + inset
                    local ix1 = Round(cx + 1, cy) and x1 or x1 - inset
                    local iy0 = Round(cx, cy - 1) and y0 or y0 + inset
                    local iy1 = Round(cx, cy + 1) and y1 or y1 - inset
                    CellPieces(Add, step, ix0, iy0, ix1, iy1, boxes)
                elseif not next(boxes) then
                    plain[#plain + 1] = cell
                else
                    CellPieces(Add, step, x0, y0, x1, y1, boxes)
                end

                for _, corner in ipairs(CORNERS) do
                    local sx, sy = corner[1], corner[2]
                    local vx, vy = sx < 0 and x0 or x1, sy < 0 and y0 or y1
                    -- Where the shape turns in, the fill sweeps round into the
                    -- empty cell between two of this cell's neighbours.
                    if Round(cx + sx, cy) and Round(cx, cy + sy) and not Round(cx + sx, cy + sy)
                        and (not fading or (In(cx + sx, cy) and In(cx, cy + sy))) then
                        local ax, bx = math.min(vx, vx + sx * sweepX), math.max(vx, vx + sx * sweepX)
                        local ay, by = math.min(vy, vy + sy * sweepY), math.max(vy, vy + sy * sweepY)
                        Add("fillet", step, ax, ay, bx, by, (sy > 0 and "T" or "B") .. (sx > 0 and "L" or "R"))
                    end
                    -- Two soft sides meet: a soft round corner between their fades.
                    if fading and Outer(cx + sx, cy) and not In(cx + sx, cy)
                        and Outer(cx, cy + sy) and not In(cx, cy + sy) then
                        local ax, bx = math.min(vx, vx + sx * softX), math.max(vx, vx + sx * softX)
                        local ay, by = math.min(vy, vy + sy * softY), math.max(vy, vy + sy * softY)
                        Add("soft", step, ax, ay, bx, by, (sy > 0 and "T" or "B") .. (sx > 0 and "L" or "R"))
                    end
                end

                -- A side on the shape's edge where the shape sweeps round into
                -- the empty cell beside it, but the sweep belongs to the faint
                -- step: this step's own sweep there fades out toward the faint
                -- cell, and where the faint step goes on past the corner a soft
                -- round piece joins the two fades.
                if fading then
                    for _, side in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                        local dx, dy = side[1], side[2]
                        if not Outer(cx + dx, cy + dy) then
                            for _, e in ipairs({ -1, 1 }) do
                                local px, py = dy ~= 0 and e or 0, dx ~= 0 and e or 0
                                local nearIn, farIn = In(cx + px, cy + py), In(cx + dx + px, cy + dy + py)
                                if Outer(cx + px, cy + py) and Outer(cx + dx + px, cy + dy + py)
                                    and not (nearIn and farIn)
                                    and (not farIn or cell < (cy + dy + py) * grid + cx + dx + px) then
                                    -- The corner the four cells share.
                                    local vx = (dx > 0 or px > 0) and x1 or x0
                                    local vy = (dy > 0 or py > 0) and y1 or y0
                                    -- The sweep sits in the empty cell: on across
                                    -- it, and back along this cell's side.
                                    local ex = dx ~= 0 and dx or -px
                                    local ey = dy ~= 0 and dy or -py
                                    local ax, bx = math.min(vx, vx + ex * sweepX), math.max(vx, vx + ex * sweepX)
                                    local ay, by = math.min(vy, vy + ey * sweepY), math.max(vy, vy + ey * sweepY)
                                    local quad = (ey > 0 and "T" or "B") .. (ex > 0 and "L" or "R")
                                    -- Full against this cell.
                                    local full
                                    if dx ~= 0 then full = ex > 0 and "L" or "R" else full = ey > 0 and "T" or "B" end
                                    Add("fillet", step, ax, ay, bx, by, quad, not farIn and full or nil)
                                    if not nearIn and not farIn then
                                        local sx2 = dx ~= 0 and dx or px
                                        local sy2 = dy ~= 0 and dy or py
                                        local wx = dx ~= 0 and sweepX or softX
                                        local wy = dy ~= 0 and sweepY or softY
                                        local qx1, qx2 = math.min(vx, vx + sx2 * wx), math.max(vx, vx + sx2 * wx)
                                        local qy1, qy2 = math.min(vy, vy + sy2 * wy), math.max(vy, vy + sy2 * wy)
                                        Add("soft", step, qx1, qy1, qx2, qy2, (sy2 > 0 and "T" or "B") .. (sx2 > 0 and "L" or "R"))
                                    end
                                end
                            end
                        end
                    end
                end

                -- A side that meets a faint cell fades out across it.
                if fading then
                    if Outer(cx - 1, cy) and not In(cx - 1, cy) then Add("fade", step, x0 - softX, y0, x0, y1, nil, "R") end
                    if Outer(cx + 1, cy) and not In(cx + 1, cy) then Add("fade", step, x1, y0, x1 + softX, y1, nil, "L") end
                    if Outer(cx, cy - 1) and not In(cx, cy - 1) then Add("fade", step, x0, y0 - softY, x1, y0, nil, "B") end
                    if Outer(cx, cy + 1) and not In(cx, cy + 1) then Add("fade", step, x0, y1, x1, y1 + softY, nil, "T") end
                end
            end
        end

        -- Cells with no round corner, joined along each row.
        table.sort(plain)
        local index = 1
        while index <= #plain do
            local first = plain[index]
            local last = first
            while plain[index + 1] == last + 1 and (last + 1) % grid ~= 0 do
                index = index + 1
                last = plain[index]
            end
            local cx = first % grid
            local cy = (first - cx) / grid
            local lx = last % grid
            Add("rect", step, cx * cw, cy * ch, (lx + 1) * cw, (cy + 1) * ch)
            index = index + 1
        end

        if step == 1 or (step == 3 and not lone) then
            HeatUI.Edges(shape, set, order, In, Outer, cw, ch, step == 3)
        end
    end
    return shape
end

--- The edge strokes of one set of cells, added to `shape.strokes`. The
--- busiest cells' edge leaves out what lies on the whole shape's own edge.
function HeatUI.Edges(shape, set, order, In, Outer, cw, ch, busy)
    local grid = Heat.GRID
    local sweepX, sweepY = shape.sweepX, shape.sweepY
    -- A set of one cell is drawn as the lone spot's oval.
    local cells = 0
    for _ in pairs(set) do cells = cells + 1 end
    local single = cells == 1
    -- Sides of a cell that face out, by the line they lie on: joined where
    -- they meet, so a straight run is one line.
    local runs, keys = {}, {}
    local function Side(key, from, to, trimFrom, trimTo, fixed, nx, ny)
        local list = runs[key]
        if not list then
            list = { fixed = fixed, nx = nx, ny = ny }
            runs[key] = list
            keys[#keys + 1] = key
        end
        list[#list + 1] = { from, to, trimFrom, trimTo }
    end

    -- How much of a side is taken at its end by the corner there: nothing
    -- where the side runs straight on, else the round corner or the sweep.
    -- `ax`, `ay` step along the side to the next cell; `ox`, `oy` step out.
    local function Trim(cx, cy, ax, ay, ox, oy, horizontal)
        local along = In(cx + ax, cy + ay)
        if along and not In(cx + ax + ox, cy + ay + oy) then return 0 end
        if along then return horizontal and sweepX or sweepY end
        local sx, sy = horizontal and ax or ox, horizontal and oy or ay
        local rx, ry = Rounding(In, cx, cy, sx, sy, cw, ch, single)
        return horizontal and rx or ry
    end

    local arcs = {}
    for _, cell in ipairs(order) do
        if set[cell] then
            local cx = cell % grid
            local cy = (cell - cx) / grid
            local function Faces(dx, dy)
                return not In(cx + dx, cy + dy)
            end
            if Faces(0, -1) then
                Side("h" .. cy .. "-", cx, cx + 1, Trim(cx, cy, -1, 0, 0, -1, true), Trim(cx, cy, 1, 0, 0, -1, true), cy, 0, -1)
            end
            if Faces(0, 1) then
                Side("h" .. (cy + 1) .. "+", cx, cx + 1, Trim(cx, cy, -1, 0, 0, 1, true), Trim(cx, cy, 1, 0, 0, 1, true), cy + 1, 0, 1)
            end
            if Faces(-1, 0) then
                Side("v" .. cx .. "-", cy, cy + 1, Trim(cx, cy, 0, -1, -1, 0, false), Trim(cx, cy, 0, 1, -1, 0, false), cx, -1, 0)
            end
            if Faces(1, 0) then
                Side("v" .. (cx + 1) .. "+", cy, cy + 1, Trim(cx, cy, 0, -1, 1, 0, false), Trim(cx, cy, 0, 1, 1, 0, false), cx + 1, 1, 0)
            end

            local x0, x1, y0, y1 = cx * cw, (cx + 1) * cw, cy * ch, (cy + 1) * ch
            for _, corner in ipairs(CORNERS) do
                local sx, sy = corner[1], corner[2]
                local across, along = In(cx + sx, cy), In(cx, cy + sy)
                local vx, vy = sx < 0 and x0 or x1, sy < 0 and y0 or y1
                if not across and not along then
                    -- An outer corner, round about a point inside the cell.
                    local rx, ry = Rounding(In, cx, cy, sx, sy, cw, ch, single)
                    local a1, a2 = Quarter(sx, sy)
                    arcs[#arcs + 1] = { kind = "arc", cx = vx - sx * rx, cy = vy - sy * ry, rx = rx, ry = ry,
                        a1 = a1, a2 = a2, convex = true, busy = busy, ch = ch }
                elseif across and along and not In(cx + sx, cy + sy) then
                    -- The shape turns in: round about a point in the empty cell.
                    local a1, a2 = Quarter(-sx, -sy)
                    arcs[#arcs + 1] = { kind = "arc", cx = vx + sx * sweepX, cy = vy + sy * sweepY,
                        rx = sweepX, ry = sweepY, a1 = a1, a2 = a2, convex = false, busy = busy, ch = ch }
                end
            end
        end
    end

    table.sort(keys)
    local strokes = shape.strokes
    for _, key in ipairs(keys) do
        local list = runs[key]
        table.sort(list, function(a, b) return a[1] < b[1] end)
        local horizontal = list.ny ~= 0
        local size = horizontal and cw or ch
        local index = 1
        while index <= #list do
            local from, to, trimFrom, trimTo = list[index][1], list[index][2], list[index][3], list[index][4]
            while list[index + 1] and list[index + 1][1] == to do
                index = index + 1
                to, trimTo = list[index][2], list[index][4]
            end
            local a = from * size + trimFrom
            local b = to * size - trimTo
            if b > a + 1e-9 then
                local fixed = list.fixed * (horizontal and ch or cw)
                local piece = { kind = "seg", nx = list.nx, ny = list.ny, busy = busy, ch = ch }
                if horizontal then
                    piece.x1, piece.y1, piece.x2, piece.y2 = a, fixed, b, fixed
                else
                    piece.x1, piece.y1, piece.x2, piece.y2 = fixed, a, fixed, b
                end
                strokes[#strokes + 1] = piece
                if busy then shape.busySegs = shape.busySegs + 1 else shape.segs = shape.segs + 1 end
            end
            index = index + 1
        end
    end
    for _, arc in ipairs(arcs) do
        strokes[#strokes + 1] = arc
        if busy then shape.busyArcs = shape.busyArcs + 1 else shape.arcs = shape.arcs + 1 end
    end
end

--- The lines to draw for a shape, in order, fitted under `most`: { stroke,
--- style name, part } where part is which piece of an arc. Fewer pieces to
--- a corner first, then fewer lines in the rim and the pooled gold.
function HeatUI.Lines(shape, most)
    local plans = {}
    for _, steps in ipairs(ARC_STEPS) do plans[#plans + 1] = { steps = steps, outer = OUTER_PLANS[1] } end
    for index = 2, #OUTER_PLANS do plans[#plans + 1] = { steps = 1, outer = OUTER_PLANS[index] } end
    local plan = plans[#plans]
    for _, try in ipairs(plans) do
        local count = (shape.segs + shape.arcs * try.steps) * #try.outer
            + shape.busySegs + shape.busyArcs * try.steps
        if count <= most then
            plan = try
            break
        end
    end

    local lines = {}
    local styles = {}
    for _, name in ipairs(plan.outer) do styles[#styles + 1] = name end
    styles[#styles + 1] = "busy"
    for _, name in ipairs(styles) do
        local wantBusy = name == "busy"
        for _, stroke in ipairs(shape.strokes) do
            if (stroke.busy == true) == wantBusy then
                if stroke.kind == "arc" then
                    for part = 1, plan.steps do
                        if #lines >= most then return lines, plan.steps end
                        lines[#lines + 1] = { stroke = stroke, style = name, part = part, parts = plan.steps }
                    end
                else
                    if #lines >= most then return lines, plan.steps end
                    lines[#lines + 1] = { stroke = stroke, style = name }
                end
            end
        end
    end
    return lines, plan.steps
end

--- Where a line runs, moved `out` units away from the shape (less than 0
--- is inside): x1, y1, x2, y2, or nil when a corner's line shrinks to
--- nothing.
function HeatUI.LineEnds(line, out)
    local stroke = line.stroke
    -- The busiest cells' pale edge sits INSET of a cell in from their edge.
    if stroke.busy and stroke.ch then out = out - HeatUI.INSET * stroke.ch end
    if stroke.kind == "seg" then
        return stroke.x1 + stroke.nx * out, stroke.y1 + stroke.ny * out,
            stroke.x2 + stroke.nx * out, stroke.y2 + stroke.ny * out
    end
    local grow = stroke.convex and out or -out
    local rx, ry = stroke.rx + grow, stroke.ry + grow
    if rx <= 0 or ry <= 0 then return nil end
    local span = (stroke.a2 - stroke.a1) / line.parts
    local a = stroke.a1 + span * (line.part - 1)
    local b = a + span
    return stroke.cx + math.cos(a) * rx, stroke.cy + math.sin(a) * ry,
        stroke.cx + math.cos(b) * rx, stroke.cy + math.sin(b) * ry
end

--------------------------------------------------------------------------------
-- Colours and sizes
--------------------------------------------------------------------------------

--- One step as a single colour over the map: the dark layer, then the gold.
local function Mix(step)
    local Theme = ns.Theme
    local dark = HeatUI.DARK_SHARE * step
    local alpha = 1 - (1 - dark) * (1 - step)
    if alpha <= 0 then return 0, 0, 0, 0 end
    local pr, pg, pb = Theme.Unpack("panel")
    local gr, gg, gb = Theme.Unpack("accent")
    local wd, wg = dark * (1 - step) / alpha, step / alpha
    return pr * wd + gr * wg, pg * wd + gg * wg, pb * wd + gb * wg, alpha
end

--- The colour each step's pieces are drawn in, over the steps under it, so
--- the total is the step's own: { r, g, b, a } for steps 1 to 3.
function HeatUI.StepColours(level, share)
    local strength = (Heat.LEVELS[level] or Heat.LEVELS[2]) / Heat.LEVELS[2]
    share = share or 1
    local out, before = {}, nil
    for index, step in ipairs(HeatUI.STEPS) do
        local r, g, b, a = Mix(math.min(0.9, step * strength * share))
        if not before then
            out[index] = { r, g, b, a }
        else
            local over = 1 - (1 - a) / (1 - before[4])
            if over <= 0 then
                out[index] = { r, g, b, 0 }
            else
                local function Part(c, was)
                    return math.min(1, math.max(0, (c * a - was * before[4] * (1 - over)) / over))
                end
                out[index] = { Part(r, before[1]), Part(g, before[2]), Part(b, before[3]), over }
            end
        end
        before = { r, g, b, a }
    end
    return out
end

--- How many of a region's own units make one 4K screen pixel, and one real
--- pixel.
function HeatUI.PixelUnits(region)
    local scale = 1
    if region and region.GetEffectiveScale then
        local ok, value = pcall(region.GetEffectiveScale, region)
        value = ok and tonumber(value) or nil
        if value and value > 0 then scale = value end
    end
    local height = 2160
    if type(GetPhysicalScreenSize) == "function" then
        local ok, _, h = pcall(GetPhysicalScreenSize)
        h = ok and tonumber(h) or nil
        if h and h > 0 then height = h end
    end
    return 768 / (2160 * scale), 768 / (height * scale), scale
end

--------------------------------------------------------------------------------
-- Pieces
--------------------------------------------------------------------------------

local function NewLayer(parent, level)
    local frame = CreateFrame("Frame", nil, parent)
    if ns.MapMarkers and ns.MapMarkers.Own then ns.MapMarkers.Own(frame) end
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    if level then frame:SetFrameLevel(level) end
    return { frame = frame, pieces = {}, used = 0, edges = {}, edgesUsed = 0 }
end

local function Piece(layer, index)
    local piece = layer.pieces[index]
    if not piece then
        piece = layer.frame:CreateTexture(nil, "ARTWORK")
        pcall(piece.SetBlendMode, piece, "BLEND")
        layer.pieces[index] = piece
    end
    return piece
end

-- Texture corners for each quad: left, right, top, bottom.
local FLIPS = {
    TL = { 0, 1, 0, 1 }, TR = { 1, 0, 0, 1 }, BL = { 0, 1, 1, 0 }, BR = { 1, 0, 1, 0 },
}

-- Which way a fade runs, by its full side: the gradient's way, and whether
-- the full colour is at its first end (left or bottom).
local FADES = {
    L = { "HORIZONTAL", true }, R = { "HORIZONTAL", false },
    B = { "VERTICAL", true }, T = { "VERTICAL", false },
}

--- Dress a piece: its texture, which way it faces, and its colour.
local function Dress(piece, kind, quad, colour, crop, fade)
    if kind == "rect" or kind == "fade" then
        piece:SetColorTexture(1, 1, 1, 1)
        piece:SetTexCoord(0, 1, 0, 1)
    else
        local file = kind == "corner" and CORNER or kind == "fillet" and FILLET or SOFT
        piece:SetTexture(file, "CLAMP", "CLAMP")
        local flip = FLIPS[quad] or FLIPS.TL
        local l, r, t, b = flip[1], flip[2], flip[3], flip[4]
        if crop then
            -- Part of the piece is cut off: show only the part left.
            local u1 = l + (r - l) * crop[1]
            local u2 = l + (r - l) * crop[2]
            local v1 = t + (b - t) * crop[3]
            local v2 = t + (b - t) * crop[4]
            l, r, t, b = u1, u2, v1, v2
        end
        piece:SetTexCoord(l, r, t, b)
    end
    pcall(piece.SetDrawLayer, piece, "ARTWORK", -4 + (colour.step or 1))
    local way = fade and FADES[fade]
    if way and type(CreateColor) == "function" then
        local full = CreateColor(colour[1], colour[2], colour[3], colour[4])
        local none = CreateColor(colour[1], colour[2], colour[3], 0)
        local ok = pcall(piece.SetGradient, piece, way[1], way[2] and full or none, way[2] and none or full)
        if ok then return end
    end
    -- A client with no gradients gets the fade at half its colour.
    piece:SetVertexColor(colour[1], colour[2], colour[3], colour[4] * (way and 0.5 or 1))
end

--- Hide every piece past `used`.
local function Trim(layer, used)
    for index = used + 1, #layer.pieces do layer.pieces[index]:Hide() end
    layer.used = used
end

--- One line; nil on a client with no lines.
local function Edge(layer, index)
    local edge = layer.edges[index]
    if edge then return edge end
    if type(layer.frame.CreateLine) ~= "function" then return nil end
    local ok, line = pcall(layer.frame.CreateLine, layer.frame, nil, "OVERLAY")
    if not (ok and line) then return nil end
    layer.edges[index] = line
    return line
end

local function DressEdge(line, style, share)
    local Theme = ns.Theme
    local r, g, b = Theme.Unpack(style.colour)
    line:SetColorTexture(r, g, b, style.alpha * (share or 1))
    pcall(line.SetDrawLayer, line, "OVERLAY", style.order)
end

--- Hide every line past `used`.
local function TrimEdges(layer, used)
    for index = used + 1, #layer.edges do layer.edges[index]:Hide() end
    layer.edgesUsed = used
end

--- A style's width and how far out it sits, in a region's units.
local function Measure(style, per4k, perPixel)
    return math.max(style.width * per4k, perPixel), style.out * per4k
end

--- The list, busiest first and no longer than `most`.
local function Busiest(list, most)
    if #list <= most then return list end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.cell < b.cell
    end)
    local kept = {}
    for index = 1, most do kept[index] = list[index] end
    return kept
end

--------------------------------------------------------------------------------
-- World map
--------------------------------------------------------------------------------

local function InFight()
    if type(InCombatLockdown) == "function" then
        local ok, fighting = pcall(InCombatLockdown)
        if ok and fighting then return true end
    end
    if type(UnitAffectingCombat) == "function" then
        local ok, fighting = pcall(UnitAffectingCombat, "player")
        if ok and fighting then return true end
    end
    return false
end

--- Put the world map's wash away, once.
function HeatUI:ClearWorld()
    self.job = nil
    self.worldKey = nil
    self.worldShape = nil
    if self.world then
        if self.world.used > 0 then Trim(self.world, 0) end
        if (self.world.edgesUsed or 0) > 0 then TrimEdges(self.world, 0) end
    end
end

--- True while a mob or an item is picked, the only time the maps show it.
function HeatUI.Tracking()
    return Heat:TargetKey() ~= "all"
end

--- Place the world map's lines again (after a zoom), a few a frame.
local function LinesJob(self)
    local shape = self.worldShape
    if not shape then return end
    self.job = {
        layer = self.world, fills = shape.fills, index = #shape.fills, trimmed = true,
        lines = shape.lines, edgeIndex = 0, colours = shape.colours,
    }
end

function HeatUI:DrawWorld()
    if not Heat.WorldOn() or not HeatUI.Tracking() or InFight() then
        self:ClearWorld()
        return
    end

    local view = ns.MapMarkers and ns.MapMarkers:WorldView()
    if not view then
        self:ClearWorld()
        return
    end

    -- The canvas keeps its own units at any zoom, so zoom is not in the key.
    local key = ("%d:%s:%s:%d:%d:%s"):format(view.mapID, view.width, view.height,
        Heat.version, Heat:Level(), Heat:TargetKey())
    if key == self.worldKey then
        -- Only the lines change with the zoom, once it has settled.
        if not self.job and self.worldShape and self.world then
            local _, _, scale = HeatUI.PixelUnits(self.world.frame)
            local was = self.worldScale or scale
            if math.abs(scale / was - 1) > RESCALE then
                self.worldScale = scale
                LinesJob(self)
            end
        end
        return
    end

    if not self.world or self.world.parent ~= view.canvas then
        if self.world then
            Trim(self.world, 0)
            TrimEdges(self.world, 0)
        end
        self.world = NewLayer(view.canvas)
        self.world.parent = view.canvas
    end
    -- Read again each map, since a zone's explored parts sit higher.
    pcall(self.world.frame.SetFrameLevel, self.world.frame,
        ns.MapMarkers.BaseLevel(view.canvas) + HeatUI.WORLD_ABOVE)

    local list, highest = Heat:Cells(view.mapID)
    local kept = Busiest(list, MAX_WORLD)
    local shape = HeatUI.Shape(kept, highest, view.width / Heat.GRID, view.height / Heat.GRID)
    shape.lines = HeatUI.Lines(shape, MAX_WORLD_EDGES)
    shape.colours = HeatUI.StepColours(Heat:Level())
    self.worldKey = key
    self.worldShape = shape
    self.worldScale = select(3, HeatUI.PixelUnits(self.world.frame))
    self.job = {
        layer = self.world, fills = shape.fills, index = 0,
        lines = shape.lines, edgeIndex = 0, colours = shape.colours,
    }
end

--- Place the next few pieces of a long list, then its lines.
function HeatUI:Slice()
    local job = self.job
    if not job then return end
    local frame = job.layer.frame

    local most = math.min(#job.fills, MAX_WORLD_PIECES)
    if job.index < most then
        local last = math.min(most, job.index + SLICE)
        for index = job.index + 1, last do
            local fill = job.fills[index]
            local piece = Piece(job.layer, index)
            local colour = job.colours[fill.step]
            colour.step = fill.step
            Dress(piece, fill.kind, fill.quad, colour, nil, fill.fade)
            piece:ClearAllPoints()
            piece:SetPoint("TOPLEFT", frame, "TOPLEFT", fill.x1, -fill.y1)
            piece:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", fill.x2, -fill.y2)
            piece:Show()
        end
        job.index = last
        return
    end
    if not job.trimmed then
        Trim(job.layer, most)
        job.trimmed = true
        return
    end

    -- Then the lines, a few a frame, at the width the zoom wants.
    local per4k, perPixel = HeatUI.PixelUnits(frame)
    local total = #job.lines
    local done = math.min(total, job.edgeIndex + SLICE)
    local placed = job.edgeIndex
    for index = job.edgeIndex + 1, done do
        local spec = job.lines[index]
        local style = HeatUI.STROKES[spec.style]
        local width, out = Measure(style, per4k, perPixel)
        local x1, y1, x2, y2 = HeatUI.LineEnds(spec, out)
        local line = Edge(job.layer, index)
        if not line then
            done = total
            break
        end
        if x1 then
            DressEdge(line, style)
            line:SetStartPoint("TOPLEFT", frame, x1, -y1)
            line:SetEndPoint("TOPLEFT", frame, x2, -y2)
            line:SetThickness(width)
            line:Show()
        else
            line:Hide()
        end
        placed = index
    end
    job.edgeIndex = done

    if done >= total then
        TrimEdges(job.layer, placed)
        self.job = nil
    end
end

--------------------------------------------------------------------------------
-- Minimap
--------------------------------------------------------------------------------

--- Which way you face when the minimap turns with you, else nil.
local function Facing()
    if type(GetCVar) ~= "function" then return nil end
    local ok, rotate = pcall(GetCVar, "rotateMinimap")
    if not (ok and rotate == "1") then return nil end
    if type(GetPlayerFacing) ~= "function" then return nil end
    local gotFacing, facing = pcall(GetPlayerFacing)
    return gotFacing and ns.Harvest.ReadableNumber(facing) or nil
end

local function IsSquare()
    if type(GetMinimapShape) ~= "function" then return false end
    local ok, shape = pcall(GetMinimapShape)
    return ok and shape == "SQUARE"
end

function HeatUI:ClearMinimap()
    self.minimapKey = nil
    if self.minimap then
        if self.minimap.used > 0 then Trim(self.minimap, 0) end
        if (self.minimap.edgesUsed or 0) > 0 then TrimEdges(self.minimap, 0) end
        if self.minimap.bars then
            for _, bar in ipairs(self.minimap.bars) do bar:Hide() end
        end
    end
end

--- Cut a segment to the part inside the minimap: a circle of radius `reach`
--- or a square of half width `reach` round its middle. Nil when none is.
function HeatUI.ClipToMinimap(x1, y1, x2, y2, reach, square)
    if square then
        -- Liang and Barsky's cut against the four sides.
        local t0, t1 = 0, 1
        local dx, dy = x2 - x1, y2 - y1
        for _, side in ipairs({ { -dx, x1 + reach }, { dx, reach - x1 }, { -dy, y1 + reach }, { dy, reach - y1 } }) do
            local p, q = side[1], side[2]
            if p == 0 then
                if q < 0 then return nil end
            else
                local t = q / p
                if p < 0 then
                    if t > t1 then return nil end
                    if t > t0 then t0 = t end
                else
                    if t < t0 then return nil end
                    if t < t1 then t1 = t end
                end
            end
        end
        return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
    end
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    local b = 2 * (x1 * dx + y1 * dy)
    local c = x1 * x1 + y1 * y1 - reach * reach
    if a == 0 then
        if c <= 0 then return x1, y1, x2, y2 end
        return nil
    end
    local disc = b * b - 4 * a * c
    if disc <= 0 then return nil end
    local root = math.sqrt(disc)
    local t0 = math.max(0, (-b - root) / (2 * a))
    local t1 = math.min(1, (-b + root) / (2 * a))
    if t1 <= t0 then return nil end
    return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
end

--- A bar (a thick line) for a turning minimap's wash; nil with no lines.
local function Bar(layer, index)
    layer.bars = layer.bars or {}
    local bar = layer.bars[index]
    if bar then return bar end
    if type(layer.frame.CreateLine) ~= "function" then return nil end
    local ok, line = pcall(layer.frame.CreateLine, layer.frame, nil, "ARTWORK")
    if not (ok and line) then return nil end
    layer.bars[index] = line
    return line
end

function HeatUI:DrawMinimap()
    if not (Minimap and Heat.MinimapOn() and HeatUI.Tracking()) then
        self:ClearMinimap()
        return
    end

    local mapID, px, py = ns.Harvest:PlayerMapPosition()
    if not mapID then
        self:ClearMinimap()
        return
    end

    local radius = ns.MapMarkers.MinimapRadius()
    local okSize, size = pcall(Minimap.GetWidth, Minimap)
    size = okSize and ns.Harvest.ReadableNumber(size) or nil
    local width, height = ns.Gathering.MapSize(mapID)
    if not (radius and size and width and height) then
        self:ClearMinimap()
        return
    end

    local facing, square = Facing(), IsSquare()

    -- A few yards of walking is not worth drawing again.
    local key = ("%d|%.3f|%.3f|%s|%s|%s|%s|%d|%d|%s"):format(mapID, px, py,
        tostring(facing and ("%.2f"):format(facing)), tostring(square), tostring(radius),
        tostring(size), Heat.version, Heat:Level(), Heat:TargetKey())
    if key == self.minimapKey then return end

    if not self.minimap then
        local okLevel, level = pcall(Minimap.GetFrameLevel, Minimap)
        level = (okLevel and tonumber(level) or 1) + HeatUI.MINIMAP_ABOVE
        self.minimap = NewLayer(Minimap, level)
        -- The round minimap cuts the wash to its own shape.
        local frame = self.minimap.frame
        if type(frame.CreateMaskTexture) == "function" then
            local ok, mask = pcall(frame.CreateMaskTexture, frame, nil, "ARTWORK")
            if ok and mask then
                pcall(mask.SetTexture, mask, ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                mask:SetAllPoints(Minimap)
                self.minimap.roundMask = mask
            end
        end
    end
    local layer = self.minimap

    -- The shape, laid out once a map, target and strength, in yards.
    local shapeKey = mapID .. "|" .. Heat:TargetKey() .. "|" .. Heat.version .. "|" .. Heat:Level()
    if self.minimapShapeKey ~= shapeKey then
        self.minimapShapeKey = shapeKey
        local list, highest = Heat:Cells(mapID)
        local shape = HeatUI.Shape(list, highest, width / Heat.GRID, height / Heat.GRID)
        shape.lines = HeatUI.Lines(shape, MAX_MINIMAP_EDGES * 4)
        shape.colours = HeatUI.StepColours(Heat:Level(), MINIMAP_SHARE)
        self.minimapShape = shape
    end
    local shape = self.minimapShape

    local half = size / 2
    local scale = half / radius
    local mx, my = px * width, py * height
    local cos, sin = 1, 0
    if facing then cos, sin = math.cos(facing), math.sin(facing) end
    -- Yards on the map to the minimap, from its middle, y up.
    local function To(x, y)
        local east, north = x - mx, my - y
        if facing then east, north = east * cos + north * sin, north * cos - east * sin end
        return east * scale, north * scale
    end
    local reach = half
    local function Near(fill)
        local ax, ay = To(fill.x1, fill.y1)
        local bx, by = To(fill.x2, fill.y2)
        local nearX = math.max(math.min(ax, bx), math.min(0, math.max(ax, bx)))
        local nearY = math.max(math.min(ay, by), math.min(0, math.max(ay, by)))
        if square or facing then
            return math.abs(nearX) < reach and math.abs(nearY) < reach
        end
        return nearX * nearX + nearY * nearY < reach * reach
    end

    -- The wash.
    local used, bars = 0, 0
    for _, fill in ipairs(shape.fills) do
        if used >= MAX_MINIMAP_PIECES then break end
        if Near(fill) then
            local colour = shape.colours[fill.step]
            colour.step = fill.step
            if facing then
                -- A turning minimap: plain parts only, as bars that turn,
                -- and only those wholly inside it.
                if fill.kind == "rect" then
                    local inside = true
                    for _, at in ipairs({ { fill.x1, fill.y1 }, { fill.x2, fill.y1 }, { fill.x1, fill.y2 }, { fill.x2, fill.y2 } }) do
                        local x, y = To(at[1], at[2])
                        if x * x + y * y > (reach * 0.94) ^ 2 then inside = false end
                    end
                    if inside then
                        local bar = Bar(layer, bars + 1)
                        if bar then
                            bars = bars + 1
                            local midY = (fill.y1 + fill.y2) / 2
                            local x1, y1 = To(fill.x1, midY)
                            local x2, y2 = To(fill.x2, midY)
                            bar:SetColorTexture(colour[1], colour[2], colour[3], colour[4])
                            pcall(bar.SetDrawLayer, bar, "ARTWORK", -4 + fill.step)
                            bar:SetStartPoint("CENTER", Minimap, x1, y1)
                            bar:SetEndPoint("CENTER", Minimap, x2, y2)
                            bar:SetThickness((fill.y2 - fill.y1) * scale)
                            bar:Show()
                            used = used + 1
                        end
                    end
                end
            else
                local left, top = To(fill.x1, fill.y1)
                local right, bottom = To(fill.x2, fill.y2)
                local crop
                if square then
                    -- Cut to the square, the texture with it.
                    local cl, cr = math.max(left, -reach), math.min(right, reach)
                    local ct, cb = math.min(top, reach), math.max(bottom, -reach)
                    if cr > cl and ct > cb then
                        crop = { (cl - left) / (right - left), (cr - left) / (right - left),
                            (top - ct) / (top - bottom), (top - cb) / (top - bottom) }
                        left, right, top, bottom = cl, cr, ct, cb
                    else
                        crop = false
                    end
                end
                if crop ~= false then
                    used = used + 1
                    local piece = Piece(layer, used)
                    -- Only the round minimap cuts by the mask.
                    if not square and layer.roundMask and not piece.masked then
                        piece.masked = pcall(piece.AddMaskTexture, piece, layer.roundMask)
                    elseif square and piece.masked and layer.roundMask then
                        pcall(piece.RemoveMaskTexture, piece, layer.roundMask)
                        piece.masked = nil
                    end
                    local textured = fill.kind ~= "rect" and fill.kind ~= "fade"
                    Dress(piece, fill.kind, fill.quad, colour, textured and crop or nil, fill.fade)
                    piece:ClearAllPoints()
                    piece:SetPoint("TOPLEFT", Minimap, "CENTER", left, top)
                    piece:SetPoint("BOTTOMRIGHT", Minimap, "CENTER", right, bottom)
                    piece:Show()
                end
            end
        end
    end
    if facing then Trim(layer, 0) else Trim(layer, used) end
    for index = (facing and bars or 0) + 1, #(layer.bars or {}) do layer.bars[index]:Hide() end

    -- The lines, cut at the minimap's rim.
    local per4k, perPixel = HeatUI.PixelUnits(Minimap)
    local placed = 0
    for _, spec in ipairs(shape.lines) do
        if placed >= MAX_MINIMAP_EDGES then break end
        local style = HeatUI.STROKES[spec.style]
        local lineWidth, out = Measure(style, per4k, perPixel)
        -- The offset is in screen units; in yards it is that over the scale.
        local x1, y1, x2, y2 = HeatUI.LineEnds(spec, out / scale)
        if x1 then
            local ax, ay = To(x1, y1)
            local bx, by = To(x2, y2)
            ax, ay, bx, by = HeatUI.ClipToMinimap(ax, ay, bx, by, reach * 0.98, square)
            if ax then
                local line = Edge(layer, placed + 1)
                if not line then break end
                placed = placed + 1
                DressEdge(line, style, MINIMAP_LINE_SHARE)
                line:SetStartPoint("CENTER", Minimap, ax, ay)
                line:SetEndPoint("CENTER", Minimap, bx, by)
                line:SetThickness(lineWidth)
                line:Show()
            end
        end
    end
    TrimEdges(layer, placed)

    self.minimapKey = key
end


--------------------------------------------------------------------------------
-- What the world map shows (Show on Map)
--------------------------------------------------------------------------------

-- A card in the house frame in the world map's top left corner while the
-- glow is for one mob or item (the owner picked the gold rim look,
-- 2026-10-18): the item's icon and name in its rarity
-- colour under a small Showing heading, the mobs behind an item's glow in
-- dark glass rows with their rate on the right, the colour key and a solid
-- gold Stop Tracking. Our own frame, a child of the map so it comes and
-- goes with it; nothing on the map is written. It sits in the top left
-- corner until dragged, then where it was left (heatCardX, heatCardY, from
-- the map's top left; never rename them), kept inside the map, rim and
-- all. It starts at 70% of its full size and wears the house size grip
-- beside its bottom right corner (the owner, 2026-11-18: too big on the
-- small map), 50% to 150%, saved as heatCardScale (never rename it).

-- Mobs listed under an item, the likeliest first.
HeatUI.KEY_MOST = 5

-- The colour key's height, and its three steps' gold, deeper than on the
-- map and further apart, since the card behind them is near black.
HeatUI.KEY_HEIGHT = 8
HeatUI.KEY_ALPHAS = { 0.28, 0.52, 0.85 }

local PANEL_WIDTH = 262
local INSET = 12       -- the card's contents, clear of the rim
local ICON = 32
local ROW_HEIGHT = 20

-- The card's first size, in percent of its full size.
HeatUI.CARD_SIZE = 70

--- The card's size in percent: the one dragged to, else the first size.
function HeatUI.CardSize()
    local Widgets = ns.Widgets
    local saved = ns.db and ns.db.heatCardScale
    if Widgets and Widgets.ClampSize then return Widgets.ClampSize(saved or HeatUI.CARD_SIZE) end
    return tonumber(saved) or HeatUI.CARD_SIZE
end

-- How much smaller or bigger the card is drawn than the map area it sits
-- in: its own size, as the two effective scales say.
local function CardRatio(card, corner)
    local ok, ratio = pcall(function()
        return (card:GetEffectiveScale() or 1) / (corner:GetEffectiveScale() or 1)
    end)
    if ok and type(ratio) == "number" and ratio > 0 and ratio == ratio then return ratio end
    return 1
end

-- How far the corners reach past the card's edges, so the card
-- is kept whole inside the map.
local function Reach(card)
    if card.trim and ns.Titanforged and ns.Titanforged.Reach then
        local ok, left, right, top, bottom = pcall(ns.Titanforged.Reach, card.trim)
        if ok then return left or 0, right or 0, top or 0, bottom or 0 end
    end
    return 0, 0, 0, 0
end

-- Two rows of three gold dots at the top right: the card can be dragged.
local function Grip(card)
    local Theme = ns.Theme
    local grip = CreateFrame("Frame", nil, card)
    grip:SetSize(14, 9)
    grip:SetPoint("TOPRIGHT", -10, -10)
    grip.dots = {}
    for row = 0, 1 do
        for column = 0, 2 do
            local dot = grip:CreateTexture(nil, "ARTWORK")
            dot:SetSize(2, 2)
            dot:SetPoint("TOPLEFT", column * 5 + 1, -(row * 5 + 1))
            dot:SetColorTexture(Theme.Unpack("accent", 0.8))
            grip.dots[#grip.dots + 1] = dot
        end
    end
    return grip
end

local function Card(map)
    local L = ns.L
    local Theme = ns.Theme

    local card = CreateFrame("Frame", nil, map)
    card.background = Theme.Fill(card, "window")
    card:SetWidth(PANEL_WIDTH)
    card:SetFrameStrata("HIGH")
    card:EnableMouse(true)
    card:SetMovable(true)
    card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", function(self) self:StartMoving() end)
    card:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        HeatUI:KeepCardPlace()
    end)

    if ns.Titanforged then
        card.trim = ns.Titanforged:Dress(card, { title = L["Kill Heat"], unnamed = true, level = 10 })
    else
        Theme.Border(card, "borderLit")
    end
    card.grip = Grip(card)

    card.icon = Theme.CreateItemIcon(card, ICON)
    card.iconEdge = CreateFrame("Frame", nil, card)
    card.iconEdge:SetPoint("TOPLEFT", card.icon, "TOPLEFT", -1, 1)
    card.iconEdge:SetPoint("BOTTOMRIGHT", card.icon, "BOTTOMRIGHT", 1, -1)
    Theme.Border(card.iconEdge, "metal")

    card.heading = Theme.CreateLabel(card, "tiny", "muted")
    card.heading:SetText(L["Showing"]:upper())
    card.name = Theme.CreateLabel(card, "large", "accentHi")
    card.name:SetWordWrap(true)

    -- The item's mobs sit in a well, a dark glass row each.
    card.well = Theme.CreatePanel(card, "well", "border")
    if Theme.Recess then Theme.Recess(card.well) end
    card.rows = {}

    card.empty = Theme.CreateLabel(card, "small", "muted")
    card.empty:SetWordWrap(true)
    card.empty:SetText(L["Kill a few first and it will show here."])

    -- The colour key: the wash's three steps in gold, deeper to the right,
    -- inside the shape's gold edge, the busiest with its pale edge.
    card.bar = CreateFrame("Frame", nil, card)
    card.bar:SetHeight(HeatUI.KEY_HEIGHT)
    Theme.Border(card.bar, "accent", HeatUI.STROKES.edge.alpha)
    card.bar.parts = {}
    for index, step in ipairs(HeatUI.STEPS) do
        local part = CreateFrame("Frame", nil, card.bar)
        part.fill = part:CreateTexture(nil, "ARTWORK")
        if index == #HeatUI.STEPS then
            part.fill:SetPoint("TOPLEFT", 1, -1)
            part.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        else
            part.fill:SetAllPoints(part)
        end
        part.fill:SetColorTexture(Theme.Unpack("accent", HeatUI.KEY_ALPHAS[index] or step))
        if index == #HeatUI.STEPS then
            Theme.Border(part, "accentHi", HeatUI.STROKES.busy.alpha)
        end
        card.bar.parts[index] = part
    end
    card.bar:SetScript("OnSizeChanged", function(bar, width)
        -- Inside the bar's own edge.
        local each = ((tonumber(width) or 0) - 2) / #bar.parts
        for index, part in ipairs(bar.parts) do
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", 1 + (index - 1) * each, -1)
            part:SetSize(each, HeatUI.KEY_HEIGHT - 2)
        end
    end)

    card.little = Theme.CreateLabel(card, "small", "muted")
    card.little:SetText(L["Seen here a little"])
    card.best = Theme.CreateLabel(card, "small", "muted", "RIGHT")
    card.best:SetText(L["Your best spot"])

    card.all = ns.Widgets.CreateButton(card, L["Stop Tracking"], function()
        Heat:ShowAll()
    end, { primary = true, width = PANEL_WIDTH - INSET * 2, height = 24 })

    -- The house size grip, hung beside the bottom right corner. A drag
    -- moves the card on the screen; let go, it is anchored in the map again.
    local Widgets = ns.Widgets
    if Widgets and Widgets.CreateSizeGrip then
        card.sizeGrip = Widgets.CreateSizeGrip(card, {
            beside = true,
            name = "panel",
            default = HeatUI.CARD_SIZE,
            get = function() return HeatUI.CardSize() end,
            save = function(percent) if ns.db then ns.db.heatCardScale = percent end end,
            done = function() HeatUI:KeepCardPlace() end,
        })
    end
    pcall(card.SetScale, card, HeatUI.CardSize() / 100)

    card:Hide()
    return card
end

-- One dark glass row in the well: the mob on the left, its rate on the right.
local function Row(card, index)
    local Theme = ns.Theme
    local row = card.rows[index]
    if row then return row end

    row = CreateFrame("Frame", nil, card.well)
    row:SetHeight(ROW_HEIGHT)
    row.fill = Theme.Fill(row, index % 2 == 1 and "glass" or "glassAlt")
    row.line = row:CreateTexture(nil, "BORDER")
    row.line:SetPoint("BOTTOMLEFT")
    row.line:SetPoint("BOTTOMRIGHT")
    row.line:SetHeight(1)
    row.line:SetColorTexture(Theme.Unpack("border", 0.6))
    row.rate = Theme.CreateLabel(row, "small", "accent", "RIGHT")
    row.rate:SetPoint("RIGHT", -8, 0)
    row.mob = Theme.CreateLabel(row, "small", "accentHi")
    row.mob:SetPoint("LEFT", 8, 0)
    row.mob:SetPoint("RIGHT", row.rate, "LEFT", -8, 0)
    card.rows[index] = row
    return row
end

-- The map area the card sits in and is kept inside.
local function CardCorner(map)
    local container = rawget(map, "ScrollContainer")
    return type(container) == "table" and container or map
end

-- The nearest the card's top left may come to the corner's, and how far it
-- may go, so it stays inside with its corners.
local function CardRoom(card, corner)
    local left, right, top, bottom = Reach(card)
    -- The size grip hangs past the right edge too.
    if card.sizeGrip then right = math.max(right, (ns.Widgets.SIZE_GRIP or 20) + 3) end
    -- The card's own lengths, in the map area's.
    local ratio = CardRatio(card, corner)
    left, right, top, bottom = left * ratio, right * ratio, top * ratio, bottom * ratio
    local minX, minY = 8 + left, 8 + top
    local okW, width = pcall(corner.GetWidth, corner)
    local okH, height = pcall(corner.GetHeight, corner)
    local roomX = math.max(0, ((okW and tonumber(width)) or 0) - (card:GetWidth() or 0) * ratio - 8 - right)
    local roomY = math.max(0, ((okH and tonumber(height)) or 0) - (card:GetHeight() or 0) * ratio - 8 - bottom)
    return roomX, roomY, minX, minY
end

--- Put the card where it was left, or the top left corner, inside the map.
function HeatUI:PlaceCard()
    local card, map = self.card, _G.WorldMapFrame
    if not (card and type(map) == "table") then return end
    local corner = CardCorner(map)
    local roomX, roomY, minX, minY = CardRoom(card, corner)
    local x = tonumber(ns.db and ns.db.heatCardX) or minX
    local y = tonumber(ns.db and ns.db.heatCardY) or minY
    if roomX > 0 then x = math.min(math.max(x, minX), roomX) end
    if roomY > 0 then y = math.min(math.max(y, minY), roomY) end
    -- The card's offsets are in its own size, the saved spot in the map's.
    local ratio = CardRatio(card, corner)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", corner, "TOPLEFT", x / ratio, -y / ratio)
end

--- Set Default (Window Spots): the card back in the top left corner at
--- its first size.
function HeatUI:ResetCard()
    if ns.db then ns.db.heatCardX, ns.db.heatCardY, ns.db.heatCardScale = nil, nil, nil end
    local card = self.card
    if card then
        pcall(card.SetScale, card, HeatUI.CardSize() / 100)
        self:PlaceCard()
    end
end

if ns.SharedWindow and ns.SharedWindow.AddSpotReset then
    pcall(ns.SharedWindow.AddSpotReset, "farmer.heatcard", function() HeatUI:ResetCard() end)
end

--- After a drag: keep where the card was left, as an offset from the map's
--- top left, and anchor it there again.
function HeatUI:KeepCardPlace()
    local card, map = self.card, _G.WorldMapFrame
    if not (card and type(map) == "table" and ns.db) then return end
    local corner = CardCorner(map)
    local ok, left, top, cornerLeft, cornerTop = pcall(function()
        local cardScale = card:GetEffectiveScale() or 1
        local cornerScale = corner:GetEffectiveScale() or 1
        return (card:GetLeft() or 0) * cardScale / cornerScale, (card:GetTop() or 0) * cardScale / cornerScale,
            corner:GetLeft() or 0, corner:GetTop() or 0
    end)
    if ok then
        ns.db.heatCardX = math.floor(left - cornerLeft + 0.5)
        ns.db.heatCardY = math.floor(cornerTop - top + 0.5)
    end
    self:PlaceCard()
end

--- Has the glow anywhere to show? False until a kill of what it is for was
--- kept with its spot.
function HeatUI.HasGlow()
    local item = Heat.item
    if item then return Heat:ItemHasSpots(item.name) end
    for _, mob in ipairs(Heat:MobNames()) do
        if Heat:HasSpots(mob) then return true end
    end
    return false
end

--- What the card shows: { name, item (true for an item), id, rows = { { mob,
--- rate } } }, the item's likeliest mobs, or nil when it is for every mob.
function HeatUI.CardText()
    local L = ns.L
    local item = Heat.item
    local names = item and {} or Heat:MobNames()
    local name = item and item.name or names[1]
    if not name then return nil end

    local rows = {}
    -- Several mobs on from the Zone Board: "3 mobs", then a row for each.
    if #names > 1 then
        name = L.Format("%d mobs", #names)
        for index = 1, math.min(#names, HeatUI.KEY_MOST) do
            rows[index] = { mob = names[index], rate = "" }
        end
    end
    if item then
        for index = 1, math.min(#item.mobs, HeatUI.KEY_MOST) do
            local entry = item.mobs[index]
            rows[index] = { mob = entry.mob,
                rate = L.Format("%s a kill", ns.Tracker.FormatChance(entry.chance * 100)) }
        end
    end

    local id
    if item and ns.DB and ns.DB.GetItem then
        local ok, known = pcall(ns.DB.GetItem, ns.DB, name)
        id = ok and type(known) == "table" and known.id or nil
    end
    return { name = name, item = item ~= nil, id = id, rows = rows }
end

function HeatUI:UpdateCard()
    local map = _G.WorldMapFrame
    local shows
    if Heat.WorldOn() and type(map) == "table" then shows = HeatUI.CardText() end

    local open = false
    if shows then
        local ok, shown = pcall(map.IsShown, map)
        open = ok and shown
    end

    if not open then
        if self.card then self.card:Hide() end
        self.cardKey = nil
        return
    end

    local key = Heat:TargetKey() .. "|" .. Heat.version
    if key == self.cardKey and self.card:IsShown() then return end
    self.cardKey = key

    if not self.card then self.card = Card(map) end

    local card = self.card
    local Theme = ns.Theme
    local width = PANEL_WIDTH - INSET * 2

    -- The heading: the item's icon, then Showing over its name. No name
    -- or plate above it (taken off 2026-12-02), so it starts near the top.
    local y = -14
    local textLeft = INSET
    if shows.item then
        if shows.id then
            Theme.SetItemIcon(card.icon, shows.id)
        else
            card.icon:SetTexture([[Interface\Icons\INV_Misc_QuestionMark]])
            card.icon:Show()
        end
        card.icon:ClearAllPoints()
        card.icon:SetPoint("TOPLEFT", INSET, y)
        card.iconEdge:Show()
        textLeft = INSET + ICON + 10
    else
        card.icon:Hide()
        card.iconEdge:Hide()
    end
    card.heading:ClearAllPoints()
    card.heading:SetPoint("TOPLEFT", textLeft, y - 1)
    card.heading:SetPoint("TOPRIGHT", -INSET - 18, y - 1)
    card.name:ClearAllPoints()
    card.name:SetPoint("TOPLEFT", textLeft, y - 14)
    card.name:SetPoint("TOPRIGHT", -INSET, y - 14)
    if shows.item then
        card.name:SetTextColor(Theme.Unpack("text"))
        card.name:SetText(ns.Util.ColorItemOr("text", shows.name, shows.id))
    else
        card.name:SetTextColor(Theme.Unpack("accentHi"))
        card.name:SetText(shows.name)
    end
    local nameHeight = card.name:GetStringHeight() or 16
    y = y - math.max(shows.item and ICON or 0, 14 + nameHeight) - 10

    -- The item's mobs, a dark glass row each.
    if #shows.rows > 0 then
        card.well:ClearAllPoints()
        card.well:SetPoint("TOPLEFT", INSET, y)
        card.well:SetSize(width, #shows.rows * ROW_HEIGHT + 2)
        for index, entry in ipairs(shows.rows) do
            local row = Row(card, index)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", card.well, "TOPLEFT", 1, -1 - (index - 1) * ROW_HEIGHT)
            row:SetPoint("TOPRIGHT", card.well, "TOPRIGHT", -1, -1 - (index - 1) * ROW_HEIGHT)
            row.mob:SetText(entry.mob)
            row.rate:SetText(entry.rate)
            row:Show()
        end
        for index = #shows.rows + 1, #card.rows do card.rows[index]:Hide() end
        card.well:Show()
        y = y - (#shows.rows * ROW_HEIGHT + 2) - 10
    else
        card.well:Hide()
    end

    if HeatUI.HasGlow() then
        card.empty:Hide()
    else
        card.empty:ClearAllPoints()
        card.empty:SetPoint("TOPLEFT", INSET, y)
        card.empty:SetPoint("TOPRIGHT", -INSET, y)
        card.empty:Show()
        y = y - (card.empty:GetStringHeight() or 14) - 10
    end

    -- The colour key.
    card.bar:ClearAllPoints()
    card.bar:SetPoint("TOPLEFT", INSET, y)
    card.bar:SetPoint("TOPRIGHT", -INSET, y)
    y = y - HeatUI.KEY_HEIGHT - 5
    card.little:ClearAllPoints()
    card.little:SetPoint("TOPLEFT", INSET, y)
    card.best:ClearAllPoints()
    card.best:SetPoint("TOPRIGHT", -INSET, y)
    y = y - 14 - 10

    card.all:ClearAllPoints()
    card.all:SetPoint("TOPLEFT", INSET, y)
    y = y - 24 - INSET

    card:SetHeight(-y)
    card:Show()
    self:PlaceCard()
end

--------------------------------------------------------------------------------
-- Driving
--------------------------------------------------------------------------------

--- Draw both again: after a switch, a setting or a kill.
function HeatUI:Refresh()
    if not ns.db then return end
    self.worldKey, self.minimapKey, self.cardKey = nil, nil, nil

    local ok, err = pcall(self.DrawWorld, self)
    if not ok then ns.Debug("heat world:", tostring(err)) end

    ok, err = pcall(self.DrawMinimap, self)
    if not ok then ns.Debug("heat minimap:", tostring(err)) end

    ok, err = pcall(self.UpdateCard, self)
    if not ok then ns.Debug("heat card:", tostring(err)) end
end

function HeatUI:Step(elapsed)
    -- A long list is laid out a few dots a frame.
    if self.job then
        local ok, err = pcall(self.Slice, self)
        if not ok then
            self.job = nil
            ns.Debug("heat slice:", tostring(err))
        end
    end

    self.since = (self.since or 0) + (elapsed or 0)
    if self.since < MINIMAP_STEP then return end
    self.since = 0

    local ok, err = pcall(self.DrawWorld, self)
    if not ok then ns.Debug("heat world:", tostring(err)) end

    ok, err = pcall(self.DrawMinimap, self)
    if not ok then ns.Debug("heat minimap:", tostring(err)) end

    ok, err = pcall(self.UpdateCard, self)
    if not ok then ns.Debug("heat card:", tostring(err)) end
end

function HeatUI:OnEnable()
    local driver = CreateFrame("Frame", nil, UIParent)
    driver:SetScript("OnUpdate", function(_, elapsed) HeatUI:Step(elapsed) end)
    driver:Show()
    self.driver = driver
end

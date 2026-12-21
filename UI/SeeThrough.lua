-- Blackthornes Farmer -- UI/SeeThrough.lua
-- See-through for the panels that stay on screen while you play, one setting
-- each (the owner asked 2026-10-16, after the Kills & Loot panel got it):
-- the goals panel, Where to farm, the rank-up board, the run recap and the
-- XP bar. It works as the Kills & Loot panel's does (UI/Tracker.lua, which
-- keeps its own): the panel's dark glass thins out so the world shows
-- through, every word gets a black shadow, and the glass comes back while
-- the mouse is on the panel.
--
-- Each panel's level is saved account wide, 0 (off, the default) to 3,
-- Some, More or Most clear, an index into LEVELS: `goalsSeeThrough`,
-- `goalSpotsSeeThrough`, `rankUpSeeThrough`, `recapSeeThrough`,
-- `xpBarSeeThrough` and `lootFeedSeeThrough` (Some unless picked, since the
-- loot feed is new and off until ticked), `routeWindowSeeThrough`, and the
-- Zone Board's `zoneBoardSeeThrough` (the owner asked 2026-11-18). Never
-- rename them; `zoneHuntSeeThrough` (the hunt window's, gone since the hunt
-- moved into the board) is left in saves, unread. Only each panel's own textures are
-- faded (texture SetAlpha), so no game frame is touched; gold edges, icons,
-- bars and glows stay as they are. A shadow a label already had is put back
-- when it is turned off.

local _, ns = ...
local L = ns.L

local SeeThrough = ns.NewModule("SeeThrough")

--- How much of each piece of glass stays, by level: Some, More, Most clear
--- (the same as the Kills & Loot panel's).
SeeThrough.LEVELS = { 0.5, 0.3, 0.15 }
--- The words the command takes, by level from 0.
SeeThrough.WORDS = { [0] = "off", "some", "more", "most" }
--- How often the mouse is looked for while see-through, in seconds.
SeeThrough.LOOK = 0.1
--- How long the glass takes to come back or go, in seconds.
SeeThrough.FADE = 0.2

--- The panels, by the word the command takes for each.
SeeThrough.PANELS = {
    goals = { key = "goalsSeeThrough", name = L["Goals panel"] },
    places = { key = "goalSpotsSeeThrough", name = L["Where to farm"] },
    rankup = { key = "rankUpSeeThrough", name = L["Your top 15"] },
    recap = { key = "recapSeeThrough", name = L["Run recap"] },
    xpbar = { key = "xpBarSeeThrough", name = L["XP bar"] },
    lootfeed = { key = "lootFeedSeeThrough", name = L["Loot Feed"] },
    route = { key = "routeWindowSeeThrough", name = L["Route Window"] },
    -- `last`: the level its round button brings back (More until picked).
    zoneboard = { key = "zoneBoardSeeThrough", name = L["Zone Board"], last = "zoneBoardSeeThroughLast" },
    -- The Level Up mini panel (UI/LevelUpMini.lua, 2026-12-05).
    levelup = { key = "levelUpMiniSeeThrough", name = L["Grind to 60"], last = "levelUpMiniLast" },
}
SeeThrough.ORDER = { "goals", "places", "rankup", "recap", "xpbar", "lootfeed", "route", "zoneboard", "levelup" }

-- Each panel's state: { frame, parts, watch, shown, solid }.
SeeThrough.states = {}
-- Each panel's round buttons (SeeThrough.Round), painted again on a change.
SeeThrough.rounds = {}

--- The panel's level, 0 (off) to #LEVELS.
function SeeThrough:Level(id)
    local panel = SeeThrough.PANELS[id]
    local level = panel and ns.db and tonumber(ns.db[panel.key])
    if not level or not SeeThrough.LEVELS[level] then return 0 end
    return level
end

function SeeThrough:On(id)
    return self:Level(id) > 0
end

--- The level the panel's round button brings back: the last one picked,
--- More until one is.
function SeeThrough:LastLevel(id)
    local panel = SeeThrough.PANELS[id]
    local last = panel and panel.last and ns.db and tonumber(ns.db[panel.last])
    if last and SeeThrough.LEVELS[last] then return last end
    return 2
end

--- The round button: Off, or back to the last level.
function SeeThrough:Flip(id)
    local panel = SeeThrough.PANELS[id]
    if not panel or not ns.db then return end
    if self:On(id) then
        if panel.last then ns.db[panel.last] = self:Level(id) end
        self:Set(id, 0, "round")
    else
        self:Set(id, self:LastLevel(id), "round")
    end
    if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
end

--------------------------------------------------------------------------------
-- The round button
--------------------------------------------------------------------------------

local ROUND = [[Interface\CharacterFrame\TempPortraitAlphaMask]]

--- The round See-Through button on a panel that stays up while you play
--- (Grind to 60's mini panel, Kills & Loot and the Zone Board; the owner,
--- 2026-12-10): a dark disc with a ring on it, empty while off and with its
--- left half filled in gold while the panel is see-through (2026-12-21,
--- HouseKit.SeeMark; before its art, the half was always gold and only
--- brightened). In the house look it is a gold gem like the lock and fold
--- gems beside it, its ring and half in their dark ink. A click calls opts.flip(); opts.on() says whether
--- it is on; opts.size (16). button:Paint() puts it in step after a change
--- made elsewhere. With opts.id (a panel in PANELS) it flips that panel and
--- follows its level however it is changed.
function SeeThrough.Round(parent, opts)
    opts = opts or {}
    local Theme = ns.Theme
    local id = opts.id
    if id then
        opts.on = opts.on or function() return SeeThrough:On(id) end
        opts.flip = opts.flip or function() SeeThrough:Flip(id) end
    end
    local size = tonumber(opts.size) or 16
    local face = size * 13 / 16
    local round = CreateFrame("Button", nil, parent)
    round:SetSize(size, size)
    round.back = round:CreateTexture(nil, "ARTWORK")
    round.back:SetAllPoints()
    round.back:SetTexture(ROUND)
    round.back:SetVertexColor(Theme.Unpack("border"))
    round.face = round:CreateTexture(nil, "ARTWORK", nil, 1)
    round.face:SetPoint("CENTER")
    round.face:SetSize(face, face)
    round.face:SetTexture(ROUND)
    round.face:SetVertexColor(Theme.Unpack("glass"))
    round.half = round:CreateTexture(nil, "ARTWORK", nil, 2)
    round.half:SetPoint("LEFT", round.face, "LEFT", 0, 0)
    round.half:SetSize(face / 2, face)
    round.half:SetTexture(ROUND)
    round.half:SetTexCoord(0, 0.5, 0, 1)
    local kit = ns.HouseKit
    if kit and kit.SeeMark then kit.SeeMark(round, size, { gem = true }) end
    function round:Paint()
        local ok, on = pcall(opts.on or function() return false end)
        on = ok and on == true
        if kit and kit.PaintSee then
            kit.PaintSee(self, on)
        else
            self.half:SetVertexColor(Theme.Unpack(on and "accentHi" or "accent"))
            self.half:SetAlpha(on and 1 or 0.75)
        end
    end
    round:SetScript("OnClick", function()
        if opts.flip then opts.flip() end
        round:Paint()
    end)
    round:SetScript("OnEnter", function(self)
        if kit and kit.LightSee then kit.LightSee(self, true) else self.back:SetVertexColor(Theme.Unpack("accent")) end
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["See-Through:"], Theme.Unpack("heading"))
        GameTooltip:Show()
    end)
    round:SetScript("OnLeave", function(self)
        if kit and kit.LightSee then kit.LightSee(self, false) else self.back:SetVertexColor(Theme.Unpack("border")) end
        if GameTooltip then GameTooltip:Hide() end
    end)
    round:Paint()
    if id then
        local list = SeeThrough.rounds[id] or {}
        SeeThrough.rounds[id] = list
        list[#list + 1] = round
    end
    return round
end

local function State(id)
    local state = SeeThrough.states[id]
    if not state then
        state = { parts = {}, shown = 1 }
        SeeThrough.states[id] = state
    end
    return state
end

--------------------------------------------------------------------------------
-- Shadows under the words
--------------------------------------------------------------------------------

-- The shadow each label had before, so turning it off puts that back.
local before = setmetatable({}, { __mode = "k" })

local function ShadeText(region, on)
    if type(region) ~= "table" or type(region.GetObjectType) ~= "function" then return end
    local ok, kind = pcall(region.GetObjectType, region)
    if not ok or kind ~= "FontString" then return end
    if on then
        if ns.Theme.HasOwnLook(region) then return end
        if not before[region] then
            local okOffset, x, y = pcall(region.GetShadowOffset, region)
            local okColor, r, g, b, a = pcall(region.GetShadowColor, region)
            before[region] = {
                x = okOffset and tonumber(x) or 0, y = okOffset and tonumber(y) or 0,
                r = okColor and tonumber(r) or 0, g = okColor and tonumber(g) or 0,
                b = okColor and tonumber(b) or 0, a = okColor and tonumber(a) or 1,
            }
        end
        pcall(region.SetShadowColor, region, 0, 0, 0, 1)
        pcall(region.SetShadowOffset, region, 1, -1)
    else
        local was = before[region]
        if not was then return end
        before[region] = nil
        pcall(region.SetShadowColor, region, was.r, was.g, was.b, was.a)
        pcall(region.SetShadowOffset, region, was.x, was.y)
    end
end

--- One word's shadow on or off (Theme.KeepOwnLook calls this).
function SeeThrough.ShadeWord(region, on) ShadeText(region, on) end

--- A black shadow under every word in `frame` and the frames inside it.
function SeeThrough.ShadeAll(frame, on)
    if type(frame) ~= "table" then return end
    if type(frame.GetRegions) == "function" then
        local regions = { pcall(frame.GetRegions, frame) }
        for i = 2, #regions do ShadeText(regions[i], on) end
    end
    if type(frame.GetChildren) == "function" then
        local children = { pcall(frame.GetChildren, frame) }
        for i = 2, #children do SeeThrough.ShadeAll(children[i], on) end
    end
end

--------------------------------------------------------------------------------
-- The glass
--------------------------------------------------------------------------------

--- Keep a piece of the panel's glass, to thin out while see-through.
--- `floor` is the least of it that ever stays (a picked row's gold).
--- `keepBare` true: it stays whole while Panel Style leaves the panel bare
--- (a button's face, shown only under the mouse then).
function SeeThrough:AddGlass(id, texture, floor, keepBare)
    if not texture then return texture end
    -- A button's face that fades: its words go over the world with it.
    local label = rawget(texture, "plateLabel")
    if label then ns.Theme.KeepOwnLook(label, false) end
    local state = State(id)
    local part = { texture = texture, floor = floor or 0, keepBare = keepBare and true or nil }
    state.parts[#state.parts + 1] = part
    -- A line made while the panel is see-through starts that way.
    if state.shown < 1 then
        pcall(texture.SetAlpha, texture, math.max(state.shown, SeeThrough.Least(state, part)))
    end
    return texture
end

--- The least of a piece of glass that stays: its floor, or none while
--- bare, or all of it while bare for a piece kept whole.
function SeeThrough.Least(state, part)
    if state.bare then return part.keepBare and 1 or 0 end
    return part.floor
end

--- A row or card the panel made after it was built: its words get the
--- shadow too while the panel is see-through.
function SeeThrough:Grew(id, frame)
    if self:On(id) or self:Bare(id) then SeeThrough.ShadeAll(frame, true) end
    local state = State(id)
    if state.bare or (self:On(id) and not state.solid) then ns.Theme.WordsOverWorld(frame, true) end
end

--- Every piece of the panel's glass at `shown` (1 is the usual dark glass).
function SeeThrough:SetGlass(id, shown)
    local state = State(id)
    state.shown = shown
    for _, part in ipairs(state.parts) do
        pcall(part.texture.SetAlpha, part.texture, math.max(shown, SeeThrough.Least(state, part)))
    end
end

--- True while Panel Style's Borderless leaves this panel bare.
function SeeThrough:Bare(id)
    return ns.PanelStyle ~= nil and ns.PanelStyle:Covers(id) or false
end

local function MouseOn(state)
    local frame = state.frame
    if not frame or type(frame.IsMouseOver) ~= "function" then return false end
    local ok, over = pcall(frame.IsMouseOver, frame)
    return ok and over == true
end

--- Blend the glass toward solid (mouse on the panel) or see-through.
function SeeThrough:Fade(id, solid)
    local state = State(id)
    local level = self:Level(id)
    local target = (solid or level == 0) and 1 or SeeThrough.LEVELS[level]
    state.solid = solid
    -- Brighter, outlined words while the world shows through; their own
    -- look once the glass comes back.
    if state.frame then ns.Theme.WordsOverWorld(state.frame, target < 1) end
    ns.Motion:Blend(state, "seeThrough", target, SeeThrough.FADE,
        function(value) SeeThrough:SetGlass(id, value) end)
end

--- Hand the panel over, once it is built: a watcher that brings the glass
--- back under the mouse runs only while the panel shows and is see-through.
function SeeThrough:Attach(id, frame)
    if not frame then return end
    local state = State(id)
    state.frame = frame
    state.watch = CreateFrame("Frame", nil, frame)
    state.watch.wait = 0
    ns.Motion:SetValue(state, "seeThrough", 1)
    self:Apply(id)
end

--- Put the panel in step with its setting: the glass, the shadows and the
--- mouse watcher.
function SeeThrough:Apply(id)
    local state = SeeThrough.states[id]
    if not state or not state.frame or not state.watch then return end

    -- Panel Style's Borderless (UI/PanelStyle.lua): no glass at all,
    -- the mouse brings none back, and every word keeps its shadow.
    if self:Bare(id) then
        state.watch:SetScript("OnUpdate", nil)
        state.solid = nil
        state.bare = true
        ns.Motion:Stop(state, "seeThrough")
        ns.Motion:SetValue(state, "seeThrough", 0)
        SeeThrough.ShadeAll(state.frame, true)
        ns.Theme.WordsOverWorld(state.frame, true)
        self:SetGlass(id, 0)
        return
    end
    state.bare = nil

    local on = self:On(id)

    SeeThrough.ShadeAll(state.frame, on)
    if on then
        self:Fade(id, MouseOn(state))
        state.watch:SetScript("OnUpdate", function(watch, elapsed)
            watch.wait = watch.wait - (tonumber(elapsed) or 0)
            if watch.wait > 0 then return end
            watch.wait = SeeThrough.LOOK
            local over = MouseOn(state)
            if over ~= state.solid then SeeThrough:Fade(id, over) end
        end)
    else
        state.watch:SetScript("OnUpdate", nil)
        state.solid = nil
        ns.Theme.WordsOverWorld(state.frame, false)
        ns.Motion:Stop(state, "seeThrough")
        ns.Motion:SetValue(state, "seeThrough", 1)
        self:SetGlass(id, 1)
    end
end

--- Set the panel's level, 0 (off) to #LEVELS. `by` is "round" when the
--- panel's round button asked.
function SeeThrough:Set(id, level, by)
    local panel = SeeThrough.PANELS[id]
    level = tonumber(level)
    if not panel or not level or (level ~= 0 and not SeeThrough.LEVELS[level]) then return false end
    ns.db[panel.key] = level
    if ns.PanelStyle then
        if by == "round" and level == 0 then
            -- The round button's Off takes away the box it brought.
            ns.PanelStyle:FreeBox(id)
        else
            -- A panel bare by default gets its box back, so the pick shows.
            ns.PanelStyle:KeepBox(id, by)
        end
    end
    self:Apply(id)
    for _, round in ipairs(SeeThrough.rounds[id] or {}) do round:Paint() end
    return true
end

--------------------------------------------------------------------------------
-- The command
--------------------------------------------------------------------------------

--- The levels' names as a player reads them, from 0 (off).
function SeeThrough.Names()
    return { [0] = L["Off"], L["Some"], L["More"], L["Most"] }
end

local function Say(id)
    local panel = SeeThrough.PANELS[id]
    ns.Print(L.Format("%s transparent: %s.", panel.name, SeeThrough.Names()[SeeThrough:Level(id)]))
end

local function Command(rest)
    local id, word = (rest or ""):lower():match("^(%a*)%s*(%a*)")
    if not SeeThrough.PANELS[id] then
        for _, each in ipairs(SeeThrough.ORDER) do Say(each) end
        ns.Print(L["Type /farm transparent goals, places, rankup, recap, xpbar, lootfeed or route, then off, some, more or most."])
        return
    end
    if word == "" then
        -- Alone, it turns the panel on at More, or off.
        SeeThrough:Set(id, SeeThrough:On(id) and 0 or 2)
    elseif word == "on" then
        SeeThrough:Set(id, SeeThrough:On(id) and SeeThrough:Level(id) or 2)
    else
        local level
        for index = 0, #SeeThrough.LEVELS do
            if SeeThrough.WORDS[index] == word then level = index end
        end
        if not level then
            ns.Print(L["Type off, some, more or most."])
            return
        end
        SeeThrough:Set(id, level)
    end
    Say(id)
end

-- Players see "Transparent" (the owner, 2026-10-16); the older word still
-- works but is left out of the help list.
ns.RegisterCommand("transparent", L["lets the world show through a panel: goals, places, rankup, recap, xpbar, lootfeed or route, then off, some, more or most"], Command)
ns.commands.seethrough = ns.commands.transparent

-- Shared test environment: enough of the WoW client to load the addon.
--
-- Not a test itself -- runtests.py only runs tools/test_*.lua -- this is what
-- each suite calls to get a loaded addon and a widget layer that remembers
-- what was written to it.
--
--   local env = dofile(lfs_cwd .. "/tools/testenv.lua")
--   local ns = env.Load()            -- data and logic
--   local ns = env.Load({ ui = true })

local env = {}

local ROOT = lfs_cwd or "."

--------------------------------------------------------------------------------
-- Widgets
--------------------------------------------------------------------------------

-- The game raises when a size is not a number; so does the fake one, or a
-- size read from a name that is gone passes here and breaks there.
local function Size(value, method)
    if not tonumber(value) then
        error(("bad argument #1 to '%s' (number expected, got %s)"):format(method, type(value)), 3)
    end
    return tonumber(value)
end

-- Any method a test does not care about answers as a no-op, so the window can
-- build its panels, labels and anchors undisturbed.
local function Stub(fields)
    local frame = fields or {}

    frame._shown = frame._shown or false
    frame._height = frame._height or 300
    frame._text = frame._text or ""

    function frame:Show() self._shown = true end
    function frame:Hide() self._shown = false end
    function frame:IsShown() return self._shown end
    function frame:SetShown(value) self._shown = value and true or false end

    function frame:SetHeight(value) self._height = Size(value, "SetHeight") end
    function frame:GetHeight() return self._height end
    function frame:SetWidth(value) self._width = Size(value, "SetWidth") end
    function frame:GetWidth() return self._width or 500 end

    function frame:SetText(value) self._text = tostring(value or "") end
    function frame:SetTextColor(r, g, b) self._color = { r, g, b } end
    function frame:GetText() return self._text end
    -- Recorded, 0 for no limit; a test that pastes keeps to it.
    function frame:SetMaxLetters(value) self._maxLetters = value end
    -- Recorded; the game's labels wrap unless told not to.
    function frame:SetWordWrap(value) self._wrap = value and true or false end
    function frame:GetWordWrap() return rawget(self, "_wrap") ~= false end
    -- About as wide as the game's small font: 6 pixels a character. With
    -- env.sizedFonts on, the width follows the font size instead: half the
    -- size a letter, the whole size for a Chinese character.
    function frame:SetFont(font, size, flags) self._fontSize = size end
    function frame:GetStringWidth()
        local text = self._text or ""
        local size = rawget(self, "_fontSize")
        if not (env.sizedFonts and size) then return #text * 6 end
        local width = 0
        -- One step per character: a lead byte starts one, and a lead byte
        -- of 0xE2 or more (three bytes) is counted as Chinese.
        for byte in text:gmatch("[%z\1-\127\194-\244]") do
            width = width + (byte:byte() >= 0xE2 and size or size / 2)
        end
        return width
    end

    function frame:SetScript(script, fn) self._scripts[script] = fn end
    function frame:GetScript(script) return self._scripts[script] end
    -- As the game's: runs after the script already set, or alone.
    function frame:HookScript(script, fn)
        local old = self._scripts[script]
        if old then
            self._scripts[script] = function(...) old(...) fn(...) end
        else
            self._scripts[script] = fn
        end
    end

    function frame:GetPoint()
        local p = self._point
        if p and #p == 5 then return p[1], p[2], p[3], p[4], p[5] end
        return "CENTER", nil, "CENTER", 0, 40
    end
    -- Nil until a test places the frame on screen, as before layout.
    function frame:GetLeft() return self._left end
    function frame:GetTop() return self._top end
    function frame:GetRight() return self._right end
    function frame:GetFrameLevel() return rawget(self, "_frameLevel") or 1 end
    function frame:SetFrameLevel(value) self._frameLevel = value end
    function frame:SetFrameStrata(value) self._strata = value end
    function frame:GetFrameStrata() return rawget(self, "_strata") or "MEDIUM" end

    -- Recorded so a test can check where something was anchored.
    function frame:SetPoint(...) self._point = { ... } end
    -- Children, in the order made or moved in, as the game's GetChildren
    -- gives them.
    function frame:SetParent(parent)
        local before = rawget(self, "_parent")
        if before == parent and rawget(self, "_adopted") then return end
        if type(before) == "table" and rawget(before, "_children") then
            for i, child in ipairs(before._children) do
                if child == self then table.remove(before._children, i) break end
            end
        end
        self._parent = parent
        self._adopted = true
        if type(parent) == "table" then
            local kids = rawget(parent, "_children") or {}
            rawset(parent, "_children", kids)
            kids[#kids + 1] = self
        end
    end
    function frame:GetParent() return rawget(self, "_parent") end
    function frame:GetChildren() return unpack(rawget(self, "_children") or {}) end
    function frame:GetCenter() return self._cx or 0, self._cy or 0 end
    function frame:GetEffectiveScale() return 1 end

    function frame:RegisterEvent(event) self._events[event] = true end
    function frame:UnregisterEvent(event) self._events[event] = nil end

    function frame:CreateTexture() return Stub() end
    function frame:CreateLine() return Stub() end
    function frame:CreateFontString() return Stub() end

    function frame:SetMinMaxValues(low, high) self._min, self._max = low, high end
    function frame:SetValue(value) self._value = value end
    function frame:GetValue() return self._value or 0 end
    function frame:SetAlpha(value) self._alpha = value end
    function frame:GetAlpha() return rawget(self, "_alpha") or 1 end
    -- A click runs OnClick, as the game's Button:Click does.
    function frame:Click(button)
        local fn = self._scripts.OnClick
        if fn then fn(self, button or "LeftButton") end
    end

    frame._scripts = frame._scripts or {}
    frame._events = frame._events or {}

    return setmetatable(frame, { __index = function(self, key)
        local noop = function() end
        rawset(self, key, noop)
        return noop
    end })
end

env.Stub = Stub

--------------------------------------------------------------------------------
-- Client
--------------------------------------------------------------------------------

function env.InstallClient()
    env.chat = {}

    _G.UIParent = Stub({ _height = 2160 })
    -- The arrows' shared table (one Blackthornes arrow at a time) would
    -- carry one suite's arrow into the next.
    _G.BlackthornesArrows = nil

    -- Gradients: the glows, halos and fades are drawn with these.
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end

    -- A default-sized minimap, and a cursor parked somewhere unambiguous so a
    -- simulated drag lands at a known angle.
    _G.Minimap = Stub({ _width = 140, _cx = 500, _cy = 500 })
    _G.GetCursorPosition = function() return 600, 500 end

    -- A level-25 player, so difficulty colouring has something to compare to.
    -- The world below supplies the target.
    _G.UnitLevel = function(unit)
        if unit == "target" then return env.world.target and env.world.target.level or 0 end
        return 25
    end

    env.InstallWorld()

    _G.GameTooltip = Stub({
        _lines = {},
        SetOwner = function() end,
        AddLine = function(self, text) self._lines[#self._lines + 1] = text end,
    })

    -- Timers run straight away: the addon only uses them to let the minimap
    -- settle after login, and a test has nothing to wait for.
    _G.C_Timer = {
        After = function(_, fn) fn() end,
        NewTicker = function(_, fn) return Stub({ _fn = fn }) end,
    }

    _G.CreateFrame = function(_, name, parent)
        local frame = Stub()
        frame:SetParent(parent)
        if name then _G[name] = frame end
        return frame
    end

    _G.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, message) env.chat[#env.chat + 1] = message end,
    }

    _G.SlashCmdList = {}

    -- Suites share one Lua state; prices one suite sets up must not leak
    -- into the next.
    _G.C_Item = nil
    _G.GetItemCount = nil
    _G.BlackthornesTS = nil
    _G.GetLootSourceInfo = nil
    _G.PlaySound = nil
    _G.PlaySoundFile = nil
    _G.GetTime = nil
    -- The client has `time`; a suite run on its own (runtests.py -q name)
    -- must not lean on an earlier suite having set it.
    _G.time = _G.time or os.time
    _G.SendChatMessage = nil
    -- The list the game closes with Escape.
    _G.UISpecialFrames = {}
    _G.C_ChatInfo = nil
    _G.geterrorhandler = function() return function(err) error(err, 0) end end
    _G.BlackthornesFarmerDB = nil
    _G.BlackthornesSisterNote = nil
    -- An English client unless a suite says otherwise (test_german.lua).
    _G.GetLocale = nil
    _G.C_TradeSkillUI = nil
    _G.C_CreatureInfo = nil
    _G.COPPER_AMOUNT, _G.SILVER_AMOUNT, _G.GOLD_AMOUNT = nil, nil, nil

    -- Theme asks for the default font through pcall and falls back on its own,
    -- so leaving GameFontNormal absent exercises that path.
    _G.GameFontNormal = nil
end

--------------------------------------------------------------------------------
-- The world
--
-- The loot harvester reads the game rather than the addon: a corpse, a zone, a
-- position, a loot window. `env.world` is that game, and a test moves the
-- player or swaps the corpse by assigning to it, then fires LOOT_OPENED.
--------------------------------------------------------------------------------

function env.InstallWorld()
    env.world = {
        zone = "Silverpine Forest",
        subZone = "The Sepulcher",
        mapID = 21,
        -- Fractions, the way the client reports them.
        position = { 0.45, 0.68 },
        fishing = false,
        target = { name = "Dalaran Apprentice", level = 22, dead = true, isPlayer = false },
        loot = {},
    }

    local world = env.world

    _G.GetRealZoneText = function() return world.zone end
    _G.GetSubZoneText = function() return world.subZone or "" end
    _G.IsFishingLoot = function() return world.fishing and true or false end

    _G.UnitName = function(unit)
        if unit ~= "target" then return "Blackthornes" end
        return world.target and world.target.name or nil
    end

    _G.UnitIsDead = function(unit)
        if unit ~= "target" then return false end
        return world.target ~= nil and world.target.dead ~= false
    end

    -- Every corpse is its own creature; a test that loots one twice (skinning
    -- it, or coming back for what was left) gives the target a fixed guid.
    _G.UnitGUID = function(unit)
        -- The character playing: one GUID per name, so a test that logs in
        -- as another character (a new UnitName) is another GUID.
        if unit == "player" then
            local name = _G.UnitName("player")
            return type(name) == "string" and ("Player-1-" .. name) or nil
        end
        if unit ~= "target" or not world.target then return nil end
        return world.target.guid
    end

    _G.UnitIsPlayer = function(unit)
        if unit ~= "target" then return true end
        return world.target ~= nil and world.target.isPlayer == true
    end

    _G.GetNumLootItems = function() return #world.loot end

    -- icon, name, quantity, ... -- the addon takes the second and third.
    _G.GetLootSlotInfo = function(slot)
        local item = world.loot[slot]
        if not item then return nil end
        return "Interface\\Icons\\INV_Misc_Dust_01", item.name, item.quantity or 1
    end

    _G.GetLootSlotLink = function(slot)
        local item = world.loot[slot]
        if not item or not item.id then return nil end
        return ("|c%s|Hitem:%d::::::::25::::|h[%s]|h|r"):format(item.color or "ffffffff", item.id, item.name)
    end

    -- Coins come out of a loot window in a slot of their own, alongside the
    -- items, which is how "12 Copper" ended up in the data looking like a
    -- drop. A loot entry marked money = true is one of those.
    _G.LOOT_SLOT_ITEM = 1
    _G.LOOT_SLOT_MONEY = 2

    _G.GetLootSlotType = function(slot)
        local item = world.loot[slot]
        if not item then return nil end
        if item.money then return LOOT_SLOT_MONEY end
        return LOOT_SLOT_ITEM
    end

    -- A map position comes back as a vector with GetXY, as on a live client.
    _G.C_Map = {
        GetBestMapForUnit = function() return world.mapID end,
        GetPlayerMapPosition = function()
            if not world.position then return nil end
            local x, y = world.position[1], world.position[2]
            return { GetXY = function() return x, y end }
        end,
    }
end

--- A value this client refuses to let an addon read.
--
-- Inside an instance Forever can hand back a name, a level or a quantity that
-- raises the moment addon code compares, concatenates or formats it -- retail's
-- secret values, which is what took the harvester down in Ragefire Chasm. Lua
-- cannot make a real string behave that way, so this is the nearest thing: a
-- value that raises on exactly the operations a secret value raises on, and
-- answers nothing else.
--
-- `what` only shapes the message, so a test that does catch the error can see
-- which value it came from.
function env.Secret(what)
    local function refuse(verb)
        return function()
            error(("attempt to %s a secret %s value, while execution tainted "
                .. "by 'Blackthornes_Farmer'"):format(verb, what), 0)
        end
    end

    return setmetatable({}, {
        __index = refuse("index"),
        __concat = refuse("concatenate"),
        __add = refuse("perform arithmetic on"),
        __sub = refuse("perform arithmetic on"),
        __lt = refuse("compare"),
        __le = refuse("compare"),
        __tostring = refuse("format"),
    })
end

--- A secret string as the live game hands one out in a dungeon: type() says
--- "string" and joining it works (the result is secret too), but indexing it,
--- as `guid:match` does, raises. A real string stands in for it, and while
--- the fake is on, `issecretvalue` names it and the string methods refuse it.
--- Call the returned `undo` when done.
function env.SecretString(what)
    local value = "Creature-0-1-1-1-1-SECRET-" .. tostring(what)
    local meta = getmetatable("")
    local oldIndex, oldTest = meta.__index, _G.issecretvalue
    _G.issecretvalue = function(v)
        if type(v) ~= "string" then return false end
        return string.find(v, "-SECRET-", 1, true) ~= nil
    end
    meta.__index = function(s, key)
        if string.find(s, "-SECRET-", 1, true) then
            error(("attempt to index local 'guid' (a secret string value, while "
                .. "execution tainted by 'Blackthornes_Farmer')"), 0)
        end
        return string[key]
    end
    local function undo()
        meta.__index = oldIndex
        _G.issecretvalue = oldTest
    end
    return value, undo
end

--- Loot one corpse: point the target at `mob` and fire the loot event.
function env.Loot(ns, mob, items)
    if mob then
        env.world.target = mob
    end

    env.world.loot = items or {}
    ns.Harvest:RecordCorpse()
end

--------------------------------------------------------------------------------
-- Set-ups more than one suite uses
--------------------------------------------------------------------------------

--- Every module's OnEnable, as at login.
function env.Enable(ns)
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then module:OnEnable() end
    end
end

--- A small world for the arrow, with the player in Elwynn Forest.
function env.InstallMaps()
    -- Two zones of the Eastern Kingdoms side by side, and Durotar across the sea.
    -- World coordinates: north runs up the map, west runs left.
    local MAPS = {
        [37] = { name = "Elwynn Forest", mapType = 3, parentMapID = 13, continent = 0,
            top = 0, left = 0, width = 3000, height = 2000 },
        [52] = { name = "Westfall", mapType = 3, parentMapID = 13, continent = 0,
            top = -1500, left = 2600, width = 2500, height = 1700 },
        [13] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
        [1] = { name = "Durotar", mapType = 3, parentMapID = 12, continent = 1,
            top = 0, left = 0, width = 2000, height = 2000 },
        [12] = { name = "Kalimdor", mapType = 2, parentMapID = 947 },
        [947] = { name = "Azeroth", mapType = 1 },
    }

    _G.CreateVector2D = function(x, y) return { x = x, y = y } end

    local function WorldPos(mapID, vector)
        local map = MAPS[mapID]
        if not (map and map.width) then return nil end
        local north = map.top - vector.y * map.height
        local west = map.left - vector.x * map.width
        return map.continent, { GetXY = function() return north, west end }
    end

    local C_Map = _G.C_Map
    C_Map.GetMapInfo = function(mapID)
        local map = MAPS[mapID]
        if not map then return nil end
        return { name = map.name, mapType = map.mapType, parentMapID = map.parentMapID, mapID = mapID }
    end
    C_Map.GetMapChildrenInfo = function(mapID)
        local children = {}
        for id, map in pairs(MAPS) do
            if map.parentMapID == mapID then
                children[#children + 1] = { name = map.name, mapType = map.mapType, mapID = id }
            end
        end
        return children
    end
    C_Map.GetWorldPosFromMapPos = WorldPos
    C_Map.GetMapWorldSize = function(mapID)
        local map = MAPS[mapID]
        if map and map.width then return map.width, map.height end
        return nil
    end

    env.world.zone, env.world.subZone, env.world.mapID = "Elwynn Forest", "", 37
    env.world.position = { 0.45, 0.50 }
end

--- Polestar's own key for a step: its goals' verbs and ids, the first of
--- quest, npc, item, spell, object, faction, achievement, level, location or
--- map (a kill's target is none of them). Two steps with one key are one
--- step to it, and its save keeps a done mark by key.
function env.StepKey(step)
    local ids = {}
    for i, goal in ipairs(step.goals) do
        ids[i] = goal.t .. ":" .. tostring(goal.quest or goal.npc or goal.item or goal.spell or goal.object
            or goal.faction or goal.achievement or goal.level or goal.location or goal.map or "")
    end
    return table.concat(ids, ",")
end

--- A Polestar keeping tabs and steps, as its kept calls take them. Returns
--- its state: `tabs`, `planners`, the `steps` and `title` last sent to `guide`
--- (or any tab), and how often it was `opened` and its steps `replaced`. Set
--- `refuse` and it opens no tab.
function env.FakePolestar(guide)
    local state = { tabs = {}, planners = {}, opened = 0, replaced = 0 }
    local tabs, Engine, Lookup, API = state.tabs, {}, {}, { version = 1 }
    function Engine.TabIds() return tabs end
    function Engine.GetTabs()
        local out = {}
        for id in pairs(tabs) do out[#out + 1] = { guideId = id } end
        return out
    end
    function Engine.CloseTab(index)
        local tab = Engine.GetTabs()[index]
        if tab then tabs[tab.guideId] = nil end
    end
    function API.ReplaceSteps(id, list)
        if not tabs[id] or #list == 0 then return false, "unknown guide" end
        if not guide or id == guide then state.steps, state.replaced = list, state.replaced + 1 end
        return true
    end
    function Lookup.RegisterPlanner(kind, fn) state.planners[kind] = fn end
    function Lookup.Guide(kind, id)
        if state.refuse then return nil, state.refuse end
        local def = state.planners[kind] and state.planners[kind](id)
        if not def then return nil, "nothing" end
        local gid = "lookup/" .. kind .. "/" .. tostring(id)
        tabs[gid] = true
        if not guide or gid == guide then
            state.steps, state.title, state.opened = def.steps, def.title, state.opened + 1
        end
        return gid
    end
    _G.Polestar = { API = API, Lookup = Lookup, Engine = Engine }
    return state
end

--- A panel's chrome for the Borderless suites: every piece hidden, or shown;
--- every button at one alpha; a piece in a list.
function env.AllHidden(panel)
    for _, texture in ipairs(panel.chrome) do
        if texture:IsShown() then return false end
    end
    return #panel.chrome > 0
end
function env.AllShown(panel)
    for _, texture in ipairs(panel.chrome) do
        if not texture:IsShown() then return false end
    end
    return true
end
function env.AllAlpha(list, want)
    for _, button in ipairs(list) do
        if math.abs(button:GetAlpha() - want) >= 0.001 then return false end
    end
    return #list > 0
end
function env.Has(list, piece)
    for _, each in ipairs(list) do if each == piece then return true end end
    return false
end

--- What the interact key points at, its nameplate, the client's settings and
--- a fight, for the node suites. Returns the state (`fighting`, `sets`, how
--- often a setting was written, the `plate`, `noPlate`) and Face(name, guid).
function env.FakeInteract(ns, cvars)
    local facing, plate = {}, CreateFrame("Frame")
    local state = { sets = 0, plate = plate }
    _G.C_CVar = {
        GetCVar = function(name) return cvars[name] end,
        SetCVar = function(name, value) cvars[name] = tostring(value); state.sets = state.sets + 1; return true end,
    }
    _G.InCombatLockdown = function() return state.fighting == true end
    local realName, realGuid = _G.UnitName, _G.UnitGUID
    _G.UnitName = function(unit)
        if unit == "softinteract" then return facing.name end
        return realName(unit)
    end
    _G.UnitGUID = function(unit)
        if unit == "softinteract" then return facing.guid end
        return realGuid(unit)
    end
    _G.C_NamePlate = {
        GetNamePlateForUnit = function(unit)
            if unit == "softinteract" and facing.guid and not state.noPlate then return plate end
        end,
    }
    return state, function(name, guid)
        facing = { name = name, guid = guid }
        return ns.NodeSparkle:SafeRefresh()
    end
end

--- An empty save with the defaults, and no harvest records.
function env.Player(ns)
    local db = {}
    for key, value in pairs(ns.DEFAULTS) do db[key] = value end
    db.tracker = { mobs = {} }
    db.gathering = { nodes = {}, spots = {} }
    db.fishing = { spots = {} }
    return { db = db, records = {} }
end

--- The entry for `mob` in a Rankings list.
function env.FindMob(list, mob)
    for _, entry in ipairs(list or {}) do
        if entry.mob == mob then return entry end
    end
end

--- Farmer's named frames made from here on keep the attributes set on them.
function env.RecordAttributes()
    local make = _G.CreateFrame
    _G.CreateFrame = function(kind, name, ...)
        local frame = make(kind, name, ...)
        if type(name) == "string" and name:find("^BlackthornesFarmer") then
            frame._attrs = {}
            function frame:SetAttribute(key, value) self._attrs[key] = value end
            function frame:GetAttribute(key) return self._attrs[key] end
        end
        return frame
    end
end

--- A screen, cursor and tooltip for the size grips. Returns Cursor(x, y),
--- which moves the mouse, and Geometry(frame, width, height), after which the
--- frame works out its edges from its one point, as the game does.
function env.SizeRig(screenWidth, screenHeight)
    UIParent.GetWidth = function() return screenWidth end
    UIParent.GetHeight = function() return screenHeight end
    UIParent.GetEffectiveScale = function() return 1 end
    local cursorX, cursorY = 0, 0
    _G.GetCursorPosition = function() return cursorX, cursorY end
    function GameTooltip:IsOwned(frame) return self._owner == frame end
    function GameTooltip:SetOwner(owner) self._owner, self._lines = owner, {} end
    function GameTooltip:SetText(text) self._lines = { text } end

    return function(x, y) cursorX, cursorY = x, y end, function(frame, width, height)
        frame._scale = frame._scale or 1
        frame._width, frame._height = width, height
        function frame:SetScale(scale) self._scale = scale end
        function frame:GetScale() return self._scale end
        function frame:ClearAllPoints() self._point = nil end
        function frame:SetPoint(point, relativeTo, relativePoint, x, y)
            self._point = { point, relativeTo, relativePoint, x or 0, y or 0 }
        end
        function frame:GetPoint() return unpack(self._point or {}, 1, 5) end
        function frame:GetLeft() return self._point and self._point[4] end
        function frame:GetTop()
            local p = self._point
            if p and p[3] == "TOPLEFT" then return screenHeight / self._scale + p[5] end
            return p and p[5]
        end
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100 / frame._scale, 600 / frame._scale)
    end
end

--- Two measured mobs, one worth more than the other, one mob just started
--- and two estimates, with their prices, for the Rankings suites. Returns
--- Loot(mob, items) and the coin line.
function env.RankingsBoard(ns)
    local VENDOR = { [5637] = 10, [2934] = 5 }
    _G.C_Item = {
        GetItemInfo = function(id)
            return "item", nil, 1, 1, 1, "", "", 1, "", "", VENDOR[id] or 0
        end,
    }
    local AUCTION = { [5637] = 50, [2934] = 3, [99001] = 200, [99002] = 20 }
    _G.BlackthornesTS = {
        Prices = { GetValue = function(_, id) return AUCTION[id] end },
    }

    local serial = 0
    local function Loot(mob, items)
        serial = serial + 1
        env.world.target = { name = mob, level = 8, dead = true, guid = "R-" .. serial }
        env.world.loot = items
        ns.Tracker:OnLoot()
    end

    local FANG = { name = "Large Fang", id = 5637 }
    local SCRAPS = { name = "Ruined Leather Scraps", id = 2934, quantity = 2 }
    local COINS = { name = "12 Copper", money = true }
    for index = 1, 20 do
        Loot("Mangy Wolf", { COINS, SCRAPS, index <= 5 and FANG or nil })
        Loot("Kobold Vermin", { COINS })
    end
    for _ = 1, 7 do Loot("Defias Thug", { COINS }) end

    -- The richer estimate is worth more than either measured mob, which is
    -- why the boards must stay apart.
    ns.DB:RegisterItem({ name = "Ogre Tooth", id = 99001, category = "misc",
        sources = { { name = "Test Ogre", zone = "Nowhere", location = "The Hill",
            minLevel = 30, maxLevel = 32, chance = 40 } } })
    ns.DB:RegisterItem({ name = "Troll Tusk", id = 99002, category = "misc",
        sources = { { name = "Test Troll", zone = "Elsewhere", minLevel = 20, chance = 10 } } })
    return Loot, COINS
end

--------------------------------------------------------------------------------
-- Loading
--------------------------------------------------------------------------------

-- What the TOC loads, in its order. The harvest file is left out: "all
-- shipped data is Classic-sourced" means the hand-written files, and suites
-- count on a small table.
local HARVESTED = "Data/Data_Harvested.lua"
local FILES = {}
for line in io.lines(ROOT .. "/Blackthornes_Farmer.toc") do
    local file = line:gsub("%s+$", ""):gsub("\\", "/")
    if file:match("^[^#].*%.lua$") and file ~= HARVESTED then
        FILES[#FILES + 1] = file
    end
end

--- The first item `source` is listed under, in the index or left out of it.
function env.ItemOf(DB, source)
    for index, listed in ipairs(DB:ByName()[source.name] or {}) do
        if listed == source then return DB:ItemAt(source.name, index) end
    end
    for item in DB:Iterate() do
        for _, own in ipairs(item.sources) do if own == source then return item end end
    end
end

--- Load the addon exactly as the TOC does, and return its namespace.
--- `opts.locale` ("deDE") loads it as a client in that language would.
--- `opts.unknownEvents` ({ LOOT_CLOSED = true }) loads it on a client that
--- refuses those events, as Forever does for any event it does not know.
function env.Load(opts)
    opts = opts or {}

    -- The suites share one Lua state; a one window left by an earlier suite
    -- would hold that suite's save.
    _G.BlackthornesWindow = nil
    -- And the one Settings window, which would hold that suite's pages.
    _G.BlackthornesOneSettings = nil

    env.InstallClient()
    if opts.unknownEvents then
        local unknown, create = opts.unknownEvents, _G.CreateFrame
        _G.CreateFrame = function(...)
            local frame = create(...)
            local register = frame.RegisterEvent
            frame.RegisterEvent = function(self, event, ...)
                if unknown[event] then error("unknown event " .. event) end
                return register(self, event, ...)
            end
            return frame
        end
    end
    if opts.locale then
        local locale = opts.locale
        _G.GetLocale = function() return locale end
    end

    local ns = {}

    local function Run(relative)
        local chunk = assert(loadfile(ROOT .. "/" .. relative))
        chunk("Blackthornes_Farmer", ns)
    end

    for _, file in ipairs(FILES) do
        if opts.ui or not file:find("^UI/") then Run(file) end
    end
    if opts.harvested then Run(HARVESTED) end

    -- ADDON_LOADED installs saved variables; tests that skip the event loop
    -- still need ns.db to exist.
    ns.LoadSavedVariables()

    -- Farmer leaves skinning out by default ("Hide skinning"); the suites
    -- written before it test the whole picture, so they see it all.
    -- tools/test_showskinning.lua loads with { hideSkinning = true }.
    if not opts.hideSkinning then ns.db.hideSkinning = false end

    -- The one window is on unless unticked; the suites written before it
    -- test each window in its own place. tools/test_onewindow.lua turns it on.
    ns.db.oneWindow = false

    -- A new save draws Glass (2026-12-17); suites test the house look unless
    -- they pick Glass (test_glassdefault.lua checks the default), and the
    -- one-time card about it stays shut unless a suite opens it.
    if not opts.glass then ns.db.windowStyle = "titanforged" end
    if ns.SharedChoices and type(ns.SharedChoices.board) == "table" then
        ns.SharedChoices.board.glassCard = true
    end

    env.ns = ns
    return ns
end

--------------------------------------------------------------------------------
-- Assertions
--------------------------------------------------------------------------------

function env.NewSuite(name)
    local suite = { name = name, checks = 0 }

    function suite.check(label, ok, detail)
        suite.checks = suite.checks + 1
        if not ok then
            error(("%s: %s%s"):format(name, label,
                detail and ("  -> " .. tostring(detail)) or ""), 0)
        end
    end

    function suite.done()
        print(("  %s: %d checks passed"):format(name, suite.checks))
    end

    return suite
end

--------------------------------------------------------------------------------
-- The one Settings window (UI/OneSettings.lua): rows and controls by label
--------------------------------------------------------------------------------

--- A page's rows: byLabel (label -> row frame) and the list in order.
function env.SettingsRows(ns, addonKey, pageKey)
    local One = ns.OneSettings
    One:Open(addonKey, pageKey)
    local Window = One.Window
    Window:ShowPage(addonKey, pageKey)
    local list, byLabel = {}, {}
    for _, row in ipairs(Window:Content(addonKey, pageKey).kit.rows) do
        list[#list + 1] = row
        if row.label and not byLabel[row.label] then byLabel[row.label] = row.frame end
    end
    return byLabel, list
end

--- One row's control on the one Settings window, by its label (the
--- `nth` row with that label, when two share it).
function env.SettingsControl(ns, addonKey, pageKey, label, nth)
    local _, list = env.SettingsRows(ns, addonKey, pageKey)
    local seen = 0
    for _, row in ipairs(list) do
        if row.label == label then
            seen = seen + 1
            if seen == (nth or 1) then return row.frame and row.frame.control, row.frame end
        end
    end
end

--- Every frame under `frame`, its children's children too, in order.
function env.Descendants(frame, into)
    into = into or {}
    if type(frame) ~= "table" or type(rawget(frame, "GetChildren") or frame.GetChildren) ~= "function" then return into end
    for _, child in ipairs({ frame:GetChildren() }) do
        into[#into + 1] = child
        env.Descendants(child, into)
    end
    return into
end

--- Click a switch the way the player does.
function env.Click(control)
    local click = control and control:GetScript("OnClick")
    if click then click(control, "LeftButton") end
end

--- A frame on one of the one Settings window's pages by the words on it
--- (a chip or a button, whose label reads `text`), or nil.
function env.SettingsFind(ns, addonKey, pageKey, text)
    env.SettingsRows(ns, addonKey, pageKey)
    local shown = ns.OneSettings.Window:Content(addonKey, pageKey)
    for _, frame in ipairs(env.Descendants(shown.kit.content)) do
        local label = rawget(frame, "label")
        if type(label) == "table" and label.GetText and label:GetText() == text then return frame end
    end
end

return env

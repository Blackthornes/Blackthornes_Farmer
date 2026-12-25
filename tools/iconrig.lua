-- What test_iconfixes.lua and test_gemmarks.lua share: the addon loaded with
-- textures that remember what is set on them, and the calls that read them.
--
--     local Rig = dofile(lfs_cwd .. "/tools/iconrig.lua")(env, true)
--
-- The second argument makes frames remember their size, and lets the addon
-- read a texture's width.

return function(env, sizes)
local Rig = {}

local NAMES = { "CreateFrame", "C_AddOns", "IsAddOnLoaded", "GetAddOnEnableState", "UnitName",
    "CreateColor" }
local saved = {}
for _, name in ipairs(NAMES) do saved[name] = rawget(_G, name) end

-- Textures that keep what is set on them.
local function Recording()
    local make = _G.CreateFrame
    _G.CreateFrame = function(...)
        local frame = make(...)
        local create = frame.CreateTexture
        local regions = {}
        frame.GetRegions = function() return unpack(regions) end
        if sizes then function frame:SetSize(w, h) self._width, self._height = w, h end end
        frame.CreateTexture = function(self, name, layer, inherits, sub)
            local t = create(self, name, layer, inherits, sub)
            regions[#regions + 1] = t
            function t:GetDrawLayer() return self._layer, self._sub end
            -- What a test reads back is nil until set; any other call is a
            -- no-op.
            setmetatable(t, { __index = function(tex, key)
                if type(key) == "string" and key:sub(1, 1) == "_" then return nil end
                local noop = function() end
                rawset(tex, key, noop)
                return noop
            end })
            t._layer, t._sub, t._shown = layer, sub, true
            function t:SetTexture(path) self._tex, self._color = path, nil return true end
            function t:GetTexture() return self._tex end
            function t:SetColorTexture(r, g, b, a) self._tex, self._color = nil, { r, g, b, a } end
            function t:SetVertexColor(r, g, b, a) self._vc = { r, g, b, a or 1 } end
            function t:GetVertexColor() return unpack(self._vc or { 1, 1, 1, 1 }) end
            function t:SetTexCoord(...) self._coord = { ... } end
            function t:SetAllPoints(to) self._all = to or true end
            function t:SetPoint(...) self._point = { ... } end
            function t:SetDrawLayer(l, s) self._layer, self._sub = l, s end
            function t:SetSize(w, h) self._w, self._h = w, h end
            if sizes then function t:GetWidth() return self._w end end
            function t:SetAlpha(a) self._alpha = a end
            function t:GetAlpha() return self._alpha or 1 end
            function t:SetBlendMode(mode) self._blend = mode end
            return t
        end
        return frame
    end
end

function Rig.Load(glass)
    _G.UnitName = function() return "Tester" end
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    _G.IsAddOnLoaded, _G.GetAddOnEnableState = nil, nil
    _G.C_AddOns = {
        IsAddOnLoaded = function(name) return glass and name == "Blackthornes_UI" end,
        GetAddOnEnableState = function(name) return (glass and name == "Blackthornes_UI") and 2 or 0 end,
        IsAddOnLoadable = function(name) return glass and name == "Blackthornes_UI" end,
    }
    local ns = env.Load({ ui = true })
    Recording()
    return ns
end

function Rig.Art(texture, name)
    local path = texture and texture:GetTexture()
    return type(path) == "string" and path:sub(-#name - 1) == "\\" .. name
end

function Rig.Same(a, b)
    if not (a and b) then return false end
    for i = 1, 3 do
        if math.abs(a[i] - b[i]) > 1e-6 then return false end
    end
    return true
end

function Rig.Color(ns, key)
    local r, g, b = ns.Theme.Unpack(key)
    return { r, g, b }
end

function Rig.Window()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(400, 300)
    return frame
end

--- The globals as they were: the suites share one Lua state.
function Rig.PutBack()
    for _, name in ipairs(NAMES) do _G[name] = saved[name] end
end

return Rig
end

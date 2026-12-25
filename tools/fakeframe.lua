-- A pretend frame for suites that load a few UI files on their own, outside
-- tools/testenv.lua's client: it keeps what is set on it, for the checks.
--
--     local Fake = dofile(lfs_cwd .. "/tools/fakeframe.lua")
--     local frame = Fake.Region(parent)

-- `missing` is art the pretend client lacks.
local Fake = { missing = {} }
local Region

function Region(parent)
    local region = { shown = true, parent = parent, scripts = {}, points = {}, alpha = 1,
        width = 0, height = 0, events = {}, children = {} }

    region.Show = function(self)
        local was = self.shown
        self.shown = true
        if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    region.Hide = function(self)
        local was = self.shown
        self.shown = false
        if was and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    region.SetShown = function(self, on) if on then self:Show() else self:Hide() end end
    region.IsShown = function(self) return self.shown end
    region.IsVisible = function(self) return self.shown end
    region.SetAlpha = function(self, a) self.alpha = a end
    region.GetAlpha = function(self) return self.alpha end
    region.SetWidth = function(self, w)
        self.width = w
        if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, self.height) end
    end
    region.SetHeight = function(self, h) self.height = h end
    region.GetWidth = function(self) return self.width end
    region.GetHeight = function(self) return self.height end
    region.SetSize = function(self, w, h)
        self.width, self.height = w, h
        if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end
    end
    region.SetColorTexture = function(self, r, g, b, a) self.color = { r, g, b, a or 1 } end
    region.SetGradient = function(self, orientation, from, to)
        self.gradient = { orientation, from, to }
    end
    region.SetTextColor = function(self, r, g, b, a) self.textColor = { r, g, b, a } end
    region.SetText = function(self, text) self.text = text end
    region.GetText = function(self) return self.text end
    region.GetStringWidth = function(self) return #(self.text or "") * 6 end
    region.SetScript = function(self, name, fn) self.scripts[name] = fn end
    region.GetScript = function(self, name) return self.scripts[name] end
    region.HookScript = function(self, name, fn)
        local old = self.scripts[name]
        self.scripts[name] = function(...)
            if old then old(...) end
            fn(...)
        end
    end

    -- As the game does: the short forms fill in the parent and the same
    -- point, and setting a point the region already has moves that one.
    region.SetPoint = function(self, point, a, b, c, d)
        local relativeTo, relativePoint, x, y
        if a == nil or type(a) == "number" then
            relativeTo, relativePoint, x, y = self.parent, point, a or 0, b or 0
        elseif type(b) == "string" then
            relativeTo, relativePoint, x, y = a, b, c or 0, d or 0
        else
            relativeTo, relativePoint, x, y = a, point, b or 0, c or 0
        end

        local anchor = { point, relativeTo, relativePoint, x, y }
        for index, existing in ipairs(self.points) do
            if existing[1] == point then
                self.points[index] = anchor
                return
            end
        end
        self.points[#self.points + 1] = anchor
    end
    region.ClearAllPoints = function(self) self.points = {} end
    region.GetNumPoints = function(self) return #self.points end
    region.GetPoint = function(self, index)
        local p = self.points[index or 1]
        if not p then return nil end
        return p[1], p[2], p[3], p[4], p[5]
    end
    region.IsMouseOver = function(self) return self.mouseOver == true end
    region.RegisterEvent = function(self, event) self.events[event] = true end
    region.UnregisterEvent = function(self, event) self.events[event] = nil end
    region.regions = {}
    region.CreateTexture = function(self)
        local texture = Region(self)
        self.regions[#self.regions + 1] = texture
        return texture
    end
    region.GetRegions = function(self) return unpack(self.regions) end
    region.GetTextureFileID = function(self)
        if self.texture == nil or Fake.missing[self.texture] then return nil end
        return 1
    end
    region.SetVertexColor = function(self, r, g, b, a) self.vertex = { r, g, b, a } end
    region.SetDesaturated = function(self, on) self.desaturated = on end
    region.CreateFontString = function(self) return Region(self) end
    region.GetParent = function(self) return self.parent end
    region.GetMinMaxValues = function(self) return self.min or 0, self.max or 0 end
    region.SetMinMaxValues = function(self, lo, hi) self.min, self.max = lo, hi end
    region.GetValue = function(self) return self.value or 0 end
    region.SetValue = function(self, v) self.value = v end
    region.SetTexture = function(self, path) self.texture = path end
    region.SetTexCoord = function(self, ...) self.coords = { ... } end
    region.SetRotation = function(self, radians) self.rotation = radians end
    region.SetBlendMode = function(self, mode) self.blend = mode end
    region.SetFrameLevel = function(self, level) self.level = level end
    region.GetFrameLevel = function(self) return self.level or 1 end

    -- Any other method does nothing. Fields read as nil, as on a real frame,
    -- so a button no one disabled is not taken for a disabled one.
    return setmetatable(region, { __index = function(_, key)
        if type(key) == "string" and key:match("^%u") then return function() end end
    end })
end

Fake.Region = Region

--- The client's own globals, on pretend frames. Frames remember their
--- children, so a test can find the ones a widget keeps to itself (a menu's
--- entries). Returns the template of every frame made, and a call that puts
--- the globals back: the suites share one Lua state.
function Fake.Install()
    local saved = { CreateFrame = CreateFrame, UIParent = UIParent, CreateColor = CreateColor,
        GameTooltip = GameTooltip }
    local templates = {}
    CreateFrame = function(_, _, parent, template)
        local frame = Region(parent)
        frame.template = template
        templates[#templates + 1] = template
        if type(parent) == "table" and rawget(parent, "children") then
            parent.children[#parent.children + 1] = frame
        end
        return frame
    end
    UIParent, GameTooltip = Region(), Region()
    CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    return templates, function()
        for _, name in ipairs({ "CreateFrame", "UIParent", "CreateColor", "GameTooltip" }) do _G[name] = saved[name] end
    end
end

return Fake

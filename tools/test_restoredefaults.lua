-- Farmer Settings: Set Default (the owner said build it, 2026-11-23).
--
-- What matters: every saved value a Settings control writes goes back to how
-- it started, nothing else does (no data, no window spots, none of the ALL
-- ADDONS choices the five addons share), and it takes two clicks.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("restoredefaults")

local ns = env.Load({ ui = true })
local SettingsUI = ns.SettingsUI

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

-- TomTom and Polestar are installed, so every row that waits for them
-- shows. The "Arrow:" pick shows only then, and Set Default once missed it
-- (its key, arrowBy, stayed while useTomTom went back).
_G.TomTom = { AddWaypoint = function() return {} end, RemoveWaypoint = function() end }
_G.Polestar = {
    Lookup = { RegisterPlanner = function() end, Guide = function() return nil end },
    API = { version = 1, ReplaceSteps = function() return true end },
}

-- And a gathering addon with spots of its own, for its Gather Route switch.
_G.GatherMate2 = { DecodeLoc = function() end, GetNameForNode = function() end }

-- Every control on Farmer's pages of the one Settings window, the ones
-- inside a row's holder too. The All Addons pages as well: a row there
-- that Farmer keeps in its own save (the Every Arrow rows) is a Farmer
-- setting too, unless it is one of the shared choices kept below.
local controls = {}
local function Collect(addonKey, pageKey)
    local _, rows = env.SettingsRows(ns, addonKey, pageKey)
    for index, row in ipairs(rows) do
        for depth, frame in ipairs(env.Descendants(row.frame)) do
            controls[("%s %s %02d %s %02d"):format(addonKey, pageKey, index, tostring(row.label), depth)] = frame
        end
    end
end
for _, page in ipairs(ns.OneSettings.hub.entries["farmer"].pages) do Collect("farmer", page.key) end
for _, page in ipairs(ns.OneSettings.ALL_PAGES) do Collect("all", page.key) end
local arrowPick = env.SettingsControl(ns, "all", "arrows", "Arrow:")
suite.check("the Arrow pick shows with TomTom and Polestar", arrowPick ~= nil)

--------------------------------------------------------------------------------
-- Poke every control and see which saved keys it writes.
--------------------------------------------------------------------------------

local function Flat(value, depth)
    if type(value) ~= "table" then return tostring(value) end
    if (depth or 0) > 3 then return "{...}" end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = tostring(key) end
    table.sort(keys)
    local out = {}
    for _, key in ipairs(keys) do
        out[#out + 1] = key .. "=" .. Flat(value[key], (depth or 0) + 1)
    end
    return "{" .. table.concat(out, ",") .. "}"
end

local function Snapshot()
    local copy = {}
    for key, value in pairs(ns.db) do copy[key] = Flat(value) end
    return copy
end

local function Changed(before)
    local after, keys = Snapshot(), {}
    for key, value in pairs(after) do
        if before[key] ~= value then keys[key] = true end
    end
    for key in pairs(before) do
        if after[key] == nil then keys[key] = true end
    end
    return keys
end

-- Buttons run commands (open a window, put a window back); only the boxes,
-- drop-downs and steppers hold a setting.
local function Poke(control)
    if type(control) ~= "table" then return false end
    -- A choice row of the one Settings window: another choice.
    if rawget(control, "choose") and rawget(control, "options") then
        local now = control.GetValue and control:GetValue()
        for _, option in ipairs(control.options) do
            if option.value ~= now then control.choose(option.value) return true end
        end
        return false
    end
    if rawget(control, "Pick") and rawget(control, "options") then
        local now = control.GetValue and control:GetValue()
        for _, option in ipairs(control.options) do
            if option.value ~= now then control:Pick(option.value) return true end
        end
        return false
    end
    -- A stepper: one step along, or one back at the top.
    if rawget(control, "SetValue") and rawget(control, "GetValue") and not rawget(control, "options")
        and not rawget(control, "SetChecked") and not rawget(control, "Toggle") then
        local now = tonumber(control:GetValue()) or 0
        control:SetValue(now + 1)
        if tonumber(control:GetValue()) == now then control:SetValue(now - 1) end
        return true
    end
    if rawget(control, "SetChecked") and control.GetScript and control:GetScript("OnClick") then
        control:GetScript("OnClick")(control)
        return true
    end
    return false
end

local written = {}
local names = {}
for name in pairs(controls) do names[#names + 1] = name end
table.sort(names)
-- Twice round: a box greyed out until another is ticked takes a click the
-- second time.
for _ = 1, 2 do for _, name in ipairs(names) do
    local before = Snapshot()
    local ok = pcall(Poke, controls[name])
    if ok then
        for key in pairs(Changed(before)) do
            written[key] = written[key] or name
        end
    end
end end

-- Written by a control but kept on purpose: the ALL ADDONS choices (shared
-- by all five), window spots moved by a size change, and data.
local KEPT = {
    textSize = true, windowStyle = true, trackerEffects = true,
    muteSounds = true, muteSoundsAt = true, minimapButton = true,
    minimapButtonAt = true, oneWindow = true, oneWindowAt = true,
    oneWindowPick = true, lookChoices = true, sisterNote = true,
    -- What's New's two switches: off in every addon when off in any.
    whatsNewPopup = true, whatsNewMotion = true,
    point = true, relativePoint = true, x = true, y = true,
    trackerX = true, trackerY = true, trackerPoint = true,
    trackerRelativePoint = true, trackerBottom = true,
    gathering = true, goals = true, arrowFollow = true,
    nodeSparkleCVars = true, nodeSparkleCVarsLeft = true,
    exportId = true, guildIn = true,
}

local count = 0
for _ in pairs(written) do count = count + 1 end
suite.check("the pages' controls write saved keys", count > 20, count)

local listed = {}
for _, key in ipairs(SettingsUI.SETTING_KEYS) do listed[key] = true end
local missing = {}
for key, name in pairs(written) do
    if not listed[key] and not KEPT[key] then missing[#missing + 1] = key .. " (" .. name .. ")" end
end
table.sort(missing)
suite.check("every key a Settings control writes is put back", #missing == 0, table.concat(missing, ", "))
for key in pairs(KEPT) do
    suite.check("a kept key is never put back: " .. key, not listed[key])
end

--------------------------------------------------------------------------------
-- Two clicks, then everything back, data and shared choices kept
--------------------------------------------------------------------------------

ns.db.textSize = "large"
ns.db.muteSounds = true
ns.db.point, ns.db.x = "TOPLEFT", 123
ns.db.trackerHidden = true
ns.db.markersWorld = false
ns.db.lootFeed = true
ns.db.tooltipShift = { itemTooltip = true }
ns.db.someKillData = { [123] = 4 }
-- The Arrow pick: Blackthornes picked over TomTom. Set Default once put
-- useTomTom back but left this, so the arrow stayed ours.
ns.Polestar:SetBy("ours")
suite.check("the Blackthornes arrow is picked", ns.db.arrowBy == "ours" and ns.Polestar.ArrowBy() == "ours")

local reloads = 0
_G.ReloadUI = function() reloads = reloads + 1 end
local said
local print = ns.Print
ns.Print = function(text) said = text end

-- Hold timers here: the fake game runs them at once, which would put the
-- Confirm words straight back.
_G.C_Timer.After = function() end
_G.GetTime = function() return 100 end
local button = env.SettingsControl(ns, "all", "panels", "Farmer Settings:")
suite.check("the Set Default button is on the All Addons page", button ~= nil)
button:GetScript("OnClick")(button)
suite.check("the first click asks to confirm", button.label:GetText() == "Confirm",
    button.label:GetText())
suite.check("and changes nothing yet", ns.db.trackerHidden == true and reloads == 0)

local before = {}
for key, value in pairs(ns.db) do
    if not listed[key] and key ~= "goals" and key ~= "settingsRestored" then before[key] = Flat(value) end
end

button:GetScript("OnClick")(button)
suite.check("the second click puts the settings back", ns.db.trackerHidden == false
    and ns.db.markersWorld == true and ns.db.lootFeed == false and ns.db.tooltipShift == nil)
for _, key in ipairs(SettingsUI.SETTING_KEYS) do
    if ns.db[key] ~= ns.DEFAULTS[key] then
        suite.check("back to how it started: " .. key, false, tostring(ns.db[key]))
    end
end
suite.check("the Arrow pick is back to how it started: TomTom's arrow", ns.db.arrowBy == nil
    and ns.Polestar.ArrowBy() == "tomtom" and ns.TomTom.IsOn() == true,
    tostring(ns.db.arrowBy) .. " " .. tostring(ns.Polestar.ArrowBy()))
suite.check("ReloadUI is never called: the game blocks it", reloads == 0, reloads)
suite.check("a click the secure button missed says to type /reload", said == "Type /reload to finish.", said)
ns.Print = print
suite.check("the button is back to Set Default", button.label:GetText() == "Set Default")

local changed = {}
for key, value in pairs(before) do
    if Flat(ns.db[key]) ~= value then changed[#changed + 1] = key end
end
for key in pairs(ns.db) do
    if before[key] == nil and not listed[key] and key ~= "goals" and key ~= "settingsRestored" then
        changed[#changed + 1] = key
    end
end
table.sort(changed)
suite.check("nothing else changed", #changed == 0, table.concat(changed, ", "))
suite.check("text size and Mute All Sounds stay", ns.db.textSize == "large" and ns.db.muteSounds == true)
suite.check("the window spot stays", ns.db.point == "TOPLEFT" and ns.db.x == 123)
suite.check("data stays", ns.db.someKillData and ns.db.someKillData[123] == 4)

-- After the reload: said once.
local said = {}
local print_ = ns.Print
ns.Print = function(text) said[#said + 1] = text end
SettingsUI:OnEnable()
SettingsUI:OnEnable()
ns.Print = print_
suite.check("chat says it once after the reload", #said == 1
    and said[1] == "Every Farmer setting is back to how it started.", table.concat(said, " | "))
suite.check("and forgets it said so", ns.db.settingsRestored == nil)

-- A first click left alone goes back to Set Default with nothing changed.
ns.db.lootFeed = true
button:GetScript("OnClick")(button)
suite.check("armed again", button.label:GetText() == "Confirm")

-- Suites share one Lua state: TomTom and Polestar go again.
_G.TomTom, _G.Polestar = nil, nil

_G.GatherMate2 = nil
suite.done()

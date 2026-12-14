-- A number kept from prices is worked out again when the prices move (bug
-- pass, 2026-12-14).
--
-- Gather to cap kept each stop's gold an hour on a key with no price in
-- it, so an auction scan left the old number until a skill-up. Grind to
-- 60's Per Kill had the same miss on 2026-12-06. Both now keep their
-- numbers on Value.Stamp(): the price sources picked and the auction
-- scans finished. The guard at the end fails when code reads the scan
-- count itself instead of the one stamp, so a new kept number made from
-- prices starts from Value.Stamp.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("pricestamp")

local ns = env.Load({ ui = true })
for _, method in ipairs({ "OnInitialize", "OnEnable" }) do
    for _, module in ipairs(ns.moduleOrder) do
        if module[method] then module[method](module) end
    end
end

local Value, GatherToCap = ns.Value, ns.GatherToCap

-- Tradeskills, which tells us when an auction scan finishes.
local watchers = {}
_G.BlackthornesTS = { Prices = { WatchScans = function(_, fn) watchers[#watchers + 1] = fn return true end } }
ns.ZoneBoard.watching = nil
suite.check("the Zone Board hears Tradeskills' scans", ns.ZoneBoard:Watch() == true and #watchers == 1)
local function ScanFinished()
    for _, fn in ipairs(watchers) do fn() end
end

--------------------------------------------------------------------------------
-- The stamp moves with a scan and with a price source picked
--------------------------------------------------------------------------------

local stamp = Value.Stamp()
ScanFinished()
suite.check("a scan moves the stamp", Value.Stamp() ~= stamp)
stamp = Value.Stamp()
Value:SetPriceOrder("auctionator")
suite.check("picking Auctionator first moves it", Value.Stamp() ~= stamp)
stamp = Value.Stamp()
Value:SetUsesOtherAddons(false)
suite.check("turning other price addons off moves it", Value.Stamp() ~= stamp)
stamp = Value.Stamp()
Value:SetTSMSource("DBMarket")
suite.check("a TSM source typed moves it", Value.Stamp() ~= stamp)
stamp = Value.Stamp()
Value:SetTSMGearSource("DBMarket")
suite.check("a TSM gear source typed moves it", Value.Stamp() ~= stamp)
Value:SetPriceOrder("tsm")
Value:SetUsesOtherAddons(true)
Value:SetTSMSource(nil)
Value:SetTSMGearSource(nil)

local prices = ns.LevelUp.Prices()
ScanFinished()
suite.check("Grind to 60's Per Kill hangs on it", ns.LevelUp.Prices() ~= prices)

--------------------------------------------------------------------------------
-- Gather to cap's gold an hour follows a scan
--------------------------------------------------------------------------------

local getProfessions, getProfessionInfo = _G.GetProfessions, _G.GetProfessionInfo
_G.GetProfessions = function() return 1 end
_G.GetProfessionInfo = function() return "Mining", 0, 87, 150 end
local price = 10
local priceNow = Value.UnitPriceNow
Value.UnitPriceNow = function(_, id) if id then return price, "auction" end end

local function NowStop()
    for _, stop in ipairs(GatherToCap:Path("ore").stops) do
        if stop.state == "now" then return stop end
    end
end

local before = NowStop()
suite.check("a stop to gather now", before ~= nil and before.perHour ~= nil)
price = 500
ScanFinished()
local after = NowStop()
GatherToCap.kept = nil
local fresh = NowStop()
suite.check("after a scan the stop shows the new gold an hour",
    after.perHour == fresh.perHour and after.perHour ~= before.perHour,
    tostring(before.perHour) .. " -> " .. tostring(after.perHour) .. ", new " .. tostring(fresh.perHour))
Value.UnitPriceNow = priceNow

--------------------------------------------------------------------------------
-- Guard: the scan count is read only through Value.Stamp
--------------------------------------------------------------------------------

local ALLOWED = { ["Logic/Value.lua"] = true, ["Logic/ZoneBoard.lua"] = true }
local readers, files = {}, {}
-- Every file the game loads, from the TOC; Core, UI and Logic only.
local toc = io.open(lfs_cwd .. "/Blackthornes_Farmer.toc", "r")
for line in toc:lines() do
    local file = line:gsub("\\", "/"):gsub("%s+$", "")
    if file:match("^Core/.+%.lua$") or file:match("^UI/.+%.lua$") or file:match("^Logic/.+%.lua$") then
        files[#files + 1] = file
    end
end
toc:close()
suite.check("the TOC lists the files", #files > 100, #files)
for _, path in ipairs(files) do
    if not ALLOWED[path] then
        local handle = io.open(lfs_cwd .. "/" .. path, "r")
        local text = handle and handle:read("*a") or ""
        if handle then handle:close() end
        for line in text:gmatch("[^\n]+") do
            if line:find("worthVersion", 1, true) and not line:match("^%s*%-%-") then
                readers[#readers + 1] = path
                break
            end
        end
    end
end
suite.check("only Value.Stamp reads the scan count", #readers == 0, table.concat(readers, ", "))

_G.BlackthornesTS = nil
-- Suites share one Lua state: the professions go back.
_G.GetProfessions, _G.GetProfessionInfo = getProfessions, getProfessionInfo
suite.done()

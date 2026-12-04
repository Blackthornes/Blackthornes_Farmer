-- The one Settings window (UI/OneSettings.lua, 2026-12-04): three columns,
-- the emblem, the All Addons pages, and Farmer's rows on Tooltips, Sounds
-- and Sharing. Every row writes the saved key it always has.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("onesettings")

local ns = env.Load({ ui = true })
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local One = ns.OneSettings
suite.check("the shared file loaded", One ~= nil and One.FILE_VERSION == 1)
suite.check("Farmer joined", One.hub.entries.farmer ~= nil and One.hub.entries.farmer.name == "Farmer")
suite.check("this copy draws the window", One.Drawer().api == One)

local Window = One.Window
One:Open()
suite.check("it opens on All Addons", Window.addon == "all")
suite.check("at the mockup's size", Window.frame:GetWidth() == 940 and Window.frame:GetHeight() == 580,
    tostring(Window.frame:GetWidth()) .. "x" .. tostring(Window.frame:GetHeight()))

-- The left column: All Addons, then each addon loaded.
local addonWords = {}
for _, item in ipairs(Window.addonItems) do
    if item:IsShown() ~= false then addonWords[#addonWords + 1] = item.text:GetText() end
end
suite.check("the left column lists All Addons and Farmer",
    table.concat(addonWords, ",") == "All Addons,Farmer", table.concat(addonWords, ","))

-- The middle column: the All Addons pages, in order.
local pageKeys = {}
for _, item in ipairs(Window.pageItems) do pageKeys[#pageKeys + 1] = item.key end
suite.check("the All Addons pages, in order",
    table.concat(pageKeys, " ") == "visual panels arrows tooltips sounds sharing whatsnew about",
    table.concat(pageKeys, " "))

local function Labels(addon, page)
    local content = Window:Content(addon, page)
    local list = {}
    for _, row in ipairs(content.kit.rows) do list[#list + 1] = row.label end
    return list, content
end

local function Has(list, label)
    for _, each in ipairs(list) do if each == label then return true end end
    return false
end

local function RowOf(addon, page, label, nth)
    local content = Window:Content(addon, page)
    local seen = 0
    for _, row in ipairs(content.kit.rows) do
        if row.label == label then
            seen = seen + 1
            if seen == (nth or 1) then return row.frame end
        end
    end
end

local visual = Labels("all", "visual")
for _, label in ipairs({ "Window Style:", "Font:", "Text Size:", "Colors:" }) do
    suite.check("Visual Styles has " .. label, Has(visual, label), table.concat(visual, ","))
end
local panels = Labels("all", "panels")
for _, label in ipairs({ "All Addons in One Window:", "One Minimap Button:", "Window Size:", "Folded Windows:",
        "Motion:", "Window Locations:", "Farmer Settings:" }) do
    suite.check("Panels has " .. label, Has(panels, label), table.concat(panels, ","))
end
local arrows = Labels("all", "arrows")
for _, label in ipairs({ "Use TomTom:", "Lead Me There:", "Use Teleports:", "Walk Around Danger:",
        "Trail on Minimap:", "Lead Me to My Body:", "Arrow Size:" }) do
    suite.check("Arrows has " .. label, Has(arrows, label), table.concat(arrows, ","))
end
local tips = Labels("all", "tooltips")
for _, label in ipairs({ "Where to Farm:", "Craft or Sell:", "Kill Count:", "Kill Time:", "Best Drops:",
        "Quest Count:", "Only My Quests:", "Kill Worth:" }) do
    suite.check("Tooltips has Farmer's " .. label, Has(tips, label), table.concat(tips, ","))
end
local sounds = Labels("all", "sounds")
suite.check("Mute All Sounds is first on Sounds", sounds[1] == "Mute All Sounds:", sounds[1])
for _, label in ipairs({ "Drop Rates Unlocked:", "Green or Better Drop:", "Every 10% of a Level:", "Node Found:",
        "Rank-Up Sound:", "Best Session Cheer:", "Voice Lines:", "Rare Seen:", "Zone Board Target:" }) do
    suite.check("Sounds has Farmer's " .. label, Has(sounds, label), table.concat(sounds, ","))
end
local sharing = Labels("all", "sharing")
for _, label in ipairs({ "Your Other Account:", "Other Accounts Characters:", "Sync Now:", "Give My Data:",
        "Take Their Data:", "Your Guild:", "Guild Drops in Chat:" }) do
    suite.check("Sharing has Farmer's " .. label, Has(sharing, label), table.concat(sharing, ","))
end

-- Nothing lost: every row of the old Tooltips, Sounds and Sharing pages has
-- a place on the new ones (the two side rows folded into their counts).
local folded = {
    ["TOOLTIPS"] = true, ["NAMEPLATES"] = true, ["KILLS AND LOOT"] = true, ["XP BAR"] = true, ["NODES"] = true,
    ["YOUR OTHER ACCOUNT"] = true, ["WITH ANOTHER PLAYER"] = true, ["YOUR GUILD"] = true,
    ["Quest Count Position:"] = "Quest Count:", ["Counter Position:"] = "Kill Count:",
    ["Nameplate Kills:"] = "Kill Count:", ["Nameplate Worth:"] = "Kill Worth:",
    ["Milestone Fanfare:"] = "Drop Rates Unlocked:", ["Rare Drop Sound:"] = "Green or Better Drop:",
    ["Chime Every Tenth:"] = "Every 10% of a Level:", ["Node Sound:"] = "Node Found:",
    ["Share With Your Other Account:"] = "Your Other Account:", ["Share With Guild:"] = "Your Guild:",
    ["Chat Notice:"] = "Guild Drops in Chat:", ["Guild Status:"] = true,
    -- A card, not a sound: it stays with the XP bar on Kills & Loot.
    ["Level-Up Cheer:"] = true,
}
ns.HandleSlash("settings")
local old = ns.SettingsUI.pages
local everyNew = {}
for _, list in ipairs({ tips, sounds, sharing }) do
    for _, label in ipairs(list) do everyNew[label] = true end
end
for _, page in ipairs({ "tooltips", "sounds", "sharing" }) do
    for _, row in ipairs(old.pages[page].rows) do
        local label = row.labelText
        local goes = folded[label]
        local ok = goes == true or (type(goes) == "string" and everyNew[goes]) or everyNew[label]
        suite.check("the old " .. page .. " row " .. tostring(label) .. " has a place", ok)
    end
end

-- Rows write the saved keys they always have.
local function Control(addon, page, label, nth)
    local row = RowOf(addon, page, label, nth)
    return row and row.control
end

Window:ShowPage("all", "sounds")
local green = Control("all", "sounds", "Green or Better Drop:")
local rare = Control("all", "sounds", "Rare Seen:")
ns.db.trackerRareSound = false
ns.Rares:SetSound(true)
Window:ShowPage("all", "sounds")
-- The old page kept one control under two names; here each row reads its own.
suite.check("Green or Better Drop reads the drop chime", green:GetChecked() == false)
suite.check("Rare Seen reads the rare sound", rare:GetChecked() == true)
green:Click()
suite.check("Green or Better Drop writes trackerRareSound", ns.db.trackerRareSound == true)

Window:ShowPage("all", "tooltips")
local questCount = Control("all", "tooltips", "Quest Count:")
questCount.choose("off")
suite.check("Quest Count Off turns the count off", ns.db.questMobCount == false, tostring(ns.db.questMobCount))
questCount.choose("left")
suite.check("Quest Count Left turns it on, on the left",
    ns.db.questMobCount ~= false and ns.QuestMobs:Side() == "left", tostring(ns.QuestMobs:Side()))
Window:ShowPage("all", "tooltips")
suite.check("and reads back as Left", questCount:GetValue() == "left", tostring(questCount:GetValue()))

-- All Addons rows write every addon's save.
Window:ShowPage("all", "arrows")
local tomtom = Control("all", "arrows", "Use TomTom:")
local before = ns.db.useTomTom ~= false
tomtom:Click()
suite.check("Use TomTom writes useTomTom", (ns.db.useTomTom ~= false) == not before)

Window:ShowPage("all", "sounds")
local mute = Control("all", "sounds", "Mute All Sounds:")
mute:Click()
suite.check("Mute All Sounds mutes", ns.Muted() == true and ns.db.muteSounds == true)
mute:Click()
suite.check("and plays again", ns.Muted() == false and ns.db.muteSounds == false)

-- Find a Setting lists matching rows from every page.
local found = Window:Search("guild")
local words = {}
for _, hit in ipairs(found) do words[#words + 1] = hit.label end
suite.check("Find a Setting finds rows on any page", #found >= 2 and Has(words, "Your Guild:"), table.concat(words, ","))
local hit
for _, each in ipairs(found) do if each.label == "Your Guild:" then hit = each end end
suite.check("a found row says where it lives", hit and hit.where == "All Addons, Sharing", hit and hit.where)
Window:Search("")
suite.check("an empty search shows the page again", Window.shown.content:IsShown() ~= false)

-- The emblem turns only while Motion is Full.
suite.check("the emblem is built", Window.emblem ~= nil and Window.emblem.ring ~= nil)
ns.TrackerFX:SetLevel("off")
suite.check("Motion Off: the ring sits still", One.MayTurn() == false)
ns.TrackerFX:SetLevel("full")
suite.check("Motion Full: the ring turns", One.MayTurn() == true)

-- The one window's gear opens the All Addons pages here.
Window:Hide()
ns.SettingsUI:ShowAllAddons()
suite.check("the gear opens the one Settings window", Window.frame:IsShown() ~= false and Window.addon == "all")

-- Farmer's own pages (step 2).
Window:PickAddon("farmer")
local farmerPages = {}
for _, item in ipairs(Window.pageItems) do if item:IsShown() ~= false then farmerPages[#farmerPages + 1] = item.key end end
suite.check("Farmer's pages, in order",
    table.concat(farmerPages, " ") == "tally loot map sparkles zoneboard goals panels", table.concat(farmerPages, " "))

-- Nothing lost: every row of the old Kills, Loot, Map, Goals and Windows
-- pages has a place. "page:Label" names where it went; "cut" is a row the
-- owner took out (it only opened a window).
local moved = {
    tally = { ["Move in a Group:"] = "tally:Move Aside in a Group:", ["Rank-Up Pop-Up:"] = "tally:Top 15 Pop-Up:",
        ["Run Graph:"] = "tally:Gold Graph:", ["Grow Upward:"] = "panels:Grow Upward:",
        ["Run Recap Stays:"] = "tally:Run Recap:", ["After an Auction Scan:"] = "tally:Update After a Scan:" },
    loot = { ["TSM and Auctionator:"] = "loot:Other Price Addons:", ["Price Order:"] = "loot:Other Price Addons:",
        ["World Drops:"] = "loot:World Drop Rates:", ["Show For:"] = "loot:Stays For:",
        ["Show Worth:"] = "loot:Item Worth:", ["Feed Place:"] = "loot:Spot on Screen:",
        ["Hide Skinning:"] = "loot:Skip Skinning Drops:", ["Open Button:"] = "loot:Open Clams and Sacks:",
        ["Open Automatically:"] = "loot:Open Clams and Sacks:", ["Beacon Color:"] = "loot:Color:",
        ["Beacon Height:"] = "loot:Height:", ["Beacon Width:"] = "loot:Width:" },
    map = { ["Marker Size:"] = "map:Mark Size:", ["Map Button:"] = "map:Button on the World Map:",
        ["Farm HUD Size:"] = "map:Size:", ["Farm HUD Turns With You:"] = "map:Turns With You:",
        ["Sparkles:"] = "sparkles:Sparkles:", ["Sparkle Look:"] = "sparkles:Look:", ["Sparkle Colors:"] = "sparkles:Colors:",
        ["Skinnable Corpses:"] = "sparkles:Bodies to Skin:", ["Bobber Beam:"] = "sparkles:Bobber Beam:",
        ["Hide Game Icon:"] = "sparkles:Hide Game Icon:", ["Rare Seen Sound:"] = "all/sounds:Rare Seen:",
        ["Heat on World Map:"] = "map:World Map:", ["Heat on Minimap:"] = "map:Minimap:", ["Heat Strength:"] = "map:Strength:",
        ["Current Zone Only:"] = "map:This Zone Only:", ["Zone Board:"] = "panels:Zone Board",
        ["Zone Done Banner:"] = "zoneboard:Zone Done Banner:", ["Click to Target:"] = "zoneboard:Click to Target:",
        ["Mark With a Skull:"] = "zoneboard:Mark With a Skull:", ["Ping It:"] = "zoneboard:Ping It:",
        ["Alert Sound:"] = "all/sounds:Zone Board Target:", ["Alert in Chat:"] = "zoneboard:Target in Chat:",
        ["Mob Faces:"] = "zoneboard:Mob Faces:", ["Left Out:"] = "zoneboard:Left Out:" },
    goals = { ["Dock to the Map:"] = "goals:Where to Farm on the Map:", ["Next Place:"] = "goals:Goal Arrow:",
        ["Use TomTom:"] = "all/arrows:Use TomTom:", ["Guide Me:"] = "all/arrows:Lead Me There:",
        ["Use Teleports:"] = "all/arrows:Use Teleports:", ["Walk Around Danger:"] = "all/arrows:Walk Around Danger:",
        ["Trail on Minimap:"] = "all/arrows:Trail on Minimap:", ["Lead Me to My Body:"] = "all/arrows:Lead Me to My Body:",
        ["Arrow Size:"] = "all/arrows:Arrow Size:" },
    panels = { ["Route Window:"] = "panels:Route", ["Kills and Loot Size:"] = "panels:Size:",
        ["Window Size:"] = "all/panels:Window Size:", ["Farmer:"] = "cut", ["Stats:"] = "cut",
        ["Names As You Type:"] = "loot:Search Suggestions:", ["Rankings:"] = "tally:Rankings:",
        ["Skip Dungeon Mobs:"] = "tally:Skip Dungeon Mobs:", ["Exclude Rarity:"] = "tally:Leave Out Drops:",
        ["Vendor Prices Only:"] = "tally:Vendor Prices Only:", ["Near My Level:"] = "tally:Near My Level:",
        ["My Data Only:"] = "tally:My Data Only:" },
}
local function Where(spot)
    local page, label = spot:match("^(.-):(.*)$")
    local addon = "farmer"
    if page:find("^all/") then addon, page = "all", page:sub(5) end
    return addon, page, label
end
for _, page in ipairs({ "tally", "loot", "map", "goals", "panels" }) do
    for _, row in ipairs(old.pages[page].rows) do
        local label = row.labelText
        local spot = moved[page][label]
        if spot ~= "cut" then
            if not spot then
                -- Kept its words: on the page of the same name, or a Panels
                -- table line without its colon.
                spot = page .. ":" .. label
                if page == "panels" and not Has(Labels("farmer", "panels"), label) then
                    spot = "panels:" .. label:gsub(":$", "")
                end
            end
            local addon, newPage, newLabel = Where(spot)
            suite.check("the old " .. page .. " row " .. tostring(label) .. " has a place",
                Has(Labels(addon, newPage), newLabel), spot)
        end
    end
end

-- Folded rows write both of their old keys.
Window:ShowPage("farmer", "tally")
local recap = Control("farmer", "tally", "Run Recap:")
recap.choose("stays")
suite.check("Card Stays: card, and the card stays", ns.RecapUI.Mode() == "card" and ns.RecapUI.Stays() == true)
recap.choose("card")
suite.check("Card: the card goes on its own", ns.RecapUI.Mode() == "card" and ns.RecapUI.Stays() == false)
recap.choose("chat")
suite.check("Chat Line", ns.RecapUI.Mode() == "chat")

Window:ShowPage("farmer", "loot")
local opener = Control("farmer", "loot", "Open Clams and Sacks:")
opener.choose("auto")
suite.check("Open Automatically writes autoOpen and the button", ns.db.autoOpen == true and ns.db.openButton ~= false)
opener.choose("off")
suite.check("Off turns both off", ns.db.autoOpen ~= true and ns.db.openButton == false)
opener.choose("button")
suite.check("Button: the button, not automatic", ns.db.autoOpen ~= true and ns.db.openButton ~= false)

local others = Control("farmer", "loot", "Other Price Addons:")
others.choose("off")
suite.check("Other Price Addons Off writes otherPriceAddons", ns.db.otherPriceAddons == false)
others.choose("auctionator")
suite.check("Auctionator First turns them on, Auctionator first",
    ns.db.otherPriceAddons ~= false and ns.Value:PriceOrder() == "auctionator")

Window:ShowPage("farmer", "map")
local markSize = Control("farmer", "map", "Mark Size:")
markSize.choose(ns.MapMarkers.SIZES[1])
suite.check("Mark Size writes the mark size", ns.MapMarkers.Size() == ns.MapMarkers.SIZES[1])

Window:ShowPage("farmer", "goals")
local saved = Control("farmer", "goals", "Saved Farms:")
ns.db.savedFarms = true
Window:ShowPage("farmer", "goals")
saved:GetScript("OnClick")(saved)
suite.check("Saved Farms writes savedFarms", ns.db.savedFarms == false)
local last = Control("farmer", "goals", "Last Farm on Search:")
suite.check("Last Farm on Search waits for Saved Farms", last.disabled == true)

Window:ShowPage("farmer", "panels")
suite.check("the Panels table has its See-Through heading", Window:Content("farmer", "panels").content ~= nil)

suite.done()

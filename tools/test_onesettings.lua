-- The one Settings window (UI/OneSettings.lua, 2026-12-04): three columns,
-- the emblem, the All Addons pages, and Farmer's rows on Tooltips, Sounds
-- and Sharing. Every row writes the saved key it always has.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("onesettings")

local ns = env.Load({ ui = true })
env.Enable(ns)

local One = ns.OneSettings
suite.check("the shared file loaded", One ~= nil and One.FILE_VERSION == 10)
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
for _, label in ipairs({ "Lead Me There:", "Use Teleports:", "Walk Around Danger:",
        "Trail on Minimap:", "Lead Me to My Body:", "Arrow Size:" }) do
    suite.check("Arrows has " .. label, Has(arrows, label), table.concat(arrows, ","))
end
local tips = Labels("all", "tooltips")
for _, label in ipairs({ "Where to Farm:", "Craft or Sell:", "Kill Count:", "Kill Time:", "Best Drops:",
        "Quest Count:", "Only My Quests:", "Hide Count After 20 Kills:", "Kill Worth:" }) do
    suite.check("Tooltips has Farmer's " .. label, Has(tips, label), table.concat(tips, ","))
end
local sounds = Labels("all", "sounds")
suite.check("Mute All Sounds is first on Sounds", sounds[1] == "Mute All Sounds:", sounds[1])
for _, label in ipairs({ "Drop Rates Unlocked:", "Drop Sound:", "Every 10% of a Level:", "Node Found:",
        "Rank-Up Sound:", "Best Session Cheer:", "Voice Lines:", "Rare Seen:", "Zone Board Target:" }) do
    suite.check("Sounds has Farmer's " .. label, Has(sounds, label), table.concat(sounds, ","))
end
local sharing = Labels("all", "sharing")
for _, label in ipairs({ "Your Other Account:", "Other Accounts Characters:", "Sync Now:", "Give My Data:",
        "Take Their Data:", "Your Guild:", "Guild Drops in Chat:" }) do
    suite.check("Sharing has Farmer's " .. label, Has(sharing, label), table.concat(sharing, ","))
end

-- Rows write the saved keys they always have.
local function Control(addon, page, label, nth)
    local row = RowOf(addon, page, label, nth)
    return row and row.control
end

Window:ShowPage("all", "sounds")
local drop = Control("all", "sounds", "Drop Sound:")
local rare = Control("all", "sounds", "Rare Seen:")
ns.db.trackerRareSound = false
ns.Rares:SetSound(true)
Window:ShowPage("all", "sounds")
suite.check("Drop Sound reads an old off as Off", drop:GetValue() == "off", tostring(drop:GetValue()))
suite.check("Rare Seen reads the rare sound", rare:GetChecked() == true)
ns.db.trackerRareSound = true
Window:ShowPage("all", "sounds")
suite.check("an old on reads as Green", drop:GetValue() == "green", tostring(drop:GetValue()))
ns.db.trackerRareSound = nil
Window:ShowPage("all", "sounds")
suite.check("never touched reads as Green", drop:GetValue() == "green", tostring(drop:GetValue()))
for _, pick in ipairs({ { "epic", 4 }, { "blue", 3 }, { "off", false }, { "green", true } }) do
    drop.choose(pick[1])
    suite.check("Drop Sound " .. pick[1] .. " is saved", ns.db.trackerRareSound == pick[2],
        tostring(ns.db.trackerRareSound))
    Window:ShowPage("all", "sounds")
    suite.check("and reads back as " .. pick[1], drop:GetValue() == pick[1], tostring(drop:GetValue()))
end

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
suite.check("without TomTom or Polestar there is no Arrow pick", not Has(Labels("all", "arrows"), "Arrow:"))
_G.TomTom = { AddWaypoint = function() return {} end, RemoveWaypoint = function() end }
for id in pairs(Window.contents) do if tostring(id):find("arrows", 1, true) then Window.contents[id] = nil end end
Window:ShowPage("all", "arrows")
local arrowBy = Control("all", "arrows", "Arrow:")
suite.check("with TomTom the Arrow pick shows", arrowBy ~= nil)
arrowBy.choose("ours")
suite.check("Arrow: Blackthornes writes arrowBy and unticks useTomTom", ns.db.arrowBy == "ours" and ns.db.useTomTom == false)
arrowBy.choose("tomtom")
suite.check("Arrow: TomTom ticks useTomTom", ns.db.arrowBy == "tomtom" and ns.db.useTomTom == true)
_G.TomTom = nil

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

-- Step 5: the old pages are gone. The old ways in open the one window on
-- the right page.
suite.check("the old page builder is gone", ns.SettingsUI.pages == nil and ns.SettingsPages == nil)
Window:Hide()
ns.SettingsUI:Show()
suite.check("Settings opens Farmer's pages", ns.SettingsUI:IsShown() and Window.addon == "farmer", tostring(Window.addon))
ns.SettingsUI:Show("windows")
suite.check("the old Windows page opens Panels", Window.addon == "farmer" and Window.page == "panels", tostring(Window.page))
ns.SettingsUI:Show("tally")
suite.check("a page of its own opens by its key", Window.addon == "farmer" and Window.page == "tally", tostring(Window.page))
ns.SettingsUI:Show("tooltips")
suite.check("the old Tooltips page opens All Addons", Window.addon == "all", tostring(Window.addon))
ns.SettingsUI:Hide()
suite.check("Hide closes it", not ns.SettingsUI:IsShown())
ns.HandleSlash("settings")
suite.check("/farm settings opens it", ns.SettingsUI:IsShown())
ns.HandleSlash("settings")
suite.check("and closes it", not ns.SettingsUI:IsShown())
ns.FarmerTabs:Open("settings")
suite.check("the Settings tab opens it", ns.SettingsUI:IsShown() and Window.addon == "farmer")
ns.SettingsUI:Hide()
Window:Open()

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

-- What's New: Open only opens; a second click leaves the window up.
Window:ShowPage("all", "whatsnew")
local newsRow = RowOf("all", "whatsnew", "What's New:")
local newsButton = newsRow and (newsRow.control or newsRow.button)
local WN = ns.WhatsNew
local newsOwner = WN.Owner()
if newsOwner.frame then newsOwner.frame:Hide() end
newsOwner.closing = nil
if newsButton then
    newsButton:Click()
    suite.check("What's New: Open opens the window", newsOwner.frame and newsOwner.frame:IsShown())
    newsButton:Click()
    suite.check("a second click leaves it open", newsOwner.frame:IsShown() == true and not newsOwner.closing)
else
    suite.check("the What's New Open button was found", false)
end

-- Find a Setting: rows used again, and no row its page hides.
dofile(lfs_cwd .. "/tools/findsetting.lua")(ns, suite.check)

suite.done()

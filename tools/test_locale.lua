-- The translations: on a German client the windows and settings speak
-- Deutsch, on any other they speak English, and a word with no German line
-- falls back to its English key. L.Format puts values named by place
-- ("%2$s ... %1$d") in order, which the tests' Lua 5.1 cannot do itself.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("locale")

--- Every row label on every settings page, as one lookup.
local function SettingsLabels(ns)
    env.Enable(ns)
    local labels = {}
    for _, addon in ipairs({ "farmer", "all" }) do
        for _, page in ipairs(ns.OneSettings.hub.entries[addon] and ns.OneSettings.hub.entries[addon].pages
            or ns.OneSettings.ALL_PAGES) do
            local _, rows = env.SettingsRows(ns, addon, page.key)
            for _, row in ipairs(rows) do
                if row.label then labels[row.label] = true end
            end
        end
    end
    ns.OneSettings:Hide()
    return labels
end

-- English first.
local ns = env.Load({ ui = true })
local L = ns.L
suite.check("English shows English", L["Hide skinning"] == "Hide skinning")
suite.check("and formats as before", L.Format("Hide %s", "Kobold") == "Hide Kobold")
ns.UI:Show()
suite.check("the search window in English", ns.UI.emptyLine:GetText() == "Search for something to farm",
    ns.UI.emptyLine:GetText())
local labels = SettingsLabels(ns)
suite.check("the settings rows in English", labels["Skip Skinning Drops:"] == true)
suite.check("a creature type shows in English", ns.Grinding.TypeLabel("Beast") == "Beast")

-- A German client.
ns = env.Load({ ui = true, locale = "deDE" })
L = ns.L
ns.UI:Show()
suite.check("the search window speaks Deutsch", ns.UI.emptyLine:GetText() == "Such etwas zum Farmen",
    ns.UI.emptyLine:GetText())
labels = SettingsLabels(ns)
suite.check("the settings rows speak Deutsch", labels["Kürschnerbeute auslassen:"] == true)
suite.check("and none is left in English", labels["Skip Skinning Drops:"] == nil)
suite.check("the hide menu's line", L.Format("Hide %s", "Kobold") == "Kobold ausblenden")
suite.check("a creature type shows in Deutsch, kept in English",
    ns.Grinding.TypeLabel("Beast") == "Wildtier" and ns.Grinding.EnglishType("Beast") == "Beast",
    ns.Grinding.TypeLabel("Beast"))
suite.check("a word with no German line falls back to English",
    L["A string nobody translated"] == "A string nobody translated")
suite.check("and formats in English", L.Format("%d kobolds, %s", 3, "grey") == "3 kobolds, grey")
-- A line of the test's own, since no shipped one needs the order turned yet.
L["%s after %d kills"] = "nach %2$d Kills: %1$s"
suite.check("values named by place go where German puts them",
    L.Format("%s after %d kills", "Kobold", 50) == "nach 50 Kills: Kobold")
suite.check("a %% stays a percent sign", L.Format("%d%%", 25) == "25%")

-- The other clients: the locale, its name here, the empty search line, a
-- settings row and the hide menu's line.
for _, client in ipairs({
    { "zhCN", "Simplified Chinese", "搜索要刷的东西", "跳过剥皮掉落：", "隐藏 Kobold" },
    { "frFR", "French", "Cherche quelque chose à farmer", "Ignorer le butin de dépeçage :", "Cacher Kobold" },
    { "esES", "Spanish (Spain)", "Busca algo para farmear", "Omitir botín de desuello:", "Ocultar Kobold" },
    { "esMX", "Spanish (Latin America)", "Busca algo para farmear", "Omitir botín de desuello:", "Ocultar Kobold" },
    { "ruRU", "Russian", "Найди, что пофармить", "Без добычи снятия шкур:", "Скрыть Kobold" },
}) do
    local locale, name, search, row, hide = unpack(client)
    ns = env.Load({ ui = true, locale = locale })
    L = ns.L
    ns.UI:Show()
    suite.check("the search window speaks " .. name, ns.UI.emptyLine:GetText() == search, ns.UI.emptyLine:GetText())
    labels = SettingsLabels(ns)
    suite.check("the settings rows speak " .. name, labels[row] == true)
    suite.check("and none is left in English (" .. name .. ")", labels["Skip Skinning Drops:"] == nil)
    suite.check("the hide menu's line (" .. name .. ")", L.Format("Hide %s", "Kobold") == hide)
    suite.check("a creature type is kept in English (" .. name .. ")", ns.Grinding.EnglishType("Beast") == "Beast")
    suite.check("a word with no " .. name .. " line falls back to English",
        L["A string nobody translated"] == "A string nobody translated")
end

-- Another language that has no file shows English.
ns = env.Load({ locale = "itIT" })
suite.check("a client in a language with no file shows English", ns.L["Hide skinning"] == "Hide skinning")

_G.GetLocale = nil
suite.done()

-- No "Forever" labels (the owner, 2026-12-02): the addon is made for
-- Forever, so no badge, tag, note or filter sets Forever's mobs, drops or
-- spots apart. This reads every code file and fails on a quoted string that
-- holds the word, outside comments. The About page's note is the owner's
-- own words and stays; the export header is a comment in a saved file.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("noforeverlabel")

local ALLOWED = {
    ["UI/About.lua"] = { "WoW Forever is almost here" },
    ["Logic/Harvest.lua"] = { "-- Harvested on WoW: Forever" },
}

local function Allowed(file, line)
    for _, words in ipairs(ALLOWED[file] or {}) do
        if line:find(words, 1, true) then return true end
    end
    return false
end

local found, read = {}, 0
-- Every file the game loads, from the TOC; Core, UI and Logic only.
local files = {}
local toc = io.open(lfs_cwd .. "/Blackthornes_Farmer.toc", "r")
for line in toc:lines() do
    local file = line:gsub("\\", "/"):gsub("%s+$", "")
    if file:match("^Core/.+%.lua$") or file:match("^UI/.+%.lua$") or file:match("^Logic/.+%.lua$") then
        files[#files + 1] = file
    end
end
toc:close()

for _, file in ipairs(files) do
    local handle = io.open(lfs_cwd .. "/" .. file, "r")
    if handle then
        read = read + 1
        local n = 0
        for line in handle:lines() do
            n = n + 1
            local code = line:gsub("^%s*%-%-.*$", "")
            -- Strings only: "...Forever..." or '...Forever...'.
            if (code:find('"[^"]*Forever[^"]*"') or code:find("'[^']*Forever[^']*'"))
                and not Allowed(file, line) then
                found[#found + 1] = file .. ":" .. n
            end
        end
        handle:close()
    end
end

suite.check("every code file was read", read > 50, read)
suite.check("no player text calls anything Forever's", #found == 0, table.concat(found, ", "))

suite.done()

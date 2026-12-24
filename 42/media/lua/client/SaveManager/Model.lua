SaveManagerModel = {}
local M = SaveManagerModel

-- Saved membership, independent of global enablement, installed metadata and
-- other mods' Lua. Keep upstream RV Interior separate from the author's fork.
local brands = {
    {ids={"ZomBoy"},name="Zom-Boy",color={0.56,0.72,0.59}},
    {ids={"NomadWheels","RVInteriorRepair"},name="Nomad Wheels",color={0.72,0.65,0.49}},
    {ids={"KnoxDeck","RadialReach"},name="Knox Deck",color={0.54,0.66,0.75}},
    {ids={"CamperVanUI"},name="Camper Van UI",color={0.65,0.72,0.56}},
    {ids={"KnoxCourier"},name="Knox Courier",color={0.64,0.65,0.75}},
    {ids={"GunsOfMarz","MarzGuns"},name="Guns of Marz",color={0.75,0.60,0.51}},
    {ids={"1VCESTANDARD"},name="Vanilla Clothing Expansion",shortName="Vanilla Clothing",color={0.69,0.61,0.73}},
    -- Exact vehicle IDs from installed KI5 mod.info files. Do not infer the
    -- family from car-like IDs or a shared library (damnlib / damnlibGlass).
    {ids={"67gt500","69camaro","69fordMustang","69fordMustangExtra","70chevelle",
        "76chevyKseries","76chevyKseriesExpanded","77firebird","80manKat1","82oshkoshM911",
        "82porsche911","83gmcGseriesVans","83gmcVanduraATeam","85chevyStepVan",
        "85chevyStepVanexpanded","87fordB700","89defender","92amgeneralM998",
        "92amgeneralM998extra","97bushmaster","KI5campers","KI5trailers"},
        name="KI5",color={0.61,0.69,0.70}},
    {ids={"Authentic Z - Current","AuthenticZLite","AuthenticZBackpacks+"},name="Authentic Z",color={0.70,0.65,0.55}},
    {ids={"VB_CommonSense","BB_CommonSense"},name="Common Sense",color={0.59,0.71,0.65}},
}
function M.brands(save)
    local result = {}
    if not save or not save.activeMods then return result end
    local ok, membership = pcall(function()
        local ids = save.activeMods:getMods()
        local found = {}
        for i = 0, ids:size() - 1 do found[ids:get(i)] = true end
        return found
    end)
    if not ok then return result end
    for _, brand in ipairs(brands) do
        for _, id in ipairs(brand.ids) do
            if membership[id] then result[#result+1] = brand; break end
        end
    end
    return result
end

function M.primaryCharacter(save)
    local living, named
    for _, player in ipairs(save.players or {}) do
        if player.name and player.name ~= "" then
            named = named or player
            if not player.isDead then
                if player.sqlID == 1 then return player end
                living = living or player
            end
        end
    end
    return living or named
end

function M.characterName(save)
    local player = M.primaryCharacter(save)
    return player and player.name or save.saveName
end

-- Only fields supplied by getSaveInfo; no player loading or save-file decoding.
function M.detailRows(save)
    if not save then return {} end
    local rows = {}
    local player = M.primaryCharacter(save)
    if player then
        rows[#rows + 1] = "Survivor: " .. player.name
    end
    if #(save.players or {}) > 1 then
        local alive, dead = 0, 0
        for _, character in ipairs(save.players) do
            if character.isDead == true then dead = dead + 1
            elseif character.isDead == false then alive = alive + 1 end
        end
        local counts = alive + dead == #save.players and (" (" .. alive .. " alive, " .. dead .. " deceased)") or ""
        rows[#rows + 1] = "Characters: " .. #save.players .. counts
    end
    if save.difficulty and save.difficulty ~= "" then rows[#rows + 1] = "Difficulty: " .. save.difficulty end
    return rows
end

function M.survivors(info)
    local names = {}
    for _, player in ipairs(info.players or {}) do
        names[#names + 1] = tostring(player.name or "Unknown survivor") .. (player.isDead and " (dead)" or "")
    end
    return #names > 0 and table.concat(names, ", ") or "No survivor information"
end

function M.discover()
    local saves = {}
    -- Keep the game's directory order for Recent; do not sort localized date strings.
    for rank, folder in ipairs(getFullSaveDirectoryTable()) do
        local ok, info = pcall(getSaveInfo, folder)
        ok = ok and type(info) == "table"
        info = ok and info or {}
        local dateOK, date = pcall(getLastPlayedDate, folder)
        saves[#saves + 1] = {
            folder = folder, rank = rank, saveName = info.saveName or folder,
            gameMode = info.gameMode or "Unknown", worldVersion = info.worldVersion,
            mapName = info.mapName, difficulty = info.difficulty, activeMods = info.activeMods,
            players = info.players or {}, playerAlive = info.playerAlive,
            lastPlayed = (dateOK and date) or "Unknown last played date",
            metadataDate = info.lastPlayed,
            readError = not ok,
        }
        -- Discovery is also rerun after Apply; renders never resolve mods.
        saves[#saves].brands = M.brands(saves[#saves])
    end
    return saves
end

function M.filter(saves, query, order)
    local result = {}
    query = string.lower(query or "")
    for _, save in ipairs(saves) do
        local haystack = save.saveName .. " " .. save.gameMode .. " " .. M.survivors(save)
        if string.find(string.lower(haystack), query, 1, true) then result[#result + 1] = save end
    end
    table.sort(result, function(a, b)
        if order == 2 and string.lower(M.characterName(a)) ~= string.lower(M.characterName(b)) then
            return string.lower(M.characterName(a)) < string.lower(M.characterName(b))
        elseif order == 3 and a.gameMode ~= b.gameMode then return a.gameMode < b.gameMode end
        return a.rank < b.rank
    end)
    return result
end

function M.mods(save)
    local result, unavailable = {}, 0
    if save.activeMods then
        local ids = save.activeMods:getMods()
        for i = 0, ids:size() - 1 do
            local id = ids:get(i)
            local info = getModInfoByID(id)
            local available = info ~= nil and info:isAvailable()
            if not available then unavailable = unavailable + 1 end
            result[#result + 1] = { id = id, name = info and info:getName() or id, available = available }
        end
    end
    table.sort(result, function(a, b)
        if a.available ~= b.available then return not a.available end
        local an, bn = string.lower(a.name), string.lower(b.name)
        if an ~= bn then return an < bn end
        return a.id < b.id
    end)
    return result, unavailable
end

function M.problem(save, currentVersion)
    local version = tonumber(save.worldVersion)
    if save.readError or not version or not save.mapName then return "Save metadata is missing or unreadable" end
    if version == 0 then return "Save world data is corrupt" end
    if version <= 200 then return "World format is too old for this game" end
    if version > currentVersion then return "Save was created with a newer world format" end
    if save.mapsAvailable == false then
        local names = {}
        for name in pairs(save.mapMissing or {}) do names[#names + 1] = name end
        table.sort(names)
        return "Missing maps: " .. table.concat(names, ", ")
    end
    if not save.playerAlive and save.gameMode == "A Really CD DA" then return "This challenge survivor has died" end
    return nil
end

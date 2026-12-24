-- Share vanilla's library, preserving its favourites and unrelated records.
SaveManagerModPresets = {}
local P = SaveManagerModPresets
local filename = "pz_modlist_settings.cfg"

function P.validName(name)
    return type(name)=="string" and #name>0 and #name<=128 and name~="!fav!"
        and not name:find("[%c:]") and SandboxOptions.isValidPresetName(name)
end

local function parse(line)
    local name, body = line:match("^([^:]+):(.*)$")
    if not name then return end
    local ids, seen = {}, {}
    for id in body:gmatch("([^;]+)") do
        if not seen[id] then ids[#ids+1]=id;seen[id]=true end
    end
    return name, ids
end

function P.read()
    local file
    local ok, result = pcall(function()
        local library = {presets={}, lines={}}
        local bytes = 0
        local function collect(line)
            bytes=bytes+#line
            if bytes>1048576 then return false end
            library.lines[#library.lines+1]=line
            local name, ids = parse(line)
            if name and not (#library.lines==1 and name=="!fav!") then library.presets[name]=ids end
            return true
        end
        -- 42.23 isolates the legacy file functions in per-mod storage.
        -- Use the same handle as ModSelector and never retry a failure privately.
        if GameFile and GameFile.MOD_LIST_SETTINGS then
            for _,line in iter(GameFile.MOD_LIST_SETTINGS:lines()) do
                if not collect(line) then return nil end
            end
            return library
        end
        file = getFileReader(filename, true)
        if not file then return nil end
        local line = file:readLine()
        while line~=nil do
            if not collect(line) then return nil end
            line=file:readLine()
        end
        return library
    end)
    local closed = true
    if file then
        local closeOK, result=pcall(function() return file:close() end)
        closed=closeOK and result~=false
    end
    if not ok or not result or not closed then return nil, "Could not read the native preset library" end
    return result
end

function P.share(name, ids)
    return name..":"..table.concat(ids,";")..(#ids>0 and ";" or "").."\n"
end

function P.import(text)
    if type(text)~="string" or #text>262144 then return nil, "Preset text is too large" end
    -- Native clipboard exports end in a newline; accept exactly one record.
    local line=text:gsub("[\r\n]+$", "")
    if line:find("[%c]") then return nil, "Paste one native preset record" end
    local name, ids = parse(line)
    if not P.validName(name) then return nil, "Use a valid preset name followed by a colon and mod IDs" end
    return {name=name, ids=ids}
end

function P.write(name, ids, overwrite)
    if not P.validName(name) then return false, "Invalid preset name" end
    if ids then
        for _,id in ipairs(ids) do
            if type(id)~="string" or id=="" or id:find("[%c;]") then return false, "Invalid mod ID" end
        end
    end
    -- Read again immediately before writing so another screen's changes survive.
    local library, err = P.read()
    if not library then return false, err end
    if ids and library.presets[name] and not overwrite then return false, "exists" end
    if not ids and not library.presets[name] then return false, "Preset no longer exists" end
    local lines = {}
    -- Vanilla only recognises favourites on the first line.
    if not (library.lines[1] or ""):match("^!fav!:") then lines[1]="!fav!:" end
    for _,line in ipairs(library.lines) do
        local record = parse(line)
        if record~=name then lines[#lines+1]=line end
    end
    if ids then lines[#lines+1]=P.share(name,ids):gsub("\n$", "") end
    local file
    local ok, written = pcall(function()
        if GameFile and GameFile.MOD_LIST_SETTINGS then
            file=GameFile.MOD_LIST_SETTINGS:writer()
        else
            file=getFileWriter(filename,true,false)
        end
        return file and file:write(table.concat(lines,"\n").."\n")~=false
    end)
    local closed = true
    if file then
        local closeOK,result=pcall(function() return file:close() end)
        closed=closeOK and result~=false
    end
    if not ok or not written or not closed then return false, "Could not write the native preset library" end
    return true
end

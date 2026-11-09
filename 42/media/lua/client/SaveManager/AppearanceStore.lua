require "SaveManager/Appearance"
require "SaveManager/Summary"
SaveManagerAppearanceStore = {}
local S,P = SaveManagerAppearanceStore,SaveManagerAppearance
local HEADER = "SMAPPEARANCE1"
local SUMMARY_HEADER = "SMAPPEARANCE2"
local ICON_HEADER = "SMAPPEARANCE3"

-- Only a generated filename reaches the native Lua-cache writer. The complete
-- folder is also checked inside the file, so a hash collision cannot cross saves.
function S.path(folder)
    if type(folder)~="string" or #folder==0 or #folder>1024 then return nil end
    local a,b=5381,52711
    for i=1,#folder do
        local byte=folder:byte(i)
        a=(a*33+byte)%4294967296
        b=(b*65599+byte)%4294967296
    end
    return "SaveManager/Appearance/"..string.format("%08x%08x",a,b)..".txt"
end

local function line(value)
    return type(value)=="string" and #value<=4096 and not value:find("[%z\r\n]")
end
local function count(value,max)
    local n=tonumber(value)
    return n and n>=0 and n<=max and n==math.floor(n) and n or nil
end

function S.encode(snapshot)
    if type(snapshot)~="table" or snapshot.version~=1 or type(snapshot.female)~="boolean" or
        type(snapshot.clothing)~="table" or type(snapshot.mods)~="table" or
        #snapshot.clothing>64 or #snapshot.mods>256 then return nil end
    for _,key in ipairs({"folder","forename","surname","human","build","capturedAt","saveDate"}) do
        if not line(snapshot[key]) then return nil end
    end
    for _,values in ipairs({snapshot.clothing,snapshot.mods}) do
        local entries=0
        for index,value in pairs(values) do
            if type(index)~="number" or index<1 or index>#values or index~=math.floor(index) or not line(value) then return nil end
            entries=entries+1
        end
        if entries~=#values then return nil end
    end
    local summary=snapshot.summary
    if summary and (type(summary)~="table" or not line(summary.location) or #summary.location>512 or
        (summary.hours~=nil and (type(summary.hours)~="number" or summary.hours~=summary.hours or summary.hours<0 or summary.hours>1000000000)) or
        (summary.kills~=nil and (type(summary.kills)~="number" or not count(summary.kills,2147483647)))) then return nil end
    if summary and summary.weapons then
        if type(summary.weapons)~="table" or #summary.weapons>3 then return nil end
        local entries=0
        for index,name in pairs(summary.weapons) do
            if type(index)~="number" or not count(index,3) or index<1 or index>#summary.weapons or
                not line(name) or #name==0 or #name>128 then return nil end
            entries=entries+1
        end
        if entries~=#summary.weapons then return nil end
    end
    local hasIcon=summary and summary.weaponIcon~=nil
    if hasIcon and (not line(summary.weaponIcon) or #summary.weaponIcon>512) then return nil end
    local lines={hasIcon and ICON_HEADER or summary and SUMMARY_HEADER or HEADER,snapshot.folder,snapshot.forename,snapshot.surname,
        tostring(snapshot.female),snapshot.human,tostring(#snapshot.clothing),
        tostring(#snapshot.mods),snapshot.build,snapshot.capturedAt,snapshot.saveDate}
    if #lines~=11 then return nil end
    for _,value in ipairs(snapshot.clothing) do lines[#lines+1]=value end
    for _,value in ipairs(snapshot.mods) do lines[#lines+1]=value end
    if summary then
        lines[#lines+1]=summary.location
        lines[#lines+1]=summary.hours~=nil and tostring(summary.hours) or ""
        lines[#lines+1]=summary.kills~=nil and tostring(summary.kills) or ""
        for i=1,3 do lines[#lines+1]=summary.weapons and summary.weapons[i] or "" end
        if hasIcon then lines[#lines+1]=summary.weaponIcon end
    end
    local total=0
    for _,value in ipairs(lines) do
        if not line(value) then return nil end
        total=total+#value
    end
    if total>65536 then return nil end
    return lines
end

function S.decode(lines,folder,build)
    if type(lines)~="table" or #lines<11 or #lines>338 then return nil end
    local total=0
    for _,value in ipairs(lines) do
        if not line(value) then return nil end
        total=total+#value
    end
    if total>65536 or (lines[1]~=HEADER and lines[1]~=SUMMARY_HEADER and lines[1]~=ICON_HEADER) or lines[2]~=folder or lines[9]~=build or
        (lines[5]~="true" and lines[5]~="false") then return nil end
    local clothes,mods=count(lines[7],64),count(lines[8],256)
    local hasIcon=lines[1]==ICON_HEADER
    local hasSummary=lines[1]==SUMMARY_HEADER or hasIcon
    if not clothes or not mods or #lines~=11+clothes+mods+(hasSummary and 6 or 0)+(hasIcon and 1 or 0) then return nil end
    local snapshot={version=1,folder=folder,forename=lines[3],surname=lines[4],
        female=lines[5]=="true",human=lines[6],clothing={},mods={},build=lines[9],
        capturedAt=lines[10],saveDate=lines[11]}
    for i=1,clothes do snapshot.clothing[i]=lines[11+i] end
    for i=1,mods do snapshot.mods[i]=lines[11+clothes+i] end
    if hasSummary then
        local at=11+clothes+mods
        local hours,kills=lines[at+2],lines[at+3]
        if (hours~="" and not tonumber(hours)) or (kills~="" and not tonumber(kills)) then return nil end
        snapshot.summary={location=lines[at+1],hours=tonumber(hours),kills=tonumber(kills),weapons={}}
        for i=1,3 do
            local name=lines[at+3+i]
            if name~="" then
                if #snapshot.summary.weapons~=i-1 then return nil end
                snapshot.summary.weapons[i]=name
            end
        end
        if hasIcon then snapshot.summary.weaponIcon=lines[at+7] end
        if not S.encode(snapshot) then return nil end
    end
    return snapshot
end

function S.loadedIDs()
    local ok,ids=pcall(function()
        local result,active={},getActivatedMods()
        for i=0,active:size()-1 do result[#result+1]=active:get(i) end
        return result
    end)
    return ok and ids or nil
end

-- A small LRU of decoded captures, never native models or live players.
local cache,clock={},0
function S.clearCache(folder)
    if folder then cache[folder]=nil else cache={} end
end
local function remember(folder,snapshot)
    clock=clock+1
    cache[folder]={snapshot=snapshot,used=clock}
    local count,oldest,age=0,nil,math.huge
    for key,entry in pairs(cache) do
        count=count+1
        if entry.used<age then oldest,age=key,entry.used end
    end
    if count>4 then cache[oldest]=nil end
end

function S.write(folder,snapshot)
    S.clearCache(folder)
    local path=S.path(folder)
    if not path then return false end
    local lines=snapshot and S.encode(snapshot) or {"UNAVAILABLE"}
    if not lines then return false end
    local writer
    local ok=pcall(function()
        writer=getFileWriter(path,true,false)
        if not writer then error("No cache writer") end
        for _,value in ipairs(lines) do writer:writeln(value) end
    end)
    local closed=writer and pcall(function() writer:close() end)
    return ok and closed or false
end

-- Menu availability is independent from the selected world's saved mod set.
function S.enabledForSave(save)
    local ok,enabled=pcall(function()
        return save and save.activeMods and save.activeMods:getMods():contains("PZSaveManager")
    end)
    return ok and enabled==true
end

function S.read(save)
    if not S.enabledForSave(save) then S.clearCache(save and save.folder);return nil end
    local path=save and S.path(save.folder)
    if not path then return nil end
    local entry=cache[save.folder]
    if entry and entry.snapshot.build==getCore():getVersion() and entry.snapshot.saveDate==save.metadataDate then
        clock=clock+1;entry.used=clock
        return entry.snapshot
    end
    cache[save.folder]=nil
    local reader
    local ok,result=pcall(function()
        reader=getFileReader(path,false)
        if not reader then return nil end
        local lines,total={},0
        for i=1,339 do
            local value=reader:readLine()
            if not value then break end
            if not line(value) then return nil end
            total=total+#value
            if total>65536 then return nil end
            lines[#lines+1]=value
        end
        local snapshot=S.decode(lines,save.folder,getCore():getVersion())
        -- This date is an additional rejection check, not proof of freshness.
        -- Native directory dates have minute precision. The UI explicitly calls
        -- this a last-captured outfit, never a live view of the save database.
        if not snapshot or snapshot.saveDate~=save.metadataDate then return nil end
        return snapshot
    end)
    local closed=not reader or pcall(function() reader:close() end)
    if ok and closed and result then remember(save.folder,result);return result end
    return nil
end

local function currentFolder()
    if isClient() or isServer() then return nil end
    local world=getWorld()
    -- getSaveInfo and browser discovery use the engine's native separator.
    -- Proton runs the Windows build, where a slash is not recognized here.
    local mode=world:getGameMode()
    if type(mode)~="string" then mode=mode:toString() end
    return mode..getFileSeparator()..world:getWorld()
end

function S.onGameStart()
    -- Remove an older snapshot before playing. A failed or interrupted
    -- capture stays a thumbnail.
    pcall(function()
        local folder=currentFolder()
        if folder then S.write(folder,nil) end
    end)
end

function S.onPostSave()
    local folder
    local ok,err=pcall(function()
        folder=currentFolder()
        if not folder then return end
        local ids=S.loadedIDs()
        local snapshot=P.capture(getSpecificPlayer(0),folder,ids)
        if snapshot then
            local save=getSaveInfo(folder)
            save.folder=folder
            if not P.validate(save,snapshot,ids) then snapshot=nil
            else
                if SaveManagerSummary then snapshot.summary=SaveManagerSummary.capture(getSpecificPlayer(0)) end
                snapshot.build=getCore():getVersion()
                snapshot.capturedAt=tostring(getTimestamp())
                snapshot.saveDate=save.lastPlayed
            end
        end
        if not S.write(folder,snapshot) then print("[SaveManager] Could not cache appearance") end
    end)
    if not ok then
        if folder then S.write(folder,nil) end
        print("[SaveManager] Appearance cache unavailable: "..tostring(err))
    end
end

Events.OnGameStart.Add(S.onGameStart)
Events.OnPostSave.Add(S.onPostSave)
return S

require "SaveManager/AppearanceStore"
require "SaveManager/Inventory"
SaveManagerInventoryStore={}
local S,I=SaveManagerInventoryStore,SaveManagerInventory
local function line(value)
    return type(value)=="string" and #value<=512 and not value:find("[%z\r\n]")
end
local function number(value,max)
    local n=tonumber(value)
    return n and n>=0 and n<=max and n==math.floor(n) and n or nil
end
function S.path(folder)
    local path=SaveManagerAppearanceStore.path(folder)
    return path and path:gsub("%.txt$",".inventory.txt")
end
function S.encode(s)
    if type(s)~="table" or type(s.entries)~="table" or #s.entries>I.maxEntries or type(s.truncated)~="boolean" then return nil end
    local lines={"SMINVENTORY2",s.folder,s.build,s.saveDate,s.capturedAt,s.forename,s.surname,tostring(s.truncated),tostring(#s.entries)}
    for n=1,9 do if not line(lines[n]) then return nil end end
    local entries=0
    for index in pairs(s.entries) do
        if type(index)~="number" or index<1 or index>#s.entries or index~=math.floor(index) then return nil end
        entries=entries+1
    end
    if entries~=#s.entries then return nil end
    for _,e in ipairs(s.entries) do
        if type(e)~="table" or type(e.group)~="number" or type(e.count)~="number" or type(e.w)~="number" or type(e.h)~="number" or
            not I.validFullType(e.fullType) or not line(e.name) or not line(e.icon) or
            not number(e.group,3) or not number(e.count,8192) or e.count<1 or
            not number(e.w,4) or e.w<1 or not number(e.h,3) or e.h<1 or type(e.equipped)~="boolean" then return nil end
        for _,value in ipairs({e.fullType,e.name,e.icon,tostring(e.group),tostring(e.count),tostring(e.w),tostring(e.h),tostring(e.equipped)}) do
            lines[#lines+1]=value
        end
    end
    local total=0
    for _,value in ipairs(lines) do total=total+#value end
    if total>131072 then return nil end
    return lines
end
function S.decode(lines,folder,build)
    if type(lines)~="table" or #lines<9 or #lines>9+I.maxEntries*8 then return nil end
    local total=0
    for _,value in ipairs(lines) do if not line(value) then return nil end;total=total+#value end
    local legacy=lines[1]=="SMINVENTORY1"
    if total>131072 or (not legacy and lines[1]~="SMINVENTORY2") or lines[2]~=folder or lines[3]~=build or
        (lines[8]~="true" and lines[8]~="false") then return nil end
    local n=number(lines[9],I.maxEntries)
    if not n or #lines~=9+n*8 then return nil end
    local s={folder=folder,build=build,saveDate=lines[4],capturedAt=lines[5],forename=lines[6],surname=lines[7],truncated=lines[8]=="true",entries={}}
    for index=1,n do
        local k=9+(index-1)*8
        if lines[k+8]~="true" and lines[k+8]~="false" then return nil end
        s.entries[index]={fullType=lines[k+1],name=lines[k+2],icon=lines[k+3],group=tonumber(lines[k+4]),count=tonumber(lines[k+5]),w=tonumber(lines[k+6]),h=tonumber(lines[k+7]),equipped=lines[k+8]=="true"}
    end
    if not S.encode(s) then return nil end
    if legacy then
        -- V1 has no food-readiness evidence. Keep hands/weapons/armor and
        -- resolved non-food (water) entries; food needs a fresh successful save.
        -- Script lookups happen once at decode, never during drawing.
        local entries={}
        for _,entry in ipairs(s.entries) do
            local keep=entry.group~=3
            if not keep then
                local ok,nonFood=pcall(function()
                    local script=getScriptManager():FindItem(entry.fullType)
                    return script and not script:isItemType(ItemType.FOOD)
                end)
                keep=ok and nonFood
            end
            if keep then entries[#entries+1]=entry end
        end
        s.entries=entries
    end
    return s
end
-- Decoded summaries only; recheck identity and save policy on every hit.
local cache,clock={},0
function S.clearCache(folder)
    if folder then cache[folder]=nil else cache={} end
end
local function remember(folder,snapshot)
    clock=clock+1;cache[folder]={snapshot=snapshot,used=clock}
    local total,oldest,age=0,nil,math.huge
    for key,entry in pairs(cache) do
        total=total+1
        if entry.used<age then oldest,age=key,entry.used end
    end
    if total>4 then cache[oldest]=nil end
end
function S.write(folder,snapshot)
    S.clearCache(folder)
    local path=S.path(folder)
    local lines=snapshot and S.encode(snapshot) or {"UNAVAILABLE"}
    if not path or not lines then return false end
    local writer
    local ok=pcall(function()
        writer=getFileWriter(path,true,false)
        if not writer then return end
        for _,value in ipairs(lines) do writer:writeln(value) end
    end)
    local closed=writer and pcall(function() writer:close() end)
    return ok and closed or false
end
function S.read(save)
    if not SaveManagerAppearanceStore.enabledForSave(save) then S.clearCache(save and save.folder);return nil end
    local path=save and S.path(save.folder)
    if not path then return nil end
    local entry=cache[save.folder]
    if entry and entry.snapshot.build==getCore():getVersion() and entry.snapshot.saveDate==save.metadataDate and
        I.validIdentity(save,entry.snapshot) then
        clock=clock+1;entry.used=clock
        return entry.snapshot
    end
    cache[save.folder]=nil
    local reader
    local ok,result=pcall(function()
        reader=getFileReader(path,false)
        if not reader then return nil end
        local lines,total={},0
        for index=1,10+I.maxEntries*8 do
            local value=reader:readLine()
            if not value then break end
            if not line(value) then return nil end
            total=total+#value;if total>131072 then return nil end
            lines[#lines+1]=value
        end
        local s=S.decode(lines,save.folder,getCore():getVersion())
        if not s or s.saveDate~=save.metadataDate or not I.validIdentity(save,s) then return nil end
        return s
    end)
    local closed=not reader or pcall(function() reader:close() end)
    if ok and closed and result then remember(save.folder,result);return result end
    return nil
end
local function currentFolder()
    if isClient() or isServer() then return nil end
    local world=getWorld()
    local mode=world:getGameMode()
    if type(mode)~="string" then mode=mode:toString() end
    return mode..getFileSeparator()..world:getWorld()
end
function S.onGameStart()
    pcall(function() local folder=currentFolder();if folder then S.write(folder,nil) end end)
end
function S.onPostSave()
    local folder
    local ok=pcall(function()
        folder=currentFolder();if not folder then return end
        local s=I.capture(getSpecificPlayer(0),folder)
        if s then
            local save=getSaveInfo(folder);save.folder=folder
            if not I.validIdentity(save,s) then s=nil
            else s.build=getCore():getVersion();s.saveDate=save.lastPlayed;s.capturedAt=tostring(getTimestamp()) end
        end
        if not S.write(folder,s) then S.write(folder,nil);print("[SaveManager] Could not cache inventory") end
    end)
    if not ok and folder then S.write(folder,nil);print("[SaveManager] Inventory capture unavailable") end
end
Events.OnGameStart.Add(S.onGameStart)
Events.OnPostSave.Add(S.onPostSave)
return S

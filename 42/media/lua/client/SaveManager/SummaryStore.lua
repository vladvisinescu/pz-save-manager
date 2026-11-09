require "SaveManager/AppearanceStore"
local API=require "SaveManager_API"
SaveManagerSummaryStore={}
local S=SaveManagerSummaryStore
local MAX_LINES,MAX_BYTES=49,8192
local function line(value,max)
    return type(value)=="string" and #value<=max and not value:find("[%z\r\n%c]")
end
local function integer(value,max)
    local n=tonumber(value)
    return n and n>=0 and n<=max and n==math.floor(n) and n
end
function S.path(folder)
    local path=SaveManagerAppearanceStore.path(folder)
    return path and path:gsub("%.txt$",".summaries.txt")
end
function S.validIdentity(save,snapshot)
    if not save or not snapshot or snapshot.folder~=save.folder then return false end
    local name=snapshot.forename.." "..snapshot.surname
    local matches,primary=0,false
    for _,player in ipairs(save.players or {}) do
        if player.name==name then matches=matches+1;primary=player.sqlID==1 and player.isDead==false end
    end
    return matches==1 and primary
end
function S.encode(s)
    if type(s)~="table" or type(s.entries)~="table" or #s.entries>8
        or not integer(s.omitted,8) then return nil end
    local lines={"SMSUMMARIES1",s.folder,s.build,s.saveDate,s.capturedAt,s.forename,s.surname,
        tostring(s.omitted),tostring(#s.entries)}
    for i=1,9 do if not line(lines[i],1024) then return nil end end
    local size=0
    for key in pairs(s.entries) do
        if type(key)~="number" or key<1 or key>#s.entries or key~=math.floor(key) then return nil end
        size=size+1
    end
    if size~=#s.entries then return nil end
    local seen={}
    for _,entry in ipairs(s.entries) do
        if type(entry)~="table" or not line(entry.id,80) or not entry.id:match("^[%w][%w_.%-]+%.[%w_.%-]+$")
            or seen[entry.id] or not line(entry.label,24) or #entry.label==0 or not line(entry.text,64) or #entry.text==0
            or not integer(entry.schemaVersion,65535) or entry.schemaVersion<1 or type(entry.order)~="number"
            or entry.order~=entry.order or math.abs(entry.order)>1000000 then return nil end
        seen[entry.id]=true
        for _,value in ipairs({entry.id,entry.label,tostring(entry.schemaVersion),tostring(entry.order),entry.text}) do
            lines[#lines+1]=value
        end
    end
    local bytes=0
    for _,value in ipairs(lines) do bytes=bytes+#value+1 end
    return bytes<=MAX_BYTES and lines or nil
end
function S.decode(lines,folder,build)
    if type(lines)~="table" or #lines<9 or #lines>MAX_LINES or lines[1]~="SMSUMMARIES1"
        or lines[2]~=folder or lines[3]~=build then return nil end
    local bytes=0
    for _,value in ipairs(lines) do
        if not line(value,1024) then return nil end
        bytes=bytes+#value+1
    end
    if bytes>MAX_BYTES then return nil end
    local count,omitted=integer(lines[9],8),integer(lines[8],8)
    if not count or not omitted or #lines~=9+count*5 then return nil end
    local snapshot={folder=folder,build=build,saveDate=lines[4],capturedAt=lines[5],
        forename=lines[6],surname=lines[7],omitted=omitted,entries={}}
    for i=1,count do
        local offset=9+(i-1)*5
        snapshot.entries[i]={id=lines[offset+1],label=lines[offset+2],schemaVersion=tonumber(lines[offset+3]),
            order=tonumber(lines[offset+4]),text=lines[offset+5]}
    end
    if not S.encode(snapshot) then return nil end
    table.sort(snapshot.entries,function(a,b) return a.order==b.order and a.id<b.id or a.order<b.order end)
    return snapshot
end
local cache,clock={},0
function S.clearCache(folder) if folder then cache[folder]=nil else cache={} end end
local function remember(folder,snapshot)
    clock=clock+1;cache[folder]={snapshot=snapshot,used=clock}
    local count,oldest,age=0,nil,math.huge
    for key,entry in pairs(cache) do count=count+1;if entry.used<age then oldest,age=key,entry.used end end
    if count>4 then cache[oldest]=nil end
end
function S.write(folder,snapshot)
    S.clearCache(folder)
    local path=S.path(folder)
    local lines=snapshot and snapshot.folder==folder and S.encode(snapshot) or not snapshot and {"UNAVAILABLE"}
    if not path or not lines then return false end
    local writer
    local ok=pcall(function()
        writer=getFileWriter(path,true,false)
        if not writer then error("No summary writer") end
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
    if entry and entry.snapshot.build==getCore():getVersion() and entry.snapshot.saveDate==save.metadataDate
        and S.validIdentity(save,entry.snapshot) then
        clock=clock+1;entry.used=clock;return entry.snapshot
    end
    cache[save.folder]=nil
    local reader
    local ok,result=pcall(function()
        reader=getFileReader(path,false);if not reader then return nil end
        local lines,bytes={},0
        for i=1,MAX_LINES+1 do
            local value=reader:readLine();if not value then break end
            if not line(value,1024) then return nil end
            bytes=bytes+#value+1;if bytes>MAX_BYTES then return nil end
            lines[#lines+1]=value
        end
        local snapshot=S.decode(lines,save.folder,getCore():getVersion())
        if not snapshot or snapshot.saveDate~=save.metadataDate or not S.validIdentity(save,snapshot) then return nil end
        return snapshot
    end)
    local closed=not reader or pcall(function() reader:close() end)
    if ok and closed and result then remember(save.folder,result);return result end
end
function S.rows(snapshot)
    local rows={}
    if not snapshot then return rows end
    local entries=snapshot.entries
    local more=#entries>3 or snapshot.omitted>0
    local shown=math.min(#entries,more and 2 or 3)
    for i=1,shown do rows[#rows+1]="Last save / "..entries[i].label..": "..entries[i].text end
    if more then
        rows[#rows+1]="Last save / "..tostring(#entries-shown).." more summaries"
            ..(snapshot.omitted>0 and " / partial capture" or "")
    end
    return rows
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
        local player=getSpecificPlayer(0)
        if not player or player:isDead() then S.write(folder,nil);return end
        local desc=player:getDescriptor()
        local snapshot={folder=folder,forename=desc:getForename(),surname=desc:getSurname()}
        local save=getSaveInfo(folder);save.folder=folder
        if not S.validIdentity(save,snapshot) then S.write(folder,nil);return end
        snapshot.entries,snapshot.omitted=API._capture(player)
        snapshot.build=getCore():getVersion();snapshot.saveDate=save.lastPlayed;snapshot.capturedAt=tostring(getTimestamp())
        if not S.write(folder,snapshot) then S.write(folder,nil) end
    end)
    if not ok and folder then S.write(folder,nil);print("[SaveManager] Extension summary capture unavailable") end
end
Events.OnGameStart.Add(S.onGameStart)
Events.OnPostSave.Add(S.onPostSave)
return S

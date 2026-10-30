-- Installation-wide discovery history. Never touches ActiveMods or save files.
SaveManagerNewMods = {}
local N = SaveManagerNewMods
local cached
local paths = {"pz_savemanager_new_mods_a.cfg", "pz_savemanager_new_mods_b.cfg"}
local function validID(id)
    return type(id)=="string" and #id>0 and #id<=1024 and not id:find("[%c]")
end
-- PZ Kahlua does not expose Lua's next() global.
local function hasEntries(set)
    for _ in pairs(set) do return true end
    return false
end
local function sorted(set)
    local ids={}
    for id in pairs(set) do ids[#ids+1]=id end
    table.sort(ids)
    return ids
end
local function readSlot(path)
    local reader
    local ok,lines=pcall(function()
        -- create=true distinguishes a fresh empty file from a failed open.
        reader=getFileReader(path,true)
        if not reader then return nil end
        local result,bytes={},0
        local line=reader:readLine()
        while line~=nil do
            bytes=bytes+#line
            if bytes>4194304 or #result>=100000 then return nil end
            result[#result+1]=line
            line=reader:readLine()
        end
        return result
    end)
    local closed=true
    if reader then
        local success,result=pcall(reader.close,reader)
        closed=success and result~=false
    end
    if not ok or not lines or not closed then return nil,"Could not read new-mod history" end
    if #lines==0 then return false end
    if lines[1]~="SMNEWMODS1" or lines[#lines]~="END" then return nil,"Invalid new-mod history" end
    local seq=tonumber((lines[2] or ""):match("^sequence\t(%d+)$"))
    local popup=(lines[3] or ""):match("^popup\t([01])$")
    if not seq or seq<1 or seq>2147483646 or not popup then return nil,"Invalid new-mod history" end
    local state={sequence=seq,popup=popup=="1",known={},recent={}}
    for i=4,#lines-1 do
        local kind,id=lines[i]:match("^([KR])\t(.+)$")
        if not kind or not validID(id) then return nil,"Invalid new-mod history" end
        local set=kind=="K" and state.known or state.recent
        if set[id] then return nil,"Invalid new-mod history" end
        set[id]=true
    end
    for id in pairs(state.recent) do
        if not state.known[id] then return nil,"Invalid new-mod history" end
    end
    return state
end
local function load()
    if cached then return cached end
    local a,errA=readSlot(paths[1])
    local b,errB=readSlot(paths[2])
    if a or b then
        cached=(a and (not b or a.sequence>b.sequence)) and a or b
        return cached
    end
    -- Neither failed nor malformed history is mistaken for a first install.
    if errA or errB then return nil,errA or errB end
    return {sequence=0,popup=false,known={},recent={}}
end
local function persist(state)
    local previous,err=load()
    if not previous then return nil,err end
    state.sequence=previous.sequence+1
    if state.sequence>2147483646 then return nil,"New-mod history is full" end
    local lines={"SMNEWMODS1","sequence\t"..state.sequence,"popup\t"..(state.popup and "1" or "0")}
    for _,id in ipairs(sorted(state.known)) do lines[#lines+1]="K\t"..id end
    for _,id in ipairs(sorted(state.recent)) do lines[#lines+1]="R\t"..id end
    lines[#lines+1]="END"
    local body=table.concat(lines,"\n").."\n"
    if #body>4194304 or #lines>100000 then return nil,"New-mod history is full" end
    local writer
    -- Alternate complete snapshots. A failed/truncated write leaves the last
    -- valid slot available, without needing a Java rename/atomic-file API.
    local ok,written=pcall(function()
        writer=getFileWriter(paths[state.sequence%2+1],true,false)
        return writer and writer:write(body)~=false
    end)
    local closed=true
    if writer then
        local success,result=pcall(writer.close,writer)
        closed=success and result~=false
    end
    if not ok or not written or not closed then return nil,"Could not save new-mod history" end
    cached=state
    return state
end
function N.observe(mods)
    if type(mods)~="table" then return nil,"Could not scan installed mods" end
    local state,err=load()
    if not state then return nil,err end
    local known,added={},{}
    for id in pairs(state.known) do known[id]=true end
    for id in pairs(mods) do
        if not validID(id) then return nil,"Invalid installed mod ID" end
        if not known[id] then added[id]=true;known[id]=true end
    end
    if state.sequence==0 then
        -- Delay the baseline if discovery has not produced any mod metadata.
        if not hasEntries(known) then return state end
        return persist({known=known,recent={},popup=false})
    end
    if not hasEntries(added) then return state end
    local recent={}
    -- Downloads arriving before the summary is closed share a single batch.
    if state.popup then for id in pairs(state.recent) do recent[id]=true end end
    for id in pairs(added) do recent[id]=true end
    return persist({known=known,recent=recent,popup=true})
end
function N.scan()
    local ok,mods=pcall(function()
        local result={}
        local directories=getModDirectoryTable()
        if type(directories)~="table" then return nil end
        for _,directory in ipairs(directories) do
            local info=getModInfo(directory)
            if info then result[info:getId()]=true end
        end
        return result
    end)
    if not ok or not mods then return nil,"Could not scan installed mods" end
    return N.observe(mods)
end
function N.acknowledge(ids)
    local state,err=load()
    if not state then return nil,err end
    -- Bind acknowledgment to the batch offered, including when another
    -- discovery found a later arrival while the panel was open.
    for id in pairs(state.recent) do
        if not ids[id] then return state end
    end
    if not state.popup then return state end
    return persist({known=state.known,recent=state.recent,popup=false})
end

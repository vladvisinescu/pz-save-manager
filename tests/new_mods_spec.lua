-- Exercise discovery without the next() global missing in native Kahlua.
local hostNext=next
next=nil
local files,failRead,failWrite,failClose={}
local reads,writes=0,0
getFileReader=function(path,create)
    reads=reads+1
    if failRead then return nil end
    if not files[path] and create then files[path]="" end
    if files[path]==nil then return nil end
    local lines={}
    for line in files[path]:gmatch("([^\n]*)\n") do lines[#lines+1]=line end
    local index=0
    return {readLine=function() index=index+1;return lines[index] end,
        close=function() if failClose then return false end end}
end
getFileWriter=function(path,create,append)
    writes=writes+1
    assert(create and not append)
    files[path]="" -- Native writer truncates on open.
    return {write=function(_,value)
        if failWrite then files[path]=value:sub(1,30);return false end
        files[path]=value
    end,close=function() if failClose then return false end end}
end
local function reload()
    dofile('42/media/lua/client/SaveManager/NewMods.lua')
    return SaveManagerNewMods
end
local N=reload()
local state=assert(N.observe({}))
assert(state.sequence==0 and writes==0, 'Empty scan must not seed the baseline')
state=assert(N.observe({existing={},localmod={}}))
assert(not state.popup and not hostNext(state.recent) and state.known.existing)
local baselineWrites=writes
assert(N.observe({existing={},localmod={}})==state and writes==baselineWrites)
N=reload()
state=assert(N.observe({existing={},localmod={},newA={}}))
assert(state.popup and state.recent.newA and not state.recent.existing)
state=assert(N.observe({existing={},newA={},newB={}}))
assert(state.recent.newA and state.recent.newB, 'Downloads before closing merge')
assert(not state.recent.localmod and state.known.localmod, 'Absent mods remain known')
N=reload();state=assert(N.observe({newA={},newB={}}))
assert(state.popup and state.recent.newA, 'Unseen arrivals survive restart')
assert(N.acknowledge({newA=true}).popup, 'Stale summary cannot acknowledge a later arrival')
state=assert(N.acknowledge({newA=true,newB=true}))
assert(not state.popup and state.recent.newA, 'Closing preserves highlights')
N=reload();state=assert(N.observe({existing={},localmod={},newA={},newB={}}))
assert(not state.popup and state.recent.newB, 'Closing persists across saves/restarts')
state=assert(N.observe({existing={},localmod={},newA={},newB={},newC={}}))
assert(state.recent.newC and not state.recent.newA, 'Next batch replaces old highlights')
assert(N.observe({['invalid\tid']={}})==nil)

-- Recovery after a writer truncates its destination: the alternate slot still
-- holds the baseline, so existing mods cannot be announced as fresh installs.
assert(N.acknowledge({newC=true}))
failWrite=true
local failed,err=N.observe({existing={},newD={}})
assert(not failed and err:find('save'))
failWrite=nil;N=reload()
state=assert(N.observe({existing={},newD={}}))
assert(state.recent.newD and not state.recent.existing and state.known.localmod)
local successful=files
files={};N=reload();failRead=true
local before=writes
assert(N.observe({existing={}})==nil and writes==before, 'Failed read must not overwrite history')
failRead=nil;failClose=true
assert(N.observe({existing={}})==nil and writes==before, 'Failed read close must stop writes')
failClose=nil
files={['pz_savemanager_new_mods_a.cfg']='SMNEWMODS1\nsequence\t1\npopup\t0\n'}
N=reload();assert(N.observe({existing={}})==nil and writes==before, 'Corrupt history must not reset silently')
files=successful;N=reload()
local scanCount=0
getModDirectoryTable=function() scanCount=scanCount+1;return {'one','duplicate','bad'} end
getModInfo=function(path)
    if path=='bad' then return nil end
    return {getId=function() return 'newD' end}
end
state=assert(N.scan());assert(scanCount==1 and state.known.newD and not state.recent.existing)
getModDirectoryTable=function() error('scan unavailable') end
assert(N.scan()==nil, 'A failed discovery is not an empty install list')

-- Row identity is independent of per-save activation and availability; missing
-- saved IDs do not appear in New mods and search remains a literal filter.
require=function() end
ModSelector={Model={}}
dofile('42/media/lua/client/SaveManager/ModSession.lua')
local function active(ids)
    return {getMods=function() return {size=function() return #ids end,get=function(_,i) return ids[i+1] end} end,
        isModActive=function(_,id) for _,v in ipairs(ids) do if v==id then return true end end return false end}
end
local session=setmetatable({working=active({'newD','missing'}),original=active({'newD','missing'}),
    newMods={newD=true,blocked=true,missing=true},model={mods={
        newD={name='Zulu',isAvailable=true},old={name='Alpha',isAvailable=true},
        blocked={name='Blocked',isAvailable=false}}}}, {__index=SaveManagerModSession})
local rows=session:rows('',5)
assert(#rows==2 and rows[1].id=='newD' and rows[1].active and rows[1].isNew)
assert(rows[2].id=='blocked' and rows[2].isNew and not rows[2].available)
assert(#session:rows('zulu',5)==1 and #session:rows('old',5)==0)
print('New-mod baseline, batches, acknowledgment, restart, failed I/O recovery, discovery and row filtering checks passed')

next=hostNext

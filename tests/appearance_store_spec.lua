local realRequire=require
require=function() end
local callbacks={}
Events={OnGameStart={Add=function(fn) callbacks.start=fn end},OnPostSave={Add=function(fn) callbacks.save=fn end}}
local P=dofile('42/media/lua/client/SaveManager/Appearance.lua')
local S=dofile('42/media/lua/client/SaveManager/AppearanceStore.lua')
require=realRequire
local folder='Sandbox/Test'
local date='17/10/2026 21:00'
local build='42.21.0'
local snapshot={version=1,folder=folder,forename='Ada',surname='Lovelace',female=true,
    human='version=1;hairModel=Long;',clothing={'version=1;type=Base.Shirt;'},
    mods={'PZSaveManager'},build=build,capturedAt='1792250000',saveDate=date}
local lines=assert(S.encode(snapshot))
assert(S.decode(lines,folder,build).clothing[1]==snapshot.clothing[1])
assert(not S.decode(lines,'Sandbox/Other',build))
assert(not S.decode(lines,folder,'42.22.0'))
local function copy(t) local o={};for k,v in pairs(t) do o[k]=v end;return o end
for _,bad in ipairs({'-1','0.5','65','nan','math.huge'}) do
    local changed=copy(lines);changed[7]=bad;assert(not S.decode(changed,folder,build))
end
local truncated=copy(lines);table.remove(truncated);assert(not S.decode(truncated,folder,build))
local extra=copy(lines);extra[#extra+1]='extra';assert(not S.decode(extra,folder,build))
local changed=copy(lines);changed[5]='perhaps';assert(not S.decode(changed,folder,build))
changed=copy(lines);changed[6]=string.rep('x',4097);assert(not S.decode(changed,folder,build))
changed=copy(lines);changed[3]='Ada\nOther';assert(not S.decode(changed,folder,build))
local bad=copy(snapshot);bad.build=nil;assert(not S.encode(bad))
bad=copy(snapshot);bad.forename='Ada\rOther';assert(not S.encode(bad))
bad=copy(snapshot);bad.clothing={named='item'};assert(not S.encode(bad))
bad=copy(snapshot);bad.mods={[2]='PZSaveManager'};assert(not S.encode(bad))
bad=copy(snapshot);bad.clothing={};for i=1,64 do bad.clothing[i]=string.rep('x',1100) end;assert(not S.encode(bad))
assert(S.path('../../outside') :match('^SaveManager/Appearance/%x+%.txt$'))
assert(S.path(folder)~=S.path('Sandbox/Other') and not S.path(nil))

local disk,closed={},0
local writeFailure=false
getFileWriter=function(path,create,append)
    assert(create==true and append==false)
    disk[path]={}
    return {writeln=function(_,value)
        if writeFailure then error('disk full') end
        disk[path][#disk[path]+1]=value
    end,close=function() closed=closed+1 end}
end
local readFailure=false
local reads=0
getFileReader=function(path,create)
    reads=reads+1
    assert(create==false)
    local stored=disk[path]
    if not stored then return nil end
    local index=0
    return {readLine=function()
        if readFailure then error('unreadable') end
        index=index+1;return stored[index]
    end,close=function() closed=closed+1 end}
end
getCore=function() return {getVersion=function() return build end} end
local enabled=true
local activeMods={getMods=function() return {contains=function(_,id) assert(id=='PZSaveManager');return enabled end} end}
local save={folder=folder,metadataDate=date,activeMods=activeMods}
assert(S.write(folder,snapshot))
assert(S.read(save).forename=='Ada')
local firstReads=reads
local first=S.read(save)
assert(S.read(save)==first and reads==firstReads, 'Decoded captures should be reused without disk reads')
S.clearCache(folder)
assert(S.read(save) and reads==firstReads+1)

enabled=false
assert(not S.enabledForSave(save) and not S.read(save), 'Global availability must not bypass the save mod list')
enabled=true
assert(S.read(save), 'Valid captures may be used when the save enables Save Manager')
assert(not S.enabledForSave({}) and not S.enabledForSave(nil))
assert(not S.enabledForSave({activeMods={getMods=function() error('unreadable mod list') end}}))
assert(not S.read({folder=folder,metadataDate='changed',activeMods=activeMods}))
local before=closed
S.clearCache()
readFailure=true;assert(not S.read(save) and closed==before+1);readFailure=false
writeFailure=true;assert(not S.write(folder,snapshot) and closed==before+2);writeFailure=false
assert(not S.read(save),'A partial write must never become a preview')
assert(S.write(folder,snapshot))
assert(S.write(folder,nil) and not S.read(save))

local many=copy(snapshot);many.mods={}
for i=1,50 do many.mods[i]="Mod"..i end
local encoded=assert(S.encode(many));assert(#S.decode(encoded,folder,build).mods==50)

-- Each enabled session invalidates the old outfit first. Unsupported sessions
-- must not silently retain a previous vanilla appearance.
local multi=false
local separator='/'
getFileSeparator=function() return separator end
isClient=function() return multi end
isServer=function() return false end
getWorld=function() return {getGameMode=function() return 'Sandbox' end,getWorld=function() return 'Test' end} end
getSpecificPlayer=function() return {} end
getActivatedMods=function() return {size=function() return 1 end,get=function() return 'PZSaveManager' end} end
getTimestamp=function() return 1792250000 end
getSaveInfo=function() return {lastPlayed=date} end
P.capture=function() return copy(snapshot) end
P.validate=function() return true end
callbacks.save();assert(S.read(save))
callbacks.start();assert(not S.read(save))
callbacks.save();assert(S.read(save))
P.capture=function() return nil end
callbacks.save();assert(not S.read(save),'Failed captures must invalidate earlier appearances')
P.capture=function() return copy(snapshot) end
callbacks.save();assert(S.read(save))
P.validate=function() error('unreadable metadata') end
callbacks.save();assert(not S.read(save),'Metadata failure must invalidate earlier captures')
P.validate=function() return true end
callbacks.save();assert(S.read(save))
multi=true;callbacks.start();callbacks.save();assert(S.read(save),'Multiplayer events must not write the single-player cache')

-- Proton uses the Windows separator. Capture and metadata lookup must share
-- the same folder key as native browser discovery, not Sandbox/Sandbox/Test.
getWorld=function() return {getGameMode=function() return {toString=function() return 'Sandbox' end} end,getWorld=function() return 'Test' end} end
multi=false;separator='\\'
local windowsFolder='Sandbox\\Test'
getSaveInfo=function(path)
    assert(path==windowsFolder,'Native Windows metadata needs a backslash-separated folder')
    return {lastPlayed=date,players={{name='Ada Lovelace',sqlID=1,isDead=false}}}
end
P.capture=function(_,path)
    assert(path==windowsFolder)
    local captured=copy(snapshot);captured.folder=path;return captured
end
P.validate=dofile('42/media/lua/client/SaveManager/Appearance.lua').validate
callbacks.start()
assert(disk[S.path(windowsFolder)][1]=='UNAVAILABLE')
callbacks.save()
assert(S.read({folder=windowsFolder,metadataDate=date,activeMods=activeMods}).forename=='Ada')
-- Four decoded captures at most; least-recently-used records are evicted.
S.clearCache()
local windowsSave={folder=windowsFolder,metadataDate=date,activeMods=activeMods}
assert(S.read(windowsSave))
for i=1,4 do
    local f='Sandbox/Cache'..i
    local captured=copy(snapshot);captured.folder=f
    assert(S.write(f,captured))
    assert(S.read({folder=f,metadataDate=date,activeMods=activeMods}))
end
local beforeRead=reads
assert(S.read(windowsSave) and reads==beforeRead+1, 'Oldest decoded capture must be evicted')
print('Appearance persistence, invalidation, bounds, corruption and cross-save isolation checks passed')
-- Optional summaries extend captures without invalidating existing outfits.
local richer=copy(snapshot)
richer.summary={location='Forest · 100, 201',hours=54.75,kills=137,weapons={'GunsOfMarz AK-74','Axe','Hammer'}}
local newer=assert(S.encode(richer))
assert(newer[1]=='SMAPPEARANCE2' and lines[1]=='SMAPPEARANCE1')
local decoded=assert(S.decode(newer,folder,build))
assert(decoded.summary.weapons[3]==richer.summary.weapons[3] and decoded.summary.hours==54.75)
assert(not S.decode(lines,folder,build).summary)
richer.summary.weaponIcon='Item_MarzAK74'
local withIcon=assert(S.encode(richer))
assert(withIcon[1]=='SMAPPEARANCE3' and S.decode(withIcon,folder,build).summary.weaponIcon=='Item_MarzAK74')
richer.summary.weaponIcon=''
assert(S.decode(assert(S.encode(richer)),folder,build).summary.weaponIcon=='')
for _,badIcon in ipairs({'bad\npath',string.rep('x',513),false}) do
    richer.summary.weaponIcon=badIcon;assert(not S.encode(richer))
end
richer.summary.weaponIcon=nil
for _,value in ipairs({-1,1000000000.1,math.huge,0/0}) do
    richer.summary.hours=value;assert(not S.encode(richer))
end
richer.summary.hours=nil
richer.summary.weapons={'Injected\nline'};assert(not S.encode(richer))
richer.summary.weapons={[2]='Axe'};assert(not S.encode(richer))
richer.summary.weapons={'A','B','C','D'};assert(not S.encode(richer))
richer.summary.weapons=nil;richer.summary.kills=0.5;assert(not S.encode(richer))
richer.summary.kills=nil;assert(S.encode(richer))
local broken=copy(newer);broken[#broken-3]='garbage';assert(not S.decode(broken,folder,build))
broken=copy(newer);table.remove(broken);assert(not S.decode(broken,folder,build))
-- The normal save callback captures summary data, never menu selection.
SaveManagerSummary=dofile('42/media/lua/client/SaveManager/Summary.lua')
getSpecificPlayer=function() return {getHoursSurvived=function() return 48 end,getZombieKills=function() return 5 end,
    getModData=function() return {['Fav:Axe']=10} end} end
callbacks.save()
local captured=assert(S.read(windowsSave))
assert(captured.summary.hours==48 and captured.summary.kills==5 and captured.summary.weapons[1]=='Axe')
print('Summary persistence, legacy captures, validation and save lifecycle checks passed')

local gap=copy(newer);gap[#gap-2]='';assert(not S.decode(gap,folder,build), 'Sparse favourite rankings must be rejected')

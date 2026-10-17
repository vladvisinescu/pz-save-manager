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
getFileReader=function(path,create)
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
local save={folder=folder,metadataDate=date}
assert(S.write(folder,snapshot))
assert(S.read(save).forename=='Ada')
assert(not S.read({folder=folder,metadataDate='changed'}))
local before=closed
readFailure=true;assert(not S.read(save) and closed==before+1);readFailure=false
writeFailure=true;assert(not S.write(folder,snapshot) and closed==before+2);writeFailure=false
assert(not S.read(save),'A partial write must never become a preview')
assert(S.write(folder,snapshot))
assert(S.write(folder,nil) and not S.read(save))

-- Per-save presentation choice survives appearance invalidation and reload.
assert(S.readView(folder)=="character")
assert(S.writeView(folder,"thumbnail") and S.readView(folder)=="thumbnail")
assert(S.readView("Sandbox/Other")=="character")
assert(S.write(folder,nil) and S.readView(folder)=="thumbnail")
local viewPath=S.path(folder):gsub("%.txt$",".view.txt")
disk[viewPath][2]="Sandbox/Other";assert(S.readView(folder)=="character")
assert(S.writeView(folder,"thumbnail"))
disk[viewPath][4]="extra";assert(S.readView(folder)=="character")
assert(not S.writeView(folder,"arbitrary") and not S.writeView("bad\nfolder","thumbnail"))
writeFailure=true;assert(not S.writeView(folder,"thumbnail"));writeFailure=false
assert(S.readView(folder)=="character", 'Partial preference writes must use the default')
assert(S.writeView(folder,"thumbnail"))
readFailure=true;assert(S.readView(folder)=="character");readFailure=false
assert(S.writeView(folder,"character") and S.readView(folder)=="character")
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
assert(S.read({folder=windowsFolder,metadataDate=date}).forename=='Ada')
print('Appearance persistence, invalidation, bounds, corruption and cross-save isolation checks passed')

package.path="42/media/lua/client/?.lua;"..package.path
local calls,closed,reads=0,0,0
local API=require "SaveManager_API"
local payload={text="Generator 2.5 L"}
assert(not API.registerSummaryProvider("bad",{}))
assert(API.registerSummaryProvider("Example.camper",{label="Camper",schemaVersion=1,order=1,
    capture=function() calls=calls+1;return payload end}))
assert(not API.registerSummaryProvider("Example.camper",{label="Duplicate",schemaVersion=1,capture=function() end}))
assert(API.registerSummaryProvider("Example.broken",{label="Broken",schemaVersion=1,
    capture=function() error("isolated failure") end}))
assert(API.registerSummaryProvider("Example.oversized",{label="Oversized",schemaVersion=1,
    capture=function() return {text=string.rep("x",65)} end}))
assert(API.registerSummaryProvider("Example.malformed",{label="Malformed",schemaVersion=1,
    capture=function() return {text="valid",object={}} end}))
assert(API.registerSummaryProvider("Example.absent",{label="Absent",schemaVersion=1,capture=function() return nil end}))
local entries,omitted=API._capture({})
assert(calls==1 and #entries==1 and omitted==3)
payload.text="Changed"
assert(entries[1].text=="Generator 2.5 L", "capture must own plain values")
local callbacks={}
Events={OnGameStart={Add=function(fn) callbacks.start=fn end},OnPostSave={Add=function(fn) callbacks.save=fn end}}
local folder,date,build="Sandbox/Test","23/10/2026 02:00","42.21.0"
package.loaded["SaveManager/AppearanceStore"]={path=function(value)
    if not value then return nil end
    return "SaveManager/Appearance/"..tostring(#value)..".txt" end,
    enabledForSave=function(save) return save and save.enabled~=false end}
SaveManagerAppearanceStore=package.loaded["SaveManager/AppearanceStore"]
local S=require "SaveManager/SummaryStore"
local s={folder=folder,build=build,saveDate=date,capturedAt="100",forename="Ada",surname="Lovelace",
    entries=entries,omitted=omitted}
local lines=assert(S.encode(s))
assert(S.decode(lines,folder,build).entries[1].text=="Generator 2.5 L")
assert(not S.decode(lines,"Sandbox/Else",build) and not S.decode(lines,folder,"42.22"))
local function copy(source) local result={};for k,v in pairs(source) do result[k]=v end;return result end
for _,replacement in ipairs({"SMSUMMARIES2","SMSUMMARIES0"}) do
    local bad=copy(lines);bad[1]=replacement;assert(not S.decode(bad,folder,build))
end
local bad=copy(lines);bad[#bad+1]="extra";assert(not S.decode(bad,folder,build))
bad=copy(lines);bad[10]="bad id";assert(not S.decode(bad,folder,build))
bad=copy(lines);bad[12]="unknown";assert(not S.decode(bad,folder,build))
bad=copy(lines);bad[#bad]="bad\nline";assert(not S.decode(bad,folder,build))
bad=copy(lines);bad[#bad]=string.rep("x",65);assert(not S.decode(bad,folder,build))
-- A producer's schema version is recorded, never interpreted as executable payload.
bad=copy(lines);bad[12]="65535";assert(S.decode(bad,folder,build))
local disk={}
local failWrite,failRead=false,false
getFileWriter=function(path)
    disk[path]={}
    return {writeln=function(_,value) if failWrite then error("disk full") end;disk[path][#disk[path]+1]=value end,
        close=function() closed=closed+1 end}
end
getFileReader=function(path)
    reads=reads+1;local values=disk[path];if not values then return nil end
    local index=0
    return {readLine=function() if failRead then error("read failed") end;index=index+1;return values[index] end,
        close=function() closed=closed+1 end}
end
getCore=function() return {getVersion=function() return build end} end
local save={folder=folder,metadataDate=date,players={{name="Ada Lovelace",sqlID=1,isDead=false}}}
assert(S.write(folder,s))
local before=calls
for _,id in ipairs({"Example.camper","Example.broken","Example.oversized","Example.malformed","Example.absent"}) do API.unregisterSummaryProvider(id) end
instanceItem=function() error("menu constructed an inventory item") end
getPlayerDB=function() error("menu opened a player database") end
local snapshot=assert(S.read(save))
assert(snapshot.entries[1].label=="Camper" and calls==before, "missing providers must not prevent historical display")
local readCount=reads
assert(S.read(save)==snapshot and reads==readCount, "menu frames reuse decoded captures")
local rows=S.rows(snapshot)
assert(#rows<=3 and rows[1]:find("Last save / Camper",1,true) and rows[2]:find("partial capture",1,true))
save.players[1].name="Other Survivor";assert(not S.read(save));save.players[1].name="Ada Lovelace"
save.players[2]={name="Ada Lovelace",sqlID=2,isDead=false};assert(not S.read(save));save.players[2]=nil
save.players[1].isDead=true;assert(not S.read(save));save.players[1].isDead=false
save.metadataDate="changed";assert(not S.read(save));save.metadataDate=date
save.enabled=false;assert(not S.read(save));save.enabled=true
S.clearCache();failRead=true;local closes=closed;assert(not S.read(save) and closed==closes+1);failRead=false
failWrite=true;assert(not S.write(folder,s));failWrite=false;assert(not S.read(save))
local separator="/"
isClient=function() return false end;isServer=function() return false end
getWorld=function() return {getGameMode=function() return "Sandbox" end,getWorld=function() return "Test" end} end
getFileSeparator=function() return separator end
getSpecificPlayer=function() return {isDead=function() return false end,
    getDescriptor=function() return {getForename=function() return "Ada" end,getSurname=function() return "Lovelace" end} end} end
getTimestamp=function() return 100 end
getSaveInfo=function(path) assert(path==folder);return {lastPlayed=date,players=save.players} end
assert(API.registerSummaryProvider("Example.new",{label="Status",schemaVersion=2,capture=function() calls=calls+1;return {text="New"} end}))
assert(S.write(folder,s));callbacks.start();assert(not S.read(save))
callbacks.save();assert(S.read(save).entries[1].text=="New")
-- Failed identity must invalidate, without running capture callbacks.
save.players[1].sqlID=2;before=calls;callbacks.save();assert(not S.read(save) and calls==before);save.players[1].sqlID=1
getWorld=function() return {getGameMode=function() return {toString=function() return "Sandbox" end} end,getWorld=function() return "Test" end} end
separator="\\";folder="Sandbox\\Test";save.folder=folder
callbacks.save();assert(S.read(save), "native Windows separator must be preserved")
for i=1,7 do assert(API.registerSummaryProvider("Limit.provider"..i,{label="Limit",schemaVersion=1,capture=function() return {text="ok"} end})) end
assert(not API.registerSummaryProvider("Limit.ninth",{label="Limit",schemaVersion=1,capture=function() end}))
print("extension summaries: missing providers, bounded/partial payloads, old formats, identity, menu isolation, I/O failures and native-separator lifecycle passed")

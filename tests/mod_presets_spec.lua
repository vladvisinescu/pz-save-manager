SandboxOptions={isValidPresetName=function(name) return not name:find("[/\\]") end}
dofile('42/media/lua/client/SaveManager/ModPresets.lua')
local P=SaveManagerModPresets
local contents='!fav!:installed;missing-favourite;\nVanilla:alpha;missing;\nOther:beta;\nunknown setting\n'
local reads,writes,closes=0,0,0
local readFailure,writeFailure,closeFailure
getFileReader=function(path,create)
    assert(path=='pz_modlist_settings.cfg' and create)
    reads=reads+1
    if readFailure=='open' then return nil end
    local lines={}
    for line in contents:gmatch('([^\n]*)\n') do lines[#lines+1]=line end
    local i=0
    return {
        readLine=function()
            if readFailure=='read' then error('read failure') end
            i=i+1;return lines[i]
        end,
        close=function() closes=closes+1;return closeFailure~='reader' end,
    }
end
getFileWriter=function(path,create,append)
    assert(path=='pz_modlist_settings.cfg' and create and not append)
    writes=writes+1
    if writeFailure=='open' then return nil end
    return {
        write=function(_,text)
            if writeFailure=='throw' then error('write failure') end
            if writeFailure=='false' then return false end
            contents=text
        end,
        close=function() closes=closes+1;return closeFailure~='writer' end,
    }
end
local library=assert(P.read())
assert(#library.presets.Vanilla==2 and library.presets.Vanilla[2]=='missing')
assert(not library.presets['!fav!'] and writes==0)
assert(P.write('Draft',{'alpha','local-mod','missing'},false))
assert(contents:find('!fav!:installed;missing-favourite;\n',1,true)==1)
assert(contents:find('Other:beta;\n',1,true) and contents:find('unknown setting\n',1,true))
assert(contents:find('Draft:alpha;local-mod;missing;\n',1,true))
-- A late native-library edit must survive our next mutation.
contents=contents..'Added elsewhere:new;\n'
local before=writes
local ok,err=P.write('Draft',{'replacement'},false)
assert(not ok and err=='exists' and writes==before)
assert(P.write('Draft',{'replacement'},true))
assert(contents:find('Added elsewhere:new;\n',1,true))
assert(not contents:find('Draft:alpha;',1,true))
assert(P.write('Draft',nil,true))
assert(not assert(P.read()).presets.Draft)
assert(not P.write('Draft',nil,true))
local imported=assert(P.import('Shared:alpha;alpha;missing;\r\n'))
assert(imported.name=='Shared' and #imported.ids==2 and imported.ids[2]=='missing')
assert(P.share(imported.name,imported.ids)=='Shared:alpha;missing;\n')
assert(#assert(P.import('Empty:')).ids==0)
assert(P.write('Empty',{},false) and #assert(P.read()).presets.Empty==0)
before=writes
for _,value in ipairs({'','No colon','!fav!:oops;','A:x;\nB:y;','A:x\ty;','Bad/name:x;',string.rep('x',262145)}) do
    assert(not P.import(value),value)
end
assert(not P.write('!fav!',{'x'},true))
assert(not P.write('Bad\nName',{'x'},true))
assert(not P.write('Safe',{'bad;id'},true) and writes==before)
for _,failure in ipairs({'open','read'}) do
    readFailure=failure
    assert(not P.read())
    assert(not P.write('Safe',{},true) and writes==before)
end
readFailure=nil;closeFailure='reader'
assert(not P.read() and not P.write('Safe',{},true) and writes==before)
closeFailure=nil
for _,failure in ipairs({'open','throw','false'}) do
    writeFailure=failure;assert(not P.write('Safe',{},true))
end
writeFailure=nil;closeFailure='writer';assert(not P.write('Safe',{},true))
closeFailure=nil
contents='Without favourites:alpha;\n'
assert(P.write('New',{},false) and contents:find('!fav!:\n',1,true)==1)
assert(contents:find('Without favourites:alpha;\n',1,true))
contents='!fav!:keep;\nDuplicate:a;\nDuplicate:b;\n'
assert(P.write('Duplicate',{'c'},true))
assert(contents=='!fav!:keep;\nDuplicate:c;\n')
contents='!fav!:\nHuge:'..string.rep('x',1048576)..'\n'
before=writes;assert(not P.read() and not P.write('Safe',{},true) and writes==before)
assert(closes>0 and reads>writes)
print('Shared native preset storage, import/export, favourites and failure checks passed')

-- Build 42.23 redirects getFileReader/Writer to each mod's private folder.
-- Only the GameFile handle reaches the library used by Vanilla Mods.
local shared={'!fav!:vanilla;', 'Base:First;'}
local nativeWrites=0
local oldReads,oldWrites=reads,writes
local native={}
GameFile={MOD_LIST_SETTINGS=native}
function native:lines()
    if readFailure then error('native read failed') end
    return shared
end
iter=ipairs
function native:writer()
    if writeFailure then return nil end
    nativeWrites=nativeWrites+1
    return {write=function(_,data)
        shared={}
        for line in data:gmatch('([^\n]*)\n') do shared[#shared+1]=line end
    end,close=function() end}
end
assert(assert(P.read()).presets.Base[1]=='First')
assert(P.write('Other',{'Second'},false))
assert(shared[1]=='!fav!:vanilla;' and shared[3]=='Other:Second;')
shared[4]='Vanilla edit:Third;'
assert(P.write('Other',nil,true))
assert(shared[3]=='Vanilla edit:Third;' and nativeWrites==2)
readFailure=true
assert(not P.write('Fail',{},false) and nativeWrites==2)
readFailure=nil
writeFailure=true
assert(not P.write('Fail',{},false))
assert(reads==oldReads and writes==oldWrites,'must not fall back to private presets')
print('Build 42.23 shared preset library and failure isolation passed')

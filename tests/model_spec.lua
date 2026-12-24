dofile('42/media/lua/client/SaveManager/Model.lua')
local M = SaveManagerModel
local saves = {
    {saveName='Zoo', gameMode='Sandbox', players={{name='Alex',isDead=false}},rank=1},
    {saveName='Alpha', gameMode='Survival', players={},rank=2},
    {saveName='[Cabin]', gameMode='Sandbox', players={},rank=3},
}
assert(#M.filter(saves, 'alex', 1) == 1)
assert(#M.filter(saves, '[', 1) == 1, 'Search must treat patterns literally')
assert(M.filter(saves, '', 1)[1].saveName == 'Zoo')
assert(M.filter(saves, '', 2)[1].saveName == '[Cabin]')
assert(M.filter(saves, '', 2)[2].saveName == 'Zoo', 'Name sorting must follow the displayed character name')
assert(M.characterName({players={{name='Other',sqlID=2},{name='Primary',sqlID=1}},saveName='Folder'})=='Primary')
assert(M.characterName({players={{name='Dead',sqlID=1,isDead=true},{name='Alive',sqlID=2}},saveName='Folder'})=='Alive')
assert(M.characterName({players={{name='Dead',isDead=true}},saveName='Folder'})=='Dead')
assert(M.characterName({players={},saveName='Folder'})=='Folder')
local details=M.detailRows({difficulty='Hard',mapName='Muldraugh, KY;Custom map',players={
    {name='Other',sqlID=2,isDead=false}, {name='Primary',sqlID=1,isDead=false}, {name='Former',isDead=true},
}})
assert(table.concat(details,'|')=='Survivor: Primary|Characters: 3 (2 alive, 1 deceased)|Difficulty: Hard')
assert(table.concat(M.detailRows({players={{name='Former',isDead=true}}}),'|')=='Survivor: Former')
assert(#M.detailRows({players={},difficulty='',mapName=''})==0, 'Absent details must not be guessed')
assert(#M.detailRows({zombieKills=123,hoursSurvived=456})==0, 'Unsupported save stats must not be displayed')
assert(M.filter(saves, '', 3)[1].saveName == 'Zoo')
assert(M.problem({worldVersion=999,mapName='Muldraugh'}, 240):find('newer'))
assert(M.problem({worldVersion=0,mapName='Muldraugh'}, 240):find('corrupt'))
assert(M.problem({worldVersion=240,mapName='Muldraugh',mapsAvailable=false,mapMissing={Other=true}},240) == 'Missing maps: Other')
assert(M.problem({worldVersion=240,mapName='Muldraugh',mapsAvailable=true},240) == nil)
local ids = {'present','missing','disabled'}
getModInfoByID = function(id)
    if id == 'missing' then return nil end
    return {getName=function() return id end, isAvailable=function() return id == 'present' end}
end
local mods, unavailable = M.mods({activeMods={getMods=function() return {size=function() return #ids end,get=function(_,i) return ids[i+1] end} end}})
assert(#mods == 3 and unavailable == 2)
assert(not mods[1].available and mods[3].available)
-- One unreadable save/date must not prevent browsing the others.
getFullSaveDirectoryTable = function() return {'good', 'broken', 'empty', 'bad-date', 'no-date'} end
getSaveInfo = function(folder)
    if folder == 'broken' then error('unreadable metadata') end
    if folder == 'empty' then return nil end
    return {saveName=folder, gameMode='Sandbox', difficulty='Hard', players={}}
end
getLastPlayedDate = function(folder)
    if folder == 'bad-date' then error('unreadable date') end
    if folder == 'no-date' then return nil end
    return 'Today'
end
local discovered = M.discover()
assert(#discovered == 5 and not discovered[1].readError)
assert(discovered[1].difficulty=='Hard')
assert(discovered[2].readError and discovered[3].readError)
assert(discovered[4].lastPlayed == 'Unknown last played date')
assert(discovered[5].lastPlayed == 'Unknown last played date')
assert(#M.filter(discovered, '', 2) == 5)

-- Branding follows exact saved IDs, including renamed Radial Reach saves.
-- It must not resolve installed mods, execute providers or read global enables.
local function membership(ids)
    return {getMods=function() return {size=function() return #ids end,get=function(_,i) return ids[i+1] end} end}
end
getModInfoByID=function() error('Brand detection must not query installed metadata') end
getActivatedMods=function() error('Brand detection must not use global enablement') end
local brandSave={activeMods=membership({'KnoxDeck','ZomBoy','RVInteriorRepair','RadialReach','ZomBoy'})}
local brands=M.brands(brandSave)
assert(#brands==3 and brands[1].name=='Zom-Boy' and brands[2].name=='Nomad Wheels' and brands[3].name=='Knox Deck')
assert(#M.brands({activeMods=membership({'RadialReach'})})==1)
assert(M.brands({activeMods=membership({'NomadWheels'})})[1].name=='Nomad Wheels')
assert(#M.brands({activeMods=membership({'NomadWheels','RVInteriorRepair'})})==1)
local extendedIDs={'CamperVanUI','KnoxCourier','GunsOfMarz','MarzGuns','1VCESTANDARD',
    'KI5campers','82porsche911','KI5trailers','Authentic Z - Current','AuthenticZLite','AuthenticZBackpacks+',
    'VB_CommonSense','BB_CommonSense'}
local extended=M.brands({activeMods=membership(extendedIDs)})
local expected={'Camper Van UI','Knox Courier','Guns of Marz','Vanilla Clothing Expansion','KI5','Authentic Z','Common Sense'}
assert(#extended==#expected, 'Multiple components of a family must share one badge')
for i,name in ipairs(expected) do assert(extended[i].name==name) end
for _,id in ipairs(extendedIDs) do
    assert(#M.brands({activeMods=membership({id})})==1, 'Recognize the saved ID independently: '..id)
end
assert(#M.brands({activeMods=membership({'GunsOfMarzAddon','KI5Example','damnlib','damnlibGlass',
    'CamperVanUI_T2Preview','CamperVanUI_VanSeats','KnoxCourierExample','AuthenticZExtra','1VCESTANDARDExtra'})})==0,
    'Libraries, fixtures, addons and similar prefixes must not imply a content family')
assert(#M.brands({activeMods=membership({'RV_Interior_MP','RV_Interior_Vanilla','ZomBoyAPIDemo','ZomBoyVector9',
    'KnoxDeckExample','ZomBoyExtra','zomboy','DeckHotbarTouch'})})==0, 'Other mods and upstream RV Interior must not receive these brands')
assert(#M.brands(nil)==0 and #M.brands({})==0)
assert(#M.brands({activeMods={getMods=function() error('unreadable') end}})==0)
local savedIDs={'ZomBoy'}
getFullSaveDirectoryTable=function() return {'branded','plain'} end
getSaveInfo=function(folder) return {activeMods=membership(folder=='branded' and savedIDs or {})} end
local firstDiscovery=M.discover()
assert(#firstDiscovery[1].brands==1 and #firstDiscovery[2].brands==0)
savedIDs={'RVInteriorRepair','KnoxDeck'}
local refreshed=M.discover()
assert(#refreshed[1].brands==2 and refreshed[1].brands[1].name=='Nomad Wheels')
assert(#firstDiscovery[1].brands==1 and #refreshed[2].brands==0, 'A refresh must replace membership without leaking between saves')
print('Save Manager model checks passed')

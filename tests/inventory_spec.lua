local realRequire=require
require=function() end
local callbacks={}
Events={OnGameStart={Add=function(fn) callbacks.start=fn end},OnPostSave={Add=function(fn) callbacks.save=fn end}}
local I=dofile('42/media/lua/client/SaveManager/Inventory.lua')
assert(I.iconPath('/old/Steam/mods/Guns/42/media/textures/item_AK74.png')=='media/textures/item_AK74.png')
assert(I.iconPath('C:\\Steam\\mods\\Guns\\42\\media\\textures\\item_M16.png')=='media/textures/item_M16.png')
assert(I.iconPath('Item_Crowbar')=='Item_Crowbar')
assert(I.iconPath('media/textures/Item_Variant_Blue.png')=='media/textures/Item_Variant_Blue.png')
SaveManagerAppearanceStore={enabledForSave=function(save) return save and save.captureEnabled~=false end,path=function(folder)
    if type(folder)~='string' or folder=='' then return nil end
    local n=0;for j=1,#folder do n=(n*33+folder:byte(j))%4294967296 end
    return string.format('SaveManager/Appearance/%08x.txt',n)
end}
local S=dofile('42/media/lua/client/SaveManager/InventoryStore.lua')
require=realRequire
instanceof=function(item,class) return item.class==class end
local function javaList(values)
    return {size=function() return #values end,get=function(_,index) return values[index+1] end}
end
local function container(values) return {getItems=function() return javaList(values) end} end
local function item(kind,fullType,name)
    local o={kind=kind,fullType=fullType,name=name or fullType,weight=0.5,bullet=0}
    function o:IsWeapon() return self.kind=='weapon' end
    function o:IsFood() return self.kind=='food' end
    function o:getHungerChange() return self.hunger or -0.1 end
    function o:isIsCookable() return self.cookable or false end
    function o:isbDangerousUncooked() return self.dangerous or false end
    function o:isCooked() return self.cooked or false end
    function o:isBurnt() return self.burnt or false end
    function o:isRotten() return self.rotten or false end
    function o:getScriptItem() return {isCantEat=function() return self.cantEat or false end} end
    function o:getDisplayCategory() return self.category end
    function o:getBulletDefense() return self.bullet end
    function o:getScratchDefense() return self.scratch or 0 end
    function o:getBiteDefense() return self.bite or 0 end
    function o:isPureWater() return self.kind=='water' end
    function o:isWaterSource() return self.kind=='legacyWater' end
    function o:getCurrentUses() return self.uses or 0 end
    function o:getFullType() return self.fullType end
    function o:getName() return self.name end
    function o:getTexture() return {getName=function() return 'Item_'..self.fullType end} end
    function o:isTwoHandWeapon() return self.twoHand or false end
    function o:getActualWeight() return self.weight end
    function o:IsInventoryContainer() return self.kind=='bag' end
    function o:getInventory() return self.inventory end
    return o
end
local rifle=item('weapon','MarzGuns.M16A1','M16A1');rifle.twoHand=true;rifle.equipped=true
local pistol=item('weapon','MarzGuns.M1911','M1911')
-- Actual B42 HandWeapons whose ordinary use should not fill the weapon grid.
for _,name in ipairs({'Pen','BluePen','GreenPen','RedPen','PenMultiColor','PenFancy','PenSpiffo',
    'Pencil','PencilSpiffo','CompassGeometry','LetterOpener','Fork','Fork_Bone','ForkForged','Fork_Gold',
    'Spoon_Silver','SpoonForged','ButterKnife','ButterKnife_Gold','BreadKnife','DullBoneKnife',
    'CarvingFork2','TinOpener_Old','Scissors','ScissorsForged','Scalpel','Revolver_CapGun','Rifle_CapGun',
    'FishingRod','FishingRodBreak','CraftedFishingRod','Drumstick','Flute','BadmintonRacket','Gavel'}) do
    assert(I.category(item('weapon','Base.'..name))==nil,name..' should be omitted from carried weapons')
end
-- Avoid category/substring/damage filters: useful and crafted weapons stay.
for _,name in ipairs({'Axe','Crowbar','Hammer','Screwdriver','KitchenKnife','KnifeParing','KnifePocket',
    'HuntingKnife','MeatCleaver','Pan','GardenFork','HandFork','BaseballBat','PipeBomb','Molotov',
    'KnifeShiv','GlassShiv','Toothbrush_Shiv','Spear_Plunger','SpearFork','SpearSpoon','PenSpear'}) do
    assert(I.category(item('weapon','Base.'..name))==1,name..' should remain a carried weapon')
end
assert(I.category(item('weapon','Mod.Pen','Pen'))==1,'A modded weapon must not be matched by name or type suffix')
local vest=item('clothing','Base.Vest','Bulletproof vest');vest.class='Clothing';vest.bullet=30;vest.equipped=true
local helmet=item('clothing','Base.Helmet','Helmet');helmet.category='ProtectiveGear'
local shirt=item('clothing','Base.Shirt');shirt.class='Clothing'
local guards=item('clothing','Base.Military_LegsProtectionLower_Patriot_Light-Black')
guards.class='Clothing';guards.category='KATTAJ1_LegsProtectionLower';guards.scratch=15;guards.bite=10
assert(I.category(guards)==2,'Modded melee-protection armor belongs in protective gear')
shirt.scratch=10;shirt.bite=5
assert(I.category(shirt)==nil,'Ordinary clothing defense must not fill protective gear')
guards.scratch=0;guards.bite=0
assert(I.category(guards)==nil,'A custom armor category without protection is not enough')
guards.bite=10;assert(I.category(guards)==2)
guards.class=nil;assert(I.category(guards)==nil);guards.class='Clothing'
local food=item('food','Base.Apple','Apple')
local food2=item('food','Base.Apple','Apple')
local water=item('water','Base.WaterBottle','Water bottle');water.weight=1.2
local empty=item('legacyWater','Base.EmptyBottle')
local tool=item('tool','Base.Screwdriver')
local bag=item('bag','Base.Bag');bag.inventory=container({food2,water,rifle})
local root=container({rifle,pistol,vest,helmet,shirt,food,bag,empty,tool})
local cycle=item('bag','Base.Cycle');cycle.inventory=root
bag.inventory=container({food2,water,rifle,cycle})
local player={isDead=function() return false end,
    isKnownPoison=function(_,value) return value.knownPoison or false end,
    getPrimaryHandItem=function() return nil end,getSecondaryHandItem=function() return nil end,
    getDescriptor=function() return {getForename=function() return 'Ada' end,getSurname=function() return 'Lovelace' end} end,
    getInventory=function() return root end,
    isEquipped=function(_,value) return value.equipped or false end}
local folder,build,date='Sandbox/Test','42.21.0','18/10/2026 00:00'
local capture=I.capture(player,folder)
assert(#capture.entries==6 and not capture.truncated)
assert(capture.entries[1].fullType=='MarzGuns.M16A1' and capture.entries[1].count==1)
local byType={};for _,e in ipairs(capture.entries) do byType[e.fullType]=e end
assert(byType['Base.Apple'].count==2 and byType['Base.WaterBottle'].h==2)
assert(byType['Base.Helmet'].group==2 and not byType['Base.Shirt'] and not byType['Base.Screwdriver'])
assert(capture.entries[1].w==4 and capture.entries[1].h==2)
-- Exclusions apply before stack limits, including nested bags, without making
-- an intentionally filtered capture partial. Held incidental items still win.
local savedRoot=root
-- Food readiness uses native state, including modded/renamed items. Raw and
-- cooked copies sharing a type/name must not inflate the same visible stack.
local raw=item('food','Mod.Meat','Dinner');raw.cookable=true
local cooked=item('food','Mod.Meat','Dinner');cooked.cookable=true;cooked.cooked=true
local cooked2=item('food','Mod.Meat','Dinner');cooked2.cookable=true;cooked2.cooked=true
local hiddenFood={raw}
for _,flag in ipairs({'dangerous','burnt','rotten','cantEat','knownPoison'}) do
    local value=item('food','Mod.'..flag);value[flag]=true
    hiddenFood[#hiddenFood+1]=value
    assert(I.category(value,player)==nil,flag..' food must be hidden')
end
for _,hunger in ipairs({0,0.1}) do
    local value=item('food','Mod.Inedible');value.hunger=hunger
    hiddenFood[#hiddenFood+1]=value
    assert(I.category(value,player)==nil,'Non-nourishing food must be hidden')
end
local dangerousCooked=item('food','Mod.Cooked');dangerousCooked.dangerous=true;dangerousCooked.cooked=true
assert(I.category(dangerousCooked,player)==3 and I.category(food,player)==3)
local provisions=item('bag','Mod.Provisions');provisions.inventory=container(hiddenFood)
root=container({raw,cooked,cooked2,food,water,provisions})
local foodCapture=I.capture(player,folder)
assert(#foodCapture.entries==3 and not foodCapture.truncated)
local foodCounts={}
for _,entry in ipairs(foodCapture.entries) do foodCounts[entry.fullType]=entry.count end
assert(foodCounts['Mod.Meat']==2 and foodCounts['Base.Apple']==1 and foodCounts['Base.WaterBottle']==1)
local rawOnly={}
for n=1,300 do local value=item('food','Mod.Raw'..n);value.cookable=true;rawOnly[n]=value end
provisions.inventory=container(rawOnly);root=container({provisions,food})
foodCapture=I.capture(player,folder)
assert(#foodCapture.entries==1 and not foodCapture.truncated,'Filtered food must not consume stack capacity')
player.getPrimaryHandItem=function() return raw end
foodCapture=I.capture(player,folder)
assert(#foodCapture.entries==2 and foodCapture.entries[1].group==0 and foodCapture.entries[1].fullType==raw.fullType,
    'In hands must keep its existing category exemption')
player.getPrimaryHandItem=function() return nil end
root=savedRoot
local pen=item('weapon','Base.Pen','Pen')
local capGun=item('weapon','Base.Revolver_CapGun','Cap gun')
local stationery={}
for n=1,300 do stationery[n]=item('weapon','Base.Pencil','Pencil '..n) end
local pencilBag=item('bag','Base.PencilBag');pencilBag.inventory=container(stationery)
root=container({pen,capGun,pencilBag,rifle})
local filtered=I.capture(player,folder)
assert(#filtered.entries==1 and filtered.entries[1].fullType==rifle.fullType and not filtered.truncated)
player.getPrimaryHandItem=function() return pen end
player.getSecondaryHandItem=function() return capGun end
filtered=I.capture(player,folder)
assert(#filtered.entries==3 and filtered.entries[1].group==0 and filtered.entries[2].group==0 and not filtered.truncated)
local handCounts={}
for _,entry in ipairs(filtered.entries) do handCounts[entry.fullType]=entry.count end
assert(handCounts[pen.fullType]==1 and handCounts[capGun.fullType]==1)
root=savedRoot
-- Held tools bypass category filtering; a two-handed weapon appears once.
player.getPrimaryHandItem=function() return tool end
player.getSecondaryHandItem=function() return rifle end
local holding=I.capture(player,folder)
assert(#holding.entries==7 and holding.entries[1].group==0 and holding.entries[2].group==0)
local heldTypes={}
for _,entry in ipairs(holding.entries) do
    heldTypes[entry.fullType]=(heldTypes[entry.fullType] or 0)+entry.count
    if entry.group==0 then assert(entry.equipped) end
end
assert(heldTypes['Base.Screwdriver']==1 and heldTypes['MarzGuns.M16A1']==1)
player.getPrimaryHandItem=function() return rifle end
player.getSecondaryHandItem=function() return rifle end
holding=I.capture(player,folder)
assert(#holding.entries==6 and holding.entries[1].group==0 and holding.entries[1].count==1)
assert(S.encode(setmetatable({build=build,saveDate=date,capturedAt='1792250000'},{__index=holding})))
local outside=item('tool','Mod.HeldOnly')
player.getPrimaryHandItem=function() return outside end
player.getSecondaryHandItem=function() return nil end
holding=I.capture(player,folder)
assert(holding.entries[1].fullType=='Mod.HeldOnly' and holding.entries[1].group==0)
player.getPrimaryHandItem=function() return nil end
local bad=item('weapon','Mod.Bad');bad.getName=function() error('broken mod item') end
root=container({bad,food})
local partial=I.capture(player,folder)
assert(partial.truncated and #partial.entries==1, 'A failing mod item must not discard remaining items')
-- Unsupported IDs must be omitted individually before strict cache encoding.
-- Valid entries on either side survive, including nested contents of a held bag.
for _,badType in ipairs({'Mod.Odd+Food','Mod.Odd Food','Mod.Bad/Path','Mod.Bad;type=Other.Item',
    'Mod.Bad.Item','Mod.Bad\\Path','Mod.Bad\nName','Mod.'..string.rep('x',510),''}) do
    local odd=item('food',badType)
    root=container({food,odd,water})
    local mixed=I.capture(player,folder)
    assert(mixed.truncated and #mixed.entries==2,'Unsupported ID must only omit its own entry: '..badType)
    mixed.build=build;mixed.saveDate=date;mixed.capturedAt='1792250000'
    local decoded=assert(S.decode(assert(S.encode(mixed)),folder,build))
    assert(decoded.truncated and #decoded.entries==2)
end
local oddBag=item('bag','Mod.Odd+Bag');oddBag.inventory=container({food})
root=container({oddBag})
player.getPrimaryHandItem=function() return oddBag end
partial=I.capture(player,folder)
assert(partial.truncated and #partial.entries==1 and partial.entries[1].fullType=='Base.Apple',
    'Skipping an unsupported held bag must still capture its valid contents')
player.getPrimaryHandItem=function() return nil end
root=container({item('food','Mod.Odd+Food')})
partial=I.capture(player,folder)
partial.build=build;partial.saveDate=date;partial.capturedAt='1792250000'
assert(partial.truncated and #assert(S.decode(assert(S.encode(partial)),folder,build)).entries==0,
    'An all-unsupported capture must remain a valid empty partial snapshot')
local large={}
for n=1,300 do large[n]=item('food','Mod.Food'..n) end
root=container(large);partial=I.capture(player,folder)
assert(partial.truncated and #partial.entries==I.maxEntries)
root=container({rifle,pistol,vest,helmet,food,food2,water})
local save={folder=folder,metadataDate=date,players={{name='Ada Lovelace',sqlID=1,isDead=false}}}
assert(I.validIdentity(save,capture))
save.players[2]={name='Ada Lovelace',sqlID=2,isDead=false};assert(not I.validIdentity(save,capture));save.players[2]=nil
save.players[1].isDead=true;assert(not I.validIdentity(save,capture));save.players[1].isDead=false
capture.build=build;capture.saveDate=date;capture.capturedAt='1792250000'
local lines=assert(S.encode(capture))
assert(lines[1]=='SMINVENTORY2')
assert(#S.decode(lines,folder,build).entries==6)
assert(not S.decode(lines,'Sandbox/Other',build) and not S.decode(lines,folder,'other'))
local function copy(t) local o={};for k,v in pairs(t) do o[k]=v end;return o end
-- Legacy food has no recorded cooking/spoilage state. Do not guess from names
-- or instantiate items; retain water and other categories until recapture.
local legacyLines=copy(lines);legacyLines[1]='SMINVENTORY1'
local scriptReads=0
ItemType={FOOD='food'}
getScriptManager=function() return {FindItem=function(_,fullType)
    scriptReads=scriptReads+1
    return {isItemType=function(_,kind) assert(kind==ItemType.FOOD);return fullType=='Base.Apple' end}
end} end
local legacy=assert(S.decode(legacyLines,folder,build))
assert(#legacy.entries==5 and scriptReads==2 and not legacy.truncated)
for _,entry in ipairs(legacy.entries) do assert(entry.fullType~='Base.Apple') end
assert(#assert(S.decode(assert(S.encode(legacy)),folder,build)).entries==5,'Re-encoding must not restore legacy food')
getScriptManager=function() return {FindItem=function() return nil end} end
assert(#assert(S.decode(legacyLines,folder,build)).entries==4,'Unresolved legacy food/water must be hidden')
getScriptManager=function() error('unavailable scripts') end
assert(#assert(S.decode(legacyLines,folder,build)).entries==4,'A failed legacy lookup must preserve other groups')
local brokenLegacy=copy(legacyLines);brokenLegacy[13]='4'
assert(not S.decode(brokenLegacy,folder,build),'Validate legacy entries before filtering')
local legacyHeld=copy(capture);legacyHeld.entries={{fullType=raw.fullType,name='Dinner',icon='Item_Meat',group=0,count=1,w=2,h=1,equipped=true}}
local legacyHeldLines=assert(S.encode(legacyHeld));legacyHeldLines[1]='SMINVENTORY1'
assert(#assert(S.decode(legacyHeldLines,folder,build)).entries==1,'Legacy held food keeps the hands exemption')
local unknownVersion=copy(lines);unknownVersion[1]='SMINVENTORY3'
assert(not S.decode(unknownVersion,folder,build))
local savedScriptManager=getScriptManager
getScriptManager=function() error('V2 must not inspect scripts') end
assert(#assert(S.decode(lines,folder,build)).entries==6)
getScriptManager=savedScriptManager
local modded=copy(capture);modded.entries={copy(capture.entries[1]),copy(capture.entries[2])}
modded.entries[1].fullType=guards.fullType
local moddedLines=assert(S.encode(modded),'Hyphenated IDs must not invalidate the whole inventory')
assert(S.decode(moddedLines,folder,build).entries[1].fullType==guards.fullType)
for _,badType in ipairs({'Base.Bad/Path','Base.Bad;type=Other.Item','Base.Bad.Item','Base.Bad\\Path','Base.Bad\nName'}) do
    modded.entries[1].fullType=badType;assert(not S.encode(modded))
end
for index,values in pairs({[9]={'257','-1','1.5'},[13]={'-1','4','nan'},[14]={'0','8193','nan'},[15]={'0','5'},[16]={'0','4'},[17]={'maybe'}}) do
    for _,value in ipairs(values) do local changed=copy(lines);changed[index]=value;assert(not S.decode(changed,folder,build)) end
end
local changed=copy(lines);changed[#changed]=nil;assert(not S.decode(changed,folder,build))
local sparse=copy(capture);sparse.entries={named=capture.entries[1]};assert(not S.encode(sparse))
local invalid=copy(capture);invalid.entries={copy(capture.entries[1])};invalid.entries[1].group='1';assert(not S.encode(invalid))
changed=copy(lines);changed[#changed+1]='extra';assert(not S.decode(changed,folder,build))
changed=copy(lines);changed[11]='bad\nname';assert(not S.decode(changed,folder,build))
changed=copy(lines);changed[12]=string.rep('x',513);assert(not S.decode(changed,folder,build))
-- Cache I/O and session events remain independent of the outfit cache.
local disk,closed={},0
local writeFailure,readFailure=false,false
local reads=0
getFileWriter=function(path,create,append)
    assert(create and not append);disk[path]={}
    return {writeln=function(_,value) if writeFailure then error('disk full') end;table.insert(disk[path],value) end,
        close=function() closed=closed+1 end}
end
getFileReader=function(path)
    reads=reads+1
    if not disk[path] then return nil end
    local index=0
    return {readLine=function() if readFailure then error('unreadable') end;index=index+1;return disk[path][index] end,
        close=function() closed=closed+1 end}
end
getCore=function() return {getVersion=function() return build end} end
assert(S.write(folder,capture) and S.read(save))
local cached=S.read(save)
local firstReads=reads
assert(S.read(save)==cached and reads==firstReads, 'Repeat selections must not reread inventory files')
save.players[1].isDead=true
assert(not S.read(save), 'Cache hits must still reject a changed survivor identity')
save.players[1].isDead=false
assert(S.read(save) and reads>firstReads)
local originalBuild=build
build='different';assert(not S.read(save));build=originalBuild
assert(S.read(save))
for i=1,4 do
    local other=copy(capture);other.folder='Sandbox/Cache'..i
    assert(S.write(other.folder,other))
    assert(S.read({folder=other.folder,metadataDate=date,players=save.players}))
end
local beforeEvictionRead=reads
assert(S.read(save) and reads==beforeEvictionRead+1, 'Only four decoded inventories should remain cached')
save.captureEnabled=false
assert(not S.read(save), 'A disabled save must not display its old inventory capture')
save.captureEnabled=true
assert(S.read(save))
local before=closed
S.clearCache()
readFailure=true;assert(not S.read(save) and closed==before+1);readFailure=false
writeFailure=true;assert(not S.write(folder,capture));writeFailure=false
assert(not S.read(save), 'A partial write must not become a preview')
assert(S.write(folder,capture))
save.metadataDate='changed';assert(not S.read(save));save.metadataDate=date
local multiplayer=false
isClient=function() return multiplayer end;isServer=function() return false end
getWorld=function() return {getGameMode=function() return 'Sandbox' end,getWorld=function() return 'Test' end} end
getFileSeparator=function() return '/' end
getSpecificPlayer=function() return player end
getSaveInfo=function() return {lastPlayed=date,players=save.players} end
getTimestamp=function() return 1792250000 end
callbacks.start();assert(not S.read(save))
callbacks.save();assert(S.read(save))
getWorld=function() return {getGameMode=function() return {toString=function() return 'Sandbox' end} end,getWorld=function() return 'Test' end} end
callbacks.start();assert(not S.read(save),'The Build 42.22 game mode must invalidate inventory at game start')
callbacks.save();assert(S.read(save),'The Build 42.22 game mode must capture inventory on save')
local healthyRoot=root
root=container({food,item('food','Mod.Odd+Food'),water})
callbacks.save()
local mixedSaved=assert(S.read(save),'One unsupported ID must not discard the saved inventory')
assert(mixedSaved.truncated and #mixedSaved.entries==2)
root=healthyRoot
multiplayer=true;callbacks.start();assert(S.read(save));multiplayer=false
player.isDead=function() return true end;callbacks.save();assert(not S.read(save));player.isDead=function() return false end
callbacks.save();assert(S.read(save))
player.getInventory=function() error('capture failure') end;callbacks.save();assert(not S.read(save))
-- Pack varied footprints without overlaps, preserving category order.
for columns=4,12 do
    local tiles,sections,height=I.layout(capture.entries,columns,36,16)
    assert(#tiles==6 and #sections==3 and sections[1].title=='Weapons' and sections[1].y==0)
    local cells={}
    for _,tile in ipairs(tiles) do
        assert(tile.x>=0 and tile.x+tile.w<=columns*36 and tile.y+tile.h<=height)
        for y=tile.y,tile.y+tile.h-1 do for x=tile.x,tile.x+tile.w-1 do
            local key=x..':'..y;assert(not cells[key]);cells[key]=true
        end end
    end
end
local emptyTiles,emptySections,emptyHeight=I.layout({},6,36,16)
assert(#emptyTiles==0 and #emptySections==0 and emptyHeight==0)
-- The photographed case: a bat leads, with hammer/knife stacked in the
-- two-cell gap beside it. Saved order and category boundaries stay intact.
local hammer={group=1,w=2,h=1,count=1}
local bat={group=1,w=4,h=2,count=1}
local knife={group=1,w=2,h=1,count=2}
local armor={group=2,w=2,h=2,count=1}
local unsorted={hammer,armor,bat,knife}
for columns=1,12 do
    local packed,groups=I.layout(unsorted,columns,36,16)
    assert(packed[1].entry==bat and packed[2].entry==hammer and packed[3].entry==knife)
    assert(packed[4].entry==armor and #groups==2 and groups[1].count==4)
    assert(unsorted[1]==hammer and unsorted[2]==armor and unsorted[3]==bat and unsorted[4]==knife,
        'Preview sorting must not mutate stored snapshots')
    if columns==6 then
        assert(packed[1].x==0 and packed[2].x==4*36 and packed[3].x==4*36)
        assert(packed[2].y==packed[1].y and packed[3].y==packed[2].y+36,
            'Small tiles must stack beside the large tile instead of creating another row')
    end
end
local heldTiles,heldSections=I.layout({{group=0,w=1,h=1,count=1}},6,36,16)
assert(#heldTiles==1 and #heldSections==1 and heldSections[1].title=='In hands')
-- Older captures take the same policy immediately, preserving stored entries,
-- visible counts, held items and empty-section behavior without item factories.
local oldCapture=copy(capture)
local oldPen={fullType='Base.Pen',name='Renamed pen',icon='Item_Pen',group=1,count=8,w=2,h=1,equipped=true}
local heldPen=copy(oldPen);heldPen.group=0;heldPen.count=1
oldCapture.entries={oldPen,heldPen,capture.entries[1]}
local oldDecoded=assert(S.decode(assert(S.encode(oldCapture)),folder,build))
local oldTiles,oldSections=I.layout(oldDecoded.entries,6,36,16)
assert(#oldTiles==2 and #oldSections==2 and oldSections[1].group==0 and oldSections[1].count==1)
assert(oldSections[2].group==1 and oldSections[2].count==1 and #oldDecoded.entries==3)
oldTiles,oldSections,emptyHeight=I.layout({oldPen},6,36,16)
assert(#oldTiles==0 and #oldSections==0 and emptyHeight==0)
-- Exercise the actual panel with simulated native drawing and focus calls.
require=function() end
ISPanelJoypad={derive=function() return {} end,prerender=function() end,onGainJoypadFocus=function() end}
dofile('42/media/lua/client/SaveManager/UI.lua')
local P=dofile('42/media/lua/client/SaveManager/InventoryPanel.lua')
require=realRequire
UIFont={Small=1}
getTextManager=function() return {getFontHeight=function() return 16 end,MeasureStringX=function(_,_,s) return #s*8 end} end
getTexture=function() return nil end
local panel=setmetatable({width=265,height=200,offset=0,selected=0,textures={}}, {__index=P})
local filteredIconCalls={}
getTexture=function(path) filteredIconCalls[#filteredIconCalls+1]=path end
panel:setSnapshot({entries={oldPen,heldPen}})
panel:refreshLayout();panel:selectItem(9)
assert(#filteredIconCalls==1 and filteredIconCalls[1]==heldPen.icon and panel.textures[oldPen]==nil)
assert(#panel.tiles==1 and panel.selected==1 and panel.tiles[1].entry==heldPen)
local migrated={icon='/old/Steam/mods/Guns/42/media/textures/item_AK74.png'}
local iconCalls={}
local rifleTexture={}
getTexture=function(path)
    iconCalls[#iconCalls+1]=path
    if path=='media/textures/item_AK74.png' then return rifleTexture end
end
panel:setSnapshot({entries={migrated}})
assert(panel.textures[migrated]==rifleTexture and #iconCalls==1,'Old absolute captures must resolve through the active mod media key')
getTexture=function(path)
    if path==migrated.icon then return rifleTexture end
    error('Unavailable media key')
end
panel:setSnapshot({entries={migrated}})
assert(panel.textures[migrated]==rifleTexture,'Keep the original texture path as a best-effort fallback')
getTexture=function() return nil end
local stencil=false
panel.setStencilRect=function() assert(not stencil);stencil=true end
panel.clearStencilRect=function() assert(stencil);stencil=false end
panel.drawRect=function(_,x,y,w,h) assert(w>0 and h>0) end
panel.drawRectBorder=panel.drawRect
panel.drawText=function() end;panel.drawTextRight=function() end
panel:setSnapshot(capture);panel:prerender();assert(not stencil)
panel:selectItem(#panel.tiles);assert(panel.offset>0)
local last=panel.tiles[#panel.tiles];assert(last.y+last.h<=panel.offset+panel.viewport)
panel:onMouseWheel(-1000);assert(panel.offset==0)
panel:onMouseWheel(1000);assert(panel.offset==panel.contentHeight-panel.viewport)
panel:onJoypadDirUp({});assert(panel.selected==#panel.tiles-1)
panel:setSnapshot(nil);panel:prerender();assert(panel.selected==0 and panel.offset==0)
-- Names belong in native hover tooltips, with no carried/name footer rows.
local hoverX,hoverY=0,0
panel.isMouseOver=function() return true end
panel.getMouseX=function() return hoverX end
panel.getMouseY=function() return hoverY end
ISToolTip={new=function()
    local t={visible=true}
    function t:initialise() end
    function t:setOwner(owner) self.owner=owner end
    function t:setAlwaysOnTop() end
    function t:setName(name) self.name=name end
    function t:getIsVisible() return self.visible end
    function t:setVisible(v) self.visible=v end
    function t:addToUIManager() self.added=true end
    function t:removeFromUIManager() self.added=false end
    return t
end}
local drawn={}
panel.drawText=function(_,text) drawn[#drawn+1]=text end
panel:setSnapshot(capture);panel:prerender()
assert(panel.bottom==panel.height and panel.top==0, 'The grid must use the removed heading space')
for _,text in ipairs(drawn) do assert(text~='Inventory', 'No inventory heading') end
for _,text in ipairs(drawn) do
    assert(text~='Select an item to inspect' and text~='Scroll / D-pad to browse' and not text:find('Carried  /'))
end
local tile=panel.tiles[1]
hoverX=tile.x+5;hoverY=panel.top+tile.y+5
panel:onMouseMove(0,0)
assert(panel.tooltipUI.visible and panel.tooltipUI.added and panel.tooltipUI.name==tile.entry.name and panel.tooltipUI.description=='')
hoverY=0;panel:onMouseMove(0,0);assert(not panel.tooltipUI.visible)
hoverY=panel.top+tile.y+5;panel:onMouseMove(0,0)
assert(panel.tooltipUI.visible)
panel:onMouseMoveOutside(0,0);assert(not panel.tooltipUI.visible)
panel:onMouseMove(0,0);panel:setSnapshot(nil)
assert(not panel.tooltipUI.visible, 'Switching saves must hide the old item tooltip')
print('Inventory capture, cache isolation, packing, scrolling and controller checks passed')

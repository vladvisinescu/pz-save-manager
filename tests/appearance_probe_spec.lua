local P=dofile('42/media/lua/client/SaveManager/Appearance.lua')
local function javaList(values)
    return {size=function() return #values end,get=function(_,i) return values[i+1] end}
end
local clothing='version=1;type=Base.Shirt;textureChoice=0;'
local source={forename='Ada',surname='Lovelace',female=true,human='version=1;hairModel=Long;'}
local player={getDescriptor=function() return {
    getForename=function() return source.forename end,getSurname=function() return source.surname end,
    isFemale=function() return source.female end,
} end,getHumanVisual=function() return {getLastStandString=function() return source.human end} end}
player.isDead=function() return false end
player.getAttachedItems=function() return {isEmpty=function() return true end} end
player.getPrimaryHandItem=function() end
player.getSecondaryHandItem=function() end
ItemVisuals={new=function() return {} end}
local values={clothing}
player.getItemVisuals=function(_,out)
    out.size=function() return #values end
    out.get=function(_,i) return {getLastStandString=function() return values[i+1] end} end
end
local snapshot=assert(P.capture(player,'Sandbox/Test',{'PZSaveManager'}))
assert(snapshot.human==source.human and snapshot.clothing[1]==clothing)
assert(P.capture(player,'Sandbox/Test',{'ClothingMod'}))
assert(P.capture(player,'Sandbox/Test',nil))
player.getPrimaryHandItem=function() return {} end
assert(P.capture(player,'Sandbox/Test',{}))
player.getPrimaryHandItem=function() end
player.getAttachedItems=function() return {isEmpty=function() return false end} end
assert(P.capture(player,'Sandbox/Test',{}))
player.getAttachedItems=function() return {isEmpty=function() return true end} end
values={'version=1;type=Custom.Shirt;'}
assert(P.capture(player,'Sandbox/Test',{}))
values={false};assert(#P.capture(player,'Sandbox/Test',{}).clothing==0)
values={clothing}

local constructed=0
SurvivorDesc={new=function(register)
    assert(register==false)
    constructed=constructed+1
    local result={worn={}}
    result.setForename=function(self,v) self.forename=v end
    result.setSurname=function(self,v) self.surname=v end
    result.setFemale=function(self,v) self.female=v end
    result.getHumanVisual=function() return {loadLastStandString=function(_,value) return value==source.human end} end
    result.setWornItem=function(self,location,item) self.worn[location]=item end
    return result
end}
getScriptManager=function() return {FindItem=function() return {} end} end
local missing=false
local ready=true
local item={getBodyLocation=function() return 'Shirt' end,IsInventoryContainer=function() return false end,
    getVisual=function() return {getClothingItem=function() return {isReady=function() return ready end} end} end}
ItemVisual={createLastStandItem=function(value) assert(value==clothing);if not missing then return item end end}
local save={folder='Sandbox/Test',players={{name='Ada Lovelace',sqlID=1,isDead=false}},
    activeMods={getMods=function() return javaList({'PZSaveManager'}) end}}
local desc=assert(P.descriptor(save,snapshot,{'PZSaveManager'}))
assert(desc~=player and desc.forename=='Ada' and desc.female and desc.worn.Shirt==item)
local originalClothing=clothing
clothing='version=1;type=Base.Military_Shirt_Classic-Black;textureChoice=0;'
values={clothing}
local modded=assert(P.capture(player,'Sandbox/Test',{}))
assert(modded.clothing[1]==clothing,'Hyphenated clothing must be captured')
local scriptLookup=getScriptManager
getScriptManager=function() return {FindItem=function(_,id)
    assert(id=='Base.Military_Shirt_Classic-Black');return {}
end} end
assert(P.descriptor(save,modded,{}).worn.Shirt==item,'Hyphenated clothing must reconstruct')
getScriptManager=scriptLookup
for _,invalid in ipairs({'Base.Bad/Path','Base.Bad.Item','Base.Bad\\Path'}) do
    values={'version=1;type='..invalid..';'}
    assert(#P.capture(player,'Sandbox/Test',{}).clothing==0)
end
clothing=originalClothing;values={clothing}
-- Bags use CanBeEquipped, not clothing's BodyLocation. Keep the native value.
local factory=ItemVisual.createLastStandItem
local back={}
local bag={IsInventoryContainer=function() return true end,
    getBodyLocation=function() return nil end,canBeEquipped=function() return back end,getVisual=item.getVisual}
local bagString='version=1;type=Base.Bag_ALICEpack;'
snapshot.clothing[2]=bagString
ItemVisual.createLastStandItem=function(value) if value==bagString then return bag end;return factory(value) end
assert(P.descriptor(save,snapshot,{}).worn[back]==bag)
ready=false;assert(not P.descriptor(save,snapshot,{}).worn[back]);ready=true
bag.canBeEquipped=function() return '' end
assert(not P.descriptor(save,snapshot,{}).worn[''])
snapshot.clothing[2]=nil;ItemVisual.createLastStandItem=factory
local before=constructed
assert(P.descriptor(save,snapshot,{'AnyUnverifiedMod'}))
before=constructed
save.activeMods.getMods=function() return javaList({'ClothingMod'}) end
assert(P.descriptor(save,snapshot,{}))
before=constructed
save.activeMods.getMods=function() return javaList({}) end
save.folder='Sandbox/Other';assert(P.descriptor(save,snapshot,{})==nil)
save.folder=snapshot.folder
save.players[2]={name='Ada Lovelace',sqlID=2,isDead=false}
assert(P.descriptor(save,snapshot,{})==nil and constructed==before)
save.players[2]=nil
missing=true;assert(not P.descriptor(save,snapshot,{}).worn.Shirt);missing=false
ready=false
local partial,_,pending=P.descriptor(save,snapshot,{})
assert(not partial.worn.Shirt and pending, 'Loading assets must be reported for a later rebuild')
local loading,_,retry=P.widget(save,snapshot,{},0,0,200,300)
assert(loading==nil and retry, 'Keep the thumbnail until pending clothing is ready')
ready=true
assert(select(3,P.descriptor(save,snapshot,{}))==false)
snapshot.clothing[2]=clothing;assert(P.descriptor(save,snapshot,{}).worn.Shirt==item);snapshot.clothing[2]=nil
snapshot.human='broken';assert(P.descriptor(save,snapshot,{})==nil);snapshot.human=source.human
save.players[1].isDead=true;assert(P.descriptor(save,snapshot,{})==nil);save.players[1].isDead=false
save.players[1].sqlID=2;assert(P.descriptor(save,snapshot,{})==nil);save.players[1].sqlID=1

-- Kahlua logs error() even inside pcall. Expected fallbacks must return quietly.
local nativeError,errorCalls=error,0
error=function(...) errorCalls=errorCalls+1;return nativeError(...) end
save.players[2]={name='Ada Lovelace',sqlID=2,isDead=false}
assert(not P.validate(save,snapshot,{}));save.players[2]=nil
save.folder='Sandbox/Other';assert(not P.validate(save,snapshot,{}));save.folder=snapshot.folder
snapshot.human='version=1;invalid;';assert(not P.descriptor(save,snapshot,{}));snapshot.human=source.human
player.isDead=function() return true end;assert(not P.capture(player,save.folder,{}))
player.isDead=function() return false end
error=nativeError
assert(errorCalls==0,'Expected thumbnail fallback must not increment the game error counter')

-- Build 42.22 removed the Last Stand visual methods. Kahlua reports missing
-- calls to the debugger even if pcall catches the exception.
local nativePcall,protectedFailures=pcall,0
pcall=function(...)
    local ok,result=nativePcall(...)
    if not ok then protectedFailures=protectedFailures+1 end
    return ok,result
end
local getHumanVisual=player.getHumanVisual
player.getHumanVisual=function() return {} end
assert(not P.capture(player,save.folder,{}))
player.getHumanVisual=getHumanVisual
local newDescriptor=SurvivorDesc.new
SurvivorDesc.new=function(register)
    local result=newDescriptor(register)
    result.getHumanVisual=function() return {} end
    return result
end
assert(not P.descriptor(save,snapshot,{}))
SurvivorDesc.new=newDescriptor
local visualFactory=ItemVisual.createLastStandItem
ItemVisual.createLastStandItem=nil
assert(not P.descriptor(save,snapshot,{}).worn.Shirt)
ItemVisual.createLastStandItem=visualFactory
local populateVisuals=player.getItemVisuals
player.getItemVisuals=function(_,out)
    out.size=function() return 1 end
    out.get=function() return {} end
end
assert(#assert(P.capture(player,save.folder,{})).clothing==0)
player.getItemVisuals=populateVisuals
pcall=nativePcall
assert(protectedFailures==0,'Missing visual methods must not raise a caught Lua error')

local itemFactory=ItemVisual.createLastStandItem
getScriptManager=function() return {FindItem=function() return nil end} end
ItemVisual.createLastStandItem=function() error('Unknown scripts must not be instantiated') end
assert(not P.descriptor(save,snapshot,{}).worn.Shirt)
getScriptManager=function() return {FindItem=function() return {} end} end
ItemVisual.createLastStandItem=itemFactory

-- A renderer failure must request the existing thumbnail, not leak an error.
local realRequire=require
require=function() end
IsoDirections={SE=2}
CharacterCreationAvatar={new=function() error('renderer unavailable') end}
assert(P.widget(save,snapshot,{},0,0,200,300)==nil)
-- Native UI models register listeners. Selection changes must reuse one model.
local allocations=0
local draws={}
ISPanelJoypad={prerender=function() draws[#draws+1]='panel' end}
local function control()
    local result={}
    for _,name in ipairs({'X','Y','Width','Height','AnchorLeft','AnchorRight','AnchorTop','AnchorBottom','Direction','DoRandomExtAnimations'}) do
        result['set'..name]=function(self,value) self[name]=value end
    end
    result.setTooltip=function() end
    return result
end
UIFont={Small=1}
getTextManager=function() return {getFontHeight=function() return 16 end} end
CharacterCreationAvatar.new=function()
    allocations=allocations+1
    local o=control()
    o.avatarPanel=control();o.turnLeftButton=control();o.turnRightButton=control();o.animCombo={}
    o.initialise=function() end;o.instantiate=function() end;o.removeChild=function(self,c) assert(c==self.animCombo) end
    o.setFacePreview=function() end
    o.setSurvivorDesc=function(self,desc) self.descriptor=desc end
    o.render=function() draws[#draws+1]='focus' end
    o.drawRectBorder=function(_,x,y,w,h) draws[#draws+1]={'border',x,y,w,h} end
    o.drawTextureScaled=function(_,texture,x,y,w,h) draws[#draws+1]={'background',x,y,w,h} end
    o.setStencilRect=function(_,x,y,w,h) draws[#draws+1]={'clip',x,y,w,h} end
    o.clearStencilRect=function() draws[#draws+1]='unclip' end
    o.avatarPanel.onMouseDown=function(self) self.mouseDown=true;return true end
    return o
end
local widget=assert(P.widget(save,snapshot,{},12,12,230,420))
assert(widget.animCombo==nil and allocations==1)
local previous=widget.descriptor
local previousDescriptors=constructed
assert(P.widget(save,snapshot,{},12,12,240,440,widget)==widget)
assert(allocations==1 and widget.descriptor==previous and constructed==previousDescriptors)
assert(widget.avatarPanel.Width<=widget.Width and widget.avatarPanel.Height<=widget.Height)
assert(P.widget(save,snapshot,{'ClothingMod'},12,12,240,440,widget)==widget)
assert(allocations==1)
-- Moving the child must not move the backdrop, border or clip. Native child
-- rendering happens between the parent's prerender/render callbacks.
widget.avatarPanel:setX(100);widget.avatarPanel:setY(-50)
widget:prerender();draws[#draws+1]='character';widget:render()
assert(draws[1]=='panel' and draws[2][1]=='border' and draws[3][1]=='background')
assert(draws[3][2]==2 and draws[3][3]==2 and draws[3][4]==236 and draws[3][5]==436)
assert(draws[4][1]=='clip' and draws[4][2]==2 and draws[4][3]==2)
assert(draws[5]=='character' and draws[6]=='unclip' and draws[7]=='focus')
local cancelled=0
SaveManagerPreviewMotion={cancelMotion=function(model)
    assert(model==widget);cancelled=cancelled+1
end}
assert(widget:onMouseDown(20,20) and widget.avatarPanel.mouseDown and cancelled==1,
    'The fixed parent must forward dragging and cancel travel through the native model input')
SaveManagerPreviewMotion=nil
require=realRequire
print('Best-effort appearance reconstruction, omissions and native renderer fallback checks passed')

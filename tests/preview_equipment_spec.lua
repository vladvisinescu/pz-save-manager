-- Exercise the isolated add-on's guards and restore normal pose on widget reuse.
local function read(path)
    local file=assert(io.open(path,'r'));local value=file:read('*a');file:close();return value
end
local media='42/media/'
local assetXML=read(media..'clothing/clothingItems/SaveManagerPreviewAK74Primary.xml')
local guid=assert(assetXML:match('<m_GUID>([^<]+)</m_GUID>'))
local guidXML=read(media..'FileGuidTable.xml')
assert(guidXML:find('<guid>'..guid..'</guid>',1,true), 'The proxy must be registered or its native clothing asset stays nil')
assert(guidXML:find('<path>media/clothing/clothingItems/SaveManagerPreviewAK74Primary.xml</path>',1,true))
local realRequire=require
require=function() end
SaveManagerPreviewLocation={}
local slot=SaveManagerPreviewLocation
local desc={worn={backpack={}}}
function desc:setWornItem(location,item) self.worn[location]=item end
local panel={setVariable=function(self,key,value) self[key]=value end,
    clearVariable=function(self,key) self[key]=nil end}
local model={avatarPanel=panel}
local P={descriptor=function() return desc end}
P.widget=function(save,snapshot,ids) P.descriptor(save,snapshot,ids);return model end
SaveManagerAppearance=P
local inventory={forename='Ada',surname='Lovelace',saveDate='date',build='42.21.0',entries={{group=0,fullType='MarzGuns.AK74'}}}
SaveManagerInventoryStore={read=function() return inventory end}
local ready=true
local proxy={}
local constructed=0
ItemVisual={createLastStandItem=function(value)
    assert(value:find('type=SaveManagerPreview.AK74Primary;',1,true));constructed=constructed+1;return proxy
end}
getScriptManager=function() return {
    FindItem=function(_,name)
        if name=='MarzGuns.AK74' then return {} end
        if name=='SaveManagerPreview.AK74Primary' then
            return {getClothingItemAsset=function() return {isReady=function() return ready end} end}
        end
    end,
    getModelScript=function() return {getMeshName=function() return 'weapons/firearms/AK74|AK74_BODY' end,
        getTextureName=function() return 'weapons/firearms/assault_rifles/AK74' end} end,
} end
local H=dofile('42/media/lua/client/SaveManager/PreviewEquipment.lua')
require=realRequire
local save={folder='Sandbox/Test'}
local snapshot={forename='Ada',surname='Lovelace',saveDate='date',build='42.21.0'}
local bag=desc.worn.backpack
assert(H.attach(desc,save,snapshot) and desc.worn[slot]==proxy and desc.worn.backpack==bag)
local attached,pending=H.attach(desc,save,snapshot)
assert(attached and not pending)
local count=constructed
ready=false
attached,pending=H.attach(desc,save,snapshot)
assert(not attached and pending and constructed==count)
ready=true
inventory.entries[1].group=1
assert(not H.attach(desc,save,snapshot) and constructed==count)
inventory.entries[1].group=0
for _,key in ipairs({'forename','surname','saveDate','build'}) do
    local value=inventory[key];inventory[key]='other'
    assert(not H.attach(desc,save,snapshot));inventory[key]=value
end
assert(constructed==count and desc.worn.backpack==bag)
print('Integrated AK74 preview registration, capture guards and pending asset checks passed')

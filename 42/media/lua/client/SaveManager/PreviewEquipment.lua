require "SaveManager/InventoryStore"
require "SaveManager/PreviewBodyLocation"
SaveManagerPreviewEquipment={}
local H=SaveManagerPreviewEquipment

function H.attach(desc,save,snapshot)
    if not desc or not snapshot then return false end
    local inventory=SaveManagerInventoryStore.read(save)
    if not inventory or inventory.forename~=snapshot.forename or inventory.surname~=snapshot.surname or
        inventory.saveDate~=snapshot.saveDate or inventory.build~=snapshot.build then return false end
    local held=false
    for _,entry in ipairs(inventory.entries) do
        if entry.group==0 and entry.fullType=="MarzGuns.AK74" then held=true;break end
    end
    if not held then return false end
    local manager=getScriptManager()
    if not manager:FindItem("MarzGuns.AK74") then return false end
    -- Refuse changed upstream assets rather than showing a mismatched weapon.
    local script=manager:getModelScript("MarzGuns.AK74")
    if not script or script:getMeshName()~="weapons/firearms/AK74|AK74_BODY" or
        script:getTextureName()~="weapons/firearms/assault_rifles/AK74" then return false end
    local proxyScript=manager:FindItem("SaveManagerPreview.AK74Primary")
    local asset=proxyScript and proxyScript:getClothingItemAsset()
    if not asset then return false end
    if not asset:isReady() then return false,true end
    -- Only our hidden proxy is constructed. It has no creation callbacks and
    -- is attached to the isolated descriptor, never to a player or inventory.
    local item=ItemVisual.createLastStandItem("version=1;type=SaveManagerPreview.AK74Primary;textureChoice=0;")
    if not item then return false end
    desc:setWornItem(SaveManagerPreviewLocation,item)
    return true
end

return H

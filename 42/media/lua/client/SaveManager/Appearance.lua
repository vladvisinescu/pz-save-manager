-- Native appearance snapshots. Never loads a saved player or a world.
local P = {}
SaveManagerAppearance = P

local function supportedVisual(value)
    return type(value)=="string" and #value<=4096 and value:match("^version=1;type=[%w_%-]+%.[%w_%-]+;")
end

function P.capture(player, folder, loadedIDs)
    local ok, result = pcall(function()
        if not player or type(folder) ~= "string" or folder == "" then return nil end
        if player:isDead() then return nil end
        local human = player:getHumanVisual()
        -- Build 42.22 removed the Last Stand visual export. Kahlua can break
        -- into its debugger on a missing method even inside pcall.
        if not human or not human.getLastStandString then return nil end
        local descriptor = player:getDescriptor()
        local snapshot = {
            version = 1, folder = folder,
            forename = descriptor:getForename(), surname = descriptor:getSurname(),
            female = descriptor:isFemale(), human = human:getLastStandString(),
            clothing = {}, mods = {},
        }
        for i, id in ipairs(loadedIDs or {}) do snapshot.mods[i] = id end
        local visuals = ItemVisuals.new()
        player:getItemVisuals(visuals)
        for i = 0, visuals:size() - 1 do
            local visual = visuals:get(i)
            if visual and visual.getLastStandString then
                local valid,value = pcall(function() return visual:getLastStandString() end)
                if valid and supportedVisual(value) and #snapshot.clothing<64 then
                    snapshot.clothing[#snapshot.clothing + 1] = value
                end
            end
        end
        return snapshot
    end)
    if not ok then return nil, "Appearance capture failed: use thumbnail" end
    return result
end

function P.validate(save, snapshot, loadedIDs)
    local ok, result = pcall(function()
        if not save or not snapshot or snapshot.version ~= 1 or snapshot.folder ~= save.folder then
            return nil
        end
        if type(snapshot.forename) ~= "string" or type(snapshot.surname) ~= "string" or
            type(snapshot.female) ~= "boolean" or type(snapshot.human) ~= "string" or
            not snapshot.human:match("^version=1;") or type(snapshot.clothing)~="table" or #snapshot.clothing>64 then
            return nil
        end
        local name = snapshot.forename .. " " .. snapshot.surname
        local matches, selected = 0, false
        for _, character in ipairs(save.players or {}) do
            if character.name == name then
                matches = matches + 1
                selected = character.sqlID == 1 and character.isDead == false
            end
        end
        -- SQL IDs can change when native player selection swaps player 1.
        -- The preview refuses duplicate names instead of guessing an identity.
        if matches ~= 1 or not selected then return nil end
        return true
    end)
    if not ok or not result then return nil, "Appearance unavailable: use thumbnail" end
    return result
end

function P.descriptor(save, snapshot, loadedIDs)
    if SaveManagerDiagnostics then SaveManagerDiagnostics.count("descriptorBuilds") end
    local valid, reason = P.validate(save, snapshot, loadedIDs)
    if not valid then return nil, reason end
    local pending,skipped,pendingAssets=false,{},{}
    local ok, result = pcall(function()
        -- Avoid registering a survivor in the world's descriptor map.
        local desc = SurvivorDesc.new(false)
        desc:setForename(snapshot.forename); desc:setSurname(snapshot.surname)
        desc:setFemale(snapshot.female)
        local human = desc:getHumanVisual()
        if not human or not human.loadLastStandString or not human:loadLastStandString(snapshot.human) then return nil end
        local locations={}
        for _, value in ipairs(snapshot.clothing) do
            -- Item factories resolve installed scripts; missing, unsupported or
            -- not-ready visuals never get attached to the preview descriptor.
            local fullType=type(value)=="string" and value:match(";type=([%w_%-]+%.[%w_%-]+);") or "unknown"
            local function skip(reason,waiting,asset)
                skipped[#skipped+1]=fullType.."="..reason
                pending=pending or waiting or false
                if waiting and asset then pendingAssets[#pendingAssets+1]=asset end
            end
            local restored=pcall(function()
                if not supportedVisual(value) then skip("unsupported");return end
                local script=getScriptManager():FindItem(fullType)
                if not script then skip("missing script");return end
                local asset=script.getClothingItemAsset and script:getClothingItemAsset()
                if asset and not asset:isReady() then skip("asset loading",true,asset);return end
                if not ItemVisual or not ItemVisual.createLastStandItem then skip("visual import unavailable");return end
                local item=ItemVisual.createLastStandItem(value)
                if not item then skip("item unavailable");return end
                local bodyLocation=item:IsInventoryContainer() and item:canBeEquipped() or item:getBodyLocation()
                if not bodyLocation or tostring(bodyLocation)=="" then skip("no equipment slot");return end
                local location=tostring(bodyLocation)
                if locations[location] then return end
                local asset=item:getVisual():getClothingItem()
                if not asset then skip("missing clothing asset");return end
                if not asset:isReady() then skip("asset loading",true,asset);return end
                desc:setWornItem(bodyLocation,item)
                locations[location]=true
            end)
            if not restored then skip("reconstruction failed") end
        end
        return desc
    end)
    if not ok or not result then return nil, "Appearance unavailable: use thumbnail" end
    local report=table.concat(skipped,", ")
    if report~=P.lastSkipped then
        if report~="" then print("[SaveManager] Preview clothing: "..report) end
        P.lastSkipped=report
    end
    return result,nil,pending,pendingAssets
end

function P.widget(save, snapshot, loadedIDs, x, y, width, height, existing)
    local desc,reason,pending,pendingAssets
    if existing and existing.saveManagerSnapshot==snapshot and P.validate(save,snapshot,loadedIDs) then
        desc=existing.saveManagerDescriptor
    else desc,reason,pending,pendingAssets=P.descriptor(save,snapshot,loadedIDs) end
    if not desc then return nil, reason end
    if pending then return nil,"Appearance loading: use thumbnail",true,pendingAssets end
    local ok, widget = pcall(function()
        require "OptionScreens/CharacterCreationAvatar"
        -- UI3DModel registers an outfit listener with the engine. Reuse this
        -- component for the lifetime of the browser instead of allocating one
        -- listener/model for every selected save.
        local model = existing
        if not model then
            model = CharacterCreationAvatar:new(x, y, width, height)
            model:initialise(); model:instantiate()
            if SaveManagerDiagnostics then SaveManagerDiagnostics.count("widgetsCreated") end
            model.prerender=function(self,...)
                if SaveManagerDiagnostics then SaveManagerDiagnostics.count("avatarDraws") end
                ISPanelJoypad.prerender(self,...)
                local v=self.saveManagerViewport
                self:drawRectBorder(v.x-2,v.y-2,v.width+4,v.height+4,1,0.3,0.3,0.3)
                self:drawTextureScaled(self.avatarBackgroundTexture,v.x,v.y,v.width,v.height,1,0.4,0.4,0.4)
                self:setStencilRect(v.x,v.y,v.width,v.height)
            end
            local nativeRender=model.render
            model.render=function(self,...)
                -- The 3D child queues its draw before the parent's render hook.
                self:clearStencilRect()
                return nativeRender(self,...)
            end
            -- Keep the full fixed viewport available for mouse dragging, even
            -- while the character layer is partly or wholly off screen.
            model.onMouseDown=function(_,mx,my)
                return model.avatarPanel:onMouseDown(mx,my)
            end
            local nativeMouseDown=model.avatarPanel.onMouseDown
            model.avatarPanel.onMouseDown=function(self,mx,my)
                if SaveManagerPreviewMotion then SaveManagerPreviewMotion.cancelMotion(model) end
                return nativeMouseDown(self,mx,my)
            end
            -- CharacterCreationAvatar already frames its model viewport.
            -- Suppress the inherited panel frame so only that border remains.
            model.background = false
            -- Keep the native avatar renderer and camera over a fixed backdrop.
            local backdrop=getTexture and getTexture("media/ui/SaveManager/PreviewRoomSafehouse.png")
            if backdrop then model.avatarBackgroundTexture=backdrop end
            model:removeChild(model.animCombo)
            model.animCombo = nil
            model.joypadButtons={};model.joypadButtonsY={};model.allJoypadButtons={}
            model:setFacePreview(false)
            model.turnLeftButton:setTooltip("Turn character left (Q)")
            model.turnRightButton:setTooltip("Turn character right (E)")
        end
        P.resize(model,x,y,width,height)
        if model.saveManagerMotionFolder~=save.folder then
            model.avatarPanel:setDirection(IsoDirections.SE)
        end
        model.avatarPanel:setDoRandomExtAnimations(false)
        if model.saveManagerDescriptor~=desc then
            if SaveManagerDiagnostics then SaveManagerDiagnostics.count("submissions") end
            model:setSurvivorDesc(desc)
        end
        model.saveManagerDescriptor=desc
        model.saveManagerSnapshot=snapshot
        if SaveManagerPreviewMotion then SaveManagerPreviewMotion.apply(model,save) end
        return model
    end)
    if not ok then return nil, "Preview unavailable: use thumbnail" end
    return widget
end

function P.resize(model,x,y,width,height)
    model:setX(x); model:setY(y); model:setWidth(width); model:setHeight(height)
    for _, control in ipairs({model,model.avatarPanel,model.turnLeftButton,model.turnRightButton}) do
        control:setAnchorLeft(true);control:setAnchorTop(true)
        control:setAnchorRight(false);control:setAnchorBottom(false)
    end
    local h=math.max(100,height-4)
    local w=width-4
    model.saveManagerViewport={x=(width-w)/2,y=2,width=w,height=h}
    model.avatarPanel:setX((width-w)/2);model.avatarPanel:setY(2)
    model.avatarPanel:setWidth(w);model.avatarPanel:setHeight(h)
    local button=math.max(28,getTextManager():getFontHeight(UIFont.Small)+8)
    for i, control in ipairs({model.turnLeftButton,model.turnRightButton}) do
        control:setX((width-w)/2+(i==1 and 0 or w-button))
        control:setY(h+2-button);control:setWidth(button);control:setHeight(button)
    end
    if SaveManagerPreviewMotion then SaveManagerPreviewMotion.position(model) end
end

return P

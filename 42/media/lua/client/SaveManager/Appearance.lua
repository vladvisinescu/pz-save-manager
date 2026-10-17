-- Native appearance snapshots. Never loads a saved player or a world.
local P = {}
SaveManagerAppearance = P

local function supportedVisual(value)
    return type(value)=="string" and #value<=4096 and value:match("^version=1;type=[%w_]+%.[%w_]+;")
end

function P.capture(player, folder, loadedIDs)
    local ok, result = pcall(function()
        if not player or type(folder) ~= "string" or folder == "" then return nil end
        if player:isDead() then return nil end
        local descriptor = player:getDescriptor()
        local snapshot = {
            version = 1, folder = folder,
            forename = descriptor:getForename(), surname = descriptor:getSurname(),
            female = descriptor:isFemale(), human = player:getHumanVisual():getLastStandString(),
            clothing = {}, mods = {},
        }
        for i, id in ipairs(loadedIDs or {}) do snapshot.mods[i] = id end
        local visuals = ItemVisuals.new()
        player:getItemVisuals(visuals)
        for i = 0, visuals:size() - 1 do
            local valid,value = pcall(function() return visuals:get(i):getLastStandString() end)
            if valid and supportedVisual(value) and #snapshot.clothing<64 then
                snapshot.clothing[#snapshot.clothing + 1] = value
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
    local valid, reason = P.validate(save, snapshot, loadedIDs)
    if not valid then return nil, reason end
    local ok, result = pcall(function()
        -- Avoid registering a survivor in the world's descriptor map.
        local desc = SurvivorDesc.new(false)
        desc:setForename(snapshot.forename); desc:setSurname(snapshot.surname)
        desc:setFemale(snapshot.female)
        if not desc:getHumanVisual():loadLastStandString(snapshot.human) then return nil end
        local locations={}
        for _, value in ipairs(snapshot.clothing) do
            -- Item factories resolve installed scripts; missing, unsupported or
            -- not-ready visuals never get attached to the preview descriptor.
            pcall(function()
                if not supportedVisual(value) then return end
                local fullType=value:match(";type=([%w_]+%.[%w_]+);")
                if not getScriptManager():FindItem(fullType) then return end
                local item=ItemVisual.createLastStandItem(value)
                if not item or not item:getBodyLocation() then return end
                local location=tostring(item:getBodyLocation())
                if locations[location] then return end
                local asset=item:getVisual():getClothingItem()
                if not asset or not asset:isReady() then return end
                desc:setWornItem(item:getBodyLocation(),item)
                locations[location]=true
            end)
        end
        return desc
    end)
    if not ok or not result then return nil, "Appearance unavailable: use thumbnail" end
    return result
end

function P.widget(save, snapshot, loadedIDs, x, y, width, height, existing)
    local desc, reason = P.descriptor(save, snapshot, loadedIDs)
    if not desc then return nil, reason end
    local ok, widget = pcall(function()
        require "OptionScreens/CharacterCreationAvatar"
        -- UI3DModel registers an outfit listener with the engine. Reuse this
        -- component for the lifetime of the browser instead of allocating one
        -- listener/model for every selected save.
        local model = existing
        if not model then
            model = CharacterCreationAvatar:new(x, y, width, height)
            model:initialise(); model:instantiate()
            -- CharacterCreationAvatar already frames its model viewport.
            -- Suppress the inherited panel frame so only that border remains.
            model.background = false
            model:removeChild(model.animCombo)
            model.animCombo = nil
            model.joypadButtons={};model.joypadButtonsY={};model.allJoypadButtons={}
            model:setFacePreview(false)
            model.turnLeftButton:setTooltip("Turn character left (Q)")
            model.turnRightButton:setTooltip("Turn character right (E)")
        end
        P.resize(model,x,y,width,height)
        model.avatarPanel:setDirection(IsoDirections.S)
        model.avatarPanel:setDoRandomExtAnimations(false)
        model:setSurvivorDesc(desc)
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
    model.avatarPanel:setX((width-w)/2);model.avatarPanel:setY(2)
    model.avatarPanel:setWidth(w);model.avatarPanel:setHeight(h)
    local button=math.max(28,getTextManager():getFontHeight(UIFont.Small)+8)
    for i, control in ipairs({model.turnLeftButton,model.turnRightButton}) do
        control:setX((width-w)/2+(i==1 and 0 or w-button))
        control:setY(h+2-button);control:setWidth(button);control:setHeight(button)
    end
end

return P

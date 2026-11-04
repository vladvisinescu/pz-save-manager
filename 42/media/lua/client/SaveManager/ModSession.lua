require "OptionScreens/ModSelector/ModSelectorModel"
require "SaveManager/NewMods"

SaveManagerModSession = {}
local S = SaveManagerModSession
local function newSession(folder, view, source, globalMode)
    local session = {folder=folder,globalMode=globalMode}
    local prefix=globalMode and "PZSaveManagerGlobal" or "PZSaveManager"
    session.working = ActiveMods.getById(prefix.."Edit")
    session.working:copyFrom(source)
    session.original = ActiveMods.getById(prefix.."Original")
    session.original:copyFrom(session.working)
    session.model = ModSelector.Model:new(view)
    session.model.getActiveMods = function() return session.working end
    local loaded, err = pcall(session.model.reloadMods, session.model)
    if not loaded then return nil, tostring(err) end
    local arrivals,trackingError=SaveManagerNewMods.observe(session.model.mods)
    session.newMods=arrivals and arrivals.recent or {}
    session.newModsPopup=arrivals and arrivals.popup
    session.trackingError=trackingError
    return setmetatable(session, {__index=S})
end
function S.new(folder, view)
    local ok, info = pcall(getSaveInfo, folder)
    if not ok or type(info) ~= "table" then return nil, "Save metadata could not be read" end
    return newSession(folder,view,info.activeMods or ActiveMods.getById("default"),false)
end
function S.newGlobal(view)
    return newSession(nil,view,ActiveMods.getById("default"),true)
end
function S:rows(query, filter)
    local rows, found = {}, {}
    query = string.lower(query or "")
    -- Keep the save's initial mods and any additions visible for this draft,
    -- even after they are disabled or removed from the working configuration.
    self.saveMods = self.saveMods or {}
    for _, activeMods in ipairs({self.original, self.working}) do
        local ids = activeMods:getMods()
        for i=0,ids:size()-1 do self.saveMods[ids:get(i)] = true end
    end
    local function add(id, data)
        found[id] = true
        local active = self.working:isModActive(id)
        local saved = self.original:isModActive(id)
        local available = data and data.isAvailable or false
        local name = data and data.name or id
        if filter == 1 and not self.saveMods[id] then return end
        if filter == 3 and available and not (data and data.isIncompatible) then return end
        if filter == 4 and active == saved then return end
        local isNew=data~=nil and self.newMods and self.newMods[id] or false
        if filter == 5 and not isNew then return end
        if not string.find(string.lower(name .. " " .. id), query, 1, true) then return end
        rows[#rows+1] = {id=id, name=name, active=active, available=available, saved=saved, changed=active~=saved, isNew=isNew, data=data}
    end
    for id, data in pairs(self.model.mods) do add(id, data) end
    for id in pairs(self.saveMods) do if not found[id] then add(id, nil) end end
    table.sort(rows, function(a,b)
        if filter == 4 and a.active ~= b.active then return a.active end
        if a.saved ~= b.saved then return a.saved end
        if a.available ~= b.available then return not a.available end
        local an, bn = string.lower(a.name), string.lower(b.name)
        if an ~= bn then return an < bn end
        return a.id < b.id
    end)
    return rows
end
function S:invalidateChanges()
    self.changeCounts = nil
end
function S:toggle(row)
    if not row then return end
    self:invalidateChanges()
    if not row.data then
        -- The native dependency graph also tracks requirements absent from disk.
        local requirement = self.model.requirements and self.model.requirements[row.id]
        for id in pairs(requirement and requirement.neededFor or {}) do
            local data = self.model.mods[id]
            if data then self.model:forceActivateMods(data.modInfo, false) end
        end
        self.working:setModActive(row.id, false)
        self.model:refreshMods()
    elseif row.active or (row.available and not row.data.isIncompatible) then
        self.model:forceActivateMods(row.data.modInfo, not row.active)
    end
    -- Dependency callbacks may inspect intermediate counts during a toggle.
    self:invalidateChanges()
end
function S:changes()
    if self.changeCounts then return self.changeCounts[1],self.changeCounts[2] end
    local added, removed = 0, 0
    local original, working = {}, {}
    local a,b = self.working:getMods(), self.original:getMods()
    self.orderChanged=self.globalMode and a:size()~=b:size() or false
    for i=0,b:size()-1 do original[b:get(i)]=true end
    for i=0,a:size()-1 do
        local id=a:get(i)
        if self.globalMode and not self.orderChanged and b:get(i)~=id then self.orderChanged=true end
        working[id]=true
        if not original[id] then added=added+1 end
    end
    for id in pairs(original) do if not working[id] then removed=removed+1 end end
    self.changeCounts={added,removed}
    return added,removed
end
function S:hasChanges()
    local added,removed=self:changes()
    return added+removed>0 or self.orderChanged==true
end
function S:presetIDs()
    local ids, mods = {}, self.working:getMods()
    for i=0,mods:size()-1 do ids[#ids+1]=mods:get(i) end
    return ids
end
function S:loadPreset(ids)
    local snapshot=ActiveMods.getById("PZSaveManagerPresetSnapshot")
    local copied, err=pcall(snapshot.copyFrom,snapshot,self.working)
    if not copied then return false,tostring(err) end
    self.batching=true
    local missing, blocked=0,0
    local ok, failure=pcall(function()
        self.working:getMods():clear()
        self.model:refreshMods()
        local requested, visiting={},{}
        for _,id in ipairs(ids) do requested[id]=true end
        local ordered={}
        for id in pairs(requested) do ordered[#ordered+1]=id end
        table.sort(ordered)
        -- Establish a deterministic order, including requirements before users.
        local function enable(id)
            if visiting[id] then return end
            visiting[id]=true
            local data=self.model.mods[id]
            if not data then
                if requested[id] then self.working:setModActive(id,true);missing=missing+1 end
                return
            end
            if not data.isAvailable or data.isIncompatible then return end
            local requirements={}
            for required in pairs(data.requireMods or {}) do requirements[#requirements+1]=required end
            table.sort(requirements)
            for _,required in ipairs(requirements) do enable(required) end
            self.model:forceActivateMods(data.modInfo,true)
        end
        for _,id in ipairs(ordered) do enable(id) end
        -- Native activation can enable a parent before discovering that one of
        -- its requirements conflicts with another enabled mod. Remove those
        -- incomplete chains; cycles with every member active remain intact.
        local installed={}
        for id in pairs(self.model.mods) do installed[#installed+1]=id end
        table.sort(installed)
        local repaired=true
        while repaired do
            repaired=false
            for _,id in ipairs(installed) do
                local data=self.model.mods[id]
                if self.working:isModActive(id) then
                    for required in pairs(data.requireMods or {}) do
                        if not self.working:isModActive(required) then
                            self.model:forceActivateMods(data.modInfo,false)
                            repaired=true
                            break
                        end
                    end
                end
            end
        end
        for _,id in ipairs(ordered) do
            if not self.working:isModActive(id) then blocked=blocked+1 end
        end
    end)
    if ok then
        ok,failure=pcall(self.model.refreshMods,self.model)
    end
    if not ok then
        local restored, restoreError=pcall(self.working.copyFrom,self.working,snapshot)
        if not restored then failure=tostring(failure).."; could not restore draft: "..tostring(restoreError) end
    end
    self.batching=nil
    self:invalidateChanges()
    local refreshed, refreshError=pcall(self.model.refreshMods,self.model)
    if not ok then return false,tostring(failure) end
    if not refreshed then
        local restored, restoreError=pcall(self.working.copyFrom,self.working,snapshot)
        self:invalidateChanges()
        pcall(self.model.refreshMods,self.model)
        return false,tostring(refreshError)..(restored and "" or "; could not restore draft: "..tostring(restoreError))
    end
    self.saveMods=self.saveMods or {}
    for _,id in ipairs(ids) do self.saveMods[id]=true end
    return true,missing,blocked
end
function S:apply()
    if self.globalMode then return self:applyGlobal() end
    -- The native writer reads currentGame. Borrow it only for this synchronous write.
    local current = ActiveMods.getById("currentGame")
    local snapshot = ActiveMods.getById("PZSaveManagerCurrentSnapshot")
    local copied, copyError = pcall(snapshot.copyFrom, snapshot, current)
    if not copied then return false, tostring(copyError) end
    local ok, result = pcall(function()
        -- This editor changes mod enablement, not map priority. Native
        -- checkMissingMaps() prunes unavailable directories or clears the
        -- order when no conflicts remain, losing saved preferences.
        current:copyFrom(self.working)
        return manipulateSavefile(self.folder, "WriteModsDotTxt")
    end)
    local restored, restoreError = pcall(current.copyFrom, current, snapshot)
    if not restored then return false, "Could not restore current mods: " .. tostring(restoreError) end
    if not ok then return false, tostring(result) end
    if result == false then return false, "The game could not write this save's mod list" end
    return true
end
function S:applyGlobal()
    local defaults,current=ActiveMods.getById("default"),ActiveMods.getById("currentGame")
    local beforeDefault=ActiveMods.getById("PZSaveManagerGlobalDefaultSnapshot")
    local beforeCurrent=ActiveMods.getById("PZSaveManagerGlobalCurrentSnapshot")
    local candidate=ActiveMods.getById("PZSaveManagerGlobalCandidate")
    local copied,err=pcall(function()
        beforeDefault:copyFrom(defaults);beforeCurrent:copyFrom(current)
        candidate:copyFrom(self.working)
        -- Match vanilla global cleanup without pruning a per-save draft.
        candidate:checkMissingMods();candidate:checkMissingMaps()
    end)
    if not copied then return false,tostring(err) end
    local reset
    local ok,result=pcall(function()
        reset=self.model.ModsEnabled~=getCore():getOptionModsEnabled() or ActiveMods.requiresResetLua(candidate)
        defaults:copyFrom(candidate)
        current:copyFrom(defaults)
        return saveModsFile()
    end)
    if not ok or result==false then
        local restored,restoreError=pcall(function()
            defaults:copyFrom(beforeDefault);current:copyFrom(beforeCurrent)
        end)
        return false,(ok and "The game could not save default mods" or tostring(result))
            ..(restored and "" or "; could not restore current settings: "..tostring(restoreError))
    end
    return true,nil,reset
end

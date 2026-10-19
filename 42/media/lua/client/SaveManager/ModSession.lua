require "OptionScreens/ModSelector/ModSelectorModel"

SaveManagerModSession = {}
local S = SaveManagerModSession
function S.new(folder, view)
    local session = {folder=folder}
    local ok, info = pcall(getSaveInfo, folder)
    if not ok or type(info) ~= "table" then return nil, "Save metadata could not be read" end
    session.working = ActiveMods.getById("PZSaveManagerEdit")
    session.working:copyFrom(info.activeMods or ActiveMods.getById("default"))
    session.original = ActiveMods.getById("PZSaveManagerOriginal")
    session.original:copyFrom(session.working)
    session.model = ModSelector.Model:new(view)
    session.model.getActiveMods = function() return session.working end
    local loaded, err = pcall(session.model.reloadMods, session.model)
    if not loaded then return nil, tostring(err) end
    return setmetatable(session, {__index=S})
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
        if not string.find(string.lower(name .. " " .. id), query, 1, true) then return end
        rows[#rows+1] = {id=id, name=name, active=active, available=available, saved=saved, changed=active~=saved, data=data}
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
    for i=0,b:size()-1 do original[b:get(i)]=true end
    for i=0,a:size()-1 do
        local id=a:get(i)
        working[id]=true
        if not original[id] then added=added+1 end
    end
    for id in pairs(original) do if not working[id] then removed=removed+1 end end
    self.changeCounts={added,removed}
    return added,removed
end
function S:apply()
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

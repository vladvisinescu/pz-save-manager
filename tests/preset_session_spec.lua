local realRequire=require
require=function() end
ModSelector={Model={}}
dofile('42/media/lua/client/SaveManager/ModSession.lua')
require=realRequire
local function active(ids,maps)
    local a={ids=ids or {},maps=maps or {}}
    function a:getMods()
        return {size=function() return #self.ids end,get=function(_,i) return self.ids[i+1] end,
            clear=function() self.ids={} end}
    end
    function a:isModActive(id) for _,v in ipairs(self.ids) do if v==id then return true end end return false end
    function a:setModActive(id,value)
        for i=#self.ids,1,-1 do if self.ids[i]==id then table.remove(self.ids,i) end end
        if value then self.ids[#self.ids+1]=id end
    end
    function a:copyFrom(other)
        self.ids={};self.maps={}
        for _,id in ipairs(other.ids) do self.ids[#self.ids+1]=id end
        for _,id in ipairs(other.maps) do self.maps[#self.maps+1]=id end
    end
    return a
end
local global=active({'global'},{'GlobalMap'})
local snapshot=active()
ActiveMods={getById=function(id)
    assert(id=='PZSaveManagerPresetSnapshot' or id=='currentGame' or id=='PZSaveManagerCurrentSnapshot')
    return id=='currentGame' and global or snapshot
end}
local S=SaveManagerModSession
local session=setmetatable({folder='Sandbox/Test',working=active({'old','previous-missing'},{'SavedMap','MissingMap'}),
    original=active({'old','previous-missing'},{'SavedMap','MissingMap'})},{__index=S})
local model={mods={}}
session.model=model
for _,id in ipairs({'old','dependent','requirement','conflictA','conflictB','unavailable','zDependent','cycleA','cycleB'}) do
    model.mods[id]={name=id,isAvailable=id~='unavailable',requireMods={},modInfo={id=id}}
end
model.mods.dependent.requireMods={requirement=true}
model.mods.zDependent.requireMods={conflictB=true}
model.mods.cycleA.requireMods={cycleB=true}
model.mods.cycleB.requireMods={cycleA=true}
local batches,refreshes=0,0
function model:refreshMods()
    refreshes=refreshes+1
    if session.batching then batches=batches+1 end
    for id,data in pairs(self.mods) do
        data.isActive=session.working:isModActive(id)
        data.isIncompatible=(id=='conflictA' and session.working:isModActive('conflictB'))
            or (id=='conflictB' and session.working:isModActive('conflictA'))
    end
end
function model:forceActivateMods(info,value)
    if session.working:isModActive(info.id)==value then return end
    local data=self.mods[info.id]
    if not value then
        session.working:setModActive(info.id,false)
    elseif data.isAvailable and not data.isIncompatible then
        session.working:setModActive(info.id,true)
        for required in pairs(data.requireMods) do self:forceActivateMods(self.mods[required].modInfo,true) end
    end
    self:refreshMods()
end
model:refreshMods()
assert(session:changes()==0)
local ok,missing,blocked=session:loadPreset({'dependent','missing','unavailable','conflictB','conflictA','dependent'})
assert(ok and missing==1 and blocked==2)
assert(table.concat(session:presetIDs(),',')=='conflictA,requirement,dependent,missing')
assert(table.concat(session.working.maps,',')=='SavedMap,MissingMap')
assert(table.concat(session.original.ids,',')=='old,previous-missing')
assert(table.concat(global.ids,',')=='global' and global.maps[1]=='GlobalMap')
assert(not session.batching and batches>0 and refreshes>batches)
local added,removed=session:changes();assert(added==4 and removed==2)
local rows=session:rows('',1)
local found={};for _,row in ipairs(rows) do found[row.id]=row end
assert(found.missing.active and not found.missing.available)
assert(found.unavailable and not found.unavailable.active)
assert(found.conflictB and not found.conflictB.active)
assert(found.old and not found.old.active)
-- Different input order yields the same enabled set and dependency order.
assert(session:loadPreset({'conflictB','unavailable','missing','dependent','conflictA'}))
assert(table.concat(session:presetIDs(),',')=='conflictA,requirement,dependent,missing')
local toggler=model.forceActivateMods
model.forceActivateMods=function() error('activation failed') end
local prior=table.concat(session:presetIDs(),',')
ok,missing=session:loadPreset({'old'})
assert(not ok and missing:find('activation failed'))
assert(table.concat(session:presetIDs(),',')==prior and not session.batching)
assert(table.concat(session.working.maps,',')=='SavedMap,MissingMap')
model.forceActivateMods=toggler
local refresh=model.refreshMods
local fail=true
model.refreshMods=function(self)
    if fail then fail=false;error('refresh failed') end
    refresh(self)
end
assert(not session:loadPreset({'old'}))
assert(table.concat(session:presetIDs(),',')==prior)
model.refreshMods=refresh
ok,missing,blocked=session:loadPreset({'conflictA','zDependent'})
assert(ok and blocked==1 and not session.working:isModActive('zDependent'),
    'A parent must not stay enabled when a required mod conflicts with the preset')
assert(session.working:isModActive('conflictA') and not session.working:isModActive('conflictB'))
ok,missing,blocked=session:loadPreset({'cycleA'})
assert(ok and blocked==0 and session.working:isModActive('cycleA') and session.working:isModActive('cycleB'))
-- An empty preset clears IDs, preserving map preferences and the original.
assert(session:loadPreset({}))
added,removed=session:changes();assert(added==0 and removed==2)
assert(#session:presetIDs()==0 and #session.working.maps==2)
assert(session:loadPreset({'dependent','missing'}))
local writes=0
manipulateSavefile=function(folder,action)
    writes=writes+1
    assert(folder=='Sandbox/Test' and action=='WriteModsDotTxt')
    assert(global:isModActive('dependent') and global:isModActive('requirement') and global:isModActive('missing'))
    assert(table.concat(global.maps,',')=='SavedMap,MissingMap')
end
assert(writes==0 and session:apply() and writes==1)
assert(global:isModActive('global') and global.maps[1]=='GlobalMap')
print('Preset draft replacement, dependencies, missing IDs, rollback and isolated Apply checks passed')

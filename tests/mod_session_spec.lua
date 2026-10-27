local realRequire=require
require=function() end
ModSelector={Model={}}
SaveManagerNewMods={observe=function() return {recent={},popup=false} end}
dofile('42/media/lua/client/SaveManager/ModSession.lua')
require=realRequire
local nativeReads,nativeMembershipCalls=0,0
local function active(values, maps)
    local o={ids=values or {},maps=maps or {}}
    function o:isModActive(id) nativeMembershipCalls=nativeMembershipCalls+1;for _,v in ipairs(self.ids) do if v==id then return true end end return false end
    function o:getMods() nativeReads=nativeReads+1;return {size=function() return #self.ids end,get=function(_,i) nativeReads=nativeReads+1;return self.ids[i+1] end} end
    function o:copyFrom(other)
        self.ids={};for _,id in ipairs(other.ids) do self.ids[#self.ids+1]=id end
        self.maps={};for _,map in ipairs(other.maps) do self.maps[#self.maps+1]=map end
    end
    function o:setModActive(id,enabled)
        for i=#self.ids,1,-1 do if self.ids[i]==id then table.remove(self.ids,i) end end
        if enabled then self.ids[#self.ids+1]=id end
    end
    -- Native cleanup clears the priority list when no conflicts remain.
    function o:checkMissingMaps() self.maps={} end
    return o
end
local current=active({'global'},{'GlobalPriority'})
local snapshot=active()
ActiveMods={getById=function(id) return id=='currentGame' and current or snapshot end}
local S=SaveManagerModSession
local counted=setmetatable({working=active({'kept','added'}),original=active({'kept','removed'})},{__index=S})
local membershipBefore=nativeMembershipCalls
local plus,minus=counted:changes()
assert(plus==1 and minus==1 and nativeMembershipCalls==membershipBefore,
    'Change counts must compare list snapshots without repeated native membership searches')
local readsBefore=nativeReads
for i=1,120 do
    plus,minus=counted:changes()
    assert(plus==1 and minus==1)
end
assert(nativeReads==readsBefore, 'Repeated draw-frame count requests must do no native mod-list reads')
local session=setmetatable({folder='Sandbox/Test',working=active({'present','missing'},{'TemporarilyMissingMap','PresentMap'}),original=active({'present','missing'},{'TemporarilyMissingMap','PresentMap'}),model={mods={present={name='Present',isAvailable=true,isIncompatible=false}},refreshMods=function() end}}, {__index=S})
local rows=session:rows('',1)
assert(#rows==2 and rows[1].id=='missing')
assert(#session:rows('[',2)==0)
session:toggle(rows[1])
assert(not session.working:isModActive('missing'))
local removedRows=session:rows('missing',1)
assert(#removedRows==1 and not removedRows[1].active, 'Removed missing IDs must remain visible in the draft')
local pending=session:rows('',4)
assert(#pending==1 and pending[1].id=='missing' and pending[1].changed and not pending[1].active)
local added,removed=session:changes();assert(added==0 and removed==1)
assert(current:isModActive('global'), 'Draft must not alter global/current mods')
local calls=0
manipulateSavefile=function(folder,action)
    calls=calls+1;assert(folder=='Sandbox/Test' and action=='WriteModsDotTxt')
    assert(current:isModActive('present') and not current:isModActive('global'))
    assert(table.concat(current.maps,',')=='TemporarilyMissingMap,PresentMap',
        'Applying unrelated mod changes must write the saved map priorities unchanged')
end
assert(session:apply())
assert(calls==1 and current:isModActive('global') and not current:isModActive('present'))
assert(table.concat(current.maps,',')=='GlobalPriority', 'Successful Apply must restore the global map order')
assert(table.concat(session.working.maps,',')=='TemporarilyMissingMap,PresentMap',
    'Apply must not mutate the draft map order')
manipulateSavefile=function() error('simulated failure') end
assert(not session:apply())
assert(current:isModActive('global'), 'Current mods must be restored on failure')
manipulateSavefile=function() return false end
local ok,err=session:apply()
assert(not ok and err:find('could not write'))
assert(current:isModActive('global'))
assert(table.concat(current.maps,',')=='GlobalPriority'
    and table.concat(session.working.maps,',')=='TemporarilyMissingMap,PresentMap',
    'Failed writes must preserve both global and draft map priorities')
local copyFrom=current.copyFrom
current.copyFrom=function(self,other)
    copyFrom(self,other)
    if other==session.working then error('copy failed after mutation') end
end
ok,err=session:apply()
assert(not ok and err:find('copy failed after mutation'))
assert(current:isModActive('global'), 'Partial copies must also be restored')
current.copyFrom=copyFrom

-- Removing a missing requirement disables installed dependents as well.
session.working=active({'missing','dependent'})
session.original=active({'missing','dependent'})
session.model.mods.dependent={name='Dependent',modInfo={id='dependent'},isAvailable=false}
session.model.requirements={missing={neededFor={dependent=true}}}
local disabled={}
session.model.forceActivateMods=function(_,info,enabled)
    assert(not enabled)
    disabled[#disabled+1]=info.id
    session.working:setModActive(info.id,false)
end
session:toggle({id='missing'})
assert(#disabled==1 and disabled[1]=='dependent')
assert(not session.working:isModActive('dependent') and not session.working:isModActive('missing'))
added,removed=session:changes()
assert(added==0 and removed==2, 'Toggling must invalidate counts, including removed dependents')

-- Opening a draft validates the save and never aliases the saved/default set.
local sets={default=active({'default'}),PZSaveManagerEdit=active(),PZSaveManagerOriginal=active()}
ActiveMods.getById=function(id) return sets[id] end
local saved=active({'saved'})
getSaveInfo=function() return {activeMods=saved} end
ModSelector.Model.new=function()
    return {reloadMods=function() end}
end
local draft=assert(S.new('Sandbox/Draft',{}))
draft.working:setModActive('saved',false)
assert(saved:isModActive('saved') and draft.original:isModActive('saved'))
getSaveInfo=function() return nil end
assert(S.new('Sandbox/Empty',{})==nil)
getSaveInfo=function() error('save disappeared') end
assert(S.new('Sandbox/Gone',{})==nil)
getSaveInfo=function() return {activeMods=saved} end
ModSelector.Model.new=function() return {reloadMods=function() error('mod scan failed') end} end
local failed,message=S.new('Sandbox/Draft',{})
assert(failed==nil and message:find('mod scan failed'))

-- Exercise actual editor refresh/toggle handlers and native-style callbacks.
require=function() end
ISPanelJoypad={derive=function() return {} end}
dofile('42/media/lua/client/SaveManager/UI.lua')
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
local list={items={},selected=1}
function list:clear() self.items={};self.selected=1 end
function list:addItem(id,row) self.items[#self.items+1]={text=id,item=row} end
function list:ensureVisible() end
local query=''
local editor=setmetatable({list=list,filter=1,search={getText=function() return '' end,getInternalText=function() return query end},filterButton={}}, {__index=SaveManagerModScreen})
local model={mods={
    alpha={name='Zulu',isAvailable=true,modInfo={id='alpha'}},
    beta={name='Alpha',isAvailable=true,modInfo={id='beta'}},
    gamma={name='Gamma',isAvailable=true,modInfo={id='gamma'}},
}}
local editable=setmetatable({working=active({'alpha','beta'}),original=active({'alpha','beta'}),model=model}, {__index=S})
editor.session=editable
assert(#editable:rows('',4)==0, 'A fresh draft must have no pending changes')
model.forceActivateMods=function(_,info,enabled)
    editable.working:setModActive(info.id,enabled)
    if info.id=='alpha' then editable.working:setModActive('beta',enabled) end
    model.mods[info.id].isIncompatible=false
    editor:updateView()
end
editor:refresh();list.selected=2
assert(#list.items==2 and list.items[1].item.id=='beta' and list.items[2].item.id=='alpha')
editor:toggle()
assert(#list.items==2 and list.selected==2 and list.items[2].item.id=='alpha')
assert(not list.items[1].item.active and not list.items[2].item.active, 'Dependent state must update without dropping or rearranging rows')
pending=editable:rows('',4)
assert(#pending==2 and not pending[1].active and not pending[2].active, 'Review must include automatically disabled dependents')
editor:toggle()
assert(list.items[1].item.active and list.items[2].item.active, 'Disabled installed mods must be enabled again from the same row')
assert(#editable:rows('',4)==0, 'Undoing the change must remove it from the pending diff')
editor.filter=2;editor:refresh();list.selected=3
assert(list.items[3].item.id=='gamma')
editor:toggle();editor:toggle()
assert(list.selected==3 and list.items[3].item.id=='gamma' and not list.items[3].item.active)
editor.filter=1;query='gamma';editor:refresh()
assert(#list.items==1 and list.items[1].item.id=='gamma' and not list.items[1].item.active, 'Draft additions must remain visible after disabling and searching')
query='';editor.filter=3;model.mods.alpha.isIncompatible=true;editor:refresh()
assert(#list.items==1 and list.items[1].item.id=='alpha')
editor:toggle()
assert(#list.items==1 and list.items[1].item.id=='alpha' and not list.items[1].item.active, 'Even Problems rows must remain in place while toggling')
editor:toggle()
assert(list.items[1].item.active)

-- Review ignores an old search, shows the full net diff, and does not write.
editor.search.unfocus=function() end
editor.search.setText=function(_,value) query=value end
model.mods.delta={name='Dependency',isAvailable=true,modInfo={id='delta'}}
model.forceActivateMods=function(_,info,enabled)
    editable.working:setModActive(info.id,enabled)
    if info.id=='gamma' then editable.working:setModActive('delta',enabled) end
    editor:updateView()
end
editable.working:setModActive('alpha',false)
editable.working:setModActive('gamma',true)
query='does not match anything'
editor:review()
assert(query=='' and editor.filter==4 and editor.filterButton.selected==4 and list.showChanges)
assert(#list.items==2 and list.items[1].item.id=='gamma' and list.items[1].item.active)
assert(list.items[2].item.id=='alpha' and not list.items[2].item.active)
list.selected=1
editor:toggle()
assert(list.items[1].item.id=='gamma' and not list.items[1].item.changed, 'Reverting a review row must retain its position')
editor:toggle()
assert(list.items[1].item.id=='gamma' and list.selected==1)
assert(#list.items==3 and list.items[3].item.id=='delta' and list.items[3].item.changed, 'New dependency changes must appear in review without moving existing rows')
added,removed=editable:changes();assert(added==2 and removed==1)
assert(#editable:rows('gAmMa',4)==1)
editor:review()
assert(#list.items==3 and list.items[1].item.id=='delta' and list.items[3].item.id=='alpha')
list.selected=2;editor:toggle()
editable.working:setModActive('alpha',true);editor:updateView()
assert(#editable:rows('',4)==0)
for _,item in ipairs(list.items) do assert(not item.item.changed) end
editor:review();assert(#list.items==0)
assert(calls==1, 'Reviewing and toggling must not write to disk')
-- Native callbacks can update the draft outside the editor's toggle handler.
editable.working:setModActive('alpha',false);editor:updateView()
added,removed=editable:changes()
assert(added==0 and removed==1, 'Native model callbacks must invalidate cached counts')
editable.working:setModActive('alpha',true);editor:updateView()
added,removed=editable:changes()
assert(added==0 and removed==0, 'Reverting native model changes must restore zero counts')
-- An empty selection must not retain the previous mod's actions or poster.
ISPanelJoypad.prerender=function() end
SaveManagerUI.clipped=function() end
require=function() end
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
setmetatable(editor,{__index=SaveManagerModScreen})
local function button()
    return {setVisible=function(self,value) self.visible=value end,
        setEnable=function(self,value) self.enabled=value end,
        setTitle=function() end,setTooltip=function() end}
end
editor.toggleButton=button();editor.workshopButton=button()
editor.applyButton=button();editor.reviewButton=button()
isSteamOverlayEnabled=function() return false end
UIFont={Large=1,Small=2}
editor.width=1080;editor.height=680
for _,mod in pairs(model.mods) do mod.modInfo.getWorkshopID=function() return nil end end
editor.filter=2;query='';editor:refresh()
editor:prerender()
assert(editor.toggleButton.visible and editor.workshopButton.visible)
editor.imageID='old';editor.image={}
query='no matching mod';editor:refresh();editor:prerender()
assert(not editor.toggleButton.visible and not editor.workshopButton.visible)
assert(not editor.toggleButton.enabled and not editor.workshopButton.enabled)
assert(editor.imageID==nil and editor.image==nil)
query='';editor:refresh();editor:prerender()
assert(editor.toggleButton.visible and editor.workshopButton.visible, 'Selecting a mod again must restore its actions')
editor.session=nil;editor:prerender()
assert(not editor.toggleButton.visible and not editor.workshopButton.visible)
print('Save-specific mod draft/apply checks passed')

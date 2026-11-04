local realRequire=require
require=function() end
ModSelector={Model={}}
SaveManagerNewMods={observe=function() return {recent={},popup=false} end}
dofile('42/media/lua/client/SaveManager/ModSession.lua')
ISPanelJoypad={derive=function() return {} end}
SaveManagerUI={}
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
local S,P=SaveManagerModSession,SaveManagerModScreen
local reads=0
local function active(ids,maps)
    local a={ids=ids or {},maps=maps or {}}
    function a:getMods()
        reads=reads+1
        return {size=function() return #self.ids end,get=function(_,i) reads=reads+1;return self.ids[i+1] end,
            clear=function() self.ids={} end}
    end
    function a:isModActive(id) for _,v in ipairs(self.ids) do if v==id then return true end end return false end
    function a:setModActive(id,on)
        for i=#self.ids,1,-1 do if self.ids[i]==id then table.remove(self.ids,i) end end
        if on then self.ids[#self.ids+1]=id end
    end
    function a:copyFrom(other)
        self.ids={};self.maps={}
        for _,id in ipairs(other.ids) do self.ids[#self.ids+1]=id end
        for _,id in ipairs(other.maps) do self.maps[#self.maps+1]=id end
    end
    function a:checkMissingMods() self:setModActive('missing',false) end
    function a:checkMissingMaps() self.maps={} end
    return a
end
local sets={default=active({'PZSaveManager','alpha'},{'MapPriority'}),currentGame=active({'loaded'},{'LoadedMap'})}
local optionEnabled,needsReset=true,true
ActiveMods={getById=function(id) sets[id]=sets[id] or active();return sets[id] end,
    requiresResetLua=function(candidate) assert(candidate~=sets.default);return needsReset end}
getCore=function() return {getOptionModsEnabled=function() return optionEnabled end} end
getSaveInfo=function() error('Global editor must work without any saves') end
manipulateSavefile=function() error('Global Apply must never write a save') end
function ModSelector.Model:new(view)
    return {mods={alpha={name='Alpha',isAvailable=true}},ModsEnabled=true,
        reloadMods=function(self) assert(self:getActiveMods()~=sets.default) end}
end
local session=assert(S.newGlobal({}))
assert(session.globalMode and not session.folder)
assert(session.working~=sets.default and session.original~=session.working)
session.working:setModActive('beta',true);session:invalidateChanges()
assert(not sets.default:isModActive('beta') and sets.currentGame:isModActive('loaded'))
local plus,minus=session:changes();assert(plus==1 and minus==0 and session:hasChanges())
local before=reads
for i=1,120 do assert(session:hasChanges()) end
assert(reads==before,'Draw-frame dirty checks must reuse the mod-list snapshot')
local writes,disk=0,nil
saveModsFile=function()
    writes=writes+1;disk=table.concat(sets.default.ids,',')
    assert(table.concat(sets.currentGame.ids,',')==disk)
end
local ok,err,reset=session:apply()
assert(ok and not err and reset and writes==1 and disk=='PZSaveManager,alpha,beta')
assert(#sets.default.maps==0 and #sets.currentGame.maps==0)
assert(session.working.maps[1]=='MapPriority','Native global cleanup must not mutate the draft')
assert(not session.original:isModActive('beta'))
-- New global sessions discard prior uncommitted edits without changing defaults.
session=assert(S.newGlobal({}));session.working:setModActive('discarded',true)
session=assert(S.newGlobal({}));assert(not session.working:isModActive('discarded') and writes==1)
-- A preset can change order without changing membership.
session.working.ids={'beta','alpha','PZSaveManager'};session:invalidateChanges()
plus,minus=session:changes();assert(plus==0 and minus==0 and session.orderChanged and session:hasChanges())
needsReset=false
ok,err,reset=session:apply();assert(ok and reset==false and disk=='beta,alpha,PZSaveManager')
session=assert(S.newGlobal({}));optionEnabled=false
ok,err,reset=session:apply();assert(ok and reset==true)
optionEnabled=true
-- Global native cleanup removes missing IDs and allows self-disable.
session=assert(S.newGlobal({}));session.working:setModActive('missing',true)
session.working:setModActive('PZSaveManager',false)
assert(session:apply() and not sets.default:isModActive('missing') and not sets.default:isModActive('PZSaveManager'))
assert(session.working:isModActive('missing'),'Cleanup occurs on a candidate copy')
-- Failed persistence restores both in-memory configurations and keeps the draft.
session=assert(S.newGlobal({}));session.working:setModActive('pending',true)
sets.currentGame.ids={'different-current'}
local defaultsBefore=table.concat(sets.default.ids,',')
for _,failure in ipairs({'false','throw'}) do
    saveModsFile=function() if failure=='throw' then error('write failed') end return false end
    ok,err=session:apply();assert(not ok and err)
    assert(table.concat(sets.default.ids,',')==defaultsBefore)
    assert(table.concat(sets.currentGame.ids,',')=='different-current' and session.working:isModActive('pending'))
end
local copy=sets.currentGame.copyFrom
sets.currentGame.copyFrom=function(self,other)
    copy(self,other)
    if other==sets.default then error('copy failed after mutation') end
end
saveModsFile=function() error('Must not write after a failed transient copy') end
assert(not session:apply())
assert(table.concat(sets.default.ids,',')==defaultsBefore and sets.currentGame.ids[1]=='different-current')
sets.currentGame.copyFrom=copy
-- Save and global drafts use distinct native ActiveMods slots.
getSaveInfo=function(folder) assert(folder=='Sandbox/Test');return {activeMods=active({'save-only'})} end
local save=assert(S.new('Sandbox/Test',{}))
assert(save.working~=session.working and save.original~=session.original)
assert(save.working:isModActive('save-only') and session.working:isModActive('pending'))
-- The global screen returns directly to the menu and schedules native reset
-- only after persistence succeeds. Vanilla fallback never loses a dirty draft.
local menuVisible,focused,resetCalls,nativeCalls=true,nil,0,0
updateJoypadFocus=function(data) focused=data.focus end
local menu={bottomPanel={setVisible=function(_,v) menuVisible=v end}}
getCore=function() return {ResetLua=function(_,id,reason)
    assert(id=='default' and reason=='modsChanged' and not menuVisible);resetCalls=resetCalls+1
end} end
local screen=setmetatable({globalMode=true,browser=menu,joyfocus={},search={unfocus=function() end},
    setCapture=function() end,setVisible=function(self,v) self.visible=v end,
    openNative=function() nativeCalls=nativeCalls+1 end,
    session={apply=function() return true,nil,true end,hasChanges=function() return true end}}, {__index=P})
screen:openVanilla();assert(nativeCalls==0)
screen:apply();assert(resetCalls==1 and not screen.visible and focused==menu and not screen.session)
screen.session={hasChanges=function() return false end};screen:openVanilla()
assert(nativeCalls==1 and menuVisible and not screen.session)
screen.session={apply=function() return false,'failure' end}
screen.visible=true;screen:apply()
assert(screen.visible and screen.session and screen.error:find('failure') and resetCalls==1)
screen.presetScreen={isVisible=function() return true end}
screen.session.hasChanges=function() return false end
screen:openVanilla();assert(nativeCalls==1)
screen.presetScreen=nil;screen.newModsScreen={isVisible=function() return true end}
screen:openVanilla();assert(nativeCalls==1)
print('Global mod drafts, native persistence/reset, order-only changes, rollback, self-disable and fallback isolation passed')

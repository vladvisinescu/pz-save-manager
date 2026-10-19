local handler
Events={OnKeyPressed={Add=function(fn) handler=fn end}}
local D=dofile('42/media/lua/client/SaveManager/PreviewDance.lua')
local A=dofile('42/media/lua/client/SaveManager/PreviewMotion.lua')
local now,events=0,{}
getTimestampMs=function() return now end
ZombRand=function() return 0 end
IsoDirections={SE=1,SW=2}
Keyboard={KEY_D=32}
local model={prerender=function() end,saveManagerSnapshot={},saveManagerDescriptor={},avatarPanel={
    direction=IsoDirections.SE,
    getDirection=function(self) return self.direction end,
    setDirection=function(self,value) self.direction=value end,
    setAnimateWhilePaused=function() end,setState=function() end,
    reportEvent=function(_,v) events[#events+1]=v end,
    setVariable=function(self,k,v) self[k]=v end,
}}
A.apply(model,{folder='A'})
local motion=model.saveManagerMotion
D.toggle(model)
assert(model.saveManagerMotion==nil and events[#events]=='EventIdle')
now=250;model:prerender();assert(model.saveManagerDance.phase=='settle')
now=500;model:prerender()
assert(model.avatarPanel.Ext==77 and events[#events]=='EventDoExt')
for _=1,25 do now=now+250;model:prerender() end
assert(not model.saveManagerDance and model.saveManagerMotion==motion and events[#events]=='EventWalk')
D.toggle(model);D.toggle(model)
assert(not model.saveManagerDance and model.saveManagerMotion==motion)
motion.phase='gesture';motion.remaining=1
now=now+16;model:prerender()
assert(motion.phase=='turn' and model.avatarPanel.SaveManagerTurn==1)
D.toggle(model)
assert(model.saveManagerMotion==nil and model.avatarPanel.SaveManagerTurn==0 and
    not motion.target,'Starting the dance must cancel a pivot before suspending the normal sequencer')
D.toggle(model)
assert(model.saveManagerMotion==motion and motion.phase=='walk')
D.toggle(model)
model.saveManagerSnapshot={};model.saveManagerDescriptor={}
A.apply(model,{folder='B'})
local nextMotion=model.saveManagerMotion
model:prerender()
assert(not model.saveManagerDance and model.saveManagerMotion==nextMotion,'Never restore a previous save motion')
local browser={isReallyVisible=function() return true end,hasAppearance=true,
    searchEntry={isFocused=function() return true end},avatar=model}
MainScreen={instance={saveManagerBrowser=browser}}
handler(Keyboard.KEY_D);assert(not model.saveManagerDance,'Typing must not start the experiment')
browser.searchEntry.isFocused=function() return false end
handler(Keyboard.KEY_D);assert(model.saveManagerDance)
D.toggle(model)
print('Opt-in dance, cancellation, default motion restoration and selection/typing guards passed')

local A=dofile('42/media/lua/client/SaveManager/PreviewMotion.lua')
local now,events,draws=0,{},0
getTimestampMs=function() return now end
IsoDirections={SE=1,SW=2}
local random=0
ZombRand=function(n) return random%n end
local model={prerender=function() draws=draws+1 end,avatarPanel={direction=IsoDirections.SE,
    setAnimateWhilePaused=function(self,value) self.animateWhilePaused=value end,
    setState=function(self,value) self.state=value end,
    setVariable=function(self,key,value) self[key]=value end,
    getDirection=function(self) return self.direction end,
    setDirection=function(self,value) self.direction=value end,
    reportEvent=function(self,event)
        assert(self.state==nil, 'Clear the state override before changing actions')
        events[#events+1]=event
    end,
}}
local save={folder='Sandbox/A'}
A.apply(model,save)
assert(events[1]=='EventWalk' and model.avatarPanel.animateWhilePaused)
local hook=model.prerender
local motion=model.saveManagerMotion
A.apply(model,save)
assert(#events==1 and model.saveManagerMotion==motion and model.prerender==hook,
    'Reused descriptors must not restart a gesture or install another frame hook')
local function advance(ms)
    for _=1,math.floor(ms/250) do now=now+250;model:prerender() end
end
advance(7750);assert(#events==1)
advance(250);assert(events[2]=='EventIdle' and motion.phase=='settle')
assert(model.avatarPanel.direction==IsoDirections.SE)
advance(250);assert(events[3]=='EventDoExt' and model.avatarPanel.Ext==4)
advance(1500);assert(#events==3)
advance(250);assert(events[4]=='EventWalk' and model.avatarPanel.direction==IsoDirections.SW)
-- Each break queues one gesture, and the next break mirrors back.
random=1
advance(8000);assert(events[5]=='EventIdle')
advance(250);assert(events[6]=='EventDoExt' and model.avatarPanel.Ext==5)
advance(2000);assert(events[7]=='EventWalk' and model.avatarPanel.direction==IsoDirections.SE)
-- Hidden time must not skip directly through the whole break on reopen.
local remaining=motion.remaining
now=now+60000;model:prerender()
assert(motion.remaining==remaining-250 and #events==7)
random=2
motion.remaining=250
advance(250);advance(250)
assert(model.avatarPanel.Ext==6 and events[#events]=='EventDoExt')
-- Changing save/descriptor cancels a pending gesture and starts walking.
A.apply(model,{folder='Sandbox/B'})
assert(events[#events]=='EventWalk' and model.saveManagerMotion.phase=='walk')
model.saveManagerDescriptor={}
local previous=model.saveManagerMotion
A.apply(model,{folder='Sandbox/B'})
assert(model.saveManagerMotion~=previous and events[#events]=='EventWalk')
assert(draws>0)
print('Walking, queued vanilla gestures, mirrored turns, reuse and hidden-time checks passed')

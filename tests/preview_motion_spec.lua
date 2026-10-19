local A=dofile('42/media/lua/client/SaveManager/PreviewMotion.lua')
local now,events,draws=0,{},0
getTimestampMs=function() return now end
IsoDirections={SE=1,SW=2,N=3}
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
local directionHook=model.avatarPanel.setDirection
local motion=model.saveManagerMotion
A.apply(model,save)
assert(#events==1 and model.saveManagerMotion==motion and model.prerender==hook and
    model.avatarPanel.setDirection==directionHook,
    'Reused descriptors must not restart a gesture or install another frame hook')
local function advance(ms)
    while ms>0 do
        local step=math.min(250,ms)
        now=now+step;model:prerender();ms=ms-step
    end
end
advance(7750);assert(#events==1)
advance(250);assert(events[2]=='EventIdle' and motion.phase=='settle')
assert(model.avatarPanel.direction==IsoDirections.SE)
advance(250);assert(events[3]=='EventDoExt' and model.avatarPanel.Ext==4)
advance(1500);assert(#events==3)
advance(250)
assert(events[4]=='EventWalk' and motion.phase=='turn' and model.avatarPanel.direction==IsoDirections.SE)
assert(model.avatarPanel.SaveManagerTurn==1 and model.avatarPanel.SaveManagerTurnProgress==0,
    'The pivot must start in the old facing, with its native clip at the first pose')
advance(400)
assert(motion.phase=='turn' and math.abs(model.avatarPanel.SaveManagerTurnProgress-0.48)<0.001)
assert(model.avatarPanel.direction==IsoDirections.SE,'Do not rotate the renderer while the root is turning')
advance(450)
assert(motion.phase=='turnEnd' and model.avatarPanel.SaveManagerTurnProgress==1)
assert(model.avatarPanel.direction==IsoDirections.SE,'Render the final pivot pose before the handoff')
advance(16)
assert(motion.phase=='turnExit' and model.avatarPanel.SaveManagerTurn==3 and
    model.avatarPanel.direction==IsoDirections.SW,'Swap root rotation for facing using the neutral bridge')
advance(16)
assert(motion.phase=='walk' and model.avatarPanel.SaveManagerTurn==0 and not motion.target)
-- Each break queues one gesture, and the next break pivots back.
random=1
advance(8000);assert(events[#events]=='EventIdle')
advance(250);assert(events[#events]=='EventDoExt' and model.avatarPanel.Ext==5)
advance(2000);assert(motion.phase=='turn' and model.avatarPanel.SaveManagerTurn==2)
advance(850);advance(16);advance(16)
assert(motion.phase=='walk' and model.avatarPanel.direction==IsoDirections.SE)
-- Hidden time must not skip directly through the whole break on reopen.
local remaining=motion.remaining
local count=#events
now=now+60000;model:prerender()
assert(motion.remaining==remaining-250 and #events==count)
random=2
motion.remaining=250
advance(250);advance(250)
assert(model.avatarPanel.Ext==6 and events[#events]=='EventDoExt')
advance(2250)
assert(motion.phase=='turn')
advance(150)
local progress=model.avatarPanel.SaveManagerTurnProgress
now=now+60000;model:prerender()
assert(motion.phase=='turn' and model.avatarPanel.SaveManagerTurnProgress-progress<0.301,
    'Hidden wall time must not fast-forward the native pivot to its endpoint')
-- Native Q/E/buttons/drag call the same per-widget setter. Manual input wins.
model.avatarPanel:setDirection(IsoDirections.N)
assert(motion.phase=='walk' and model.avatarPanel.SaveManagerTurn==0 and not motion.target)
advance(1500)
assert(model.avatarPanel.direction==IsoDirections.N,'Never apply a delayed automatic facing after manual input')
-- Keep side/back views selected by the user when another gesture ends.
motion.phase='gesture';motion.remaining=1
advance(16)
assert(motion.phase=='walk' and model.avatarPanel.direction==IsoDirections.N)
-- Changing save/descriptor clears any pivot variables and starts walking.
model.avatarPanel:setDirection(IsoDirections.SE)
motion.phase='gesture';motion.remaining=1
advance(16);advance(100)
assert(model.avatarPanel.SaveManagerTurn~=0)
A.apply(model,{folder='Sandbox/B'})
assert(events[#events]=='EventWalk' and model.saveManagerMotion.phase=='walk')
assert(model.avatarPanel.SaveManagerTurn==0 and model.avatarPanel.SaveManagerTurnProgress==0)
model.saveManagerDescriptor={}
local previous=model.saveManagerMotion
A.apply(model,{folder='Sandbox/B'})
assert(model.saveManagerMotion~=previous and events[#events]=='EventWalk')
assert(draws>0)
print('Native pivot progress, root/facing handoff, manual interruption, reuse and hidden-time checks passed')

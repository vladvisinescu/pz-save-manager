local A=dofile('42/media/lua/client/SaveManager/PreviewMotion.lua')
local P=dofile('42/media/lua/client/SaveManager/Appearance.lua')
local now,random=0,2
getTimestampMs=function() return now end
ZombRand=function(n) return random%n end
IsoDirections={N=1,NE=2,E=3,SE=4,S=5,SW=6,W=7,NW=8}
UIFont={Small=1}
getTextManager=function() return {getFontHeight=function() return 16 end} end
local function control()
    local c={}
    for _,name in ipairs({'X','Y','Width','Height','AnchorLeft','AnchorRight','AnchorTop','AnchorBottom'}) do
        c['set'..name]=function(self,value) self[name]=value end
    end
    return c
end
local function newModel(dir)
    local m=control()
    m.prerender=function() end
    m.turnLeftButton=control();m.turnRightButton=control()
    m.avatarPanel=control()
    local panel=m.avatarPanel
    panel.direction=dir
    panel.getDirection=function(self) return self.direction end
    panel.setDirection=function(self,value) self.direction=value end
    panel.setAnimateWhilePaused=function() end
    panel.setState=function() end
    panel.setVariable=function(self,key,value) self[key]=value end
    panel.reportEvent=function(self,event) self.event=event end
    P.resize(m,12,12,300,500)
    A.apply(m,{folder='A'})
    return m
end
local function advance(m,ms)
    while ms>0 do
        local step=math.min(250,ms)
        now=now+step;m:prerender();ms=ms-step
    end
end
local function start(m)
    random=2
    m.saveManagerMotion.phase='walk';m.saveManagerMotion.remaining=1
    advance(m,16)
    assert(m.saveManagerMotion.phase=='travelOut')
end
local function outside(m)
    local p,v=m.avatarPanel,m.saveManagerViewport
    return p.X>=v.x+v.width or p.X+p.Width<=v.x or
        p.Y>=v.y+v.height or p.Y+p.Height<=v.y
end
for _,name in ipairs({'N','NE','E','SE','S','SW','W','NW'}) do
    local m=newModel(IsoDirections[name])
    local p,v=m.avatarPanel,m.saveManagerViewport
    start(m)
    local motion=m.saveManagerMotion
    advance(m,2000)
    local dx,dy=p.X-v.x,p.Y-v.y
    if name:find('E') then assert(dx>0) elseif name:find('W') then assert(dx<0) else assert(dx==0) end
    if name:find('N') then assert(dy<0) elseif name:find('S') then assert(dy>0) else assert(dy==0) end
    advance(m,2000)
    assert(motion.phase=='travelReturn' and outside(m),'Fully exit before reappearing: '..name)
    advance(m,16)
    assert(motion.phase=='waveSettle' and not motion.trip and p.X==v.x and p.Y==v.y)
    assert(p.event=='EventIdle' and p.direction==IsoDirections.S,'Reappear at centre facing the camera')
    advance(m,250)
    assert(motion.phase=='wave' and p.Ext==4 and p.event=='EventDoExt','Always wave after returning')
    advance(m,2000)
    assert(motion.phase=='wave','Let the native wave finish before resuming')
    advance(m,motion.remaining)
    assert(motion.phase=='walk' and p.event=='EventWalk' and p.direction==IsoDirections[name])
    assert(not motion.returnDirection,'Resume the original routine and facing after waving')
end
local m=newModel(IsoDirections.SE)
start(m);advance(m,1000)
local motion=m.saveManagerMotion
local hook=m.prerender
A.apply(m,{folder='A'})
assert(m.saveManagerMotion==motion and m.prerender==hook and motion.phase=='travelOut')
local progress=motion.trip.progress
now=now+60000;m:prerender()
assert(motion.trip.progress-progress==250/4000,'Hidden time must stay bounded')
P.resize(m,12,12,600,300)
assert(motion.trip.progress>0 and m.turnLeftButton.X==2 and m.turnRightButton.X==570)
advance(m,motion.remaining)
assert(outside(m),'Resize must preserve the fully hidden exit')
P.resize(m,12,12,180,600)
assert(outside(m),'Exit remains hidden after another resize')
m.avatarPanel:setDirection(IsoDirections.NW)
assert(motion.phase=='walk' and not motion.trip and m.avatarPanel.X==2 and m.avatarPanel.Y==2)
advance(m,250)
assert(m.avatarPanel.direction==IsoDirections.NW,'Manual facing wins')
-- Rotation during either return phase must cancel the delayed facing restore.
for _,phase in ipairs({'waveSettle','wave'}) do
    start(m);advance(m,4000);advance(m,16)
    if phase=='wave' then advance(m,250) end
    assert(motion.phase==phase)
    local remaining=motion.remaining
    now=now+60000;m:prerender()
    if phase=='wave' then assert(motion.remaining==remaining-250,'Hidden time must not skip the wave') end
    m.avatarPanel:setDirection(IsoDirections.NE)
    assert(motion.phase=='walk' and not motion.returnDirection)
    advance(m,3000)
    assert(m.avatarPanel.direction==IsoDirections.NE,'No delayed facing restore after manual input')
end
start(m);advance(m,500)
A.apply(m,{folder='B'})
assert(m.saveManagerMotion~=motion and m.avatarPanel.X==2 and m.avatarPanel.Y==2)
-- Dance takeover must centre the layer before suspending normal motion.
Events={OnKeyPressed={Add=function() end}}
local D=dofile('42/media/lua/client/SaveManager/PreviewDance.lua')
start(m);advance(m,1000)
D.toggle(m)
assert(m.saveManagerMotion==nil and m.avatarPanel.X==2 and m.avatarPanel.Y==2)
D.toggle(m)
assert(m.saveManagerMotion.phase=='walk' and not m.saveManagerMotion.trip)
random=0
m.saveManagerMotion.remaining=1
advance(m,16)
assert(m.saveManagerMotion.phase=='settle','Ordinary gesture breaks remain available')
print('Eight-direction exit, centred camera wave, routine resumption, resize, hidden time, reuse, manual input and dance checks passed')

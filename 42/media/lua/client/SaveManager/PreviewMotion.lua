-- Match CharacterCreationAvatar:onAnimSelected. setState alone only stores
-- an override used when model data is rebuilt; an existing model needs an event.
SaveManagerPreviewMotion={}
local A=SaveManagerPreviewMotion
local TURN_MS=1000*(2/3)/0.8 -- Native Bob_IdleTurn90 clips at their usual speed.
local TRAVEL_MS=4000 -- Outbound screen-space walk.
local WAVE_MS=math.ceil(1000*(5/3)/0.8)+250 -- Bob_EmoteWaveHi02 plus blend time.
local directions={{"N",0,-1},{"NE",1,-0.5},{"E",1,0},{"SE",1,0.5},
    {"S",0,1},{"SW",-1,0.5},{"W",-1,0},{"NW",-1,-0.5}}

-- Move only the native model's UI layer. The backdrop, clip and buttons stay
-- fixed. Normalized travel survives a resize without exposing the exit.
function A.position(model)
    local v=model.saveManagerViewport
    if not v then return end
    local motion=model.saveManagerMotion
    local trip=motion and motion.trip
    local x,y=0,0
    if trip then
        local distance=math.min(trip.x==0 and math.huge or v.width/math.abs(trip.x),
            trip.y==0 and math.huge or v.height/math.abs(trip.y))+2
        x=trip.x*distance*trip.progress
        y=trip.y*distance*trip.progress
    end
    model.avatarPanel:setX(v.x+x)
    model.avatarPanel:setY(v.y+y)
end

local function startTravel(model,motion)
    if not model.saveManagerViewport then return false end
    local dir=model.avatarPanel:getDirection()
    for _,vector in ipairs(directions) do
        if dir==IsoDirections[vector[1]] then
            motion.trip={x=vector[2],y=vector[3],progress=0}
            motion.phase="travelOut";motion.remaining=TRAVEL_MS
            return true
        end
    end
    return false
end
local function clearTurn(model,motion)
    model.avatarPanel:setVariable("SaveManagerTurn",0.0)
    model.avatarPanel:setVariable("SaveManagerTurnProgress",0.0)
    motion.target=nil
end
local function action(model,event)
    if SaveManagerDiagnostics then SaveManagerDiagnostics.count("animationEvents") end
    model.avatarPanel:setState(nil)
    model.avatarPanel:reportEvent(event)
end

local function walk(model,motion)
    clearTurn(model,motion)
    motion.returnDirection=nil
    motion.phase="walk"
    motion.remaining=8000+ZombRand(7001)
    action(model,"EventWalk")
end

local function settle(model,motion)
    motion.trip=nil
    A.position(model)
    motion.phase="settle"
    motion.pause=2000+ZombRand(2001)
    motion.remaining=250
    action(model,"EventIdle")
end

-- Manual rotation and the dance take over immediately, without a delayed
-- automatic facing change after the user has chosen another direction.
function A.cancelMotion(model)
    local motion=model.saveManagerMotion
    if motion and (motion.trip or motion.returnDirection or motion.phase=="turn" or motion.phase=="turnEnd" or motion.phase=="turnExit") then
        motion.trip=nil
        A.position(model)
        walk(model,motion)
    end
end

-- Called only while the native avatar is being drawn. Count visible time so
-- reopening the browser does not fast-forward through a hidden gesture/turn.
function A.tick(model)
    local motion=model.saveManagerMotion
    if not motion then return end
    local now=getTimestampMs()
    local elapsed=math.max(0,math.min(250,now-motion.at))
    motion.at=now
    motion.remaining=motion.remaining-elapsed
    if motion.phase=="travelOut" then
        motion.trip.progress=math.min(1,1-motion.remaining/TRAVEL_MS)
        A.position(model)
        if motion.remaining<=0 then motion.phase="travelReturn" end
        return
    elseif motion.phase=="travelReturn" then
        -- Render one fully outside callback, then reappear at centre facing
        -- the camera. Bypass the manual setter so it does not cancel the wave.
        motion.returnDirection=model.avatarPanel:getDirection()
        model.saveManagerNativeSetDirection(model.avatarPanel,IsoDirections.S)
        settle(model,motion)
        motion.phase="waveSettle"
        return
    elseif motion.phase=="turn" then
        -- TrackTimeToVariable is an INPUT: the engine multiplies this normalized
        -- value by clip duration. Both the skeleton and Lua use visible time.
        local progress=math.min(1,math.max(0,1-motion.remaining/TURN_MS))
        model.avatarPanel:setVariable("SaveManagerTurnProgress",progress*1.0)
        if progress>=1 then motion.phase="turnEnd" end
        return
    elseif motion.phase=="turnEnd" then
        -- The final native pose was drawn on the previous frame. Swap its root
        -- rotation for enum facing, with a zero-blend neutral-pose bridge. Mixing
        -- the rotated root with an ordinary walk here would turn twice.
        model.avatarPanel:setVariable("SaveManagerTurn",3.0)
        model.saveManagerNativeSetDirection(model.avatarPanel,motion.target)
        motion.phase="turnExit"
        return
    elseif motion.phase=="turnExit" then
        -- Give the neutral bridge a native update before blending into walking.
        walk(model,motion)
        return
    end
    if motion.remaining>0 then return end
    if motion.phase=="walk" then
        -- Most breaks retain the existing sequence; occasionally take a lap.
        if ZombRand(3)==2 and startTravel(model,motion) then return end
        settle(model,motion)
    elseif motion.phase=="waveSettle" then
        -- Process idle on its own callback before entering the native wave.
        motion.phase="wave";motion.remaining=WAVE_MS
        model.avatarPanel:setVariable("Ext",4.0)
        action(model,"EventDoExt")
    elseif motion.phase=="wave" then
        model.saveManagerNativeSetDirection(model.avatarPanel,motion.returnDirection)
        walk(model,motion)
    elseif motion.phase=="settle" then
        -- The action context must process EventIdle before EventDoExt: vanilla
        -- has no walk -> ext transition. Queue the gesture on a later frame.
        motion.phase="gesture"
        motion.remaining=motion.pause-250
        model.avatarPanel:setVariable("Ext",(4+ZombRand(3))*1.0)
        action(model,"EventDoExt")
    elseif motion.phase=="gesture" then
        local dir=model.avatarPanel:getDirection()
        -- A native 90-degree pivot only matches the two front diagonals. Keep a
        -- manually selected side/back view instead of snapping it to a diagonal.
        if dir~=IsoDirections.SE and dir~=IsoDirections.SW then walk(model,motion);return end
        motion.phase="turn"
        motion.remaining=TURN_MS
        motion.target=dir==IsoDirections.SE and IsoDirections.SW or IsoDirections.SE
        -- Positive targetTwist selects the native right-turn clip in player/turning.
        model.avatarPanel:setVariable("SaveManagerTurn",dir==IsoDirections.SE and 1.0 or 2.0)
        model.avatarPanel:setVariable("SaveManagerTurnProgress",0.0)
        -- Conditional nodes in walk accept this transition from either ext or
        -- idle. EventIdle/EventDoExt cannot reliably restart an unfinished ext.
        action(model,"EventWalk")
    end
end

function A.apply(model,save)
    model.avatarPanel:setAnimateWhilePaused(true)
    if not model.saveManagerNativeSetDirection then
        local native=model.avatarPanel.setDirection
        model.saveManagerNativeSetDirection=native
        model.avatarPanel.setDirection=function(self,value)
            A.cancelMotion(model)
            return native(self,value)
        end
    end
    if not model.saveManagerMotionHook then
        local prerender=model.prerender
        model.prerender=function(self,...)
            prerender(self,...)
            A.tick(self)
        end
        model.saveManagerMotionHook=true
    end
    if model.saveManagerMotionFolder==save.folder and
        model.saveManagerMotionDescriptor==model.saveManagerDescriptor then return end
    model.saveManagerMotionFolder=save.folder
    model.saveManagerMotionDescriptor=model.saveManagerDescriptor
    model.saveManagerMotion={phase="walk",remaining=8000+ZombRand(7001),at=getTimestampMs()}
    A.position(model)
    clearTurn(model,model.saveManagerMotion)
    action(model,"EventWalk")
end
return A

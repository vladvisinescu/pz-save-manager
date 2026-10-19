-- Match CharacterCreationAvatar:onAnimSelected. setState alone only stores
-- an override used when model data is rebuilt; an existing model needs an event.
SaveManagerPreviewMotion={}
local A=SaveManagerPreviewMotion
local TURN_MS=1000*(2/3)/0.8 -- Native Bob_IdleTurn90 clips at their usual speed.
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
    motion.phase="walk"
    motion.remaining=8000+ZombRand(7001)
    action(model,"EventWalk")
end

-- Manual rotation and the dance take over immediately, without a delayed
-- automatic facing change after the user has chosen another direction.
function A.cancelTurn(model)
    local motion=model.saveManagerMotion
    if motion and (motion.phase=="turn" or motion.phase=="turnEnd" or motion.phase=="turnExit") then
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
    if motion.phase=="turn" then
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
        motion.phase="settle"
        motion.pause=2000+ZombRand(2001)
        motion.remaining=250
        action(model,"EventIdle")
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
            A.cancelTurn(model)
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
    clearTurn(model,model.saveManagerMotion)
    action(model,"EventWalk")
end
return A

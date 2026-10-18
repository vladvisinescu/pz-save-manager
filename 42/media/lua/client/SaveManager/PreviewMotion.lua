-- Match CharacterCreationAvatar:onAnimSelected. setState alone only stores
-- an override used when model data is rebuilt; an existing model needs an event.
SaveManagerPreviewMotion={}
local A=SaveManagerPreviewMotion
local function action(model,event)
    if SaveManagerDiagnostics then SaveManagerDiagnostics.count("animationEvents") end
    model.avatarPanel:setState(nil)
    model.avatarPanel:reportEvent(event)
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
    else
        motion.phase="walk"
        motion.remaining=8000+ZombRand(7001)
        local dir=model.avatarPanel:getDirection()
        model.avatarPanel:setDirection(dir==IsoDirections.SE and IsoDirections.SW or IsoDirections.SE)
        action(model,"EventWalk")
    end
end

function A.apply(model,save)
    model.avatarPanel:setAnimateWhilePaused(true)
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
    action(model,"EventWalk")
end
return A

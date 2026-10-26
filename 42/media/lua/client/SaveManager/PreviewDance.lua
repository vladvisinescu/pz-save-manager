-- Opt-in experiment: D in the browser plays one dance, D again cancels.
-- Does not change the normal walking/gesture sequencer or persist preferences.
SaveManagerPreviewDance={}
local D=SaveManagerPreviewDance
local function action(model,event)
    model.avatarPanel:setState(nil)
    model.avatarPanel:reportEvent(event)
end
local function finish(model,restore)
    local dance=model.saveManagerDance
    model.saveManagerDance=nil
    if restore and dance then
        model.saveManagerMotion=dance.motion
        if dance.motion then
            dance.motion.phase="walk";dance.motion.remaining=8000
            dance.motion.at=getTimestampMs()
        end
        action(model,"EventWalk")
        print("[SaveManager] Dance prototype finished; normal preview resumed")
    end
end
function D.tick(model)
    local dance=model.saveManagerDance
    if not dance then return end
    if model.saveManagerSnapshot~=dance.snapshot or model.saveManagerDescriptor~=dance.descriptor then
        finish(model,false);return
    end
    local now=getTimestampMs()
    dance.remaining=dance.remaining-math.max(0,math.min(250,now-dance.at))
    dance.at=now
    if dance.remaining>0 then return end
    if dance.phase=="settle" then
        dance.phase="dance";dance.remaining=math.ceil(6000/1.06)+250
        model.avatarPanel:setVariable("Ext",77.0)
        action(model,"EventDoExt")
        print("[SaveManager] Dance prototype playing")
    else finish(model,true) end
end
function D.toggle(model)
    if model.saveManagerDance then finish(model,true);return end
    if SaveManagerPreviewMotion then SaveManagerPreviewMotion.cancelMotion(model) end
    if not model.saveManagerDanceHook then
        local prerender=model.prerender
        model.prerender=function(self,...)
            D.tick(self)
            prerender(self,...)
        end
        model.saveManagerDanceHook=true
    end
    model.saveManagerDance={phase="settle",remaining=300,at=getTimestampMs(),
        motion=model.saveManagerMotion,snapshot=model.saveManagerSnapshot,descriptor=model.saveManagerDescriptor}
    model.saveManagerMotion=nil
    action(model,"EventIdle")
end
Events.OnKeyPressed.Add(function(key)
    if key~=Keyboard.KEY_D then return end
    local browser=MainScreen.instance and MainScreen.instance.saveManagerBrowser
    if not browser or not browser:isReallyVisible() or not browser.hasAppearance or browser.appearanceLoading or
        browser.searchEntry:isFocused() or (browser.modal and browser.modal:isVisible()) or
        (browser.modScreen and browser.modScreen:isVisible()) then return end
    D.toggle(browser.avatar)
end)
return D

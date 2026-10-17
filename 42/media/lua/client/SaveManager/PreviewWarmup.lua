require "SaveManager/Model"
require "SaveManager/AppearanceStore"
require "SaveManager/Appearance"
require "SaveManager/PreviewMotion"
SaveManagerPreviewWarmup={}
local W=SaveManagerPreviewWarmup

-- Prepare only the native Continue save, after the menu has had time to appear.
-- No world/player loading, extra model listeners or hidden rendering loop.
function W.tick(main)
    if not main or main.inGame or main.saveManagerBrowser or not main.hasSaveFiles or
        not main.bottomPanel or not main.bottomPanel:isVisible() then return end
    local now=getTimestampMs()
    local state=main.saveManagerWarmup
    if not state then
        state={at=now+500,deadline=now+20500};main.saveManagerWarmup=state
    end
    if state.done or now<state.at then return end
    if now>=state.deadline then state.done=true;return end
    state.at=now+100
    local ok=pcall(function()
        if not state.save then
            local world,mode=MainScreen.latestSaveWorld,MainScreen.latestSaveGameMode
            if type(world)~="string" or world=="" or type(mode)~="string" or mode=="" or
                mode=="Multiplayer" or mode=="LastStand" then state.done=true;return end
            local folder=mode..getFileSeparator()..world
            local save=getSaveInfo(folder)
            if type(save)~="table" then state.done=true;return end
            save.folder=folder;save.metadataDate=save.lastPlayed
            if SaveManagerModel.problem(save,IsoWorld.getWorldVersion()) then state.done=true;return end
            state.save=save
            state.snapshot=SaveManagerAppearanceStore.read(save)
            if not state.snapshot then state.done=true;return end
        end
        for _,asset in ipairs(state.assets or {}) do if not asset:isReady() then return end end
        local avatar,_,pending,assets=SaveManagerAppearance.widget(state.save,state.snapshot,
            SaveManagerAppearanceStore.loadedIDs(),0,0,200,350,main.saveManagerWarmAvatar)
        state.assets=assets
        if avatar then
            avatar:setVisible(false)
            main.saveManagerWarmAvatar=avatar
            state.done=true
            print("[SaveManager] Preview warmup: native model submitted before opening Load")
        elseif not pending then state.done=true end
    end)
    if not ok then state.done=true end
end

function W.peek(main) return main and main.saveManagerWarmAvatar end
function W.adopt(main,avatar)
    if main and main.saveManagerWarmAvatar==avatar then main.saveManagerWarmAvatar=nil end
end
return W

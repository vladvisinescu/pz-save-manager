local realRequire=require
require=function() end
local W=dofile('42/media/lua/client/SaveManager/PreviewWarmup.lua')
require=realRequire
local now,reads,builds=0,0,0
getTimestampMs=function() return now end
getFileSeparator=function() return '\\' end
MainScreen={latestSaveWorld='Test',latestSaveGameMode='Sandbox'}
IsoWorld={getWorldVersion=function() return 300 end}
SaveManagerModel={problem=function(save) return save.problem end}
local enabled=true
local snapshot={}
SaveManagerAppearanceStore={read=function(save)
    reads=reads+1
    assert(save.folder=='Sandbox\\Test' and save.metadataDate=='date')
    if enabled then return snapshot end
end,loadedIDs=function() return {} end}
getSaveInfo=function(folder) assert(folder=='Sandbox\\Test');return {lastPlayed='date'} end
local ready=false
local asset={isReady=function() return ready end}
local model={setVisible=function(self,v) self.visible=v end}
SaveManagerAppearance={widget=function(save,value,ids,x,y,w,h,existing)
    builds=builds+1
    assert(value==snapshot)
    if not ready then return nil,'loading',true,{asset} end
    assert(existing==nil or existing==model)
    return model
end}
local visible=true
local function menu() return {hasSaveFiles=true,bottomPanel={isVisible=function() return visible end}} end
local main=menu()
W.tick(main);assert(reads==0 and builds==0)
now=499;W.tick(main);assert(reads==0)
now=500;W.tick(main);assert(reads==1 and builds==1)
now=600;W.tick(main);assert(builds==1 and reads==1, 'Loading assets must only be polled')
ready=true;now=700;W.tick(main)
assert(W.peek(main)==model and not model.visible and builds==2 and reads==1)
now=800;W.tick(main);assert(builds==2, 'Only one native widget should be prepared')
W.adopt(main,model);assert(W.peek(main)==nil)
main=menu();main.inGame=true;W.tick(main);assert(main.saveManagerWarmup==nil)
main=menu();main.saveManagerBrowser={};W.tick(main);assert(main.saveManagerWarmup==nil)
main=menu();visible=false;W.tick(main);assert(main.saveManagerWarmup==nil);visible=true
main=menu();enabled=false;W.tick(main);now=1300;W.tick(main)
assert(main.saveManagerWarmup.done and not W.peek(main) and builds==2)
main=menu();MainScreen.latestSaveGameMode='Multiplayer';W.tick(main);now=1800;W.tick(main)
assert(main.saveManagerWarmup.done and builds==2)
MainScreen.latestSaveGameMode='Sandbox';enabled=true;ready=false
main=menu();W.tick(main);now=2300;W.tick(main)
local before=builds
now=23000;W.tick(main)
assert(main.saveManagerWarmup.done and builds==before, 'Warmup must expire without more work')
print('Single-model menu warmup, adoption, readiness, disabled-save and gameplay guards passed')

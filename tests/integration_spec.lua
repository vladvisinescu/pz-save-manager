local realRequire=require
require=function() end
isDemo=function() return false end
local keyHandler,modsHandler
local menuHandler,scans=nil,0
SaveManagerNewMods={scan=function() scans=scans+1 end}
local extensionCleared=0
SaveManagerSummaryStore={clearCache=function() extensionCleared=extensionCleared+1 end}
local cacheCleared=0
SaveManagerAppearanceStore={clearCache=function() cacheCleared=cacheCleared+1 end}
local inventoryCleared,summaryCleared,uiCleared=0,0,0
SaveManagerInventoryStore={clearCache=function() inventoryCleared=inventoryCleared+1 end}
SaveManagerSummary={clearCache=function() summaryCleared=summaryCleared+1 end}
SaveManagerUI={clearCache=function() uiCleared=uiCleared+1 end}
LoadGameScreen={OnKeyPressed=function() end}
Events={
    OnMainMenuEnter={Add=function(fn) menuHandler=fn end},
    OnKeyPressed={Remove=function() end,Add=function(fn) keyHandler=fn end},
    OnModsModified={Add=function(fn) modsHandler=fn end},
}
local function option()
    return {setJoypadFocused=function(self,value) self.joypadFocused=value end, setVisible=function(self,value) self.visible=value end}
end
local load,tutorial=option(),option()
local menuCalls={}
local nativeScreen={}
local created=0
local rendered,warmed=0,0
SaveManagerPreviewWarmup={tick=function() warmed=warmed+1 end}
SaveManagerLoadPrompt={onKeyPressed=function() return false end}
MainScreen={
    instantiate=function() end,
    prerender=function() rendered=rendered+1 end,
    onMenuItemMouseDownMainMenu=function(item) menuCalls[#menuCalls+1]={item=item,screen=MainScreen.instance.loadScreen} end,
    onGainJoypadFocus=function(self)
        self.joypadButtonsY={{load},{tutorial}};self.joypadIndexY=2
        load:setJoypadFocused(false);tutorial:setJoypadFocused(false)
        for i,row in ipairs(self.joypadButtonsY) do
            if row[1]==self.defaultJoypadOption then
                self.joypadIndexY=i;row[1]:setJoypadFocused(true)
            end
        end
        self.joypadButtons=self.joypadButtonsY[self.joypadIndexY]
        self.joypadIndex=1
    end,
    onResolutionChange=function(self)
        if self.loadScreen then self.loadScreen:onResolutionChange() end
    end,
}
dofile('42/media/lua/client/SaveManager/Integration.lua')
require=realRequire
local m=setmetatable({hasSaveFiles=true,loadOption=load,loadScreen=nativeScreen,width=1280,height=800}, {__index=MainScreen})
m:instantiate()
m:prerender();assert(rendered==1 and warmed==1)
assert(m.defaultJoypadOption==load and load.visible)
m:onGainJoypadFocus({})
assert(m.joypadButtons[m.joypadIndexY]~=nil)
assert(m.joypadButtonsY[m.joypadIndexY][1]==load and load.joypadFocused)
assert(#m.joypadButtonsY==2 and m.saveManagerOption==nil, 'Use the existing Load entry without duplicating it')
local emptyLoad=option()
emptyLoad:setVisible(false)
local empty=setmetatable({hasSaveFiles=false,loadOption=emptyLoad,defaultJoypadOption=tutorial}, {__index=MainScreen})
empty:instantiate()
assert(not emptyLoad.visible, 'Load must stay hidden when no saves exist')
assert(empty.defaultJoypadOption==tutorial, 'An empty menu must retain native controller focus')
local pause=setmetatable({inGame=true,loadOption=load,defaultJoypadOption=tutorial}, {__index=MainScreen})
pause:instantiate()
assert(pause.defaultJoypadOption==tutorial, 'Pause-menu focus must remain native')
SaveManagerBrowser={new=function()
    created=created+1
    return {initialise=function() end,create=function() end,setAnchorRight=function() end,
        setAnchorBottom=function() end,onResolutionChange=function() end}
end}
m.addChild=function() end
MainScreen.instance=m
MainScreen.onMenuItemMouseDownMainMenu({internal='LOAD'},0,0)
assert(created==1 and menuCalls[#menuCalls].screen==m.saveManagerBrowser)
assert(m.saveManagerBrowser.nativeScreen==nativeScreen and LoadGameScreen.instance==m.saveManagerBrowser)
m.loadScreen=nativeScreen
MainScreen.onMenuItemMouseDownMainMenu({internal='LOAD'},0,0)
assert(created==1 and menuCalls[#menuCalls].screen==m.saveManagerBrowser, 'Reopening Load must reuse the custom browser')
MainScreen.onMenuItemMouseDownMainMenu({internal='SOLO'},0,0)
assert(menuCalls[#menuCalls].item.internal=='SOLO', 'Other menu items retain their native routing')
local resized=0
local save={checked=true,problem='old',unavailable=2,mapsAvailable=false}
local browser={saves={save},detailSave=save,onResolutionChange=function() resized=resized+1 end}
m.saveManagerBrowser=browser
m.loadScreen={onResolutionChange=function() end}
m:onResolutionChange()
assert(resized==1, 'Hidden browser must receive resolution changes')
m.loadScreen=browser;m:onResolutionChange()
assert(resized==2, 'Active browser must resize once')
MainScreen.instance=m;modsHandler()
menuHandler();assert(scans==2, 'Mod changes and main-menu entry must scan installed IDs')
assert(inventoryCleared==1 and summaryCleared==1 and uiCleared==1 and extensionCleared==1)
assert(cacheCleared==1, "Mod changes must invalidate decoded appearances")
assert(browser.detailSave==nil and save.checked==nil and save.mapsAvailable==nil)
assert(save.problem==nil and save.unavailable==nil)
local routed
browser.isReallyVisible=function() return true end
browser.keyboard=function(_,key) routed=key end
LoadGameScreen.instance=browser;keyHandler(123)
assert(routed==123)
browser.modScreen={isReallyVisible=function() return true end,keyboard=function(_,key) routed=key+1 end}
keyHandler(123);assert(routed==124, 'Overlay must own keyboard input while open')
-- Main-menu Mods works with no save browser and keeps native entry points intact.
local globalCreated,globalOpened,globalResized=0,0,0
JoypadState={getMainMenuJoypad=function() return nil end}
SaveManagerModScreen={new=function(_,owner,globalMode)
    assert(globalMode and owner==empty)
    globalCreated=globalCreated+1
    return {initialise=function() end,open=function(_,save,data) assert(save==nil);globalOpened=globalOpened+1 end,
        bringToTop=function() end,setCapture=function() end,setVisible=function(self,v) self.visible=v end,
        isReallyVisible=function(self) return self.visible~=false end,
        keyboard=function(_,key) routed=key+2 end,onResolutionChange=function() globalResized=globalResized+1 end}
end}
local menuVisible=true
empty.bottomPanel={setVisible=function(_,value) menuVisible=value end}
empty.addChild=function() end
MainScreen.instance=empty
local count=#menuCalls
MainScreen.onMenuItemMouseDownMainMenu({internal='MODS'},0,0)
assert(globalCreated==1 and globalOpened==1 and not menuVisible and #menuCalls==count)
assert(not empty.saveManagerBrowser and not empty.hasSaveFiles)
MainScreen.onMenuItemMouseDownMainMenu({internal='MODS'},0,0)
assert(globalCreated==1 and globalOpened==2)
keyHandler(123);assert(routed==125)
empty:onResolutionChange();assert(globalResized==1)
empty.saveManagerGlobalMods.openNative()
assert(menuCalls[#menuCalls].item.internal=='MODS','Fallback must invoke the captured native handler')
pause.bottomPanel=empty.bottomPanel;MainScreen.instance=pause
MainScreen.onMenuItemMouseDownMainMenu({internal='MODS'},0,0)
assert(menuCalls[#menuCalls].item.internal=='MODS' and globalOpened==2,'In-game routes stay native')
MainScreen.instance=empty;empty.saveManagerGlobalMods=nil
SaveManagerModScreen.new=function() error('editor construction failed') end
count=#menuCalls;MainScreen.onMenuItemMouseDownMainMenu({internal='MODS'},0,0)
assert(#menuCalls==count+1 and menuCalls[#menuCalls].item.internal=='MODS')

local pendingLoad, requests
requests=0
SaveManagerLoadPrompt.request=function(folder,callback)
    assert(folder=='Sandbox/Latest')
    pendingLoad=callback
    requests=requests+1
end
getFileSeparator=function() return '/' end
MainScreen.latestSaveGameMode='Sandbox'
MainScreen.latestSaveWorld='Latest'
empty.delay=0
local latest={internal='LATESTSAVE'}
count=#menuCalls
MainScreen.onMenuItemMouseDownMainMenu(latest,0,0)
assert(requests==1 and #menuCalls==count, 'Continue must wait for confirmation')
pendingLoad()
assert(#menuCalls==count+1 and menuCalls[#menuCalls].item==latest)
MainScreen.latestSaveWorld='Other'
pendingLoad()
assert(#menuCalls==count+1, 'An old confirmation must not load a different latest save')
SaveManagerLoadPrompt.modal={}
MainScreen.onMenuItemMouseDownMainMenu(latest,0,0)
assert(requests==1 and #menuCalls==count+1, 'The prompt must block menu actions behind it')
SaveManagerLoadPrompt.modal=nil
print('Save Manager integration checks passed')

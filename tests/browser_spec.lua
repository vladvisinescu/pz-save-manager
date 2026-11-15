local realRequire = require
require = function() end
isDemo = function() return false end
LoadGameScreen = {derive=function() return {} end}
dofile('42/media/lua/client/SaveManager/Model.lua')
dofile('42/media/lua/client/SaveManager/UI.lua')
dofile('42/media/lua/client/SaveManager/Browser.lua')
require = realRequire
local B = SaveManagerBrowser
local now=0
getTimestampMs=function() return now end
local summaryInvalidated={}
SaveManagerSummaryStore={rows=function() return {} end,read=function() return nil end,write=function(folder,snapshot) assert(snapshot==nil);summaryInvalidated[#summaryInvalidated+1]=folder end}
local invalidated={}
local inventoryInvalidated={}
SaveManagerInventoryStore={write=function(folder,snapshot)
    assert(snapshot==nil);inventoryInvalidated[#inventoryInvalidated+1]=folder
end}
SaveManagerAppearanceStore={write=function(folder,snapshot)
    assert(snapshot==nil);invalidated[#invalidated+1]=folder
end}
local function visible(value)
    return {visible=value, isVisible=function(self) return self.visible end,
        setVisible=function(self,v) self.visible=v end}
end
local function list()
    local o={items={},selected=1}
    function o:clear() self.items={}; self.selected=1 end
    function o:addItem(text,item) self.items[#self.items+1]={text=text,item=item} end
    function o:ensureVisible() end
    function o:size() return #self.items end
    return o
end
local b=setmetatable({listbox=list()}, {__index=B})
b.sortBox={selected=1}
local query=''
-- During native text-change callbacks getText() can still hold the old value.
b.searchEntry={getText=function() return '' end,getInternalText=function() return query end,
    isFocused=function() return false end}
b.searchEntry.unfocus=function() end
b.setVisible=function(self,value) self.visible=value end
local disk={
    {folder='Sandbox/A',saveName='A',gameMode='Survival',rank=1},
    {folder='Sandbox/B',saveName='B',gameMode='Survival',rank=2},
}
SaveManagerModel.discover=function()
    local result={}
    for _,save in ipairs(disk) do result[#result+1]=save end
    return result
end
b:setSaveGamesList()
assert(b:selectedSave().folder=='Sandbox/A')
local cachedDetail=b:selectedSave()
b.detailSave=cachedDetail
query='A';b:rebuild()
assert(b.detailSave==cachedDetail, 'Filtering to the same save must retain prepared preview and inventory details')
b.sortBox.selected=3;b:rebuild()
assert(b.detailSave==cachedDetail and b:selectedSave()==cachedDetail,
    'Sorting must retain details when the selected save is unchanged')
query='no matching save';b:rebuild()
assert(b.detailSave==nil and b:selectedSave()==nil, 'An empty search must release the previous detail selection')
query='';b:rebuild();b.detailSave=b:selectedSave()
b:setSaveGamesList()
assert(b.detailSave==nil, 'An explicit disk refresh must invalidate details even if discovery reuses a save table')
b.sortBox.selected=1
query='B';b:rebuild()
assert(b:selectedSave().folder=='Sandbox/B')
query='';b:rebuild()

-- Back exits directly; the browser has no configuration panel.
MainScreen={instance={bottomPanel=visible(false)}}
b.nativeScreen={}
b:onOptionMouseDown({internal='BACK'})
assert(b.visible==false and MainScreen.instance.bottomPanel:isVisible())
assert(MainScreen.instance.loadScreen==b.nativeScreen and LoadGameScreen.instance==b.nativeScreen)
assert(b.configPanel==nil and b.configButton==nil and b.modSearch==nil)

-- Delete is available directly from the save list.
for _,key in ipairs({'playButton','modsButton','deleteButton'}) do b[key]=visible(false) end
b.renderJoypadNavigateOverlay=function() end
b:render()
assert(b.deleteButton:isVisible(), 'Delete must be visible without More')
query='no matching save';b:rebuild();b:render()
assert(not b.deleteButton:isVisible(), 'Empty selections must not offer Delete')
query='';b:rebuild()

-- Delete callbacks use the original folder even if selection changes later.
b.listbox.selected=2
getText=function(key) return key end
getCore=function() return {getScreenWidth=function() return 1280 end,getScreenHeight=function() return 800 end} end
ISModalDialog={new=function(_,x,y,w,h,text,yesno,target,callback,player,folder)
    local modal=visible(true)
    modal.text=text;modal.width=w;modal.height=h;modal.onclick=callback;modal.param1=folder
    modal.initialise=function() end;modal.addToUIManager=function() end
    modal.setCapture=function() end;modal.setX=function() end;modal.setY=function() end
    return modal
end}
b:onOptionMouseDown({internal='DELETE'})
local modal=b.modal
assert(modal.param1=='Sandbox/B' and modal.text:find(b:selectedSave().saveName or 'Sandbox/B',1,true), 'Delete confirmation must name its bound save')
b.listbox.selected=1
MainScreen={instance={hasSaveFiles=true,loadOption=visible(true),latestSaveOption=visible(true),survivalOption=visible(true)}}
MainScreen.instance.defaultJoypadOption=MainScreen.instance.loadOption
local deleted
deleteSave=function(folder)
    deleted=folder
    for i=#disk,1,-1 do if disk[i].folder==folder then table.remove(disk,i) end end
end
modal.onclick(b,{internal='YES'},modal.param1)
assert(deleted=='Sandbox/B')
assert(#invalidated==1 and invalidated[1]=='Sandbox/B')
assert(#inventoryInvalidated==1 and inventoryInvalidated[1]=='Sandbox/B')
query='B';b:rebuild()
assert(#b.listbox.items==0, 'A deleted save must not reappear after filtering')
query='';b:rebuild()
assert(#b.listbox.items==1)
assert(MainScreen.instance.loadOption:isVisible() and MainScreen.instance.hasSaveFiles, 'Load stays available while saves remain')

local pendingPlay
SaveManagerLoadPrompt={request=function(folder,callback,browser)
    assert(folder=='Sandbox/A' and browser==b)
    pendingPlay=callback
end}
local loaded
MainScreen.continueLatestSave=function(mode,name) loaded={mode,name} end
MainScreen.instance.bottomPanel=visible(false)
b:setVisible(true)
b:clickPlay()
assert(b.visible and not loaded, 'Play must keep the browser open until confirmation')
b.listbox.selected=0
pendingPlay()
assert(not b.visible and MainScreen.instance.bottomPanel.visible)
assert(loaded[1]=='Survival' and loaded[2]=='A', 'Play must load the save named at confirmation time')
b.listbox.selected=1

-- Keyboard shortcuts cannot navigate behind confirmation or fire while typing.
Keyboard={KEY_DOWN=1,KEY_UP=2,KEY_S=3,KEY_DELETE=4,KEY_ESCAPE=5}
local deleteClicks=0
b.deleteButton.forceClick=function() deleteClicks=deleteClicks+1 end
b:keyboard(Keyboard.KEY_DELETE)
assert(deleteClicks==1, 'Delete shortcut must reach the confirmation action')
b.modal=visible(true)
b:keyboard(Keyboard.KEY_S)
b:keyboard(Keyboard.KEY_DELETE)
assert(b.sortBox.selected==1)
assert(deleteClicks==1, 'An open confirmation must block further deletion actions')
b.modal=nil
b.searchEntry.isFocused=function() return true end
b:keyboard(Keyboard.KEY_DELETE)
assert(deleteClicks==1, 'Typing must not trigger Delete')
b.searchEntry.isFocused=function() return false end
b.modal=nil

-- Failed and cancelled deletions keep saves; deleting the last save stays usable.
deleteSave=function() error('permission denied') end
b:onDeleteModalClick({internal='YES'},'Sandbox/A')
assert(b.error:find('permission denied') and #b.saves==1)
deleteSave=function() error('Cancel must not delete') end
b:onDeleteModalClick({internal='NO'},'Sandbox/A')
assert(#b.saves==1)
assert(#invalidated==1,'Failed or cancelled deletion must not invalidate an appearance')
deleteSave=function() disk={} end
b:onDeleteModalClick({internal='YES'},'Sandbox/A')
assert(#b.saves==0 and #b.listbox.items==0)
assert(not MainScreen.instance.loadOption:isVisible(), 'Load must hide after deleting the last save')
assert(not MainScreen.instance.hasSaveFiles)
assert(MainScreen.instance.defaultJoypadOption==MainScreen.instance.survivalOption, 'Controller focus must fall back to New Game')
assert(not MainScreen.instance.latestSaveOption:isVisible())

-- Build the browser with no inherited configuration controls at all. The
-- native constructor is deliberately unavailable so removed UI cannot return.
LoadGameScreen.create=function() error('Native configuration UI must not be created') end
UIFont={Small=1,Medium=2,Large=3}
getTextManager=function() return {getFontHeight=function() return 16 end,MeasureStringX=function(_,_,s) return #s*8 end} end
getTexture=function() return nil end
local function widget(x,y,w,h)
    local o={x=x,y=y,width=w,height=h,items={},selected=1,children={},enable=true}
    function o:initialise() end
    function o:instantiate() end
    function o:removeChild(c) for i=#self.children,1,-1 do if self.children[i]==c then table.remove(self.children,i) end end end
    function o:addChild(c) self.children[#self.children+1]=c;c.parent=self end
    function o:setX(v) self.x=v end
    function o:setY(v) self.y=v end
    function o:setWidth(v) self.width=v end
    function o:setHeight(v) self.height=v end
    function o:setAnchorLeft() end
    function o:setAnchorRight() end
    function o:setAnchorTop() end
    function o:setAnchorBottom() end
    function o:setVisible(v) self.visible=v end
    function o:setEnable(v) self.enable=v end
    function o:setBorderRGBA() end
    function o:setBackgroundRGBA() end
    function o:setTooltip() end
    function o:setSound() end
    function o:setTitle(v) self.title=v end
    function o:setOnMouseDoubleClick() end
    function o:setClearButton() end
    function o:addOption(v) self.items[#self.items+1]=v end
    return o
end
ISLabel={new=function(_,x,y,h,name) local o=widget(x,y,100,h);o.name=name;return o end}
ISTextEntryBox={new=function(_,text,x,y,w,h) return widget(x,y,w,h) end}
ISScrollingListBox={new=function(_,x,y,w,h) return widget(x,y,w,h) end}
ISPanelJoypad={new=function(_,x,y,w,h) return widget(x,y,w,h) end}
ISPanel=ISPanelJoypad
SaveManagerInventoryPanel={new=function() return widget(0,0,200,250) end}
SaveManagerBrandPanel={new=function()
    local o=widget(0,0,200,50)
    function o:setBrands(brands) self.brands=brands end
    return o
end}
ISComboBox={new=function(_,x,y,w,h) return widget(x,y,w,h) end}
ISButton={new=function(_,x,y,w,h,title,target,callback)
    local o=widget(x,y,w,h);o.title=title;o.target=target;o.onclick=callback;return o
end}
local built=setmetatable(widget(0,0,1200,736), {__index=B})
built:create()
assert(built.configPanel==nil and built.configButton==nil and built.modSearch==nil)
assert(built.playButton.internal=='PLAY' and built.deleteButton.internal=='DELETE')
local played=false
built.clickPlay=function() played=true end
built.listbox.items={{item={folder='Sandbox/Test'}}}
built:onOptionMouseDown(built.playButton)
assert(played, 'Play must still use the native loading path without configuration controls')
IsoWorld={getWorldVersion=function() return 250 end}
local maps=true
built.checkMapsAvailable=function() return maps end
local candidate=built.listbox.items[1].item
candidate.worldVersion=250;candidate.mapName='Muldraugh, KY';candidate.gameMode='Sandbox';candidate.playerAlive=true
built:disableBtn();assert(built.playButton.enable and built.deleteButton.enable)
maps=false;built:disableBtn();assert(not built.playButton.enable and built.deleteButton.enable)
maps=true;candidate.worldVersion=251;built:disableBtn();assert(not built.playButton.enable)
candidate.worldVersion=200;built:disableBtn();assert(not built.playButton.enable)
candidate.worldVersion=250;candidate.gameMode='A Really CD DA';candidate.playerAlive=false
built:disableBtn();assert(not built.playButton.enable)
built.listbox.items={};built:disableBtn();assert(not built.playButton.enable and not built.deleteButton.enable)
-- Removed detail controls must not be created or remain in keyboard navigation.
assert(built.modList==nil and built.modSummaryButton==nil)
Keyboard.KEY_TAB=10;Keyboard.KEY_RETURN=11;Keyboard.KEY_Q=12;Keyboard.KEY_E=13
local focused=false
built.searchEntry.isFocused=function() return focused end
built.searchEntry.unfocus=function() focused=false end
built.searchEntry.focus=function() focused=true end
built:keyboard(Keyboard.KEY_TAB);assert(built.keyboardTarget==1 and focused)
built:keyboard(Keyboard.KEY_TAB);assert(built.keyboardTarget==2 and not focused)
built:keyboard(Keyboard.KEY_TAB);assert(built.keyboardTarget==1 and focused)
local rotations=0
built.hasAppearance=true
built.avatar={turnLeftButton={forceClick=function() rotations=rotations-1 end},turnRightButton={forceClick=function() rotations=rotations+1 end}}
built:keyboard(Keyboard.KEY_Q);assert(rotations==0, 'Typing must not rotate the character')
focused=false
built:keyboard(Keyboard.KEY_Q);assert(rotations==-1)
built:keyboard(Keyboard.KEY_E);assert(rotations==0)
-- Prefer the model automatically, ignoring legacy thumbnail preferences.
local snapshot={}
local cached=snapshot
SaveManagerAppearanceStore.enabledForSave=function(save) return save.captureEnabled~=false end
SaveManagerAppearanceStore.read=function() return cached end
SaveManagerAppearanceStore.loadedIDs=function() return {} end
SaveManagerAppearanceStore.readView=function() error('Legacy preferences must be ignored') end
local avatar=visible(false)
local preview=setmetatable({avatar=avatar,previewPreferences={['Sandbox/A']='thumbnail'}}, {__index=B})
SaveManagerAppearance={widget=function(_,value,_,_,_,_,_,existing)
    assert(value==snapshot and existing==avatar);return avatar
end}
local save={folder='Sandbox/A'}
preview:updateAppearance(save);assert(preview.hasAppearance and avatar.visible)
save.captureEnabled=false
preview:updateAppearance(save)
assert(not preview.hasAppearance and not avatar.visible and preview.appearanceReason:find("this save's mods"))
assert(not preview.appearanceRetry, 'Disabled capture must never schedule renderer retries')
save.captureEnabled=true
preview:updateAppearance(save);assert(preview.hasAppearance)
cached=nil;preview:updateAppearance(save);assert(not preview.hasAppearance and not avatar.visible)
cached=snapshot;SaveManagerAppearance.widget=function() return nil end
preview:updateAppearance(save);assert(not preview.hasAppearance and preview.appearanceReason:find('thumbnail'))
-- Fast readiness polling must not rebuild or reread pending outfits.
local calls,reads,loading=0,0,true
now=100000
SaveManagerAppearanceStore.read=function() reads=reads+1;return cached end
preview.layoutDetails=function() end
local asset={isReady=function() return not loading end}
SaveManagerAppearance={widget=function()
    calls=calls+1
    if loading then return nil,'loading',true,{asset} end
    return avatar
end}
preview:updateAppearance(save)
assert(not preview.hasAppearance and preview.appearanceRetry.deadline==120000)
preview:retryAppearance(save);assert(calls==1 and reads==1)
now=100100;preview:retryAppearance(save)
assert(calls==1 and reads==1, 'Pending assets must only be polled, not rebuilt')
loading=false;now=100200;preview:retryAppearance(save)
assert(calls==2 and reads==1 and preview.hasAppearance and preview.appearanceRetry==nil)
loading=true;preview:updateAppearance(save)
for i=1,25 do now=now+1000;preview:retryAppearance(save) end
assert(preview.appearanceRetry==nil and calls==3, 'Readiness polling must stop after twenty seconds')
assert(not preview.appearanceReason:find('loading'), 'Timeout must not keep claiming loading continues')
preview:updateAppearance(save)
local before=calls
preview:retryAppearance({folder='Sandbox/Other'})
assert(preview.appearanceRetry==nil and calls==before, 'Never rebuild the previous selection')
-- A model-backed preview stays covered while loading; it never becomes a thumbnail.
local cover=visible(false)
cover.bringToTop=function(self) self.raised=true end
preview.previewCover=cover
preview.modelAvailable=true;preview.appearanceLoading=true;preview.hasAppearance=false
preview:updateAppearanceCover()
assert(cover.visible and cover.raised)
avatar.saveManagerSnapshot=snapshot;avatar.visible=true
preview.avatar=avatar;preview.hasAppearance=true
preview.appearanceReveal={at=now+500,frames=0}
preview:updateAppearanceCover();now=now+499;preview:updateAppearanceCover()
assert(cover.visible and avatar.visible, 'Native rendering must continue under the cover')
now=now+1;preview:updateAppearanceCover()
assert(not cover.visible and not preview.appearanceLoading and avatar.saveManagerRenderedSnapshot==snapshot)
preview.modelAvailable=false;preview:updateAppearanceCover();assert(not cover.visible)
assert(built.previewButton==nil and B.togglePreview==nil)
print('Save Manager browser state checks passed')

-- Occluded models must stop rendering, with no selection preparation behind
-- the opaque mod-management screen. Closing it uses the normal refresh path.
local covered=setmetatable({avatar=visible(true),previewCover=visible(true),modScreen=visible(true)}, {__index=B})
covered.selectedSave=function() error('No selection work while covered') end
covered:drawDetails({})
assert(not covered.avatar.visible and not covered.previewCover.visible)
local thumbnailLoads=0
getTextureFromSaveDir=function(_,folder) thumbnailLoads=thumbnailLoads+1;return {folder=folder} end
local lazy=setmetatable({modelAvailable=true,hasAppearance=false}, {__index=B})
lazy:loadFallback({folder='Sandbox/Model'})
assert(thumbnailLoads==0, 'A model-backed preview must not load its unused thumbnail')
lazy.modelAvailable=false
lazy:loadFallback({folder='Sandbox/Thumbnail'})
lazy:loadFallback({folder='Sandbox/Thumbnail'})
assert(thumbnailLoads==1 and lazy.preview.folder=='Sandbox/Thumbnail')
print('Occluded rendering pause and fallback-only thumbnail checks passed')
-- The normal close/cancel flow refreshes selection before showing the browser,
-- so the paused native widget can be reused and made visible again.
require=function() end
ISPanelJoypad.derive=function() return {} end
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
local refreshed=false
local host={setSaveGamesList=function() refreshed=true end,setVisible=function(_,v) assert(v and refreshed) end}
local editor=setmetatable({browser=host,search={unfocus=function() end},
    setCapture=function() end,setVisible=function() end}, {__index=SaveManagerModScreen})
editor:finish()
assert(refreshed)
loading=false;preview.modScreen=nil;preview:updateAppearance(save)
assert(avatar.visible and preview.hasAppearance, 'The existing model must resume after a normal overlay close')
print('Preview refresh and native widget resume after overlay close checks passed')

assert(#summaryInvalidated==#inventoryInvalidated, "confirmed deletion must invalidate summary sidecars alongside inventory")

-- Exercise the browser's actual controller handlers without a running game.
local realRequire = require
require = function() end
isDemo = function() return false end
LoadGameScreen = {
    derive = function() return {} end,
}
SaveManagerModel = {}
dofile('42/media/lua/client/SaveManager/UI.lua')
Joypad = { AButton=1, BButton=2, XButton=3, YButton=4, LBumper=5, RBumper=6 }
dofile('42/media/lua/client/SaveManager/Browser.lua')
require = realRequire
local B = SaveManagerBrowser
local clicked = {}
local function button(name)
    return {forceClick=function() clicked[#clicked+1] = name end}
end
local browser = {
    playButton=button('play'), backButton=button('back'),
    modsButton=button('mods'), manageMods=function() clicked[#clicked+1]='mods' end,
    deleteButton={clearJoypadButton=function() end},
    searchEntry={unfocus=function() end},
}
local panel = {browser=browser, parent=browser}
B.onDetailJoypadDown(panel, Joypad.YButton)
B.onDetailJoypadDown(panel, Joypad.XButton)
B.onDetailJoypadDown(panel, Joypad.AButton)
B.onDetailJoypadDown(panel, Joypad.BButton)
assert(table.concat(clicked, ',') == 'mods,play,back')
ISPanelJoypad={onGainJoypadFocus=function(self) self.nativeFocusCalled=true end}
panel.setISButtonForA=function() end
panel.setISButtonForB=function() end
panel.setISButtonForX=function(self,value) self.ISButtonX=value end
panel.setISButtonForY = function(self, value) self.ISButtonY=value end
B.onGainJoypadFocus_child(panel, {})
assert(panel.nativeFocusCalled)
assert(panel.ISButtonY == browser.modsButton, 'Y hint/action must target Manage Mods')
assert(panel.ISButtonX == nil, 'The removed preview toggle must not have an X hint')
clicked={}
B.close(browser)
assert(table.concat(clicked, ',')=='back', 'Close must use the normal browser exit')
-- Controller navigation reaches Delete; A opens confirmation and B exits.
local nav=setmetatable({}, {__index=B})
for _,name in ipairs({'listbox','searchEntry','sortBox','backButton','deleteButton','modsButton','playButton','closeButton'}) do
    nav[name]=button(name)
end
nav.selectedSave=function() return {} end
nav:onJoypadNavigateStart_Descendant()
assert(nav.listbox.joypadNavigate.down==nav.deleteButton)
assert(nav.deleteButton.joypadNavigate.up==nav.listbox)
clicked={}
nav:onJoypadDown_Descendant(nav.deleteButton,Joypad.AButton,{})
nav:onJoypadDown_Descendant(nav.deleteButton,Joypad.BButton,{})
assert(table.concat(clicked,',')=='deleteButton,backButton')
assert(nav.deleteButton.joypadNavigate.right==nav.modsButton)
assert(nav.listbox.joypadNavigate.right==nav.listbox)
assert(nav.modsButton.joypadNavigate.up==nav.listbox)
nav.hasAppearance=true;nav.avatar={};nav:onJoypadNavigateStart_Descendant()
assert(nav.listbox.joypadNavigate.right==nav.avatar)
assert(nav.avatar.joypadNavigate.down==nav.modsButton)
assert(nav.playButton.joypadNavigate.up==nav.avatar)
nav.inventoryPanel={}
nav:onJoypadNavigateStart_Descendant()
assert(nav.avatar.joypadNavigate.right==nav.inventoryPanel)
assert(nav.sortBox.joypadNavigate.right==nav.inventoryPanel)
assert(nav.inventoryPanel.joypadNavigate.down==nav.modsButton)
nav.brandPanel={};nav.brandingHeight=54
nav:onJoypadNavigateStart_Descendant()
assert(nav.sortBox.joypadNavigate.right==nav.brandPanel)
assert(nav.brandPanel.joypadNavigate.down==nav.inventoryPanel and nav.inventoryPanel.joypadNavigate.up==nav.brandPanel)
nav.brandingHeight=0
nav:onJoypadNavigateStart_Descendant()
assert(nav.sortBox.joypadNavigate.right==nav.inventoryPanel and nav.inventoryPanel.joypadNavigate.up==nav.sortBox)
nav.inventoryPanel=nil
clicked={}
nav:onJoypadDown_Descendant(nav.sortBox,Joypad.BButton,{})
assert(table.concat(clicked,',')=='backButton', 'B must also work after navigating to Sort')
assert(B.checkRotationTriggers==nil, 'Triggers must not rotate the preview')
assert(B.onJoypadButtonReleased==nil and B.onJoypadButtonReleased_Descendant==nil,
    'Bumper release handling must remain native')
assert(B.togglePreview==nil and B.checkPreviewTrigger==nil, 'Preview switching must stay removed')
local opened = false
local selectedBrowser = {
    selectedSave=function() return {folder='Sandbox/Selected'} end,
    searchEntry={unfocus=function() end},
    modBackdrop={setWidth=function() end,setHeight=function() end,setVisible=function() end},
    modScreen={open=function(_,save) opened=save.folder end},
}
B.manageMods(selectedBrowser)
assert(opened=='Sandbox/Selected', 'Manage Mods must open the custom editor for the selected save')
opened=false
selectedBrowser.selectedSave=function() return nil end
B.manageMods(selectedBrowser)
assert(not opened, 'An empty selection must not open mods')
-- Check overlay X toggles, Y applies, and B cancels using actual handler.
require=function() end
ISPanelJoypad={derive=function() return {} end}
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
local routed={toggleButton=button('toggle'),applyButton=button('apply'),cancel=function() clicked[#clicked+1]='cancel' end}
clicked={}
SaveManagerModScreen.controller(routed,Joypad.XButton,{})
SaveManagerModScreen.controller(routed,Joypad.YButton,{})
SaveManagerModScreen.controller(routed,Joypad.BButton,{})
assert(table.concat(clicked,',')=='toggle,apply,cancel')
-- Workshop uses the game's overlay API and the exact metadata ID.
local P=SaveManagerModScreen
local workshopID='12345678901234567890'
local workshop=setmetatable({list={selected=1,items={{item={data={modInfo={getWorkshopID=function() return workshopID end}}}}}}}, {__index=P})
local overlay=true
isSteamOverlayEnabled=function() return overlay end
local openedID,openCount=nil,0
activateSteamOverlayToWorkshopItem=function(id) openedID=id;openCount=openCount+1 end
workshop:openWorkshop()
assert(openedID==workshopID and openCount==1)
overlay=false;workshop:openWorkshop();assert(openCount==1)
overlay=true
for _,id in ipairs({'','0','not-an-id'}) do workshopID=id;workshop:openWorkshop() end
workshopID=nil;workshop:openWorkshop();assert(openCount==1)
workshop.list.items={{item={id='missing'}}};workshop:openWorkshop();assert(openCount==1)
workshop.list.items={};workshop:openWorkshop();assert(openCount==1)
-- Review and Workshop shortcuts remain separate from Apply.
Keyboard={KEY_C=1,KEY_W=2}
local shortcuts={search={isFocused=function() return false end},reviewButton=button('review'),workshopButton=button('workshop')}
clicked={};P.keyboard(shortcuts,Keyboard.KEY_C);P.keyboard(shortcuts,Keyboard.KEY_W)
assert(table.concat(clicked,',')=='review,workshop')
shortcuts.search.isFocused=function() return true end
P.keyboard(shortcuts,Keyboard.KEY_C);P.keyboard(shortcuts,Keyboard.KEY_W)
assert(table.concat(clicked,',')=='review,workshop', 'Typing must not open Review or Steam')
local navigation={}
for _,name in ipairs({'list','detailPanel','toggleButton','workshopButton','filterButton','reviewButton','applyButton','cancelButton','search'}) do navigation[name]={} end
P.onJoypadNavigateStart_Descendant(navigation)
assert(navigation.detailPanel.joypadNavigate.down==navigation.toggleButton)
assert(navigation.toggleButton.joypadNavigate.down==navigation.workshopButton)
assert(navigation.workshopButton.joypadNavigate.down==navigation.reviewButton)
assert(navigation.filterButton.joypadNavigate.right==navigation.reviewButton)
assert(navigation.reviewButton.joypadNavigate.right==navigation.applyButton)
navigation.vanillaButton={};navigation.presetsButton={};navigation.closeButton={}
P.onJoypadNavigateStart_Descendant(navigation)
assert(navigation.presetsButton.joypadNavigate.up==navigation.vanillaButton)
assert(navigation.vanillaButton.joypadNavigate.right==navigation.closeButton)
assert(navigation.closeButton.joypadNavigate.down==navigation.detailPanel)
Keyboard.KEY_V=3;shortcuts.vanillaButton=button('vanilla')
P.keyboard(shortcuts,Keyboard.KEY_V)
assert(#clicked==2,'Typing V in mod search must not open vanilla')
shortcuts.search.isFocused=function() return false end
P.keyboard(shortcuts,Keyboard.KEY_V);assert(clicked[#clicked]=='vanilla')
print('Save Manager controller routing checks passed')

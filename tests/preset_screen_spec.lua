local realRequire=require
require=function() end
UIFont={Small='small',Medium='medium',Large='large'}
local sw,sh,font=1280,800,16
getCore=function() return {getScreenWidth=function() return sw end,getScreenHeight=function() return sh end} end
getTextManager=function() return {
    getFontHeight=function() return font end,
    MeasureStringX=function(_,_,value) return #value*font/2 end,
} end
getTexture=function() return nil end
local Widget={}
function Widget:derive() return setmetatable({}, {__index=self}) end
function Widget:new(x,y,w,h)
    local o=setmetatable({x=x,y=y,width=w,height=h,items={},selected=1,children={},enable=true}, {__index=self})
    return o
end
function Widget:initialise() end
function Widget:instantiate()
    self.instantiated=true
    if self.createChildren then self:createChildren() end
end
function Widget:addChild(child)
    self.children[#self.children+1]=child
    if not child.instantiated then child:instantiate() end
end
function Widget:setX(v) self.x=v end
function Widget:setY(v) self.y=v end
function Widget:setWidth(v) self.width=v end
function Widget:setHeight(v) self.height=v end
function Widget:setAnchorTop() end
function Widget:setAnchorBottom() end
function Widget:setAnchorLeft() end
function Widget:setAnchorRight() end
function Widget:setWantMouseEvents(v) self.wantMouseEvents=v end
function Widget:setEnable(v) self.enable=v end
function Widget:setBorderRGBA() end
function Widget:setBackgroundRGBA() end
function Widget:setOnMouseDoubleClick(target,callback) self.double=function() callback(target) end end
function Widget:addItem(label,item) self.items[#self.items+1]={item=item,index=#self.items+1} end
function Widget:clear() self.items={};self.selected=1 end
function Widget:ensureVisible() end
function Widget:prerender() end
function Widget:drawText() end
function Widget:setVisible(v) self.visible=v end
function Widget:isVisible() return self.visible end
function Widget:bringToTop() end
function Widget:onGainJoypadFocus() end
function Widget:setISButtonForA(v) self.hintA=v end
function Widget:setISButtonForB(v) self.hintB=v end
function Widget:setCapture(v) self.capture=v end
function Widget:setAlwaysOnTop(v) self.onTop=v end
function Widget:addToUIManager() end
function Widget:setValidateFunction(target,callback) self.validate=function(name) return callback(target,name) end end
ISPanelJoypad=Widget
ISScrollingListBox=Widget
ISButton=Widget:derive()
function ISButton:new(x,y,w,h,title,target,callback)
    local o=Widget.new(self,x,y,w,h)
    o.title=title;o.forceClick=function(button) if button.enable then callback(target,button) end end
    return o
end
local function modal(textBox,x,y,w,h,prompt,default,target,callback)
    local m=Widget:new(x,y,w,h)
    m.prompt=prompt;m.value=default
    m.entry={getText=function() return m.value end}
    m.submit=function(_,internal) callback(target,{internal=internal,parent=m}) end
    return m
end
ISTextBox={new=function(_,x,y,w,h,prompt,default,target,callback) return modal(true,x,y,w,h,prompt,default,target,callback) end}
ISModalDialog={new=function(_,x,y,w,h,prompt,yesno,target,callback) return modal(false,x,y,w,h,prompt,nil,target,callback) end}
Joypad={AButton=1,BButton=2,XButton=3,YButton=4}
Keyboard={KEY_ESCAPE=1,KEY_RETURN=2,KEY_UP=3,KEY_DOWN=4,KEY_Y=5,KEY_X=6,KEY_P=7,KEY_TAB=8}
local focused
updateJoypadFocus=function(data) focused=data.focus end
SandboxOptions={isValidPresetName=function() return true end}
dofile('42/media/lua/client/SaveManager/UI.lua')
dofile('42/media/lua/client/SaveManager/ModPresets.lua')
dofile('42/media/lua/client/SaveManager/PresetScreen.lua')
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
local library={presets={Beta={'missing'},Alpha={'one'}}}
local writes,writeFailure={},nil
SaveManagerModPresets.read=function() return library end
SaveManagerModPresets.write=function(name,ids,overwrite)
    if writeFailure then return false,'write failed' end
    if ids and library.presets[name] and not overwrite then return false,'exists' end
    writes[#writes+1]={name=name,ids=ids,overwrite=overwrite}
    library.presets[name]=ids
    return true
end
local reviewed,loaded,applied,finished=0,nil,0,0
local draft={'draft','missing'}
local editor={width=1080,height=656,joyfocus={},presetsButton={},search={unfocus=function() end},
    session={model={mods={one={name='Installed mod',isAvailable=true},disabled={name='Unavailable mod',isAvailable=false}}},
        presetIDs=function() return {table.unpack(draft)} end,
        loadPreset=function(_,ids) loaded=ids;return true,1,2 end},
    review=function() reviewed=reviewed+1 end}
local panel=SaveManagerPresetScreen:new(editor)
panel:initialise();panel:instantiate();editor.presetScreen=panel
panel:open();panel:prerender()
assert(panel.wantMouseEvents and panel.list.items[1].item.name=='Alpha' and focused==panel.list)
panel.list:onGainJoypadFocus(editor.joyfocus)
assert(panel.list.hintA==panel.loadButton and panel.list.hintB==panel.backButton)
panel:onJoypadNavigateStart_Descendant()
assert(panel.list.joypadNavigate.right==panel.preview and panel.preview.joypadNavigate.left==panel.list)
assert(panel.deleteButton.joypadNavigate.right==panel.backButton)
assert(panel.loadButton.joypadNavigate.right==panel.saveButton and panel.saveButton.joypadNavigate.down==panel.backButton)
assert(panel.preview.items[1].item.name=='Installed mod' and panel.previewSummary=='1 mod')
panel.list.selected=2;panel:prerender()
assert(panel.preview.items[1].item.id=='missing' and panel.preview.items[1].item.status=='Missing')
assert(panel.previewSummary=='1 mod  /  1 missing' and #writes==0 and loaded==nil)
panel.list.selected=1;panel:prerender()
for _,size in ipairs({{880,629,1024,768},{1080,656,1280,800},{1080,680,1920,1080}}) do
    editor.width,editor.height,sw,sh=table.unpack(size)
    for _,fontSize in ipairs({16,22}) do
        font=fontSize;panel:layout()
        for _,child in ipairs(panel.children) do
            assert(child.x>=0 and child.y>=0 and child.width>0 and child.height>0)
            assert(child.x+child.width<=panel.width and child.y+child.height<panel.height-74)
        end
        assert(panel.list.x+panel.list.width<panel.preview.x)
        assert(panel.preview.y+panel.preview.height<panel.loadButton.y)
        assert(panel.list.y+panel.list.height<panel.loadButton.y)
        assert(panel.loadButton.x+panel.loadButton.width<panel.saveButton.x)
        assert(panel.loadButton.y+panel.loadButton.height<panel.importButton.y)
        assert(panel.deleteButton.x+panel.deleteButton.width<panel.backButton.x)
    end
end
-- Large libraries and selected contents stay scrollable without writes or
-- dependency activation. Repeated frames retain the cached preview rows.
local originalLibrary=library
library={presets={}}
local ids={'disabled','missing','one'}
for i=1,100 do
    local id='mod-'..i
    ids[#ids+1]=id
    editor.session.model.mods[id]={name='Installed '..i,isAvailable=true}
    library.presets['Preset '..i]={id}
end
library.presets['Selected']=ids
panel:refresh('Selected');panel:prerender()
assert(#panel.list.items==101 and #panel.preview.items==103)
assert(panel.previewSummary=='103 mods  /  1 missing  /  1 unavailable')
assert(not panel.preview.items[1].item.available and not panel.preview.items[2].item.available)
local cached=panel.preview.items[1]
for i=1,60 do panel:prerender() end
assert(panel.preview.items[1]==cached and #writes==0 and loaded==nil)
panel:keyboard(Keyboard.KEY_TAB);panel:keyboard(Keyboard.KEY_DOWN)
assert(focused==panel.preview and panel.preview.selected==2)
panel:keyboard(Keyboard.KEY_TAB);assert(focused==panel.list)
library.presets.Empty={};panel:refresh('Empty');panel:prerender()
assert(#panel.preview.items==0 and panel.previewSummary=='0 mods')
library=originalLibrary;panel:refresh('Alpha')
-- Dialogs bind draft content and preset names, block background actions and
-- preserve focus through the text-input -> overwrite-confirmation transition.
panel:focus(panel.preview);assert(panel.keyboardPreview)
panel.saveButton:forceClick()
local entry=panel.modal
assert(entry.capture and entry.onTop and focused==entry and entry.validate('Valid'))
draft={'changed later'}
panel:keyboard(Keyboard.KEY_ESCAPE);panel:controller(Joypad.AButton,{})
panel.list:double();panel:close()
assert(panel.modal==entry and loaded==nil and panel.visible and #writes==0)
entry:submit('OK')
local confirmation=panel.modal
assert(confirmation and focused==confirmation and #writes==0)
confirmation:submit('YES')
assert(#writes==1 and writes[1].name=='Alpha' and writes[1].ids[1]=='draft' and writes[1].ids[2]=='missing')
assert(focused==panel.list and not panel.keyboardPreview and panel.modal==nil and reviewed==0)
panel.deleteButton:forceClick();panel.list.selected=2
panel.modal:submit('NO');assert(#writes==1)
panel.list.selected=1;panel.deleteButton:forceClick();panel.list.selected=2
panel.modal:submit('YES')
assert(#writes==2 and writes[2].name=='Alpha' and not library.presets.Alpha)
panel.importButton:forceClick();entry=panel.modal;entry.value='Imported:one;missing;\n';entry:submit('OK')
assert(#writes==3 and library.presets.Imported[2]=='missing' and panel:selectedPreset().name=='Imported')
panel.importButton:forceClick();entry=panel.modal;entry.value='invalid';entry:submit('OK')
assert(#writes==3 and panel.message and panel.modal==nil)
local copied
Clipboard={setClipboard=function(value) copied=value end}
panel.exportButton:forceClick();assert(copied=='Imported:one;missing;\n' and #writes==3)
writeFailure=true
panel.saveButton:forceClick();entry=panel.modal;entry.value='Fail';entry:submit('OK')
assert(panel.message=='write failed' and #writes==3 and panel.visible)
writeFailure=nil
-- Parent shortcuts and pointer callbacks cannot apply/discard/toggle behind it.
local routed=setmetatable({presetScreen=panel,session=editor.session,search={isFocused=function() return false end},
    applyButton={forceClick=function() applied=applied+1 end}}, {__index=SaveManagerModScreen})
routed.session.apply=function() applied=applied+1 end
SaveManagerModScreen.keyboard(routed,Keyboard.KEY_Y)
SaveManagerModScreen.controller(routed,Joypad.YButton,{})
SaveManagerModScreen.apply(routed);SaveManagerModScreen.finish(routed);SaveManagerModScreen.toggle(routed)
assert(applied==0)
panel.loadButton:forceClick()
assert(not panel.visible and loaded==library.presets.Imported and reviewed==1)
assert(editor.notice:find('1 missing / 2 could not enable',1,true) and #writes==3)
panel:open();panel:keyboard(Keyboard.KEY_ESCAPE)
assert(not panel.visible and focused==editor.presetsButton)
-- Failure keeps the panel open and never opens Review.
editor.session.loadPreset=function() return false,'activation error' end
panel:open();panel.loadButton:forceClick()
assert(panel.visible and reviewed==1 and panel.message:find('activation error',1,true))
SaveManagerModPresets.read=function() return nil,'read failed' end
panel:open();panel:prerender()
assert(not panel.loadButton.enable and not panel.saveButton.enable and not panel.importButton.enable)
assert(panel.message=='read failed')
print('Preset panel actions, confirmations, modal input, controller focus and layout checks passed')

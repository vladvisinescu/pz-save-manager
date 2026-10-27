local realRequire=require
require=function() end
UIFont={Small='small',Medium='medium',Large='large'}
local font=16
getTextManager=function() return {
    getFontHeight=function(_,f) return font+(f=='large' and 8 or (f=='medium' and 4 or 0)) end,
    MeasureStringX=function(_,_,value) return #value*font/2 end,
} end
getTexture=function() return {} end
local W={}
function W:derive() return setmetatable({}, {__index=self}) end
function W:new(x,y,w,h)
    return setmetatable({x=x,y=y,width=w,height=h,items={},selected=1,children={},enable=true}, {__index=self})
end
function W:initialise() end
function W:instantiate()
    if self.instantiated then return end
    self.instantiated=true
    if self.createChildren then self:createChildren() end
end
function W:addChild(child) self.children[#self.children+1]=child;child.parent=self;child:instantiate() end
function W:setX(v) self.x=v end
function W:setY(v) self.y=v end
function W:setWidth(v) self.width=v end
function W:setHeight(v) self.height=v end
function W:setAnchorTop() end
function W:setAnchorBottom() end
function W:setAnchorLeft() end
function W:setAnchorRight() end
function W:setWantMouseEvents(v) self.wantMouseEvents=v end
function W:setEnable(v) self.enable=v end
function W:setCapture(v) self.capture=v end
function W:setBorderRGBA() end
function W:setBackgroundRGBA() end
function W:setTitle(v) self.title=v end
function W:setTooltip(v) self.tooltip=v end
function W:setImage(v) self.image=v end
function W:forceImageSize(w,h) self.iconWidth=w;self.iconHeight=h end
function W:setVisible(v) self.visible=v end
function W:isVisible() return self.visible end
function W:bringToTop() end
function W:onGainJoypadFocus() end
function W:setISButtonForB(v) self.hintB=v end
function W:prerender() end
local drawn={}
function W:drawText(value,x,y,r,g,b,a,fontName)
    drawn[#drawn+1]={value=value,x=x,y=y,width=getTextManager():MeasureStringX(fontName,value)}
end
function W:drawRect() end
function W:drawRectBorder() end
function W:addItem(label,item) self.items[#self.items+1]={item=item,index=#self.items+1} end
function W:clear() self.items={};self.selected=1 end
function W:ensureVisible(v) self.ensured=v end
ISPanelJoypad=W
ISScrollingListBox=W
ISButton=W:derive()
function ISButton:new(x,y,w,h,title,target,callback)
    local o=W.new(self,x,y,w,h)
    o.title=title;o.forceClick=function() callback(target) end
    return o
end
Joypad={AButton=1,BButton=2,XButton=3,YButton=4}
Keyboard={KEY_ESCAPE=1,KEY_RETURN=2,KEY_UP=3,KEY_DOWN=4,KEY_Y=5,KEY_X=6,KEY_P=7}
local focused
updateJoypadFocus=function(data) focused=data.focus end
dofile('42/media/lua/client/SaveManager/UI.lua')
dofile('42/media/lua/client/SaveManager/NewModsScreen.lua')
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire
local acknowledgments,ackError=0,nil
SaveManagerNewMods={acknowledge=function(ids)
    assert(ids.one and ids.two)
    acknowledgments=acknowledgments+1
    return {},ackError
end}
local rows={
    {id='one',name='One',active=false,available=true},
    {id='two',name='Two',active=true,available=true},
}
local editor={width=1080,height=656,list={},joyfocus={},search={unfocus=function() end},
    session={newMods={one=true,two=true},rows=function(_,query,filter) assert(query=='' and filter==5);return rows end}}
local panel=SaveManagerNewModsScreen:new(editor)
panel:initialise();panel:instantiate();editor.newModsScreen=panel
panel:open();assert(panel.visible and focused==panel.list and panel.wantMouseEvents)
panel.list:onGainJoypadFocus(editor.joyfocus)
assert(panel.list.hintB==panel.closeButton and panel.list.drawBorder)
assert(#panel.dialog.children==2 and panel.closeButton.width==52 and panel.closeButton.iconWidth==30,
    'Only a list and a large X, with no review/dismiss buttons')
panel:onJoypadNavigateStart_Descendant()
assert(panel.list.joypadNavigate.right==panel.closeButton and panel.closeButton.joypadNavigate.down==panel.list)
assert(panel:onMouseDown() and panel:onMouseUp() and panel:onMouseWheel())
local function closed()
    assert(not panel.visible and focused==editor.list and acknowledgments>0)
end
panel:keyboard(Keyboard.KEY_DOWN);assert(panel.list.selected==2 and panel.list.ensured==2)
panel:keyboard(Keyboard.KEY_ESCAPE);closed()
panel:open();panel:controller(Joypad.BButton,editor.joyfocus);closed()
panel:open();panel.closeButton:forceClick();closed()
panel:open();panel.closeButton:onJoypadDown(Joypad.AButton,editor.joyfocus);closed()
-- A/X/Y do not activate anything while the overlay owns the list.
panel:open();local before=acknowledgments
for _,button in ipairs({Joypad.AButton,Joypad.XButton,Joypad.YButton}) do panel.list:onJoypadDown(button,editor.joyfocus) end
assert(panel.visible and acknowledgments==before)
-- All parent keyboard shortcuts and direct mouse/controller callbacks are
-- blocked. Esc/B close only the arrival summary, never the editor or draft.
local actions=0
setmetatable(editor,{__index=SaveManagerModScreen})
editor.session.apply=function() actions=actions+1 end
editor.toggleButton={forceClick=function() actions=actions+1 end}
editor.applyButton=editor.toggleButton;editor.reviewButton=editor.toggleButton;editor.presetsButton=editor.toggleButton
editor.search.isFocused=function() return true end
for _,key in ipairs({Keyboard.KEY_Y,Keyboard.KEY_X,Keyboard.KEY_P,Keyboard.KEY_RETURN}) do editor:keyboard(key) end
editor:controller(Joypad.YButton,editor.joyfocus)
editor:onGainJoypadFocus(editor.joyfocus);assert(focused==panel.list)
editor:apply();editor:toggle();editor:finish();editor:openPresets();editor:review();editor:openWorkshop();editor:cycleFilter()
assert(actions==0 and panel.visible)
editor:keyboard(Keyboard.KEY_ESCAPE);closed()
panel:open();editor:controller(Joypad.BButton,editor.joyfocus);closed()
panel:open();editor:onJoypadDown_Descendant(editor.search,Joypad.BButton,editor.joyfocus);closed()
ackError='Could not save new-mod history'
panel:open();panel:close();closed();assert(editor.notice==ackError)
ackError=nil
-- A later discovery must not change the batch bound to the visible summary.
panel:open();editor.session.newMods.three=true
SaveManagerNewMods.acknowledge=function(ids) assert(not ids.three);return {} end
panel:close()

local function contained(child,parent)
    assert(child.x>=0 and child.y>=0 and child.width>0 and child.height>0)
    assert(child.x+child.width<=parent.width and child.y+child.height<=parent.height)
end
for _,size in ipairs({{880,629},{1080,656},{1080,680}}) do
    editor.width,editor.height=table.unpack(size)
    for _,f in ipairs({16,22}) do
        font=f
        for _,count in ipairs({1,3,100}) do
            rows={}
            for i=1,count do rows[i]={id='some.long-mod-id-'..i,name=string.rep('Long name ',15),available=true,active=i%2==0} end
            panel:open();contained(panel.dialog,panel);contained(panel.list,panel.dialog);contained(panel.closeButton,panel.dialog)
            assert(panel.list.y>panel.closeButton.y+panel.closeButton.height)
            assert(panel.list.height>=panel.list.itemheight)
            assert(panel.list.height<=6*panel.list.itemheight+1)
            drawn={};SaveManagerNewModsScreen.drawRow(panel.list,0,{item=rows[1]})
            for _,label in ipairs(drawn) do assert(label.x>=0 and label.x+label.width<=panel.list.width) end
            assert(drawn[1].x+drawn[1].width<drawn[3].x, 'Names and state columns must not overlap')
            assert(drawn[2].x+drawn[2].width<drawn[3].x, 'IDs and state columns must not overlap')
        end
    end
end
-- Opening a fresh editor with arrivals chooses the New mods view before the
-- summary opens, so closing it immediately exposes those individual toggles.
rows={{id='one',name='One',active=false,available=true}}
local opened={filterButton={},search={setText=function() end},list=W:new(0,0,400,400),
    toggleButton=W:new(),applyButton=W:new(),reviewButton=W:new(),workshopButton=W:new(),presetsButton=W:new(),
    setCapture=W.setCapture,setVisible=W.setVisible,layout=function() end}
setmetatable(opened,{__index=SaveManagerModScreen})
local openOrder={}
opened.refresh=function(self) openOrder[#openOrder+1]='rows';assert(self.filter==5) end
opened.newModsScreen={setVisible=function() end,open=function() openOrder[#openOrder+1]='summary' end}
SaveManagerModSession={new=function() return {newModsPopup=true,rows=function() return rows end} end}
opened:open({folder='Sandbox/Test'},{})
assert(opened.capture and opened.visible and table.concat(openOrder,',')=='rows,summary')
-- Arrival badges reserve their own column beside clipped, long mod names.
local list=W:new(0,0,420,400);list.itemheight=78
drawn={}
SaveManagerModScreen.drawRow(list,0,{index=1,item={id='one',name=string.rep('Long mod name ',20),
    isNew=true,available=true,active=false,data={}}})
assert(drawn[1].value=='NEW' and drawn[2].x+drawn[2].width<=drawn[1].x)
print('New-mod overlay X/Escape/B, input isolation, focus, scrollable large batches and font/resolution layout checks passed')

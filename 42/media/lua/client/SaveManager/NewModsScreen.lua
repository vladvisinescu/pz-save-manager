require "ISUI/ISPanelJoypad"
require "ISUI/ISScrollingListBox"
require "ISUI/ISButton"
require "SaveManager/NewMods"
require "SaveManager/UI"

SaveManagerNewModsScreen=ISPanelJoypad:derive("SaveManagerNewModsScreen")
local P=SaveManagerNewModsScreen
local text,rect=SaveManagerUI.clipped,SaveManagerUI.bounds
function P:new(editor)
    local o=ISPanelJoypad.new(self,0,0,editor.width,editor.height)
    o.editor=editor
    o:setWantMouseEvents(true)
    o.backgroundColor={r=0,g=0,b=0,a=0.65}
    o.borderColor={r=0,g=0,b=0,a=0}
    return o
end
function P:createChildren()
    self.dialog=ISPanelJoypad:new(0,0,600,400)
    self.dialog:initialise();self:addChild(self.dialog)
    self.dialog.backgroundColor={r=0.075,g=0.105,b=0.080,a=1}
    self.dialog.borderColor={r=0.36,g=0.42,b=0.37,a=1}
    self.dialog.prerender=function(panel)
        ISPanelJoypad.prerender(panel)
        local count=#self.list.items
        text(panel,count..(count==1 and " new mod detected" or " new mods detected"),24,24,panel.width-112,UIFont.Large)
        text(panel,self.editor.globalMode and "Available to enable" or "Available to add to your saves",24,36+getTextManager():getFontHeight(UIFont.Large),panel.width-48,UIFont.Small,0.67,0.72,0.68)
    end
    self.list=ISScrollingListBox:new(24,96,552,270)
    self.list:initialise();self.dialog:addChild(self.list)
    self.list.drawBorder=true
    self.list.borderColor={r=0.36,g=0.42,b=0.37,a=1}
    self.list.backgroundColor={r=0.06,g=0.085,b=0.065,a=1}
    self.list.doDrawItem=P.drawRow
    self.list.onJoypadDown=function(_,button,data) self:controller(button,data) end
    self.list.onGainJoypadFocus=function(list,data)
        ISPanelJoypad.onGainJoypadFocus(list,data)
        list:setISButtonForB(self.closeButton)
    end
    self.closeButton=ISButton:new(0,0,52,52,"X",self,P.close)
    self.closeButton:initialise();self.dialog:addChild(self.closeButton)
    SaveManagerUI.styleButton(self.closeButton)
    SaveManagerUI.setCloseIcon(self.closeButton)
    self.closeButton.font=UIFont.Large
    if self.closeButton.image then self.closeButton:forceImageSize(30,30) end
    self.closeButton:setTooltip("Close (Escape / B)")
    self.closeButton.onJoypadDown=function(button,pressed,data)
        if pressed==Joypad.AButton then button:forceClick() else self:controller(pressed,data) end
    end
    self:layout()
end
function P:layout()
    rect(self,0,0,self.editor.width,self.editor.height)
    local large=getTextManager():getFontHeight(UIFont.Large)
    local medium=getTextManager():getFontHeight(UIFont.Medium)
    local small=getTextManager():getFontHeight(UIFont.Small)
    self.list.itemheight=math.max(64,medium+small+22)
    local width=math.min(620,self.width-48)
    local top=large+small+66
    local height=math.min(self.height-48,top+math.max(1,math.min(6,#self.list.items))*self.list.itemheight+24)
    rect(self.dialog,math.floor((self.width-width)/2),math.floor((self.height-height)/2),width,height)
    rect(self.closeButton,width-68,16,52,52)
    rect(self.list,24,top,width-48,height-top-24)
end
function P.drawRow(list,y,item)
    local row=item.item
    local status=row.active and "Enabled" or "Disabled"
    if not row.available then status="Unavailable"
    elseif row.data and row.data.isIncompatible then status="Conflict" end
    local statusWidth=SaveManagerUI.measure(UIFont.Small,status)
    local right=list.width-28
    text(list,row.name,12,y+10,right-statusWidth-28,UIFont.Medium)
    text(list,row.id,12,y+16+getTextManager():getFontHeight(UIFont.Medium),right-statusWidth-28,UIFont.Small,0.67,0.72,0.68)
    text(list,status,right-statusWidth,y+(list.itemheight-getTextManager():getFontHeight(UIFont.Small))/2,statusWidth,UIFont.Small,0.67,0.72,0.68)
    list:drawRect(0,y+list.itemheight-1,list.width,1,0.7,0.36,0.42,0.37)
    return y+list.itemheight
end
function P:open()
    self.list:clear()
    for _,row in ipairs(self.editor.session:rows("",5)) do self.list:addItem(row.id,row) end
    if #self.list.items==0 then return end
    self.batch={}
    for id in pairs(self.editor.session.newMods or {}) do self.batch[id]=true end
    self.editor.search:unfocus()
    self:layout();self:setVisible(true);self:bringToTop()
    self.joyfocus=self.editor.joyfocus
    if self.joyfocus then self.joyfocus.focus=self.list;updateJoypadFocus(self.joyfocus) end
end
function P:close()
    local _,err=SaveManagerNewMods.acknowledge(self.batch or {})
    if err then self.editor.notice=err end
    self:setVisible(false)
    if self.joyfocus then self.joyfocus.focus=self.editor.list;updateJoypadFocus(self.joyfocus) end
end
function P:keyboard(key)
    if key==Keyboard.KEY_ESCAPE then self:close()
    elseif key==Keyboard.KEY_UP or key==Keyboard.KEY_DOWN then
        self.list.selected=math.max(1,math.min(#self.list.items,self.list.selected+(key==Keyboard.KEY_UP and -1 or 1)))
        if #self.list.items>0 then self.list:ensureVisible(self.list.selected) end
    end
end
function P:controller(button,data)
    if button==Joypad.BButton then self:close() end
end
function P:onJoypadNavigateStart_Descendant()
    self.list.joypadNavigate={up=self.closeButton,right=self.closeButton}
    self.closeButton.joypadNavigate={down=self.list,left=self.list}
end
function P:onJoypadDown_Descendant(child,button,data) self:controller(button,data) end
function P:render()
    ISPanelJoypad.render(self)
    self:renderJoypadNavigateOverlay(0)
end
function P:onMouseDown() return true end
function P:onMouseUp() return true end
function P:onMouseWheel() return true end

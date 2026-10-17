require "ISUI/ISPanelJoypad"
require "ISUI/ISToolTip"
require "SaveManager/Inventory"
require "SaveManager/UI"
SaveManagerInventoryPanel=ISPanelJoypad:derive("SaveManagerInventoryPanel")
local P,I,U=SaveManagerInventoryPanel,SaveManagerInventory,SaveManagerUI
local colors={[0]={0.57,0.55,0.39},{0.54,0.43,0.27},{0.34,0.49,0.39},{0.30,0.43,0.49}}
function P:new(browser)
    local o=ISPanelJoypad.new(self,0,0,200,250)
    o.browser=browser;o.offset=0;o.selected=0;o.textures={}
    o.backgroundColor={r=0.025,g=0.035,b=0.03,a=0.85}
    o.borderColor={r=0.22,g=0.28,b=0.24,a=0.65}
    return o
end
function P:setSnapshot(snapshot)
    self:hoverName(nil);self.hoverActive=false
    self.snapshot=snapshot;self.offset=0;self.selected=0;self.textures={};self.layoutWidth=nil
    for _,entry in ipairs(snapshot and snapshot.entries or {}) do
        local ok,texture=pcall(getTexture,entry.icon)
        self.textures[entry]=ok and texture or false
    end
end
function P:refreshLayout()
    local line=getTextManager():getFontHeight(UIFont.Small)
    self.top=line+16;self.bottom=self.height-10
    self.viewport=math.max(1,self.bottom-self.top)
    if self.layoutWidth~=self.width or self.layoutLine~=line then
        self.cell=math.max(32,line+12)
        local columns=math.max(1,math.floor((self.width-24)/self.cell))
        self.tiles,self.sections,self.contentHeight=I.layout(self.snapshot and self.snapshot.entries,columns,self.cell,line)
        self.layoutWidth=self.width;self.layoutLine=line
    end
    self.offset=math.max(0,math.min(self.offset,math.max(0,self.contentHeight-self.viewport)))
end
function P:selectItem(index)
    self:refreshLayout()
    self.selected=math.max(0,math.min(#self.tiles,index))
    local tile=self.tiles[self.selected]
    if tile then
        if tile.y<self.offset then self.offset=tile.y end
        if tile.y+tile.h>self.offset+self.viewport then self.offset=tile.y+tile.h-self.viewport end
        self.offset=math.max(0,self.offset)
    end
end
function P:prerender()
    ISPanelJoypad.prerender(self)
    self:refreshLayout()
    local line=self.layoutLine
    U.clipped(self,"Last captured inventory",10,7,self.width-20,UIFont.Small,0.66,0.74,0.68)
    if not self.snapshot then
        U.clipped(self,self.captureDisabled and "Enable Save Manager in this" or "Available after playing",10,self.top+8,self.width-20,UIFont.Small,0.49,0.57,0.51)
        U.clipped(self,self.captureDisabled and "save’s mods, then play and save" or "and saving with Save Manager",10,self.top+line+12,self.width-20,UIFont.Small,0.49,0.57,0.51)
        return
    end
    self:setStencilRect(6,self.top,self.width-12,self.viewport)
    for _,section in ipairs(self.sections) do
        local y=self.top+section.y-self.offset
        local color=colors[section.group]
        U.clipped(self,section.title.."  /  "..section.count,10,y,self.width-24,UIFont.Small,color[1]+0.25,color[2]+0.25,color[3]+0.25)
        if section.empty then U.clipped(self,section.group==0 and "Nothing held" or "None carried",10,y+line+12,self.width-24,UIFont.Small,0.43,0.49,0.45) end
    end
    for index,tile in ipairs(self.tiles) do
        local x,y,w,h=10+tile.x,self.top+tile.y-self.offset,tile.w-3,tile.h-3
        if y+h>=self.top and y<=self.bottom then
            local entry=tile.entry
            local color=colors[entry.group]
            local selected=index==self.selected
            self:drawRect(x,y,w,h,1,color[1]*0.19,color[2]*0.19,color[3]*0.19)
            for dx=self.cell,w-1,self.cell do self:drawRect(x+dx-1,y,1,h,0.15,color[1],color[2],color[3]) end
            for dy=self.cell,h-1,self.cell do self:drawRect(x,y+dy-1,w,1,0.15,color[1],color[2],color[3]) end
            self:drawRectBorder(x,y,w,h,selected and 1 or 0.7,color[1],color[2],color[3])
            if selected then self:drawRectBorder(x+1,y+1,w-2,h-2,0.8,0.76,0.82,0.73) end
            local texture=self.textures[entry]
            if texture then
                local tw,th=texture:getWidth(),texture:getHeight()
                if tw>0 and th>0 then
                    local scale=math.min((w-10)/tw,(h-10)/th)
                    self:drawTextureScaled(texture,x+(w-tw*scale)/2,y+(h-th*scale)/2,tw*scale,th*scale,1,1,1,1)
                end
            else U.clipped(self,"?",x+8,y+5,w-12,UIFont.Small,0.6,0.65,0.6) end
            if entry.equipped then self:drawRect(x+3,y+3,4,4,1,0.56,0.73,0.48) end
            if entry.count>1 then
                local count=tostring(entry.count)
                local cw=getTextManager():MeasureStringX(UIFont.Small,count)+6
                self:drawRect(x+w-cw,y+h-line,cw,line,0.9,0.025,0.035,0.03)
                self:drawTextRight(count,x+w-3,y+h-line,0.9,0.93,0.86,1,UIFont.Small)
            end
        end
    end
    self:clearStencilRect()
    if self.contentHeight>self.viewport then
        local track=self.viewport
        local thumb=math.max(12,track*self.viewport/self.contentHeight)
        local pos=(track-thumb)*self.offset/(self.contentHeight-self.viewport)
        self:drawRect(self.width-5,self.top,2,track,0.35,0.25,0.32,0.27)
        self:drawRect(self.width-5,self.top+pos,2,thumb,0.8,0.56,0.65,0.57)
    end
    if self.hoverActive then self:updateHover() end
end
function P:onMouseWheel(delta)
    self:refreshLayout()
    -- PZ sends positive deltas for scrolling down (matching its native lists).
    self.offset=math.max(0,math.min(math.max(0,self.contentHeight-self.viewport),self.offset+delta*self.cell*2))
    return true
end
function P:hoverName(name)
    if not name then
        if self.tooltipUI and self.tooltipUI:getIsVisible() then self.tooltipUI:setVisible(false);self.tooltipUI:removeFromUIManager() end
        return
    end
    if not self.tooltipUI then
        self.tooltipUI=ISToolTip:new()
        self.tooltipUI:initialise();self.tooltipUI:setVisible(false);self.tooltipUI:setOwner(self)
        self.tooltipUI:setAlwaysOnTop(true)
        self.tooltipUI.defaultMyWidth=0;self.tooltipUI.nameMarginX=0
        self.tooltipUI.description=""
    end
    self.tooltipUI:setName(name)
    if not self.tooltipUI:getIsVisible() then self.tooltipUI:addToUIManager();self.tooltipUI:setVisible(true) end
end
function P:updateHover()
    local browser=self.browser
    if not self.tiles or not self:isMouseOver() or
        (browser and browser.modScreen and browser.modScreen:isVisible()) or
        (browser and browser.modal and browser.modal:isVisible()) then self:hoverName(nil);return end
    local mx,my=self:getMouseX(),self:getMouseY()
    if my<self.top or my>self.bottom then self:hoverName(nil);return end
    local x,y=mx-10,my-self.top+self.offset
    for index,tile in ipairs(self.tiles) do
        if x>=tile.x and x<tile.x+tile.w-3 and y>=tile.y and y<tile.y+tile.h-3 then
            self.selected=index;self:hoverName(tile.entry.name);return
        end
    end
    self:hoverName(nil)
end
function P:onMouseMove(dx,dy) self.hoverActive=true;self:updateHover() end
function P:onMouseMoveOutside(dx,dy) self.hoverActive=false;self:hoverName(nil) end
function P:onGainJoypadFocus(data)
    ISPanelJoypad.onGainJoypadFocus(self,data)
    self.hoverActive=false;self:hoverName(nil)
    self:selectItem(math.max(1,self.selected))
end
function P:onJoypadDirDown(data) self:selectItem(self.selected+1) end
function P:onJoypadDirUp(data) self:selectItem(math.max(1,self.selected-1)) end
function P:onJoypadDirRight(data) self:selectItem(self.selected+1) end
function P:onJoypadDirLeft(data) self:selectItem(math.max(1,self.selected-1)) end
function P:onJoypadDown(button,data)
    if button==Joypad.BButton then data.focus=self.browser.listbox;updateJoypadFocus(data)
    elseif button==Joypad.AButton then self.browser.playButton:forceClick()
    elseif button==Joypad.YButton then self.browser:manageMods() end
end
return P

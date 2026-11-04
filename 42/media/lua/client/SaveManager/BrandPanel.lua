require "ISUI/ISPanelJoypad"
require "SaveManager/UI"
SaveManagerBrandPanel=ISPanelJoypad:derive("SaveManagerBrandPanel")
local P,U=SaveManagerBrandPanel,SaveManagerUI
function P:new(browser)
    local o=ISPanelJoypad.new(self,0,0,100,100)
    o.browser=browser;o.offset=0;o.background=false
    o.borderColor={r=0,g=0,b=0,a=0}
    return o
end
function P:setBrands(brands)
    if self.brands~=brands then self.brands=brands;self.offset=0 end
end
function P:scroll(delta)
    self.contentHeight=U.brandBadges(nil,self.brands,0,0,self.width-6)
    self.offset=math.max(0,math.min(math.max(0,self.contentHeight-self.height),self.offset+delta))
end
function P:prerender()
    ISPanelJoypad.prerender(self)
    self:scroll(0)
    self:setStencilRect(0,0,self.width,self.height)
    U.brandBadges(self,self.brands,0,-self.offset,self.width-6)
    self:clearStencilRect()
    if self.contentHeight>self.height then
        local thumb=math.max(8,self.height*self.height/self.contentHeight)
        local y=(self.height-thumb)*self.offset/(self.contentHeight-self.height)
        self:drawRect(self.width-2,0,2,self.height,0.3,0.25,0.32,0.27)
        self:drawRect(self.width-2,y,2,thumb,0.8,0.56,0.65,0.57)
    end
end
function P:onMouseWheel(delta)
    self:scroll(delta*(getTextManager():getFontHeight(UIFont.Small)+14))
    return true
end
function P:onJoypadDirDown() self:onMouseWheel(1) end
function P:onJoypadDirUp() self:onMouseWheel(-1) end
function P:onJoypadDown(button,data)
    if button==Joypad.BButton then data.focus=self.browser.listbox;updateJoypadFocus(data)
    elseif button==Joypad.AButton then self.browser.playButton:forceClick()
    elseif button==Joypad.YButton then self.browser:manageMods() end
end
return P

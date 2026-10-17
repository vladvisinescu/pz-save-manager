SaveManagerUI = {}
local U = SaveManagerUI

-- These screens lay out children explicitly. Native right/bottom anchors would
-- apply another movement later in the Java resize pass.
function U.bounds(ui, x, y, w, h)
    ui:setAnchorTop(true); ui:setAnchorBottom(false)
    ui:setAnchorLeft(true); ui:setAnchorRight(false)
    ui:setX(x); ui:setY(y); ui:setWidth(w); ui:setHeight(h)
    if ui.vscroll then U.bounds(ui.vscroll, w - 16, 0, 17, h) end
    if ui.hscroll then U.bounds(ui.hscroll, 0, h - 16, w - 13, 17) end
end

function U.clipped(ui, value, x, y, width, font, r, g, b)
    value = tostring(value or "")
    while #value > 0 and getTextManager():MeasureStringX(font, value) > width do
        -- Remove a complete UTF-8 character, including its continuation bytes.
        local last = #value
        while last > 1 and value:byte(last) >= 128 and value:byte(last) < 192 do last = last - 1 end
        value = value:sub(1, last - 1)
    end
    ui:drawText(value, x, y, r or 0.9, g or 0.92, b or 0.89, 1, font)
    return value
end

function U.spinner(ui,x,y)
    local phase=math.floor(getTimestampMs()/90)%10
    for i=0,9 do
        local angle=i*math.pi*2/10
        local alpha=0.15+0.75*((i-phase)%10)/9
        ui:drawRect(x+math.cos(angle)*13-2,y+math.sin(angle)*13-2,4,4,alpha,0.70,0.79,0.72)
    end
end

function U.setCloseIcon(button)
    local texture = getTexture("media/ui/inventoryPanes/Button_Close.png")
    button:setTitle(texture and "" or "X")
    if texture then
        button:setImage(texture)
        button:forceImageSize(20, 20)
    end
end

function U.characterHeading(ui,name,mode,dead,x,y,width)
    local font=UIFont.Medium
    local height=getTextManager():getFontHeight(font)
    local skull=dead and getTexture("media/ui/Skull1.png") or nil
    local size=math.min(20,height)
    local iconSpace=skull and size+8 or 0
    local modeWidth=math.min(getTextManager():MeasureStringX(font,mode),math.floor(width*0.45))
    local drawn=U.clipped(ui,name,x,y,width-modeWidth-14-iconSpace,font)
    local nextX=x+getTextManager():MeasureStringX(font,drawn)
    if skull then ui:drawTextureScaled(skull,nextX+6,y+(height-size)/2,size,size,0.85,1,1,1) end
    U.clipped(ui,mode,nextX+iconSpace+14,y,modeWidth,font,0.63,0.68,0.64)
end

function U.setActionIcon(button, path, screen)
    local texture = getTexture(path)
    if not texture then return end
    local nativeRender = button.render
    button.render = function(self)
        -- Leave native controller hints and their sizing alone. Hide decorative
        -- icons across the screen while controller focus is active.
        local controller = screen.joyfocus or self.joypadFocused or (self.isJoypad and self.joypadTexture)
        local size, nativeSize = 20, self.joypadTextureWH
        local textWidth = getTextManager():MeasureStringX(self.font, self.title)
        self.iconTexture = not controller and textWidth + size + 20 <= self.width and texture or nil
        if self.iconTexture then self.joypadTextureWH = size end
        nativeRender(self)
        self.joypadTextureWH = nativeSize
    end
end

function U.styleButton(button, accent)
    local nativeSetEnable = button.setEnable
    button.setEnable = function(self, enabled)
        nativeSetEnable(self, enabled)
        if enabled then
            self:setBorderRGBA(accent and 0.43 or 0.36, accent and 0.55 or 0.40, accent and 0.45 or 0.37, 1)
            self:setBackgroundRGBA(accent and 0.12 or 0.075, accent and 0.18 or 0.09, accent and 0.13 or 0.08, 1)
        else
            self:setBorderRGBA(0.23, 0.26, 0.24, 1)
            self:setBackgroundRGBA(0.055, 0.065, 0.06, 1)
        end
    end
    button.backgroundColorMouseOver = {r=0.20, g=0.25, b=0.21, a=1}
    button.textColor = {r=0.88, g=0.91, b=0.87, a=1}
    button:setEnable(button.enable)
end

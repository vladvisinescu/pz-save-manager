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

-- Bounded caches avoid measuring unchanged labels on each render. Font
-- heights participate in keys; mod reloads explicitly clear all cached data.
local measurements,clips={},{}
local measured,clippedCount=0,0
function U.clearCache()
    measurements,clips={},{};measured,clippedCount=0,0
end
local function fontKey(font)
    return tostring(font)..':'..getTextManager():getFontHeight(font)..':'
end
function U.measure(font,value)
    value=tostring(value or '')
    local key=fontKey(font)..value
    local width=measurements[key]
    if width==nil then
        width=getTextManager():MeasureStringX(font,value)
        if measured>=512 then measurements={};measured=0 end
        measurements[key]=width;measured=measured+1
    end
    return width
end
function U.clipped(ui,value,x,y,width,font,r,g,b)
    value=tostring(value or '')
    local key=fontKey(font)..tostring(width)..':'..value
    local result=clips[key]
    if result==nil then
        result=value
        if U.measure(font,value)>width then
            -- Binary search complete UTF-8 prefixes rather than measuring
            -- every character removed from a long label on every frame.
            local ends={0}
            for i=2,#value do
                local byte=value:byte(i)
                if byte<128 or byte>=192 then ends[#ends+1]=i-1 end
            end
            if #value>0 then ends[#ends+1]=#value end
            local low,high,best=1,#ends,0
            while low<=high do
                local mid=math.floor((low+high)/2)
                if U.measure(font,value:sub(1,ends[mid]))<=width then best=ends[mid];low=mid+1
                else high=mid-1 end
            end
            result=value:sub(1,best)
        end
        if clippedCount>=512 then clips={};clippedCount=0 end
        clips[key]=result;clippedCount=clippedCount+1
    end
    ui:drawText(result,x,y,r or 0.9,g or 0.92,b or 0.89,1,font)
    return result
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
    local nativeRender=button.render
    button.render=function(self)
        -- ISButton draws its image/title as well as the controller glyph.
        -- Let the assigned hint replace the close artwork for this frame.
        local image,title=self.image,self.title
        if self.isJoypad and self.joypadTexture then
            self.image=nil;self.title=""
        end
        nativeRender(self)
        self.image=image;self.title=title
    end
end

function U.characterHeading(ui,name,mode,dead,x,y,width)
    local font=UIFont.Medium
    local height=getTextManager():getFontHeight(font)
    local skull=dead and getTexture("media/ui/Skull1.png") or nil
    local size=math.min(20,height)
    local iconSpace=skull and size+8 or 0
    local modeWidth=math.min(U.measure(font,mode),math.floor(width*0.45))
    local drawn=U.clipped(ui,name,x,y,width-modeWidth-14-iconSpace,font)
    local nextX=x+U.measure(font,drawn)
    if skull then ui:drawTextureScaled(skull,nextX+6,y+(height-size)/2,size,size,0.85,1,1,1) end
    U.clipped(ui,mode,nextX+iconSpace+14,y,modeWidth,font,0.63,0.68,0.64)
end

-- Quiet wordmarks wrap as whole badges, leaving the inventory below them.
-- A nil drawing target measures the same layout used by the renderer.
function U.brandBadges(ui,brands,x,y,width)
    if width<=0 or not brands or #brands==0 then return 0 end
    local font=UIFont.Small
    local height=getTextManager():getFontHeight(font)+8
    local dx,dy=0,0
    for _,brand in ipairs(brands) do
        local label=brand.name
        if brand.shortName and U.measure(font,label)+22>width then label=brand.shortName end
        local w=math.min(width,U.measure(font,label)+22)
        if dx>0 and dx+w>width then dx=0;dy=dy+height+6 end
        if ui then
            local c=brand.color
            ui:drawRect(x+dx,y+dy,w,height,0.30,0.08,0.10,0.09)
            ui:drawRectBorder(x+dx,y+dy,w,height,0.22,c[1],c[2],c[3])
            if w>=22 then
                ui:drawRect(x+dx+6,y+dy+6,2,height-12,0.8,c[1],c[2],c[3])
                U.clipped(ui,label,x+dx+13,y+dy+4,w-18,font,c[1],c[2],c[3])
            end
        end
        dx=dx+w+6
    end
    return dy+height
end

function U.setActionIcon(button, path, screen)
    local texture = getTexture(path)
    if not texture then return end
    local nativeRender = button.render
    button.render = function(self)
        -- Leave native controller hints and their sizing alone. Hide decorative
        -- icons across the screen while controller focus is active.
        local controller = screen.joyfocus or self.joypadFocused or (self.isJoypad and self.joypadTexture)
        local size, gap = 20, 8
        local textWidth = U.measure(self.font,self.title)
        self.iconTexture = nil
        if controller or textWidth + size + gap + 20 > self.width then
            nativeRender(self)
            return
        end
        -- Native ISButton centers the text alone and puts its icon to the
        -- left. Draw our decorative pair together, retaining native chrome.
        local title=self.title
        self.title=""
        nativeRender(self)
        self.title=title
        local x=(self.width-textWidth-size-gap)/2
        self:drawTextureScaled(texture,x,(self.height-size)/2,size,size,1,1,1,1)
        local color=self.enable and self.textColor or {r=0.3,g=0.3,b=0.3,a=1}
        self:drawText(title,x+size+gap,(self.height-getTextManager():getFontHeight(self.font))/2+(self.yoffset or 0),
            color.r,color.g,color.b,color.a,self.font)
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

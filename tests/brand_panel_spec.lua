local realRequire=require
require=function() end
ISPanelJoypad={derive=function() return {} end,prerender=function() end}
dofile('42/media/lua/client/SaveManager/UI.lua')
dofile('42/media/lua/client/SaveManager/Model.lua')
local P=dofile('42/media/lua/client/SaveManager/BrandPanel.lua')
require=realRequire
UIFont={Small=1}
local fontSize=16
getTextManager=function() return {
    getFontHeight=function() return fontSize end,
    MeasureStringX=function(_,_,s) return #s*fontSize/2 end,
} end
local ids={'ZomBoy','RVInteriorRepair','KnoxDeck','CamperVanUI','KnoxCourier','GunsOfMarz',
    '1VCESTANDARD','KI5campers','AuthenticZLite','VB_CommonSense'}
local brands=SaveManagerModel.brands({activeMods={getMods=function() return {
    size=function() return #ids end,get=function(_,i) return ids[i+1] end,
} end}})
local played,managed,focused=false,false,false
local browser={listbox={},playButton={forceClick=function() played=true end},manageMods=function() managed=true end}
local panel=setmetatable({browser=browser,offset=0,width=260,height=54},{__index=P})
local stencil,visible
function panel:setStencilRect(x,y,w,h)
    assert(x==0 and y==0 and w==self.width and h==self.height);stencil=true
end
function panel:clearStencilRect() assert(stencil);stencil=false end
function panel:drawRect() end
function panel:drawRectBorder(x,y,w,h) assert(stencil and x>=0 and x+w<=self.width-6) end
function panel:drawText(text,x,y,r,g,b,a,font)
    assert(stencil)
    if y>=0 and y+fontSize<=self.height then visible[text]=true end
end
for _,size in ipairs({16,22}) do
    fontSize=size;SaveManagerUI.clearCache()
    for _,width in ipairs({200,260,420}) do
        panel.width=width;panel.height=2*(size+14)-6
        panel:setBrands({table.unpack(brands)})
        visible={};panel:prerender()
        assert(visible['Zom-Boy'] and not visible['Common Sense'])
        assert(panel:onMouseWheel(1) and panel.offset>0, 'Positive native wheel deltas scroll down')
        local offset=panel.offset
        panel:setBrands(panel.brands);assert(panel.offset==offset, 'A layout refresh must retain scrolling')
        panel:onJoypadDirDown();assert(panel.offset>offset)
        panel:onJoypadDirUp();assert(panel.offset==offset)
        panel:scroll(100000);visible={};panel:prerender()
        assert(visible['Common Sense'] and not visible['Zom-Boy'], 'Every family must remain reachable')
        assert(panel.offset==panel.contentHeight-panel.height)
        panel.height=panel.contentHeight+20;visible={};panel:prerender()
        assert(panel.offset==0 and visible['Zom-Boy'] and visible['Common Sense'], 'Resize must clamp the offset')
    end
end
panel:setBrands({});assert(panel.offset==0)
visible={};panel:prerender();assert(next(visible)==nil and not stencil)
Joypad={AButton=1,BButton=2,YButton=3}
updateJoypadFocus=function() focused=true end
local data={}
panel:onJoypadDown(Joypad.BButton,data);assert(focused and data.focus==browser.listbox)
panel:onJoypadDown(Joypad.AButton,data);panel:onJoypadDown(Joypad.YButton,data)
assert(played and managed)
print('Badge viewport clipping, complete scroll access, font/width changes and controller actions passed')

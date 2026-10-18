dofile('42/media/lua/client/SaveManager/UI.lua')
local U=SaveManagerUI
UIFont={Small=1}
local height,calls=16,0
getTextManager=function() return {
    getFontHeight=function() return height end,
    MeasureStringX=function(_,font,text) calls=calls+1;return utf8.len(text)*height/2 end,
} end
local drawn
local ui={drawText=function(_,text) drawn=text end}
local label=string.rep('猫',1024)
U.clipped(ui,label,0,0,80,UIFont.Small)
assert(utf8.len(drawn)==10 and calls<20, 'Long labels need logarithmic measurements and complete UTF-8 prefixes')
local first=calls
for i=1,120 do U.clipped(ui,label,0,0,80,UIFont.Small) end
assert(calls==first, 'Unchanged labels must not be measured again on subsequent frames')
height=20
U.clipped(ui,label,0,0,80,UIFont.Small)
assert(utf8.len(drawn)==8 and calls>first, 'Font changes must invalidate cached widths')
U.clipped(ui,label,0,0,-1,UIFont.Small);assert(drawn=='')
for i=1,1100 do U.clipped(ui,'Label '..i,0,0,100,UIFont.Small) end
local beforeClear=calls
U.clearCache();U.clipped(ui,label,0,0,80,UIFont.Small)
assert(calls>beforeClear)
print('Text measurement reuse, font invalidation, bounded cache and UTF-8 clipping checks passed')

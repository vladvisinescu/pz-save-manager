UIFont={Small='small'}
getTextManager=function() return {getFontHeight=function() return 16 end,MeasureStringX=function(_,font,text) return #text*8 end} end
getTexture=function() return nil end
local S=dofile('42/media/lua/client/SaveManager/Summary.lua')
local zone={getType=function() return 'TownZone' end,getName=function() return 'Riverside' end}
local data={['Fav:Axe']=12,['Fav:GunsOfMarz AK-74']=37,['Fav:Bad']=-5,['Other']=999}
local player={getHoursSurvived=function() return 54 end,getZombieKills=function() return 137 end,
    getX=function() return 100.9 end,getY=function() return 201.1 end,
    getSquare=function() return {getZone=function() return zone end} end,
    getModData=function() return data end}
local summary=S.capture(player)
assert(summary.location=='Riverside · 100, 201' and summary.hours==54 and summary.kills==137)
assert(summary.weapons[1]=='GunsOfMarz AK-74' and data['Fav:GunsOfMarz AK-74']==37)
local rows=S.rows(summary)
assert(#rows==2 and #rows[1]==2 and rows[1][1].text=='2.2 days' and rows[1][2].text=='137 kills' and #rows[2]==1 and rows[2][1].text=='Favourite: GunsOfMarz AK-74')
assert(#S.rows(summary,140)==3, 'Narrow panels wrap whole tokens')
zone.getName=function() return '' end
assert(S.capture(player).location=='Urban area · 100, 201')
player.getSquare=function() error('unavailable') end
assert(S.capture(player).location=='100, 201')
player.getHoursSurvived=function() error('unavailable') end
assert(S.capture(player).kills==137 and S.capture(player).weapons[1]==summary.weapons[1])
player.getModData=function() return {['Fav:Z']=9,['Fav:A']=9,['Fav:Invalid']=math.huge,[1]=45} end
assert(S.capture(player).weapons[1]=='A', 'Ties should be stable; unrelated/malformed mod data must be ignored')
player.getModData=function() return {['Fav:A']=1,['Fav:B']=5,['Fav:C']=3,['Fav:D']=7,['Fav:E']=9} end
assert(table.concat(S.capture(player).weapons,',')=='E,D,B')
player.getModData=function() error('unavailable') end
player.getZombieKills=function() return -1 end
player.getX=function() return math.huge end
assert(#S.rows(S.capture(player))==0)
assert(not S.capture(nil) and #S.rows(nil)==0)
player.getX=function() return 10 end
player.getSquare=function() return {getZone=function() return zone end} end
zone.getName=function() return string.rep('x',800)..'\nNew line' end
assert(#S.capture(player).location<512)
assert(not S.valid(0/0,1e9) and not S.valid(math.huge,1e9))
print('Save summary capture, native favourite weapon, failure isolation and presentation checks passed')

local texture={}
local script={getDisplayName=function() return 'GunsOfMarz AK-74' end,getFullName=function() return 'Marz.AK74' end,
    getObsolete=function() return false end,getIcon=function() return 'MarzAK74' end,getIconsForTexture=function() return nil end}
getAllItems=function() return {size=function() return 1 end,get=function() return script end} end
getTexture=function(path) return path=='Item_MarzAK74' and texture or nil end
assert(S.weaponTexture(summary)==texture)
local packed=S.rows(summary,1000,texture)
assert(packed[2][1].texture==texture)
script.getDisplayName=function() return 'Other weapon' end
S.clearCache()
assert(not S.weaponTexture(summary), 'Missing modded scripts keep the name without an incorrect icon')
-- Wide weapon art keeps its aspect ratio; compact tokens stay inside the pane.
dofile('42/media/lua/client/SaveManager/UI.lua')
texture.getWidth=function() return 96 end
texture.getHeight=function() return 32 end
local images,texts={},{}
local ui={drawTextureScaled=function(_,tex,x,y,w,h) images[#images+1]={x=x,w=w,h=h} end,
    drawText=function(_,text,x,y) texts[#texts+1]={text=text,x=x} end}
local compact=S.rows(summary,400,texture)
for i,row in ipairs(compact) do S.draw(ui,row,10,i*22,400) end
assert(#images==1 and images[1].w==16 and math.abs(images[1].h-16/3)<0.01)
for _,entry in ipairs(texts) do
    assert(entry.x+#entry.text*8<=410)
    assert(not entry.text:find('Axe',1,true), 'Only the top favourite is displayed')
end
print('Compact summary wrapping, top-only selection and native weapon icon checks passed')

-- Switching saves with the same favourite reuses script lookup, while texture
-- readiness can still be retried and mod changes clear positive/negative hits.
S.clearCache()
local scans=0
script.getDisplayName=function() return 'GunsOfMarz AK-74' end
getAllItems=function() scans=scans+1;return {size=function() return 1 end,get=function() return script end} end
assert(S.weaponTexture(summary)==texture and S.weaponTexture(summary)==texture and scans==1)
local missing={weapons={'Missing weapon'}}
assert(not S.weaponTexture(missing) and not S.weaponTexture(missing) and scans==2)
S.clearCache();assert(S.weaponTexture(summary)==texture and scans==3)
print('Weapon lookup reuse and mod-change invalidation checks passed')

-- New captures resolve icon hints during saving, never during menu selection.
player.getModData=function() return {['Fav:GunsOfMarz AK-74']=37} end
S.clearCache()
local stored=S.capture(player)
assert(stored.weaponIcon=='Item_MarzAK74')
local before=scans
for n=1,500 do assert(S.weaponTexture(stored)==texture) end
assert(scans==before,'Captured icon hints must avoid script scans when browsing')
getTexture=function() return nil end
assert(not S.weaponTexture(stored) and scans==before,'Unavailable textures must not trigger a script scan')
getTexture=function() return texture end
assert(S.weaponTexture(stored)==texture,'Asynchronous texture loads must remain retryable')
assert(not S.weaponTexture({weapons={'Missing'},weaponIcon=''}) and scans==before)
print('Captured favourite icon hints avoid menu script scans')

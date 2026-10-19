-- Read only the live primary survivor during normal save capture.
SaveManagerSummary={}
local S=SaveManagerSummary
local resolveWeaponIcon
local areas={TownZone='Urban area',Forest='Forest',DeepForest='Deep forest',Farm='Farm',FarmLand='Farmland',TrailerPark='Trailer park',Vegitation='Countryside'}
local function clean(value)
    if type(value)~='string' then return '' end
    return value:gsub('[%z\r\n]',' '):sub(1,128)
end
function S.valid(value,max)
    return type(value)=='number' and value>=0 and value<=max and value==value
end
function S.capture(player)
    if not player then return nil end
    local summary={location='',weapons={}}
    pcall(function()
        local hours=player:getHoursSurvived()
        if S.valid(hours,1000000000) then summary.hours=hours end
    end)
    pcall(function()
        local kills=player:getZombieKills()
        if S.valid(kills,2147483647) and kills==math.floor(kills) then summary.kills=kills end
    end)
    -- Reuse the same persistent Fav: counters as ISCharacterScreen; do not
    -- register combat handlers or change another mod's/player's statistics.
    pcall(function()
        local ranked={}
        for key,value in pairs(player:getModData()) do
            local name=type(key)=='string' and key:match('^Fav:(.+)')
            if name and S.valid(value,2147483647) and value>0 then
                name=clean(name)
                if name~='' then
                    ranked[#ranked+1]={name=name,count=value}
                    table.sort(ranked,function(a,b)
                        return a.count>b.count or (a.count==b.count and a.name<b.name)
                    end)
                    if #ranked>3 then table.remove(ranked) end
                end
            end
        end
        for _,entry in ipairs(ranked) do summary.weapons[#summary.weapons+1]=entry.name end
    end)
    pcall(function()
        local x,y=player:getX(),player:getY()
        if type(x)~='number' or type(y)~='number' or x~=x or y~=y or math.abs(x)>10000000 or math.abs(y)>10000000 then return end
        x,y=math.floor(x),math.floor(y)
        local name,area='',''
        pcall(function()
            local square=player:getSquare()
            local zone=square and square:getZone()
            if zone then
                local kind=zone:getType()
                area=areas[kind] or ''
                if area~='' or kind=='Region' or kind=='BuildingName' then name=clean(zone:getName()) end
            end
        end)
        local label=name~='' and name or area
        summary.location=(label~='' and label..' · ' or '')..string.format('%d, %d',x,y)
    end)
    if type(getAllItems)=='function' then
        local ok,path=pcall(resolveWeaponIcon,summary.weapons[1])
        if ok then summary.weaponIcon=path or '' end
    end
    return summary
end
-- Resolve at capture time for new previews. Legacy captures retain the
-- bounded, invalidated lookup fallback and retry asynchronous texture loads.
local weaponIcons,iconCount={},0
function S.clearCache() weaponIcons={};iconCount=0 end
resolveWeaponIcon=function(name)
    if not name then return nil end
    local path=weaponIcons[name]
    if path==nil then
        local items,match=getAllItems(),nil
        for i=0,items:size()-1 do
            local item=items:get(i)
            if clean(item:getDisplayName())==name and not item:getObsolete() and
                (not match or item:getFullName()<match:getFullName()) then match=item end
        end
        local icon=match and match:getIcon()
        local icons=match and match:getIconsForTexture()
        if icons and not icons:isEmpty() then icon=icons:get(0) end
        path=icon and 'Item_'..icon or false
        if iconCount>=64 then weaponIcons={};iconCount=0 end
        weaponIcons[name]=path;iconCount=iconCount+1
    end
    return path or nil
end
function S.weaponTexture(summary)
    if not summary or not summary.weapons or not summary.weapons[1] then return nil end
    local ok,texture=pcall(function()
        local path=summary.weaponIcon
        if path==nil then path=resolveWeaponIcon(summary.weapons[1]) end
        return path and path~='' and getTexture(path) or nil
    end)
    return ok and texture or nil
end

local paths={hours='media/ui/pvpicon_clock.png',kills='media/ui/Skull1.png'}
-- Pack small inline tokens; keep whole tokens together when a large font or
-- narrow panel needs another line. The favourite always has its own line.
function S.rows(summary,width,weaponTexture)
    local rows={}
    if not summary then return rows end
    width=math.max(1,width or 10000)
    local size=math.min(18,getTextManager():getFontHeight(UIFont.Small))
    local function token(text,kind,texture)
        if not texture and paths[kind] then
            local ok,value=pcall(getTexture,paths[kind]);texture=ok and value or nil
        end
        return {text=text,texture=texture,w=math.min(width,(SaveManagerUI and SaveManagerUI.measure(UIFont.Small,text) or getTextManager():MeasureStringX(UIFont.Small,text))+(texture and size+5 or 0))}
    end
    local tokens={}
    if S.valid(summary.hours,1000000000) then tokens[#tokens+1]=token(string.format('%.1f days',summary.hours/24),'hours') end
    if S.valid(summary.kills,2147483647) then tokens[#tokens+1]=token(string.format('%d %s',summary.kills,summary.kills==1 and 'kill' or 'kills'),'kills') end
    local row,used={},0
    for _,entry in ipairs(tokens) do
        if #row>0 and used+14+entry.w>width then rows[#rows+1]=row;row={};used=0 end
        row[#row+1]=entry
        used=used+(used>0 and 14 or 0)+entry.w
    end
    if #row>0 then rows[#rows+1]=row end
    local name=summary.weapons and summary.weapons[1]
    if name then rows[#rows+1]={token('Favourite: '..name,'weapon',weaponTexture)} end
    return rows
end
function S.draw(ui,row,x,y,width)
    local size=math.min(18,getTextManager():getFontHeight(UIFont.Small))
    local edge=x+width
    for _,entry in ipairs(row) do
        if entry.texture then
            local tw,th=entry.texture:getWidth(),entry.texture:getHeight()
            if tw>0 and th>0 then
                local scale=math.min(size/tw,size/th)
                ui:drawTextureScaled(entry.texture,x+(size-tw*scale)/2,y+(size-th*scale)/2,tw*scale,th*scale,0.7,1,1,1)
            end
            x=x+size+5
        end
        local drawn=SaveManagerUI.clipped(ui,entry.text,x,y,math.max(0,edge-x),UIFont.Small,0.49,0.55,0.51)
        x=x+SaveManagerUI.measure(UIFont.Small,drawn)+14
    end
end
return S

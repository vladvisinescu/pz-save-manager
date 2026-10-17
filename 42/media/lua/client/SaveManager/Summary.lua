-- Read only the live primary survivor during normal save capture.
SaveManagerSummary={}
local S=SaveManagerSummary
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
    return summary
end
function S.rows(summary)
    local rows={}
    if not summary then return rows end
    if summary.location and summary.location~='' then rows[#rows+1]='Last seen: '..summary.location end
    local stats={}
    if S.valid(summary.hours,1000000000) then stats[#stats+1]=string.format('Survived %.1fd',summary.hours/24) end
    if S.valid(summary.kills,2147483647) then stats[#stats+1]=string.format('%d %s',summary.kills,summary.kills==1 and 'kill' or 'kills') end
    if #stats>0 then rows[#rows+1]=table.concat(stats,' · ') end
    for i,name in ipairs(summary.weapons or {}) do
        rows[#rows+1]='Favourite #'..i..': '..name
    end
    return rows
end
return S

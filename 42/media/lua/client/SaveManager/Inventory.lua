-- Plain, bounded inventory summaries; no saved-player loading or item factories.
SaveManagerInventory = {}
local I=SaveManagerInventory
I.groups={[0]="In hands","Weapons","Protective gear","Food and water"}
I.order={0,1,2,3}
I.maxEntries=256
-- Build 42 also makes stationery, cutlery and similar incidental objects
-- HandWeapons. Use exact vanilla IDs: category/damage/name filters would hide
-- useful tools, crafted weapons, explosives or unrelated modded items.
local incidentalWeapons={}
for _,name in ipairs({
    "BluePen","GreenPen","Pen","PenFancy","PenMultiColor","PenSpiffo","Pencil","PencilSpiffo","RedPen",
    "CompassGeometry","LetterOpener",
    "Fork","Fork_Bone","Fork_Gold","Fork_Silver","ForkForged",
    "Spoon","Spoon_Bone","Spoon_Gold","Spoon_Silver","SpoonForged",
    "ButterKnife","ButterKnife_Gold","ButterKnife_Silver","BreadKnife","DullBoneKnife","CarvingFork2","TinOpener_Old",
    "Scissors","ScissorsForged","Scalpel",
    "Revolver_CapGun","Rifle_CapGun",
    "FishingRod","FishingRodBreak","CraftedFishingRod",
    "Drumstick","Flute","BadmintonRacket","Gavel",
}) do incidentalWeapons["Base."..name]=true end

-- Reapply the display policy to old snapshots without rewriting their files.
-- Group 0 is deliberately exempt: anything actually in hand stays visible.
function I.isPreviewEntry(entry)
    return entry.group~=1 or not incidentalWeapons[entry.fullType]
end

local function clean(value,max)
    return tostring(value or ""):gsub("[%z\r\n]"," "):sub(1,max or 512)
end

-- Mod textures may report an absolute installation path. Keep the native
-- media key (including case and variants) so captures survive moving a mod.
function I.iconPath(value)
    local path=tostring(value or ""):gsub("\\","/")
    return path:match("/(media/textures/.+)$") or path
end

-- Capture food readiness while the real item/player exist. Menu previews must
-- not recreate items or infer cooked/rotten state from a translated name.
function I.isEdibleFood(item,player)
    if item:getHungerChange()>=0 or
        ((item:isIsCookable() or item:isbDangerousUncooked()) and not item:isCooked()) or
        item:isBurnt() or item:isRotten() or (player and player:isKnownPoison(item)) then return false end
    local script=item:getScriptItem()
    return script and not script:isCantEat() or false
end

function I.category(item,player)
    if item:IsWeapon() then
        if not incidentalWeapons[item:getFullType()] then return 1 end
        return nil
    end
    local category=item:getDisplayCategory()
    if category=="ProtectiveGear" or category=="Armor" or category=="Armour" then return 2 end
    if instanceof(item,"Clothing") then
        if item:getBulletDefense()>0 then return 2 end
        -- Modded armor may use its own category and protect only against bites
        -- or scratches. Ordinary clothing with those stats stays excluded.
        local name=type(category)=="string" and category:lower() or ""
        if (name:find("protection",1,true) or name:find("armor",1,true) or name:find("armour",1,true)) and
            (item:getScratchDefense()>0 or item:getBiteDefense()>0) then return 2 end
    end
    if item:IsFood() then return I.isEdibleFood(item,player) and 3 or nil end
    if item:isPureWater(true) then return 3 end
    if item:isWaterSource() and item:getCurrentUses()>0 then return 3 end
end

-- Use the cache format's ID rules before collecting an entry. Never rewrite
-- an unsupported script ID into a different item or lose the whole snapshot.
function I.validFullType(value)
    return type(value)=="string" and #value<=512 and value:match("^[%w_%-]+%.[%w_%-]+$")~=nil
end

function I.capture(player,folder)
    if not player or player:isDead() then return nil end
    local desc=player:getDescriptor()
    local snapshot={folder=folder,forename=clean(desc:getForename()),surname=clean(desc:getSurname()),entries={},truncated=false}
    local visited,items,stacks={},{},{}
    local primary,secondary=player:getPrimaryHandItem(),player:getSecondaryHandItem()
    local held={}
    if primary then held[primary]=true end
    if secondary then held[secondary]=true end
    local examined=0
    local function visit(container,depth)
        if not container or visited[container] then return end
        if depth>8 then snapshot.truncated=true;return end
        visited[container]=true
        local list=container:getItems()
        for index=0,list:size()-1 do
            if examined>=8192 then snapshot.truncated=true;return end
            examined=examined+1
            local item=list:get(index)
            if item and not items[item] then
                items[item]=true
                local ok=pcall(function()
                    local group=held[item] and 0 or I.category(item,player)
                    if not group then return end
                    local fullType=item:getFullType()
                    if not I.validFullType(fullType) then snapshot.truncated=true;return end
                    local name=clean(item:getName())
                    local texture=item:getTexture()
                    local icon=texture and clean(I.iconPath(texture:getName())) or ""
                    local equipped=held[item] or player:isEquipped(item)
                    local w,h=1,1
                    if item:IsWeapon() then w=item:isTwoHandWeapon() and 4 or 2;h=item:isTwoHandWeapon() and 2 or 1
                    elseif group==2 then w=2;h=2
                    elseif group==0 then w=2;h=1
                    elseif item:getActualWeight()>=1 then h=2 end
                    -- Preserve visible variants and distinguish equipped stacks.
                    local key=table.concat({fullType,name,icon,tostring(equipped)},"\t")
                    local entry=stacks[key]
                    if entry then entry.count=entry.count+1
                    elseif #snapshot.entries<I.maxEntries then
                        entry={fullType=fullType,name=name,icon=icon,group=group,count=1,w=w,h=h,equipped=equipped}
                        stacks[key]=entry;snapshot.entries[#snapshot.entries+1]=entry
                    else snapshot.truncated=true end
                end)
                if not ok then snapshot.truncated=true end
                -- Still inspect a bag when its own category/visual is unsupported.
                local okBag,bag=pcall(function() return item:IsInventoryContainer() and item:getInventory() end)
                if okBag and bag then visit(bag,depth+1) end
            end
        end
    end
    -- Process hands first, including modded hand items outside the root list.
    local handItems={}
    if primary then handItems[#handItems+1]=primary end
    if secondary and secondary~=primary then handItems[#handItems+1]=secondary end
    visit({getItems=function()
        return {size=function() return #handItems end,get=function(_,index) return handItems[index+1] end}
    end},0)
    visit(player:getInventory(),0)
    table.sort(snapshot.entries,function(a,b)
        if a.group~=b.group then return a.group<b.group end
        if a.equipped~=b.equipped then return a.equipped end
        if a.name~=b.name then return a.name<b.name end
        return a.fullType<b.fullType
    end)
    return snapshot
end

function I.validIdentity(save,snapshot)
    if not save or not snapshot or snapshot.folder~=save.folder then return false end
    local name=snapshot.forename.." "..snapshot.surname
    local matches,primary=0,false
    for _,player in ipairs(save.players or {}) do
        if player.name==name then matches=matches+1;primary=player.sqlID==1 and player.isDead==false end
    end
    return matches==1 and primary
end

-- First-fit decreasing packs large tiles first, then fills gaps with small
-- tiles. Sort references only so existing captures retain their saved order.
-- Footprints are presentation heuristics, not PZ inventory capacity rules.
function I.layout(entries,columns,cell,line)
    local tiles,sections={},{}
    local y=0
    for _,group in ipairs(I.order) do
        local section={title=I.groups[group],group=group,y=y,count=0}
        y=y+line+6
        local occupied,rows={},0
        local ordered={}
        for index,entry in ipairs(entries or {}) do
            if entry.group==group and I.isPreviewEntry(entry) then
                ordered[#ordered+1]={entry=entry,index=index}
            end
        end
        table.sort(ordered,function(a,b)
            local ae,be=a.entry,b.entry
            local aa,ba=math.min(columns,ae.w)*ae.h,math.min(columns,be.w)*be.h
            if aa~=ba then return aa>ba end
            if ae.h~=be.h then return ae.h>be.h end
            return a.index<b.index
        end)
        for _,item in ipairs(ordered) do
            local entry=item.entry
            local w,h=math.min(columns,entry.w),entry.h
            local row,col=0,0
            local function fits(x,z)
                for dy=0,h-1 do for dx=0,w-1 do
                    if occupied[(z+dy)*columns+x+dx] then return false end
                end end
                return true
            end
            local found=false
            while not found do
                for x=0,columns-w do if fits(x,row) then col=x;found=true;break end end
                if not found then row=row+1 end
            end
            for dy=0,h-1 do for dx=0,w-1 do occupied[(row+dy)*columns+col+dx]=true end end
            tiles[#tiles+1]={entry=entry,x=col*cell,y=y+row*cell,w=w*cell,h=h*cell}
            rows=math.max(rows,row+h);section.count=section.count+entry.count
        end
        if rows>0 then
            sections[#sections+1]=section
            y=y+rows*cell+12
        else
            y=section.y
        end
    end
    return tiles,sections,y
end
return I

local realRequire=require
require=function() end
isDemo=function() return false end
UIFont={Small='small',Medium='medium'}
local sw,sh,fontSize=1280,800,16
getCore=function() return {getScreenWidth=function() return sw end,getScreenHeight=function() return sh end} end
getTextManager=function()
    return {
        getFontHeight=function(_,font) return font=='medium' and fontSize+4 or fontSize end,
        MeasureStringX=function(_,font,value) return #value*(font=='medium' and fontSize/2 or 1) end,
    }
end
LoadGameScreen={derive=function() return {} end}
ISPanelJoypad={derive=function() return {} end}
dofile('42/media/lua/client/SaveManager/UI.lua')
dofile('42/media/lua/client/SaveManager/Model.lua')
dofile('42/media/lua/client/SaveManager/Browser.lua')
dofile('42/media/lua/client/SaveManager/ModScreen.lua')
require=realRequire

local function widget(w,h)
    local o={x=0,y=0,width=w or 100,height=h or 100,children={},anchorLeft=false,anchorRight=true,anchorTop=false,anchorBottom=true}
    function o:setX(x) self.x=x end
    function o:setY(y) self.y=y end
    function o:setWidth(v) self.dw=(self.dw or 0)+v-self.width;self.width=v end
    function o:setHeight(v) self.dh=(self.dh or 0)+v-self.height;self.height=v end
    function o:setVisible(v) self.visible=v end
    function o:setTitle(v) self.title=v end
    function o:setAnchorLeft(v) self.anchorLeft=v end
    function o:setAnchorRight(v) self.anchorRight=v end
    function o:setAnchorTop(v) self.anchorTop=v end
    function o:setAnchorBottom(v) self.anchorBottom=v end
    return o
end
local function child(parent,key,w,h,scroll)
    local o=widget(w,h);parent[key]=o;parent.children[#parent.children+1]=o
    if scroll then child(o,'vscroll',17,h) end
    return o
end
-- Simulate the deferred parent resize which previously displaced buttons/bars.
local function flush(ui)
    for _,c in ipairs(ui.children) do
        if c.anchorRight and not c.anchorLeft then c.x=c.x+(ui.dw or 0) end
        if c.anchorBottom and not c.anchorTop then c.y=c.y+(ui.dh or 0) end
        flush(c)
    end
    ui.dw=0;ui.dh=0
end
local function contained(c,parent)
    assert(c.x>=0 and c.y>=0 and c.width>0 and c.height>0)
    assert(c.x+c.width<=parent.width+1 and c.y+c.height<=parent.height+1)
end
local function scrollbar(list)
    assert(list.vscroll.x==list.width-16 and list.vscroll.y==0)
    assert(list.vscroll.height==list.height)
end
local b=widget(900,600)
setmetatable(b,{__index=SaveManagerBrowser})
for _,key in ipairs({'searchLabel','searchEntry','sortBox','backButton','playButton','modsButton','deleteButton','closeButton'}) do child(b,key) end
b.searchLabel.name='Search saves'
child(b,'listbox',400,400,true)
b.listbox.items={};b.listbox.selected=1
child(b,'infoPanel',400,400)
local p=widget(800,600)
setmetatable(p,{__index=SaveManagerModScreen})
for _,key in ipairs({'search','presetsButton','cancelButton','filterButton','applyButton','reviewButton','closeButton'}) do child(p,key) end
child(p,'list',600,400,true)
child(p,'detailPanel',100,100)
child(p.detailPanel,'toggleButton');p.toggleButton=p.detailPanel.toggleButton
child(p.detailPanel,'workshopButton');p.workshopButton=p.detailPanel.workshopButton
for _,size in ipairs({{1280,800},{1920,1080},{1024,768},{1280,800}}) do
    sw,sh=size[1],size[2]
    for _,font in ipairs({16,22}) do
        fontSize=font
        b:onResolutionChange();p:onResolutionChange();flush(b);flush(p)
        for _,key in ipairs({'listbox','infoPanel','searchEntry','sortBox','backButton','playButton','modsButton','deleteButton','closeButton'}) do contained(b[key],b) end
        assert(b.searchEntry.x>=b.searchLabel.x+b.searchLabel.width)
        assert(b.searchEntry.x+b.searchEntry.width<b.sortBox.x)
        local lastRight=0
        for _,key in ipairs({'backButton','deleteButton','modsButton','playButton'}) do
            assert(b[key].y==b.backButton.y and b[key].x>lastRight)
            lastRight=b[key].x+b[key].width
        end
        scrollbar(b.listbox);
        for _,key in ipairs({'search','presetsButton','list','detailPanel','cancelButton','filterButton','applyButton','reviewButton','closeButton'}) do contained(p[key],p) end
        assert(p.search.x+p.search.width<p.presetsButton.x)
        scrollbar(p.list)
        contained(p.toggleButton,p.detailPanel)
        contained(p.workshopButton,p.detailPanel)
        assert(p.toggleButton.y+p.toggleButton.height<p.workshopButton.y)
        assert(p.list.x+p.list.width<p.detailPanel.x)
        assert(p.cancelButton.x+p.cancelButton.width<p.filterButton.x)
        assert(p.filterButton.x+p.filterButton.width<p.reviewButton.x)
        assert(p.reviewButton.x+p.reviewButton.width<p.applyButton.x)
        assert(p.cancelButton.y==p.applyButton.y and p.filterButton.y==p.applyButton.y and p.reviewButton.y==p.applyButton.y)
    end
end
-- Global entry adds a reachable vanilla fallback without reducing list space.
p.globalMode=true;child(p,'vanillaButton')
for _,size in ipairs({{1024,768},{1280,800},{1920,1080}}) do
    sw,sh=size[1],size[2];p:layout();flush(p)
    contained(p.vanillaButton,p)
    assert(p.vanillaButton.x+p.vanillaButton.width<p.closeButton.x)
    assert(p.vanillaButton.y+p.vanillaButton.height<p.search.y)
end
local drawn
SaveManagerUI.clipped({drawText=function(_,value) drawn=value end},'猫',0,0,2,UIFont.Small)
assert(drawn=='', 'Clipping must never leave a partial UTF-8 character')
-- Close buttons use the native image, not a font-dependent Unicode glyph.
local closeFrames={}
local close={render=function(self)
    closeFrames[#closeFrames+1]={image=self.image,title=self.title,hint=self.isJoypad and self.joypadTexture}
end}
close.setTitle=function(self,value) self.title=value end
close.setImage=function(self,value) self.image=value end
close.forceImageSize=function(self,w,h) self.iconWidth=w;self.iconHeight=h end
local nativeIcon={}
getTexture=function(path)
    assert(path=='media/ui/inventoryPanes/Button_Close.png')
    return nativeIcon
end
SaveManagerUI.setCloseIcon(close)
assert(close.title=='' and close.image==nativeIcon and close.iconWidth==20 and close.iconHeight==20)
local closeHint={}
close.isJoypad=true;close.joypadTexture=closeHint;close:render()
assert(closeFrames[1].hint==closeHint and closeFrames[1].image==nil and closeFrames[1].title=='',
    'A native controller hint must replace the close artwork instead of overlapping it')
assert(close.image==nativeIcon, 'Rendering a hint must preserve the mouse close artwork')
close.isJoypad=false;close.joypadTexture=nil;close.joypadFocused=true;close:render()
assert(closeFrames[2].image==nativeIcon, 'Clearing the hint restores the close artwork even while focused')
getTexture=function() return nil end
SaveManagerUI.setCloseIcon(close)
assert(close.title=='X', 'Missing close textures must fall back to a supported character')
close.isJoypad=true;close.joypadTexture=closeHint;close:render()
assert(closeFrames[3].hint==closeHint and closeFrames[3].image==nil and closeFrames[3].title=='',
    'The fallback X must also yield to the controller hint')
assert(close.title=='X')
close.isJoypad=false;close.joypadTexture=nil;close:render()
assert(closeFrames[4].title=='X', 'Clearing the hint restores the fallback title')
-- Decorative icons yield to native hints, return for mouse input, and never
-- crowd labels at smaller widths or after a title changes.
local icon, hint, owner = {}, {}, {}
local frames={}
local pair={}
local action={width=150,height=48,title='Play',font=UIFont.Small,joypadTextureWH=32,
    enable=true,textColor={r=1,g=1,b=1,a=1}}
action.drawTextureScaled=function(_,tex,x,y,w,h) pair.icon={texture=tex,x=x,w=w} end
action.drawText=function(_,text,x) pair.text={title=text,x=x} end
action.render=function(self)
    frames[#frames+1]={icon=self.iconTexture,hint=self.joypadTexture,size=self.joypadTextureWH,title=self.title}
end
getTexture=function() return icon end
SaveManagerUI.setActionIcon(action,'native-icon',owner)
action:render();assert(frames[1].icon==nil and frames[1].title=='' and action.title=='Play')
assert(pair.icon.texture==icon and pair.icon.w==20 and action.joypadTextureWH==32)
assert(pair.icon.x==action.width-pair.text.x-SaveManagerUI.measure(action.font,action.title),
    'The combined icon and text must have equal outer padding')
owner.joyfocus={};action:render();assert(frames[2].icon==nil and frames[2].title=='Play')
action.isJoypad=true;action.joypadTexture=hint;action:render()
assert(frames[3].icon==nil and frames[3].hint==hint and frames[3].size==32)
owner.joyfocus=nil;action.isJoypad=false;action.joypadTexture=nil;action:render()
assert(frames[4].title=='' and pair.icon.texture==icon)
action.width=30;action:render();assert(frames[5].icon==nil)
action.width=150;action.title=string.rep('long',100);action:render();assert(frames[6].icon==nil)
getTexture=function() return nil end
local plain={render=function() end};local originalRender=plain.render
SaveManagerUI.setActionIcon(plain,'missing-icon',owner)
assert(plain.render==originalRender, 'Missing icons leave the native text button intact')
local dot,labels
local list={selected=0,width=500,itemheight=64,statusDot={}}
list.drawTextureScaled=function(_,texture,x,y,w,h,a,r,g,b) dot={w=w,h=h,r=r,g=g,b=b} end
list.drawText=function(_,value) labels=(labels or '')..value end
for _,active in ipairs({true,false}) do
    labels=''
    SaveManagerModScreen.drawRow(list,0,{item={active=active,name='Test mod',id='test',available=true,data={}}})
    assert(dot.w==28 and dot.h==28)
    assert(not labels:find('%[ON%]') and not labels:find('%[OFF%]'))
    if active then assert(dot.g>dot.r and dot.g>dot.b and dot.g<0.7)
    else assert(math.abs(dot.r-dot.g)<0.05 and math.abs(dot.g-dot.b)<0.05) end
end
list.showChanges=true
for _,active in ipairs({true,false}) do
    labels=''
    SaveManagerModScreen.drawRow(list,0,{item={active=active,changed=true,name='Test mod',id='test',available=true,data={}}})
    assert(labels:find(active and 'Will enable' or 'Will disable',1,true))
end
labels=''
SaveManagerModScreen.drawRow(list,0,{item={active=true,changed=false,name='Test mod',id='test',available=true,data={}}})
assert(labels:find('Unchanged',1,true), 'Reverted changes retained in the list must be labelled accurately')
list.showChanges=false
-- Save rows contain only a character/mode heading and a quiet uppercase date.
local labelsDrawn={}
list.drawRectBorder=function() end
list.drawText=function(_,value,x,y,r,g,b,a,font)
    labelsDrawn[#labelsDrawn+1]={value=value,x=x,y=y,r=r,font=font}
end
local save={saveName='Folder name',gameMode='Sandbox',lastPlayed='Last played: yesterday',mapName='Muldraugh, KY',difficulty='Hard',players={{name='Garrett',sqlID=1,isDead=false},{name='Former',isDead=true}},problem='Missing maps: Example',unavailable=2,activeMods={}}
SaveManagerBrowser.drawSave(list,0,{item=save,index=1})
assert(#labelsDrawn==3 and labelsDrawn[1].value=='Garrett')
assert(labelsDrawn[2].value=='Sandbox' and labelsDrawn[1].y==labelsDrawn[2].y)
assert(labelsDrawn[2].r<labelsDrawn[1].r)
assert(labelsDrawn[3].value=='LAST PLAYED: YESTERDAY' and labelsDrawn[3].font==UIFont.Small)
assert(labelsDrawn[3].y>labelsDrawn[1].y and labelsDrawn[3].r<labelsDrawn[2].r)

-- Death is conveyed beside the name; living survivors have no status row/icon.
local skull={}
getTexture=function(path) assert(path=='media/ui/Skull1.png');return skull end
local icons={}
list.drawTextureScaled=function(_,texture,x,y,w,h) icons[#icons+1]={texture=texture,x=x,y=y,w=w,h=h} end
labelsDrawn={}
SaveManagerUI.characterHeading(list,'Former','Sandbox',true,12,14,360)
assert(#icons==1 and icons[1].texture==skull)
assert(labelsDrawn[1].y==labelsDrawn[2].y and labelsDrawn[2].r<labelsDrawn[1].r)
assert(icons[1].x>labelsDrawn[1].x and icons[1].x+icons[1].w<labelsDrawn[2].x)
SaveManagerUI.characterHeading(list,'Living','Sandbox',false,12,14,360)
assert(#icons==1)

-- Actionable warnings belong below the thumbnail, with no routine check chatter.
ISPanelJoypad.prerender=function() end
b.listbox.items={{item=save}};b.detailSave=save;b.selectedMods={{},{}}

b.infoPanel.drawRect=function() end
b.infoPanel.drawText=list.drawText
for _,hasProblems in ipairs({true,false}) do
    save.problem=hasProblems and 'Missing maps: Example' or nil
    save.unavailable=hasProblems and 2 or 0
    labelsDrawn={};b:layoutDetails();b:drawDetails(b.infoPanel)
    local problems,metadata=0,0
    for _,label in ipairs(labelsDrawn) do
        assert(not label.value:find('checks') and not label.value:find('format:'))
        if label.value:find('Missing maps:') or label.value:find('unavailable mod') then
            problems=problems+1;assert(label.y>b.previewHeight)
        end
        if label.x==12 and label.y>b.previewHeight then
            assert(label.y+getTextManager():getFontHeight(label.font)<b.infoPanel.height)
        end
        if label.value:find('Survivor:') or label.value:find('Status:') or label.value:find('Characters:') or label.value:find('Difficulty:') then
            metadata=metadata+1
            assert(label.y+getTextManager():getFontHeight(label.font)<b.detailsY)
        end
    end
    assert(problems==(hasProblems and 2 or 0))
    assert(metadata==2)
end
-- A full-body preview must leave warnings
-- inside the pane at Deck resolution and with larger text.
SaveManagerAppearance=dofile('42/media/lua/client/SaveManager/Appearance.lua')
b.avatar=child(b.infoPanel,'avatar',200,350)
child(b.avatar,'avatarPanel');child(b.avatar,'turnLeftButton');child(b.avatar,'turnRightButton')
b.hasAppearance=true
save.problem="Missing maps: Example";save.unavailable=2
for _,resolution in ipairs({{1024,768},{1280,800},{1920,1080}}) do
    sw,sh=resolution[1],resolution[2]
    for _,size in ipairs({16,22}) do
        fontSize=size
        b:onResolutionChange();flush(b)
        contained(b.avatar,b.infoPanel)
        contained(b.avatar.avatarPanel,b.avatar)
        contained(b.avatar.turnLeftButton,b.avatar)
        contained(b.avatar.turnRightButton,b.avatar)
        assert(b.avatar.y+b.avatar.height<b.detailsY)
        assert(b.detailsY+3*(fontSize+6)<=b.infoPanel.height)
    end
end
-- Inventory sits beside the mannequin and above the warning area at all sizes.
b.inventoryPanel=child(b.infoPanel,'inventoryPanel',200,250)
child(b.infoPanel,'previewCover');b.previewCover=b.infoPanel.previewCover
b.previewCover.bringToTop=function() end
for _,resolution in ipairs({{1024,768},{1280,800},{1920,1080}}) do
    sw,sh=resolution[1],resolution[2]
    for _,size in ipairs({16,22}) do
        fontSize=size
        for _,appearance in ipairs({false,true}) do
            b.hasAppearance=appearance
            b:onResolutionChange();flush(b)
            contained(b.inventoryPanel,b.infoPanel)
            assert(b.inventoryPanel.x>=b.previewSize+28)
            local rows=#SaveManagerModel.detailRows(save)-1
            assert(b.inventoryPanel.y==b.metadataY+rows*(size+6)+(rows>0 and 12 or 0))
            assert(b.inventoryPanel.y<104+rows*(size+6), 'Use the space below the heading')
            assert(b.inventoryPanel.y+b.inventoryPanel.height<b.detailsY)
            assert(b.inventoryPanel.width>=200 and b.inventoryPanel.height>=150)
            local originalLeft=math.floor((b.width-48)*0.43)
            local originalWidth=b.width-originalLeft-48
            local originalPreview=appearance and math.min(math.floor(originalWidth*0.46),math.floor(b.previewHeight/2)+20)
                or math.min(256,math.floor(b.infoPanel.height*0.43),math.floor(originalWidth*0.43))
            local originalHeight=appearance and math.max(180,b.infoPanel.height-36-3*(size+6)) or originalPreview
            local freed=originalLeft-b.listbox.width
            assert(b.listbox.width==math.floor((b.width-48)*0.23))
            assert(b.previewSize==originalPreview+freed, 'All freed list space must widen the preview')
            assert(b.previewHeight==originalHeight, 'Preview height must remain unchanged')
            assert(b.infoPanel.x+b.previewSize+28==32+originalLeft+originalPreview+28,
                'The heading and metadata must stay at their original screen position')
            assert(b.infoPanel.x+b.inventoryPanel.x==32+originalLeft+originalPreview+28,
                'The inventory must stay at its original screen position')
            assert(b.inventoryPanel.width==originalWidth-originalPreview-40,
                'The inventory must keep its original width')
            contained(b.previewCover,b.infoPanel)
            assert(b.previewCover.width==b.previewSize and b.previewCover.height==originalHeight)
        end
    end
end
-- A usable model capture must never flash the thumbnail during loading.
b.detailSave=save;b.appearanceRetry=nil;b.appearanceReveal=nil
b.preview={getWidth=function() return 100 end,getHeight=function() return 100 end}
local thumbnails=0
b.infoPanel.drawTextureScaled=function(_,texture,x,y,w,h)
    thumbnails=thumbnails+1
    assert(w==h and h==b.previewHeight, 'Square thumbnails keep their height and aspect ratio')
    assert(x>=12 and y>=12 and x+w<=12+b.previewSize and y+h<=12+b.previewHeight)
end
b.hasAppearance=false;b.modelAvailable=true;b.appearanceLoading=true
b:layoutDetails();b:drawDetails(b.infoPanel)
assert(thumbnails==0, 'Keep the thumbnail hidden while a model-backed preview loads')
b.modelAvailable=false;b.appearanceLoading=false
b:layoutDetails();b:drawDetails(b.infoPanel)
assert(thumbnails==1, 'Saves without a model must retain their thumbnail fallback')
print('Save Manager layout, status dot, and text checks passed')
-- Saved statistics use small muted text and leave the inventory its remainder.
getTexture=function() return nil end
SaveManagerSummary=dofile('42/media/lua/client/SaveManager/Summary.lua')
b.characterSummary={location='Forest · 100, 201',hours=54,kills=137,weapons={'AK-74','Axe','Hammer'}}
save.problem=nil;save.unavailable=0
b.modelAvailable=true;b.hasAppearance=true
local summaryDrawn={}
b.infoPanel.drawText=function(_,value,x,y,r,g,blue,a,font)
    if value:find('Forest ·',1,true) or value:find(' days',1,true) or value:find(' kills',1,true) or value:find('Favourite:',1,true) then
        summaryDrawn[#summaryDrawn+1]={y=y,r=r,font=font}
    end
end
for _,size in ipairs({16,22}) do
    fontSize=size;sw=1280;sh=800
    b:onResolutionChange();flush(b)
    summaryDrawn={};b:drawDetails(b.infoPanel)
    assert(#summaryDrawn==3)
    for _,row in ipairs(summaryDrawn) do
        assert(row.font==UIFont.Small and row.r<0.6)
        assert(row.y+size<b.inventoryPanel.y)
    end
    contained(b.inventoryPanel,b.infoPanel)
    assert(b.inventoryPanel.height>=150)
end
print('Muted save summary and Deck inventory layout checks passed')

-- Stable details do not rebuild/measure the summary every frame.
local rowsBuilt=0
local originalRows=SaveManagerSummary.rows
SaveManagerSummary.rows=function(...) rowsBuilt=rowsBuilt+1;return originalRows(...) end
b.detailRowsCache=nil
for i=1,30 do b:drawDetails(b.infoPanel) end
assert(rowsBuilt==1, 'Static summary layout should be prepared only once')
fontSize=16;b:onResolutionChange();flush(b);b:drawDetails(b.infoPanel)
assert(rowsBuilt>1, 'Font/size changes must rebuild the cached layout')
SaveManagerSummary.rows=originalRows
print('Static summary reuse and layout invalidation checks passed')

-- Captured extension rows use the existing clipped metadata area; no provider runs.
local originalRequire=require
require=function() return {} end
Events={OnGameStart={Add=function() end},OnPostSave={Add=function() end}}
SaveManagerSummaryStore=dofile('42/media/lua/client/SaveManager/SummaryStore.lua')
require=originalRequire
b.extensionSummary={omitted=1,entries={}}
for i=1,8 do b.extensionSummary.entries[i]={label='Provider '..i,text=string.rep('x',64)} end
for _,size in ipairs({16,22}) do
    fontSize=size;sw=1280;sh=800;b.detailRowsCache=nil
    b:onResolutionChange();flush(b)
    contained(b.inventoryPanel,b.infoPanel)
    assert(b.inventoryPanel.y>=b.metadataY and b.inventoryPanel.height>=1)
    assert(b.inventoryPanel.y+b.inventoryPanel.height<=b.detailsY)
    assert(#SaveManagerSummaryStore.rows(b.extensionSummary)==3)
    local historical=0
    local previousDraw=b.infoPanel.drawText
    b.infoPanel.drawText=function(panel,text,x,y,...)
        if text:find('Last save /',1,true) then
            historical=historical+1
            assert(y>=b.metadataY and y+size<=b.inventoryPanel.y)
        end
        return previousDraw(panel,text,x,y,...)
    end
    b:drawDetails(b.infoPanel)
    b.infoPanel.drawText=previousDraw
    assert(historical==3, 'Historical values are rendered through existing clipped text rows')
end
print('Bounded historical extension rows retain Deck metadata/inventory containment')

-- Preview badges wrap above metadata without touching preview,
-- inventory, warning/footer areas, or the save list's date.
local ids={'ZomBoy','RVInteriorRepair','KnoxDeck','RadialReach','CamperVanUI','KnoxCourier',
    'GunsOfMarz','MarzGuns','1VCESTANDARD','KI5campers','82porsche911',
    'Authentic Z - Current','AuthenticZLite','VB_CommonSense'}
save.brands=SaveManagerModel.brands({activeMods={getMods=function() return {
    size=function() return #ids end,get=function(_,i) return ids[i+1] end,
} end}})
getTextManager=function() return {
    getFontHeight=function(_,font) return font=='medium' and fontSize+4 or fontSize end,
    MeasureStringX=function(_,font,value) return #value*fontSize/2 end,
} end
SaveManagerUI.clearCache()
b.preview=nil
b.brandPanel=child(b.infoPanel,'brandPanel',200,50)
b.brandPanel.setBrands=function(self,brands) self.brands=brands end
for _,resolution in ipairs({{1024,768},{1280,800},{1920,1080}}) do
    sw,sh=resolution[1],resolution[2]
    for _,size in ipairs({16,22}) do
        fontSize=size
        for _,appearance in ipairs({false,true}) do
            b.modelAvailable=appearance;b.hasAppearance=appearance
            save.problem='Missing maps: Example';save.unavailable=2
            b:onResolutionChange();flush(b)
            local badgeCount,brandLabels=0,0
            b.infoPanel.drawRectBorder=function(_,x,y,w,h)
                badgeCount=badgeCount+1
                assert(x>=b.previewSize+28 and x+w<=b.infoPanel.width-12)
                assert(y>=b.brandingY)
            end
            b.infoPanel.drawText=function(_,value,x,y,r,g,blue,a,font)
                for _,brand in ipairs(save.brands) do
                    if value==brand.name or value==brand.shortName then
                        brandLabels=brandLabels+1
                        assert(y>=b.brandingY)
                        assert(r<0.8 and font==UIFont.Small)
                    end
                end
            end
            b:drawDetails(b.infoPanel)
            SaveManagerUI.brandBadges(b.infoPanel,save.brands,b.previewSize+28,b.brandingY,b.infoPanel.width-b.previewSize-46)
            assert(badgeCount==10 and brandLabels==10, 'Each family gets one complete badge, even when multiple family IDs are saved')
            contained(b.inventoryPanel,b.infoPanel)
            contained(b.brandPanel,b.infoPanel)
            assert(b.brandPanel.y+b.brandPanel.height<b.metadataY)
            assert(b.inventoryPanel.height>=64, 'Many badges must leave a usable inventory viewport')
            assert(b.inventoryPanel.y>=b.metadataY and b.inventoryPanel.y+b.inventoryPanel.height<=b.detailsY)
            assert(b.detailsY+3*(size+6)<=b.infoPanel.height)
            local marks=0
            b.listbox.drawRectBorder=function() end
            b.listbox.drawRect=function(_,x,y,w,h)
                if w==3 then
                    marks=marks+1
                    assert(x>=12 and x+w<=b.listbox.width-24)
                    assert(y>=0 and y+h<b.listbox.itemheight)
                end
            end
            b.listbox.itemheight=math.max(72,2*size+32)
            b.listbox.drawText=function(_,value,x,y,r,g,blue,a,font)
                if y==18+getTextManager():getFontHeight(UIFont.Medium) then
                    assert(x+SaveManagerUI.measure(font,value)<=b.listbox.width-36+12)
                end
            end
            SaveManagerBrowser.drawSave(b.listbox,0,{item=save,index=2})
            assert(marks==0, 'Save list rows must not draw mod markers')
        end
    end
end
assert(SaveManagerUI.brandBadges(nil,{},0,0,200)==0)
assert(SaveManagerUI.brandBadges(nil,save.brands,0,0,0)==0)
local brandedY=b.metadataY
save.brands={};b:layoutDetails()
assert(b.metadataY<brandedY, 'Removing all branded mods restores the original compact header')
assert(not b.brandPanel.visible)
print('Saved-mod branding, wrapping, font scaling, date separation and pane containment checks passed')

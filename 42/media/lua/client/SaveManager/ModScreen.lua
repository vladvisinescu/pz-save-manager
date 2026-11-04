require "ISUI/ISPanelJoypad"
require "ISUI/ISScrollingListBox"
require "ISUI/ISButton"
require "ISUI/ISComboBox"
require "ISUI/ISTextEntryBox"
require "SaveManager/ModSession"
require "SaveManager/UI"
require "SaveManager/PresetScreen"
require "SaveManager/NewModsScreen"

SaveManagerModScreen = ISPanelJoypad:derive("SaveManagerModScreen")
local P = SaveManagerModScreen
local text, rect = SaveManagerUI.clipped, SaveManagerUI.bounds
local function arrivalsOpen(screen)
    return screen.newModsScreen and screen.newModsScreen:isVisible()
end
function P:new(browser,globalMode)
    local o=ISPanelJoypad.new(self,0,0,math.floor(browser.width*0.9),math.floor(browser.height*0.9))
    o.browser=browser
    o.globalMode=globalMode==true
    o.backgroundColor={r=0.045,g=0.055,b=0.048,a=1}
    o.filter=1
    return o
end
function P:createChildren()
    self.search=ISTextEntryBox:new("",20,64,400,40)
    self.search:initialise(); self:addChild(self.search)
    self.search.onTextChange=function() self:refresh() end
    self.list=ISScrollingListBox:new(20,116,600,400)
    self.list:initialise()
    self.list.itemheight=math.max(64,getTextManager():getFontHeight(UIFont.Medium)+getTextManager():getFontHeight(UIFont.Small)+20)
    self.list.statusDot=getTexture("media/ui/RadioButtonIndicator.png")
    self.list.doDrawItem=P.drawRow
    self.list:setOnMouseDoubleClick(self,P.toggle)
    self.list.onJoypadDown=function(_,button,data) self:controller(button,data) end
    self.list.onGainJoypadFocus=function(list,data)
        ISPanelJoypad.onGainJoypadFocus(list,data)
        list.joypadFocused=true
        list:setISButtonForB(self.cancelButton)
        list:setISButtonForX(self.toggleButton); list:setISButtonForY(self.applyButton)
    end
    self.list.onLoseJoypadFocus=function(list,data)
        ISPanelJoypad.onLoseJoypadFocus(list,data);list.joypadFocused=false
    end
    self:addChild(self.list)
    local function button(title,callback)
        local b=ISButton:new(0,0,180,48,title,self,callback)
        b:initialise();self:addChild(b)
        SaveManagerUI.styleButton(b,callback==P.apply)
        b.onJoypadDown=function(target,pressed,data)
            if pressed==Joypad.AButton then target:forceClick() else self:controller(pressed,data) end
        end
        return b
    end
    self.toggleButton=button("Toggle mod",P.toggle)
    self.workshopButton=button("Steam Workshop",P.openWorkshop)
    self.cancelButton=button("Cancel / Discard",P.cancel)
    self.applyButton=button("Apply Changes",P.apply)
    self.reviewButton=button("Review changes",P.review)
    self.presetsButton=button("Presets",P.openPresets)
    if self.globalMode then
        self.vanillaButton=button("Vanilla Mods",P.openVanilla)
        self.vanillaButton:setTooltip("Open vanilla controls for favourites, mod order, map priorities and full mod details. Apply or discard pending changes first (V).")
    end
    SaveManagerUI.setActionIcon(self.toggleButton,"media/ui/inventoryPanes/Tickbox_Tick.png",self)
    SaveManagerUI.setActionIcon(self.cancelButton,"media/ui/inventoryPanes/Tickbox_Cross.png",self)
    SaveManagerUI.setActionIcon(self.applyButton,"media/ui/inventoryPanes/Tickbox_Tick.png",self)
    SaveManagerUI.setActionIcon(self.reviewButton,"media/ui/inventoryPanes/Button_Info.png",self)
    self.reviewButton:setTooltip("See every mod that will be enabled or disabled, including dependency changes (C)")
    self.closeButton=button("X",P.cancel)
    SaveManagerUI.setCloseIcon(self.closeButton)
    self.closeButton:setTooltip("Close / Discard")
    self.filterButton=ISComboBox:new(0,0,210,46,self,function()
        self.filter=self.filterButton.selected;self:refresh()
    end)
    self.filterButton:initialise()
    self.filterButton:addOption("Save's mods")
    self.filterButton:addOption("All mods")
    self.filterButton:addOption("Problems")
    self.filterButton:addOption("Pending changes")
    self.filterButton:addOption("New mods")
    self:addChild(self.filterButton)
    self.search.tooltip="Search mods by name or ID"
    self.detailPanel=ISPanelJoypad:new(0,0,100,100)
    self.detailPanel:initialise()
    self.detailPanel.background = false
    self.detailPanel.prerender=function(panel) self:drawDetails(panel) end
    self.detailPanel.onJoypadDown=function(_,button,data) self:controller(button,data) end
    self.detailPanel.onGainJoypadFocus=self.list.onGainJoypadFocus
    self.detailPanel.onLoseJoypadFocus=self.list.onLoseJoypadFocus
    self:addChild(self.detailPanel)
    self:removeChild(self.toggleButton)
    self.detailPanel:addChild(self.toggleButton)
    self:removeChild(self.workshopButton)
    self.detailPanel:addChild(self.workshopButton)
    self.presetScreen=SaveManagerPresetScreen:new(self)
    self.presetScreen:initialise();self:addChild(self.presetScreen)
    self.presetScreen:setVisible(false)
    self.newModsScreen=SaveManagerNewModsScreen:new(self)
    self.newModsScreen:initialise();self:addChild(self.newModsScreen)
    self.newModsScreen:setVisible(false)
    self:layout()
end
function P:layout()
    local sw,sh=getCore():getScreenWidth(),getCore():getScreenHeight()
    self:setWidth(math.min(1080,math.floor(sw*0.86)))
    self:setHeight(math.min(680,math.floor(sh*0.82)))
    self:setX(math.floor((sw-self.width)/2));self:setY(math.floor((sh-self.height)/2))
    local left=math.floor(self.width*0.52)
    rect(self.closeButton,self.width-60,12,40,40)
    if self.vanillaButton then rect(self.vanillaButton,self.width-224,12,152,40) end
    rect(self.search,20,64,left-32-116,40)
    rect(self.presetsButton,left-116,64,104,40)
    rect(self.list,20,116,left-32,self.height-216)
    rect(self.detailPanel,left+8,64,self.width-left-28,self.height-164)
    local medium=getTextManager():getFontHeight(UIFont.Medium)
    self.imageY=medium+26
    self.imageH=math.min(144,math.floor(self.detailPanel.height*0.27))
    rect(self.toggleButton,16,self.imageY+self.imageH+16,self.detailPanel.width-32,48)
    rect(self.workshopButton,16,self.toggleButton.y+60,self.detailPanel.width-32,40)
    local buttonWidth=math.min(210,math.floor((self.width-88)/4))
    rect(self.cancelButton,20,self.height-66,buttonWidth,46)
    rect(self.filterButton,20+buttonWidth+16,self.height-66,buttonWidth,46)
    rect(self.applyButton,self.width-20-buttonWidth,self.height-66,buttonWidth,46)
    rect(self.reviewButton,self.applyButton.x-buttonWidth-16,self.height-66,buttonWidth,46)
    if self.presetScreen then self.presetScreen:layout() end
    if self.newModsScreen then self.newModsScreen:layout() end
end
function P:open(save,data)
    self.save=save;self.filter=self.globalMode and 2 or 1;self.error=nil;self.notice=nil
    if self.newModsScreen then self.newModsScreen:setVisible(false) end
    self.filterButton.selected=self.filter
    if self.filterButton.options then self.filterButton.options[1]=self.globalMode and "Selected mods" or "Save's mods" end
    self.search:setText("")
    self.session=nil
    self.list:clear()
    self.imageID=nil;self.image=nil
    if self.globalMode then self.session,self.error=SaveManagerModSession.newGlobal(self)
    else self.session,self.error=SaveManagerModSession.new(save.folder,self) end
    self.notice=self.session and self.session.trackingError
    if self.session and self.session.newModsPopup and #self.session:rows("",5)>0 then self.filter=5 end
    self.toggleButton:setEnable(false);self.applyButton:setEnable(false);self.reviewButton:setEnable(false)
    self.workshopButton:setEnable(false)
    self:refresh()
    self.presetsButton:setEnable(self.session~=nil)
    self:layout()
    self:setCapture(true)
    self:setVisible(true,data)
    if self.session and self.session.newModsPopup then self.newModsScreen:open() end
end
function P:updateView()
    if self.session and self.session.batching then return end
    if self.session then self.session:invalidateChanges() end
    self:refresh(true)
end
function P:refresh(keepRows)
    if not self.session then return end
    self.list.showChanges=self.filter==4
    if keepRows then
        -- Native dependency callbacks can fire several times during a toggle.
        -- Update state in place; only explicit search/filter changes rebuild.
        local byID,visible={},{}
        for _,row in ipairs(self.session:rows("",2)) do byID[row.id]=row end
        for _,item in ipairs(self.list.items) do
            if byID[item.item.id] then item.item=byID[item.item.id] end
            visible[item.item.id]=true
        end
        -- New dependency changes must also appear during review. Keep existing
        -- rows in place, including reverted changes, so toggling never jumps.
        if self.filter==4 then
            for _,row in ipairs(self.session:rows(self.search:getInternalText(),4)) do
                if not visible[row.id] then self.list:addItem(row.id,row) end
            end
        end
        return
    end
    local selected=self.list.items[self.list.selected]
    local id=selected and selected.item.id
    local index=self.list.selected
    self.list:clear()
    local keep
    for _,row in ipairs(self.session:rows(self.search:getInternalText(),self.filter)) do
        self.list:addItem(row.id,row)
        if id==row.id then keep=#self.list.items end
    end
    self.list.selected=keep or math.max(1,math.min(index,#self.list.items))
    if #self.list.items>0 then self.list:ensureVisible(self.list.selected) end
    self.filterButton.selected=self.filter
end
function P.drawRow(list,y,item)
    local row=item.item
    if list.selected==item.index then
        list:drawRect(0,y,list.width,list.itemheight-1,0.95,0.14,0.20,0.16)
        list:drawRectBorder(2,y+2,list.width-4,list.itemheight-4,1,0.46,0.56,0.48)
    end
    if list.statusDot then
        list:drawTextureScaled(list.statusDot,10,y+(list.itemheight-28)/2,28,28,1,
            row.active and 0.43 or 0.40,row.active and 0.62 or 0.43,row.active and 0.46 or 0.41)
    end
    local badgeWidth=row.isNew and SaveManagerUI.measure(UIFont.Small,"NEW")+12 or 0
    if row.isNew then
        list:drawRect(2,y+6,3,list.itemheight-12,0.85,0.70,0.78,0.55)
        text(list,"NEW",list.width-22-badgeWidth,y+8,badgeWidth,UIFont.Small,0.70,0.78,0.55)
    end
    text(list,row.name,46,y+6,list.width-68-badgeWidth,UIFont.Medium)
    local status=not row.available and "Unavailable" or (row.data.isIncompatible and "Conflicts with an enabled mod" or "Installed")
    local state=row.active and "Enabled" or "Disabled"
    if list.showChanges then state=row.changed and (row.active and "Will enable" or "Will disable") or "Unchanged" end
    text(list,state.."  |  "..status.."  |  "..row.id,46,y+12+getTextManager():getFontHeight(UIFont.Medium),list.width-68,UIFont.Small,0.67,0.72,0.68)
    return y+list.itemheight
end
function P:prerender()
    ISPanelJoypad.prerender(self)
    text(self,self.globalMode and "MODS" or "MODS FOR "..(self.save and self.save.saveName or ""),20,16,self.width-(self.globalMode and 244 or 100),UIFont.Large)
    local selected=self.session and self.list.items[self.list.selected]
    local row=selected and selected.item
    self.toggleButton:setVisible(row~=nil)
    self.workshopButton:setVisible(row~=nil)
    if not row then
        self.imageID=nil;self.image=nil
        self.toggleButton:setEnable(false)
        self.workshopButton:setEnable(false)
    end
    if not self.session then
        if self.vanillaButton then self.vanillaButton:setEnable(true) end
        text(self,self.error or "Could not open mods",20,self.height-92,self.width-40,UIFont.Small)
        return
    end
    local added,removed=self.session:changes()
    local changed=added+removed>0 or self.session.orderChanged==true
    local note=(self.session.orderChanged and added+removed==0 and "Mod load order changed") or self.notice
        or (self.filter==4 and "Includes dependency changes" or (self.globalMode and "Global mods for this installation" or "Changes apply only to this save"))
    text(self,self.error or ("Pending: "..added.." to enable / "..removed.." to disable   |   "..note),20,self.height-92,self.width-40,UIFont.Small)
    self.toggleButton:setEnable(row~=nil and (row.active or (row.available and not row.data.isIncompatible)))
    self.applyButton:setEnable(changed)
    if self.vanillaButton then self.vanillaButton:setEnable(not changed) end
    self.reviewButton:setEnable(added+removed>0)
    local workshopID=self:workshopID()
    local overlayEnabled=isSteamOverlayEnabled()
    self.workshopButton:setEnable(workshopID~=nil and overlayEnabled)
    self.workshopButton:setTooltip(not workshopID and "This mod has no known Steam Workshop page" or
        (overlayEnabled and "Open this mod's Workshop page in the Steam overlay (W)" or "Enable the Steam overlay to open this Workshop page"))
    if row then self.toggleButton:setTitle(row.active and "Enabled - Disable" or "Disabled - Enable") end
end
function P:drawDetails(panel)
    ISPanelJoypad.prerender(panel)
    panel:drawRectBorder(0,0,panel.width,panel.height,0.65,0.36,0.42,0.37)
    local selected=self.list.items[self.list.selected]
    local row=selected and selected.item
    local x,w=16,panel.width-32

    if not row then text(panel,self.filter==4 and "No changes in this view" or "No mods in this view",x,16,w,UIFont.Medium);return end
    text(panel,row.name,x,14,w,UIFont.Medium)
    if self.imageID~=row.id then
        self.imageID=row.id;self.image=nil
        if row.data then
            local info=row.data.modInfo
            if info:getPosterCount()>0 then self.image=getTexture(info:getPoster(0)) end
            if not self.image and info:getIcon()~="" then self.image=getTexture(info:getIcon()) end
        end
    end
    local imageY,imageH=self.imageY,self.imageH
    panel:drawRect(x,imageY,w,imageH,1,0.025,0.035,0.03)
    if self.image then
        local scale=math.min(w/self.image:getWidth(),imageH/self.image:getHeight())
        local iw,ih=self.image:getWidth()*scale,self.image:getHeight()*scale
        panel:drawTextureScaled(self.image,x+(w-iw)/2,imageY+(imageH-ih)/2,iw,ih,1,1,1,1)
    else text(panel,"No mod image available",x+16,imageY+(imageH-getTextManager():getFontHeight(UIFont.Small))/2,w-32,UIFont.Small) end
    local line=getTextManager():getFontHeight(UIFont.Small)+6
    local y=self.workshopButton.y+self.workshopButton.height+16
    text(panel,"Required mods are enabled automatically.",x,y,w,UIFont.Small,0.67,0.72,0.68)
    text(panel,"Disabling a requirement also disables dependents.",x,y+line,w,UIFont.Small,0.67,0.72,0.68)
    y=y+line*2+12
    text(panel,"Dependencies:",x,y,w,UIFont.Medium)
    y=y+getTextManager():getFontHeight(UIFont.Medium)+10
    if row.data then
        local requirements={}
        for id in pairs(row.data.requireMods or {}) do requirements[#requirements+1]=id end
        table.sort(requirements)
        if #requirements==0 then requirements={"None declared"} end
        for _,id in ipairs(requirements) do
            if y+line<panel.height-12 then text(panel,id,x,y,w,UIFont.Small);y=y+line end
        end
    elseif y+line<panel.height-12 then text(panel,"Missing mod: disable to remove its saved ID.",x,y,w,UIFont.Small) end
end
function P:toggle()
    if arrivalsOpen(self) then return end
    if self.presetScreen and self.presetScreen:isVisible() then return end
    if not self.session then return end
    self.notice=nil
    local item=self.list.items[self.list.selected]
    self.session:toggle(item and item.item)
    self:refresh(true)
end
function P:workshopID()
    local selected=self.list.items[self.list.selected]
    local row=selected and selected.item
    local info=row and row.data and row.data.modInfo
    local id=info and info:getWorkshopID()
    id=id and tostring(id)
    if id and id:match("^[1-9]%d*$") then return id end
    return nil
end
function P:openWorkshop()
    if arrivalsOpen(self) then return end
    if self.presetScreen and self.presetScreen:isVisible() then return end
    local id=self:workshopID()
    if id and isSteamOverlayEnabled() then activateSteamOverlayToWorkshopItem(id) end
end
function P:review()
    if arrivalsOpen(self) then return end
    if not self.session then return end
    self.search:unfocus();self.search:setText("")
    self.filter=4
    self:refresh()
    if self.joyfocus then
        self.joyfocus.focus=self.list;updateJoypadFocus(self.joyfocus)
    end
end
function P:openPresets()
    if arrivalsOpen(self) then return end
    if not self.session then return end
    self.search:unfocus()
    self.presetScreen:open()
end
function P:cycleFilter()
    if arrivalsOpen(self) then return end
    self.filter=self.filter%5+1;self:refresh()
end
function P:finish()
    if arrivalsOpen(self) then return end
    if self.presetScreen and self.presetScreen:isVisible() then return end
    local data=self.joyfocus
    self.search:unfocus();self:setCapture(false);self:setVisible(false)
    if self.globalMode then
        self.browser.bottomPanel:setVisible(true)
        if data then data.focus=self.browser;updateJoypadFocus(data) end
    else
        if self.browser.modBackdrop then self.browser.modBackdrop:setVisible(false) end
        self.browser:setSaveGamesList()
        self.browser:setVisible(true,data)
    end
    self.session=nil;self.image=nil;self.imageID=nil
end
function P:cancel() self:finish() end
function P:openVanilla()
    if not self.globalMode or arrivalsOpen(self) then return end
    if self.presetScreen and self.presetScreen:isVisible() then return end
    if self.session and self.session:hasChanges() then return end
    self:finish()
    self.openNative()
end
function P:apply()
    if arrivalsOpen(self) then return end
    if self.presetScreen and self.presetScreen:isVisible() then return end
    if not self.session then return end
    local ok,err,reset=self.session:apply()
    if ok then
        self:finish()
        if reset then
            self.browser.bottomPanel:setVisible(false)
            getCore():ResetLua("default","modsChanged")
        end
    else self.error="Could not apply changes: "..err end
end
function P:onGainJoypadFocus(data)
    ISPanelJoypad.onGainJoypadFocus(self,data)
    if arrivalsOpen(self) then
        data.focus=self.newModsScreen.list;updateJoypadFocus(data);return
    end
    self.search:unfocus(); data.focus=self.list;updateJoypadFocus(data)
end
function P:controller(button,data)
    if arrivalsOpen(self) then self.newModsScreen:controller(button,data);return end
    if self.presetScreen and self.presetScreen:isVisible() then return end
    if button==Joypad.AButton then self.toggleButton:forceClick()
    elseif button==Joypad.BButton then self:cancel()
    elseif button==Joypad.XButton then self.toggleButton:forceClick()
    elseif button==Joypad.YButton then self.applyButton:forceClick() end
end
function P:onJoypadNavigateStart_Descendant()
    if arrivalsOpen(self) then return end
    self.list.joypadNavigate={up=self.search,right=self.detailPanel,down=self.filterButton}
    self.detailPanel.joypadNavigate={left=self.list,down=self.toggleButton}
    self.toggleButton.joypadNavigate={up=self.detailPanel,down=self.workshopButton,left=self.list}
    self.workshopButton.joypadNavigate={up=self.toggleButton,down=self.reviewButton,left=self.list}
    self.filterButton.joypadNavigate={up=self.list,right=self.reviewButton,left=self.cancelButton}
    self.reviewButton.joypadNavigate={up=self.workshopButton,left=self.filterButton,right=self.applyButton}
    self.applyButton.joypadNavigate={up=self.workshopButton,left=self.reviewButton}
    self.cancelButton.joypadNavigate={up=self.list,right=self.filterButton}
    self.search.joypadNavigate={down=self.list}
    self.search.joypadNavigate.right=self.presetsButton
    if self.presetsButton then self.presetsButton.joypadNavigate={left=self.search,down=self.list,right=self.detailPanel} end
    if self.vanillaButton then
        self.presetsButton.joypadNavigate.up=self.vanillaButton
        self.vanillaButton.joypadNavigate={left=self.search,down=self.presetsButton,right=self.closeButton}
        self.closeButton.joypadNavigate={left=self.vanillaButton,down=self.detailPanel}
    end
end
function P:onJoypadDown_Descendant(child,button,data)
    if arrivalsOpen(self) then self.newModsScreen:controller(button,data);return end
    if child==self.filterButton and not self.filterButton.expanded then
        self:controller(button,data)
        return
    end
    if child==self.search and button==Joypad.BButton then data.focus=self.list;updateJoypadFocus(data) end
end
function P:keyboard(key)
    if arrivalsOpen(self) then self.newModsScreen:keyboard(key);return end
    if self.presetScreen and self.presetScreen:isVisible() then self.presetScreen:keyboard(key);return end
    if self.search:isFocused() then
        if key==Keyboard.KEY_ESCAPE or key==Keyboard.KEY_RETURN or key==Keyboard.KEY_TAB then self.search:unfocus() end
        return
    end
    if key==Keyboard.KEY_ESCAPE then self:cancel()
    elseif key==Keyboard.KEY_RETURN or key==Keyboard.KEY_SPACE or key==Keyboard.KEY_X then self.toggleButton:forceClick()
    elseif key==Keyboard.KEY_F or key==Keyboard.KEY_TAB then self.search:focus()
    elseif key==Keyboard.KEY_S then self:cycleFilter()
    elseif key==Keyboard.KEY_C then self.reviewButton:forceClick()
    elseif key==Keyboard.KEY_P then self.presetsButton:forceClick()
    elseif key==Keyboard.KEY_W then self.workshopButton:forceClick()
    elseif self.vanillaButton and key==Keyboard.KEY_V then self.vanillaButton:forceClick()
    elseif key==Keyboard.KEY_Y then self.applyButton:forceClick()
    elseif key==Keyboard.KEY_UP or key==Keyboard.KEY_DOWN then
        self.list.selected=math.max(1,math.min(#self.list.items,self.list.selected+(key==Keyboard.KEY_UP and -1 or 1)))
        if #self.list.items>0 then self.list:ensureVisible(self.list.selected) end
    end
end
function P:onKeyRelease() end
function P:onResolutionChange() self:layout() end

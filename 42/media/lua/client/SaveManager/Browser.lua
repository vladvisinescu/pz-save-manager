require "OptionScreens/LoadGameScreen"
require "ISUI/ISComboBox"
require "ISUI/ISTextEntryBox"
require "ISUI/ISModalDialog"
require "SaveManager/Model"
require "SaveManager/LoadPrompt"
require "SaveManager/ModScreen"
require "SaveManager/UI"
require "SaveManager/AppearanceStore"
require "SaveManager/InventoryStore"
require "SaveManager/SummaryStore"
require "SaveManager/InventoryPanel"
require "SaveManager/BrandPanel"
require "SaveManager/PreviewMotion"
require "SaveManager/PreviewDance"
if isDemo() then return end

SaveManagerBrowser = LoadGameScreen:derive("SaveManagerBrowser")
local B, M = SaveManagerBrowser, SaveManagerModel
local clipped, bounds = SaveManagerUI.clipped, SaveManagerUI.bounds
local function detailRows(browser,save)
    local width=browser.infoPanel.width-browser.previewSize-40
    local font=getTextManager():getFontHeight(UIFont.Small)
    local cache=browser.detailRowsCache
    if cache and cache.save==save and cache.width==width and cache.font==font and
        cache.summary==browser.characterSummary and cache.icon==browser.summaryWeaponIcon and
        cache.extensions==browser.extensionSummary and cache.extensionSource==SaveManagerSummaryStore and
        cache.source==SaveManagerSummary and cache.difficulty==(save and save.difficulty) and
        cache.players==(save and save.players) then return cache.rows,cache.quiet end
    local rows=M.detailRows(save)
    if rows[1] and rows[1]:sub(1,10)=="Survivor: " then table.remove(rows,1) end
    local quiet=SaveManagerSummary and SaveManagerSummary.rows(browser.characterSummary,width,browser.summaryWeaponIcon) or {}
    local count=#quiet
    for _,row in ipairs(rows) do quiet[#quiet+1]=row end
    if SaveManagerSummaryStore then
        for _,row in ipairs(SaveManagerSummaryStore.rows(browser.extensionSummary)) do quiet[#quiet+1]=row end
    end
    browser.detailRowsCache={save=save,width=width,font=font,summary=browser.characterSummary,
        extensions=browser.extensionSummary,extensionSource=SaveManagerSummaryStore,
        icon=browser.summaryWeaponIcon,source=SaveManagerSummary,difficulty=save and save.difficulty,
        players=save and save.players,rows=quiet,quiet=count}
    return quiet,count
end
local function showRoster(browser,save)
    return save and #(save.players or {})>((browser.hasAppearance or browser.modelAvailable) and 1 or 0)
end
local function warnings(browser, save)
    local result = {}
    if browser.appearanceReason then result[#result+1]=browser.appearanceReason end
    if browser.error then result[#result + 1] = browser.error end
    if save and save.problem then result[#result + 1] = save.problem end
    if save and save.unavailable and save.unavailable > 0 then
        result[#result + 1] = save.unavailable .. (save.unavailable == 1 and " unavailable mod" or " unavailable mods")
    end
    return result
end

function B:create()
    self.searchLabel = ISLabel:new(16, 56, 28, "Search saves", 1, 1, 1, 1, UIFont.Medium, true)
    self.searchLabel:initialise(); self:addChild(self.searchLabel)
    self.searchEntry = ISTextEntryBox:new("", 16, 54, 200, 30)
    self.searchEntry.font = UIFont.Medium
    self.searchEntry:initialise(); self.searchEntry:instantiate()
    self.searchEntry:setClearButton(true)
    self.searchEntry.onTextChange = function() self:rebuild() end
    self:addChild(self.searchEntry)
    self.listbox = ISScrollingListBox:new(16, 100, 400, 400)
    self.listbox:initialise(); self.listbox:instantiate()
    self.listbox.drawBorder = true
    self.listbox.itemheight = math.max(72, getTextManager():getFontHeight(UIFont.Medium) + getTextManager():getFontHeight(UIFont.Small) + 28)
    self.listbox.doDrawItem = B.drawSave
    self.listbox:setOnMouseDoubleClick(self, LoadGameScreen.onDblClickWorld)
    self.listbox.browser=self
    self.listbox.onJoypadDown=B.onDetailJoypadDown
    self:addChild(self.listbox)
    self.infoPanel = ISPanelJoypad:new(0, 0, 100, 100)
    self.infoPanel:initialise()
    self.infoPanel.browser = self
    self.infoPanel.prerender = function(panel) panel.browser:drawDetails(panel) end
    self.infoPanel.onGainJoypadFocus = self.onGainJoypadFocus_child
    self.infoPanel.onJoypadDown = B.onDetailJoypadDown
    self:addChild(self.infoPanel)
    self.inventoryPanel=SaveManagerInventoryPanel:new(self)
    self.inventoryPanel:initialise()
    self.infoPanel:addChild(self.inventoryPanel)
    self.brandPanel=SaveManagerBrandPanel:new(self)
    self.brandPanel:initialise()
    self.infoPanel:addChild(self.brandPanel)
    self.previewCover=ISPanel:new(0,0,100,100)
    self.previewCover:initialise()
    self.previewCover.backgroundColor={r=0.035,g=0.045,b=0.04,a=1}
    self.previewCover.borderColor={r=0.25,g=0.30,b=0.27,a=1}
    self.previewCover.prerender=function(panel)
        ISPanel.prerender(panel)
        if self.appearanceLoading then SaveManagerUI.spinner(panel,panel.width/2,panel.height/2)
        else panel:drawTextCentre("Preview unavailable",panel.width/2,panel.height/2-8,0.6,0.67,0.62,1,UIFont.Small) end
    end
    self.previewCover.onMouseDown=function() return true end
    self.previewCover.onMouseUp=function() return true end
    self.previewCover:setVisible(false)
    self.infoPanel:addChild(self.previewCover)
    self.sortBox = ISComboBox:new(0, 0, 180, 28, self, B.rebuild)
    self.sortBox:initialise()
    self.sortBox:addOption("Recent")
    self.sortBox:addOption("Character A-Z")
    self.sortBox:addOption("Mode")
    self:addChild(self.sortBox)
    local function button(title, internal, callback)
        local control = ISButton:new(0, 0, 150, 48, title, self, callback or B.onOptionMouseDown)
        control.internal = internal
        control:initialise(); control:instantiate(); self:addChild(control)
        return control
    end
    self.backButton = button(getText("UI_btn_back"), "BACK")
    self.playButton = button(getText("UI_btn_play"), "PLAY")
    self.playButton:setSound("activate", nil)
    self.deleteButton = button("Delete save", "DELETE")
    self.modsButton = button("Manage Mods", nil, B.manageMods)
    SaveManagerUI.setActionIcon(self.backButton, "media/ui/ArrowLeft.png", self)
    SaveManagerUI.setActionIcon(self.playButton, "media/ui/speedControls/Play_Off.png", self)
    SaveManagerUI.setActionIcon(self.deleteButton, "media/ui/trashIcon.png", self)
    SaveManagerUI.setActionIcon(self.modsButton, "media/ui/inventoryPanes/Button_Gear.png", self)
    self.closeButton = button("X", nil, B.close)
    SaveManagerUI.setCloseIcon(self.closeButton)
    self.closeButton:setTooltip("Close")
    self.deleteButton:setTooltip("Delete this entire world and all its characters. Confirmation required (Delete).")
    for _, button in ipairs({self.backButton, self.playButton, self.deleteButton, self.modsButton, self.closeButton}) do
        SaveManagerUI.styleButton(button, button == self.playButton)
        button.onGainJoypadFocus = B.onGainJoypadFocus_button
    end
    for _, control in ipairs({self.listbox, self.searchEntry}) do
        control.onGainJoypadFocus = B.onGainJoypadFocus_child
        control.onLoseJoypadFocus = LoadGameScreen.onLoseJoypadFocus_child
        control.onJoypadBeforeDeactivate = function() self:onJoypadBeforeDeactivate() end
    end
    self:layout()
    self:setVisible(false)
end

function B:layout()
    local p, top, bottom = 16, 100, self.height - 84
    local originalLeft = math.floor((self.width - p * 3) * 0.43)
    local left = math.floor((self.width - p * 3) * 0.23)
    self.previewExtraWidth = originalLeft - left
    local labelWidth = SaveManagerUI.measure(UIFont.Medium, self.searchLabel.name)
    local sortWidth = math.min(185, math.floor(originalLeft * 0.38))
    bounds(self.searchLabel, p, 56, labelWidth, 28)
    bounds(self.searchEntry, p + labelWidth + 12, 54, originalLeft - labelWidth - sortWidth - 24, 30)
    bounds(self.sortBox, p + originalLeft - sortWidth, 54, sortWidth, 30)
    bounds(self.closeButton, self.width - p - 40, 10, 40, 40)
    bounds(self.listbox, p, top, left, bottom - top)
    bounds(self.infoPanel, p * 2 + left, top, self.width - left - p * 3, bottom - top)
    self:layoutDetails()
    local gap = 12
    local buttons = {
        {self.playButton,130,self.playButton.title or "Play"},
        {self.modsButton,150,"Manage Mods"},
        {self.deleteButton,110,self.deleteButton.title or "Delete"},
        {self.backButton,110,self.backButton.title or "Back"},
    }
    local total = 0
    for _, item in ipairs(buttons) do
        item[2] = math.max(item[2], SaveManagerUI.measure(UIFont.Small, item[3]) + 52)
        total = total + item[2]
    end
    local scale = math.min(1, (self.width - p * 2 - gap * 3) / total)
    local y = self.height - 66
    bounds(self.backButton, p, y, math.floor(buttons[4][2] * scale), 48)
    local right = self.width - p
    for index = 1, 3 do
        local item = buttons[index]
        local width = math.floor(item[2] * scale)
        bounds(item[1], right - width, y, width, 48)
        right = right - width - gap
    end
end

function B:layoutDetails()
    local w, h = self.infoPanel.width, self.infoPanel.height
    -- Give the preview exactly the space freed by the narrower save list.
    -- Size against the original pane so its height and right-hand content stay put.
    local extra = self.previewExtraWidth or 0
    local originalWidth = w - extra
    local save = self:selectedSave()
    local survivorLine = showRoster(self,save) and 1 or 0
    local small = getTextManager():getFontHeight(UIFont.Small)
    self.metadataY=20+getTextManager():getFontHeight(UIFont.Medium)+small+12
    self.previewSize = math.min(256, math.floor(h * 0.43), math.floor(originalWidth * 0.43)) + extra
    if self.hasAppearance or self.modelAvailable then
        local height=math.max(180,h-36-(survivorLine+#warnings(self,save))*(small+6))
        self.previewSize=math.min(math.floor(originalWidth*0.46),math.floor(height/2)+20)+extra
        self.previewHeight=height
        if self.avatar then SaveManagerAppearance.resize(self.avatar,12,12,self.previewSize,height) end
        self.detailsY=math.max(height+20,self.metadataY+#detailRows(self,save)*(small+6)+12)
    else
        self.previewHeight=self.previewSize-extra
        self.detailsY = math.max(self.previewHeight + 68, self.metadataY + #detailRows(self,save) * (small + 6) + 12)
    end
    self.brandingY=self.metadataY
    local brandHeight=SaveManagerUI.brandBadges(nil,save and save.brands,0,0,w-self.previewSize-46)
    -- Reserve inventory space when many families wrap at Deck/large-font sizes.
    local footerLines=survivorLine+#warnings(self,save)
    local rows=#detailRows(self,save)
    local summaryHeight=rows*(small+6)+(rows>0 and 12 or 0)
    local inventoryReserve=math.max(64,2*(small+12))
    local headerBudget=h-12-footerLines*(small+6)-self.brandingY-summaryHeight-24-inventoryReserve
    self.brandingHeight=math.min(brandHeight,math.max(small+8,math.min(3*(small+14)-6,headerBudget)))
    if self.brandPanel then
        self.brandPanel:setBrands(save and save.brands)
        bounds(self.brandPanel,self.previewSize+28,self.brandingY,w-self.previewSize-40,math.max(1,self.brandingHeight))
        self.brandPanel:setVisible(brandHeight>0)
        if brandHeight==0 and self.joyfocus and self.joyfocus.focus==self.brandPanel then
            self.joyfocus.focus=self.listbox;updateJoypadFocus(self.joyfocus)
        end
    end
    if brandHeight>0 then
        self.metadataY=self.metadataY+self.brandingHeight+12
        self.detailsY=math.max(self.detailsY,self.metadataY+#detailRows(self,save)*(small+6)+12)
    end
    if self.inventoryPanel then
        local footerLines=survivorLine+#warnings(self,save)
        self.detailsY=math.max(self.detailsY,h-12-footerLines*(small+6))
        local x=self.previewSize+28
        local rows=#detailRows(self,save)
        local y=self.metadataY+rows*(small+6)+(rows>0 and 12 or 0)
        bounds(self.inventoryPanel,x,y,w-x-12,math.max(1,self.detailsY-y-12))
        self.inventoryPanel:setVisible(save~=nil)
    end
    if not self.hasAppearance and self.avatar and self.joyfocus and
        (self.joyfocus.focus==self.avatar or self.avatar:isDescendant(self.joyfocus.focus)) then
        self.joyfocus.focus=self.listbox;updateJoypadFocus(self.joyfocus)
    end
    if self.previewCover then bounds(self.previewCover,12,12,self.previewSize,self.previewHeight) end
    self:onJoypadNavigateStart_Descendant()
end

-- Keep native rendering active beneath the opaque cover so mesh/texture work
-- progresses. Lua has no first-render-ready callback; allow several frames and
-- a short settling window before revealing a newly submitted descriptor.
function B:updateAppearanceCover()
    local reveal=self.appearanceReveal
    if reveal then
        reveal.frames=reveal.frames+1
        if getTimestampMs()>=reveal.at and reveal.frames>=3 then
            self.appearanceReveal=nil;self.appearanceLoading=false
            self.avatar.saveManagerRenderedSnapshot=self.avatar.saveManagerSnapshot
        end
    end
    if self.previewCover then
        local show=self.modelAvailable and (self.appearanceLoading or not self.hasAppearance) or false
        self.previewCover:setVisible(show)
        if show then self.previewCover:bringToTop() end
    end
end

function B:updateAppearance(save,retrying)
    if SaveManagerDiagnostics then SaveManagerDiagnostics.count("appearanceRequests") end
    local started=getTimestampMs()
    if not retrying then self.appearanceRetry=nil;self.appearanceStarted=started end
    self.hasAppearance=false
    self.modelAvailable=false;self.appearanceLoading=false;self.appearanceReveal=nil
    self.appearanceReason=nil;self.characterSummary=nil;self.summaryWeaponIcon=nil
    if self.avatar then self.avatar:setVisible(false) end
    if save.problem then return end
    if not SaveManagerAppearanceStore.enabledForSave(save) then
        self.appearanceRetry=nil
        self.appearanceReason="Enable Save Manager in this save's mods, then play and save to capture an outfit"
        return
    end
    local snapshot=retrying and self.appearanceRetry and self.appearanceRetry.snapshot or SaveManagerAppearanceStore.read(save)
    local readMs=getTimestampMs()-started
    if not snapshot then
        self.appearanceReason="Character preview available after playing and saving"
        return
    end
    local ids=SaveManagerAppearanceStore.loadedIDs()
    if SaveManagerAppearance.validate and SaveManagerAppearance.validate(save,snapshot,ids) then
        self.characterSummary=snapshot.summary
        if SaveManagerSummary then
            if self.summaryIconSnapshot~=snapshot or not self.cachedSummaryIcon then
                self.summaryIconSnapshot=snapshot
                self.cachedSummaryIcon=SaveManagerSummary.weaponTexture(snapshot.summary)
            end
            self.summaryWeaponIcon=self.cachedSummaryIcon
        end
    end
    local warm=SaveManagerPreviewWarmup and SaveManagerPreviewWarmup.peek(MainScreen.instance)
    local avatar,reason,pending,assets=SaveManagerAppearance.widget(save,snapshot,ids,
        12,12,200,350,self.avatar or warm)
    if pending then
        self.modelAvailable=true;self.appearanceLoading=true
        self.appearanceRetry=self.appearanceRetry or {save=save,snapshot=snapshot,deadline=started+20000}
        self.appearanceRetry.assets=assets
        self.appearanceRetry.at=getTimestampMs()+100
    else self.appearanceRetry=nil end
    if not avatar then
        self.appearanceReason=pending and "Character preview loading" or
            "Character preview unavailable; showing thumbnail"
        return
    end
    if not self.avatar then
        if SaveManagerPreviewWarmup then SaveManagerPreviewWarmup.adopt(MainScreen.instance,avatar) end
        self.avatar=avatar
        self.infoPanel:addChild(avatar)
        avatar.browser=self
        avatar.onGainJoypadFocus=function(panel,data)
            ISPanelJoypad.onGainJoypadFocus(panel,data)
            panel.joypadFocused=true
        end
        avatar.onLoseJoypadFocus=function(panel,data)
            ISPanelJoypad.onLoseJoypadFocus(panel,data)
            panel.joypadFocused=false
        end
        avatar.onJoypadDown=function(panel,button,data)
            local browser=panel.browser
            if button==Joypad.AButton then browser.playButton:forceClick()
            elseif button==Joypad.BButton then
                data.focus=browser.listbox;updateJoypadFocus(data)
            elseif button==Joypad.YButton then browser:manageMods() end
        end
        avatar.onJoypadDirUp=function(panel,data)
            data.focus=panel.browser.listbox;updateJoypadFocus(data)
        end
        avatar.onJoypadDirDown=function(panel,data)
            data.focus=panel.browser.modsButton;updateJoypadFocus(data)
        end
    end
    self.hasAppearance=true;self.modelAvailable=true
    if avatar.saveManagerSnapshot~=avatar.saveManagerRenderedSnapshot then
        self.appearanceLoading=true
        self.appearanceReveal={at=getTimestampMs()+500,frames=0}
    end
    avatar:setVisible(true)
    local done=getTimestampMs()
    print(string.format("[SaveManager] Preview prepared: cache/read=%dms, build=%dms, Lua wait=%dms",readMs,done-started-readMs,done-(self.appearanceStarted or started)))
end

function B:close()
    self.searchEntry:unfocus()
    self.backButton:forceClick()
end

function B:setSaveGamesList()
    local selected = self:selectedSave()
    self.keepFolder = selected and selected.folder
    self.saves = M.discover()
    self.detailSave = nil
    self:rebuild()
end
function B:selectedSave()
    local row = self.listbox and self.listbox.items[self.listbox.selected]
    return row and row.item
end
function B:rebuild()
    if not self.saves then return end
    local old = self:selectedSave()
    local folder = self.keepFolder or (old and old.folder)
    self.keepFolder = nil
    self.listbox:clear()
    for _, save in ipairs(M.filter(self.saves, self.searchEntry:getInternalText(), self.sortBox.selected)) do
        self.listbox:addItem(save.folder, save)
        if save.folder == folder then self.listbox.selected = #self.listbox.items end
    end
    if #self.listbox.items > 0 then
        self.listbox.selected = math.max(1, math.min(self.listbox.selected, #self.listbox.items))
        self.listbox:ensureVisible(self.listbox.selected)
    end
    if self.detailSave ~= self:selectedSave() then self.detailSave = nil end
end
function B.drawSave(list, y, row)
    local save = row.item
    if list.selected == row.index then list:drawRect(0, y, list.width, list.itemheight - 1, 0.9, 0.14, 0.20, 0.16) end
    if list.joypadFocused and list.selected == row.index then
        list:drawRectBorder(2, y + 2, list.width - 4, list.itemheight - 5, 1, 0.46, 0.56, 0.48)
        list:drawRectBorder(3, y + 3, list.width - 6, list.itemheight - 7, 1, 0.46, 0.56, 0.48)
    end
    local w = list.width - 36
    local survivor=M.primaryCharacter(save)
    SaveManagerUI.characterHeading(list,M.characterName(save),save.gameMode,survivor and survivor.isDead,12,y+12,w)
    local dateY = y + 18 + getTextManager():getFontHeight(UIFont.Medium)
    clipped(list, string.upper(save.lastPlayed), 12, dateY, w, UIFont.Small, 0.49, 0.55, 0.51)
    list:drawRectBorder(0, y, list.width, list.itemheight, 0.25, 0.6, 0.6, 0.6)
    return y + list.itemheight
end
-- Poll XML readiness without re-reading captures or rebuilding descriptors.
-- Native model/texture rendering follows submission and is not timed here.
function B:retryAppearance(save)
    local retry=self.appearanceRetry
    if not retry then return end
    if retry.save~=save then self.appearanceRetry=nil;return end
    local now=getTimestampMs()
    if now>=retry.deadline then
        self.appearanceRetry=nil;self.appearanceLoading=false
        self.appearanceReason="Character preview unavailable"
        return
    end
    if now<retry.at then return end
    retry.at=now+100
    for _,asset in ipairs(retry.assets or {}) do
        local ok,ready=pcall(function() return asset:isReady() end)
        if not ok or not ready then return end
    end
    self:updateAppearance(save,true)
    self:loadFallback(save)
    self:layoutDetails()
end

function B:loadFallback(save)
    if not self.modelAvailable and not self.hasAppearance and self.previewFolder~=save.folder then
        self.preview=getTextureFromSaveDir("thumb.png",save.folder)
        self.previewFolder=save.folder
    end
end

function B:drawDetails(panel)
    if self.modScreen and self.modScreen:isVisible() then
        if self.avatar then self.avatar:setVisible(false) end
        if self.previewCover then self.previewCover:setVisible(false) end
        return
    end
    ISPanelJoypad.prerender(panel)
    local save = self:selectedSave()
    if not save then
        self.hasAppearance=false;self.modelAvailable=false;self.appearanceLoading=false;self.appearanceReveal=nil
        if self.previewCover then self.previewCover:setVisible(false) end
        if self.avatar then self.avatar:setVisible(false) end
        if self.inventoryPanel then self.inventoryPanel:setVisible(false) end
        panel:drawTextCentre("No saves match your search", panel.width / 2, 40, 1, 1, 1, 1, UIFont.Medium)
        if self.error then clipped(panel, self.error, 12, 80, panel.width - 24, UIFont.Small, 0.78, 0.67, 0.54) end
        return
    end
    if self.detailSave ~= save then
        self.detailSave = save
        if save.mapName then self:checkMapsAvailable(save) end
        local _, unavailable = M.mods(save)
        save.unavailable = unavailable
        save.problem = M.problem(save, IsoWorld.getWorldVersion())
        save.checked = true
        -- Keep only the selected preview referenced by this screen.
        self.preview=nil;self.previewFolder=nil;self.detailRowsCache=nil
        self.extensionSummary=not save.problem and SaveManagerSummaryStore and SaveManagerSummaryStore.read(save) or nil
        self:updateAppearance(save)
        self:loadFallback(save)
        if self.inventoryPanel then
            self.inventoryPanel.captureDisabled=not SaveManagerAppearanceStore.enabledForSave(save)
            self.inventoryPanel:setSnapshot(not save.problem and SaveManagerInventoryStore.read(save) or nil)
        end
        self:layoutDetails()
    end
    self:retryAppearance(save)
    self:updateAppearanceCover()
    local size = self.previewSize
    panel:drawRect(12, 12, size, self.previewHeight, 1, 0.035, 0.045, 0.05)
    if not self.modelAvailable and not self.hasAppearance and self.preview then
        local scale = math.min(size / self.preview:getWidth(), self.previewHeight / self.preview:getHeight())
        local w, h = self.preview:getWidth() * scale, self.preview:getHeight() * scale
        panel:drawTextureScaled(self.preview, 12 + (size - w) / 2, 12 + (self.previewHeight - h) / 2, w, h, 1, 1, 1, 1)
    elseif not self.modelAvailable and not self.hasAppearance then clipped(panel, "No preview", 24, self.previewHeight / 2, size - 24, UIFont.Small) end
    local x, width = size + 28, panel.width - size - 40
    local survivor=M.primaryCharacter(save)
    SaveManagerUI.characterHeading(panel,M.characterName(save),save.gameMode,survivor and survivor.isDead,x,14,width)
    clipped(panel,save.lastPlayed,x,20+getTextManager():getFontHeight(UIFont.Medium),width,UIFont.Small,0.49,0.55,0.51)
    local line = getTextManager():getFontHeight(UIFont.Small) + 6
    local rows,quiet=detailRows(self,save)
    for index,detail in ipairs(rows) do
        local muted=index<=quiet
        local y=self.metadataY+(index-1)*line
        if muted then SaveManagerSummary.draw(panel,detail,x,y,width)
        else clipped(panel,detail,x,y,width,UIFont.Small,0.73,0.78,0.74) end
    end
    local detailY = self.detailsY
    if showRoster(self,save) then
        clipped(panel, M.survivors(save), 12, detailY, panel.width - 24, UIFont.Small)
        detailY = detailY + line
    end
    for _, warning in ipairs(warnings(self, save)) do
        clipped(panel, warning, 12, detailY, panel.width - 24, UIFont.Small, 0.72, 0.70, 0.59)
        detailY = detailY + line
    end
end

function B:prerender()
    LoadGameScreen.instance = self
    self.backgroundColor = {r=0.045, g=0.055, b=0.048, a=0.87}
    ISPanel.prerender(self)
    self:drawTextCentre("SAVE MANAGER", self.width / 2, 12, 0.9, 0.95, 0.95, 1, UIFont.Large)
    self:disableBtn()
    self.modsButton:setEnable(self:selectedSave() ~= nil)

end
function B:disableBtn()
    local save = self:selectedSave()
    local version = save and tonumber(save.worldVersion)
    local playable = version and save.mapName and version > 200 and version <= IsoWorld.getWorldVersion()
    if playable then playable = self:checkMapsAvailable(save) end
    if save and not save.playerAlive and save.gameMode == "A Really CD DA" then playable = false end
    self.playButton:setEnable(playable and true or false)
    self.deleteButton:setEnable(save ~= nil)
end
function B:render()
    local hasSave = self:selectedSave() ~= nil
    self.playButton:setVisible(hasSave)
    self.modsButton:setVisible(hasSave)
    self.deleteButton:setVisible(hasSave)
    if self.keyboardTarget and self.keyboardTarget >= 2 then
        local list = self.listbox
        local x, y = list.x, list.y
        self:drawRectBorder(x, y, list.width, list.height, 0.9, 0.46, 0.56, 0.48)
    end
    self:renderJoypadNavigateOverlay(0)
end
function B:manageMods()
    if not self:selectedSave() or (self.modal and self.modal:isVisible()) then return end
    self.searchEntry:unfocus()
    if not self.modScreen then
        self.modBackdrop = ISPanel:new(0, 0, self.width, self.height)
        self.modBackdrop:initialise()
        self.modBackdrop.backgroundColor = {r=0, g=0, b=0, a=0.6}
        self.modBackdrop.borderColor = {r=0, g=0, b=0, a=0}
        self.modBackdrop.onMouseDown = function() return true end
        self.modBackdrop.onMouseUp = function() return true end
        self.modBackdrop.onMouseWheel = function() return true end
        self:addChild(self.modBackdrop)
        self.modBackdrop:setVisible(false)
        self.modScreen = SaveManagerModScreen:new(self)
        self.modScreen:initialise()
        self.modScreen:instantiate()
        self.modScreen:setAnchorRight(false)
        self.modScreen:setAnchorBottom(false)
        MainScreen.instance:addChild(self.modScreen)
    end
    self.modBackdrop:setWidth(self.width); self.modBackdrop:setHeight(self.height)
    self.modBackdrop:setVisible(true)
    self.modScreen:open(self:selectedSave(), self.joyfocus)
    if self.avatar then self.avatar:setVisible(false) end
    if self.previewCover then self.previewCover:setVisible(false) end
    if self.inventoryPanel then self.inventoryPanel:hoverName(nil) end
end
function B:onSavefileModsChanged(folder)
    self:setSaveGamesList()
end
function B:onResolutionChange()
    local sw,sh=getCore():getScreenWidth(),getCore():getScreenHeight()
    self:setWidth(math.min(1440,math.floor(sw*0.94)))
    self:setHeight(math.min(900,math.floor(sh*0.92)))
    self:setX(math.floor((sw-self.width)/2));self:setY(math.floor((sh-self.height)/2))
    self:layout()
    if self.modBackdrop then self.modBackdrop:setWidth(self.width);self.modBackdrop:setHeight(self.height) end
    if self.modScreen then
        self.modScreen:setWidth(self.width); self.modScreen:setHeight(self.height)
        self.modScreen:onResolutionChange()
    end
end
function B:clickPlay()
    local save = self:selectedSave()
    if not save then return end
    local gameMode, saveName = save.gameMode, save.saveName
    self.searchEntry:unfocus()
    SaveManagerLoadPrompt.request(save.folder, function()
        self:setVisible(false)
        local main = MainScreen.instance
        main.bottomPanel:setVisible(true)
        if self.joyfocus then
            self.joyfocus.focus = main
            updateJoypadFocus(self.joyfocus)
        end
        MainScreen.continueLatestSave(gameMode, saveName)
    end, self)
end

function B:onOptionMouseDown(button, x, y)
    if self.modal and self.modal:isVisible() then return end
    local save = self:selectedSave()
    if button.internal ~= "BACK" and not save then return end
    if button.internal == "BACK" then
        self.searchEntry:unfocus()
        self:setVisible(false)
        MainScreen.instance.bottomPanel:setVisible(true)
        MainScreen.instance.loadScreen = self.nativeScreen
        LoadGameScreen.instance = self.nativeScreen
        self.preview = nil
        if self.joyfocus then
            self.joyfocus.focus = MainScreen.instance
            updateJoypadFocus(self.joyfocus)
        end
    elseif button.internal == "PLAY" then
        self:clickPlay()
    elseif button.internal == "DELETE" then
        -- Bind confirmation to this folder even if the selection later changes.
        local deleteName=tostring(M.characterName(save)):gsub("[%z\r\n]", " ") .. "\n"
            .. tostring(save.saveName or save.folder):gsub("[%z\r\n]", " ")
        self.modal = ISModalDialog:new(0, 0, 420, 180, getText("UI_worldscreen_deletesave") .. "\n\n"
                .. deleteName, true,
            self, B.onDeleteModalClick, nil, save.folder)
        self.modal:initialise()
        self.modal:setX(math.floor((getCore():getScreenWidth() - self.modal.width) / 2))
        self.modal:setY(math.floor((getCore():getScreenHeight() - self.modal.height) / 2))
        self.modal:addToUIManager()
        self.modal:setCapture(true)
        if self.joyfocus then
            self.joyfocus.focus = self.modal
            updateJoypadFocus(self.joyfocus)
        end
    end
end
function B:onDeleteModalClick(button, folder)
    self.modal = nil
    self.error = nil
    if button.internal == "YES" then
        local ok, result = pcall(deleteSave, folder)
        if not ok or result == false then
            self.error = "Could not delete save: " .. tostring(result)
        else
            SaveManagerAppearanceStore.write(folder,nil)
            SaveManagerInventoryStore.write(folder,nil)
            if SaveManagerSummaryStore then SaveManagerSummaryStore.write(folder,nil) end
        end
        self:setSaveGamesList()
        if #self.saves == 0 then
            local main = MainScreen.instance
            main.hasSaveFiles = false
            main.loadOption:setVisible(false)
            main.latestSaveOption:setVisible(false)
            if main.defaultJoypadOption == main.loadOption then
                main.defaultJoypadOption = main.survivalOption
            end
        end
    end
    if self.joyfocus then
        self.joyfocus.focus = self.listbox
        updateJoypadFocus(self.joyfocus)
    end
end
function B:onKeyRelease(key)
    -- Keyboard actions are handled once, on key press, in Integration.lua.
end
function B:keyboard(key)
    if self.modal and self.modal:isVisible() then return end
    local typing = self.searchEntry:isFocused()
    if key == Keyboard.KEY_TAB then
        self.searchEntry:unfocus()
        self.keyboardTarget = ((self.keyboardTarget or 0) % 2) + 1
        if self.keyboardTarget == 1 then self.searchEntry:focus() end
        return
    end
    if typing then
        if key == Keyboard.KEY_ESCAPE or key == Keyboard.KEY_RETURN then
            self.searchEntry:unfocus()
            self.keyboardTarget = 2
        end
        return
    end
    if key == Keyboard.KEY_ESCAPE then self.backButton:forceClick()
    elseif key == Keyboard.KEY_RETURN then
        self.playButton:forceClick()
    elseif key == Keyboard.KEY_M then self:manageMods()
    elseif key == Keyboard.KEY_DELETE then self.deleteButton:forceClick()
    elseif key == Keyboard.KEY_S then
        self.sortBox.selected = self.sortBox.selected % 3 + 1; self:rebuild()
    elseif key == Keyboard.KEY_F then self.keyboardTarget = 1; self.searchEntry:focus()
    elseif self.hasAppearance and key == Keyboard.KEY_Q then self.avatar.turnLeftButton:forceClick()
    elseif self.hasAppearance and key == Keyboard.KEY_E then self.avatar.turnRightButton:forceClick()
    elseif key == Keyboard.KEY_UP or key == Keyboard.KEY_DOWN then
        local list = self.listbox
        if list:size() > 0 then
            list.selected = math.max(1, math.min(list:size(), list.selected + (key == Keyboard.KEY_UP and -1 or 1)))
            list:ensureVisible(list.selected)
        end
    end
end
function B:onJoypadNavigateStart_Descendant()
    local leftPane=self.listbox
    local detailTarget=self.inventoryPanel or (self.hasAppearance and self.avatar) or self.infoPanel or leftPane
    leftPane.joypadNavigate={right=self.hasAppearance and self.avatar or detailTarget,up=self.searchEntry,down=self.deleteButton}
    if self.hasAppearance then
        self.avatar.joypadNavigate={left=leftPane,right=self.inventoryPanel,up=self.sortBox,down=self.modsButton}
    end
    self.searchEntry.joypadNavigate={down=leftPane,right=self.sortBox}
    self.sortBox.joypadNavigate={left=self.searchEntry,down=leftPane,right=self.inventoryPanel}
    if self.inventoryPanel then
        self.inventoryPanel.joypadNavigate={left=self.hasAppearance and self.avatar or leftPane,up=self.sortBox,down=self.modsButton}
    end
    if self.brandPanel and self.brandingHeight and self.brandingHeight>0 then
        self.brandPanel.joypadNavigate={left=self.hasAppearance and self.avatar or leftPane,up=self.sortBox,down=self.inventoryPanel}
        self.sortBox.joypadNavigate.right=self.brandPanel
        if self.inventoryPanel then self.inventoryPanel.joypadNavigate.up=self.brandPanel end
    end
    self.backButton.joypadNavigate={up=leftPane,right=self.deleteButton}
    self.deleteButton.joypadNavigate={up=leftPane,left=self.backButton,right=self.modsButton}
    self.modsButton.joypadNavigate={up=detailTarget,left=self.deleteButton,right=self.playButton}
    self.playButton.joypadNavigate={up=detailTarget,left=self.modsButton}
end

function B:onGainJoypadFocus_button(data)
    ISUIElement.onGainJoypadFocus(self, data)
    self:setJoypadFocused(true, data)
end

function B:onJoypadDown_Descendant(child, button, data)
    if self.modal and self.modal:isVisible() then return end
    if child == self.backButton or child == self.deleteButton or
        child == self.modsButton or child == self.playButton or child == self.closeButton then
        if button == Joypad.AButton then child:forceClick()
        elseif button == Joypad.BButton then self.backButton:forceClick() end
        return
    end
    if child == self.sortBox and button == Joypad.BButton and not child.expanded then
        self.backButton:forceClick()
        return
    end
    LoadGameScreen.onJoypadDown_Descendant(self, child, button, data)
end

-- Use the game's hint textures and action routing on both browser panes.
function B:onGainJoypadFocus_child(data)
    ISPanelJoypad.onGainJoypadFocus(self, data)
    local browser = self.browser or self.parent
    if self == browser.searchEntry then
        for _, control in ipairs({browser.playButton, browser.backButton, browser.deleteButton, browser.modsButton}) do
            control:clearJoypadButton()
        end
        return
    end
    self:setISButtonForA(browser.playButton)
    self:setISButtonForB(browser.backButton)
    self:setISButtonForY(browser.modsButton)
    browser.deleteButton:clearJoypadButton()
    self.joypadFocused = true
end

function B:onGainJoypadFocus(data)
    ISPanelJoypad.onGainJoypadFocus(self, data)
    self.searchEntry:unfocus()
    data.focus = self.listbox
    updateJoypadFocus(data)
end

function B:onJoypadBeforeDeactivate(data)
    for _, control in ipairs({self.playButton, self.backButton, self.deleteButton, self.modsButton}) do
        control:clearJoypadButton()
    end
    self.listbox.joypadFocused = false
    self.joyfocus = nil
end

function B.onDetailJoypadDown(panel, button, joypadData)
    local browser = panel.browser
    if button == Joypad.BButton then browser.backButton:forceClick()
    elseif button == Joypad.AButton then browser.playButton:forceClick()
    elseif button == Joypad.YButton then browser:manageMods() end
end

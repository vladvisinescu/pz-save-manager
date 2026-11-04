require "ISUI/ISPanelJoypad"
require "ISUI/ISScrollingListBox"
require "ISUI/ISButton"
require "ISUI/ISTextBox"
require "ISUI/ISModalDialog"
require "SaveManager/ModPresets"
require "SaveManager/UI"

SaveManagerPresetScreen=ISPanelJoypad:derive("SaveManagerPresetScreen")
local P=SaveManagerPresetScreen
local text,rect=SaveManagerUI.clipped,SaveManagerUI.bounds
local function modCount(ids) return #ids..(#ids==1 and " mod" or " mods") end
function P:new(editor)
    local o=ISPanelJoypad.new(self,0,0,editor.width,editor.height)
    o.editor=editor
    o:setWantMouseEvents(true)
    o.backgroundColor={r=0.045,g=0.055,b=0.048,a=1}
    return o
end
function P:createChildren()
    self.list=ISScrollingListBox:new(20,64,400,400)
    self.list:initialise();self.list.itemheight=math.max(64,getTextManager():getFontHeight(UIFont.Medium)+getTextManager():getFontHeight(UIFont.Small)+18)
    self.list.doDrawItem=function(list,y,item)
        if list.selected==item.index then
            list:drawRect(0,y,list.width,list.itemheight-1,0.95,0.14,0.20,0.16)
            list:drawRectBorder(2,y+2,list.width-4,list.itemheight-4,1,0.46,0.56,0.48)
        end
        text(list,item.item.name,12,y+8,list.width-36,UIFont.Medium)
        text(list,modCount(item.item.ids),12,y+10+getTextManager():getFontHeight(UIFont.Medium),list.width-36,UIFont.Small,0.63,0.68,0.64)
        return y+list.itemheight
    end
    self.list:setOnMouseDoubleClick(self,P.load)
    self.list.onJoypadDown=function(_,button,data) self:controller(button,data) end
    self.list.onGainJoypadFocus=function(list,data)
        ISPanelJoypad.onGainJoypadFocus(list,data)
        list:setISButtonForA(self.loadButton);list:setISButtonForB(self.backButton)
    end
    self:addChild(self.list)
    self.preview=ISScrollingListBox:new(440,96,400,368)
    self.preview:initialise();self.preview.itemheight=self.list.itemheight
    self.preview.doDrawItem=function(list,y,item)
        local row=item.item
        if list.selected==item.index and (self.keyboardPreview or (self.joyfocus and self.joyfocus.focus==list)) then
            list:drawRectBorder(2,y+2,list.width-4,list.itemheight-4,1,0.46,0.56,0.48)
        end
        text(list,row.name,12,y+8,list.width-36,UIFont.Medium,row.available and 0.9 or 0.84,row.available and 0.92 or 0.65,row.available and 0.89 or 0.46)
        text(list,row.id..(row.status and "  /  "..row.status or ""),12,y+10+getTextManager():getFontHeight(UIFont.Medium),list.width-36,UIFont.Small,0.63,0.68,0.64)
        return y+list.itemheight
    end
    self.preview.onJoypadDown=function(_,button,data)
        if button==Joypad.BButton then self:close() end
    end
    self.preview.onGainJoypadFocus=function(list,data)
        ISPanelJoypad.onGainJoypadFocus(list,data)
        list:setISButtonForB(self.backButton)
    end
    self:addChild(self.preview)
    self.buttons={}
    local function button(key,title,callback)
        local b=ISButton:new(0,0,200,48,title,self,function()
            if not self.modal then callback(self) end
        end)
        b:initialise();self:addChild(b);SaveManagerUI.styleButton(b,key=="loadButton" or key=="saveButton")
        b.onJoypadDown=function(target,pressed,data)
            if pressed==Joypad.AButton then target:forceClick() else self:controller(pressed,data) end
        end
        self[key]=b;self.buttons[#self.buttons+1]=b
    end
    button("loadButton","Load into draft",P.load)
    button("saveButton","Save draft as preset",P.saveDraft)
    button("importButton","Import preset",P.importPreset)
    button("exportButton","Copy preset",P.exportPreset)
    button("deleteButton","Delete preset",P.deletePreset)
    button("backButton","Back",P.close)
    self:layout()
end
function P:layout()
    rect(self,0,0,self.editor.width,self.editor.height)
    local left=math.floor(self.width*0.35)
    local rowHeight=math.max(64,getTextManager():getFontHeight(UIFont.Medium)+getTextManager():getFontHeight(UIFont.Small)+18)
    self.list.itemheight=rowHeight;self.preview.itemheight=rowHeight
    rect(self.list,20,64,left-32,self.height-274)
    rect(self.preview,left+8,96,self.width-left-28,self.height-306)
    local primaryWidth=math.floor((self.width-52)/2)
    rect(self.loadButton,20,self.height-190,primaryWidth,48)
    rect(self.saveButton,32+primaryWidth,self.height-190,self.width-52-primaryWidth,48)
    local secondaryWidth=math.floor((self.width-76)/4)
    for i,b in ipairs({self.importButton,self.exportButton,self.deleteButton,self.backButton}) do
        rect(b,20+(i-1)*(secondaryWidth+12),self.height-130,secondaryWidth,48)
    end
    if self.modal then self:centerModal(self.modal) end
end
function P:refreshPreview()
    local selected=self:selectedPreset()
    if self.previewPreset==selected then return end
    self.previewPreset=selected
    self.keyboardPreview=false
    self.preview:clear()
    self.previewSummary=nil
    if not selected then return end
    local rows,missing,unavailable={},0,0
    local mods=self.editor.session.model.mods
    for _,id in ipairs(selected.ids) do
        local data=mods[id]
        if not data then missing=missing+1 elseif not data.isAvailable then unavailable=unavailable+1 end
        rows[#rows+1]={id=id,name=data and data.name or id,available=data and data.isAvailable or false,
            status=not data and "Missing" or (not data.isAvailable and "Unavailable" or nil)}
    end
    table.sort(rows,function(a,b)
        if a.available~=b.available then return not a.available end
        local an,bn=string.lower(a.name),string.lower(b.name)
        if an~=bn then return an<bn end
        return a.id<b.id
    end)
    for _,row in ipairs(rows) do self.preview:addItem(row.name,row) end
    self.previewSummary=modCount(rows)..(missing>0 and "  /  "..missing.." missing" or "")
        ..(unavailable>0 and "  /  "..unavailable.." unavailable" or "")
end
function P:selectedPreset()
    local selected=self.list.items[self.list.selected]
    return selected and selected.item
end
function P:refresh(name)
    local library,err=SaveManagerModPresets.read()
    local selected=self:selectedPreset()
    name=name or (selected and selected.name)
    self.list:clear()
    self.library=library
    if not library then self.message=err;return end
    local names={}
    for preset in pairs(library.presets) do names[#names+1]=preset end
    table.sort(names)
    for _,preset in ipairs(names) do
        self.list:addItem(preset,{name=preset,ids=library.presets[preset]})
        if preset==name then self.list.selected=#self.list.items end
    end
    if #self.list.items>0 then self.list:ensureVisible(self.list.selected) end
    self:refreshPreview()
end
function P:focus(target)
    if target==self.list then self.keyboardPreview=false
    elseif target==self.preview then self.keyboardPreview=true end
    if self.joyfocus then self.joyfocus.focus=target;updateJoypadFocus(self.joyfocus) end
end
function P:open()
    self.message=nil
    self.keyboardPreview=false
    self:refresh();self:layout();self:setVisible(true);self:bringToTop()
    self.joyfocus=self.editor.joyfocus
    self:focus(self.list)
end
function P:close()
    if self.modal then return end
    self:setVisible(false)
    self:focus(self.editor.presetsButton)
end
function P:prerender()
    ISPanelJoypad.prerender(self)
    text(self,"MOD PRESETS",20,16,self.width-40,UIFont.Large)
    local selected=self:selectedPreset()
    self:refreshPreview()
    self.loadButton:setEnable(selected~=nil and not self.modal)
    self.exportButton:setEnable(selected~=nil and not self.modal)
    self.deleteButton:setEnable(selected~=nil and not self.modal)
    self.saveButton:setEnable(self.library~=nil and not self.modal)
    self.importButton:setEnable(self.library~=nil and not self.modal)
    if not selected then text(self,"No presets",32,82,self.list.width-36,UIFont.Medium) end
    text(self,self.previewSummary or "Preset contents",self.preview.x,64,self.preview.width,UIFont.Small,0.67,0.72,0.68)
    if selected and #selected.ids==0 then text(self,"No mods",self.preview.x+12,108,self.preview.width-36,UIFont.Medium) end
    text(self,self.message or "Shared with the vanilla Mods screen",20,self.height-74,self.width-40,UIFont.Small)
    text(self,"Loading replaces the draft. Review changes before Apply.",20,self.height-42,self.width-40,UIFont.Small,0.67,0.72,0.68)
end
function P:render()
    ISPanelJoypad.render(self)
    self:renderJoypadNavigateOverlay(0)
end
function P:centerModal(modal)
    modal:setX(math.floor((getCore():getScreenWidth()-modal.width)/2))
    modal:setY(math.floor((getCore():getScreenHeight()-modal.height)/2))
end
function P:showModal(modal)
    self.modal=modal
    modal:initialise();self:centerModal(modal)
    modal.prevFocus=self.list
    modal:setAlwaysOnTop(true);modal:setCapture(true);modal:addToUIManager();modal:bringToTop()
    self:focus(modal)
end
function P:confirm(prompt,name,callback)
    local modal=ISModalDialog:new(0,0,460,180,prompt,true,self,function(_,button)
        self.modal=nil
        if button.internal=="YES" then callback() end
        if not self.modal then self:focus(self.list) end
    end)
    local render=modal.prerender
    modal.prerender=function(dialog)
        render(dialog);text(dialog,name,20,60,dialog.width-40,UIFont.Medium)
    end
    self:showModal(modal)
end
function P:persist(name,ids,overwrite)
    local ok,err=SaveManagerModPresets.write(name,ids,overwrite)
    if not ok and err=="exists" then
        self:confirm("Replace this shared preset?",name,function() self:persist(name,ids,true) end)
        return
    end
    self.message=ok and (ids and "Preset saved to the shared library" or "Preset deleted") or err
    self:refresh(ok and name or nil)
end
function P:saveDraft()
    if self.modal or not self.library then return end
    local selected=self:selectedPreset()
    -- Bind the content when the dialog opens, like save deletion's folder.
    local ids=self.editor.session:presetIDs()
    local modal=ISTextBox:new(0,0,460,180,"Save draft as preset",selected and selected.name or "New",self,function(_,button)
        self.modal=nil
        if button.internal=="OK" then self:persist(button.parent.entry:getText(),ids,false) end
        if not self.modal then self:focus(self.list) end
    end)
    modal:setValidateFunction(self,function(_,name) return SaveManagerModPresets.validName(name) end)
    self:showModal(modal)
end
function P:importPreset()
    if self.modal or not self.library then return end
    local modal=ISTextBox:new(0,0,460,180,"Paste native preset text (name:mod;mod;)","",self,function(_,button)
        self.modal=nil
        if button.internal=="OK" then
            local preset,err=SaveManagerModPresets.import(button.parent.entry:getText())
            if preset then self:persist(preset.name,preset.ids,false) else self.message=err end
        end
        if not self.modal then self:focus(self.list) end
    end)
    self:showModal(modal)
end
function P:exportPreset()
    local selected=self:selectedPreset()
    if self.modal or not selected then return end
    local ok=pcall(Clipboard.setClipboard,SaveManagerModPresets.share(selected.name,selected.ids))
    self.message=ok and "Preset copied to clipboard" or "Could not copy preset"
end
function P:deletePreset()
    local selected=self:selectedPreset()
    if self.modal or not selected then return end
    local name=selected.name
    self:confirm("Delete this preset from the shared library?",name,function() self:persist(name,nil,true) end)
end
function P:load()
    local selected=self:selectedPreset()
    if self.modal or not selected then return end
    local ok,missing,blocked=self.editor.session:loadPreset(selected.ids)
    if not ok then self.message="Could not load preset: "..tostring(missing);return end
    self.editor.error=nil
    self.editor.notice="Preset: "..missing.." missing / "..blocked.." could not enable"
    self:setVisible(false)
    self.editor:review()
end
function P:controller(button,data)
    if self.modal then return end
    if button==Joypad.AButton then self.loadButton:forceClick()
    elseif button==Joypad.BButton then self:close() end
end
function P:onJoypadNavigateStart_Descendant()
    self.list.joypadNavigate={right=self.preview,down=self.loadButton}
    self.preview.joypadNavigate={left=self.list,down=self.saveButton}
    self.loadButton.joypadNavigate={up=self.list,right=self.saveButton,down=self.importButton}
    self.saveButton.joypadNavigate={up=self.preview,left=self.loadButton,down=self.backButton}
    local secondary={self.importButton,self.exportButton,self.deleteButton,self.backButton}
    for i,b in ipairs(secondary) do
        b.joypadNavigate={left=secondary[i-1] or self.list,right=secondary[i+1] or self.preview,
            up=i<=2 and self.loadButton or self.saveButton}
    end
end
function P:onJoypadDown_Descendant(child,button,data)
    if button==Joypad.BButton then self:controller(button,data) end
end
function P:keyboard(key)
    if self.modal then return end
    if key==Keyboard.KEY_ESCAPE then self:close()
    elseif key==Keyboard.KEY_RETURN then self.loadButton:forceClick()
    elseif key==Keyboard.KEY_TAB then
        self.keyboardPreview=not self.keyboardPreview
        self:refreshPreview()
        self:focus(self.keyboardPreview and self.preview or self.list)
    elseif key==Keyboard.KEY_UP or key==Keyboard.KEY_DOWN then
        local list=self.keyboardPreview and self.preview or self.list
        list.selected=math.max(1,math.min(#list.items,list.selected+(key==Keyboard.KEY_UP and -1 or 1)))
        if #list.items>0 then list:ensureVisible(list.selected) end
        self:refreshPreview()
    end
end

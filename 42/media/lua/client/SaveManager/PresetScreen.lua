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
function P:new(editor)
    local o=ISPanelJoypad.new(self,0,0,editor.width,editor.height)
    o.editor=editor
    o:setWantMouseEvents(true)
    o.backgroundColor={r=0.045,g=0.055,b=0.048,a=1}
    return o
end
function P:createChildren()
    self.list=ISScrollingListBox:new(20,64,400,400)
    self.list:initialise();self.list.itemheight=52
    self.list.doDrawItem=function(list,y,item)
        if list.selected==item.index then
            list:drawRect(0,y,list.width,51,0.95,0.14,0.20,0.16)
            list:drawRectBorder(2,y+2,list.width-4,48,1,0.46,0.56,0.48)
        end
        text(list,item.item.name,12,y+14,list.width-36,UIFont.Medium)
        return y+list.itemheight
    end
    self.list:setOnMouseDoubleClick(self,P.load)
    self.list.onJoypadDown=function(_,button,data) self:controller(button,data) end
    self.list.onGainJoypadFocus=function(list,data)
        ISPanelJoypad.onGainJoypadFocus(list,data)
        list:setISButtonForA(self.loadButton);list:setISButtonForB(self.backButton)
    end
    self:addChild(self.list)
    self.buttons={}
    local function button(key,title,callback)
        local b=ISButton:new(0,0,200,48,title,self,function()
            if not self.modal then callback(self) end
        end)
        b:initialise();self:addChild(b);SaveManagerUI.styleButton(b,key=="loadButton")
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
    local left=math.floor(self.width*0.56)
    rect(self.list,20,64,left-32,self.height-156)
    for i,b in ipairs(self.buttons) do rect(b,left+8,64+(i-1)*60,self.width-left-28,48) end
    if self.modal then self:centerModal(self.modal) end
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
end
function P:focus(target)
    if self.joyfocus then self.joyfocus.focus=target;updateJoypadFocus(self.joyfocus) end
end
function P:open()
    self.message=nil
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
    self.loadButton:setEnable(selected~=nil and not self.modal)
    self.exportButton:setEnable(selected~=nil and not self.modal)
    self.deleteButton:setEnable(selected~=nil and not self.modal)
    self.saveButton:setEnable(self.library~=nil and not self.modal)
    self.importButton:setEnable(self.library~=nil and not self.modal)
    if not selected then text(self,"No presets",32,82,self.list.width-36,UIFont.Medium) end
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
    self.list.joypadNavigate={right=self.loadButton,down=self.backButton}
    for i,b in ipairs(self.buttons) do
        b.joypadNavigate={left=self.list,up=self.buttons[i-1] or self.list,down=self.buttons[i+1] or self.list}
    end
end
function P:onJoypadDown_Descendant(child,button,data)
    if button==Joypad.BButton then self:controller(button,data) end
end
function P:keyboard(key)
    if self.modal then return end
    if key==Keyboard.KEY_ESCAPE then self:close()
    elseif key==Keyboard.KEY_RETURN then self.loadButton:forceClick()
    elseif key==Keyboard.KEY_UP or key==Keyboard.KEY_DOWN then
        self.list.selected=math.max(1,math.min(#self.list.items,self.list.selected+(key==Keyboard.KEY_UP and -1 or 1)))
        if #self.list.items>0 then self.list:ensureVisible(self.list.selected) end
    end
end

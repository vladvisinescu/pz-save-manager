local nativeRequire=require
require=function() end
dofile('42/media/lua/client/SaveManager/Model.lua')
dofile('42/media/lua/client/SaveManager/LoadPrompt.lua')
require=nativeRequire

local function list(ids)
    return {size=function() return #ids end, get=function(_,index) return ids[index+1] end}
end
local function mod(name,available)
    return {getName=function() return name end,isAvailable=function() return available end}
end
local installed={
    disabled=mod('Off <LINE> Road',true),
    active=mod('Already active',true),
    unavailable=mod('Unavailable dependency',false),
    unrelated=mod('Unrelated mod',true),
}
getModInfoByID=function(id) return installed[id] end
getActivatedMods=function() return list({'active'}) end
local saved={'disabled','active','unavailable','missing'}
getSaveInfo=function(folder)
    assert(folder=='Sandbox/Test')
    return {activeMods={getMods=function() return list(saved) end}}
end
getCore=function()
    return {getScreenWidth=function() return 1280 end,getScreenHeight=function() return 800 end}
end
getTextManager=function() return {MeasureStringX=function(_,_,title) return #title*8 end} end
getText=function(key) assert(key=='UI_Cancel'); return 'Cancel' end
UIFont={Small=1}
Keyboard={KEY_ESCAPE=1,KEY_RETURN=2,KEY_UP=3,KEY_DOWN=4}
local previousFocus={}
local joypad={focus=previousFocus}
JoypadState={getMainMenuJoypad=function() return joypad end}
updateJoypadFocus=function() end

local loads, dialogs=0,0
local function load() loads=loads+1 end
local browser={}
ISModalRichText={new=function(_,x,y,w,h,text,yesno,target,onClick)
    dialogs=dialogs+1
    local o={text=text,chatText={onMouseWheel=function(_,delta) assert(delta==3) end}}
    local function button(code)
        return {
            setTitle=function(self,title) self.title=title end,
            setWidth=function() end,setX=function() end,
            forceClick=function()
                joypad.focus=o.prevFocus
                onClick(target,{internal=code})
            end,
        }
    end
    function o:initialise() self.yes=button('YES'); self.no=button('NO') end
    function o:addToUIManager() end
    function o:setAlwaysOnTop() end
    function o:setCapture() end
    return o
end}

local prompt=SaveManagerLoadPrompt
prompt.request('Sandbox/Test',load,browser)
local modal=prompt.modal
assert(loads==0 and modal==browser.modal and modal==joypad.focus)
assert(modal.noText=='UI_Cancel' and modal.yes.title=='Load with saved mods')
assert(modal.text:find('Off ‹LINE› Road',1,true))
for _,name in ipairs({'Already active','Unavailable dependency','missing','Unrelated mod'}) do
    assert(not modal.text:find(name,1,true))
end
prompt.request('Sandbox/Test',load)
assert(dialogs==1, 'Repeated actions must not stack prompts')
assert(prompt.onKeyPressed(Keyboard.KEY_DOWN))
assert(prompt.onKeyPressed(Keyboard.KEY_ESCAPE))
assert(loads==0 and not prompt.modal and not browser.modal and joypad.focus==previousFocus)
prompt.request('Sandbox/Test',load)
assert(prompt.onKeyPressed(Keyboard.KEY_RETURN))
assert(loads==1 and not prompt.modal)

saved={'active','missing','unavailable'}
prompt.request('Sandbox/Test',load)
assert(loads==2 and dialogs==2, 'The native loader handles saves with no installed mods to enable')
getSaveInfo=function() return {} end
prompt.request('Sandbox/Test',load)
assert(loads==3 and dialogs==2, 'Saves without recorded mods use the native loader')
print('Save Manager load prompt checks passed')

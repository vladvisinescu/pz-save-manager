require "ISUI/ISModalRichText"
require "SaveManager/Model"

SaveManagerLoadPrompt = {}
local P = SaveManagerLoadPrompt

local function modsToEnable(folder)
    local ok, save = pcall(getSaveInfo, folder)
    if not ok or type(save) ~= "table" or not save.activeMods then return {} end

    local active = {}
    local loaded = getActivatedMods()
    for i = 0, loaded:size() - 1 do active[loaded:get(i)] = true end

    local names = {}
    for _, mod in ipairs(SaveManagerModel.mods(save)) do
        if mod.available and not active[mod.id] then
            names[#names + 1] = mod.name:gsub("[%c]", " "):gsub("<", "‹"):gsub(">", "›")
        end
    end
    return names
end

function P.request(folder, load, browser)
    if P.modal then return end
    local names = modsToEnable(folder)
    if #names == 0 then return load() end

    local text = "<H1> Load with this save’s mods? <LINE> <TEXT> "
        .. "The following installed mods will be enabled for this session. "
        .. "Your global mod settings will stay the same. <LINE> <LINE> "
        .. table.concat(names, " <LINE> ")
    local core = getCore()
    local width = math.min(640, core:getScreenWidth() - 40)
    local height = math.min(260, core:getScreenHeight() - 40)
    local modal = ISModalRichText:new((core:getScreenWidth() - width) / 2,
        (core:getScreenHeight() - height) / 2, width, height, text, true, nil,
        function(_, button)
            P.modal = nil
            if browser then browser.modal = nil end
            if button.internal == "YES" then load() end
        end)
    modal.noText = "UI_Cancel"
    modal:initialise()

    -- The native dialog sizes Yes for its short default label.
    local title = "Load with saved mods"
    local acceptWidth = getTextManager():MeasureStringX(UIFont.Small, title) + 44
    local cancelWidth = getTextManager():MeasureStringX(UIFont.Small, getText(modal.noText)) + 44
    local left = math.floor((width - acceptWidth - cancelWidth - 10) / 2)
    modal.yes:setTitle(title)
    modal.yes:setWidth(acceptWidth)
    modal.yes:setX(left)
    modal.no:setWidth(cancelWidth)
    modal.no:setX(left + acceptWidth + 10)

    function modal:onJoypadDirUp() self.chatText:onMouseWheel(-3) end
    function modal:onJoypadDirDown() self.chatText:onMouseWheel(3) end

    P.modal = modal
    if browser then browser.modal = modal end
    modal:addToUIManager()
    modal:setAlwaysOnTop(true)
    modal:setCapture(true)
    local joypad = JoypadState.getMainMenuJoypad()
    if joypad then
        modal.prevFocus = joypad.focus
        joypad.focus = modal
        updateJoypadFocus(joypad)
    end
end

function P.onKeyPressed(key)
    if not P.modal then return false end
    if key == Keyboard.KEY_ESCAPE then P.modal.no:forceClick() end
    if key == Keyboard.KEY_RETURN then P.modal.yes:forceClick() end
    if key == Keyboard.KEY_UP then P.modal:onJoypadDirUp() end
    if key == Keyboard.KEY_DOWN then P.modal:onJoypadDirDown() end
    return true
end

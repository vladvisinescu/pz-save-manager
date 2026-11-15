require "OptionScreens/MainScreen"
require "SaveManager/Diagnostics"
require "SaveManager/Browser"
require "SaveManager/LoadPrompt"
require "SaveManager/PreviewWarmup"
require "SaveManager/NewMods"
if isDemo() then return end

local nativeMenu = MainScreen.onMenuItemMouseDownMainMenu
local function openGlobalMods(item,x,y)
    local main=MainScreen.instance
    local ok,err=pcall(function()
        if not main.saveManagerGlobalMods then
            local editor=SaveManagerModScreen:new(main,true)
            editor:initialise()
            main:addChild(editor)
            main.saveManagerGlobalMods=editor
            editor.openNative=function() nativeMenu({internal="MODS"},x,y) end
        end
        main.bottomPanel:setVisible(false)
        main.saveManagerGlobalMods:open(nil,JoypadState.getMainMenuJoypad())
        main.saveManagerGlobalMods:bringToTop()
    end)
    if not ok then
        print("[SaveManager] Global mod editor unavailable: "..tostring(err))
        if main.saveManagerGlobalMods then
            main.saveManagerGlobalMods:setCapture(false)
            main.saveManagerGlobalMods:setVisible(false)
        end
        return nativeMenu(item,x,y)
    end
end
local function openBrowser(item, x, y)
    local main = MainScreen.instance
    local native = main.saveManagerNative or main.loadScreen
    main.saveManagerNative = native
    if not main.saveManagerBrowser then
        local browser = SaveManagerBrowser:new(0, 0, math.floor(main.width*0.94), math.floor(main.height*0.92))
        browser:initialise()
        browser:create()
        browser:setAnchorRight(false); browser:setAnchorBottom(false)
        browser:onResolutionChange()
        browser.nativeScreen = native
        main:addChild(browser)
        main.saveManagerBrowser = browser
    end
    main.loadScreen = main.saveManagerBrowser
    LoadGameScreen.instance = main.loadScreen
    nativeMenu({internal = "LOAD"}, x, y)
end
MainScreen.onMenuItemMouseDownMainMenu = function(item, x, y)
    if SaveManagerLoadPrompt.modal then return end
    if item.internal=="MODS" and MainScreen.instance and not MainScreen.instance.inGame then
        return openGlobalMods(item,x,y)
    end
    if item.internal == "LOAD" then
        return openBrowser(item, x, y)
    end
    if item.internal == "LATESTSAVE" then
        local main = MainScreen.instance
        local mode, name = MainScreen.latestSaveGameMode, MainScreen.latestSaveWorld
        if main and not main.inGame and not main.continueDisabled and main.delay <= 0
            and not main.tutorialButton and not main.checkSavefileModal
            and mode and mode ~= "Multiplayer" and name then
            return SaveManagerLoadPrompt.request(mode .. getFileSeparator() .. name, function()
                if MainScreen.latestSaveGameMode == mode and MainScreen.latestSaveWorld == name then
                    nativeMenu(item, x, y)
                end
            end)
        end
    end
    return nativeMenu(item, x, y)
end

local instantiate = MainScreen.instantiate
function MainScreen:instantiate()
    instantiate(self)
    if self.inGame or not self.loadOption or not self.hasSaveFiles then return end
    -- Select the existing Load row only when saves are available.
    self.loadOption:setVisible(true)
    self.defaultJoypadOption = self.loadOption
end

local mainPrerender=MainScreen.prerender
function MainScreen:prerender()
    mainPrerender(self)
    SaveManagerPreviewWarmup.tick(self)
    if SaveManagerDiagnostics and SaveManagerDiagnostics.enabled then
        local browser=self.saveManagerBrowser
        local visible=browser and browser:isReallyVisible()
        local state=self.inGame and "game" or "menu"
        if visible then
            state=browser.modScreen and browser.modScreen:isVisible() and "mods" or
                (browser.hasAppearance and "preview" or "thumbnail")
        end
        SaveManagerDiagnostics.frame(state)
    end
end

local resolutionChange = MainScreen.onResolutionChange
function MainScreen:onResolutionChange(oldw, oldh, neww, newh)
    resolutionChange(self, oldw, oldh, neww, newh)
    -- The browser persists while native Load owns loadScreen again.
    if self.saveManagerBrowser and self.loadScreen ~= self.saveManagerBrowser then
        self.saveManagerBrowser:onResolutionChange(oldw, oldh, neww, newh)
    end
    if self.saveManagerGlobalMods then self.saveManagerGlobalMods:onResolutionChange(oldw,oldh,neww,newh) end
end

Events.OnModsModified.Add(function()
    SaveManagerNewMods.scan()
    SaveManagerAppearanceStore.clearCache()
    SaveManagerInventoryStore.clearCache()
    if SaveManagerSummaryStore then SaveManagerSummaryStore.clearCache() end
    SaveManagerSummary.clearCache()
    SaveManagerUI.clearCache()
    if MainScreen.instance then MainScreen.instance.saveManagerWarmup=nil end
    local browser = MainScreen.instance and MainScreen.instance.saveManagerBrowser
    if not browser then return end
    browser.detailSave = nil
    browser.detailRowsCache=nil
    browser.summaryIconSnapshot=nil;browser.cachedSummaryIcon=nil
    for _, save in ipairs(browser.saves or {}) do
        save.mapsAvailable = nil
        save.checked = nil
        save.problem = nil
        save.unavailable = nil
    end
end)

-- Establish the first baseline before the user opens a save's mod editor.
Events.OnMainMenuEnter.Add(function() SaveManagerNewMods.scan() end)

-- The native global handler navigates even while an entry is focused.
Events.OnKeyPressed.Remove(LoadGameScreen.OnKeyPressed)
Events.OnKeyPressed.Add(function(key)
    if SaveManagerLoadPrompt.onKeyPressed(key) then return end
    local global=MainScreen.instance and MainScreen.instance.saveManagerGlobalMods
    if global and global:isReallyVisible() then global:keyboard(key);return end
    local browser = MainScreen.instance and MainScreen.instance.saveManagerBrowser
    if browser and browser.modScreen and browser.modScreen:isReallyVisible() then
        browser.modScreen:keyboard(key)
        return
    end
    local screen = LoadGameScreen.instance
    if screen and MainScreen.instance and screen == MainScreen.instance.saveManagerBrowser then
        if screen:isReallyVisible() then screen:keyboard(key) end
        return
    end
    LoadGameScreen.OnKeyPressed(key)
end)

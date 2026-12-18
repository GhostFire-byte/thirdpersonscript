--[[
    ollie's bench — loader_gui.lua
    ClickGUI panel builder. Wires buttons/toggles/keybinds to _G._ollieE_stealth.
    Defines _G._ollieE_log_sink for the log tab.
    Sets _G._ollieE_guiOpen so the core frees the mouse while the panel is visible.
]]

local ClickGUI = _G._ClickGUI
local API = _G._ollieE_stealth

if not ClickGUI then
    warn("[ollieE gui] ClickGUI not loaded — abort")
    return
end
if not API then
    warn("[ollieE gui] core API not loaded — abort")
    return
end

local Window = ClickGUI:CreateWindow("ollieE bench", {
    Size = UDim2.fromOffset(540, 420),
    ToggleKey = Enum.KeyCode.K,
})

-- force window above all other GUIs
pcall(function()
    Window.ScreenGui.DisplayOrder = 9999
    if gethui then
        local ok, hui = pcall(gethui)
        if ok and hui then
            Window.ScreenGui.Parent = hui
        end
    end
end)

-- ============ GUI OPEN MOUSE HANDLING ============
-- When the panel is visible, free the mouse so buttons are clickable.
-- The core's enforce() reads _G._ollieE_guiOpen and skips LockCenter
-- while the panel is open, so shiftlock won't re-lock the cursor.
_G._ollieE_guiOpen = Window.Main.Visible

pcall(function()
    Window.Main:GetPropertyChangedSignal("Visible"):Connect(function()
        _G._ollieE_guiOpen = Window.Main.Visible
        if Window.Main.Visible then
            pcall(function()
                game:GetService("UserInputService").MouseBehavior = Enum.MouseBehavior.Default
                game:GetService("UserInputService").MouseIconEnabled = true
            end)
        end
    end)
end)

-- ============ MAIN TAB ============
local MainTab = Window:AddTab("Main")

MainTab:AddButton("Enable Third Person", function()
    API.enable()
end)

MainTab:AddButton("Restore Original State", function()
    API.disable()
end)

MainTab:AddButton("Force Terminate", function()
    API.forceTerminate()
end)

MainTab:AddToggle("Force Show Cursor", API.getConfig("CURSOR_DOT_FALLBACK"), function(state)
    if state then
        API.showCursor()
    else
        API.hideCursor()
    end
end)

MainTab:AddKeybind("Toggle Third Person (P)", Enum.KeyCode.P, function()
    local cur = API.getConfig("FORCE_THIRD_PERSON")
    API.setConfig("FORCE_THIRD_PERSON", not cur)
end)

MainTab:AddKeybind("Toggle Shiftlock", Enum.KeyCode.LeftControl, function()
    API.toggleShiftlock()
end)

-- ============ ADVANCED TAB ============
local AdvTab = Window:AddTab("Advanced")

AdvTab:AddToggle("True Shiftlock", API.getConfig("TRUE_SHIFTLOCK"), function(state)
    API.setConfig("TRUE_SHIFTLOCK", state)
end)

AdvTab:AddToggle("Use RenderStepped", API.getConfig("USE_RENDER_STEPPED"), function(state)
    API.setConfig("USE_RENDER_STEPPED", state)
end)

AdvTab:AddToggle("Spoof Reads", API.getConfig("SPOOF_READS"), function(state)
    API.setConfig("SPOOF_READS", state)
end)

AdvTab:AddToggle("Verbose (console)", API.getConfig("VERBOSE"), function(state)
    API.setConfig("VERBOSE", state)
end)

AdvTab:AddToggle("Swallow MouseIcon", API.getConfig("SWALLOW_MOUSE_ICON"), function(state)
    API.setConfig("SWALLOW_MOUSE_ICON", state)
end)

AdvTab:AddDropdown("Mouse Spoof Mode", {"static", "dynamic"}, API.getConfig("SPOOF_MOUSE_MODE"), function(choice)
    API.setConfig("SPOOF_MOUSE_MODE", choice)
end)

AdvTab:AddToggle("Spoof Zoom", API.getConfig("SPOOF_ZOOM"), function(state)
    API.setConfig("SPOOF_ZOOM", state)
end)

AdvTab:AddToggle("Release Zoom On Unlock", API.getConfig("RELEASE_ZOOM_ON_UNLOCK"), function(state)
    API.setConfig("RELEASE_ZOOM_ON_UNLOCK", state)
end)

AdvTab:AddButton("Reset Camera Subject", function()
    API.resetCameraSubject()
end)

AdvTab:AddButton("Reinstall Trap", function()
    API.reinstallTrap()
end)

-- ============ LOG TAB ============
local LogTab = Window:AddTab("Log")
local logPage = LogTab.Page
local LOG_MAX = 200
local logCount = 0

local function addLogEntry(line)
    logCount = logCount + 1

    if logCount > LOG_MAX then
        for _, child in ipairs(logPage:GetChildren()) do
            if child:IsA("TextLabel") then
                child:Destroy()
                logCount = logCount - 1
                break
            end
        end
    end

    local lbl = Instance.new("TextLabel")
    lbl.Text = line
    lbl.Font = Enum.Font.Code
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(200, 200, 200)
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, -8, 0, 18)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = logPage

    task.defer(function()
        if logPage and logPage.Parent then
            logPage.CanvasPosition = Vector2.new(0, logPage.CanvasSize.Y.Offset)
        end
    end)
end

_G._ollieE_log_sink = addLogEntry

for _, line in ipairs(_G._ollieE_logbuffer or {}) do
    addLogEntry(line)
end
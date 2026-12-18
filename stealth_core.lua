--[[
    ollie's bench — stealth_core.lua (v12)
    v10 + additions:
      * SWALLOW_MOUSE_ICON (swallow game's MouseIconEnabled=false)
      * SPOOF_MOUSE_MODE (static / dynamic)
      * SPOOF_ZOOM toggle
      * glowing cursor dot fallback (toggleable)
      * logs to _G._ollieE_log (GUI) instead of print — VERBOSE controls console
      * enable() / disable() / forceTerminate() / setConfig() / getConfig()
      * resetCameraSubject() / reinstallTrap() / showCursor() / hideCursor()
]]

_G._ollieE_logbuffer = _G._ollieE_logbuffer or {}
_G._ollieE_log = function(msg)
    table.insert(_G._ollieE_logbuffer, os.date("!%H:%M:%S") .. " | " .. tostring(msg))
    while #_G._ollieE_logbuffer > 200 do
        table.remove(_G._ollieE_logbuffer, 1)
    end
    if _G._ollieE_log_sink then
        pcall(_G._ollieE_log_sink, msg)
    end
end

-- ============ RE-EXEC GUARD ============
if _G._ollieE_stealth and _G._ollieE_stealth.stop then
    pcall(_G._ollieE_stealth.stop)
end

-- ============ CONFIG ============
local CONFIG = {
    FORCE_THIRD_PERSON = true,
    UNLOCK_MOUSE       = true,
    ZOOM_DISTANCE      = 12,
    SPOOF_READS        = true,

    USE_RENDER_STEPPED = false,
    ENFORCE_INTERVAL   = 0.25,
    VERBOSE            = false,   -- false = GUI log only, true = also console

    RELEASE_ZOOM_ON_UNLOCK = true,
    DEFAULT_MIN_ZOOM       = 0.5,
    DEFAULT_MAX_ZOOM       = 400,

    SHIFTLOCK_KEY        = Enum.KeyCode.LeftControl,
    SHIFTLOCK_OFFSET     = Vector3.new(1.5, 0.5, 0),
    ENABLE_DEV_SHIFTLOCK = true,
    TRUE_SHIFTLOCK       = true,

    -- v11 additions
    SWALLOW_MOUSE_ICON   = true,           -- swallow MouseIconEnabled=false from game
    SPOOF_MOUSE_MODE     = "static",       -- "static" | "dynamic"
    SPOOF_ZOOM           = true,           -- report 0.5 when game reads zoom
    CURSOR_DOT_FALLBACK  = false,          -- auto-spawn dot on enable (usually false)
}

-- ============ SERVICES ============
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService       = game:GetService("RunService")
local GuiService       = game:GetService("GuiService")
local StarterPlayer    = game:GetService("StarterPlayer")
local TweenService     = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer, "no LocalPlayer")

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ============ LOG ============
local TAG = "[ollieE]"
local flagCount = 0

local function flag(kind, data)
    flagCount = flagCount + 1
    local parts = {}
    for k, v in pairs(data or {}) do
        table.insert(parts, tostring(k) .. "=" .. tostring(v))
    end
    local line = "[FLAG #" .. flagCount .. "] " .. kind
        .. (#parts > 0 and (" " .. table.concat(parts, " ")) or "")
    _G._ollieE_log(line)
    if CONFIG.VERBOSE then
        print(TAG .. " " .. line)
    end
end

-- ============ STATE ============
local OUR_WRITE   = false
local TRAP_ACTIVE = false
local STOPPED     = false
local TERMINATED  = false
local trapKind    = "none"
local shiftlockOn = false

local trapMt          = nil
local trapOldIndex    = nil
local trapOldNewIndex = nil
local trapRestoreKind = nil

local savedAutoRotate = nil
local facingConn      = nil
local loopConn        = nil
local inputConn       = nil
local charConn        = nil

local cursorDotGui    = nil
local cursorDotConn   = nil

local function ourSet(inst, key, value)
    local prev = OUR_WRITE
    OUR_WRITE = true
    pcall(function() inst[key] = value end)
    OUR_WRITE = prev
end

-- ============ TRAP ============
-- newcclosure wraps our Lua closures as C closures so iscclosure checks
-- on the game metatable pass. Falls back to identity if not available.
local nc = newcclosure or function(f) return f end

local function installTraps()
    if TRAP_ACTIVE then return true end

    -- ---- hookmetamethod path (preferred) ----
    if hookmetamethod then
        local ok = pcall(function()
            local oldIndex, oldNewIndex

            local function tryHook(method, fn)
                -- try wrapped first, fall back to unwrapped if executor rejects it
                local wrapped = nc(fn)
                local okA, ret = pcall(hookmetamethod, game, method, wrapped)
                if okA then return ret, true end
                local okB, ret2 = pcall(hookmetamethod, game, method, fn)
                if okB then return ret2, false end
                return nil, false
            end

            local indexFn = function(self, key)
                if STOPPED then return oldIndex(self, key) end
                if CONFIG.SPOOF_READS and not OUR_WRITE then
                    if self == LocalPlayer and key == "CameraMode" then
                        return Enum.CameraMode.LockFirstPerson
                    end
                    if self == LocalPlayer and (key == "CameraMinZoomDistance"
                        or key == "CameraMaxZoomDistance") then
                        if CONFIG.SPOOF_ZOOM then return 0.5 end
                        return oldIndex(self, key)
                    end
                    if self == workspace.CurrentCamera and key == "CameraType" then
                        return Enum.CameraType.Custom
                    end
                    if self == UserInputService and key == "MouseBehavior" then
                        if CONFIG.SPOOF_MOUSE_MODE == "static" then
                            return Enum.MouseBehavior.LockCenter
                        else
                            if shiftlockOn then
                                return Enum.MouseBehavior.LockCenter
                            else
                                return oldIndex(self, key)
                            end
                        end
                    end
                    if self == LocalPlayer and key == "DevEnableMouseLock" then
                        return false
                    end
                end
                return oldIndex(self, key)
            end

            local newIndexFn = function(self, key, value)
                if STOPPED then return oldNewIndex(self, key, value) end
                if not OUR_WRITE then
                    if self == LocalPlayer and key == "CameraMode"
                        and value == Enum.CameraMode.LockFirstPerson then
                        flag("hostile_write", { prop = "CameraMode", value = tostring(value) })
                        return
                    end
                    if self == LocalPlayer and key == "CameraMinZoomDistance"
                        and tonumber(value) and tonumber(value) < CONFIG.ZOOM_DISTANCE then
                        flag("hostile_write", { prop = "CameraMinZoomDistance", value = tostring(value) })
                        return
                    end
                    if self == workspace.CurrentCamera and key == "CameraType"
                        and value == Enum.CameraType.Scriptable then
                        flag("hostile_write", { prop = "CameraType", value = tostring(value) })
                        return
                    end
                    if self == LocalPlayer and key == "DevEnableMouseLock"
                        and value == false then
                        flag("hostile_write", { prop = "DevEnableMouseLock", value = "false" })
                        return
                    end
                    if self == UserInputService and key == "MouseIconEnabled"
                        and value == false and CONFIG.SWALLOW_MOUSE_ICON then
                        flag("hostile_write", { prop = "MouseIconEnabled", value = "false" })
                        return
                    end
                end
                return oldNewIndex(self, key, value)
            end

            local ret1, idxWrapped = tryHook("__index", indexFn)
            if not ret1 then error("hook __index failed") end
            oldIndex = ret1

            local ret2, niWrapped = tryHook("__newindex", newIndexFn)
            if not ret2 then error("hook __newindex failed") end
            oldNewIndex = ret2

            trapKind = idxWrapped and "hookmetamethod+nc" or "hookmetamethod"
            trapRestoreKind = "hook"
        end)
        if ok then
            TRAP_ACTIVE = true
            flag("trap_installed", { via = trapKind, spoof = tostring(CONFIG.SPOOF_READS) })
            return true
        end
    end

    -- ---- direct metatable path (fallback) ----
    local mt, kind
    if getrawmetatable then
        local ok, m = pcall(getrawmetatable, game)
        if ok and m then mt, kind = m, "getrawmetatable" end
    end
    if not mt and getmetatable then
        local ok, m = pcall(getmetatable, game)
        if ok and m then mt, kind = m, "getmetatable" end
    end

    if mt then
        trapKind = kind
        local oldIndex    = mt.__index
        local oldNewIndex = mt.__newindex

        trapMt          = mt
        trapOldIndex    = oldIndex
        trapOldNewIndex = oldNewIndex
        trapRestoreKind = "direct"

        if setreadonly then pcall(setreadonly, mt, false) end

        local indexFn = function(self, key)
            if STOPPED then return oldIndex(self, key) end
            if CONFIG.SPOOF_READS and not OUR_WRITE then
                if self == LocalPlayer and key == "CameraMode" then
                    return Enum.CameraMode.LockFirstPerson
                end
                if self == LocalPlayer and (key == "CameraMinZoomDistance"
                    or key == "CameraMaxZoomDistance") then
                    if CONFIG.SPOOF_ZOOM then return 0.5 end
                    return oldIndex(self, key)
                end
                if self == workspace.CurrentCamera and key == "CameraType" then
                    return Enum.CameraType.Custom
                end
                if self == UserInputService and key == "MouseBehavior" then
                    if CONFIG.SPOOF_MOUSE_MODE == "static" then
                        return Enum.MouseBehavior.LockCenter
                    else
                        if shiftlockOn then
                            return Enum.MouseBehavior.LockCenter
                        else
                            return oldIndex(self, key)
                        end
                    end
                end
                if self == LocalPlayer and key == "DevEnableMouseLock" then
                    return false
                end
            end
            return oldIndex(self, key)
        end

        local newIndexFn = function(self, key, value)
            if STOPPED then return oldNewIndex(self, key, value) end
            if not OUR_WRITE then
                if self == LocalPlayer and key == "CameraMode"
                    and value == Enum.CameraMode.LockFirstPerson then
                    flag("hostile_write", { prop = "CameraMode", value = tostring(value) })
                    return
                end
                if self == LocalPlayer and key == "CameraMinZoomDistance"
                    and tonumber(value) and tonumber(value) < CONFIG.ZOOM_DISTANCE then
                    flag("hostile_write", { prop = "CameraMinZoomDistance", value = tostring(value) })
                    return
                end
                if self == workspace.CurrentCamera and key == "CameraType"
                    and value == Enum.CameraType.Scriptable then
                    flag("hostile_write", { prop = "CameraType", value = tostring(value) })
                    return
                end
                if self == LocalPlayer and key == "DevEnableMouseLock"
                    and value == false then
                    flag("hostile_write", { prop = "DevEnableMouseLock", value = "false" })
                    return
                end
                if self == UserInputService and key == "MouseIconEnabled"
                    and value == false and CONFIG.SWALLOW_MOUSE_ICON then
                    flag("hostile_write", { prop = "MouseIconEnabled", value = "false" })
                    return
                end
            end
            return oldNewIndex(self, key, value)
        end

        mt.__index    = nc(indexFn)
        mt.__newindex = nc(newIndexFn)

        if setreadonly then pcall(setreadonly, mt, true) end

        TRAP_ACTIVE = true
        flag("trap_installed", { via = kind, spoof = tostring(CONFIG.SPOOF_READS), nc = tostring(newcclosure ~= nil) })
        return true
    end

    flag("trap_unavailable", { note = "no metatable API", spoof = "false" })
    return false
end

local function teardownTraps()
    if not trapRestoreKind then return end
    if trapRestoreKind == "direct" and trapMt then
        if setreadonly then pcall(setreadonly, trapMt, false) end
        if trapOldIndex    then trapMt.__index    = trapOldIndex    end
        if trapOldNewIndex then trapMt.__newindex = trapOldNewIndex end
        if setreadonly then pcall(setreadonly, trapMt, true) end
        flag("trap_unwound", { via = "direct" })
    elseif trapRestoreKind == "hook" then
        STOPPED = true
        CONFIG.SPOOF_READS = false
        flag("trap_unwound", { via = "hook-stopped" })
    end
    trapMt, trapOldIndex, trapOldNewIndex, trapRestoreKind = nil, nil, nil, nil
    TRAP_ACTIVE = false
end

-- ============ SHIFTLOCK ============
local function getHumanoid()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

local function driveFacingToCamera()
    if not CONFIG.TRUE_SHIFTLOCK then return end
    if not shiftlockOn then return end
    local root = getRoot()
    local hum  = getHumanoid()
    if not root or not hum then return end
    if hum.Sit or hum.SeatPart or hum.PlatformStand then return end

    local cam = workspace.CurrentCamera
    if not cam then return end

    local look = cam.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 1e-4 then return end
    flat = flat.Unit
    local pos = root.Position
    local cf = CFrame.lookAt(pos, pos + flat)
    pcall(function() root.CFrame = cf end)
end

local function startFacingConn()
    if facingConn then return end
    facingConn = RunService.RenderStepped:Connect(function()
        driveFacingToCamera()
    end)
end

local function stopFacingConn()
    if facingConn then
        facingConn:Disconnect()
        facingConn = nil
    end
end

local function applyShiftlockState()
    local hum = getHumanoid()

    if shiftlockOn then
        ourSet(UserInputService, "MouseBehavior", Enum.MouseBehavior.LockCenter)
        if hum then
            if CONFIG.TRUE_SHIFTLOCK then
                if savedAutoRotate == nil then
                    savedAutoRotate = hum.AutoRotate
                end
                ourSet(hum, "AutoRotate", false)
            end
            pcall(function() hum.CameraOffset = CONFIG.SHIFTLOCK_OFFSET end)
        end
    else
        if hum then
            pcall(function() hum.CameraOffset = Vector3.zero end)
            if CONFIG.TRUE_SHIFTLOCK and savedAutoRotate ~= nil then
                ourSet(hum, "AutoRotate", savedAutoRotate)
                savedAutoRotate = nil
            end
        end
        if CONFIG.UNLOCK_MOUSE then
            ourSet(UserInputService, "MouseBehavior", Enum.MouseBehavior.Default)
        end
    end
end

local function setShiftlock(on)
    shiftlockOn = on
    if on and CONFIG.TRUE_SHIFTLOCK then
        startFacingConn()
    else
        stopFacingConn()
    end
    applyShiftlockState()
    flag("shiftlock", { on = tostring(on), trueShiftlock = tostring(CONFIG.TRUE_SHIFTLOCK) })
end

local function enableDevShiftlock()
    if not CONFIG.ENABLE_DEV_SHIFTLOCK then return end
    pcall(function() LocalPlayer.DevEnableMouseLock = true end)
    pcall(function() StarterPlayer.EnableMouseLockOption = true end)
end

-- ============ APPLY ============
local function applyThirdPerson()
    if not CONFIG.FORCE_THIRD_PERSON then
        if CONFIG.RELEASE_ZOOM_ON_UNLOCK then
            ourSet(LocalPlayer, "CameraMinZoomDistance", CONFIG.DEFAULT_MIN_ZOOM)
            ourSet(LocalPlayer, "CameraMaxZoomDistance", CONFIG.DEFAULT_MAX_ZOOM)
        end
        return
    end
    ourSet(LocalPlayer, "CameraMode", Enum.CameraMode.Classic)
    ourSet(LocalPlayer, "CameraMinZoomDistance", CONFIG.ZOOM_DISTANCE)
    ourSet(LocalPlayer, "CameraMaxZoomDistance", math.max(CONFIG.ZOOM_DISTANCE, 400))
    local cam = workspace.CurrentCamera
    if cam then
        ourSet(cam, "CameraType", Enum.CameraType.Custom)
    end
end

local function applyUnlockedMouse()
    if shiftlockOn then
        ourSet(UserInputService, "MouseBehavior", Enum.MouseBehavior.LockCenter)
        return
    end
    if not CONFIG.UNLOCK_MOUSE then return end
    ourSet(UserInputService, "MouseBehavior", Enum.MouseBehavior.Default)
    ourSet(UserInputService, "MouseIconEnabled", true)
    pcall(function() GuiService.AutoSelectGuiEnabled = false end)
end

local function enforce()
    applyThirdPerson()
    if shiftlockOn then
        applyShiftlockState()
    else
        applyUnlockedMouse()
    end
end

local function releaseZoom()
    ourSet(LocalPlayer, "CameraMinZoomDistance", CONFIG.DEFAULT_MIN_ZOOM)
    ourSet(LocalPlayer, "CameraMaxZoomDistance", CONFIG.DEFAULT_MAX_ZOOM)
end

-- ============ CURSOR DOT ============
local function ensureCursorDot()
    if cursorDotGui and cursorDotGui.Parent then return end

    cursorDotGui = Instance.new("ScreenGui")
    cursorDotGui.Name = "ollieE_cursor_dot"
    cursorDotGui.ResetOnSpawn = false
    cursorDotGui.IgnoreGuiInset = true
    cursorDotGui.DisplayOrder = 9999
    cursorDotGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    cursorDotGui.Parent = PlayerGui

    local dot = Instance.new("Frame")
    dot.Name = "Dot"
    dot.Size = UDim2.fromOffset(10, 10)
    dot.BackgroundColor3 = Color3.new(1, 1, 1)
    dot.BorderSizePixel = 0
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.ZIndex = 5
    dot.Parent = cursorDotGui

    local c1 = Instance.new("UICorner")
    c1.CornerRadius = UDim.new(1, 0)
    c1.Parent = dot

    local glow1 = Instance.new("Frame")
    glow1.Name = "Glow1"
    glow1.Size = UDim2.new(1, 14, 1, 14)
    glow1.Position = UDim2.new(0.5, 0, 0.5, 0)
    glow1.AnchorPoint = Vector2.new(0.5, 0.5)
    glow1.BackgroundColor3 = Color3.new(1, 1, 1)
    glow1.BackgroundTransparency = 0.7
    glow1.BorderSizePixel = 0
    glow1.ZIndex = 4
    glow1.Parent = dot

    local c2 = Instance.new("UICorner")
    c2.CornerRadius = UDim.new(1, 0)
    c2.Parent = glow1

    local glow2 = glow1:Clone()
    glow2.Name = "Glow2"
    glow2.Size = UDim2.new(1, 26, 1, 26)
    glow2.BackgroundTransparency = 0.85
    glow2.ZIndex = 3
    glow2.Parent = dot

    local pulseInfo = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    local pulse = TweenService:Create(glow2, pulseInfo, {
        BackgroundTransparency = 0.95,
        Size = UDim2.new(1, 34, 1, 34),
    })
    pulse:Play()

    cursorDotConn = RunService.RenderStepped:Connect(function()
        if not cursorDotGui or not cursorDotGui.Parent then return end
        local pos = UserInputService:GetMouseLocation()
        dot.Position = UDim2.fromOffset(pos.X, pos.Y)
    end)
end

local function destroyCursorDot()
    if cursorDotConn then cursorDotConn:Disconnect(); cursorDotConn = nil end
    if cursorDotGui and cursorDotGui.Parent then cursorDotGui:Destroy() end
    cursorDotGui = nil
end

-- ============ BOOT / TEARDOWN ============
local function handleInput(input, gpe)
    if gpe then return end
    if input.KeyCode == CONFIG.SHIFTLOCK_KEY then
        setShiftlock(not shiftlockOn)
    end
end

local function handleCharAdded(char)
    savedAutoRotate = nil
    char:WaitForChild("Humanoid", 5)
    enforce()
    if shiftlockOn and CONFIG.TRUE_SHIFTLOCK then
        startFacingConn()
    end
end

local function connectLoop()
    if loopConn then loopConn:Disconnect(); loopConn = nil end
    if CONFIG.USE_RENDER_STEPPED then
        loopConn = RunService.RenderStepped:Connect(function()
            enforce()
        end)
        flag("loop_mode", { mode = "RenderStepped" })
    else
        local accum = 0
        loopConn = RunService.Heartbeat:Connect(function(dt)
            accum = accum + dt
            if accum >= CONFIG.ENFORCE_INTERVAL then
                accum = 0
                enforce()
            end
        end)
        flag("loop_mode", { mode = "Heartbeat", interval = tostring(CONFIG.ENFORCE_INTERVAL) })
    end
end

local function bootEverything()
    installTraps()
    enableDevShiftlock()
    enforce()
    connectLoop()
    if not inputConn then
        inputConn = UserInputService.InputBegan:Connect(handleInput)
    end
    if not charConn then
        charConn = LocalPlayer.CharacterAdded:Connect(handleCharAdded)
    end
    if CONFIG.CURSOR_DOT_FALLBACK then
        ensureCursorDot()
    end
end

local function teardownEverything()
    if shiftlockOn then setShiftlock(false) end
    stopFacingConn()
    if loopConn  then loopConn:Disconnect();  loopConn  = nil end
    if inputConn then inputConn:Disconnect(); inputConn = nil end
    if charConn  then charConn:Disconnect();  charConn  = nil end
    ourSet(UserInputService, "MouseIconEnabled", true)
    ourSet(UserInputService, "MouseBehavior", Enum.MouseBehavior.Default)
    pcall(function() GuiService.AutoSelectGuiEnabled = true end)
    releaseZoom()
    teardownTraps()
    destroyCursorDot()
end

-- ============ API ============
local API = {
    version = "v12",
    flag = flag,
    log = function(msg) _G._ollieE_log(msg) end,

    enable = function()
        if TERMINATED then
            flag("enable_blocked", { reason = "terminated" })
            return
        end
        CONFIG.FORCE_THIRD_PERSON = true
        CONFIG.UNLOCK_MOUSE = true
        CONFIG.SPOOF_READS = true
        STOPPED = false
        bootEverything()
        flag("enabled", {})
    end,

    disable = function()
        CONFIG.FORCE_THIRD_PERSON = false
        CONFIG.UNLOCK_MOUSE = false
        CONFIG.SPOOF_READS = false
        teardownEverything()
        flag("disabled", {})
    end,

    stop = function()
        -- alias for disable, kept for re-exec guard compatibility
        if TERMINATED then return end
        CONFIG.FORCE_THIRD_PERSON = false
        CONFIG.UNLOCK_MOUSE = false
        CONFIG.SPOOF_READS = false
        teardownEverything()
        flag("stopped", { totalFlags = flagCount })
    end,

    forceTerminate = function()
        teardownEverything()
        TERMINATED = true
        flag("terminated", { totalFlags = flagCount })
    end,

    status = function()
        return {
            version = "v12",
            thirdPerson = CONFIG.FORCE_THIRD_PERSON,
            mouseUnlocked = CONFIG.UNLOCK_MOUSE,
            shiftlock = shiftlockOn,
            trueShiftlock = CONFIG.TRUE_SHIFTLOCK,
            spoofReads = CONFIG.SPOOF_READS,
            spoofMouseMode = CONFIG.SPOOF_MOUSE_MODE,
            spoofZoom = CONFIG.SPOOF_ZOOM,
            swallowMouseIcon = CONFIG.SWALLOW_MOUSE_ICON,
            stopped = STOPPED,
            terminated = TERMINATED,
            trapActive = TRAP_ACTIVE,
            trapKind = trapKind,
            loopMode = CONFIG.USE_RENDER_STEPPED and "RenderStepped" or "Heartbeat",
            facingConnActive = facingConn ~= nil,
            cursorDotOn = cursorDotGui ~= nil and cursorDotGui.Parent ~= nil,
            flags = flagCount,
        }
    end,

    toggleShiftlock = function() setShiftlock(not shiftlockOn) end,
    releaseZoom = releaseZoom,

    setConfig = function(key, value)
        if CONFIG[key] == nil then
            flag("setConfig_unknown", { key = tostring(key) })
            return
        end
        local prev = CONFIG[key]
        CONFIG[key] = value
        flag("config_changed", { key = tostring(key), value = tostring(value), prev = tostring(prev) })

        if key == "USE_RENDER_STEPPED" then
            connectLoop()
        elseif key == "TRUE_SHIFTLOCK" then
            if shiftlockOn then
                if value then startFacingConn() else stopFacingConn() end
            end
        elseif key == "CURSOR_DOT_FALLBACK" then
            if value then ensureCursorDot() else destroyCursorDot() end
        end
    end,

    getConfig = function(key)
        if key == nil then
            local copy = {}
            for k, v in pairs(CONFIG) do copy[k] = v end
            return copy
        end
        return CONFIG[key]
    end,

    showCursor = function()
        ourSet(UserInputService, "MouseIconEnabled", true)
        ensureCursorDot()
        flag("cursor_forced", { on = "true" })
    end,

    hideCursor = function()
        destroyCursorDot()
        flag("cursor_forced", { on = "false" })
    end,

    resetCameraSubject = function()
        local hum = getHumanoid()
        local cam = workspace.CurrentCamera
        if hum and cam then
            ourSet(cam, "CameraSubject", hum)
            flag("camera_subject_reset", {})
        else
            flag("camera_subject_reset_failed", { reason = "no humanoid or camera" })
        end
    end,

    reinstallTrap = function()
        teardownTraps()
        STOPPED = false
        installTraps()
        flag("trap_reinstalled", {})
    end,
}

_G._ollieE_stealth = API

-- ============ BOOT ============
bootEverything()
flag("script_started", {
    place = tostring(game.PlaceId),
    version = "v12",
    trueShiftlock = tostring(CONFIG.TRUE_SHIFTLOCK),
    spoofReads = tostring(CONFIG.SPOOF_READS),
    swallowMouseIcon = tostring(CONFIG.SWALLOW_MOUSE_ICON),
    spoofMouseMode = CONFIG.SPOOF_MOUSE_MODE,
    spoofZoom = tostring(CONFIG.SPOOF_ZOOM),
    verbose = tostring(CONFIG.VERBOSE),
})
--[[
    ollie's bench — compat.lua
    Runs before the core. Reports environment capability + game state.
    Returns { info = {...}, warnings = {...}, fatal = {...} }.
    Loader decides: fatal → abort; warning → print + continue.
    Also pushes entries into _G._ollieE_logbuffer so the GUI Log tab picks them up.
]]

_G._ollieE_logbuffer = _G._ollieE_logbuffer or {}

local report = { info = {}, warnings = {}, fatal = {} }

local function note(s)   table.insert(report.info, s) end
local function warnf(s)  table.insert(report.warnings, s) end
local function fatalf(s) table.insert(report.fatal, s) end

local function pushLog(msg)
    table.insert(_G._ollieE_logbuffer, os.date("!%H:%M:%S") .. " | [compat] " .. msg)
    while #_G._ollieE_logbuffer > 200 do
        table.remove(_G._ollieE_logbuffer, 1)
    end
end

-- 1) Basic game context -----------------------------------------------
if not game then
    fatalf("no game global — not inside Roblox")
    return report
end

local Players
do
    local ok, s = pcall(function() return game:GetService("Players") end)
    if ok then Players = s else fatalf("Players service inaccessible") end
end

local RunService
do
    local ok, s = pcall(function() return game:GetService("RunService") end)
    if ok then RunService = s end
end

local LocalPlayer
if Players then
    local ok, lp = pcall(function() return Players.LocalPlayer end)
    if ok and lp then LocalPlayer = lp
    else fatalf("LocalPlayer missing — game may still be loading, try again in a few seconds") end
end

if RunService and RunService.IsStudio and RunService:IsStudio() then
    warnf("running in Roblox Studio — executor APIs usually unavailable in Studio")
end

if game.IsLoaded and not game:IsLoaded() then
    warnf("game:IsLoaded() == false — assets still streaming; camera/mouse may misbehave briefly")
end

-- 2) Character ---------------------------------------------------------
if LocalPlayer then
    note("LocalPlayer: " .. tostring(LocalPlayer.Name))
    local char = LocalPlayer.Character
    if not char then
        warnf("Character not spawned yet — camera/mouse fix may need a respawn to bind")
    else
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then
            warnf("Humanoid not found — true-shiftlock facing will no-op until spawn completes")
        else
            note("Humanoid OK: " .. tostring(hum.Name))
        end
    end
end

-- 3) Camera ------------------------------------------------------------
local cam = workspace and workspace.CurrentCamera
if not cam then
    warnf("workspace.CurrentCamera nil — camera-related features may no-op briefly")
else
    note("Initial CameraType: " .. tostring(cam.CameraType))
end

if LocalPlayer then
    note("Initial CameraMode: " .. tostring(LocalPlayer.CameraMode))
end

-- 4) Trap-hook surface -------------------------------------------------
local hookPath = nil
if hookmetamethod then hookPath = "hookmetamethod"
elseif getrawmetatable then hookPath = "getrawmetatable"
elseif getmetatable then hookPath = "getmetatable (fallback, low stealth)"
end

if hookPath then
    note("Trap path: " .. hookPath)
else
    warnf("No metatable API (hookmetamethod/getrawmetatable) — trap unavailable, read-spoof disabled")
end

if getrawmetatable and not setreadonly then
    warnf("getrawmetatable available but setreadonly missing — direct metatable path may fail")
end

-- 5) newcclosure -------------------------------------------------------
if newcclosure then
    note("newcclosure: available — hook closures will be C-wrapped")
else
    warnf("newcclosure missing — hooks are Lua closures; iscclosure detection possible on strict AC")
end

-- 6) HTTP --------------------------------------------------------------
if syn and syn.request then note("HTTP: syn.request available")
elseif request then note("HTTP: request available")
elseif http_request then note("HTTP: http_request available")
else note("HTTP: none exposed — logging is console/GUI only") end

-- 7) Identity / place --------------------------------------------------
if game.PlaceId then
    note("PlaceId: " .. tostring(game.PlaceId))
end
if game.JobId and game.JobId ~= "" then
    note("JobId: " .. tostring(game.JobId))
end
if identifyexecutor then
    local ok, name = pcall(identifyexecutor)
    if ok and name then note("Executor: " .. tostring(name)) end
end

-- 8) Readonly metatable check (informational) --------------------------
if isreadonly and getrawmetatable then
    local ok, mt = pcall(getrawmetatable, game)
    if ok and mt then
        local ok2, ro = pcall(isreadonly, mt)
        if ok2 then
            note("Game metatable readonly: " .. tostring(ro))
        end
    end
end

-- 9) Push everything into the shared log buffer ------------------------
for _, s in ipairs(report.info)     do pushLog("INFO: "  .. s) end
for _, s in ipairs(report.warnings) do pushLog("WARN: "  .. s) end
for _, s in ipairs(report.fatal)    do pushLog("FATAL: " .. s) end

return report
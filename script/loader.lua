--[[
    ollie's bench — loader.lua
    Order: compat → ClickGUI → core → GUI.
    Compat is forced: runs every time, before anything else loads.
    Fatal compat → abort. Warnings → printed + logged, continue.
]]

local BASE = "https://raw.githubusercontent.com/GhostFire-byte/thirdpersonscript/main/script/"
local EXPECTED = "v13"

local function fetch(name)
    local ok, code = pcall(game.HttpGet, game, BASE .. name)
    if not ok then
        error("[ollieE loader] HttpGet failed (" .. name .. "): " .. tostring(code))
    end
    if type(code) ~= "string" or #code == 0 then
        error("[ollieE loader] empty fetch (" .. name .. ") — check URL: " .. BASE .. name)
    end
    return code
end

local function loadModule(name)
    local code = fetch(name)
    local fn, err = loadstring(code)
    if not fn then
        error("[ollieE loader] compile failed (" .. name .. "): " .. tostring(err))
    end
    local ok, result = pcall(fn)
    if not ok then
        error("[ollieE loader] runtime failed (" .. name .. "): " .. tostring(result))
    end
    return result
end

-- re-exec guard: stop previous instance before booting new one
if _G._ollieE_stealth and _G._ollieE_stealth.stop then
    pcall(_G._ollieE_stealth.stop)
end

-- 1) COMPAT CHECK (forced) ---------------------------------------------
local compatOk, compat = pcall(loadModule, "compat.lua")

if not compatOk then
    warn("[ollieE loader] compat check errored: " .. tostring(compat))
elseif type(compat) == "table" then
    for _, line in ipairs(compat.info or {}) do
        print("[ollieE compat] " .. line)
    end
    for _, line in ipairs(compat.warnings or {}) do
        warn("[ollieE compat] WARN: " .. line)
    end
    if compat.fatal and #compat.fatal > 0 then
        for _, line in ipairs(compat.fatal) do
            warn("[ollieE compat] FATAL: " .. line)
        end
        error("[ollieE loader] aborted — compat reported fatal issues")
    end
end

-- 2) ClickGUI ----------------------------------------------------------
local cguiOk, cgui = pcall(loadModule, "ClickGUI.lua")
if not cguiOk or not cgui then
    error("[ollieE loader] ClickGUI load failed: " .. tostring(cgui))
end
_G._ClickGUI = cgui

-- 3) stealth core ------------------------------------------------------
local coreOk, coreErr = pcall(loadModule, "stealth_core.lua")
if not coreOk then
    error("[ollieE loader] core load failed: " .. tostring(coreErr))
end

-- 4) GUI layer ---------------------------------------------------------
local guiOk, guiErr = pcall(loadModule, "loader_gui.lua")
if not guiOk then
    error("[ollieE loader] gui load failed: " .. tostring(guiErr))
end

-- 5) Version check -----------------------------------------------------
if _G._ollieE_stealth and _G._ollieE_stealth.version ~= EXPECTED then
    warn("[ollieE loader] version mismatch: got " .. tostring(_G._ollieE_stealth.version) .. ", expected " .. EXPECTED)
end
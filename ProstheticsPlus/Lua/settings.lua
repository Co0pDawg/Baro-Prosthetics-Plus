-- Prosthetics Plus settings: the player's own choices from the game's Settings > Mod Settings page. Loaded by
-- Lua/Autorun/init.lua after Lua/core.lua; its state is ProstheticsPlus.Settings. Client only: the page is
-- declared in Config/Settings.xml (through ModConfig.xml, Target="Client"), LuaCs saves the values on the
-- player's own machine, and nothing is sent or synced.
--
--   ArmInFront      (on)   the arm in front (Lua/armdepth.lua)
--   SkipFlashlight  (off)  a tap of an arm's mode key passes over the arm's flashlight; the tool wheel still
--                          offers it, since most arms take their battery only through the held flashlight
--
-- Values are read live (Settings.get), so a change counts once the player presses Apply. Without the page (a
-- LuaCs without ConfigService, a setting that is missing or cannot be read) every setting keeps its default,
-- with one line in the log; nothing here raises.

local UAP = ProstheticsPlus
local S = UAP.Settings or {}
UAP.Settings = S

S.PACKAGE_NAME = "Prosthetics Plus" -- filelist.xml's name; settings are looked up per package
S.DEFAULTS = { ArmInFront = true, SkipFlashlight = false } -- as Config/Settings.xml
S.FLASHLIGHT = "armflashlight" -- the flashlight's item identifier, on every arm of the package
S.FILTER_NAME = "ProstheticsPlus"
S.entries = nil -- name -> LuaCs setting object, or nil while the defaults are in force

-- Back to the defaults for the session, with one line.
function S.fail(err)
    S.entries = nil
    if S.failed then return end
    S.failed = true
    UAP.Log("settings page unavailable, using the defaults: " .. tostring(err))
end

-- EnabledPackages.All is a C# collection: LuaCs lets a generic for walk it, while pairs, ipairs and an index
-- fail on it.
local function find_package()
    for package in ContentPackageManager.EnabledPackages.All do
        if tostring(package.Name) == S.PACKAGE_NAME then return package end
    end
    error("package " .. S.PACKAGE_NAME .. " not found", 0)
end

-- ConfigService.TryGetConfig<T>(package, name, out setting) (ILuaConfigService.cs:10): the type goes first as a
-- static userdata, and the out value comes back after the boolean. Settings exist before any script runs.
local function load_entries()
    if ConfigService == nil or SettingBase == nil then error("this LuaCs has no ConfigService", 0) end
    local package = find_package()
    local entries = {}
    for name in pairs(S.DEFAULTS) do
        local found, setting = ConfigService.TryGetConfig(SettingBase.Boolean, package, name)
        if not found or setting == nil then error("setting " .. name .. " not found", 0) end
        if type(setting.Value) ~= "boolean" then error("setting " .. name .. " is not a boolean", 0) end
        entries[name] = setting
    end
    return entries
end

-- The setting's value now, or its default.
function S.get(name)
    if S.entries ~= nil then
        local ok, value = pcall(function() return S.entries[name].Value end)
        if ok and type(value) == "boolean" then return value end
        S.fail(ok and ("setting " .. name .. " is not a boolean") or value)
    end
    return S.DEFAULTS[name]
end

-- The tool wheel's cycle filter: true when a tap should pass over this tool. By identifier, not by mode number,
-- which differs between arms and moves with a mounted weapon.
function S.skips(_, tool)
    return S.get("SkipFlashlight") and tostring(tool.Prefab.Identifier) == S.FLASHLIGHT
end

function S.install(client)
    S.entries, S.failed = nil, nil
    if client ~= true then return end
    local ok, result = pcall(load_entries)
    if not ok then
        S.fail(result)
        return
    end
    S.entries = result
    UAP.Log("settings page on")
end

-- After armwheel.lua has loaded, on a client. From version 6 the wheel has add_cycle_filter, and the newest copy
-- wins, so it is missing only when the wheel failed to load.
function S.install_filter()
    if type(ArmWheel) == "table" and type(ArmWheel.add_cycle_filter) == "function" then
        ArmWheel.add_cycle_filter(S.FILTER_NAME, S.skips)
    else
        UAP.Log("skip flashlight unavailable: the tool wheel has no cycle filters")
    end
end

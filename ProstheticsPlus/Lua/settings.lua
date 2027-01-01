-- Prosthetics Plus settings: the player's own choices from the game's Settings > Mod Settings page. Loaded by
-- Lua/Autorun/init.lua after Lua/core.lua; its state is ProstheticsPlus.Settings. Client only: the page is
-- declared in Config/Settings.xml (through ModConfig.xml, Target="Client"), LuaCs saves the values on the
-- player's own machine, and nothing is sent or synced.
--
--   ArmInFront      (on)   the arm in front (Lua/armdepth.lua)
--   SkipFlashlight  (off)  a tap of an arm's mode key passes over the arm's flashlight; the tool wheel still
--                          offers it, since without the arm check window most arms take their battery only
--                          through the held flashlight
--   ArmWarnings     (on)   the arm check's on-screen warnings (Lua/armcheckui.lua)
--   ArmCheckAlt     (on)   Alt + an arm's mode key opens the arm check window too
--   ArmCheckKey     (F9)   opens the arm check window; a key, not a box, so it is looked up on its own: a page
--                          that cannot give it leaves the boxes working and the key on F9
--
-- Values are read live (Settings.get), so a change counts once the player presses Apply. Without the page (a
-- LuaCs without ConfigService, a setting that is missing or cannot be read) every setting keeps its default,
-- with one line in the log for the boxes and one for the key; nothing here raises.

local UAP = ProstheticsPlus
local S = UAP.Settings or {}
UAP.Settings = S

S.PACKAGE_NAME = "Prosthetics Plus" -- filelist.xml's name; settings are looked up per package
S.DEFAULTS = { ArmInFront = true, SkipFlashlight = false, ArmWarnings = true, ArmCheckAlt = true } -- as Config/Settings.xml
S.FLASHLIGHT = "armflashlight" -- the flashlight's item identifier, on every arm of the package
S.FILTER_NAME = "ProstheticsPlus"
S.KEY_NAME, S.KEY_DEFAULT = "ArmCheckKey", "F9" -- as Config/Settings.xml
S.key = nil -- LuaCs's key setting, or nil while the default key is in force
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

-- The arm check key's setting (SettingControl, client only), polled once so a key that cannot be read is found here.
local function load_key()
    if ConfigService == nil or SettingControl == nil then error("this LuaCs has no key settings", 0) end
    local found, setting = ConfigService.TryGetConfig(SettingControl, find_package(), S.KEY_NAME)
    if not found or setting == nil then error("setting " .. S.KEY_NAME .. " not found", 0) end
    setting:IsHit()
    return setting
end

local function use_default_key(err)
    S.key = nil
    UAP.Log("arm check key setting unavailable, using " .. S.KEY_DEFAULT .. ": " .. tostring(err))
end

-- True in the frame the arm check key goes down.
function S.key_hit()
    if S.key ~= nil then
        local ok, hit = pcall(function() return S.key:IsHit() end)
        if ok then return hit == true end
        use_default_key(hit)
    end
    return PlayerInput.KeyHit(Keys[S.KEY_DEFAULT]) == true
end

-- The tool wheel's cycle filter: true when a tap should pass over this tool. By identifier, not by mode number,
-- which differs between arms and moves with a mounted weapon.
function S.skips(_, tool)
    return S.get("SkipFlashlight") and tostring(tool.Prefab.Identifier) == S.FLASHLIGHT
end

function S.install(client)
    S.entries, S.failed, S.key = nil, nil, nil
    if client ~= true then return end
    local has_key, key = pcall(load_key)
    if has_key then S.key = key else use_default_key(key) end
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

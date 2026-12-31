-- Unit tests for the settings (Lua/settings.lua): one suite of tests/run_tests.lua. Loads the real file against a
-- stand-in of LuaCs's settings API: ContentPackageManager.EnabledPackages.All is an iterator function (a C#
-- collection in a generic for; pairs, ipairs and an index raise on it), ConfigService.TryGetConfig(kind, package,
-- name) returns found and the setting object, and a setting has a live Value.

local mod_dir = assert((...), "run through tests/run_tests.lua")

local real_print = print
local passed, failed = 0, 0
local current = "?"

local function check(name, condition, detail)
    if condition then
        passed = passed + 1
    else
        failed = failed + 1
        real_print("FAIL [" .. current .. "] " .. name .. (detail and (": " .. detail) or ""))
    end
end

local function eq(name, got, want)
    check(name, got == want, "got " .. tostring(got) .. ", want " .. tostring(want))
end

local world

local function reset_world()
    world = {
        logs = {}, packages = { "Vanilla", "Prosthetics Plus" }, asked = {},
        key = false, settings = { ArmInFront = { Value = true }, SkipFlashlight = { Value = false },
            ArmWarnings = { Value = true }, ArmCheckAlt = { Value = true },
            ArmCheckKey = { IsHit = function() return world.key end } },
    }
    ArmWheel = nil
    SettingControl = "ISettingControl"
    Keys = { F9 = "F9" }
    PlayerInput = { KeyHit = function(key) return world.f9 == true and key == "F9" end }
    SettingBase = { Boolean = "ISettingBase<bool>" }
    ContentPackageManager = { EnabledPackages = setmetatable({}, { __index = function(_, key)
        assert(key == "All")
        local i = 0
        return function()
            i = i + 1
            if world.packages[i] then return { Name = world.packages[i] } end
        end
    end }) }
    ConfigService = { TryGetConfig = function(kind, package, name)
        eq("asked by kind", kind, name == "ArmCheckKey" and "ISettingControl" or "ISettingBase<bool>")
        eq("of this package", package.Name, "Prosthetics Plus")
        world.asked[name] = true
        return world.settings[name] ~= nil, world.settings[name]
    end }
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

local function load_settings(client)
    ProstheticsPlus = {}
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    assert(loadfile(mod_dir .. "/Lua/settings.lua"))()
    ProstheticsPlus.Settings.install(client ~= false)
    return ProstheticsPlus.Settings
end

local function logs_matching(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

local function defaults(name, S)
    eq(name .. ": arm in front on", S.get("ArmInFront"), true)
    eq(name .. ": flashlight not skipped", S.get("SkipFlashlight"), false)
end

local OFF = "[ProstheticsPlus] settings page unavailable, using the defaults: "

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

test("the page's values are read live, both ways", function()
    local S = load_settings()
    eq("on line", logs_matching("[ProstheticsPlus] settings page on"), 1)
    defaults("untouched page", S)
    world.settings.ArmInFront.Value = false
    world.settings.SkipFlashlight.Value = true
    eq("arm in front off", S.get("ArmInFront"), false)
    eq("flashlight skipped", S.get("SkipFlashlight"), true)
    world.settings.ArmInFront.Value = true
    eq("on again", S.get("ArmInFront"), true)
    eq("no off line", logs_matching(OFF), 0)
end)

test("without a page the defaults hold, with one line", function()
    for name, break_it in pairs({
        ["no ConfigService"] = function() ConfigService = nil end,
        ["no SettingBase"] = function() SettingBase = nil end,
        ["package not found"] = function() world.packages = { "Vanilla" } end,
        ["setting missing"] = function() world.settings.SkipFlashlight = nil end,
        ["not a boolean"] = function() world.settings.ArmInFront.Value = "true" end,
        ["lookup raises"] = function() ConfigService.TryGetConfig = function() error("boom") end end,
    }) do
        reset_world()
        break_it()
        local S = load_settings()
        defaults(name, S)
        eq(name .. ": one line", logs_matching(OFF), 1)
        eq(name .. ": no on line", logs_matching("settings page on"), 0)
    end
end)

test("a setting that raises later falls back to the defaults, with one line", function()
    local S = load_settings()
    world.settings.SkipFlashlight.Value = true
    world.settings.ArmInFront = nil
    S.entries.ArmInFront = setmetatable({}, { __index = function() error("disposed") end })
    eq("the default", S.get("ArmInFront"), true)
    defaults("both", S)
    eq("one line", logs_matching(OFF), 1)
end)

test("a value that is no longer a boolean falls back to the default, with one line", function()
    local S = load_settings()
    world.settings.SkipFlashlight.Value = "yes"
    eq("the default", S.get("SkipFlashlight"), false)
    eq("one line", logs_matching(OFF .. "setting SkipFlashlight is not a boolean"), 1)
end)

test("the key is the page's; without one it is F9, and the boxes stay", function()
    local S = load_settings()
    eq("up", S.key_hit(), false)
    world.key = true
    eq("down", S.key_hit(), true)
    world.key, world.f9 = false, true
    eq("not F9 as well", S.key_hit(), false)
    S.key = { IsHit = function() error("disposed") end }
    eq("F9 once it raises", S.key_hit(), true)
    eq("one line", logs_matching("arm check key setting unavailable, using F9"), 1)
    reset_world()
    world.settings.ArmCheckKey, world.f9 = nil, true
    world.settings.ArmInFront.Value = false
    S = load_settings()
    eq("F9 with none", S.key_hit(), true)
    eq("the boxes still count", S.get("ArmInFront"), false)
end)

test("a dedicated server reads nothing", function()
    local S = load_settings(false)
    eq("nothing asked", next(world.asked), nil)
    defaults("server", S)
    eq("no lines", #world.logs, 0)
end)

test("the filter passes over the arm flashlight only, and only while ticked", function()
    local S = load_settings()
    local function tool(id)
        return { Prefab = { Identifier = setmetatable({}, { __tostring = function() return id end }) } }
    end
    eq("off: flashlight kept", S.skips(nil, tool("armflashlight")), false)
    world.settings.SkipFlashlight.Value = true
    eq("on: flashlight passed over", S.skips(nil, tool("armflashlight")), true)
    for _, id in ipairs({ "diverarm_flarelauncher", "utilityarm_crowbar", "flashlight" }) do
        eq("on: " .. id .. " kept", S.skips(nil, tool(id)), false)
    end
end)

test("the filter is registered with the wheel; without one, a line and no error", function()
    local S = load_settings()
    local got = {}
    ArmWheel = { add_cycle_filter = function(name, fn) got.name, got.fn = name, fn end }
    S.install_filter()
    eq("its name", got.name, "ProstheticsPlus")
    check("its filter", got.fn == S.skips)
    ArmWheel = { VERSION = 5 }
    S.install_filter()
    eq("line", logs_matching("skip flashlight unavailable"), 1)
end)

for _, t in ipairs(tests) do
    current = t.name
    reset_world()
    local ok, err = xpcall(t.fn, debug.traceback)
    print = real_print
    if not ok then
        failed = failed + 1
        real_print("ERROR [" .. current .. "] " .. tostring(err))
    end
end

return passed, failed

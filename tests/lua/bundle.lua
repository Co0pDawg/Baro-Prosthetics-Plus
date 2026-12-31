-- Tests for the bundle's start-up file (Lua/Autorun/init.lua): one suite of tests/run_tests.lua.
-- It loads the real init.lua, with all sixteen features, in each game mode against stubs that let every
-- feature register, and checks which hooks and patches each mode gets (the matrix in init.lua's
-- header). A hosted game is two of these: its own game is a multiplayer client, its server process a
-- dedicated server. The stubs only record:
--   * Hook.Add(event, name, fn) keeps one function per name and event, as LuaCs does (world.add_fails
--     names one hook whose Add raises); Hook.Patch records the identifier.
--   * LuaUserData has the members the installs call (RegisterType, MakeFieldAccessible,
--     MakeMethodAccessible, MakePropertyAccessible, CreateEnumTable, CreateStatic); nothing is checked
--     about them here (CreateEnumTable's table names each member by itself, for the harness cap's stat).
--   * Game.RoundStarted is false, so the upgrade step's load-time scan does not run.
--   * Networking.Receive(name, fn) records the message name (the arm light's switch and answer).
--   * Character.CharacterList is empty (the arm in front's load-time pass finds nobody).
--   * Game.AddCommand(name, ...) records the console command, Game.RemoveCommand(name) drops it and
--     Game.AssignOnClientRequestExecute(name, fn) records the client-request handler (server only in LuaCs).

local mod_dir = assert((...), "run through tests/run_tests.lua")
local init_path = mod_dir .. "/Lua/Autorun/init.lua"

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

local function reset_world(mode)
    world = { hooks = {}, patches = {}, logs = {}, receives = {}, commands = {}, client_commands = {} }
    ArmWheel = nil
    ProstheticsPlus = nil
    CLIENT = mode.client
    SERVER = mode.server
    Game = {
        IsMultiplayer = mode.multiplayer, RoundStarted = false, Paused = false,
        AddCommand = function(name) world.commands[name] = (world.commands[name] or 0) + 1 end,
        RemoveCommand = function(name) world.commands[name] = nil end,
        AssignOnClientRequestExecute = function(name, fn)
            assert(mode.server, "AssignOnClientRequestExecute is server-only in LuaCs")
            world.client_commands[name] = fn
        end,
    }
    Hook = {
        HookMethodType = { Before = "Before", After = "After" },
        Add = function(event, name, fn)
            if world.add_fails == name then error("hook " .. name .. " refused") end
            world.hooks[event] = world.hooks[event] or {}
            world.hooks[event][name] = fn
        end,
        Patch = function(identifier) world.patches[identifier] = true end,
    }
    Networking = { Receive = function(name) world.receives[name] = true end }
    Character = { CharacterList = {} }
    LuaUserData = {
        RegisterType = function(name) return { descriptor = name } end,
        MakeFieldAccessible = function() end,
        MakeMethodAccessible = function() end,
        MakePropertyAccessible = function() end,
        CreateEnumTable = function() return setmetatable({}, { __index = function(_, key) return key end }) end,
        CreateStatic = function()
            return setmetatable({ IsDialogOpen = false }, { __call = function() return {} end })
        end,
    }
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

local function load_mod()
    local chunk = assert(loadfile(init_path))
    chunk(mod_dir)
end

local function names(map)
    local out = {}
    for name in pairs(map or {}) do out[#out + 1] = name end
    table.sort(out)
    return table.concat(out, ",")
end

local function logged(fragment)
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then return true end
    end
    return false
end

-- The game modes, as LuaCs sets CLIENT, SERVER and Game.IsMultiplayer in them.
local MODES = {
    { name = "single player", client = true, server = false, multiplayer = false },
    { name = "joined client (and a host's own game)", client = true, server = false, multiplayer = true },
    { name = "dedicated server (and a host's server process)", client = false, server = true, multiplayer = true },
}

-- Arm quality's five patches, registered in every mode (Lua/quality.lua); its sixth, the coil-rifle's shot
-- cost (QUALITY_USE), only where the game is authoritative.
local QUALITY_PATCHES = ",ProstheticsPlus.qualityCanPut,ProstheticsPlus.qualityContained,ProstheticsPlus.qualityRemoved,"
    .. "ProstheticsPlus.qualitySaveAndQuit,ProstheticsPlus.qualitySellable"
local QUALITY_USE = ",ProstheticsPlus.qualityUse"
-- The arm battery's six patches (Lua/battery.lua), only where the game is authoritative.
local BATTERY_PATCHES = "ProstheticsPlus.batteryContained,ProstheticsPlus.batteryHitAfter,"
    .. "ProstheticsPlus.batteryHitBefore,ProstheticsPlus.batteryRemoved,ProstheticsPlus.batteryUseAfter,"
    .. "ProstheticsPlus.batteryUseBefore,"
-- The harness cap's two patches (Lua/chest.lua), in every mode.
local CHEST_PATCHES = "ProstheticsPlus.chestResetTalents,ProstheticsPlus.chestWearables,"
-- The Mag-Lock leg's impact patch (Lua/maglock.lua), in every mode.
local MAGLOCK_PATCH = "ProstheticsPlus.maglockImpact,"

-- What each mode registers (init.lua's matrix), by event and identifier.
local WANT = {
    ["single player"] = {
        think = "ArmWheel.think,ProstheticsPlus.armCheckThink,"
            .. "ProstheticsPlus.armDepthThink,ProstheticsPlus.armLightThink,ProstheticsPlus.autoHandThink,"
            .. "ProstheticsPlus.batteryThink,ProstheticsPlus.chestThink,ProstheticsPlus.flareThink,"
            .. "ProstheticsPlus.healthKeyThink,ProstheticsPlus.legBatteryThink,ProstheticsPlus.mountThink,ProstheticsPlus.qualityThink,"
            .. "ProstheticsPlus.researchThink,ProstheticsPlus.sawThink,ProstheticsPlus.think",
        ["item.created"] = "ProstheticsPlus.flareItemCreated,ProstheticsPlus.itemCreated,ProstheticsPlus.mountItemCreated,"
            .. "ProstheticsPlus.qualityItemCreated",
        roundStart = "ProstheticsPlus.armDepthRoundStart,ProstheticsPlus.armLightRoundStart,"
            .. "ProstheticsPlus.batteryRoundStart,ProstheticsPlus.chestRoundStart,ProstheticsPlus.flareRoundStart,"
            .. "ProstheticsPlus.mountRoundStart,ProstheticsPlus.qualityRoundStart,ProstheticsPlus.researchRoundStart,"
            .. "ProstheticsPlus.roundStart",
        roundEnd = "ProstheticsPlus.armCheckRoundEnd,"
            .. "ProstheticsPlus.armDepthRoundEnd,ProstheticsPlus.armLightRoundEnd,ProstheticsPlus.autoHandRoundEnd,"
            .. "ProstheticsPlus.batteryRoundEnd,ProstheticsPlus.chestRoundEnd,ProstheticsPlus.flareRoundEnd,"
            .. "ProstheticsPlus.qualityRoundEnd,ProstheticsPlus.researchRoundEnd,ProstheticsPlus.roundEnd",
        stop = "ProstheticsPlus.armCheckStop,ProstheticsPlus.armDepthStop,ProstheticsPlus.chestStop",
        patches = "ArmWheel.guiDraw,ArmWheel.updateLocalControls,ProstheticsPlus.armCheckDraw,ProstheticsPlus.armCheckEscape,"
            .. "ProstheticsPlus.armDepthHeld," .. BATTERY_PATCHES
            .. CHEST_PATCHES .. "ProstheticsPlus.freeHands," .. MAGLOCK_PATCH
            .. "ProstheticsPlus.mountCanPut,ProstheticsPlus.mountContained,ProstheticsPlus.mountFindGuard,"
            .. "ProstheticsPlus.mountFindOrder,ProstheticsPlus.mountRemoved,"
            .. "ProstheticsPlus.mountSellable,ProstheticsPlus.mountSetModeAfter,ProstheticsPlus.mountSetModeBefore,"
            .. "ProstheticsPlus.mountSlotPlace,ProstheticsPlus.mountSlots,ProstheticsPlus.picked,ProstheticsPlus.putItem"
            .. QUALITY_PATCHES .. QUALITY_USE .. ",ProstheticsPlus.takeItem",
        receives = "",
        commands = "pp_armcheck,pp_armquality,pp_research",
        client_commands = "",
        wheel_active = true,
        light_provider = true,
    },
    ["joined client (and a host's own game)"] = {
        think = "ArmWheel.think,ProstheticsPlus.armCheckThink,"
            .. "ProstheticsPlus.armDepthThink,ProstheticsPlus.armLightThink,ProstheticsPlus.chestThink,"
            .. "ProstheticsPlus.healthKeyThink,ProstheticsPlus.qualityThink,ProstheticsPlus.sawThink",
        ["item.created"] = "ProstheticsPlus.mountItemCreated,ProstheticsPlus.qualityItemCreated",
        roundStart = "ProstheticsPlus.armDepthRoundStart,ProstheticsPlus.armLightRoundStart,ProstheticsPlus.chestRoundStart,"
            .. "ProstheticsPlus.mountRoundStart,ProstheticsPlus.qualityRoundStart",
        roundEnd = "ProstheticsPlus.armCheckRoundEnd,"
            .. "ProstheticsPlus.armDepthRoundEnd,ProstheticsPlus.armLightRoundEnd,ProstheticsPlus.chestRoundEnd,"
            .. "ProstheticsPlus.qualityRoundEnd",
        stop = "ProstheticsPlus.armCheckStop,ProstheticsPlus.armDepthStop,ProstheticsPlus.chestStop",
        patches = "ArmWheel.guiDraw,ArmWheel.updateLocalControls,ProstheticsPlus.armCheckDraw,ProstheticsPlus.armCheckEscape,"
            .. "ProstheticsPlus.armDepthHeld," .. CHEST_PATCHES
            .. "ProstheticsPlus.freeHands," .. MAGLOCK_PATCH
            .. "ProstheticsPlus.mountCanPut,ProstheticsPlus.mountListAfter,ProstheticsPlus.mountListBefore,"
            .. "ProstheticsPlus.mountSellable,ProstheticsPlus.mountSlotPlace,ProstheticsPlus.mountSlots,ProstheticsPlus.putItem"
            .. QUALITY_PATCHES .. ",ProstheticsPlus.takeItem",
        receives = "ProstheticsPlus.armCheck.done,ProstheticsPlus.armLight.state",
        commands = "pp_armcheck",
        client_commands = "",
        wheel_active = true,
        light_provider = true,
    },
    ["dedicated server (and a host's server process)"] = {
        think = "ProstheticsPlus.armLightThink,ProstheticsPlus.autoHandThink,ProstheticsPlus.batteryThink,"
            .. "ProstheticsPlus.chestThink,ProstheticsPlus.flareThink,ProstheticsPlus.legBatteryThink,"
            .. "ProstheticsPlus.mountThink,ProstheticsPlus.qualityThink,"
            .. "ProstheticsPlus.researchThink,ProstheticsPlus.think",
        ["item.created"] = "ProstheticsPlus.flareItemCreated,ProstheticsPlus.itemCreated,ProstheticsPlus.mountItemCreated,"
            .. "ProstheticsPlus.qualityItemCreated",
        roundStart = "ProstheticsPlus.armLightRoundStart,ProstheticsPlus.batteryRoundStart,ProstheticsPlus.chestRoundStart,"
            .. "ProstheticsPlus.flareRoundStart,ProstheticsPlus.mountRoundStart,ProstheticsPlus.qualityRoundStart,"
            .. "ProstheticsPlus.researchRoundStart,ProstheticsPlus.roundStart",
        roundEnd = "ProstheticsPlus.armLightRoundEnd,ProstheticsPlus.autoHandRoundEnd,ProstheticsPlus.batteryRoundEnd,"
            .. "ProstheticsPlus.chestRoundEnd,ProstheticsPlus.flareRoundEnd,ProstheticsPlus.qualityRoundEnd,"
            .. "ProstheticsPlus.researchRoundEnd,ProstheticsPlus.roundEnd",
        stop = "ProstheticsPlus.chestStop",
        patches = BATTERY_PATCHES .. CHEST_PATCHES .. "ProstheticsPlus.freeHands," .. MAGLOCK_PATCH
            .. "ProstheticsPlus.mountCanPut,"
            .. "ProstheticsPlus.mountContained,ProstheticsPlus.mountFindGuard,ProstheticsPlus.mountFindOrder,"
            .. "ProstheticsPlus.mountRemoved,ProstheticsPlus.mountSellable,"
            .. "ProstheticsPlus.mountSetModeAfter,ProstheticsPlus.mountSetModeBefore,ProstheticsPlus.picked,ProstheticsPlus.putItem"
            .. QUALITY_PATCHES .. QUALITY_USE .. ",ProstheticsPlus.takeItem",
        receives = "ProstheticsPlus.armCheck.do,ProstheticsPlus.armLight.set",
        commands = "pp_armquality,pp_research",
        client_commands = "pp_armquality,pp_research",
        wheel_active = nil,
        light_provider = nil,
    },
}

local tests = {}

-- LuaCs's settings API, with both settings at the values given.
local function settings_page(arm_in_front, skip_flashlight)
    SettingBase = { Boolean = "bool" }
    ContentPackageManager = { EnabledPackages = { All = nil } }
    setmetatable(ContentPackageManager.EnabledPackages, { __index = function()
        local done = false
        return function()
            if done then return nil end
            done = true
            return { Name = "Prosthetics Plus" }
        end
    end })
    local values = { ArmInFront = arm_in_front, SkipFlashlight = skip_flashlight, ArmWarnings = true,
        ArmCheckAlt = true }
    ConfigService = { TryGetConfig = function(_, _, name) return true, { Value = values[name] } end }
end
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

for _, mode in ipairs(MODES) do
    test("matrix: " .. mode.name, function()
        reset_world(mode)
        load_mod()
        local want = WANT[mode.name]
        for _, event in ipairs({ "think", "item.created", "roundStart", "roundEnd", "stop" }) do
            eq(event .. " hooks", names(world.hooks[event]), want[event])
        end
        eq("patches", names(world.patches), want.patches)
        eq("net messages received", names(world.receives), want.receives)
        eq("console commands", names(world.commands), want.commands)
        eq("client-request commands", names(world.client_commands), want.client_commands)
        check("no command added twice", (world.commands.pp_armquality or 1) == 1 and (world.commands.pp_research or 1) == 1)
        eq("the research step: where authoritative only", ProstheticsPlus.Research.enabled,
            (not (mode.client and mode.multiplayer)) or nil)
        check("its on line where authoritative only",
            logged("[ProstheticsPlus] research step on (v1.0.10)") == not (mode.client and mode.multiplayer))
        check("no research step off line", not logged("research step off"))
        check("no research command failure line", not logged("no pp_research command"))
        check("no type registered at load", not ProstheticsPlus.Research.types)
        eq("the flare launcher is on", ProstheticsPlus.Flare.enabled, true)
        check("its on line where authoritative only",
            logged("[ProstheticsPlus] flare launcher on") == not (mode.client and mode.multiplayer))
        check("no flare launcher off line", not logged("flare launcher off"))
        eq("the harness cap is on", ProstheticsPlus.Chest.enabled, true)
        check("its on line in every mode", logged("[ProstheticsPlus] chest cap on"))
        check("no chest cap off line", not logged("chest cap off"))
        eq("the mag-lock leg is on", ProstheticsPlus.MagLock.enabled, true)
        eq("it charges the cell where authoritative only", ProstheticsPlus.MagLock.authoritative,
            not (mode.client and mode.multiplayer))
        check("its on line in every mode", logged("[ProstheticsPlus] mag-lock leg on"))
        check("no mag-lock leg off line", not logged("mag-lock leg off"))
        eq("the leg battery: where authoritative only", ProstheticsPlus.LegBattery.enabled,
            not (mode.client and mode.multiplayer))
        check("its on line where authoritative only",
            logged("[ProstheticsPlus] leg battery on") == not (mode.client and mode.multiplayer))
        check("no leg battery off line", not logged("leg battery off"))
        check("no command failure line", not logged("no pp_armquality command"))
        eq("wheel", ArmWheel and ArmWheel.active, want.wheel_active)
        eq("the arm light's provider", ArmWheel and ArmWheel.light_providers.ProstheticsPlus ~= nil, want.light_provider)
        eq("the arm light is on", ProstheticsPlus.ArmLight.enabled, true)
        check("no arm light off line", not logged("arm light off"))
        eq("the arm in front: on a client only", ProstheticsPlus.ArmDepth.enabled, mode.client)
        check("its on line on a client only", logged("[ProstheticsPlus] arm depth on") == mode.client)
        check("no arm depth off line", not logged("arm depth off"))
        eq("one global table", type(ProstheticsPlus), "table")
        eq("one version", ProstheticsPlus.VERSION, "1.0.10")
        check("saw line", logged(mode.client and "[ProstheticsPlus] arm saw surgery on (v1.0.10)"
            or "[ProstheticsPlus] arm saw surgery is client-side"))
        eq("the arm check window: on a client only", ProstheticsPlus.ArmCheckUI.enabled, mode.client)
        check("its on line on a client only", logged("[ProstheticsPlus] arm check on") == mode.client)
        check("no arm check off line", not logged("arm check window off"))
        eq("the health key shortcut: on a client only", ProstheticsPlus.HealthKey.enabled, mode.client or nil)
        check("its line", logged(mode.client and "[ProstheticsPlus] health key shortcut on (v1.0.10)"
            or "[ProstheticsPlus] health key shortcut is client-side"))
        check("no health key shortcut off line", not logged("health key shortcut off"))
        check("auto hand line", logged("[ProstheticsPlus] auto hand on"))
        check("loaded line", logged(mode.client and mode.multiplayer
            and "[ProstheticsPlus] loaded (v1.0.10, multiplayer client)" or "[ProstheticsPlus] loaded (v1.0.10)"))
    end)
end

test("the upgrade step's think failing to register leaves the saw, the wheel and the arm light installed", function()
    reset_world(MODES[1])
    world.add_fails = "ProstheticsPlus.think"
    local ok, err = pcall(load_mod)
    check("the unwrapped Hook.Add raised", not ok and tostring(err):find("ProstheticsPlus.think refused", 1, true) ~= nil,
        tostring(err))
    local think = world.hooks.think or {}
    check("saw surgery installed", think["ProstheticsPlus.sawThink"] ~= nil)
    check("saw line", logged("[ProstheticsPlus] arm saw surgery on (v1.0.10)"))
    check("the wheel installed", think["ArmWheel.think"] ~= nil and ArmWheel ~= nil and ArmWheel.active == true)
    check("the arm light installed", think["ProstheticsPlus.armLightThink"] ~= nil
        and ProstheticsPlus.ArmLight.enabled == true and ArmWheel.light_providers.ProstheticsPlus ~= nil)
    check("no arm light off line", not logged("arm light off"))
end)

test("the settings page and the flashlight skip: on a client only", function()
    for _, mode in ipairs(MODES) do
        reset_world(mode)
        settings_page(false, true)
        load_mod()
        ConfigService, ContentPackageManager, SettingBase = nil, nil, nil
        local S = ProstheticsPlus.Settings
        eq(mode.name .. ": the page's value", S.get("ArmInFront"), not mode.client)
        eq(mode.name .. ": on line", logged("[ProstheticsPlus] settings page on"), mode.client)
        check(mode.name .. ": no off line", not logged("settings page unavailable") and not logged("skip flashlight unavailable"))
        eq(mode.name .. ": the wheel has the filter", ArmWheel and ArmWheel.cycle_filters.ProstheticsPlus,
            mode.client and S.skips or nil)
        reset_world(mode)
        load_mod()
        eq(mode.name .. ": no page, one line on a client", logged("settings page unavailable, using the defaults"), mode.client)
        eq(mode.name .. ": the arm in front stays on", ProstheticsPlus.ArmDepth.enabled, mode.client)
    end
end)

test("a Lua reload registers nothing twice", function()
    reset_world(MODES[1])
    load_mod()
    local before = names(world.hooks.think) .. "|" .. names(world.patches)
    load_mod()
    eq("same hooks and patches", names(world.hooks.think) .. "|" .. names(world.patches), before)
    eq("the command once", world.commands.pp_armquality, 1)
    eq("the research command once", world.commands.pp_research, 1)
end)

test("the research step loads after core and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local core = source:find('dofile(PAP.Path .. "/Lua/core.lua")', 1, true)
    local research = source:find('dofile(PAP.Path .. "/Lua/research.lua")', 1, true)
    local install = source:find("PAP.Research.install(is_mp_client ~= true)", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("research.lua after core.lua", core ~= nil and research ~= nil and research > core)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("the weapon mount is on in every mode, with one line and no off line", function()
    for _, mode in ipairs(MODES) do
        reset_world(mode)
        load_mod()
        eq(mode.name .. ": mount on", ProstheticsPlus.Mount.enabled, true)
        check(mode.name .. ": on line", logged("[ProstheticsPlus] weapon mount on"))
        check(mode.name .. ": no off line", not logged("mount off"))
    end
end)

test("the arm in front loads after core and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local core = source:find('dofile(PAP.Path .. "/Lua/core.lua")', 1, true)
    local depth = source:find('dofile(PAP.Path .. "/Lua/armdepth.lua")', 1, true)
    local install = source:find("PAP.ArmDepth.install(CLIENT == true)", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("armdepth.lua after core.lua", core ~= nil and depth ~= nil and depth > core)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("the mount loads after auto hand and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local hand = source:find('dofile(PAP.Path .. "/Lua/autohand.lua")', 1, true)
    local mount = source:find('dofile(PAP.Path .. "/Lua/mount.lua")', 1, true)
    local install = source:find("PAP.Mount.install(", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("mount.lua after autohand.lua", hand ~= nil and mount ~= nil and mount > hand)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("arm quality is on in every mode, with one line and no off line", function()
    for _, mode in ipairs(MODES) do
        reset_world(mode)
        load_mod()
        eq(mode.name .. ": arm quality on", ProstheticsPlus.Quality.enabled, true)
        eq(mode.name .. ": the shot cost only where authoritative", ProstheticsPlus.Quality.authoritative,
            not (mode.client and mode.multiplayer))
        check(mode.name .. ": on line", logged("[ProstheticsPlus] arm quality on"))
        check(mode.name .. ": no off line", not logged("arm quality off"))
        check(mode.name .. ": no unsettable value", not logged("cannot set"))
    end
end)

test("arm quality loads after the mount and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local mount = source:find('dofile(PAP.Path .. "/Lua/mount.lua")', 1, true)
    local quality = source:find('dofile(PAP.Path .. "/Lua/quality.lua")', 1, true)
    local install = source:find("PAP.Quality.install(is_mp_client ~= true)", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("quality.lua after mount.lua", mount ~= nil and quality ~= nil and quality > mount)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("the flare launcher loads after core and auto hand and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local hand = source:find('dofile(PAP.Path .. "/Lua/autohand.lua")', 1, true)
    local flare = source:find('dofile(PAP.Path .. "/Lua/flare.lua")', 1, true)
    local install = source:find("PAP.Flare.install(is_mp_client ~= true)", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("flare.lua after autohand.lua", hand ~= nil and flare ~= nil and flare > hand)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("the harness cap loads after core and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local core = source:find('dofile(PAP.Path .. "/Lua/core.lua")', 1, true)
    local chest = source:find('dofile(PAP.Path .. "/Lua/chest.lua")', 1, true)
    local install = source:find("PAP.Chest.install()", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("chest.lua after core.lua", core ~= nil and chest ~= nil and chest > core)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("the mag-lock leg loads after core and installs before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local core = source:find('dofile(PAP.Path .. "/Lua/core.lua")', 1, true)
    local maglock = source:find('dofile(PAP.Path .. "/Lua/maglock.lua")', 1, true)
    local install = source:find("PAP.MagLock.install(is_mp_client ~= true)", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("maglock.lua after core.lua", core ~= nil and maglock ~= nil and maglock > core)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("the health key shortcut loads after core and installs on a client before the multiplayer-client return", function()
    local source = assert(io.open(init_path, "r")):read("*a")
    local core = source:find('dofile(PAP.Path .. "/Lua/core.lua")', 1, true)
    local key = source:find('dofile(PAP.Path .. "/Lua/healthkey.lua")', 1, true)
    local install = source:find("PAP.HealthKey.install(CLIENT == true)", 1, true)
    local mp_return = source:find("if is_mp_client then", 1, true)
    check("healthkey.lua after core.lua", core ~= nil and key ~= nil and key > core)
    check("installed before the return", install ~= nil and mp_return ~= nil and install < mp_return)
end)

test("no old global or log prefix is left", function()
    reset_world(MODES[1])
    load_mod()
    eq("no UtilityArmPlus", rawget(_G, "UtilityArmPlus"), nil)
    eq("no MedicArm", rawget(_G, "MedicArm"), nil)
    eq("no ProstheticArmsPlus", rawget(_G, "ProstheticArmsPlus"), nil)
    for _, line in ipairs(world.logs) do
        check("prefix of: " .. line, line:find("[ProstheticsPlus] ", 1, true) == 1
            or line:find("[ArmWheel] ", 1, true) == 1)
    end
end)

for _, t in ipairs(tests) do
    current = t.name
    local ok, err = pcall(t.fn)
    print = real_print
    if not ok then
        failed = failed + 1
        real_print("ERROR [" .. current .. "] " .. tostring(err))
    end
end

return passed, failed

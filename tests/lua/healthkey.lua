-- Unit tests for the health key shortcut (Lua/healthkey.lua): one suite of tests/run_tests.lua, run on a plain Lua
-- interpreter from the repo root:
--   lua tests/run_tests.lua            (Lua 5.2+; written to 5.2 semantics like the mod)
-- Loads the real Lua/healthkey.lua (init.lua's wiring is tests/lua/bundle.lua's) against stub game globals with the
-- members it reads, by their names in the game's client source; any other member read raises, as MoonSharp's
-- "Cannot access field" does:
--   * A health window (CharacterHealth) has Character, UseHealthWindow, ProsthesisOverlayEnabled (the prostheses
--     box, CharacterHealth.cs:140), SetProsthesisInterfaceOpen(isOpen, flashTickBox) (:718-729) and
--     CanAccessProsthesisInterface(accessor) (:707-711).
--   * CharacterHealth.OpenHealthWindow (static, :143-175) is the game's setter: no change for the same window, a
--     refusal for a window whose UseHealthWindow is false or whose character has DisableHealthWindow (:154),
--     toggledThisFrame set (:165), the opened window's box unticked (:166), and on a close the selected character
--     deselected when it was that character's window (:169-174).
--   * A character has ID, AllowInput, DisableHealthWindow, CharacterHealth, and the game-side SelectedCharacter
--     and FocusedCharacter; Character.Controlled is the player.
--   * PlayerInput.KeyHit(InputType.Health) is the health key hit (PlayerInput.cs:426-428; KeyHit with anything
--     else raises), PlayerInput.IsShiftDown() either Shift key (:462-465); GUI.GUI.KeyboardDispatcher.Subscriber,
--     PauseMenuOpen, SettingsMenuOpen and Game.Paused are read as in game.
--   * frame() is one game update: unless paused, the net result of the game's health key handling in
--     Screen.Selected.Update (GameMain.cs:999): with a window open, the key closes it and deselects a selected
--     character (CharacterHealth.cs:851-854, shared Character.cs:3567-3570); with none, a focused character with a
--     usable window is selected and gets its window (Character.cs:3579-3597), else the controlled character's own
--     opens (:855-860); not while a text box has the keyboard, the character cannot act or the window was already
--     set this update (:848-849). Then UpdateHUD's drop of a window that is neither the controlled character's nor
--     the selected one's (:736-741) and its untick of a box the player may not access (:742-749), and
--     toggledThisFrame cleared (:926). Then the Lua think hooks (the CoroutineManager.Update postfix, GameMain.cs:
--     1044); then the draw, which records the window and its view.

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

-- Stub world ----------------------------------------------------------------------------------------

local world

local function new_character(id, name)
    -- SelectedCharacter and FocusedCharacter are the game's side only: the module never reads them.
    local state = { ID = id, name = name, AllowInput = true, DisableHealthWindow = false }
    local character = setmetatable({}, {
        __index = function(_, key)
            if key == "ID" or key == "AllowInput" or key == "DisableHealthWindow" or key == "CharacterHealth" then
                return state[key]
            end
            error("Cannot access field " .. tostring(key) .. " of Character", 0)
        end,
        __newindex = function(_, key)
            error("cannot set " .. tostring(key) .. " of Character", 0)
        end,
    })
    -- The window: its box (prosthesesTickBox.Selected) and who may see the prostheses view.
    local health = { box = false, use = true, accessible = {}, calls = {} }
    health.proxy = setmetatable({}, {
        __index = function(_, key)
            if key == "Character" then return character end
            if key == "UseHealthWindow" then return health.use end
            if key == "ProsthesisOverlayEnabled" then return health.box end
            if key == "SetProsthesisInterfaceOpen" then
                return function(is_open, flash)
                    health.calls[#health.calls + 1] = { open = is_open, flash = flash }
                    health.box = is_open
                end
            end
            if key == "CanAccessProsthesisInterface" then
                return function(accessor)
                    if accessor == nil then return false end
                    return health.accessible[accessor] ~= false
                end
            end
            error("Cannot access field " .. tostring(key) .. " of CharacterHealth", 0)
        end,
        __newindex = function(_, key)
            error("cannot set " .. tostring(key) .. " of CharacterHealth", 0)
        end,
    })
    state.CharacterHealth = health.proxy
    world.health_of[health.proxy] = health
    world.state_of[character] = state
    return character, health
end

local function state(character) return world.state_of[character] end

-- The game's OpenHealthWindow setter (CharacterHealth.cs:148-175).
local function set_window(value)
    local open = world.open
    if open == value then return end
    if value ~= nil then
        local h = world.health_of[value]
        if not h.use or state(value.Character).DisableHealthWindow then return end
    end
    world.open = value
    world.toggled = true
    world.sets = world.sets + 1
    if value ~= nil then world.health_of[value].box = false end
    local controlled = world.controlled
    if controlled == nil then return end
    local selected = state(controlled).SelectedCharacter
    if value == nil and selected ~= nil and selected.CharacterHealth == open then
        state(controlled).SelectedCharacter = nil
    end
end

local function install_stubs()
    world = { logs = {}, hooks = {}, health_of = {}, state_of = {}, open = nil, toggled = false, sets = 0,
        hit = false, shift = false, drawn = {} }
    CLIENT, SERVER = true, false
    Game = { IsMultiplayer = false, Paused = false }
    GUI = { GUI = { PauseMenuOpen = false, SettingsMenuOpen = false, KeyboardDispatcher = { Subscriber = nil } } }
    InputType = { Health = "Health", Grab = "Grab" }
    PlayerInput = {
        KeyHit = function(input)
            if input ~= "Health" then error("KeyHit read for " .. tostring(input), 0) end
            return world.hit
        end,
        IsShiftDown = function() return world.shift end,
    }
    Hook = {
        Add = function(event, name, fn)
            if world.add_fails then error("hook refused", 0) end
            world.hooks[event] = world.hooks[event] or {}
            world.hooks[event][name] = fn
        end,
    }
    CharacterHealth = setmetatable({}, {
        __index = function(_, key)
            if key == "OpenHealthWindow" then
                if world.read_fails then error("Cannot access field OpenHealthWindow", 0) end
                return world.open
            end
            error("Cannot access field " .. tostring(key) .. " of CharacterHealth", 0)
        end,
        __newindex = function(_, key, value)
            if key ~= "OpenHealthWindow" then error("cannot set " .. tostring(key), 0) end
            world.lua_sets = (world.lua_sets or 0) + 1
            set_window(value)
        end,
    })
    Character = setmetatable({}, {
        __index = function(_, key)
            if key == "Controlled" then return world.controlled end
            error("Cannot access field " .. tostring(key) .. " of Character (static)", 0)
        end,
    })
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
    world.player, world.player_health = new_character(1, "player")
    world.patient, world.patient_health = new_character(2, "patient")
    world.controlled = world.player
end

local function load_key(is_client)
    ProstheticsPlus = { Path = mod_dir, VERSION = "1.0.10" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    assert(loadfile(mod_dir .. "/Lua/healthkey.lua"))()
    ProstheticsPlus.HealthKey.install(is_client ~= false)
    return ProstheticsPlus.HealthKey
end

-- The net result of the game's health key handling in one update (see the header).
local function game_key()
    local controlled = world.controlled
    local s = state(controlled)
    local subscriber = GUI.GUI.KeyboardDispatcher.Subscriber
    if not world.hit or subscriber ~= nil or not s.AllowInput or world.toggled then return end
    if world.open ~= nil then
        s.SelectedCharacter = nil
        set_window(nil)
        return
    end
    local focused = s.FocusedCharacter
    if focused ~= nil and world.health_of[focused.CharacterHealth].use and not state(focused).DisableHealthWindow then
        s.SelectedCharacter = focused
        set_window(focused.CharacterHealth)
        return
    end
    set_window(controlled.CharacterHealth)
end

-- UpdateHUD's drop of a window that is neither the controlled character's nor the selected one's, and its untick of
-- a box the player may not access (CharacterHealth.cs:736-749).
local function update_hud()
    local controlled = world.controlled
    local selected = state(controlled).SelectedCharacter
    local open = world.open
    if open ~= nil and open ~= controlled.CharacterHealth and (selected == nil or open ~= selected.CharacterHealth) then
        world.open = nil
        return
    end
    for _, health in ipairs({ controlled.CharacterHealth, selected and selected.CharacterHealth }) do
        if not health.CanAccessProsthesisInterface(controlled) then world.health_of[health].box = false end
    end
end

-- One game update: the game's health key handling, the Lua think hooks, the draw.
local function frame(keys)
    keys = keys or {}
    world.hit, world.shift = keys.hit == true, keys.shift == true
    if not Game.Paused and world.controlled ~= nil then
        if world.pre_toggled then world.toggled = true end
        game_key()
        update_hud()
        world.toggled = false
    end
    for _, fn in pairs(world.hooks.think or {}) do fn(0.016) end
    local open = world.open
    local drawn = { window = open }
    if open ~= nil then drawn.prosthetics = world.health_of[open].box end
    world.drawn[#world.drawn + 1] = drawn
    world.hit, world.shift = false, false
end

local function shift_h() frame({ hit = true, shift = true }) end
local function plain_h() frame({ hit = true }) end

local function last_drawn() return world.drawn[#world.drawn] end

local function logged(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

-- A fresh world with the shortcut on, the player controlled and no window open; a few idle frames.
local function setup()
    install_stubs()
    local HK = load_key(true)
    frame()
    return HK
end

-- The player's own window open on the health view, as after a plain health key press.
local function own_open()
    plain_h()
    frame()
    eq("setup: own window open", world.open, world.player_health.proxy)
    eq("setup: on the health view", world.player_health.box, false)
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

-- Install ---------------------------------------------------------------------------------------------------

test("on a client: one think hook and one on line", function()
    local HK = setup()
    eq("enabled", HK.enabled, true)
    local names = {}
    for name in pairs(world.hooks.think or {}) do names[#names + 1] = name end
    eq("one think hook", table.concat(names, ","), "ProstheticsPlus.healthKeyThink")
    eq("on line", logged("[ProstheticsPlus] health key shortcut on (v1.0.10): Shift + the health key opens Augments"
        .. " and prostheses"), 1)
    eq("one log line", #world.logs, 1)
end)

test("on a dedicated server: no hook, one line", function()
    install_stubs()
    local HK = load_key(false)
    eq("not enabled", HK.enabled, nil)
    eq("no hook", world.hooks.think, nil)
    eq("client-side line", logged("[ProstheticsPlus] health key shortcut is client-side"), 1)
end)

test("a refused registration turns the feature off with one line", function()
    install_stubs()
    world.add_fails = true
    local HK = load_key(true)
    eq("off", HK.enabled, false)
    eq("off line", logged("[ProstheticsPlus] health key shortcut off: hook refused"), 1)
    eq("no on line", logged("shortcut on"), 0)
end)

test("a reload registers one hook", function()
    setup()
    load_key(true)
    local n = 0
    for _ in pairs(world.hooks.think) do n = n + 1 end
    eq("one think hook", n, 1)
end)

-- Opening ---------------------------------------------------------------------------------------------------

test("Shift + health key with no window open opens your own on Augments and prostheses", function()
    setup()
    shift_h()
    eq("own window open", world.open, world.player_health.proxy)
    eq("the prostheses view", world.player_health.box, true)
    eq("drawn so in the first frame", last_drawn().prosthetics, true)
    eq("without the flash", world.player_health.calls[1].flash, false)
    frame()
    eq("still open", world.open, world.player_health.proxy)
    eq("still the prostheses view", world.player_health.box, true)
end)

test("the plain health key works as the game has it", function()
    setup()
    plain_h()
    eq("own window open", world.open, world.player_health.proxy)
    eq("the health view", world.player_health.box, false)
    eq("nothing called", #world.player_health.calls, 0)
    frame()
    plain_h()
    eq("closed", world.open, nil)
    eq("Lua set nothing", world.lua_sets, nil)
end)

test("Shift without the health key does nothing", function()
    setup()
    frame({ shift = true })
    eq("no window", world.open, nil)
    own_open()
    frame({ shift = true })
    eq("still the health view", world.player_health.box, false)
    eq("nothing called", #world.player_health.calls, 0)
end)

test("a focused character's window the game opens shows the prostheses view when you may access it", function()
    setup()
    state(world.player).FocusedCharacter = world.patient
    shift_h()
    eq("the patient's window open", world.open, world.patient_health.proxy)
    eq("the prostheses view", world.patient_health.box, true)
    eq("your own untouched", #world.player_health.calls, 0)
end)

test("a window the game opens stays on the health view when the prostheses view is not accessible", function()
    setup()
    world.patient_health.accessible[world.player] = false
    state(world.player).FocusedCharacter = world.patient
    shift_h()
    eq("the patient's window open", world.open, world.patient_health.proxy)
    eq("the health view", world.patient_health.box, false)
    eq("nothing called", #world.patient_health.calls, 0)
end)

-- Flipping your own window --------------------------------------------------------------------------------------

test("Shift + health key flips your own open window between the two views without closing it", function()
    setup()
    own_open()
    local sets = world.sets
    shift_h()
    eq("still open", world.open, world.player_health.proxy)
    eq("the prostheses view", world.player_health.box, true)
    eq("never drawn closed", last_drawn().window, world.player_health.proxy)
    eq("drawn on the prostheses view", last_drawn().prosthetics, true)
    eq("the game closed it, Lua opened it again", world.sets - sets, 2)
    frame()
    shift_h()
    eq("open", world.open, world.player_health.proxy)
    eq("back on the health view", world.player_health.box, false)
    eq("drawn on the health view", last_drawn().prosthetics, false)
    frame()
    shift_h()
    eq("prostheses again", world.player_health.box, true)
    for i, drawn in ipairs(world.drawn) do
        if i > 2 then check("frame " .. i .. " drawn open", drawn.window == world.player_health.proxy) end
    end
end)

test("the plain health key still closes your own window on the prostheses view", function()
    setup()
    shift_h()
    frame()
    plain_h()
    eq("closed", world.open, nil)
    eq("drawn closed", last_drawn().window, nil)
end)

test("your own window still open after the hit (the game skipped it) is flipped in place", function()
    setup()
    own_open()
    world.pre_toggled = true
    local sets = world.sets
    shift_h()
    eq("open", world.open, world.player_health.proxy)
    eq("the prostheses view", world.player_health.box, true)
    eq("no window set", world.sets, sets)
end)

test("not when the prostheses view is not accessible: your own window closes as with the plain key", function()
    setup()
    own_open()
    world.player_health.accessible[world.player] = false
    shift_h()
    eq("closed", world.open, nil)
    eq("nothing called", #world.player_health.calls, 0)
    eq("Lua set nothing", world.lua_sets, nil)
end)

test("not when your health window is disabled: it closes and is not opened again", function()
    setup()
    own_open()
    state(world.player).DisableHealthWindow = true
    shift_h()
    eq("closed", world.open, nil)
    eq("nothing called", #world.player_health.calls, 0)
    eq("Lua set nothing", world.lua_sets, nil)
end)

test("not while a text box has the keyboard", function()
    setup()
    own_open()
    GUI.GUI.KeyboardDispatcher.Subscriber = {}
    shift_h()
    eq("open", world.open, world.player_health.proxy)
    eq("still the health view", world.player_health.box, false)
    eq("nothing called", #world.player_health.calls, 0)
    GUI.GUI.KeyboardDispatcher.Subscriber = nil
    frame()
    world.open = nil
    frame()
    GUI.GUI.KeyboardDispatcher.Subscriber = {}
    shift_h()
    eq("no window opened", world.open, nil)
end)

test("not while paused or with the pause or settings menu open", function()
    local blocks = {
        { "paused", function() Game.Paused = true end },
        { "pause menu", function() GUI.GUI.PauseMenuOpen = true end },
        { "settings menu", function() GUI.GUI.SettingsMenuOpen = true end },
    }
    for _, block in ipairs(blocks) do
        setup()
        own_open()
        world.pre_toggled = true
        block[2]()
        shift_h()
        eq(block[1] .. ": open", world.open, world.player_health.proxy)
        eq(block[1] .. ": still the health view", world.player_health.box, false)
        eq(block[1] .. ": nothing called", #world.player_health.calls, 0)
    end
end)

test("not while the character cannot act", function()
    setup()
    own_open()
    world.pre_toggled = true
    state(world.player).AllowInput = false
    shift_h()
    eq("still the health view", world.player_health.box, false)
    eq("nothing called", #world.player_health.calls, 0)
end)

test("nothing with no controlled character, and no error", function()
    local HK = setup()
    world.controlled = nil
    shift_h()
    frame()
    eq("still on", HK.enabled, true)
    eq("no off line", logged("off"), 0)
end)

-- Another character's window ------------------------------------------------------------------------------------

test("another character's window closes as with the plain key and is not opened again", function()
    setup()
    state(world.player).FocusedCharacter = world.patient
    plain_h()
    state(world.player).FocusedCharacter = nil
    frame()
    eq("setup: the patient's window open", world.open, world.patient_health.proxy)
    eq("setup: the patient selected", state(world.player).SelectedCharacter, world.patient)
    shift_h()
    eq("closed", world.open, nil)
    eq("the patient deselected, as the game does", state(world.player).SelectedCharacter, nil)
    eq("Lua set nothing", world.lua_sets, nil)
    eq("nothing called", #world.patient_health.calls, 0)
end)

-- Failures --------------------------------------------------------------------------------------------------

test("a throwing engine read turns the feature off with one line; the game's key keeps working", function()
    local HK = setup()
    world.read_fails = true
    shift_h()
    eq("off", HK.enabled, false)
    eq("off line", logged("[ProstheticsPlus] health key shortcut off: Cannot access field OpenHealthWindow"), 1)
    world.read_fails = false
    frame()
    shift_h()
    eq("still one off line", logged("health key shortcut off"), 1)
    frame()
    shift_h()
    eq("the game's toggle only", world.player_health.box, false)
    eq("Lua set nothing", world.lua_sets, nil)
end)

test("an unknown member read is an engine error: the module reads only the game's members", function()
    local HK = setup()
    own_open()
    shift_h()
    eq("no off line in a full flip", logged("off"), 0)
    eq("still on", HK.enabled, true)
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

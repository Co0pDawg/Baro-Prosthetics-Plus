-- Unit tests for the research step (Lua/research.lua): one suite of tests/run_tests.lua, run on a plain Lua
-- interpreter from the repo root:
--   lua tests/run_tests.lua            (Lua 5.2+; written to 5.2 semantics like the mod)
-- Loads the real Lua/research.lua (init.lua's wiring is tests/lua/bundle.lua's) against stub game globals with the
-- members it reads, by their names in the game and LuaCs source; any other member read raises, as MoonSharp's
-- "Cannot access field" does:
--   * Game.GameSession has Campaign, EventManager and HasUnlockedRecipe(character, identifier) (GameSession.cs:
--     1785-1789). EventManager has TryTriggerEvent(id, tag, package) only (EventManager.cs:360-372): it records the
--     call and returns whether the event is loaded, or raises when told to.
--   * LuaUserData is the sandboxed service LuaCs gives when C# scripting is off: RegisterType refuses every type
--     that is not Barotrauma.* (SafeLuaUserDataService.cs:74-106), so a HomeAndHarbor type raises. CreateStatic
--     gives the Identifier constructor (an Identifier object, not a string; "" is the empty one) or the EventSet
--     static (GetEventPrefab(identifier)).
--   * Character has Controlled only: the step reads no character list (the event waits for the player itself).
--   * Game.AddCommand, RemoveCommand and AssignOnClientRequestExecute record the command; Game.Server
--     .SendConsoleMessage records a reply to a client.
-- What a stub cannot prove (the event running, CheckTechnologyAction reading the research, the recipe reaching
-- the clients) is the pp_research command's and TESTING.md's to check in game.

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

local EVENT = "prostheticsplus_research"
local world

local function strict(name, members)
    return setmetatable({}, {
        __index = function(_, key)
            local value = members[key]
            if value == nil then error("Cannot access field " .. tostring(key) .. " of " .. name, 0) end
            return value
        end,
        __newindex = function(_, key) error("cannot set " .. tostring(key) .. " of " .. name, 0) end,
    })
end

local IDENTIFIER = {}

local function identifier(value)
    return setmetatable({ value = value }, { __index = function(t, key)
        if key == "kind" then return IDENTIFIER end
        error("Cannot access field " .. tostring(key) .. " of Identifier (" .. tostring(rawget(t, "value")) .. ")", 0)
    end })
end

local function value_of(id)
    if type(id) ~= "table" or id.kind ~= IDENTIFIER then error("not an Identifier: " .. tostring(id), 0) end
    return rawget(id, "value")
end

-- A character: the step reads none of its members, so any read raises.
local function character()
    return strict("Character", {})
end

local function new_session(with_campaign)
    local event_manager = strict("EventManager", {
        TryTriggerEvent = function(id, tag, package)
            world.triggers[#world.triggers + 1] = { id = value_of(id), tag = value_of(tag), package = package }
            if world.trigger_fails then error("TryTriggerEvent failed", 0) end
            return world.event_loaded
        end,
    })
    local members = {
        EventManager = event_manager,
        HasUnlockedRecipe = function(who, id)
            world.has_reads[#world.has_reads + 1] = { who = who, id = value_of(id) }
            return world.unlocked[value_of(id)] == true
        end,
    }
    -- A session outside a campaign: Campaign is nil, not an error (GameSession.Campaign).
    return setmetatable({}, {
        __index = function(_, key)
            if key == "Campaign" then return with_campaign and world.campaign or nil end
            local value = members[key]
            if value == nil then error("Cannot access field " .. tostring(key) .. " of GameSession", 0) end
            return value
        end,
    })
end

local function install_stubs()
    world = {
        logs = {}, hooks = {}, commands = {}, client_commands = {}, replies = {}, registered = {}, statics = {},
        triggers = {}, unlocked = {}, has_reads = {},
        event_loaded = true, campaign = { name = "campaign" },
    }
    CLIENT, SERVER = true, false
    Game = {
        IsMultiplayer = false, RoundStarted = false,
        AddCommand = function(name, help, fn)
            if world.command_fails then error("command refused", 0) end
            check("command help is text", type(help) == "string")
            world.commands[name] = (world.commands[name] or 0) + 1
            world.command_fn = fn
            world.command_help = help
        end,
        RemoveCommand = function(name) world.commands[name] = nil end,
        AssignOnClientRequestExecute = function(name, fn)
            assert(SERVER, "AssignOnClientRequestExecute is server-only in LuaCs")
            world.client_commands[name] = fn
        end,
        Server = { SendConsoleMessage = function(text, client) world.replies[#world.replies + 1] = { text, client } end },
    }
    Game.GameSession = new_session(true)
    Hook = {
        Add = function(event, name, fn)
            if world.add_fails then error("hook refused", 0) end
            world.hooks[event] = world.hooks[event] or {}
            world.hooks[event][name] = fn
        end,
    }
    LuaUserData = {
        -- The sandbox: only Barotrauma.* types can be registered (SafeLuaUserDataService.cs:74-106, 135-147).
        RegisterType = function(name)
            if type(name) ~= "string" or name:sub(1, #"Barotrauma.") ~= "Barotrauma." then
                error("Type " .. tostring(name) .. " can't be registered", 0)
            end
            world.registered[#world.registered + 1] = name
            return { descriptor = name }
        end,
        CreateStatic = function(name, callable)
            world.statics[#world.statics + 1] = name
            if name == "Barotrauma.Identifier" then
                check("the Identifier static is callable", callable == true)
                return setmetatable({}, { __call = function(_, value) return identifier(value) end })
            end
            if name == "Barotrauma.EventSet" then
                return strict("EventSet (static)", {
                    GetEventPrefab = function(id)
                        if world.lookup_fails then error("GetEventPrefab failed", 0) end
                        if value_of(id) == EVENT and world.event_loaded then return { prefab = EVENT } end
                        return nil
                    end,
                })
            end
            error("CreateStatic of " .. tostring(name), 0)
        end,
    }
    world.player = character()
    Character = setmetatable({}, {
        __index = function(_, key)
            if key == "Controlled" then return world.player end
            error("Cannot access field " .. tostring(key) .. " of Character (static)", 0)
        end,
    })
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

local function load_research(authoritative)
    ProstheticsPlus = { Path = mod_dir, VERSION = "1.0.10" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    -- core.lua's list reader (UAP.to_array): the stub lists are tables already.
    function ProstheticsPlus.to_array(list) return list end
    assert(loadfile(mod_dir .. "/Lua/research.lua"))()
    ProstheticsPlus.Research.install(authoritative ~= false)
    return ProstheticsPlus.Research
end

local function logged(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

local function hook(event, name)
    return (world.hooks[event] or {})[name]
end

-- `seconds` of think in frames of `step` seconds; the hook must not raise.
local function think(seconds, step)
    local fn = hook("think", "ProstheticsPlus.researchThink")
    step = step or 0.25
    local t = 0
    while t < seconds do
        local ok, err = pcall(fn, step)
        check("think does not raise", ok, tostring(err))
        t = t + step
    end
end

-- Runs the round start hook (it must not raise), then `seconds` of think.
local function round(seconds, step)
    local ok, err = pcall(hook("roundStart", "ProstheticsPlus.researchRoundStart"))
    check("round start does not raise", ok, tostring(err))
    think(seconds or 0, step)
end

local function round_end()
    hook("roundEnd", "ProstheticsPlus.researchRoundEnd")()
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

local function setup(authoritative)
    install_stubs()
    return load_research(authoritative)
end

-- Tests ---------------------------------------------------------------------------------------------

test("the sandbox stub refuses HomeAndHarbor types, as LuaCs does with C# scripting off", function()
    install_stubs()
    local ok, err = pcall(LuaUserData.RegisterType, "HomeAndHarbor.ResearchManager")
    check("refused", not ok)
    eq("the message", err, "Type HomeAndHarbor.ResearchManager can't be registered")
    check("a Barotrauma type is allowed", pcall(LuaUserData.RegisterType, "Barotrauma.Identifier"))
end)

test("install registers its hooks and the command, one on line, and reaches no type yet", function()
    local R = setup()
    eq("on", R.enabled, true)
    check("think hook", hook("think", "ProstheticsPlus.researchThink") ~= nil)
    check("round start hook", hook("roundStart", "ProstheticsPlus.researchRoundStart") ~= nil)
    check("round end hook", hook("roundEnd", "ProstheticsPlus.researchRoundEnd") ~= nil)
    eq("the command", world.commands.pp_research, 1)
    check("the help says Lua cannot see the research",
        world.command_help:find("Lua cannot see the researches themselves", 1, true) ~= nil)
    eq("no client-request handler in single player", world.client_commands.pp_research, nil)
    eq("on line", logged("[ProstheticsPlus] research step on (v1.0.10)"), 1)
    eq("the on line names the event", logged("through the event " .. EVENT), 1)
    eq("not armed before a round", R.armed, false)
    eq("no type reached at load", #world.statics, 0)
    eq("no off line", logged("off"), 0)
end)

test("a multiplayer client registers nothing", function()
    local R = setup(false)
    eq("not on", R.enabled, nil)
    eq("no hooks", next(world.hooks), nil)
    eq("no command", next(world.commands), nil)
    eq("no line", #world.logs, 0)
end)

test("started from think, not from round start, once a round, by id with an empty tag", function()
    local R = setup()
    round(0)
    eq("round start starts nothing", #world.triggers, 0)
    eq("armed", R.armed, true)
    think(0.25)
    eq("started on the first think", #world.triggers, 1)
    local call = world.triggers[1] or {}
    eq("by id", call.id, EVENT)
    eq("the tag is the empty Identifier", call.tag, "")
    eq("no package", call.package, nil)
    think(90)
    eq("once a round, however long it runs", #world.triggers, 1)
    eq("disarmed", R.armed, false)
    eq("started", R.started, true)
    eq("one started line", logged("research step: started the research check (" .. EVENT .. ")"), 1)
    eq("nothing registered (the sandbox refuses the DLC's types)", #world.registered, 0)
    for _, name in ipairs(world.statics) do
        check("only Barotrauma statics", name:sub(1, #"Barotrauma.") == "Barotrauma.", name)
    end
    eq("no off line", logged("off"), 0)
end)

test("again next round: one start per round, the started line once", function()
    local R = setup()
    round(3)
    round_end()
    eq("round end clears started", R.started, false)
    round(3)
    round_end()
    round(3)
    eq("three rounds, three starts", #world.triggers, 3)
    eq("one started line", logged("started the research check"), 1)
end)

test("round end disarms the step", function()
    local R = setup()
    round(0)
    round_end()
    eq("not armed", R.armed, false)
    think(5)
    eq("nothing started after round end", #world.triggers, 0)
    eq("not started", R.started, false)
end)

test("a Lua reload mid-round starts the event from the next think, and adds nothing twice", function()
    install_stubs()
    Game.RoundStarted = true
    local R = load_research()
    eq("armed at load", R.armed, true)
    eq("nothing started at load itself", #world.triggers, 0)
    think(0.25)
    eq("started on the first think", #world.triggers, 1)
    R = load_research()
    eq("armed again after the reload", R.armed, true)
    think(1)
    eq("started again (harmless: UnlockRecipe is a set add)", #world.triggers, 2)
    eq("the command once", world.commands.pp_research, 1)
    local n = 0
    for _ in pairs(world.hooks.think) do n = n + 1 end
    eq("one think hook", n, 1)
end)

test("no game session, or no campaign: nothing is started or reached that round", function()
    local R = setup()
    Game.GameSession = nil
    round(5)
    eq("no session: nothing started", #world.triggers, 0)
    eq("no session: no type reached", #world.statics, 0)
    eq("no session: disarmed", R.armed, false)
    eq("no session: not started", R.started, false)
    Game.GameSession = new_session(false)
    round(5)
    eq("no campaign: nothing started", #world.triggers, 0)
    eq("no campaign: no type reached", #world.statics, 0)
    eq("no line", logged("research step:"), 0)
    eq("no off line", logged("off"), 0)
    Game.GameSession = new_session(true)
    round(1)
    eq("a campaign round starts it", #world.triggers, 1)
end)

test("the event missing (TryTriggerEvent false): one off line, the step off, nothing raised", function()
    local R = setup()
    world.event_loaded = false
    round(5)
    eq("one try", #world.triggers, 1)
    eq("off line", logged("[ProstheticsPlus] research step off: the event " .. EVENT .. " could not be started"), 1)
    eq("off", R.enabled, false)
    round_end()
    round(5)
    eq("no further try", #world.triggers, 1)
    eq("still one off line", logged("research step off"), 1)
    eq("the command says so", R.report(world.player), "pp_research: the research step is off")
end)

test("TryTriggerEvent raising turns the step off once, without raising", function()
    local R = setup()
    world.trigger_fails = true
    round(5)
    eq("off line", logged("research step off: TryTriggerEvent failed"), 1)
    eq("off", R.enabled, false)
    eq("one try", #world.triggers, 1)
end)

test("a type that cannot be reached turns the step off once, without raising", function()
    local R = setup()
    LuaUserData.CreateStatic = function() error("static missing", 0) end
    round(5)
    eq("off line", logged("research step off: static missing"), 1)
    eq("off", R.enabled, false)
    eq("nothing started", #world.triggers, 0)
end)

test("a hook that cannot be added turns the step off without raising", function()
    install_stubs()
    world.add_fails = true
    local ok, err = pcall(load_research)
    check("install does not raise", ok, tostring(err))
    eq("off line", logged("research step off: hook refused"), 1)
    eq("no command", world.commands.pp_research, nil)
end)

test("a command that cannot be added leaves the step on", function()
    install_stubs()
    world.command_fails = true
    local R = load_research()
    eq("on", R.enabled, true)
    eq("one line", logged("research step: no pp_research command (command refused)"), 1)
    eq("no off line", logged("off"), 0)
end)

test("pp_research reports each state and starts nothing", function()
    local R = setup()
    local tail = " (Lua cannot see the researches themselves)"
    local none = "Subdermal Regenerator no, Subdermal Immuno-Enhancer no, Medic Arm no, Security Arm no"
    world.command_fn({})
    eq("before a round", world.logs[#world.logs], "[ProstheticsPlus] pp_research: event loaded: yes; this round:"
        .. " not started; recipes unlocked: " .. none .. tail)
    eq("asked four times", #world.has_reads, 4)
    eq("asked for the player", (world.has_reads[1] or {}).who, world.player)
    local asked = {}
    for _, read in ipairs(world.has_reads) do asked[#asked + 1] = read.id end
    eq("asked for each recipe", table.concat(asked, ","),
        "chestimplant_regenerator,chestimplant_immunoenhancer,medicarmprosthetic,securityarmprosthetic")
    round(0)
    eq("armed, before the think", R.report(world.player), "pp_research: event loaded: yes; this round: not started;"
        .. " recipes unlocked: " .. none .. tail)
    think(1)
    world.unlocked.chestimplant_regenerator = true
    world.unlocked.securityarmprosthetic = true
    local some = "Subdermal Regenerator yes, Subdermal Immuno-Enhancer no, Medic Arm no, Security Arm yes"
    eq("started", R.report(world.player), "pp_research: event loaded: yes; this round: started;"
        .. " recipes unlocked: " .. some .. tail)
    eq("no character", R.report(nil), "pp_research: event loaded: yes; this round: started; recipes unlocked:"
        .. " Subdermal Regenerator unknown, Subdermal Immuno-Enhancer unknown, Medic Arm unknown, Security Arm unknown"
        .. tail)
    local starts = #world.triggers
    round_end()
    world.event_loaded = false
    eq("not loaded", R.report(world.player), "pp_research: event loaded: no; this round: not started;"
        .. " recipes unlocked: " .. some .. tail)
    Game.GameSession = new_session(false)
    eq("no campaign", R.report(world.player), "pp_research: not in a campaign; nothing unlocks these recipes here")
    Game.GameSession = new_session(true)
    world.lookup_fails = true
    local reply = R.report(world.player)
    check("a failure is a reply", reply:find("pp_research: failed: GetEventPrefab failed", 1, true) == 1, reply)
    eq("the command leaves the step on", R.enabled, true)
    eq("the command starts nothing", #world.triggers, starts)
end)

test("on a server: a client's request gets the reply for its character", function()
    install_stubs()
    CLIENT, SERVER = false, true
    Game.IsMultiplayer = true
    load_research()
    local handler = world.client_commands.pp_research
    check("client-request handler", handler ~= nil)
    local who = character()
    local client = { Character = who }
    handler(client, {}, {})
    eq("one reply", #world.replies, 1)
    eq("to that client", (world.replies[1] or {})[2], client)
    check("its text", ((world.replies[1] or {})[1] or ""):find("recipes unlocked: Subdermal Regenerator no", 1, true) ~= nil)
    eq("for its character", (world.has_reads[1] or {}).who, who)
    eq("nothing started", #world.triggers, 0)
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

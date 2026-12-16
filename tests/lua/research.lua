-- Unit tests for the research step (Lua/research.lua): one suite of tests/run_tests.lua, run on a plain Lua
-- interpreter from the repo root:
--   lua tests/run_tests.lua            (Lua 5.2+; written to 5.2 semantics like the mod)
-- Loads the real Lua/research.lua (init.lua's wiring is tests/lua/bundle.lua's) against stub game globals with the
-- members it reads, by their names in the game and DLC source; any other member read raises, as MoonSharp's
-- "Cannot access field" does, so a call to the research's own Unlock or OnFinished would fail the step:
--   * Game.GameSession has Campaign, UnlockRecipe(team, identifier, showNotifications) (GameSession.cs:1757-1775,
--     recorded, a set add) and HasUnlockedRecipe(character, identifier) (reads that set).
--   * LuaUserData.RegisterType(name) raises for a type world.missing names (no DLC), CreateStatic(name, callable)
--     gives the DLC manager's static (TryGetResearchManagerForCampaign(campaign) returns (found, manager), as
--     MoonSharp returns an out parameter) or the Identifier constructor (an Identifier object, not a string);
--     CreateEnumTable gives the team enum.
--   * A manager has IsFinished(identifier) only; it raises unless given an Identifier object.
--   * Game.AddCommand, RemoveCommand and AssignOnClientRequestExecute record the command; Game.Server
--     .SendConsoleMessage records a reply to a client.
-- What a stub cannot prove (the DLC type name, the out parameter's shape, the Identifier overload chosen, the
-- recipe reaching the clients) is the pp_research command's and TESTING.md's to check in game.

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

local function new_manager()
    return strict("ResearchManager", {
        IsFinished = function(id)
            local name = value_of(id)
            world.finished_reads[#world.finished_reads + 1] = name
            if world.finished_fails then error("IsFinished failed", 0) end
            return world.finished[name] == true
        end,
    })
end

local function new_session(with_campaign)
    local members = {
        UnlockRecipe = function(team, id, notify)
            if world.unlock_fails then error("UnlockRecipe failed", 0) end
            world.unlocks[#world.unlocks + 1] = { team = team, id = value_of(id), notify = notify }
            world.unlocked[value_of(id)] = true
        end,
        HasUnlockedRecipe = function(character, id)
            world.has_reads[#world.has_reads + 1] = character
            return world.unlocked[value_of(id)] == true
        end,
    }
    if with_campaign then members.Campaign = world.campaign end
    -- A session outside a campaign: Campaign is nil, not an error (GameSession.Campaign).
    return setmetatable({}, {
        __index = function(_, key)
            if key == "Campaign" then return members.Campaign end
            local value = members[key]
            if value == nil then error("Cannot access field " .. tostring(key) .. " of GameSession", 0) end
            return value
        end,
    })
end

local function install_stubs()
    world = {
        logs = {}, hooks = {}, commands = {}, client_commands = {}, replies = {}, registered = {},
        missing = {}, unlocks = {}, unlocked = {}, finished = {}, finished_reads = {}, has_reads = {},
        tries = 0, found_after = 0, campaign = { name = "campaign" },
    }
    world.manager = new_manager()
    CLIENT, SERVER = true, false
    Game = {
        IsMultiplayer = false, RoundStarted = false,
        AddCommand = function(name, help, fn)
            if world.command_fails then error("command refused", 0) end
            check("command help is text", type(help) == "string")
            world.commands[name] = (world.commands[name] or 0) + 1
            world.command_fn = fn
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
        RegisterType = function(name)
            if world.missing[name] then error("type " .. name .. " not found", 0) end
            world.registered[#world.registered + 1] = name
            return { descriptor = name }
        end,
        CreateStatic = function(name, callable)
            if name == "HomeAndHarbor.ResearchManager" then
                return strict("ResearchManager (static)", {
                    TryGetResearchManagerForCampaign = function(campaign)
                        world.tries = world.tries + 1
                        check("the campaign is passed", campaign == world.campaign)
                        if world.tries <= world.found_after or world.manager == nil then return false, nil end
                        return true, world.manager
                    end,
                })
            end
            if name == "Barotrauma.Identifier" then
                check("the Identifier static is callable", callable == true)
                return setmetatable({}, { __call = function(_, value) return identifier(value) end })
            end
            error("CreateStatic of " .. tostring(name), 0)
        end,
        CreateEnumTable = function(name)
            if name ~= "Barotrauma.CharacterTeamType" then error("CreateEnumTable of " .. tostring(name), 0) end
            return { None = "None", Team1 = "Team1", Team2 = "Team2", FriendlyNPC = "FriendlyNPC" }
        end,
    }
    world.player = { name = "player" }
    Character = setmetatable({}, {
        __index = function(_, key)
            if key == "Controlled" then return world.player end
            error("Cannot access field " .. tostring(key) .. " of Character (static)", 0)
        end,
    })
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

local function load_research(authoritative)
    ProstheticsPlus = { Path = mod_dir, VERSION = "1.0.6" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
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

-- Runs the round start hook, then `seconds` of think in frames of `step` seconds; the hooks must not raise.
local function round(seconds, step)
    local start = hook("roundStart", "ProstheticsPlus.researchRoundStart")
    local ok, err = pcall(start)
    check("round start does not raise", ok, tostring(err))
    local think = hook("think", "ProstheticsPlus.researchThink")
    step = step or 0.25
    local t = 0
    while t < (seconds or 0) do
        ok, err = pcall(think, step)
        check("think does not raise", ok, tostring(err))
        t = t + step
    end
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

local function setup(authoritative)
    install_stubs()
    return load_research(authoritative)
end

-- Tests ---------------------------------------------------------------------------------------------

test("install registers its hooks and the command, one on line, and no type yet", function()
    local R = setup()
    eq("on", R.enabled, true)
    check("think hook", hook("think", "ProstheticsPlus.researchThink") ~= nil)
    check("round start hook", hook("roundStart", "ProstheticsPlus.researchRoundStart") ~= nil)
    check("round end hook", hook("roundEnd", "ProstheticsPlus.researchRoundEnd") ~= nil)
    eq("the command", world.commands.pp_research, 1)
    eq("no client-request handler in single player", world.client_commands.pp_research, nil)
    eq("on line", logged("[ProstheticsPlus] research step on (v1.0.6)"), 1)
    eq("no type registered at load", #world.registered, 0)
    eq("no off line", logged("off"), 0)
end)

test("a multiplayer client registers nothing", function()
    local R = setup(false)
    eq("not on", R.enabled, nil)
    eq("no hooks", next(world.hooks), nil)
    eq("no command", next(world.commands), nil)
    eq("no line", #world.logs, 0)
end)

test("finished: the recipe is unlocked once for Team1, with notifications, through UnlockRecipe only", function()
    local R = setup()
    world.finished.sterilefacilities = true
    round(10)
    eq("one unlock", #world.unlocks, 1)
    local unlock = world.unlocks[1] or {}
    eq("team", unlock.team, "Team1")
    eq("recipe", unlock.id, "chestimplant_regenerator")
    eq("notifications", unlock.notify, true)
    eq("IsFinished asked for the research by Identifier", world.finished_reads[1], "sterilefacilities")
    eq("one attempt", world.tries, 1)
    eq("nothing pending", R.pending, 0)
    eq("one unlock line", logged("research step: Sterile Facilities is finished"), 1)
    eq("no off line", logged("off"), 0)
    local types = table.concat(world.registered, ",")
    eq("the DLC type and Identifier registered", types, "HomeAndHarbor.ResearchManager,Barotrauma.Identifier")
end)

test("a second round calls UnlockRecipe again (a set add) but logs the line once", function()
    setup()
    world.finished.sterilefacilities = true
    round(2)
    round(2)
    eq("two calls", #world.unlocks, 2)
    eq("one line", logged("research step: Sterile Facilities is finished"), 1)
end)

test("unfinished: bounded retries, then it stops; nothing unlocked", function()
    local R = setup()
    round(20)
    eq("no unlock", #world.unlocks, 0)
    eq("RETRIES attempts", world.tries, R.RETRIES)
    eq("five attempts", R.RETRIES, 5)
    eq("nothing pending", R.pending, 0)
    eq("still on", R.enabled, true)
    eq("no off line", logged("off"), 0)
end)

test("the retries are spaced a second apart", function()
    setup()
    round(0)
    eq("one attempt at round start", world.tries, 1)
    local think = hook("think", "ProstheticsPlus.researchThink")
    think(0.5)
    eq("not yet", world.tries, 1)
    think(0.5)
    eq("the second a second later", world.tries, 2)
end)

test("a manager found late, the research finished: unlocked on that attempt", function()
    setup()
    world.found_after = 2
    world.finished.sterilefacilities = true
    round(10)
    eq("three attempts", world.tries, 3)
    eq("one unlock", #world.unlocks, 1)
end)

test("the research finished during the retries: unlocked then", function()
    setup()
    round(0)
    world.finished.sterilefacilities = true
    hook("think", "ProstheticsPlus.researchThink")(1)
    eq("one unlock", #world.unlocks, 1)
end)

test("no game session, or no campaign: nothing is called, registered or retried", function()
    local R = setup()
    Game.GameSession = nil
    round(10)
    eq("no session: no try", world.tries, 0)
    eq("no session: nothing registered", #world.registered, 0)
    eq("no session: nothing pending", R.pending, 0)
    Game.GameSession = new_session(false)
    round(10)
    eq("no campaign: no try", world.tries, 0)
    eq("no campaign: nothing registered", #world.registered, 0)
    eq("no unlock", #world.unlocks, 0)
    eq("no line", logged("research step:"), 0)
    eq("no off line", logged("off"), 0)
end)

test("the DLC type missing: one off line, the step off, nothing raised", function()
    local R = setup()
    world.missing["HomeAndHarbor.ResearchManager"] = true
    world.finished.sterilefacilities = true
    round(10)
    eq("off line", logged("[ProstheticsPlus] research step off: type HomeAndHarbor.ResearchManager not found"), 1)
    eq("off", R.enabled, false)
    round(10)
    eq("still one off line", logged("research step off"), 1)
    eq("no unlock", #world.unlocks, 0)
    eq("the command says so", R.report(world.player), "pp_research: the research step is off")
end)

test("an engine failure in IsFinished or UnlockRecipe turns the step off once, without raising", function()
    local R = setup()
    world.finished.sterilefacilities = true
    world.finished_fails = true
    round(5)
    eq("off line", logged("research step off: IsFinished failed"), 1)
    eq("off", R.enabled, false)
    R = setup()
    world.finished.sterilefacilities = true
    world.unlock_fails = true
    round(5)
    eq("off line", logged("research step off: UnlockRecipe failed"), 1)
    eq("off again", R.enabled, false)
    eq("one try", world.tries, 1)
end)

test("round end stops the retries", function()
    local R = setup()
    round(0)
    hook("roundEnd", "ProstheticsPlus.researchRoundEnd")()
    eq("nothing pending", R.pending, 0)
    hook("think", "ProstheticsPlus.researchThink")(5)
    eq("no further try", world.tries, 1)
end)

test("a Lua reload mid-round runs the step at load, and adds nothing twice", function()
    install_stubs()
    Game.RoundStarted = true
    world.finished.sterilefacilities = true
    load_research()
    eq("unlocked at load", #world.unlocks, 1)
    load_research()
    eq("the command once", world.commands.pp_research, 1)
    local n = 0
    for _ in pairs(world.hooks.think) do n = n + 1 end
    eq("one think hook", n, 1)
    eq("the line once per load", logged("research step: Sterile Facilities is finished"), 2)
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

test("pp_research reports and changes nothing", function()
    local R = setup()
    world.finished.sterilefacilities = true
    world.command_fn({})
    eq("report", world.logs[#world.logs], "[ProstheticsPlus] pp_research: research manager found: yes; Sterile"
        .. " Facilities finished: yes; Subdermal Regenerator recipe unlocked: no")
    eq("no unlock", #world.unlocks, 0)
    eq("asked for the player", world.has_reads[1], world.player)
    round(0)
    world.command_fn({})
    check("unlocked: yes", world.logs[#world.logs]:find("recipe unlocked: yes", 1, true) ~= nil, world.logs[#world.logs])
    world.manager = nil
    eq("no manager", R.report(nil), "pp_research: research manager found: no; Sterile Facilities finished: unknown;"
        .. " Subdermal Regenerator recipe unlocked: unknown")
    Game.GameSession = new_session(false)
    eq("no campaign", R.report(world.player), "pp_research: not in a campaign; nothing unlocks the Regenerator here")
    world.finished_fails = true
    Game.GameSession = new_session(true)
    world.manager = new_manager()
    local reply = R.report(world.player)
    check("a failure is a reply", reply:find("pp_research: failed: IsFinished failed", 1, true) == 1, reply)
    eq("the command leaves the step on", R.enabled, true)
end)

test("on a server: a client's request gets the reply for its character", function()
    install_stubs()
    CLIENT, SERVER = false, true
    Game.IsMultiplayer = true
    load_research()
    local handler = world.client_commands.pp_research
    check("client-request handler", handler ~= nil)
    local client = { Character = world.player }
    handler(client, {}, {})
    eq("one reply", #world.replies, 1)
    eq("to that client", (world.replies[1] or {})[2], client)
    check("its text", ((world.replies[1] or {})[1] or ""):find("recipe unlocked: no", 1, true) ~= nil)
    eq("no unlock", #world.unlocks, 0)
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

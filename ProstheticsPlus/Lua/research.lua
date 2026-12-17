-- Prosthetics Plus research step (1.0.6): a campaign that finished one of three Home & Harbor researches before
-- this version learns the recipes 1.0.6 put behind it. Loaded by Lua/Autorun/init.lua; its state is
-- ProstheticsPlus.Research. Where the game is authoritative only (single player, a server process).
-- Read from the source, not run in game.
--
-- Why: 1.0.6 gates four recipes (requiresrecipe) behind DLC researches with recipe unlocks of its own
-- (Research/recipeunlocks.xml): Sterile Facilities the Subdermal Regenerator and the Subdermal Immuno-Enhancer
-- (Items/chest.xml), Cybernetic Enhancement the Medic Arm (Items/medicarm.xml), Combat Cybernetics the Security Arm
-- (Items/securityarm.xml). The DLC unlocks a technology's recipes once, when the research finishes, so a campaign
-- that finished one earlier never gets these. Without LuaCs such a campaign cannot craft them and must buy them
-- (the Descendant medical and armory merchants sell them); outside a campaign nothing unlocks them.
--
-- How: Lua cannot reach the DLC's research. With C# scripting off (the LuaCs default) LuaUserData is the sandboxed
-- service, which registers only Barotrauma.* types (SafeLuaUserDataService.cs:74-106), so no HomeAndHarbor type is
-- named here. Instead the step starts the mod's scripted event prostheticsplus_research (Events/research.xml): it
-- waits for a Team1 player, then asks the DLC's CheckTechnologyAction about each of the three researches in turn
-- and, for each one finished, a StatusEffect unlocks its recipes for that player's team.
--
-- Engine facts it relies on (Barotrauma 1.15.40.0, LuaCs and the Home & Harbor plugin source):
--   * EventManager.TryTriggerEvent(Identifier id, Identifier tag, ContentPackage callingPackage = null) finds the
--     prefab by id (the tag only when the id is empty) and queues an instance; it returns false when there is no
--     such event or no instance (EventManager.cs:360-372, EventPrefab.cs:199-227). EventManager.Update starts one
--     queued event a frame (EventManager.cs:1029-1032) and EndRound clears them (EventManager.cs:503-508). The
--     package argument is only for error messages; nil is passed.
--   * The event's TagAction on "player" tags through a predicate (TagAction.cs:129-135, 409-424), so it keeps
--     looking each update until a player is there (TagAction.cs:533-541; IsPlayer, Character.cs:175, holds in
--     single player and on a server). So the step can start the event as soon as the round runs; the event itself
--     waits for the player.
--   * StatusEffect unlockrecipe calls GameSession.UnlockRecipe(team, id, true) where the game is not a client
--     (StatusEffect.cs:2590-2596); UnlockRecipe adds to a set and notifies only when the add is new
--     (GameSession.cs:1757-1775), so starting the event again is harmless.
--   * Identifier is built with its constructor (Identifier.cs:24-30; "" gives an empty one) through the static
--     LuaCs itself makes for it (LibShared.lua:66); Barotrauma.* types are registered at Lua start
--     (DefaultLuaRegistrar.cs:74-84), so nothing is registered here. EventSet.GetEventPrefab(id) reads the loaded
--     events (EventSet.cs:101-104) for pp_research.
--
-- What it does: round start (and load when a round is already running: a Lua reload mid-round) arms the step;
-- the next think starts the event once for that round, in a campaign only. Outside a campaign it does nothing. A
-- research finished later in the round unlocks the recipes through the DLC's own loop; the step does not poll it.
--
-- The console command pp_research prints what the step sees: whether the event is loaded, whether it started this
-- round (handed to the game's event queue; Lua does not see it run), and whether each of the four recipes is
-- unlocked for the asking character. Lua cannot see the researches themselves, so it does not show them. It starts
-- and unlocks nothing.
--
-- Starting the event and the hooks are wrapped: a failure (or the event missing) logs "research step off: <error>"
-- once and turns the step off for the session. The command is wrapped on its own: one that cannot be added logs its
-- own line, one that fails answers so, and the step stays on. The other features do not depend on any of it.

local PAP = ProstheticsPlus
local R = PAP.Research or {}
PAP.Research = R

R.EVENT = "prostheticsplus_research"
-- The recipes the event unlocks, in the order pp_research reports them: { item id, name }.
R.RECIPES = {
    { "chestimplant_regenerator", "Subdermal Regenerator" },
    { "chestimplant_immunoenhancer", "Subdermal Immuno-Enhancer" },
    { "medicarmprosthetic", "Medic Arm" },
    { "securityarmprosthetic", "Security Arm" },
}
R.IDENTIFIER_TYPE = "Barotrauma.Identifier"
R.EVENT_SET_TYPE = "Barotrauma.EventSet"
R.COMMAND = "pp_research"
R.COMMAND_HELP = "pp_research: shows whether the research event is loaded, whether it started this round (the"
    .. " game has it queued) and whether each recipe it unlocks (Subdermal Regenerator, Subdermal Immuno-Enhancer,"
    .. " Medic Arm, Security Arm) is unlocked for you. Lua cannot see the researches themselves. Changes nothing."
R.HOOK_THINK = "ProstheticsPlus.researchThink"
R.HOOK_ROUND_START = "ProstheticsPlus.researchRoundStart"
R.HOOK_ROUND_END = "ProstheticsPlus.researchRoundEnd"

-- Turns the step off for the session, logging the reason once.
function R.fail(err)
    if R.enabled == false then return end
    R.enabled = false
    R.armed = false
    PAP.Log("research step off: " .. tostring(err))
end

-- The Identifier constructor and the event set static, reached at the first use. Raises when one is missing.
function R.reach()
    if R.types ~= nil then return R.types end
    local identifier = LuaUserData.CreateStatic(R.IDENTIFIER_TYPE, true)
    local event_set = LuaUserData.CreateStatic(R.EVENT_SET_TYPE, true)
    if identifier == nil or event_set == nil then
        error("cannot reach " .. R.IDENTIFIER_TYPE .. " or " .. R.EVENT_SET_TYPE, 0)
    end
    R.types = { identifier = identifier, event_set = event_set }
    return R.types
end

-- The game session in a campaign, or nil outside one.
local function campaign_session()
    local session = Game.GameSession
    if session == nil or session.Campaign == nil then return nil end
    return session
end

-- Arms the step for this round; the next think starts the event.
function R.begin_round()
    R.armed = true
    R.started = false
end

-- Starts the event, in a campaign only. A failure, or the event missing, turns the step off. Never raises.
function R.start_event()
    local ok, err = pcall(function()
        local session = campaign_session()
        if session == nil then return end
        local types = R.reach()
        local queued = session.EventManager.TryTriggerEvent(types.identifier(R.EVENT), types.identifier(""), nil)
        if queued ~= true then error("the event " .. R.EVENT .. " could not be started (not loaded, or the console says why)", 0) end
        R.started = true
        if not R.logged then
            R.logged = true
            PAP.Log("research step: started the research check (" .. R.EVENT .. ")")
        end
    end)
    if not ok then R.fail(err) end
end

-- think: once armed, starts the event once; returns at once otherwise.
function R.step()
    if R.enabled ~= true or R.armed ~= true then return end
    R.armed = false
    R.start_event()
end

function R.on_round_start()
    R.begin_round()
end

function R.on_round_end()
    R.armed = false
    R.started = false
end

-- pp_research ------------------------------------------------------------------------------------------

local function yes_no(value)
    if value == nil then return "unknown" end
    return value and "yes" or "no"
end

-- What the step sees, for `character` (nil: no character, so each "unlocked" is unknown). Never raises.
function R.report(character)
    if R.enabled ~= true then return R.COMMAND .. ": the research step is off" end
    local ok, reply = pcall(function()
        local session = campaign_session()
        if session == nil then return R.COMMAND .. ": not in a campaign; nothing unlocks these recipes here" end
        local types = R.reach()
        local found = types.event_set.GetEventPrefab(types.identifier(R.EVENT)) ~= nil
        local recipes = {}
        for _, recipe in ipairs(R.RECIPES) do
            local unlocked
            if character ~= nil then
                unlocked = session.HasUnlockedRecipe(character, types.identifier(recipe[1])) == true
            end
            recipes[#recipes + 1] = recipe[2] .. " " .. yes_no(unlocked)
        end
        return R.COMMAND .. ": event loaded: " .. yes_no(found)
            .. "; this round: " .. (R.started and "started" or "not started")
            .. "; recipes unlocked: " .. table.concat(recipes, ", ")
            .. " (Lua cannot see the researches themselves)"
    end)
    if not ok then return R.COMMAND .. ": failed: " .. tostring(reply) end
    return reply
end

local function controlled()
    local ok, character = pcall(function() return Character.Controlled end)
    if ok then return character end
    return nil
end

-- A client's request (the server checks its permission first): the reply goes to that client's console.
function R.on_client_command(client)
    local character
    pcall(function() character = client.Character end)
    local reply = R.report(character)
    local sent = pcall(function() Game.Server.SendConsoleMessage(reply, client) end)
    if not sent then PAP.Log(reply) end
end

-- The local console (single player, a dedicated server's own console).
function R.on_command()
    PAP.Log(R.report(controlled()))
end

-- Registers the command as pp_armquality is (Lua/quality.lua); a failure logs one line and leaves the step on.
local function add_command()
    local ok, err = pcall(function()
        Game.RemoveCommand(R.COMMAND) -- a Lua reload adds it once
        Game.AddCommand(R.COMMAND, R.COMMAND_HELP, R.on_command)
        if SERVER == true then Game.AssignOnClientRequestExecute(R.COMMAND, R.on_client_command) end
    end)
    if not ok then PAP.Log("research step: no " .. R.COMMAND .. " command (" .. tostring(err) .. ")") end
end

-- Install ------------------------------------------------------------------------------------------------

-- Registers the hooks and the command where the game is authoritative (single player, a server process); a
-- multiplayer client registers nothing (the server sends the recipe). Hook.Add replaces a hook of the same name,
-- so a Lua reload does not add a second one. Never raises.
function R.install(authoritative)
    R.enabled = nil
    R.armed = false
    R.started = false
    R.types = nil
    R.logged = nil
    if not authoritative then return end
    local ok, err = pcall(function()
        Hook.Add("think", R.HOOK_THINK, function()
            local stepped, problem = pcall(R.step)
            if not stepped then R.fail(problem) end
        end)
        Hook.Add("roundStart", R.HOOK_ROUND_START, function()
            local started, problem = pcall(R.on_round_start)
            if not started then R.fail(problem) end
        end)
        Hook.Add("roundEnd", R.HOOK_ROUND_END, function() R.on_round_end() end)
    end)
    if not ok then
        R.fail(err)
        return
    end
    R.enabled = true
    add_command()
    PAP.Log("research step on (v" .. PAP.VERSION .. "): an old campaign that finished a gating research learns"
        .. " its recipes through the event " .. R.EVENT)
    local read, running = pcall(function() return Game.RoundStarted == true end)
    if read and running then R.begin_round() end
end

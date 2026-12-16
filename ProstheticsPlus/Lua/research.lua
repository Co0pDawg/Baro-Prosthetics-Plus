-- Prosthetics Plus research step (1.0.6): a campaign that finished the Sterile Facilities research before this
-- version learns the Subdermal Regenerator's recipe. Loaded by Lua/Autorun/init.lua; its state is
-- ProstheticsPlus.Research. Where the game is authoritative only (single player, a server process). Not run in game.
--
-- Why: 1.0.6 gates the Regenerator's recipe (Items/chest.xml, requiresrecipe) behind Sterile Facilities with a
-- recipe unlock of its own (Research/recipeunlocks.xml). The DLC unlocks a technology's recipes once, when the
-- research finishes (it loops over every unlock prefab for that technology), so a campaign that finished it
-- earlier never gets this one. Without LuaCs such a campaign cannot craft the Regenerator and must buy it (the
-- Descendant medical store sells it); outside a campaign nothing unlocks it.
--
-- Engine facts it relies on (Barotrauma 1.15.40.0 and the Home & Harbor plugin source):
--   * GameSession.UnlockRecipe(CharacterTeamType team, Identifier id, bool showNotifications) adds to a set and
--     notifies and sends to the clients only when the add is new (GameSession.cs:1757-1775), so calling it for a
--     recipe already known changes nothing. GameSession.HasUnlockedRecipe(Character, Identifier) reads the set.
--   * HomeAndHarbor.ResearchManager.TryGetResearchManagerForCampaign(campaign, out manager) is the DLC's own way
--     to reach the campaign's research (ResearchManager.cs:332-342); MoonSharp returns (bool, manager). The
--     campaign's extra fields hold it, but they throw for a caller outside the DLC plugin, so they are not read.
--     It returns false only for a nil campaign; on a campaign without a manager it adds a fresh one, as the
--     DLC's own callers do.
--   * ResearchManager.IsFinished has an Identifier overload and a TechnologyPrefab one; an Identifier is passed.
--   * The DLC type is registered here (LuaUserData.RegisterType), lazily, at the first attempt in a campaign, so
--     a game without the DLC logs one line and nothing else changes.
--
-- What it does: at round start, and at load when a round is already running (a Lua reload mid-round), it tries
-- to reach the campaign's research manager. If Sterile Facilities is finished it calls
-- GameSession.UnlockRecipe(Team1, chestimplant_regenerator, true). It never calls the research's own unlock or
-- finish methods. When the manager is not there yet, or the research is not finished, it tries again once a
-- second, at most R.RETRIES times, then stops for the round (a research finished later unlocks the recipe
-- through the DLC's own loop). Outside a campaign it does nothing.
--
-- The console command pp_research prints what the step sees: whether the manager was found, whether Sterile
-- Facilities is finished, and whether the recipe is unlocked for the asking character. It unlocks nothing.
--
-- Every engine call, the hooks and the command are wrapped: a failure logs "research step off: <error>" once and
-- turns the step off for the session. The other features do not depend on it.

local PAP = ProstheticsPlus
local R = PAP.Research or {}
PAP.Research = R

R.TECHNOLOGY = "sterilefacilities"
R.RECIPE = "chestimplant_regenerator"
R.MANAGER_TYPE = "HomeAndHarbor.ResearchManager"
R.IDENTIFIER_TYPE = "Barotrauma.Identifier"
R.TEAM_TYPE = "Barotrauma.CharacterTeamType"
R.COMMAND = "pp_research"
R.COMMAND_HELP = "pp_research: shows whether the Home & Harbor research manager was found, whether Sterile"
    .. " Facilities is finished and whether the Subdermal Regenerator's recipe is unlocked for you. Changes nothing."
R.RETRIES = 5
R.RETRY_INTERVAL = 1.0
R.HOOK_THINK = "ProstheticsPlus.researchThink"
R.HOOK_ROUND_START = "ProstheticsPlus.researchRoundStart"
R.HOOK_ROUND_END = "ProstheticsPlus.researchRoundEnd"

-- Turns the step off for the session, logging the reason once.
function R.fail(err)
    if R.enabled == false then return end
    R.enabled = false
    R.pending = 0
    PAP.Log("research step off: " .. tostring(err))
end

-- The DLC manager type, the Identifier constructor and the team enum, registered at the first call. Raises when
-- one is missing (no DLC).
function R.reach()
    if R.types ~= nil then return R.types end
    LuaUserData.RegisterType(R.MANAGER_TYPE)
    local manager = LuaUserData.CreateStatic(R.MANAGER_TYPE)
    LuaUserData.RegisterType(R.IDENTIFIER_TYPE)
    local identifier = LuaUserData.CreateStatic(R.IDENTIFIER_TYPE, true)
    local teams = LuaUserData.CreateEnumTable(R.TEAM_TYPE)
    if manager == nil or identifier == nil or teams == nil then
        error("cannot reach " .. R.MANAGER_TYPE .. ", " .. R.IDENTIFIER_TYPE .. " or " .. R.TEAM_TYPE)
    end
    R.types = { manager = manager, identifier = identifier, teams = teams }
    return R.types
end

-- The game session and its campaign, or nil outside a campaign.
local function campaign_of()
    local session = Game.GameSession
    if session == nil then return nil end
    local campaign = session.Campaign
    if campaign == nil then return nil end
    return session, campaign
end

-- The campaign's research manager, or nil. Raises on an engine failure.
local function manager_for(types, campaign)
    local found, manager = types.manager.TryGetResearchManagerForCampaign(campaign)
    if found ~= true then return nil end
    return manager
end

-- One attempt. Returns "done" (unlocked, or nothing to do: no campaign), "retry" (no manager yet, or the research
-- is not finished) or "failed" (the step is off). Never raises.
function R.attempt()
    if R.enabled ~= true then return "failed" end
    local ok, result = pcall(function()
        local session, campaign = campaign_of()
        if session == nil then return "done" end
        local types = R.reach()
        local manager = manager_for(types, campaign)
        if manager == nil then return "retry" end
        if manager.IsFinished(types.identifier(R.TECHNOLOGY)) ~= true then return "retry" end
        session.UnlockRecipe(types.teams.Team1, types.identifier(R.RECIPE), true)
        if not R.logged then
            R.logged = true
            PAP.Log("research step: Sterile Facilities is finished; the Subdermal Regenerator recipe is known")
        end
        return "done"
    end)
    if not ok then
        R.fail(result)
        return "failed"
    end
    return result
end

-- Starts the bounded attempts: one now, the rest from the think hook.
function R.start()
    R.pending = R.RETRIES
    R.wait = 0
    R.step(0)
end

-- think: counts down to the next attempt while attempts are pending; returns at once when none are.
function R.step(delta)
    if R.enabled ~= true or (R.pending or 0) <= 0 then return end
    R.wait = (R.wait or 0) - (tonumber(delta) or 0)
    if R.wait > 0 then return end
    R.pending = R.pending - 1
    R.wait = R.RETRY_INTERVAL
    if R.attempt() ~= "retry" then R.pending = 0 end
end

function R.on_round_start()
    R.start()
end

function R.on_round_end()
    R.pending = 0
end

-- pp_research ------------------------------------------------------------------------------------------

local function yes_no(value)
    if value == nil then return "unknown" end
    return value and "yes" or "no"
end

-- What the step sees, for `character` (nil: no character, so "unlocked" is unknown). Never raises.
function R.report(character)
    if R.enabled ~= true then return R.COMMAND .. ": the research step is off" end
    local ok, reply = pcall(function()
        local session, campaign = campaign_of()
        if session == nil then return R.COMMAND .. ": not in a campaign; nothing unlocks the Regenerator here" end
        local types = R.reach()
        local manager = manager_for(types, campaign)
        local finished, unlocked
        if manager ~= nil then finished = manager.IsFinished(types.identifier(R.TECHNOLOGY)) == true end
        if character ~= nil then
            unlocked = session.HasUnlockedRecipe(character, types.identifier(R.RECIPE)) == true
        end
        return R.COMMAND .. ": research manager found: " .. yes_no(manager ~= nil)
            .. "; Sterile Facilities finished: " .. yes_no(finished)
            .. "; Subdermal Regenerator recipe unlocked: " .. yes_no(unlocked)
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
    R.pending = 0
    R.wait = 0
    R.types = nil
    R.logged = nil
    if not authoritative then return end
    local ok, err = pcall(function()
        Hook.Add("think", R.HOOK_THINK, function(delta)
            local stepped, problem = pcall(R.step, delta)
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
    PAP.Log("research step on (v" .. PAP.VERSION .. "): an old campaign with Sterile Facilities learns the"
        .. " Subdermal Regenerator recipe")
    local read, running = pcall(function() return Game.RoundStarted == true end)
    if read and running then
        local started, problem = pcall(R.start)
        if not started then R.fail(problem) end
    end
end

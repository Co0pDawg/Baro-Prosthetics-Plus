-- Unit tests for the Mag-Lock leg (Lua/maglock.lua): one suite of tests/run_tests.lua, run on a plain Lua
-- interpreter from the repo root:
--   lua tests/run_tests.lua            (Lua 5.2+; written to 5.2 semantics like the mod)
-- Loads the real Lua/core.lua and Lua/maglock.lua (init.lua's wiring is tests/lua/bundle.lua's) against stub game
-- globals, with the shapes LuaCs/MoonSharp give them:
--   * A character has ID, Removed, IsDead, IsRagdolled, IsIncapacitated, Stun, InWater, IsClimbing,
--     AnimController.OnGround, Submarine, KnockbackCooldownTimer and an Inventory whose GetItemInLimbSlot answers
--     by InvSlotType number (world.read_fails names a character whose read raises).
--   * A leg is an item with a Prefab.Identifier and an OwnInventory whose GetItemAt(0) is its cell (Condition,
--     MaxCondition, Removed).
--   * A selected item (SelectedItem, SelectedSecondaryItem) has IsLadder and GetComponentString(name), LuaCs's
--     typed component lookup, which here gives the first of its components whose Name is `name`; a Controller's
--     LimbPositions is a table (a List`1 converted by MoonSharp), a userdata from clr_list or an iterator function.
--   * world.character_list, when set, gives Character.CharacterList (a userdata from clr_list, or io.stdout as a
--     value that cannot be read as a list).
--   * impact(sub, strength) is the game's SubmarineBody.ApplyImpact (SubmarineBody.cs:1006-1080): the Before-patches
--     run first with the instance and the arguments by name; then, unless the strength is below
--     MinCollisionImpact or the direction is invalid, each character in that submarine whose timer is not above 0
--     gets the timer set to KnockbackCooldown and is thrown (world.thrown records it).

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

local function near(name, got, want)
    check(name, type(got) == "number" and math.abs(got - want) < 1e-9, "got " .. tostring(got) .. ", want " .. tostring(want))
end

local function read_file(path)
    local file = io.open(path, "r")
    if file == nil then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

-- The game's values the module copies: SubmarineBody.cs:37 and :39 (private const MinCollisionImpact and
-- MaxCollisionImpact), Character.cs:1120 (public const KnockbackCooldown).
local GAME_MIN_IMPACT, GAME_MAX_IMPACT, GAME_COOLDOWN = 3.0, 5.0, 5.0
local SLOT = { Any = 1, RightLegProsthetic = 64, LeftLegProsthetic = 128 }

-- Stub world ----------------------------------------------------------------------------------------

local world
local next_id

local function install_stubs()
    next_id = 100
    world = { patch_list = {}, logs = {}, characters = {}, thrown = {}, cooldown = GAME_COOLDOWN }
    CLIENT, SERVER = true, false
    Game = { IsMultiplayer = false, RoundStarted = true }
    Hook = {
        HookMethodType = { Before = "Before", After = "After" },
        Patch = function(id, class, method, params, fn, kind)
            if world.patch_fails then error("method '" .. method .. "' not found", 0) end
            world.patch_list[#world.patch_list + 1] = {
                id = id, method = class .. "." .. method, params = params, fn = fn, kind = kind,
            }
        end,
    }
    Character = setmetatable({}, {
        __index = function(_, key)
            if key == "CharacterList" then
                if world.list_fails then error("character list unreadable", 0) end
                if world.character_list then return world.character_list() end
                local out = {}
                for i, character in ipairs(world.characters) do out[i] = character end
                return out
            end
            if key == "KnockbackCooldown" then
                if world.cooldown == nil then error("Cannot access field KnockbackCooldown", 0) end
                return world.cooldown
            end
        end,
    })
    InvSlotType = {}
    for name, value in pairs(SLOT) do InvSlotType[name] = value end
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

local function load_maglock(authoritative)
    ProstheticsPlus = { Path = mod_dir, VERSION = "test" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    for _, file in ipairs({ "core.lua", "maglock.lua" }) do
        assert(loadfile(mod_dir .. "/Lua/" .. file))()
    end
    ProstheticsPlus.reset_state()
    ProstheticsPlus.MagLock.install(authoritative ~= false)
    return ProstheticsPlus.MagLock
end

local function new_sub()
    next_id = next_id + 1
    return { ID = next_id }
end

local function new_cell(condition)
    next_id = next_id + 1
    return { ID = next_id, Removed = false, Condition = condition, MaxCondition = 100 }
end

local function new_leg(id, cell)
    next_id = next_id + 1
    return {
        ID = next_id, Removed = false, Prefab = { Identifier = id or "maglockleg" },
        OwnInventory = { GetItemAt = function(i) if i == 0 then return cell end end },
    }
end

-- A character standing on a deck of `sub`, wearing nothing.
local function add_character(name, sub)
    next_id = next_id + 1
    local character = {
        ID = next_id, name = name, Removed = false, IsDead = false, IsRagdolled = false, IsIncapacitated = false,
        Stun = 0, InWater = false, IsClimbing = false, AnimController = { OnGround = true }, Submarine = sub,
        KnockbackCooldownTimer = 0, slots = {},
    }
    character.Inventory = {
        GetItemInLimbSlot = function(slot)
            if world.read_fails == name then error("inventory unreadable", 0) end
            for slot_name, value in pairs(SLOT) do
                if value == slot then return character.slots[slot_name] end
            end
            error("no slot " .. tostring(slot))
        end,
    }
    world.characters[#world.characters + 1] = character
    return character
end

local function is_valid(direction)
    local x, y = direction.X, direction.Y
    return x == x and y == y
end

-- The game's SubmarineBody.ApplyImpact on `sub` with strength `strength`; returns how many Before-patch calls
-- returned a value.
local function impact(sub, strength, direction)
    direction = direction or { X = 1, Y = 0 }
    local returned = 0
    local instance = { Submarine = sub }
    for _, entry in ipairs(world.patch_list) do
        if entry.method == "Barotrauma.SubmarineBody.ApplyImpact" and entry.kind == "Before" then
            local ptable = { impact = strength, direction = direction, impactPos = { X = 0, Y = 0 }, applyDamage = true }
            if select("#", entry.fn(instance, ptable)) > 0 then returned = returned + 1 end
        end
    end
    if strength < GAME_MIN_IMPACT or not is_valid(direction) then return returned end
    for _, c in ipairs(world.characters) do
        if c.Submarine == sub and c.KnockbackCooldownTimer <= 0 then
            c.KnockbackCooldownTimer = GAME_COOLDOWN
            world.thrown[#world.thrown + 1] = c.name
        end
    end
    return returned
end

local function thrown(name)
    for _, who in ipairs(world.thrown) do
        if who == name then return true end
    end
    return false
end

local function logged(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

-- A fresh world with the leg on and one wearer, "crew", standing in `sub` with a full cell in a right leg.
local function setup(authoritative)
    install_stubs()
    local M = load_maglock(authoritative)
    local sub = new_sub()
    local crew = add_character("crew", sub)
    local cell = new_cell(100)
    crew.slots.RightLegProsthetic = new_leg("maglockleg", cell)
    return M, sub, crew, cell
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

-- The data --------------------------------------------------------------------------------------------------

test("the copied game values and the cost are pinned", function()
    local M = setup()
    near("MIN_IMPACT (SubmarineBody.cs:37)", M.MIN_IMPACT, GAME_MIN_IMPACT)
    near("MAX_IMPACT (SubmarineBody.cs:39)", M.MAX_IMPACT, GAME_MAX_IMPACT)
    near("KNOCKBACK_COOLDOWN (Character.cs:1120)", M.KNOCKBACK_COOLDOWN, GAME_COOLDOWN)
    near("MIN_COST", M.MIN_COST, 0.05)
    near("MAX_COST", M.MAX_COST, 0.15)
    eq("the patched method", M.CLASS .. "." .. M.METHOD, "Barotrauma.SubmarineBody.ApplyImpact")
    eq("its parameter types", table.concat(M.PARAMS, ","),
        "System.Single,Microsoft.Xna.Framework.Vector2,Microsoft.Xna.Framework.Vector2,System.Boolean")
    eq("one patch", #world.patch_list, 1)
    eq("a Before-patch", world.patch_list[1].kind, "Before")
    eq("its identifier", world.patch_list[1].id, "ProstheticsPlus.maglockImpact")
    eq("on line", logged("[ProstheticsPlus] mag-lock leg on"), 1)
end)

test("the leg's identifier is the item's in Items/legs.xml", function()
    local M = setup()
    local text = assert(read_file(mod_dir .. "/Items/legs.xml"), "Items/legs.xml")
    check("legs.xml defines it", text:find('<Item%s[^>]-identifier="' .. M.LEG .. '"') ~= nil)
end)

test("the cost rises linearly from 5% at the least impact to 15% at the most", function()
    local M = setup()
    near("at 3", M.cost_share(3), 0.05)
    near("at 4", M.cost_share(4), 0.10)
    near("at 4.5", M.cost_share(4.5), 0.125)
    near("at 5", M.cost_share(5), 0.15)
    near("above 5", M.cost_share(9), 0.15)
end)

test("the cooldown is the game's, else the copied 5", function()
    local M = setup()
    world.cooldown = 7
    M.cooldown_value = nil
    near("read from the game", M.cooldown(), 7)
    world.cooldown = nil
    M.cooldown_value = nil
    near("copied when unreadable", M.cooldown(), GAME_COOLDOWN)
end)

-- The rule ----------------------------------------------------------------------------------------------------

test("a standing wearer is not thrown, and the cell pays by the impact's strength", function()
    local _, sub, crew, cell = setup()
    eq("the patch returns nothing", impact(sub, 3), 0)
    check("not thrown", not thrown("crew"))
    near("timer set to the cooldown", crew.KnockbackCooldownTimer, GAME_COOLDOWN)
    near("5% at the least impact", cell.Condition, 95)
    crew.KnockbackCooldownTimer = 0
    impact(sub, 4)
    near("10% more at 4", cell.Condition, 85)
    crew.KnockbackCooldownTimer = 0
    impact(sub, 12)
    near("15% more at 12", cell.Condition, 70)
    check("never thrown", not thrown("crew"))
end)

test("the cost is a share of the cell's full condition", function()
    local _, sub, _, cell = setup()
    cell.MaxCondition = 200
    cell.Condition = 150
    impact(sub, 5)
    near("15% of 200", cell.Condition, 120)
end)

test("below the least impact nothing happens and nothing is paid", function()
    local _, sub, crew, cell = setup()
    impact(sub, 2.9)
    near("cell untouched", cell.Condition, 100)
    near("timer untouched", crew.KnockbackCooldownTimer, 0)
    check("not thrown (the game does nothing either)", not thrown("crew"))
end)

test("an invalid direction pays nothing", function()
    local _, sub, crew, cell = setup()
    impact(sub, 4, { X = 0 / 0, Y = 0 })
    near("cell untouched", cell.Condition, 100)
    near("timer untouched", crew.KnockbackCooldownTimer, 0)
end)

test("a character the game would skip (timer above 0) pays nothing", function()
    local _, sub, crew, cell = setup()
    crew.KnockbackCooldownTimer = 2
    impact(sub, 5)
    near("cell untouched", cell.Condition, 100)
    near("timer untouched", crew.KnockbackCooldownTimer, 2)
    check("not thrown by the game either", not thrown("crew"))
end)

test("a wearer not standing on a deck is thrown and pays nothing", function()
    local cases = {
        { "swimming", function(c) c.InWater = true end },
        { "climbing", function(c) c.IsClimbing = true end },
        { "ragdolled", function(c) c.IsRagdolled = true end },
        { "stunned", function(c) c.Stun = 0.5 end },
        { "unconscious", function(c) c.IsIncapacitated = true end },
        { "dead", function(c) c.IsDead = true end },
        { "in the air", function(c) c.AnimController.OnGround = false end },
        { "no animation controller", function(c) c.AnimController = nil end },
    }
    for _, case in ipairs(cases) do
        local _, sub, crew, cell = setup()
        case[2](crew)
        impact(sub, 5)
        check(case[1] .. ": thrown", thrown("crew"))
        near(case[1] .. ": cell untouched", cell.Condition, 100)
    end
end)

test("a wearer in another submarine, or outside, is not touched", function()
    local _, sub, crew, cell = setup()
    local other = new_sub()
    crew.Submarine = other
    impact(sub, 5)
    near("in another sub: cell untouched", cell.Condition, 100)
    near("in another sub: timer untouched", crew.KnockbackCooldownTimer, 0)
    crew.Submarine = nil
    impact(sub, 5)
    near("outside: cell untouched", cell.Condition, 100)
end)

test("a leg carried, not worn, does nothing", function()
    local _, sub, crew, cell = setup()
    crew.slots.Any, crew.slots.RightLegProsthetic = crew.slots.RightLegProsthetic, nil
    impact(sub, 5)
    check("thrown", thrown("crew"))
    near("cell untouched", cell.Condition, 100)
end)

test("another leg prosthetic does nothing", function()
    local _, sub, crew = setup()
    local cell = new_cell(100)
    crew.slots.RightLegProsthetic = new_leg("prostheticbasicleg", cell)
    impact(sub, 5)
    check("thrown", thrown("crew"))
    near("its cell untouched", cell.Condition, 100)
end)

test("no cell, a removed cell or an empty one: thrown, cell as it was", function()
    local _, sub, crew = setup()
    crew.slots.RightLegProsthetic = new_leg("maglockleg", nil)
    impact(sub, 5)
    check("no cell: thrown", thrown("crew"))
    local _, sub1, _, removed = setup()
    removed.Removed = true
    impact(sub1, 5)
    check("removed: thrown", thrown("crew"))
    near("removed: cell as it was", removed.Condition, 100)
    for _, condition in ipairs({ 0, -3, false }) do
        local label = condition == false and "nil" or tostring(condition)
        local _, sub2, crew2, cell = setup()
        if condition == false then cell.Condition = nil else cell.Condition = condition end
        impact(sub2, 5)
        check(label .. ": thrown", thrown("crew"))
        eq(label .. ": cell as it was", cell.Condition, condition ~= false and condition or nil)
        check(label .. ": timer only from the game", crew2.KnockbackCooldownTimer == GAME_COOLDOWN)
    end
end)

test("a cell holding less than the cost still braces, and is emptied to 0", function()
    for _, case in ipairs({ { 4.9, 3 }, { 14.9, 5 }, { 0.01, 12 }, { 15, 5 } }) do
        local label = case[1] .. " at " .. case[2]
        local _, sub, crew, cell = setup()
        cell.Condition = case[1]
        impact(sub, case[2])
        check(label .. ": braced", not thrown("crew"))
        near(label .. ": timer set", crew.KnockbackCooldownTimer, GAME_COOLDOWN)
        eq(label .. ": emptied to 0, never below", cell.Condition, 0)
    end
    local _, sub, crew, cell = setup()
    cell.Condition = 4
    impact(sub, 5)
    eq("emptied", cell.Condition, 0)
    crew.KnockbackCooldownTimer = 0
    impact(sub, 5)
    check("then empty: thrown", thrown("crew"))
    eq("still 0", cell.Condition, 0)
end)

test("a NaN full condition or condition never braces and leaves the cell as it was", function()
    for _, field in ipairs({ "MaxCondition", "Condition" }) do
        local _, sub, crew, cell = setup()
        cell[field] = 0 / 0
        impact(sub, 5)
        check(field .. " NaN: thrown", thrown("crew"))
        check(field .. " NaN: timer only from the game", crew.KnockbackCooldownTimer == GAME_COOLDOWN)
        check(field .. " NaN: cell as it was", cell.Condition ~= cell.Condition or cell.Condition == 100)
    end
end)

test("a multiplayer client braces on a partial cell and leaves it to the server", function()
    local _, sub, crew, cell = setup(false)
    cell.Condition = 3
    impact(sub, 5)
    check("braced", not thrown("crew"))
    near("timer set", crew.KnockbackCooldownTimer, GAME_COOLDOWN)
    near("cell untouched", cell.Condition, 3)
end)

test("a cell whose full condition reads 0 or nil costs 0 and does not brace", function()
    for _, max in ipairs({ 0, false }) do
        local label = max == false and "nil" or tostring(max)
        local _, sub, crew, cell = setup()
        if max == false then cell.MaxCondition = nil else cell.MaxCondition = max end
        impact(sub, 5)
        check(label .. ": thrown", thrown("crew"))
        near(label .. ": cell as it was", cell.Condition, 100)
        check(label .. ": timer only from the game", crew.KnockbackCooldownTimer == GAME_COOLDOWN)
    end
end)

test("with two legs, the first whose cell can pay pays", function()
    local _, sub, crew, right = setup()
    right.Condition = 1
    local left = new_cell(100)
    crew.slots.LeftLegProsthetic = new_leg("maglockleg", left)
    impact(sub, 5)
    check("braced", not thrown("crew"))
    near("the right cell as it was", right.Condition, 1)
    near("the left cell paid", left.Condition, 85)
end)

test("with two legs and neither cell holding the cost, the first with any charge is emptied", function()
    local _, sub, crew, right = setup()
    right.Condition = 5
    local left = new_cell(3)
    crew.slots.LeftLegProsthetic = new_leg("maglockleg", left)
    impact(sub, 5)
    check("braced", not thrown("crew"))
    eq("the right cell emptied", right.Condition, 0)
    near("the left cell as it was", left.Condition, 3)

    local _, sub2, crew2, right2 = setup()
    right2.Condition = 0
    local left2 = new_cell(3)
    crew2.slots.LeftLegProsthetic = new_leg("maglockleg", left2)
    impact(sub2, 5)
    check("right empty: braced", not thrown("crew"))
    near("right empty: the right cell as it was", right2.Condition, 0)
    eq("right empty: the left cell emptied", left2.Condition, 0)

    local _, sub3, crew3, right3 = setup()
    right3.Condition = 0
    crew3.slots.LeftLegProsthetic = new_leg("maglockleg", new_cell(0))
    impact(sub3, 5)
    check("both empty: thrown", thrown("crew"))
end)

test("with two legs, a full payer on the left is preferred to a partial one on the right", function()
    local _, sub, crew, right = setup()
    right.Condition = 10
    local left = new_cell(100)
    crew.slots.LeftLegProsthetic = new_leg("maglockleg", left)
    impact(sub, 5)
    check("braced", not thrown("crew"))
    near("the right cell as it was", right.Condition, 10)
    near("the left cell paid", left.Condition, 85)
end)

test("with two legs whose cells can both pay, the right leg's pays", function()
    local _, sub, crew, right = setup()
    local left = new_cell(100)
    crew.slots.LeftLegProsthetic = new_leg("maglockleg", left)
    impact(sub, 5)
    check("braced", not thrown("crew"))
    near("the right cell paid", right.Condition, 85)
    near("the left cell as it was", left.Condition, 100)
end)

local function controller(positions)
    return { Name = "Controller", LimbPositions = positions }
end

-- An item with `components`: GetComponentString(name) gives the first whose Name is `name` (the game's
-- Item.GetComponent<T> gives the first component of type T), or raises `lookup_error` when one is given.
local function selected(components, ladder, lookup_error)
    return {
        IsLadder = ladder == true,
        GetComponentString = function(name)
            if lookup_error ~= nil then error(lookup_error, 0) end
            for _, component in ipairs(components) do
                if component.Name == name then return component end
            end
            return nil
        end,
    }
end

test("a wearer the game treats as holding on is left to the game and pays nothing", function()
    local cases = {
        { "on a ladder", function(c) c.SelectedSecondaryItem = selected({}, true) end },
        { "at a station (secondary item)", function(c)
            c.SelectedSecondaryItem = selected({ { Name = "Holdable" }, controller({ { LimbType = 1 } }) })
        end },
        { "at a station (selected item)", function(c)
            c.SelectedItem = selected({ controller({ { LimbType = 1 }, { LimbType = 2 } }) })
        end },
        { "at a station (limb positions as an iterator)", function(c)
            -- Each read of the property hands over a fresh iterator; this stub models only the iterator shape (the
            -- game's getter itself returns the same List each time, Controller.cs:93 and :38).
            local station = setmetatable({ Name = "Controller" }, { __index = function(_, key)
                if key ~= "LimbPositions" then return nil end
                local given = false
                return function()
                    if given then return nil end
                    given = true
                    return { LimbType = 1 }
                end
            end })
            c.SelectedItem = selected({ station })
        end },
    }
    for _, case in ipairs(cases) do
        local M, sub, crew, cell = setup()
        case[2](crew)
        check(case[1] .. ": holding on", M.is_holding_on(crew))
        impact(sub, 5)
        check(case[1] .. ": the game handles it", thrown("crew"))
        near(case[1] .. ": cell untouched", cell.Condition, 100)
    end
end)

test("a selected item without a placing Controller does not count as holding on", function()
    local cases = {
        { "no selected item", function() end },
        { "a Controller without limb positions", function(c)
            c.SelectedSecondaryItem = selected({ controller({}) })
            c.SelectedItem = selected({ controller({}) })
        end },
        { "another component's limb positions", function(c)
            c.SelectedItem = selected({ { Name = "Holdable", LimbPositions = { { LimbType = 1 } } } })
        end },
        { "a ladder as the selected item, not the secondary one", function(c)
            c.SelectedItem = selected({}, true)
        end },
        { "a first Controller without limb positions before one with them (the game reads the first)", function(c)
            c.SelectedItem = selected({ controller({}), controller({ { LimbType = 1 } }) })
        end },
    }
    for _, case in ipairs(cases) do
        local M, sub, crew, cell = setup()
        case[2](crew)
        check(case[1] .. ": not holding on", not M.is_holding_on(crew))
        impact(sub, 5)
        check(case[1] .. ": braced", not thrown("crew"))
        near(case[1] .. ": cell paid", cell.Condition, 85)
    end
end)

test("characters without the leg are thrown as the game has it", function()
    local _, sub = setup()
    local other = add_character("other", sub)
    impact(sub, 5)
    check("thrown", thrown("other"))
    near("timer from the game", other.KnockbackCooldownTimer, GAME_COOLDOWN)
    check("the wearer is not", not thrown("crew"))
end)

test("a multiplayer client braces the wearer but leaves the cell to the server", function()
    local M, sub, crew, cell = setup(false)
    eq("not authoritative", M.authoritative, false)
    eq("its on line", logged("mag-lock leg on (multiplayer client"), 1)
    impact(sub, 5)
    check("not thrown", not thrown("crew"))
    near("timer set", crew.KnockbackCooldownTimer, GAME_COOLDOWN)
    near("cell untouched", cell.Condition, 100)
end)

-- Failures ----------------------------------------------------------------------------------------------------

-- A userdata answering Count and 0-based entries, as a CLR list reaches Lua when a mod has registered its type
-- (MoonSharp then hands it over as userdata, not a table). A closed file handle is the userdata; its metatable is
-- replaced for that one object only.
local function clr_list(entries)
    local handle = assert(io.open(mod_dir .. "/Lua/maglock.lua", "r"))
    handle:close()
    debug.setmetatable(handle, { __index = function(_, key)
        if key == "Count" then return #entries end
        if type(key) == "number" then
            -- a CLR List's indexer raises outside 0..Count-1 (ArgumentOutOfRangeException)
            if key < 0 or key >= #entries or key % 1 ~= 0 then error("index out of range", 0) end
            return entries[key + 1]
        end
        return nil
    end })
    return handle
end

-- Makes `character`'s AnimController read raise `text`, as a userdata member read can.
local function unreadable_anim(character, text)
    character.AnimController = nil
    setmetatable(character, { __index = function(_, key)
        if key == "AnimController" then error(text, 0) end
        return nil
    end })
end

test("a character list that reaches Lua as a registered CLR list is walked by Count", function()
    local _, sub, crew, cell = setup()
    local other = add_character("other", sub)
    world.character_list = function() return clr_list({ other, crew }) end
    impact(sub, 5)
    check("crew braced", not thrown("crew"))
    near("crew paid", cell.Condition, 85)
    check("other thrown", thrown("other"))
    eq("nothing logged", logged("could not read"), 0)
    local list = clr_list({ crew })
    check("the stub raises past Count, as a CLR List does", not pcall(function() return list[1] end))
    check("and below 0", not pcall(function() return list[-1] end))
end)

test("limb positions that reach Lua as a registered CLR list are read by Count", function()
    local M, sub, crew, cell = setup()
    crew.SelectedItem = selected({ controller(clr_list({ { LimbType = 1 } })) })
    check("with entries: holding on", M.is_holding_on(crew))
    impact(sub, 5)
    check("with entries: the game handles it", thrown("crew"))
    near("with entries: cell untouched", cell.Condition, 100)

    M, sub, crew, cell = setup()
    crew.SelectedItem = selected({ controller(clr_list({})) })
    check("Count 0: not holding on", not M.is_holding_on(crew))
    impact(sub, 5)
    check("Count 0: braced", not thrown("crew"))
    near("Count 0: cell paid", cell.Condition, 85)
    eq("nothing logged", logged("could not read"), 0)

    M, sub, crew, cell = setup()
    crew.SelectedItem = selected({ controller(io.stdout) })
    check("unreadable: holding on", M.is_holding_on(crew))
    for _ = 1, 3 do
        crew.KnockbackCooldownTimer = 0
        impact(sub, 5)
    end
    check("unreadable: the game handles it", thrown("crew"))
    near("unreadable: cell untouched", cell.Condition, 100)
    eq("unreadable: logged once", logged("mag-lock leg could not read a Controller's limb positions"), 1)
    eq("with the error", logged("limb positions; that wearer is left to the game: attempt to call"), 1)
    eq("still on", M.enabled, true)
end)

test("a registered CLR list with Count 0 is an empty list, and nothing is logged", function()
    local M, sub, _, cell = setup()
    world.character_list = function() return clr_list({}) end
    impact(sub, 5)
    check("no one braced: thrown as the game has it", thrown("crew"))
    near("cell untouched", cell.Condition, 100)
    eq("nothing logged", logged("could not read"), 0)
    eq("no warning recorded", next(M.list_warned), nil)
    eq("still on", M.enabled, true)
end)

test("a character list that cannot be read is empty and logged once", function()
    local M, sub, _, cell = setup()
    world.character_list = function() return io.stdout end
    for _ = 1, 3 do impact(sub, 5) end
    check("thrown as the game has it", thrown("crew"))
    near("cell untouched", cell.Condition, 100)
    eq("logged once", logged("mag-lock leg could not read the character list"), 1)
    eq("with the error", logged("the character list; no one is braced: no Count"), 1)
    eq("still on", M.enabled, true)
end)

test("a Controller lookup that fails counts as holding on: not braced, not charged, logged once", function()
    local cases = {
        { "selected item", function(c) c.SelectedItem = selected({}, false, "lookup failed") end },
        { "secondary item", function(c) c.SelectedSecondaryItem = selected({}, false, "lookup failed") end },
        { "no GetComponentString", function(c) c.SelectedItem = { IsLadder = false } end },
    }
    for _, case in ipairs(cases) do
        local M, sub, crew, cell = setup()
        case[2](crew)
        check(case[1] .. ": holding on", M.is_holding_on(crew))
        for _ = 1, 3 do
            crew.KnockbackCooldownTimer = 0
            impact(sub, 5)
        end
        check(case[1] .. ": the game handles it", thrown("crew"))
        near(case[1] .. ": cell untouched", cell.Condition, 100)
        eq(case[1] .. ": logged once", logged("mag-lock leg could not read an item's Controller"), 1)
        eq(case[1] .. ": still on", M.enabled, true)
    end
    setup()
    world.characters[1].SelectedItem = selected({}, false, "lookup failed")
    impact(world.characters[1].Submarine, 5)
    eq("with the error", logged("an item's Controller; that wearer is left to the game: lookup failed"), 1)
end)

test("each unreadable list is logged once on its own, with its error", function()
    local M, sub, crew = setup()
    world.character_list = function() return io.stdout end
    impact(sub, 5)
    crew.SelectedItem = selected({}, false, "lookup failed")
    M.is_holding_on(crew)
    crew.SelectedItem = selected({ controller(io.stdout) })
    M.is_holding_on(crew)
    for _ = 1, 2 do
        impact(sub, 5)
        crew.SelectedItem = selected({}, false, "lookup failed")
        M.is_holding_on(crew)
        crew.SelectedItem = selected({ controller(io.stdout) })
        M.is_holding_on(crew)
    end
    eq("the character list once", logged("could not read the character list; no one is braced: no Count"), 1)
    eq("the Controller once", logged("could not read an item's Controller; that wearer is left to the game: lookup failed"), 1)
    eq("the limb positions once", logged("could not read a Controller's limb positions"), 1)
    eq("three lines in all", logged("mag-lock leg could not read"), 3)
end)

test("a character without the leg is not read past its inventory: no error, no log", function()
    local _, sub = setup()
    local plain = add_character("plain", sub)
    unreadable_anim(plain, "anim unreadable")
    impact(sub, 5)
    check("thrown as the game has it", thrown("plain"))
    eq("nothing logged", logged("mag-lock leg skipped a character"), 0)
end)

test("each distinct character error is logged once, up to five", function()
    local M, sub = setup()
    world.read_fails = "bad"
    add_character("bad", sub)
    add_character("bad", sub)
    local wearer = add_character("wearer", sub)
    wearer.slots.RightLegProsthetic = new_leg("maglockleg", new_cell(100))
    unreadable_anim(wearer, "anim unreadable")
    impact(sub, 5)
    eq("the same text twice: once", logged("mag-lock leg skipped a character: inventory unreadable"), 1)
    eq("a wearer's later, different error: logged", logged("mag-lock leg skipped a character: anim unreadable"), 1)
    for i = 1, M.MAX_WARNINGS + 1 do
        local c = add_character("w" .. i, sub)
        c.slots.RightLegProsthetic = new_leg("maglockleg", new_cell(100))
        unreadable_anim(c, "error " .. i)
    end
    for _, c in ipairs(world.characters) do rawset(c, "KnockbackCooldownTimer", 0) end
    impact(sub, 5)
    eq("five distinct texts in all", logged("mag-lock leg skipped a character"), 5)
    eq("the cap is five", M.MAX_WARNINGS, 5)
    eq("still on", M.enabled, true)
end)

test("one unreadable character is skipped, logged once; the others are braced", function()
    local M, sub = setup()
    local bad = add_character("bad", sub)
    bad.slots.RightLegProsthetic = new_leg("maglockleg", new_cell(100))
    local last = add_character("last", sub)
    local cell = new_cell(100)
    last.slots.RightLegProsthetic = new_leg("maglockleg", cell)
    world.read_fails = "bad"
    eq("the patch returns nothing", impact(sub, 5), 0)
    check("crew braced", not thrown("crew"))
    check("bad thrown", thrown("bad"))
    check("last braced", not thrown("last"))
    near("last paid", cell.Condition, 85)
    for _, c in ipairs(world.characters) do c.KnockbackCooldownTimer = 0 end
    impact(sub, 5)
    eq("logged once", logged("mag-lock leg skipped a character: inventory unreadable"), 1)
    eq("still on", M.enabled, true)
end)

test("a failure outside a character turns the leg off once, without raising", function()
    local M, sub, crew, cell = setup()
    world.list_fails = true
    local ok = pcall(impact, sub, 5)
    check("no error out of the patch", ok)
    eq("off", M.enabled, false)
    eq("off line", logged("mag-lock leg off: character list unreadable"), 1)
    world.list_fails = false
    crew.KnockbackCooldownTimer = 0
    impact(sub, 5)
    check("off: thrown as the game has it", thrown("crew"))
    near("off: cell untouched", cell.Condition, 100)
    eq("still one off line", logged("mag-lock leg off"), 1)
end)

test("a nil submarine or a nil instance does nothing", function()
    local M, _, _, cell = setup()
    local entry = world.patch_list[1]
    eq("nil instance returns nothing", select("#", entry.fn(nil, { impact = 5 })), 0)
    eq("nil submarine returns nothing", select("#", entry.fn({ Submarine = nil },
        { impact = 5, direction = { X = 1, Y = 0 } })), 0)
    near("cell untouched", cell.Condition, 100)
    eq("still on", M.enabled, true)
end)

test("installing again forgets every warning", function()
    local M = setup()
    M.warned = { ["some error"] = true }
    M.warned_count = 3
    M.list_warned = { ["the character list"] = true }
    M.install(true)
    eq("warned reset", next(M.warned), nil)
    eq("warned_count reset", M.warned_count, 0)
    eq("list_warned reset", next(M.list_warned), nil)
    eq("on", M.enabled, true)
end)

test("a patch that cannot be registered turns the leg off", function()
    install_stubs()
    world.patch_fails = true
    local M = load_maglock(true)
    eq("off", M.enabled, false)
    eq("off line", logged("mag-lock leg off: method 'ApplyImpact' not found"), 1)
    eq("no on line", logged("mag-lock leg on"), 0)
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

-- Unit tests for the arm light (Lua/armlight.lua): one suite of tests/run_tests.lua, run on a plain Lua
-- interpreter from the repo root:
--   lua tests/run_tests.lua            (Lua 5.2+; written to 5.2 semantics like the mod)
-- Loads the real Lua/core.lua, Lua/autohand.lua and Lua/armlight.lua (init.lua's wiring is
-- tests/lua/bundle.lua's) against stub game globals, with the shapes LuaCs/MoonSharp give them:
--   * An item has ID, Prefab.Identifier, Removed, Condition and Components (a fresh 1-based table copy,
--     LuaUserDataService.cs:42-44; with world.registered_lists, Components and Item.ItemList are instead a
--     userdata answering Count and 0-based entries, as when a mod has registered that List type, :38-46). A
--     component has Name; a LightComponent also Identifier (its tostring is the identifier, ItemComponent.cs:306)
--     and IsOn, whose writes are counted. An arm also has its two glows (LightComponents "armlightbeam",
--     one per Wearable) whose ParentBody is set on the worn side only, as Wearable.Equip does.
--   * An arm's OwnInventory has Capacity and GetItemAt(index) with 0-based indexes; so has the
--     flashlight's (its one battery slot).
--   * A character has ID, IsDead, Removed and an Inventory (Owner = the character) with
--     IsInLimbSlot(item, slot) and GetItemInLimbSlot(slot) by InvSlotType number (CharacterInventory.cs:13-17);
--     an arm worn in a prosthetic slot has ParentInventory = that inventory. An item container's
--     inventory (a crate's, a backpack's) has no IsInLimbSlot: reading a member it lacks raises, as
--     MoonSharp does on userdata.
--   * Networking is a two-process stand-in: Receive(name, fn) registers for the process being
--     installed (world.side); Start(name) builds a message whose Write calls are recorded and whose
--     Read calls replay them; Send(message, delivery) from a client delivers it to the server's
--     handler with the sending Client ({ Character, Connection }), and Send(message, connection,
--     delivery) from the server delivers it to that client's handler (world.server_send_throws makes
--     that Send raise). The server and the client are two loads of the scripts into separate
--     ProstheticsPlus tables over the shared stub globals.
--   * Hook.Add keeps one function per name and event per process.
--   * Character.Controlled is the client's controlled character; inside the server process (a server
--     think, a server hook, the server's message handler, in a multiplayer world) it is nil, as on a
--     dedicated server, so the server cannot lean on it.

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

local SLOT = { RightHand = 2, LeftHand = 4, RightHandProsthetic = 1024, LeftHandProsthetic = 2048 }
local SLOT_NAME = {}
for name, value in pairs(SLOT) do SLOT_NAME[value] = name end

local world
local next_id

local function identifier(value)
    return setmetatable({}, { __tostring = function() return value end })
end

local function copy(list)
    local out = {}
    for i = 1, #list do out[i] = list[i] end
    return out
end

-- A list as LuaCs hands it over: a table copy, or with world.registered_lists a userdata answering Count and
-- 0-based entries (its indexer raises outside 0..Count-1, as a CLR List's does).
local function game_list(list)
    if not world.registered_lists then return copy(list) end
    local entries = copy(list)
    local handle = assert(io.open(mod_dir .. "/Lua/armlight.lua", "r"))
    handle:close()
    debug.setmetatable(handle, { __index = function(_, key)
        if key == "Count" then return #entries end
        if type(key) == "number" then
            if key < 0 or key >= #entries or key % 1 ~= 0 then error("index out of range", 0) end
            return entries[key + 1]
        end
        error("cannot access field " .. tostring(key), 0)
    end })
    return handle
end

local function new_item(id, components)
    next_id = next_id + 1
    local item = { ID = next_id, Prefab = { Identifier = id }, Removed = false, Condition = 100 }
    local list = components or {}
    setmetatable(item, { __index = function(_, key) if key == "Components" then return game_list(list) end end })
    world.items[#world.items + 1] = item
    return item
end

-- A LightComponent stub; writes to IsOn are counted per light.
local function new_light(id)
    local raw = { Name = "LightComponent", Identifier = identifier(id or ""), IsOn = false, writes = 0 }
    return setmetatable({}, {
        __index = raw,
        __newindex = function(_, key, value)
            if key == "IsOn" then
                raw.writes = raw.writes + 1
                world.light_writes = world.light_writes + 1
            end
            raw[key] = value
        end,
    }), raw
end

local function new_inventory(capacity, owner)
    local slots = {}
    local inventory = { Capacity = capacity, slots = slots, Owner = owner }
    inventory.GetItemAt = function(index)
        if world.inventory_throws then
            if world.inventory_throws == "once" then world.inventory_throws = false end
            error("inventory broke")
        end
        return slots[index + 1]
    end
    return inventory
end

-- An item container's inventory (a crate's): a member it lacks, such as IsInLimbSlot, raises when read.
local function new_container_inventory(capacity, owner)
    return setmetatable(new_inventory(capacity, owner), { __index = function(_, key)
        error("cannot access field " .. tostring(key) .. " of userdata<Barotrauma.ItemInventory>")
    end })
end

-- Puts `item` in the first free slot of an item container's inventory.
local function put_in(container, item)
    for i = 1, container.Capacity do
        if rawget(container.slots, i) == nil then
            container.slots[i] = item
            item.ParentInventory = container
            return
        end
    end
end

-- A tool with a beam.
local function new_tool(id)
    local beam, raw = new_light("armlightbeam")
    local tool = new_item(id, { { Name = "Holdable" }, beam })
    tool.beam = raw
    return tool
end

-- The arm flashlight: the vanilla flashlight's two lights (no identifier) and a battery slot.
local function new_flashlight(charge)
    local light = new_light("")
    local flashlight = new_item("armflashlight", { { Name = "Holdable" }, light, (new_light("")) })
    flashlight.OwnInventory = new_inventory(1, flashlight)
    if charge ~= nil then
        local battery = new_item("batterycell", {})
        battery.Condition = charge
        flashlight.OwnInventory.slots[1] = battery
        battery.ParentInventory = flashlight.OwnInventory
        flashlight.battery = battery
    end
    return flashlight
end

local UTILITY = { "utilityarm_screwdriver", "utilityarm_wrench", "utilityarm_weldingtool",
    "utilityarm_plasmacutter", "utilityarm_crowbar" }

-- The arm's own two glows, one per Wearable, Left then Right (the order of Items/utilityarm.xml; the HMG
-- and Kinetic Hammer arms list Right first, so `order` can say so). Each has a ParentBody, nil until
-- `wear` equips its side (Wearable.cs:311-313, 342-344).
local function add_glows(arm, components, order)
    arm.glows = {}
    for _, side in ipairs(order or { "Left", "Right" }) do
        local glow, raw = new_light("armlightbeam")
        components[#components + 1] = glow
        arm.glows[side] = raw
    end
end

-- A utility arm with its six tools inside (the flashlight's battery at `charge`, none when nil).
local function new_arm(charge, id, order)
    local components = { { Name = "Wearable" }, { Name = "Wearable" }, { Name = "ItemContainer" } }
    local arm = new_item(id or "utilityarmprosthetic", components)
    add_glows(arm, components, order)
    arm.OwnInventory = new_inventory(6, arm)
    arm.tools = {}
    for i, tool_id in ipairs(UTILITY) do
        local tool = new_tool(tool_id)
        arm.OwnInventory.slots[i] = tool
        tool.ParentInventory = arm.OwnInventory
        arm.tools[i] = tool
    end
    local flashlight = new_flashlight(charge)
    arm.OwnInventory.slots[6] = flashlight
    flashlight.ParentInventory = arm.OwnInventory
    arm.tools[6] = flashlight
    arm.flashlight = flashlight
    return arm
end

-- A medic arm: saw, gun, pouch, flashlight.
local function new_medic_arm(charge)
    local components = { { Name = "Wearable" }, { Name = "Wearable" } }
    local arm = new_item("medicarmprosthetic", components)
    add_glows(arm, components)
    arm.OwnInventory = new_inventory(4, arm)
    arm.tools = {}
    for i, tool_id in ipairs({ "medicarm_bonesaw", "medicarm_syringegun", "medicarm_pouch" }) do
        local tool = new_tool(tool_id)
        arm.OwnInventory.slots[i] = tool
        arm.tools[i] = tool
    end
    arm.flashlight = new_flashlight(charge)
    arm.OwnInventory.slots[4] = arm.flashlight
    arm.tools[4] = arm.flashlight
    return arm
end

local function new_character(opts)
    opts = opts or {}
    next_id = next_id + 1
    local character = { ID = next_id, IsDead = false, Removed = false, IsBot = opts.bot == true }
    local limbs = {}
    local inventory = { Owner = character, limbs = limbs }
    inventory.IsInLimbSlot = function(item, slot) return item ~= nil and limbs[SLOT_NAME[slot]] == item end
    inventory.GetItemInLimbSlot = function(slot)
        if world.limb_throws then
            if world.limb_throws == "once" then world.limb_throws = false end
            error("limb slot broke")
        end
        world.limb_reads = world.limb_reads + 1
        return limbs[SLOT_NAME[slot]]
    end
    character.Inventory = inventory
    return character
end

-- The game equips the worn side's Wearable only: its glow gets the forearm's body, the other none.
local function wear(character, arm, side)
    character.Inventory.limbs[side .. "HandProsthetic"] = arm
    arm.ParentInventory = character.Inventory
    for glow_side, glow in pairs(arm.glows or {}) do
        glow.ParentBody = glow_side == side and { Enabled = true } or nil
    end
end

local function take_off(character, arm, side)
    -- The arm's tool goes back into the arm as the game's unequip does.
    local held = character.Inventory.limbs[side .. "Hand"]
    if held ~= nil then
        character.Inventory.limbs[side .. "Hand"] = nil
        for i = 1, arm.OwnInventory.Capacity do
            if arm.OwnInventory.slots[i] == nil then
                arm.OwnInventory.slots[i] = held
                break
            end
        end
    end
    character.Inventory.limbs[side .. "HandProsthetic"] = nil
    arm.ParentInventory = nil
    for _, glow in pairs(arm.glows or {}) do glow.ParentBody = nil end
end

-- The wearer switches the arm to the tool in `slot` (1-based): it moves to the arm's hand.
local function hold(character, arm, slot, side)
    local tool = arm.OwnInventory.slots[slot]
    arm.OwnInventory.slots[slot] = nil
    character.Inventory.limbs[side .. "Hand"] = tool
    tool.ParentInventory = character.Inventory
    return tool
end

-- Back to the bare hand: the tool returns to its slot.
local function stow(character, arm, slot, side)
    local tool = character.Inventory.limbs[side .. "Hand"]
    character.Inventory.limbs[side .. "Hand"] = nil
    arm.OwnInventory.slots[slot] = tool
    tool.ParentInventory = arm.OwnInventory
end

local function lit(tool)
    return tool.beam ~= nil and tool.beam.IsOn == true
end

-- The arm's own glows that are on, as their sides ("Left", "Right", "Left,Right" or "").
local function lit_glows(arm)
    local out = {}
    for _, side in ipairs({ "Left", "Right" }) do
        if arm.glows and arm.glows[side] and arm.glows[side].IsOn == true then out[#out + 1] = side end
    end
    return table.concat(out, ",")
end

-- The tools of an arm whose beam is on, as "slot:identifier" (wherever the tool is).
local function lit_tools(arm)
    local out = {}
    for i, tool in ipairs(arm.tools) do
        if lit(tool) then out[#out + 1] = i .. ":" .. tool.Prefab.Identifier end
    end
    return table.concat(out, ",")
end

-- Networking (see the header) -------------------------------------------------------------------------

local function new_message(name)
    local message = { name = name, values = {}, read_at = 0 }
    message.WriteUInt16 = function(value) message.values[#message.values + 1] = { "u16", value } end
    message.WriteBoolean = function(value) message.values[#message.values + 1] = { "bool", value } end
    local function read(kind)
        message.read_at = message.read_at + 1
        local entry = message.values[message.read_at]
        assert(entry ~= nil and entry[1] == kind, "read " .. kind .. " past what was written")
        return entry[2]
    end
    message.ReadUInt16 = function() return read("u16") end
    message.ReadBoolean = function() return read("bool") end
    return message
end

local function install_networking()
    Networking = {
        Start = function(...)
            local n = select("#", ...)
            check("Networking.Start gets the message name", n == 1, "got " .. n)
            local name = ...
            return new_message(name)
        end,
        Receive = function(name, fn)
            if world.receive_throws then error("no networking here") end
            world.receivers[world.side] = world.receivers[world.side] or {}
            world.receivers[world.side][name] = fn
        end,
        Send = function(...)
            local n = select("#", ...)
            if n == 2 then -- a client to the server
                local message, delivery = ...
                eq("client send is reliable", delivery, DeliveryMethod.Reliable)
                world.sent[#world.sent + 1] = { from = "client", message = message }
                local handler = (world.receivers.server or {})[message.name]
                if handler and world.deliver ~= false then
                    world.in_server = true
                    handler(message, world.sender)
                    world.in_server = false
                end
            else -- the server to one client
                check("server Send gets message, connection and delivery", n == 3, "got " .. n)
                local message, connection, delivery = ...
                if world.server_send_throws then error("send failed") end
                eq("server send is reliable", delivery, DeliveryMethod.Reliable)
                world.sent[#world.sent + 1] = { from = "server", message = message, to = connection }
                local handler = (world.receivers.client or {})[message.name]
                if handler and world.deliver ~= false then
                    local was = world.in_server
                    world.in_server = false -- the answer runs on the client
                    handler(message)
                    world.in_server = was
                end
            end
        end,
    }
    DeliveryMethod = { Reliable = "Reliable" }
end

-- Loading ---------------------------------------------------------------------------------------------

local stub_globals = {
    "CLIENT", "SERVER", "Game", "Hook", "Item", "InvSlotType", "Character", "Networking", "DeliveryMethod",
    "TextManager", "ArmWheel", "LuaUserData", "Entity", "ItemPrefab",
}

local function install_stubs()
    next_id = 100
    world = {
        hooks = {}, items = {}, logs = {}, receivers = {}, sent = {}, light_writes = 0, providers = {},
        limb_reads = 0,
        side = "server", round_started = true,
    }
    Game = setmetatable({ Paused = false, IsMultiplayer = false }, {
        __index = function(_, key) if key == "RoundStarted" then return world.round_started end end,
    })
    Hook = {
        Add = function(event, name, fn)
            if world.hook_throws then error("hook refused") end
            world.hooks[world.side] = world.hooks[world.side] or {}
            world.hooks[world.side][event] = world.hooks[world.side][event] or {}
            world.hooks[world.side][event][name] = fn
        end,
    }
    Item = setmetatable({}, {
        __index = function(_, key)
            if key ~= "ItemList" then return nil end
            if world.item_list_throws then error("item list broke") end
            return game_list(world.items)
        end,
    })
    InvSlotType = {}
    for name, value in pairs(SLOT) do InvSlotType[name] = value end
    Character = setmetatable({}, { __index = function(_, key)
        if key == "Controlled" and not world.in_server then return world.controlled end
    end })
    TextManager = { Get = function(key) return { Value = (world.texts or {})[key] or "" } end }
    ArmWheel = {
        VERSION = 3,
        add_light_provider = function(name, provider)
            world.providers[name] = provider
            return true
        end,
    }
    install_networking()
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

-- Loads core, auto hand and the arm light into a fresh ProstheticsPlus and installs the light for
-- one process: "sp" (single player), "server" (a server process) or "client" (a multiplayer client).
local function load_light(kind)
    ProstheticsPlus = { Path = mod_dir, VERSION = "test" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    for _, file in ipairs({ "core.lua", "autohand.lua", "quality.lua", "armlight.lua", "battery.lua" }) do
        assert(loadfile(mod_dir .. "/Lua/" .. file))()
    end
    ProstheticsPlus.reset_state()
    world.side = kind == "client" and "client" or "server"
    local AL = ProstheticsPlus.ArmLight
    AL.install(kind ~= "client", kind ~= "server")
    return AL, ProstheticsPlus
end

local function logs_matching(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

-- Runs a process's think hooks for `seconds` of game time, in 0.05 s frames.
local function think(seconds, side)
    local hooks = ((world.hooks[side or "server"] or {}).think) or {}
    local steps = math.floor(seconds / 0.05 + 0.5)
    world.in_server = world.mp == true and (side or "server") == "server"
    for _ = 1, steps do
        for _, fn in pairs(hooks) do fn(0.05) end
    end
    world.in_server = false
end

local function fire(event, side)
    world.in_server = world.mp == true and (side or "server") == "server"
    for _, fn in pairs(((world.hooks[side or "server"] or {})[event]) or {}) do fn() end
    world.in_server = false
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

-- A single-player world: a player wearing a utility arm on the left, holding the tool in `slot`.
local function sp_world(slot, charge)
    install_stubs()
    local AL = load_light("sp")
    local player = new_character()
    world.controlled = player
    local arm = new_arm(charge == nil and 100 or charge)
    wear(player, arm, "Left")
    if slot then hold(player, arm, slot, "Left") end
    return AL, arm, player
end

-- Single player: the switch, the beams and the battery --------------------------------------------------

test("idle: the think reads nothing while no arm's light is wanted", function()
    local _, arm = sp_world(4)
    world.limb_throws = true -- any read of the world would raise
    think(5)
    eq("no beam written", world.light_writes, 0)
    eq("no off line", logs_matching("arm light off"), 0)
    eq("battery untouched", arm.flashlight.battery.Condition, 100)
end)

test("the provider is registered, and answers only for an arm the controlled character wears", function()
    local AL, arm, player = sp_world(4)
    local provider = world.providers.ProstheticsPlus
    check("registered with the wheel", provider ~= nil)
    eq("off by default", provider.state(arm), false)
    local stranger = new_character()
    world.controlled = stranger
    eq("someone else's arm: no slice", provider.state(arm), nil)
    world.controlled = player
    local loose = new_arm(100)
    eq("an arm nobody wears: no slice", provider.state(loose), nil)
    local blade = new_item("armbladeprosthetic_crude", {})
    wear(player, blade, "Right")
    eq("another prosthetic: no slice", provider.state(blade), nil)
    eq("nothing wanted", next(AL.wanted), nil)
end)

test("light wanted with a charged battery lights exactly the held tool's beam and drains the battery", function()
    local AL, arm = sp_world(4)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    eq("now wanted", provider.state(arm), true)
    think(0.05)
    eq("the cutter's beam only", lit_tools(arm), "4:utilityarm_plasmacutter")
    think(10)
    -- The beam was lit from the first pass; 10 s more at 0.2 condition per second, counted up to the
    -- last pass (passes come every AL.TICK, about a quarter second).
    local drained = 100 - arm.flashlight.battery.Condition
    check("drained at the flashlight's rate", drained <= 0.2 * 10 + 1e-6 and drained >= 0.2 * (10 - 0.35),
        "drained " .. drained)
    eq("the flashlight's own lights untouched", arm.flashlight.Components[2].IsOn, false)
    provider.toggle(arm)
    eq("off again", provider.state(arm), false)
    eq("the beam off at once", lit_tools(arm), "")
    eq("nothing wanted", next(AL.wanted), nil)
    local before = arm.flashlight.battery.Condition
    think(5)
    eq("no drain while off", arm.flashlight.battery.Condition, before)
end)

test("no battery, or an empty one: nothing lit and the slice says no battery", function()
    local _, arm = sp_world(4, 0)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(2)
    eq("empty battery: nothing lit", lit_tools(arm), "")
    local on, hint = provider.state(arm)
    eq("still wanted", on, true)
    eq("the hint", hint, "no battery")
    world.texts = { ["prostheticsplus.light.nobattery"] = "kein Akku" }
    on, hint = provider.state(arm)
    eq("the hint from the texts", hint, "kein Akku")
    arm.flashlight.OwnInventory.slots[1] = nil
    think(1)
    eq("no battery: nothing lit", lit_tools(arm), "")
    eq("empty battery untouched", arm.flashlight.battery.Condition, 0)
end)

test("a fresh battery brings the beam back without a new switch; a battery taken out puts it out", function()
    local _, arm = sp_world(5, 0.1)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.05)
    eq("lit on the last charge", lit_tools(arm), "5:utilityarm_crowbar")
    think(1)
    eq("ran out: out", lit_tools(arm), "")
    eq("not below empty", arm.flashlight.battery.Condition, 0)
    local fresh = new_item("batterycell", {})
    fresh.Condition = 100
    arm.flashlight.OwnInventory.slots[1] = fresh
    think(0.3)
    eq("a fresh battery: lit again", lit_tools(arm), "5:utilityarm_crowbar")
    arm.flashlight.OwnInventory.slots[1] = nil
    think(0.3)
    eq("taken out: out", lit_tools(arm), "")
    eq("still wanted", provider.state(arm), true)
end)

test("bare hand: the worn side's glow lights and drains; no tool beam, the other side dark", function()
    local _, arm = sp_world(nil)
    local provider = world.providers.ProstheticsPlus
    eq("the slice is offered off in the bare hand", provider.state(arm), false)
    eq("and not dimmed: the stowed flashlight's battery counts", select(2, provider.state(arm)), nil)
    provider.toggle(arm)
    think(0.05)
    eq("the left glow only", lit_glows(arm), "Left")
    eq("no tool beam", lit_tools(arm), "")
    think(10)
    local drained = 100 - arm.flashlight.battery.Condition
    check("drained at the flashlight's rate", drained <= 0.2 * 10 + 1e-6 and drained >= 0.2 * (10 - 0.35),
        "drained " .. drained)
    eq("no hint while lit", select(2, provider.state(arm)), nil)
    provider.toggle(arm)
    eq("off at once", lit_glows(arm), "")
    local before = arm.flashlight.battery.Condition
    think(2)
    eq("no drain while off", arm.flashlight.battery.Condition, before)
end)

test("bare hand on the right arm: only the right glow, also on an arm that lists its right Wearable first", function()
    for _, order in ipairs({ { "Left", "Right" }, { "Right", "Left" } }) do
        install_stubs()
        load_light("sp")
        local player = new_character()
        world.controlled = player
        local arm = new_arm(100, nil, order)
        wear(player, arm, "Right")
        world.providers.ProstheticsPlus.toggle(arm)
        think(0.3)
        eq("the right glow only (" .. order[1] .. " first)", lit_glows(arm), "Right")
        think(1)
        check("and drained", arm.flashlight.battery.Condition < 100)
    end
end)

test("no side equipped by the game (no ParentBody): nothing lit, nothing drained", function()
    local _, arm = sp_world(nil)
    arm.glows.Left.ParentBody = nil
    world.providers.ProstheticsPlus.toggle(arm)
    think(2)
    eq("dark", lit_glows(arm), "")
    eq("no drain", arm.flashlight.battery.Condition, 100)
end)

test("bare hand with no battery, or an empty one: the glow stays dark; a fresh one lights it", function()
    local _, arm = sp_world(nil, 0)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(1)
    eq("empty: dark", lit_glows(arm), "")
    eq("the slice says no battery", select(2, provider.state(arm)), "no battery")
    eq("empty battery untouched", arm.flashlight.battery.Condition, 0)
    arm.flashlight.OwnInventory.slots[1] = nil
    think(0.3)
    eq("none: dark", lit_glows(arm), "")
    local fresh = new_item("batterycell", {})
    fresh.Condition = 0.1
    arm.flashlight.OwnInventory.slots[1] = fresh
    think(0.3)
    eq("a fresh battery: lit with no new switch", lit_glows(arm), "Left")
    think(1)
    eq("ran out: dark", lit_glows(arm), "")
    eq("not below empty", fresh.Condition, 0)
end)

test("a tool out puts the glow out and lights the tool; back to the bare hand, the glow again", function()
    local _, arm, player = sp_world(nil)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("bare hand: glow", lit_glows(arm) .. "|" .. lit_tools(arm), "Left|")
    hold(player, arm, 4, "Left")
    think(0.3)
    eq("cutter out: its beam, no glow", lit_glows(arm) .. "|" .. lit_tools(arm), "|4:utilityarm_plasmacutter")
    stow(player, arm, 4, "Left")
    think(0.3)
    eq("back: the glow, no beam", lit_glows(arm) .. "|" .. lit_tools(arm), "Left|")
    hold(player, arm, 6, "Left")
    think(0.3)
    eq("flashlight mode: neither", lit_glows(arm) .. "|" .. lit_tools(arm), "|")
    local before = arm.flashlight.battery.Condition
    think(2)
    eq("and nothing drained here", arm.flashlight.battery.Condition, before)
end)

test("flashlight mode: no beam and no drain here (the vanilla flashlight drains itself)", function()
    local _, arm = sp_world(6)
    local provider = world.providers.ProstheticsPlus
    eq("the slice works in flashlight mode", provider.state(arm), false)
    provider.toggle(arm)
    think(5)
    eq("nothing lit", lit_tools(arm), "")
    eq("and the arm's glow dark", lit_glows(arm), "")
    eq("no drain by the script", arm.flashlight.battery.Condition, 100)
    eq("no hint: the held flashlight has charge", select(2, provider.state(arm)), nil)
end)

test("a tool switch moves the beam; stowed tools are dark; the screwdriver and wrench glow", function()
    local _, arm, player = sp_world(4)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("cutter lit", lit_tools(arm), "4:utilityarm_plasmacutter")
    stow(player, arm, 4, "Left")
    think(0.3)
    eq("bare hand: no beam, the glow", lit_tools(arm) .. "|" .. lit_glows(arm), "|Left")
    hold(player, arm, 3, "Left")
    think(0.3)
    eq("the welder lit", lit_tools(arm), "3:utilityarm_weldingtool")
    stow(player, arm, 3, "Left")
    hold(player, arm, 1, "Left")
    think(0.3)
    eq("the screwdriver lit", lit_tools(arm), "1:utilityarm_screwdriver")
    local before = arm.flashlight.battery.Condition
    think(2)
    check("and drained", arm.flashlight.battery.Condition < before)
    stow(player, arm, 1, "Left")
    hold(player, arm, 2, "Left")
    think(0.3)
    eq("the wrench lit", lit_tools(arm), "2:utilityarm_wrench")
end)

test("another arm's tools stay dark", function()
    local _, left, player = sp_world(4)
    local right = new_medic_arm(100)
    wear(player, right, "Right")
    hold(player, right, 2, "Right")
    world.providers.ProstheticsPlus.toggle(left)
    think(1)
    eq("the left arm's cutter lit", lit_tools(left), "4:utilityarm_plasmacutter")
    eq("the right arm's gun dark", lit_tools(right), "")
    eq("and its glows dark", lit_glows(right), "")
    eq("the right arm's battery untouched", right.flashlight.battery.Condition, 100)
    world.providers.ProstheticsPlus.toggle(right)
    think(1)
    eq("each arm lights its own", lit_tools(left) .. "|" .. lit_tools(right), "4:utilityarm_plasmacutter|2:medicarm_syringegun")
    check("each arm drains its own battery", left.flashlight.battery.Condition < 100 and right.flashlight.battery.Condition < 100)
end)

test("a tool of another arm in this arm's hand stays dark; the arm glows as with any item in the hand", function()
    local _, arm, player = sp_world(nil)
    local medic = new_medic_arm(100)
    local gun = medic.OwnInventory.slots[2]
    medic.OwnInventory.slots[2] = nil
    player.Inventory.limbs.LeftHand = gun -- not the utility arm's own tool (a bot's mix-up)
    world.providers.ProstheticsPlus.toggle(arm)
    think(1)
    eq("the medic arm's gun dark", gun.beam.IsOn, false)
    eq("the arm glows", lit_glows(arm), "Left")
    check("its own battery drained", arm.flashlight.battery.Condition < 100)
    eq("not the other arm's", medic.flashlight.battery.Condition, 100)
end)

test("a picked-up item in the arm's hand (auto hand stowed the tool): the arm glows", function()
    local _, arm, player = sp_world(nil)
    local crate = new_item("metalcrate", {})
    player.Inventory.limbs.LeftHand = crate
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("the glow", lit_glows(arm), "Left")
    player.Inventory.limbs.LeftHand = nil
    hold(player, arm, 4, "Left")
    think(0.3)
    eq("the tool back: its beam, no glow", lit_glows(arm) .. "|" .. lit_tools(arm), "|4:utilityarm_plasmacutter")
end)

test("the arm taken off, or its wearer dead: every beam out and the switch forgotten", function()
    local AL, arm, player = sp_world(4)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.3)
    eq("lit", lit_tools(arm), "4:utilityarm_plasmacutter")
    take_off(player, arm, "Left")
    think(0.3)
    eq("off with the arm", lit_tools(arm), "")
    eq("forgotten", AL.wanted[arm.ID], nil)
    wear(player, arm, "Left")
    hold(player, arm, 4, "Left")
    think(0.3)
    eq("worn again: still off", lit_tools(arm), "")
    eq("and the slice says off", provider.state(arm), false)
    provider.toggle(arm)
    think(0.3)
    eq("lit again", lit_tools(arm), "4:utilityarm_plasmacutter")
    player.IsDead = true
    think(0.3)
    eq("dead: out", lit_tools(arm), "")
    eq("dead: forgotten", AL.wanted[arm.ID], nil)
end)

test("bare hand: the arm taken off, worn by another or its wearer dead puts the glow out and forgets the switch", function()
    local AL, arm, player = sp_world(nil)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.3)
    eq("lit", lit_glows(arm), "Left")
    -- Taken off, the glow's ParentBody left as it was: the script puts it out, not the stub.
    player.Inventory.limbs.LeftHandProsthetic = nil
    arm.ParentInventory = nil
    think(0.3)
    eq("taken off: out", lit_glows(arm), "")
    eq("forgotten", AL.wanted[arm.ID], nil)
    wear(player, arm, "Left")
    think(0.3)
    eq("worn again: still off", lit_glows(arm), "")
    provider.toggle(arm)
    think(0.3)
    eq("lit again", lit_glows(arm), "Left")
    take_off(player, arm, "Left")
    local other = new_character()
    wear(other, arm, "Right")
    think(0.3)
    eq("worn by another: both out", lit_glows(arm), "")
    eq("forgotten for the new wearer", AL.wanted[arm.ID], nil)
    take_off(other, arm, "Right")
    wear(player, arm, "Left")
    provider.toggle(arm)
    think(0.3)
    eq("lit once more", lit_glows(arm), "Left")
    player.IsDead = true
    think(0.3)
    eq("dead: out", lit_glows(arm), "")
    eq("dead: forgotten", AL.wanted[arm.ID], nil)
    local before = arm.flashlight.battery.Condition
    think(2)
    eq("no drain after", arm.flashlight.battery.Condition, before)
end)

test("an arm worn by someone else since the switch is put out and forgotten", function()
    local AL, arm, player = sp_world(4)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    take_off(player, arm, "Left")
    local other = new_character()
    wear(other, arm, "Right")
    hold(other, arm, 4, "Right")
    think(0.3)
    eq("dark for the new wearer", lit_tools(arm), "")
    eq("forgotten", AL.wanted[arm.ID], nil)
end)

test("an arm put in a crate while its light is wanted: out and forgotten, the light stays on for others", function()
    local AL, arm, player = sp_world(4)
    local provider = world.providers.ProstheticsPlus
    local other = new_character()
    local second = new_arm(100)
    wear(other, second, "Right")
    hold(other, second, 5, "Right")
    provider.toggle(arm)
    world.controlled = other
    provider.toggle(second)
    world.controlled = player
    think(0.3)
    eq("both lit", lit_tools(arm) .. "|" .. lit_tools(second), "4:utilityarm_plasmacutter|5:utilityarm_crowbar")
    take_off(player, arm, "Left")
    local crate = new_container_inventory(8)
    put_in(crate, arm)
    think(0.3)
    eq("the light stays on", AL.enabled, true)
    eq("no off line", logs_matching("arm light off"), 0)
    eq("the crated arm's beams out", lit_tools(arm), "")
    eq("its switch forgotten", AL.wanted[arm.ID], nil)
    eq("the other wearer's beam still lit", lit_tools(second), "5:utilityarm_crowbar")
    check("and still wanted", AL.wanted[second.ID] ~= nil)
    eq("no slice for the crated arm", provider.state(arm), nil)
    eq("worn by nobody", AL.worn(arm), nil)
end)

test("switched off between passes: the battery is charged for the time lit, once", function()
    local AL, arm = sp_world(4)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.05) -- the first pass lights the cutter
    eq("lit", lit_tools(arm), "4:utilityarm_plasmacutter")
    eq("nothing charged yet", arm.flashlight.battery.Condition, 100)
    think(0.2) -- lit, and the next pass not due yet
    provider.toggle(arm)
    local drained = 100 - arm.flashlight.battery.Condition
    check("charged for the 0.2 s lit since the last pass", math.abs(drained - 0.2 * 0.2) < 1e-9, "drained " .. drained)
    eq("forgotten", AL.wanted[arm.ID], nil)
    local after = arm.flashlight.battery.Condition
    think(1)
    eq("not charged again while off", arm.flashlight.battery.Condition, after)
    provider.toggle(arm)
    think(0.05)
    eq("lit again", lit_tools(arm), "4:utilityarm_plasmacutter")
    eq("the next pass charges nothing twice", arm.flashlight.battery.Condition, after)
end)

test("an arm taken off between passes: the battery is charged for the time lit before it is forgotten", function()
    local AL, arm, player = sp_world(4)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.05)
    eq("lit", lit_tools(arm), "4:utilityarm_plasmacutter")
    take_off(player, arm, "Left")
    think(0.3) -- the next pass drops it
    eq("forgotten", AL.wanted[arm.ID], nil)
    eq("out", lit_tools(arm), "")
    local drained = 100 - arm.flashlight.battery.Condition
    check("charged for the pass it was lit", drained >= 0.2 * 0.25 - 1e-9 and drained <= 0.2 * 0.3 + 1e-9,
        "drained " .. drained)
    local after = arm.flashlight.battery.Condition
    think(2)
    eq("never charged again", arm.flashlight.battery.Condition, after)
end)

test("a paused game drains nothing and changes nothing", function()
    local _, arm = sp_world(4)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    local before = arm.flashlight.battery.Condition
    Game.Paused = true
    think(30)
    eq("no drain while paused", arm.flashlight.battery.Condition, before)
    Game.Paused = false
    think(1)
    local drained = before - arm.flashlight.battery.Condition
    -- One second of play, plus the lit time between the last pass and the pause (under one pass).
    check("drains again", drained <= 0.2 * (1 + 0.35) and drained >= 0.2 * (1 - 0.35), "drained " .. drained)
end)

test("round end and round start put every beam out and forget every switch", function()
    local AL, arm = sp_world(4)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    local stray = new_tool("diverarm_knife")
    stray.beam.IsOn = true -- a beam saved lit
    fire("roundEnd")
    eq("the arm's beam out", lit_tools(arm), "")
    eq("a stray beam out", stray.beam.IsOn, false)
    eq("forgotten", next(AL.wanted), nil)
    stray.beam.IsOn = true
    fire("roundStart")
    eq("round start: out", stray.beam.IsOn, false)
    local ids = {}
    for id in pairs(AL.BEAM_TOOLS) do ids[#ids + 1] = id end
    table.sort(ids)
    eq("every beam tool is scanned", table.concat(ids, ","),
        "armblade_blade,diverarm_flarelauncher,diverarm_harpoongun,diverarm_knife,diverarm_sonar,flamerarm_flamer,"
        .. "kinetichammer,medicarm_advancedsyringegun,medicarm_bonesaw,medicarm_pouch,medicarm_syringegun,"
        .. "prosthetic_propulsionarm_propulsionitem,prosthetichmgarm_hmg,securityarm_stunbaton,steamcannonarm_cannon,"
        .. "utilityarm_crowbar,utilityarm_plasmacutter,utilityarm_screwdriver,utilityarm_weldingtool,utilityarm_wrench")
    local strays = {}
    for i, id in ipairs(ids) do
        strays[i] = new_tool(id)
        strays[i].beam.IsOn = true
    end
    fire("roundEnd")
    for i, id in ipairs(ids) do eq("out at round end: " .. id, strays[i].beam.IsOn, false) end
end)

test("round end and round start put out every arm's glows, worn or not; another mod's item is left alone", function()
    local AL, arm = sp_world(nil)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("lit", lit_glows(arm), "Left")
    local loose = new_medic_arm(100) -- on a shelf, a glow saved lit (the old build's forearm light too)
    loose.glows.Right.IsOn = true
    local foreign_components = {}
    local foreign = new_item("othermod_arm", foreign_components)
    local foreign_light = new_light("armlightbeam")
    foreign_components[1] = foreign_light
    foreign_light.IsOn = true
    fire("roundEnd")
    eq("the worn arm's glow out", lit_glows(arm), "")
    eq("the loose arm's glow out", lit_glows(loose), "")
    eq("another mod's item left alone", foreign.Components[1].IsOn, true)
    eq("forgotten", next(AL.wanted), nil)
    loose.glows.Left.IsOn = true
    arm.glows.Right.IsOn = true
    fire("roundStart")
    eq("round start: out", lit_glows(loose) .. "|" .. lit_glows(arm), "|")
end)

test("a script load mid-round puts out an arm's glow saved lit", function()
    install_stubs()
    local arm = new_arm(100, "diverarmprosthetic")
    arm.glows.Left.IsOn = true
    arm.glows.Right.IsOn = true
    load_light("sp")
    eq("out", lit_glows(arm), "")
end)

test("an engine failure in the bare hand puts the glow out and turns the light off", function()
    local AL, arm = sp_world(nil)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("lit before the failure", lit_glows(arm), "Left")
    world.inventory_throws = true
    think(0.3)
    eq("one line", logs_matching("[ProstheticsPlus] arm light off: "), 1)
    eq("off", AL.enabled, false)
    eq("the glow put out", lit_glows(arm), "")
end)

test("a failure with the item list broken too: the wanted arm's glow is still put out", function()
    local AL, arm = sp_world(nil)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("lit before the failure", lit_glows(arm), "Left")
    world.inventory_throws = true
    world.item_list_throws = true
    think(0.3)
    eq("off", AL.enabled, false)
    eq("the glow put out by the arm's own pass", lit_glows(arm), "")
end)

test("a removed arm is forgotten and left alone", function()
    local AL, arm = sp_world(nil)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("lit", lit_glows(arm), "Left")
    local writes = world.light_writes
    local charge = arm.flashlight.battery.Condition
    arm.Removed = true
    think(1)
    eq("forgotten", AL.wanted[arm.ID], nil)
    eq("no light of a removed item is written", world.light_writes, writes)
    check("at most one step of drain", charge - arm.flashlight.battery.Condition <= 0.2 * 0.3 + 1e-6)
    eq("still on", AL.enabled, true)
end)

test("components and the item list as registered lists: the beam is found, lit and put out", function()
    local _, arm = sp_world(4)
    world.registered_lists = true
    check("components reach Lua as userdata", type(arm.Components) == "userdata")
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.3)
    eq("the cutter's beam lit", lit_tools(arm), "4:utilityarm_plasmacutter")
    local stray = new_tool("diverarm_knife")
    stray.beam.IsOn = true
    fire("roundEnd")
    eq("round end: the arm's beam out", lit_tools(arm), "")
    eq("round end: a stray beam out, found in the item list", stray.beam.IsOn, false)
    eq("nothing logged", logs_matching("could not read"), 0)
end)

test("round end puts out every package tool's beam, also one missing from the beam table", function()
    local AL = sp_world(4)
    AL.BEAM_TOOLS.diverarm_knife = nil -- a beam tool added to the items but not to the table
    local knife = new_tool("diverarm_knife")
    knife.beam.IsOn = true
    AL.BEAM_TOOLS.utilityarm_screwdriver = nil -- another, from another arm
    local screwdriver = new_tool("utilityarm_screwdriver")
    screwdriver.beam.IsOn = true
    local foreign = new_tool("othermod_tool") -- not a tool of the package's arms: not looked at
    foreign.beam.IsOn = true
    fire("roundEnd")
    eq("the knife out", knife.beam.IsOn, false)
    eq("the screwdriver out", screwdriver.beam.IsOn, false)
    eq("another mod's item left alone", foreign.beam.IsOn, true)
end)

test("a script load mid-round puts out a beam left lit", function()
    install_stubs()
    local stray = new_tool("medicarm_pouch")
    stray.beam.IsOn = true
    load_light("sp")
    eq("out", stray.beam.IsOn, false)
    install_stubs()
    world.round_started = false
    stray = new_tool("medicarm_pouch")
    stray.beam.IsOn = true
    load_light("sp")
    eq("no round: left for the round start", stray.beam.IsOn, true)
end)

test("an engine failure logs one line, puts the beams out and turns the light off", function()
    local AL, arm = sp_world(4)
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.3)
    eq("lit before the failure", lit_tools(arm), "4:utilityarm_plasmacutter")
    world.inventory_throws = true
    think(0.3)
    eq("one line", logs_matching("[ProstheticsPlus] arm light off: "), 1)
    check("with the error", logs_matching("inventory broke") == 1)
    eq("off", AL.enabled, false)
    eq("the beam put out although the same call keeps failing", lit_tools(arm), "")
    local stray = new_tool("utilityarm_crowbar")
    stray.beam.IsOn = true -- a beam lit before the failure, somewhere the arm does not reach
    fire("roundEnd")
    eq("a round change while off still puts beams out", stray.beam.IsOn, false)
    world.inventory_throws = false
    think(5)
    eq("still one line", logs_matching("arm light off"), 1)
    -- Never nil here: the wheel would then switch the arm's own glows itself (Lua/armwheel.lua light_entry).
    local on, hint = provider.state(arm)
    eq("the slice stays, off and dimmed", tostring(on) .. "|" .. tostring(hint), "false|not available")
end)

test("after a failure the slice does nothing: no glow lit, no battery used", function()
    local AL, arm = sp_world(nil)
    local provider = world.providers.ProstheticsPlus
    AL.fail("test failure")
    world.texts = { ["prostheticsplus.light.unavailable"] = "nicht verfuegbar" }
    local on, hint = provider.state(arm)
    eq("off, with the hint from the texts", tostring(on) .. "|" .. tostring(hint), "false|nicht verfuegbar")
    local writes = world.light_writes
    provider.toggle(arm)
    think(2)
    eq("still off", provider.state(arm), false)
    eq("no glow lit", lit_glows(arm), "")
    eq("no light written", world.light_writes, writes)
    eq("no battery used", arm.flashlight.battery.Condition, 100)
    world.controlled = new_character()
    eq("nil for an arm the controlled character does not wear", provider.state(arm), nil)
end)

test("a Security Arm's gun beam: the slice never lights it in the bare hand; the provider answers after failures",
    function()
    install_stubs()
    local AL = load_light("sp")
    local player = new_character()
    world.controlled = player
    local components = { { Name = "Wearable" }, { Name = "Wearable" } }
    local arm = new_item("securityarmprosthetic", components)
    add_glows(arm, components)
    local beam, beam_raw = new_light("armlightgunbeam") -- directly under the item (Items/securityarm.xml)
    components[#components + 1] = beam
    arm.OwnInventory = new_inventory(3, arm)
    arm.flashlight = new_flashlight(100)
    arm.OwnInventory.slots[2] = arm.flashlight
    arm.flashlight.ParentInventory = arm.OwnInventory
    wear(player, arm, "Left")
    local provider = world.providers.ProstheticsPlus
    eq("two glows only", #AL.glows_of(arm), 2)
    eq("its gun beam found", AL.gun_beam_of(arm), beam)
    check("answers for the worn arm (the wheel's fallback is never used)", provider.state(arm) ~= nil)
    provider.toggle(arm)
    think(1)
    eq("bare hand: the worn glow, no gun beam", lit_glows(arm) .. "|" .. tostring(beam_raw.IsOn), "Left|false")
    AL.gun_fail("test")
    eq("one gun beam line", logs_matching("arm light gun beam off: test"), 1)
    check("still answers after a gun beam failure", provider.state(arm) ~= nil)
    think(1)
    eq("the glow goes on", lit_glows(arm), "Left")
    AL.fail("test")
    check("still answers after an arm light failure", provider.state(arm) ~= nil)
    provider.toggle(arm)
    think(1)
    eq("the gun beam never lit", beam_raw.IsOn, false)
    eq("its body never set", beam_raw.ParentBody, nil)
end)

test("a provider state that raises answers off with the hint and turns the light off, once", function()
    local AL, arm = sp_world(nil)
    local provider = world.providers.ProstheticsPlus
    world.inventory_throws = true -- the battery read inside state raises
    local ok, on, hint = pcall(provider.state, arm)
    check("state does not raise", ok, tostring(on))
    eq("off, dimmed", tostring(on) .. "|" .. tostring(hint), "false|not available")
    eq("one line", logs_matching("[ProstheticsPlus] arm light off: "), 1)
    check("with the error", logs_matching("inventory broke") == 1)
    eq("off", AL.enabled, false)
    world.inventory_throws = false
    provider.toggle(arm)
    think(1)
    eq("the switch does nothing", lit_glows(arm), "")
    eq("no battery used", arm.flashlight.battery.Condition, 100)
end)

test("a worn-slot read that fails is a failure, not an arm nobody wears: never nil for the wheel's fallback", function()
    for _, failed_before in ipairs({ false, true }) do
        local AL, arm, player = sp_world(nil)
        if failed_before then AL.fail("test") end
        local provider = world.providers.ProstheticsPlus
        local read = player.Inventory.IsInLimbSlot
        player.Inventory.IsInLimbSlot = function() error("slot broke") end
        local on, hint = provider.state(arm)
        eq("off, dimmed", tostring(on) .. "|" .. tostring(hint), "false|not available")
        player.Inventory.IsInLimbSlot = read
        provider.toggle(arm)
        think(1)
        eq("dark", lit_glows(arm), "")
        eq("one off line", logs_matching("arm light off: "), 1)
    end
end)

test("a state read that raises inside the toggle switches nothing on, though the next read would work", function()
    local AL, arm = sp_world(nil)
    world.inventory_throws = "once"
    world.providers.ProstheticsPlus.toggle(arm)
    eq("the read raised", world.inventory_throws, false)
    eq("off, one line", tostring(AL.enabled) .. "|" .. logs_matching("arm light off: "), "false|1")
    eq("nothing wanted", next(AL.wanted), nil)
    think(1)
    eq("dark", lit_glows(arm), "")
    eq("no battery used", arm.flashlight.battery.Condition, 100)
end)

test("a pass every quarter second, not every frame", function()
    local _, arm = sp_world(4)
    world.providers.ProstheticsPlus.toggle(arm)
    think(0.05)
    world.limb_reads = 0
    think(1)
    check("about four passes in a second", world.limb_reads >= 3 and world.limb_reads <= 5, "reads " .. world.limb_reads)
end)

-- Multiplayer: the client asks, the server checks the sender ------------------------------------------

-- A server and a client over the stub network: the player's character wears a utility arm with the
-- cutter out; the server process and the client are separate loads of the scripts.
local function mp_world()
    install_stubs()
    Game.IsMultiplayer = true
    world.mp = true
    local server = load_light("server")
    local client = load_light("client")
    local player = new_character()
    world.controlled = player
    local arm = new_arm(100)
    wear(player, arm, "Left")
    hold(player, arm, 4, "Left")
    world.sender = { Character = player, Connection = "player-connection" }
    return server, client, arm, player
end

test("multiplayer: the slice sends the wanted state, the server lights it and answers", function()
    local server, client, arm = mp_world()
    local provider = world.providers.ProstheticsPlus
    eq("off at first", provider.state(arm), false)
    provider.toggle(arm)
    local ask = (world.sent[1] or {}).message or {}
    eq("one message to the server", ask.name, "ProstheticsPlus.armLight.set")
    eq("the arm and the wanted state", tostring((ask.values[1] or {})[2]) .. "," .. tostring((ask.values[2] or {})[2]),
        arm.ID .. ",true")
    check("the server switched it", server.wanted[arm.ID] ~= nil)
    local answer = world.sent[2] or {}
    eq("answered", (answer.message or {}).name, "ProstheticsPlus.armLight.state")
    eq("to the sender", answer.to, "player-connection")
    eq("the client shows it on", provider.state(arm), true)
    think(0.3, "server")
    eq("lit by the server", lit_tools(arm), "4:utilityarm_plasmacutter")
    eq("the client changes no beam", client.wanted[arm.ID], nil)
    provider.toggle(arm)
    eq("off on the server", server.wanted[arm.ID], nil)
    eq("out at once", lit_tools(arm), "")
    eq("the client shows it off", provider.state(arm), false)
end)

test("multiplayer: a client's switch in the bare hand lights the worn side's glow on the server", function()
    local server, client, arm, player = mp_world()
    stow(player, arm, 4, "Left")
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    check("the server switched it", server.wanted[arm.ID] ~= nil)
    eq("the client shows it on", provider.state(arm), true)
    think(0.3, "server")
    eq("the left glow lit by the server", lit_glows(arm), "Left")
    eq("no beam", lit_tools(arm), "")
    think(1, "server")
    check("drained on the server", arm.flashlight.battery.Condition < 100)
    eq("the client changes no light", client.wanted[arm.ID], nil)
    provider.toggle(arm)
    eq("out at once", lit_glows(arm), "")
end)

test("multiplayer: a client cannot switch a bot's or another player's arm", function()
    local server, _, arm, player = mp_world()
    local bot = new_character({ bot = true })
    local bot_arm = new_arm(100)
    wear(bot, bot_arm, "Right")
    hold(bot, bot_arm, 4, "Right")
    local function forged(target, on)
        local message = Networking.Start("ProstheticsPlus.armLight.set")
        message.WriteUInt16(target.ID)
        message.WriteBoolean(on)
        Networking.Send(message, DeliveryMethod.Reliable)
    end
    local sent_before = #world.sent
    forged(bot_arm, true)
    eq("the bot's arm not switched", server.wanted[bot_arm.ID], nil)
    eq("answered", #world.sent, sent_before + 2)
    eq("answered off", ((world.sent[sent_before + 2] or {}).message or { values = {} }).values[2][2], false)
    local other = new_character()
    local other_arm = new_arm(100)
    wear(other, other_arm, "Left")
    forged(other_arm, true)
    eq("another player's arm not switched", server.wanted[other_arm.ID], nil)
    forged({ ID = 9999 }, true)
    eq("a made-up id: nothing", next(server.wanted), nil)
    think(1, "server")
    eq("the bot's tool dark", lit_tools(bot_arm), "")
    player.IsDead = true
    forged(arm, true)
    eq("a dead sender's own arm: nothing", server.wanted[arm.ID], nil)
    world.sender = { Character = nil, Connection = "spectator" }
    forged(arm, true)
    eq("no character: nothing", server.wanted[arm.ID], nil)
    eq("never an off line", logs_matching("arm light off"), 0)
    world.sender = { Character = new_character(), Connection = "other" }
    Networking.Send(Networking.Start("ProstheticsPlus.armLight.set"), DeliveryMethod.Reliable)
    eq("a message with no data is dropped", next(server.wanted), nil)
    eq("and the light stays on", server.enabled, true)
    eq("still no off line", logs_matching("arm light off"), 0)
end)

test("multiplayer: the server reads the sender, never the controlled character", function()
    local server, _, arm, player = mp_world()
    world.sender = { Character = player, Connection = "player-connection" }
    world.controlled = nil -- the client's own controlled character is not the server's to see
    world.providers.ProstheticsPlus.toggle(arm) -- own_arm needs a controlled character: nothing sent
    eq("nothing sent without a controlled character", #world.sent, 0)
    local message = Networking.Start("ProstheticsPlus.armLight.set")
    message.WriteUInt16(arm.ID)
    message.WriteBoolean(true)
    Networking.Send(message, DeliveryMethod.Reliable)
    check("switched for the sender's own arm", server.wanted[arm.ID] ~= nil)
end)

test("multiplayer: senders without a character or inventory, and odd values, are dropped", function()
    local server, _, arm, player = mp_world()
    eq("no character", server.request({ Character = nil }, arm.ID, true), nil)
    eq("a character without an inventory", server.request({ Character = { ID = 5, IsDead = false } }, arm.ID, true), nil)
    eq("no client at all", server.request(nil, arm.ID, true), nil)
    eq("an id that is no number", server.request({ Character = player }, "x", true), nil)
    local found, state = server.request({ Character = player }, arm.ID, 1)
    check("a state that is no boolean is not on", found == arm and state == false and server.wanted[arm.ID] == nil)
    eq("the light stays on", server.enabled, true)
    eq("no off line", logs_matching("arm light off"), 0)
end)

test("multiplayer: a state read that raises inside the toggle asks the server for nothing", function()
    local server, client, arm = mp_world()
    world.inventory_throws = "once"
    world.providers.ProstheticsPlus.toggle(arm)
    eq("the read raised", world.inventory_throws, false)
    eq("the client's light off", client.enabled, false)
    eq("no message sent", #world.sent, 0)
    eq("the server switched nothing", next(server.wanted), nil)
    think(0.3, "server")
    eq("dark", lit_tools(arm) .. lit_glows(arm), "")
end)

test("multiplayer: a switch-off that fails on the client still puts the arm's glow out", function()
    local server, client, arm, player = mp_world()
    stow(player, arm, 4, "Left")
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.3, "server")
    eq("glowing", lit_glows(arm), "Left")
    world.inventory_throws = "once"
    provider.toggle(arm)
    eq("the client's light off", client.enabled, false)
    eq("the glow out", lit_glows(arm), "")
    eq("the server forgot the switch", server.wanted[arm.ID], nil)
    local charge = arm.flashlight.battery.Condition
    think(1, "server")
    eq("no more drain", arm.flashlight.battery.Condition, charge)
end)

test("multiplayer: a remembered state of another character is not shown", function()
    local _, client, arm, player = mp_world()
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    eq("on for the player", provider.state(arm), true)
    take_off(player, arm, "Left")
    local other = new_character()
    wear(other, arm, "Left")
    world.controlled = other -- before the client think forgets it
    check("still remembered", client.mirror[arm.ID] ~= nil)
    eq("shown off for the new wearer", provider.state(arm), false)
end)

test("multiplayer: the client forgets the state by the server's rule (arm off, wearer dead)", function()
    local server, client, arm, player = mp_world()
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    eq("on", provider.state(arm), true)
    take_off(player, arm, "Left")
    think(0.6, "client")
    think(0.3, "server")
    eq("the server dropped it", server.wanted[arm.ID], nil)
    eq("the client forgot it", client.mirror[arm.ID], nil)
    wear(player, arm, "Left")
    eq("worn again: shows off, as the server has it", provider.state(arm), false)
    provider.toggle(arm)
    eq("on again", provider.state(arm), true)
    fire("roundEnd", "client")
    eq("round end: the client forgets", client.mirror[arm.ID], nil)
end)

test("multiplayer: a lost answer leaves the client's own guess, and the next pick corrects it", function()
    local server, client, arm = mp_world()
    local provider = world.providers.ProstheticsPlus
    world.deliver = false
    provider.toggle(arm)
    eq("the client guesses on", provider.state(arm), true)
    eq("the server never heard", server.wanted[arm.ID], nil)
    world.deliver = true
    provider.toggle(arm) -- asks for off: the server already has it off and says so
    eq("the server says off", provider.state(arm), false)
    provider.toggle(arm)
    eq("on, for real", server.wanted[arm.ID] ~= nil and provider.state(arm), true)
    provider.toggle(arm)
    eq("off, for real", server.wanted[arm.ID] == nil and provider.state(arm), false)
    server.fail("test: the server's light breaks")
    local sent_before = #world.sent
    provider.toggle(arm) -- the client guesses on; the server's light is off and says so
    eq("asked and answered", #world.sent, sent_before + 2)
    eq("the server's light off: the slice reads off after the answer", provider.state(arm), false)
    eq("the server switched nothing", next(server.wanted), nil)
    eq("the client's light still on", client.enabled, true)
end)

test("multiplayer: a refused request is answered off, and the client's guess is corrected", function()
    local server, client, arm, player = mp_world()
    local provider = world.providers.ProstheticsPlus
    local function last_answer()
        local sent = world.sent[#world.sent] or {}
        local values = (sent.message or {}).values or {}
        return tostring(sent.from) .. ">" .. tostring(sent.to) .. ":" .. tostring((values[1] or {})[2]) .. ","
            .. tostring((values[2] or {})[2])
    end
    -- The server sees another character behind this connection: the client's own arm is not the sender's.
    world.sender = { Character = new_character(), Connection = "player-connection" }
    provider.toggle(arm)
    eq("refused: answered off", last_answer(), "server>player-connection:" .. arm.ID .. ",false")
    eq("not switched", server.wanted[arm.ID], nil)
    eq("the client's guess corrected", provider.state(arm), false)
    -- No character behind the connection (a spectator).
    world.sender = { Character = nil, Connection = "spectator" }
    provider.toggle(arm)
    eq("no character: answered off", last_answer(), "server>spectator:" .. arm.ID .. ",false")
    eq("the slice reads off", provider.state(arm), false)
    -- A message that does not read as an ID and a state: no answer, and the light stays on.
    world.sender = { Character = player, Connection = "player-connection" }
    local sent_before = #world.sent
    Networking.Send(Networking.Start("ProstheticsPlus.armLight.set"), DeliveryMethod.Reliable)
    eq("a malformed message is not answered", #world.sent, sent_before + 1)
    eq("the light stays on", server.enabled, true)
    eq("never an off line", logs_matching("arm light off"), 0)
    -- The server's light off and its answer failing: nothing raises.
    server.fail("test: off")
    world.server_send_throws = true
    local ok = pcall(provider.toggle, arm)
    check("a failed answer from a server whose light is off raises nothing", ok)
    eq("the client's light still on", client.enabled, true)
end)

test("multiplayer: a failure on the client asks for its light off, forgets its answers and writes no beam", function()
    local server, client, arm = mp_world()
    local provider = world.providers.ProstheticsPlus
    provider.toggle(arm)
    think(0.3, "server")
    eq("lit by the server", lit_tools(arm), "4:utilityarm_plasmacutter")
    local stray = new_tool("diverarm_knife")
    stray.beam.IsOn = true -- another player's beam, lit by the server
    local writes = world.light_writes
    world.limb_throws = "once"
    think(0.6, "client")
    eq("the client's light off", client.enabled, false)
    eq("one line", logs_matching("arm light off"), 1)
    eq("its answers forgotten", next(client.mirror), nil)
    eq("the arm's beam out, written once, by the server it asked", world.light_writes, writes + 1)
    eq("out", lit_tools(arm), "")
    eq("the server forgot the switch", server.wanted[arm.ID], nil)
    eq("another beam left to the server", stray.beam.IsOn, true)
    eq("the server's light still on", server.enabled, true)
    eq("the slice stays, off and dimmed", select(2, provider.state(arm)), "not available")
    eq("and off", provider.state(arm), false)
end)

-- Install ---------------------------------------------------------------------------------------------

test("a wheel that takes no light provider: one line, no slice, nothing else touched", function()
    install_stubs()
    ArmWheel = { VERSION = 2 }
    local AL = load_light("sp")
    eq("one line", logs_matching("[ProstheticsPlus] arm light off: the tool wheel (ArmWheel 2) takes no light provider"), 1)
    eq("off", AL.enabled, false)
    eq("no provider", next(world.providers), nil)
end)

test("a multiplayer client whose networking fails: one line, and the slice stays dimmed", function()
    install_stubs()
    Game.IsMultiplayer = true
    world.receive_throws = true
    local AL = load_light("client")
    eq("one line", logs_matching("[ProstheticsPlus] arm light off: "), 1)
    check("with the error", logs_matching("no networking here") == 1)
    check("the provider still registered", world.providers.ProstheticsPlus ~= nil)
    eq("off", AL.enabled, false)
end)

test("an install that fails before the provider (no battery read) still registers it: dimmed, no glow", function()
    install_stubs()
    ProstheticsPlus = { Path = mod_dir, VERSION = "test" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    for _, file in ipairs({ "core.lua", "autohand.lua", "quality.lua", "armlight.lua" }) do -- no battery.lua
        assert(loadfile(mod_dir .. "/Lua/" .. file))()
    end
    ProstheticsPlus.reset_state()
    local AL = ProstheticsPlus.ArmLight
    AL.install(true, true)
    eq("one line", logs_matching("[ProstheticsPlus] arm light off: the arm's battery read (Lua/battery.lua) is missing"), 1)
    eq("off", AL.enabled, false)
    local provider = world.providers.ProstheticsPlus
    check("the provider registered", provider ~= nil)
    local player = new_character()
    world.controlled = player
    local arm = new_arm(100)
    wear(player, arm, "Left")
    local on, hint = provider.state(arm)
    eq("off and dimmed", tostring(on) .. "|" .. tostring(hint), "false|not available")
    provider.toggle(arm)
    think(1)
    eq("no glow lit", lit_glows(arm), "")
    eq("no battery used", arm.flashlight.battery.Condition, 100)
    eq("still one line", logs_matching("arm light off"), 1)
end)

test("what each process registers", function()
    install_stubs()
    load_light("sp")
    local hooks = world.hooks.server
    check("single player: think, round end and start", hooks.think["ProstheticsPlus.armLightThink"] ~= nil
        and hooks.roundEnd["ProstheticsPlus.armLightRoundEnd"] ~= nil
        and hooks.roundStart["ProstheticsPlus.armLightRoundStart"] ~= nil)
    eq("single player: no net message", next(world.receivers), nil)
    install_stubs()
    load_light("server")
    check("server: the switch message", world.receivers.server["ProstheticsPlus.armLight.set"] ~= nil)
    eq("server: no provider", next(world.providers), nil)
    install_stubs()
    load_light("client")
    check("client: the answer message", world.receivers.client["ProstheticsPlus.armLight.state"] ~= nil)
    check("client: the provider", world.providers.ProstheticsPlus ~= nil)
end)

-- Runner ----------------------------------------------------------------------------------------------

for _, t in ipairs(tests) do
    current = t.name
    local ok, err = xpcall(t.fn, debug.traceback)
    print = real_print
    if not ok then
        failed = failed + 1
        real_print("ERROR [" .. current .. "] " .. tostring(err))
    end
end

for _, name in ipairs(stub_globals) do _G[name] = nil end
ProstheticsPlus = nil
return passed, failed

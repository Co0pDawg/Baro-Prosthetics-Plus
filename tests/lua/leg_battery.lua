-- Unit tests for the leg battery (Lua/legbattery.lua): one suite of tests/run_tests.lua, run on a plain Lua
-- interpreter from the repo root. Loads the real Lua/core.lua and Lua/legbattery.lua (init.lua's wiring is
-- tests/lua/bundle.lua's) against stand-ins of the game's inventories that keep its rules for these moves
-- (Inventory.cs:39-66 stacking, :606-670 the put, :785-920 the swap; CharacterInventory.cs GetFreeAnySlot): a cell
-- stacks only with cells that are all full or all empty, a put takes the cell out of where it was, and a swap
-- puts the old cell in the spare's slot, else in a free plain slot of a character's inventory.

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

local SLOT = { Any = 1, RightHand = 2, LeftHand = 4, Bag = 256, RightLegProsthetic = 4096, LeftLegProsthetic = 8192 }
local world
local next_id

local function install_stubs()
    next_id = 0
    world = { hooks = {}, logs = {}, characters = {}, puts = 0 }
    Game = { RoundStarted = true }
    Hook = {
        Add = function(event, name, fn)
            if world.add_fails then error("hook refused", 0) end
            world.hooks[event .. "/" .. name] = fn
        end,
    }
    InvSlotType = {}
    for name, value in pairs(SLOT) do InvSlotType[name] = value end
    Character = setmetatable({}, {
        __index = function(_, key)
            if key ~= "CharacterList" then return nil end
            if world.list_fails then error("character list unreadable", 0) end
            local out = {}
            for i, character in ipairs(world.characters) do out[i] = character end
            return out
        end,
    })
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

local function load_leg(authoritative)
    ProstheticsPlus = { Path = mod_dir, VERSION = "test" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    for _, file in ipairs({ "core.lua", "legbattery.lua" }) do
        assert(loadfile(mod_dir .. "/Lua/" .. file))()
    end
    ProstheticsPlus.reset_state()
    ProstheticsPlus.LegBattery.install(authoritative ~= false)
    return ProstheticsPlus.LegBattery
end

local function think(seconds)
    local fn = world.hooks["think/ProstheticsPlus.legBatteryThink"]
    if fn then fn(seconds or 5) end
end

local function new_item(tags)
    next_id = next_id + 1
    local set = {}
    for _, tag in ipairs(tags or {}) do set[tag] = true end
    return { ID = next_id, Removed = false, tags = set, HasTag = function(tag) return set[tag] == true end }
end

-- `full` is the cell's full condition (100 for a normal battery cell, 200 for a fulgurium one).
local function new_cell(percent, kind, full)
    local cell = new_item({ "mobilebattery", kind or "batterycell" })
    cell.ConditionPercentage = percent
    cell.Condition = percent * (full or 100) / 100
    cell.kind = kind or "batterycell"
    return cell
end

local function index_in(inventory, item)
    for i = 0, inventory.Capacity - 1 do
        for n, other in ipairs(inventory.slots[i]) do
            if other == item then return i, n end
        end
    end
    return nil
end

local function take_out(item)
    local from = item.parent
    if from == nil then return end
    local i, n = index_in(from, item)
    while i ~= nil do -- a held item can be in two slots
        table.remove(from.slots[i], n)
        i, n = index_in(from, item)
    end
    item.parent = nil
end

-- ItemSlot.CanBePut.
local function fits(inventory, index, item)
    if inventory.refuses and inventory.refuses(item) then return false end
    local slot = inventory.slots[index]
    if #slot == 0 then return true end
    if #slot >= inventory.stack or slot[1].kind == nil or slot[1].kind ~= item.kind then return false end
    for _, other in ipairs(slot) do
        local both_full = item.ConditionPercentage == 100 and other.ConditionPercentage == 100
        local both_empty = item.ConditionPercentage == 0 and other.ConditionPercentage == 0
        if not both_full and not both_empty then return false end
    end
    return true
end

local function place(inventory, index, item)
    take_out(item)
    table.insert(inventory.slots[index], item)
    item.parent = inventory
end

local function new_inventory(capacity, stack)
    local inventory = { Capacity = capacity, slots = {}, stack = stack or 8 }
    for i = 0, capacity - 1 do inventory.slots[i] = {} end
    inventory.GetItemAt = function(i) return inventory.slots[i] and inventory.slots[i][1] end
    inventory.GetItemsAt = function(i)
        if world.stack_unreadable then return 7 end
        local out = {}
        for n, item in ipairs(inventory.slots[i]) do out[n] = item end
        return out
    end
    -- The free plain slot GetFreeAnySlot picks: a stack first, then an empty one.
    inventory.free_any = function(item)
        for pass = 1, 2 do
            for i = 0, capacity - 1 do
                local plain = inventory.types == nil or inventory.types[i] == SLOT.Any
                if plain and (#inventory.slots[i] > 0) == (pass == 1) and fits(inventory, i, item) then return i end
            end
        end
        return nil
    end
    inventory.TryPutItem = function(item, index, swap, combine, user, network, ...)
        world.puts = world.puts + 1
        assert(combine == false and network == true and user == nil and select("#", ...) == 4, "unexpected arguments")
        if fits(inventory, index, item) then
            place(inventory, index, item)
            return true
        end
        if not swap or #inventory.slots[index] == 0 or item.parent == nil then return false end
        local old, from = inventory.slots[index][1], item.parent
        local from_index = index_in(from, item)
        take_out(old)
        take_out(item)
        local home = fits(from, from_index, old) and from_index or (from.types and from.free_any(old))
        if home and fits(inventory, index, item) then
            place(from, home, old)
            place(inventory, index, item)
            return true
        end
        place(inventory, index, old)
        place(from, from_index, item)
        return false
    end
    return inventory
end

local function new_leg(cell, refuses)
    local leg = new_item({ "prosthetic" })
    leg.OwnInventory = new_inventory(1, 1)
    leg.OwnInventory.Container = {
        CanBeContained = function(item, index)
            assert(index == 0, "the first slot is the one filled")
            return item.tags.mobilebattery == true and not (refuses and refuses(item))
        end,
    }
    if cell then place(leg.OwnInventory, 0, cell) end
    return leg
end

-- A bot with `plain` plain slots (0 to plain - 1), then hands, bag and leg slots.
local function new_bot(plain)
    local bot = { Name = "Ada", IsBot = true, CanInteract = true }
    local special = { "RightHand", "LeftHand", "Bag", "RightLegProsthetic", "LeftLegProsthetic" }
    local inventory = new_inventory(plain + #special)
    inventory.types = {}
    for i = 0, plain - 1 do inventory.types[i] = SLOT.Any end
    local at = {}
    for n, name in ipairs(special) do
        inventory.types[plain + n - 1] = SLOT[name]
        at[name] = plain + n - 1
    end
    inventory.GetItemInLimbSlot = function(slot)
        assert(slot ~= nil, "no such slot")
        for i = 0, inventory.Capacity - 1 do
            if inventory.types[i] == slot then return inventory.slots[i][1] end
        end
        return nil
    end
    inventory.IsInLimbSlot = function(item, slot)
        for i = 0, inventory.Capacity - 1 do
            for _, other in ipairs(inventory.slots[i]) do
                if other == item and inventory.types[i] == slot then return true end
            end
        end
        return false
    end
    bot.Inventory = inventory
    bot.TryPutItemInAnySlot = function(item)
        local i = inventory.free_any(item)
        if i == nil then
            -- The game re-puts each plain slot's item to make room, which takes one that is also held out of the
            -- hand, and still fails (CharacterInventory.cs:623-632, 651-657).
            for n = 0, plain - 1 do
                local kept = inventory.slots[n][1]
                for _, name in ipairs({ "RightHand", "LeftHand" }) do
                    if kept ~= nil and inventory.slots[at[name]][1] == kept then inventory.slots[at[name]] = {} end
                end
            end
            return false
        end
        place(inventory, i, item)
        return true
    end
    inventory.IsAnySlotAvailable = function(item) return inventory.free_any(item) ~= nil end
    bot.wear = function(name, item) place(inventory, at[name], item) end
    -- An item equipped from a plain slot stays in that slot too (CharacterInventory.cs:651-657).
    bot.hold_too = function(name, item) table.insert(inventory.slots[at[name]], item) end
    bot.give = function(index, ...)
        for _, item in ipairs({ ... }) do place(inventory, index, item) end
    end
    world.characters[#world.characters + 1] = bot
    return bot
end

local function new_bag(capacity, tag)
    local bag = new_item({ tag or "mobilecontainer" })
    bag.OwnInventory = new_inventory(capacity)
    return bag
end

local function cell_in(leg) return leg.OwnInventory.GetItemAt(0) end

local function logged(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

-- One bot with a leg on its right holding a cell at `percent` and three plain slots.
local function wearer(percent)
    install_stubs()
    load_leg()
    local bot = new_bot(3)
    local old = new_cell(percent)
    local leg = new_leg(old)
    bot.wear("RightLegProsthetic", leg)
    return bot, leg, old
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

-- The swap --------------------------------------------------------------------------------------------

test("a low cell trades places with a spare alone in its slot", function()
    local bot, leg, old = wearer(15)
    local spare = new_cell(100)
    bot.give(1, spare)
    think()
    eq("the spare is in the leg", cell_in(leg), spare)
    eq("the old cell is in the spare's slot", bot.Inventory.GetItemAt(1), old)
    eq("one line", logged("[ProstheticsPlus] Ada changed a leg battery (15% for 100%)"), 1)
    think()
    eq("then left alone", cell_in(leg), spare)
    eq("still one line", logged("changed a leg battery"), 1)
end)

test("a full inventory: a lone spare still swaps", function()
    local bot, leg, old = wearer(15)
    local spare = new_cell(100)
    bot.give(0, new_item())
    bot.give(1, spare)
    bot.give(2, new_item())
    think()
    eq("the spare is in the leg", cell_in(leg), spare)
    eq("the old cell took its slot", bot.Inventory.GetItemAt(1), old)
end)

test("a spare from a stack: the old cell goes to a free slot, the rest of the stack stays", function()
    local bot, leg, old = wearer(15)
    local a, b = new_cell(100), new_cell(100)
    bot.give(1, a, b)
    think()
    eq("a cell of the stack is in the leg", cell_in(leg), a)
    eq("the other stays", bot.Inventory.GetItemAt(1), b)
    eq("the old cell in a free plain slot", bot.Inventory.GetItemAt(0), old)
end)

test("a spare from a stack with no free plain slot: the old cell goes to the bag", function()
    local bot, leg, old = wearer(15)
    bot.give(0, new_item())
    bot.give(1, new_cell(100), new_cell(100))
    bot.give(2, new_item())
    local bag = new_bag(2)
    place(bag.OwnInventory, 0, new_item())
    bot.wear("Bag", bag)
    think()
    eq("a full cell in the leg", cell_in(leg).ConditionPercentage, 100)
    eq("the old cell in the bag", bag.OwnInventory.GetItemAt(1), old)
end)

test("a spare from a stack with nowhere for the old cell: nothing moves, no line", function()
    local bot, leg, old = wearer(15)
    bot.give(0, new_item())
    bot.give(1, new_cell(100), new_cell(100))
    bot.give(2, new_item())
    think()
    eq("the old cell stays", cell_in(leg), old)
    eq("the stack is whole", #bot.Inventory.slots[1], 2)
    eq("no line", logged("changed a leg battery"), 0)
end)

test("a stack with nowhere for the old cell: a lone, less full spare is used instead", function()
    local bot, leg, old = wearer(15)
    local lone = new_cell(90)
    bot.give(0, new_item())
    bot.give(1, new_cell(100), new_cell(100))
    bot.give(2, lone)
    think()
    eq("the lone cell is in the leg", cell_in(leg), lone)
    eq("the old cell took its slot", bot.Inventory.GetItemAt(2), old)
    eq("the stack is whole", #bot.Inventory.slots[1], 2)
    eq("one line, with its charge", logged("changed a leg battery (15% for 90%)"), 1)
end)

test("a leg that takes neither cell: the bot keeps both, one line, no second try", function()
    local bot, leg, old = wearer(15)
    bot.give(1, new_cell(100), new_cell(100))
    bot.give(2, new_cell(90))
    leg.OwnInventory.refuses = function() return true end
    think()
    eq("two puts: the spare, then the old cell", world.puts, 2)
    eq("the leg is empty", cell_in(leg), nil)
    eq("the bot has the old cell", old.parent, bot.Inventory)
    eq("one line", logged("leg battery: Ada's leg took neither cell and is empty"), 1)
    eq("no change line", logged("changed a leg battery"), 0)
end)

test("a full inventory: a tool held from a plain slot stays in the hand", function()
    for _, case in ipairs({ "no room", "bag", "lone" }) do
        local bot, leg, old = wearer(15)
        local tool, stacked, lone = new_item(), new_cell(100), new_cell(90)
        bot.give(0, tool)
        bot.hold_too("RightHand", tool)
        bot.give(1, stacked, new_cell(100))
        bot.give(2, case == "lone" and lone or new_item())
        if case == "bag" then bot.wear("Bag", new_bag(2)) end
        think()
        think()
        eq(case .. ": still held", bot.Inventory.GetItemInLimbSlot(SLOT.RightHand), tool)
        eq(case .. ": the leg's cell", cell_in(leg), ({ ["no room"] = old, bag = stacked, lone = lone })[case])
    end
end)

test("a held cell the game also keeps in its plain slot is not taken, in either hand", function()
    for _, hand in ipairs({ "RightHand", "LeftHand" }) do
        local bot, leg, old = wearer(5)
        local held = new_cell(100)
        bot.give(1, held)
        bot.hold_too(hand, held)
        think()
        eq(hand .. ": the old cell stays", cell_in(leg), old)
        eq(hand .. ": no put tried", world.puts, 0)
    end
end)

test("a stack whose size cannot be read is treated as a stack", function()
    local bot, leg, old = wearer(15)
    world.stack_unreadable = true
    local spare = new_cell(100)
    bot.give(1, spare)
    think()
    eq("the spare is in the leg", cell_in(leg), spare)
    eq("the old cell in a free slot", bot.Inventory.GetItemAt(0), old)
end)

test("a spare the leg refuses at the last moment: the old cell goes back", function()
    local bot, leg, old = wearer(15)
    bot.give(1, new_cell(100), new_cell(100))
    leg.OwnInventory.refuses = function(item) return item ~= old end
    think()
    eq("the old cell is back", cell_in(leg), old)
    eq("the stack is whole", #bot.Inventory.slots[1], 2)
    eq("no line", logged("changed a leg battery"), 0)
end)

-- Which cells ------------------------------------------------------------------------------------------

test("the threshold: below 20 percent, not at it", function()
    for _, case in ipairs({ { 20, false }, { 19.9, true }, { 60, false }, { 0, true } }) do
        local bot, leg, old = wearer(case[1])
        bot.give(1, new_cell(100))
        think()
        eq("a cell at " .. case[1], cell_in(leg) ~= old, case[2])
    end
end)

test("the fullest spare wins, in the slots or in the bag", function()
    for _, in_bag in ipairs({ false, true }) do
        local bot, leg, old = wearer(5)
        local best = new_cell(90)
        local bag = new_bag(2)
        bot.wear("Bag", bag)
        bot.give(0, new_cell(40))
        if in_bag then place(bag.OwnInventory, 1, best) else bot.give(2, best) end
        place(bag.OwnInventory, 0, new_cell(60))
        think()
        eq("in the bag: " .. tostring(in_bag), cell_in(leg), best)
        eq("the old cell took its slot", old.parent, in_bag and bag.OwnInventory or bot.Inventory)
    end
end)

test("the charge decides, not the percentage", function()
    for _, case in ipairs({
        { "more charge at a lower percentage wins", 10, 100, { 100, 100 }, { 90, 200 }, 2 },
        { "a low cell with more charge does not hide a good spare", 10, 100, { 15, 200 }, { 25, 100 }, 2 },
        { "a spare with less charge than the leg's cell is left", 19, 200, { 20, 100 }, { 30, 100 }, nil },
        { "one with more is taken", 19, 200, { 20, 100 }, { 40, 100 }, 2 },
    }) do
        local bot, leg, old = wearer(case[2])
        old.Condition = case[2] * case[3] / 100
        local spares = { new_cell(case[4][1], "one", case[4][2]), new_cell(case[5][1], "two", case[5][2]) }
        bot.give(0, spares[1])
        bot.give(1, spares[2])
        think()
        eq(case[1], cell_in(leg), case[6] and spares[case[6]] or old)
    end
end)

test("a low spare: not for a low cell, but for a dead one; a dead or worse spare never", function()
    for _, case in ipairs({
        { old = 10, spare = 19, moves = false }, { old = 0, spare = 19, moves = true },
        { old = 0, spare = 0, moves = false }, { old = 15, spare = 0, moves = false },
        { old = 10, spare = 20, moves = true },
    }) do
        local bot, leg, old = wearer(case.old)
        bot.give(1, new_cell(case.spare))
        think()
        eq(case.old .. " and " .. case.spare, cell_in(leg) ~= old, case.moves)
    end
end)

test("cells in a hand, in another item, or in a bag that is no storage bag are not taken", function()
    local bot, leg, old = wearer(5)
    bot.wear("RightHand", new_cell(100))
    local flashlight = new_item({ "flashlight" })
    flashlight.OwnInventory = new_inventory(1, 1)
    place(flashlight.OwnInventory, 0, new_cell(100))
    bot.give(0, flashlight)
    local launcher = new_bag(2, "weapon")
    place(launcher.OwnInventory, 0, new_cell(100))
    bot.wear("Bag", launcher)
    think()
    eq("the old cell stays", cell_in(leg), old)
    eq("no put tried", world.puts, 0)
end)

test("a cell the leg does not take, a removed one and an item that is no cell are passed over", function()
    install_stubs()
    load_leg()
    local bot = new_bot(4)
    local old = new_cell(5)
    local leg = new_leg(old, function(item) return item.kind == "odd" end)
    bot.wear("RightLegProsthetic", leg)
    local gone, plain, good = new_cell(100), new_item({ "smallitem" }), new_cell(50)
    gone.Removed = true
    plain.ConditionPercentage, plain.Condition = 100, 100
    bot.give(0, new_cell(100, "odd"))
    bot.give(1, gone)
    bot.give(2, plain)
    bot.give(3, good)
    think()
    eq("the 50% cell", cell_in(leg), good)
end)

-- Which legs and who -----------------------------------------------------------------------------------

test("both legs: each gets its own spare, the right one first", function()
    local bot, right = wearer(5)
    local left = new_leg(new_cell(8))
    bot.wear("LeftLegProsthetic", left)
    local best, second = new_cell(100), new_cell(70)
    bot.give(0, second)
    bot.give(1, best)
    think()
    eq("right", cell_in(right), best)
    eq("left", cell_in(left), second)
end)

test("an empty leg slot, a leg with no container and no leg at all are left alone", function()
    install_stubs()
    load_leg()
    local bot = new_bot(2)
    local empty = new_leg(nil)
    bot.wear("RightLegProsthetic", empty)
    bot.wear("LeftLegProsthetic", new_item({ "prosthetic" }))
    bot.give(0, new_cell(100))
    new_bot(1)
    think()
    eq("still empty", cell_in(empty), nil)
    eq("no put tried", world.puts, 0)
    eq("no error", logged("skipped"), 0)
end)

test("a player's character, and a bot that cannot use its hands, are left alone", function()
    for _, field in ipairs({ "IsBot", "CanInteract" }) do
        local bot, leg, old = wearer(5)
        bot.give(1, new_cell(100))
        bot[field] = false
        think()
        eq(field .. " false", cell_in(leg), old)
        bot[field] = true
        think()
        check(field .. " true again", cell_in(leg) ~= old)
    end
end)

-- Timing, install and failures -------------------------------------------------------------------------

test("a look every five seconds, and none while no round runs", function()
    local bot, leg, old = wearer(5)
    bot.give(1, new_cell(100))
    for _ = 1, 4 do think(1) end
    eq("not before five seconds", cell_in(leg), old)
    Game.RoundStarted = false
    think(1)
    eq("no round", cell_in(leg), old)
    Game.RoundStarted = true
    think(4)
    eq("the wait started again", cell_in(leg), old)
    think(1)
    check("then changed", cell_in(leg) ~= old)
end)

test("install: a think and one line where authoritative, nothing on a multiplayer client", function()
    install_stubs()
    local L = load_leg()
    eq("on", L.enabled, true)
    check("the think", world.hooks["think/ProstheticsPlus.legBatteryThink"] ~= nil)
    eq("one line", logged("[ProstheticsPlus] leg battery on"), 1)
    install_stubs()
    L = load_leg(false)
    eq("client: off", L.enabled, false)
    eq("client: no hook", next(world.hooks), nil)
    eq("client: no line", #world.logs, 0)
    install_stubs()
    world.add_fails = true
    L = load_leg()
    eq("a refused hook: off", L.enabled, false)
    eq("one off line", logged("[ProstheticsPlus] leg battery off: hook refused"), 1)
end)

test("a character whose reads raise is skipped with one line; the others are served", function()
    local broken = wearer(5)
    broken.Inventory.GetItemInLimbSlot = function() error("inventory unreadable", 0) end
    local bot = new_bot(2)
    local old = new_cell(5)
    local leg = new_leg(old)
    bot.wear("RightLegProsthetic", leg)
    bot.give(0, new_cell(100))
    think()
    think()
    check("the other bot is served", cell_in(leg) ~= old)
    eq("one line for the broken one", logged("leg battery skipped a character: inventory unreadable"), 1)
    eq("still on", ProstheticsPlus.LegBattery.enabled, true)
end)

test("at most five distinct skip lines", function()
    local broken = wearer(5)
    local n = 0
    broken.Inventory.GetItemInLimbSlot = function()
        n = n + 1
        error("error " .. n, 0)
    end
    for _ = 1, 9 do think() end
    eq("five", logged("leg battery skipped a character"), 5)
end)

test("an unreadable character list turns it off once", function()
    wearer(5)
    world.list_fails = true
    think()
    think()
    eq("off", ProstheticsPlus.LegBattery.enabled, false)
    eq("one line", logged("[ProstheticsPlus] leg battery off: character list unreadable"), 1)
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

return passed, failed

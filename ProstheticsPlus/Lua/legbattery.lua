-- Prosthetics Plus leg battery: a bot wearing a leg prosthetic with a low battery cell swaps in the fullest spare
-- it carries. Loaded by Lua/Autorun/init.lua after Lua/core.lua (it uses UAP.is_round_running, UAP.to_array,
-- UAP.read_list and UAP.Log); its state is ProstheticsPlus.LegBattery. Not run in game.
--
-- Why: the game's bots change the cell of a handheld scooter only (AIObjectiveGoTo.cs:642-663: once it is at 0,
-- from a cell in their own inventory) and load a weapon that needs one; nothing checks how full a worn leg's cell
-- is, so a bot's scooter leg runs dry and stays so.
--
-- What it does, every L.INTERVAL seconds while a round runs, where the game is authoritative (single player and a
-- server process; the game syncs the moves to clients):
--   * Who: a character that is a bot (Character.IsBot, Character.cs:186: no player controls it) and can use its
--     hands (Character.CanInteract, :912: alive, conscious, not stunned, not handcuffed). Never a player's.
--   * Which legs: any item in a leg prosthetic slot whose first slot holds a cell (tag mobilebattery): the DLC's
--     scooter leg, this mod's Descendant scooter leg and Mag-Lock leg, and another mod's leg built the same way.
--     An empty slot is left empty.
--   * When: the cell is below L.LOW percent.
--   * The spare: a cell in one of the bot's plain inventory slots (InvSlotType.Any), or inside the storage bag it
--     wears (an item in the Bag slot with the tag mobilecontainer: a toolbelt or a backpack). A cell in a hand,
--     or inside any other item, is never taken: the game can keep a held cell in its plain slot too
--     (CharacterInventory.cs:651-657), so the hands are checked as well. The one with the most charge (its
--     Condition, not its percentage) wins: a leg uses a fixed amount, so 90% of a fulgurium cell (180) lasts longer
--     than a full normal one (100). It must hold more charge than the old cell, and at least L.LOW percent, so two
--     low cells are not traded back and forth; for a dead cell (0) any charge will do.
--   * The swap uses the game's own puts, with their network events. A spare alone in its slot trades places with
--     the old cell (the game's swap, Inventory.TrySwapping, Inventory.cs:785). A spare from a stack cannot (the
--     old cell does not stack with it), so the old cell first goes to a free slot of the bot's inventory, else of
--     its bag; with neither, the fullest spare alone in its slot is used, and without one nothing is moved. A spare
--     the leg then refuses puts the old cell back. The puts into the leg and the bag name no user, as
--     Lua/battery.lua's do, so moving a cell from the bag is not looked at as a theft (Inventory.cs:735-743). No
--     cell is spawned or deleted.
-- One console line per swap. Nothing is saved and no item changes, so legs in an existing save need no upgrade.
-- A character whose reads raise is skipped, each distinct error logged once (up to L.MAX_WARNINGS). A failure
-- outside a character logs "leg battery off: <error>" once and turns the feature off. Without LuaCs bots leave the
-- cells alone, as in the game.

local UAP = ProstheticsPlus
local L = UAP.LegBattery or {}
UAP.LegBattery = L

L.LOW = 20 -- percent of a full cell
L.INTERVAL = 5 -- seconds between looks
L.CELL_TAG = "mobilebattery"
L.BAG_TAG = "mobilecontainer"
L.SLOTS = { "RightLegProsthetic", "LeftLegProsthetic" }
L.MAX_WARNINGS = 5

function L.reset()
    L.timer = L.INTERVAL
end

-- Turns the feature off for the session, logging the reason once.
function L.fail(err)
    if L.enabled == false then return end
    L.enabled = false
    UAP.Log("leg battery off: " .. tostring(err))
end

-- Reading the world -----------------------------------------------------------------------------------

local function is_cell(item)
    return item ~= nil and item.Removed ~= true and item.HasTag(L.CELL_TAG) == true
end

local function percent(cell)
    return tonumber(cell.ConditionPercentage) or 0
end

local function charge_of(cell)
    return tonumber(cell.Condition) or 0
end

-- How many items slot `index` holds; nil when that cannot be read.
local function stack_size(inventory, index)
    local items = UAP.read_list(inventory.GetItemsAt(index))
    return items and #items or nil
end

-- The inventory of the storage bag the character wears, or nil.
function L.bag_of(inventory)
    local bag = inventory.GetItemInLimbSlot(InvSlotType.Bag)
    if bag == nil or bag.HasTag(L.BAG_TAG) ~= true then return nil end
    return bag.OwnInventory
end

-- Whether `item` of a character's inventory is in a plain (Any) slot and in neither hand.
local function is_stowed(inventory, item)
    return inventory.IsInLimbSlot(item, InvSlotType.Any) == true
        and inventory.IsInLimbSlot(item, InvSlotType.RightHand) ~= true
        and inventory.IsInLimbSlot(item, InvSlotType.LeftHand) ~= true
end

-- Whether `cell` may replace `old`: more charge, and at least L.LOW percent unless the old cell is dead.
local function is_better(cell, old)
    return charge_of(cell) > charge_of(old) and (percent(cell) >= L.LOW or percent(old) <= 0)
end

-- The cell of `inventory` with the most charge that may replace `old` in the first slot of `leg`, as
-- { cell, alone }, or `best` when none has more. `alone` is true when it is the only item of its slot; with
-- `lone`, only such cells count. With `on_body` (the character's own inventory), only stowed cells count.
local function fullest(inventory, leg, old, on_body, lone, best)
    for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
        local item = inventory.GetItemAt(i)
        if is_cell(item) and is_better(item, old) and (best == nil or charge_of(item) > charge_of(best.cell))
            and (not on_body or is_stowed(inventory, item))
            and leg.Container.CanBeContained(item, 0) == true then
            local alone = stack_size(inventory, i) == 1
            if alone or not lone then best = { cell = item, alone = alone } end
        end
    end
    return best
end

-- The spare for the leg's cell `old`, or nil: the carried cell with the most charge that may replace it. With
-- `lone`, only cells alone in their slot.
function L.find_spare(inventory, leg, old, lone)
    local best = fullest(inventory, leg, old, true, lone, nil)
    local bag = L.bag_of(inventory)
    if bag ~= nil then best = fullest(bag, leg, old, false, lone, best) end
    return best
end

-- Moving ---------------------------------------------------------------------------------------------

-- The game's put of `cell` into slot `index` of an item's inventory (ItemInventory.TryPutItem's index overload),
-- without combining, with no user, with its network event. True when it went in.
local function put(inventory, index, cell, swap)
    return inventory.TryPutItem(cell, index, swap, false, nil, true, false, true, false, false) == true
end

-- Puts the old cell in a free slot of the character's inventory, else of its bag. True when it moved. The free slot
-- is asked for first: with none, the game's put takes a held item out of the hand before it fails
-- (CharacterInventory.cs:623-632, 651-657).
local function stow(character, cell)
    if character.Inventory.IsAnySlotAvailable(cell) == true and character.TryPutItemInAnySlot(cell) == true then
        return true
    end
    local bag = L.bag_of(character.Inventory)
    if bag == nil then return false end
    for i = 0, (tonumber(bag.Capacity) or 0) - 1 do
        if put(bag, i, cell, false) then return true end
    end
    return false
end

-- Puts `spare` in the leg in place of `old`. True when it is in; otherwise the old cell is back in the leg (a line
-- is logged when the leg does not take it back: the bot then still has it).
function L.swap(character, leg, old, spare)
    if spare.alone then return put(leg, 0, spare.cell, true) end
    if not stow(character, old) then return false end
    if put(leg, 0, spare.cell, false) then return true end
    if not put(leg, 0, old, false) then
        UAP.Log("leg battery: " .. tostring(character.Name) .. "'s leg took neither cell and is empty")
    end
    return false
end

-- Changes the leg's cell `old` for the best spare that can be moved. True when it did.
local function change(character, leg, old)
    local inventory, level = character.Inventory, percent(old)
    local spare = L.find_spare(inventory, leg, old, false)
    if spare == nil then return false end
    local charge = percent(spare.cell)
    local done = L.swap(character, leg, old, spare)
    if not done and not spare.alone and leg.GetItemAt(0) ~= nil then
        spare = L.find_spare(inventory, leg, old, true)
        if spare == nil then return false end
        charge = percent(spare.cell)
        done = L.swap(character, leg, old, spare)
    end
    if done then
        UAP.Log(string.format("%s changed a leg battery (%.0f%% for %.0f%%)", tostring(character.Name), level, charge))
    end
    return done
end

-- One bot: each worn leg with a low cell gets the best spare left.
function L.check(character)
    if character.IsBot ~= true or character.CanInteract ~= true then return end
    local inventory = character.Inventory
    if inventory == nil then return end
    for _, slot in ipairs(L.SLOTS) do
        local item = inventory.GetItemInLimbSlot(InvSlotType[slot])
        local leg = item ~= nil and item.OwnInventory or nil
        local old = leg ~= nil and leg.GetItemAt(0) or nil
        if is_cell(old) and percent(old) < L.LOW then change(character, leg, old) end
    end
end

-- Hooks ------------------------------------------------------------------------------------------------

function L.scan()
    for _, character in ipairs(UAP.to_array(Character.CharacterList)) do
        local ok, err = pcall(L.check, character)
        if not ok then
            local text = tostring(err)
            if L.warned[text] == nil and L.warned_count < L.MAX_WARNINGS then
                L.warned[text] = true
                L.warned_count = L.warned_count + 1
                UAP.Log("leg battery skipped a character: " .. text)
            end
        end
    end
end

-- think: counts down to the next look.
function L.update(delta)
    if L.enabled ~= true then return end
    L.timer = L.timer - (tonumber(delta) or 0)
    if L.timer > 0 then return end
    L.timer = L.INTERVAL
    if not UAP.is_round_running() then return end
    local ok, err = pcall(L.scan)
    if not ok then L.fail(err) end
end

-- Registers the think where the game is authoritative (single player, a server process); a multiplayer client
-- registers nothing. A failure turns the feature off.
function L.install(authoritative)
    L.reset()
    L.warned = {}
    L.warned_count = 0
    L.enabled = authoritative == true
    if not L.enabled then return end
    local ok, err = pcall(function() Hook.Add("think", "ProstheticsPlus.legBatteryThink", L.update) end)
    if not ok then
        L.fail(err)
        return
    end
    UAP.Log("leg battery on")
end

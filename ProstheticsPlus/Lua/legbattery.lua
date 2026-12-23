-- Prosthetics Plus leg battery: a bot wearing a leg prosthetic with a low battery cell swaps in the fullest spare
-- it carries. Loaded by Lua/Autorun/init.lua after Lua/core.lua (it uses UAP.is_round_running, UAP.to_array,
-- UAP.read_list and UAP.Log); its state is ProstheticsPlus.LegBattery. Not run in game.
--
-- Why: the game's bots change the cell of a handheld scooter only (AIObjectiveGoTo.cs:642-663: once it is at 0,
-- from a cell in their own inventory); nothing looks at a worn prosthetic's cell, so a bot's scooter leg runs dry
-- and stays so.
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
--     wears (an item in the Bag slot with the tag mobilecontainer: a toolbelt, a backpack, a bandolier). A cell in
--     a hand, or inside any other item, is never taken. The fullest one wins. It must hold at least L.LOW percent,
--     so two low cells are not traded back and forth; for a dead cell (0) any charge will do.
--   * The swap uses the game's own puts, with their network events. A spare alone in its slot trades places with
--     the old cell (the game's swap, Inventory.TrySwapping, Inventory.cs:785). A spare from a stack cannot (the
--     old cell does not stack with it), so the old cell first goes to a free slot of the bot's inventory, else of
--     its bag; with neither, nothing is moved. A spare the leg then refuses puts the old cell back. A cell is
--     never dropped, spawned or deleted.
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

-- The fullest cell of `inventory` that `leg` takes, as { cell, alone }, or `best` when none is fuller. `alone` is
-- true when it is the only item of its slot. With `plain`, only cells in plain (Any) slots count.
local function fullest(inventory, leg, plain, best)
    for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
        local item = inventory.GetItemAt(i)
        if is_cell(item) and (best == nil or percent(item) > percent(best.cell))
            and (not plain or inventory.IsInLimbSlot(item, InvSlotType.Any) == true)
            and leg.Container.CanBeContained(item) == true then
            best = { cell = item, alone = stack_size(inventory, i) == 1 }
        end
    end
    return best
end

-- The spare for a leg whose cell is at `level` percent, or nil: the fullest carried cell, with at least L.LOW
-- percent, or with any charge when the leg's cell is dead.
function L.find_spare(inventory, leg, level)
    local best = fullest(inventory, leg, true, nil)
    local bag = L.bag_of(inventory)
    if bag ~= nil then best = fullest(bag, leg, false, best) end
    if best == nil then return nil end
    local charge = percent(best.cell)
    if charge <= level or (charge < L.LOW and level > 0) then return nil end
    return best
end

-- Moving ---------------------------------------------------------------------------------------------

-- The game's put of `cell` into slot `index` of an item's inventory (ItemInventory.TryPutItem's index overload),
-- without combining, with its network event. True when it went in.
local function put(inventory, index, cell, swap, character)
    return inventory.TryPutItem(cell, index, swap, false, character, true, false, true, false, false) == true
end

-- Puts the old cell in a free slot of the character's inventory, else of its bag. True when it moved.
local function stow(character, cell)
    if character.TryPutItemInAnySlot(cell) == true then return true end
    local bag = L.bag_of(character.Inventory)
    if bag == nil then return false end
    for i = 0, (tonumber(bag.Capacity) or 0) - 1 do
        if put(bag, i, cell, false, character) then return true end
    end
    return false
end

-- Puts `spare` in the leg in place of `old`. True when it is in; otherwise both cells are where they were.
function L.swap(character, leg, old, spare)
    if spare.alone then return put(leg, 0, spare.cell, true, character) end
    if not stow(character, old) then return false end
    if put(leg, 0, spare.cell, false, character) then return true end
    put(leg, 0, old, false, character)
    return false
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
        if is_cell(old) then
            local level = percent(old)
            local spare = level < L.LOW and L.find_spare(inventory, leg, level) or nil
            if spare ~= nil then
                local charge = percent(spare.cell)
                if L.swap(character, leg, old, spare) then
                    UAP.Log(string.format("%s changed a leg battery (%.0f%% for %.0f%%)", tostring(character.Name),
                        level, charge))
                end
            end
        end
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

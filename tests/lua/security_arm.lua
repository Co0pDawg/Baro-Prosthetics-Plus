-- Unit tests for the Security Arm's weapon mount (Lua/mount.lua): one suite of tests/run_tests.lua, run on
-- a plain Lua interpreter from the repo root:
--   lua tests/run_tests.lua            (Lua 5.2+; written to 5.2 semantics like the mod)
-- Loads the real Lua/core.lua, Lua/autohand.lua, Lua/mount.lua and Lua/armlight.lua (init.lua's wiring is
-- tests/lua/bundle.lua's) against stub game globals, with the shapes LuaCs/MoonSharp give them, and a
-- small stand-in of the game's own moves that fires the patches the mount registers:
--   * An item has ID, Prefab.Identifier, Removed, ParentInventory, ProstheticSwappableIndex,
--     DisallowSelling and Components (a fresh 1-based table copy). A Holdable-type component has
--     CanBeUnheld; reading it on any other component raises, as MoonSharp does on userdata. Writes the
--     scripts make to ProstheticSwappableIndex, DisallowSelling, CanBeUnheld and linkedItems, and their
--     calls to RestrictLinkedItemHandSlots, are logged in order (world.ops); the stand-in game's own
--     writes are not.
--   * The arm's SwappableProsthetic: linkedItems, lastSlotType and RestrictLinkedItemHandSlots are
--     private, so reading or writing them raises until LuaUserData.MakeFieldAccessible /
--     MakeMethodAccessible names them. Restricting sets each listed item's allowed hand (None restores
--     the item's own slots, `allowed` nil), as SwappableProsthetic.cs:279-309 does. linkedItems reads as
--     a table copy; with world.registered_lists as a userdata answering Count and 0-based entries (a mod
--     registered that List type, LuaUserDataService.cs:38-46); with world.unreadable_lists as a userdata
--     whose every member read raises.
--   * The game's moves (SwappableProsthetic.cs:118-460, ItemInventory.cs:92-173): putting an item into
--     an arm, a crate or a deconstructor asks ItemInventory.CanBePutInSlot (then its After-patch), takes
--     the item out of where it was
--     (an arm's ItemContainer.OnItemRemoved After-patch fires) and fires OnItemContained's After-patch;
--     arm_update is SwappableProsthetic.Update (rebuild a null or empty list from the container in slot
--     order with the held tool inserted at its saved index, then mark the tools; an unworn arm or a
--     slot-type change resets the mode, putting every listed tool back; a worn arm follows the hand);
--     set_mode is SetMode inside its Before- and After-patches. An item's Container is the item it is in.
--   * A patch on a method that returns a value (CanBePutInSlot, IsItemSellable) is modelled as LuaCs runs
--     it (LuaPatcherService.cs:550-580): no returned value keeps the result; a returned value replaces it,
--     and an explicit nil fails a check (LuaCs would convert it to the bool result). IsItemSellable's own
--     result follows CargoManager.cs:507-551 (game_sellable): DisallowSelling, a container with
--     DrawInventory false up the item's Container chain, and a container item's contents.
--   * LuaUserData.MakeFieldAccessible / MakeMethodAccessible raise on a member named in world.missing,
--     as LuaCs does on one that does not exist.
--   * A character's inventory has IsInLimbSlot, GetItemInLimbSlot, FindLimbSlot and TryPutItem by
--     InvSlotType number; a crate's inventory has no IsInLimbSlot (reading it raises).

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

local SLOT = { None = 0, RightHand = 2, LeftHand = 4, RightHandProsthetic = 1024, LeftHandProsthetic = 2048 }
local SLOT_NAME = {}
for name, value in pairs(SLOT) do SLOT_NAME[value] = name end

local ARM_ID = "securityarmprosthetic"
local MOUNT_IDS = {
    revolver = true, stungun = true, machinepistol = true, alienpistol = true, glooplobber = true,
    divingknife = true, divingknifeunique = true, ceremonialsword = true,
}
local BUILT_IN = { securityarm_stunbaton = true, armflashlight = true }

local world
local next_id
local raws = {} -- item -> its raw fields (the game's side, unlogged)

local function copy(list)
    local out = {}
    for i = 1, #list do out[i] = list[i] end
    return out
end

local function log(op) world.ops[#world.ops + 1] = op end

local function identifier(value)
    return setmetatable({}, { __tostring = function() return value end })
end

local LOGGED = { ProstheticSwappableIndex = "index", DisallowSelling = "selling" }

local function new_item(id, label)
    next_id = next_id + 1
    local raw = {
        ID = next_id, Prefab = { Identifier = id }, Removed = false, ProstheticSwappableIndex = -1,
        DisallowSelling = false, label = label or id, components = {}, holdables = {},
    }
    local item = setmetatable({}, {
        __index = function(_, key)
            if key == "Components" then
                if raw.trap then error("the " .. raw.label .. "'s components were read") end
                return copy(raw.components)
            end
            if key == "Prefab" then raw.prefab_reads = (raw.prefab_reads or 0) + 1 end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if LOGGED[key] then log(LOGGED[key] .. " " .. raw.label .. "=" .. tostring(value)) end
            raw[key] = value
        end,
    })
    raws[item] = raw
    world.items[#world.items + 1] = item
    return item
end

local function raw(item) return raws[item] end

-- A Holdable-type component (Holdable, MeleeWeapon, RangedWeapon): writes to CanBeUnheld are logged.
local function add_holdable(item, name)
    local r = raw(item)
    local fields = { Name = name, CanBeUnheld = true }
    r.holdables[#r.holdables + 1] = fields
    r.components[#r.components + 1] = setmetatable({}, {
        __index = fields,
        __newindex = function(_, key, value)
            if key == "CanBeUnheld" then log("unheld " .. r.label .. "=" .. tostring(value)) end
            fields[key] = value
        end,
    })
end

-- Any other component: reading a member it lacks raises.
local function add_plain(item, name, members)
    local fields = members or {}
    fields.Name = name
    raw(item).components[#raw(item).components + 1] = setmetatable({}, { __index = function(_, key)
        if fields[key] ~= nil then return fields[key] end
        error("cannot access field " .. tostring(key) .. " of userdata<" .. name .. ">")
    end })
end

local function unheld(item)
    for _, h in ipairs(raw(item).holdables) do
        if h.CanBeUnheld == false then return false end
    end
    return true
end

local function new_weapon(id, label)
    local weapon = new_item(id, label)
    add_holdable(weapon, id:find("knife") and "MeleeWeapon" or "RangedWeapon")
    add_plain(weapon, "ItemContainer")
    raw(weapon).body = { label = "body." .. raw(weapon).label } -- Item.body, the weapon's PhysicsBody
    return weapon
end

-- An item inventory (an arm's or a crate's): a member it lacks, such as IsInLimbSlot, raises when read.
local function new_item_inventory(capacity, owner, fields)
    local inventory = fields or {}
    inventory.Capacity, inventory.Owner, inventory.slots = capacity, owner, {}
    inventory.GetItemAt = function(index) return inventory.slots[index + 1] end
    inventory.Contains = function(item)
        for i = 1, capacity do
            if inventory.slots[i] == item then return true end
        end
        return false
    end
    return setmetatable(inventory, { __index = function(_, key)
        error("cannot access field " .. tostring(key) .. " of userdata<Barotrauma.ItemInventory>")
    end })
end

local function new_crate()
    local crate = new_item("metalcrate")
    raw(crate).OwnInventory = new_item_inventory(10, crate)
    return crate
end

-- The game's restriction (SwappableProsthetic.RestrictLinkedItemHandSlots).
local function restrict(state, slot)
    for _, item in ipairs(state.linked or {}) do
        raw(item).allowed = slot ~= SLOT.None and slot or nil
    end
end

local function set_last(state, slot)
    if state.last ~= slot then
        state.last = slot
        restrict(state, slot)
    end
end

local reset_mode -- below

-- A list as linkedItems hands it over (see the header): a table copy, or a userdata.
local function game_list(list)
    if not world.registered_lists and not world.unreadable_lists then return copy(list) end
    local entries = copy(list)
    local handle = assert(io.open(mod_dir .. "/Lua/mount.lua", "r"))
    handle:close()
    debug.setmetatable(handle, { __index = function(_, key)
        if world.unreadable_lists then error("cannot access field " .. tostring(key), 0) end
        if key == "Count" then return #entries end
        if type(key) == "number" then
            if key < 0 or key >= #entries or key % 1 ~= 0 then error("index out of range", 0) end
            return entries[key + 1]
        end
        error("cannot access field " .. tostring(key), 0)
    end })
    return handle
end

local function new_swappable(arm, label)
    local state = { linked = nil, last = SLOT.None, mode = 0, arm = arm }
    local function private(key)
        if world.swappable_throws then error("the SwappableProsthetic broke") end
        if not world.accessible[key] then
            error("cannot access field " .. key .. " of userdata<Barotrauma.SwappableProsthetic>")
        end
    end
    state.proxy = setmetatable({}, {
        __index = function(_, key)
            if key == "Name" then return "SwappableProsthetic" end
            if key == "Item" then return arm end
            if key == "Mode" then
                if world.mode_throws then error("the Mode read broke") end
                return state.mode
            end
            if key == "linkedItems" then
                private(key)
                return state.linked and game_list(state.linked) or nil
            end
            if key == "lastSlotType" then
                private(key)
                return state.last
            end
            if key == "RestrictLinkedItemHandSlots" then
                private(key)
                return function(slot)
                    log("restrict " .. label .. "=" .. tostring(SLOT_NAME[slot]))
                    restrict(state, slot)
                end
            end
            if key == "AttemptToFreeHands" then
                return function(_, force) if force then reset_mode(arm) end end
            end
            error("cannot access field " .. tostring(key) .. " of userdata<Barotrauma.SwappableProsthetic>")
        end,
        __newindex = function(_, key, value)
            if key ~= "linkedItems" then error("cannot set " .. tostring(key)) end
            private(key)
            if type(value) == "table" then
                -- MoonSharp converts a table of items to a new List<Item> (msprobe: see the header).
                local names = {}
                for i, item in ipairs(value) do names[i] = raw(item).label end
                log("linked " .. label .. "=" .. table.concat(names, ","))
                value = copy(value)
            else
                log("linked " .. label .. "=" .. tostring(value))
            end
            state.linked = value
        end,
    })
    return state
end

local function state_of(arm) return raw(arm).state end

-- The labels of the list a SwappableProsthetic holds now, as an event would write them at send time.
local function labels_of(component)
    local out = {}
    for i, item in ipairs(state_of(component.Item).linked or {}) do out[i] = raw(item).label end
    return table.concat(out, ",")
end

-- A Security Arm with its stun baton and flashlight in its two built-in slots and a free mount slot.
local function new_arm(label)
    label = label or "arm"
    local arm = new_item(ARM_ID, label)
    local container = { Name = "ItemContainer", Item = arm, DrawInventory = false, AllowDragAndDrop = false }
    local r = raw(arm)
    r.container = container
    r.OwnInventory = new_item_inventory(3, arm, { Container = container })
    add_plain(arm, "Wearable")
    r.components[#r.components + 1] = container
    r.state = new_swappable(arm, label)
    r.components[#r.components + 1] = r.state.proxy
    -- The gun beam (Items/securityarm.xml, directly under the item): a plain table, so writes read back.
    r.gun_beam = { Name = "LightComponent", Identifier = identifier("armlightgunbeam"), IsOn = false }
    r.components[#r.components + 1] = r.gun_beam
    local baton = new_item("securityarm_stunbaton", label .. ".baton")
    add_holdable(baton, "MeleeWeapon")
    add_plain(baton, "ItemContainer")
    add_plain(baton, "LightComponent", { Identifier = identifier("armlightbeam"), IsOn = false })
    local flashlight = new_item("armflashlight", label .. ".flashlight")
    add_holdable(flashlight, "Holdable")
    add_plain(flashlight, "LightComponent", { Identifier = identifier(""), IsOn = false })
    raw(flashlight).OwnInventory = new_item_inventory(1, flashlight)
    for i, tool in ipairs({ baton, flashlight }) do
        r.OwnInventory.slots[i] = tool
        raw(tool).ParentInventory = r.OwnInventory
        raw(tool).Container = arm
    end
    r.remove_contained = true -- removecontaineditemsondeconstruct (Items/securityarm.xml)
    r.baton, r.flashlight = baton, flashlight
    return arm
end

local function new_character()
    next_id = next_id + 1
    local character = { ID = next_id, IsDead = false, Removed = false, IsPlayer = true }
    local limbs = {}
    local inventory = { Owner = character, limbs = limbs }
    inventory.IsInLimbSlot = function(item, slot) return item ~= nil and limbs[SLOT_NAME[slot]] == item end
    inventory.GetItemInLimbSlot = function(slot) return limbs[SLOT_NAME[slot]] end
    inventory.FindLimbSlot = function(slot) return slot end
    character.Inventory = inventory
    return character
end

-- The game's moves ------------------------------------------------------------------------------------

local function patch(method, kind)
    local by_method = ((world.patches[world.side] or {})[method]) or {}
    return by_method[kind] and by_method[kind].fn or nil
end

local function is_arm_inventory(inventory)
    return inventory ~= nil and rawget(inventory, "Container") ~= nil
end

-- Takes `item` out of wherever it is; leaving an arm fires that arm's OnItemRemoved After-patch.
local function detach(item)
    local inventory = raw(item).ParentInventory
    if inventory == nil then return end
    raw(item).ParentInventory = nil
    raw(item).Container = nil
    local limbs = rawget(inventory, "limbs")
    if limbs ~= nil then
        for name, held in pairs(limbs) do
            if held == item then limbs[name] = nil end
        end
        return
    end
    for i = 1, inventory.Capacity do
        if inventory.slots[i] == item then inventory.slots[i] = nil end
    end
    if is_arm_inventory(inventory) then
        local after = patch("Barotrauma.Items.Components.ItemContainer.OnItemRemoved", "After")
        if after then after(inventory.Container, { containedItem = item }) end
    end
end

-- Runs the After-patch on a method returning a bool as LuaCs does: no returned value keeps `original`.
local function bool_patch(method, instance, ptable)
    local after = patch(method, "After")
    if after == nil then return ptable.OriginalReturnValue end
    local results = table.pack(after(instance, ptable))
    if results.n == 0 then return ptable.OriginalReturnValue end
    check(method .. " patch never returns an explicit nil", results[1] ~= nil)
    return results[1]
end

-- ItemInventory.CanBePutInSlot for `inventory`'s slot (1-based) as the game says (`original`), then its
-- After-patch.
local function can_put_in(inventory, item, slot, original)
    world.can_put_calls = world.can_put_calls + 1
    return bool_patch("Barotrauma.ItemInventory.CanBePutInSlot", inventory,
        { item = item, i = slot - 1, ignoreCondition = false, ignoreConnectedSlots = false, OriginalReturnValue = original })
end

-- The same for an arm's slot: the built-in tools in slots 1-2, a listed weapon in slot 3.
local function can_put(arm, item, slot)
    local inventory = raw(arm).OwnInventory
    local id = tostring(raw(item).Prefab.Identifier)
    local original = inventory.slots[slot] == nil
        and ((slot <= 2 and BUILT_IN[id] == true) or (slot == 3 and MOUNT_IDS[id] == true))
    return can_put_in(inventory, item, slot, original)
end

-- CargoManager.IsItemSellable as the game says (CargoManager.cs:507-551, the rules these items reach): not
-- removed or marked DisallowSelling; no container up its Item.Container chain with DrawInventory false; and
-- for an item with an ItemContainer, no contents, or contents all DisallowSelling with
-- RemoveContainedItemsOnDeconstruct, or contents all among the confirmed items (none here).
local function game_sellable(item)
    local r = raw(item)
    if r.Removed or r.DisallowSelling then return false end
    local parent = r.Container
    while parent ~= nil do
        local container = rawget(raw(parent).OwnInventory or {}, "Container")
        if container ~= nil and container.DrawInventory == false then return false end
        parent = raw(parent).Container
    end
    local inventory = r.OwnInventory
    if inventory == nil or rawget(inventory, "Container") == nil then return true end
    local any, all_marked = false, true
    for i = 1, inventory.Capacity do
        local contained = inventory.slots[i]
        if contained ~= nil then
            any = true
            if raw(contained).DisallowSelling ~= true then all_marked = false end
        end
    end
    if not any then return true end
    return r.remove_contained == true and all_marked
end

-- The same, then its After-patch.
local function sellable(item)
    return bool_patch("Barotrauma.CargoManager.IsItemSellable", { Name = "CargoManager" },
        { item = item, confirmedItems = {}, OriginalReturnValue = game_sellable(item) })
end

-- An item with an open ItemContainer of `capacity` slots (a tool's battery slot, a weapon's magazine).
local function give_container(item, capacity)
    raw(item).OwnInventory = new_item_inventory(capacity, item, { Container = { DrawInventory = true } })
end

-- Puts `inner` straight into `item`'s container (the game's own put; no patch fires).
local function place(item, inner)
    local inventory = raw(item).OwnInventory
    for i = 1, inventory.Capacity do
        if inventory.slots[i] == nil then
            inventory.slots[i] = inner
            raw(inner).ParentInventory = inventory
            raw(inner).Container = item
            return
        end
    end
    error("no free slot")
end

-- ItemInventory.TryPutItem into `arm` (slot 1-based, or the first slot that takes it).
local function put(arm, item, slot)
    local inventory = raw(arm).OwnInventory
    if inventory.Contains(item) then return true end
    for i = slot or 1, slot or 3 do
        if can_put(arm, item, i) then
            detach(item)
            inventory.slots[i] = item
            raw(item).ParentInventory = inventory
            raw(item).Container = arm
            local after = patch("Barotrauma.Items.Components.ItemContainer.OnItemContained", "After")
            if after then after(inventory.Container, { containedItem = item, triggerOnInsertedEffects = true }) end
            return true
        end
    end
    return false
end

local function to_hand(character, hand, item)
    detach(item)
    character.Inventory.limbs[hand] = item
    raw(item).ParentInventory = character.Inventory
end

local function to_crate(crate, item)
    detach(item)
    local inventory = raw(crate).OwnInventory
    for i = 1, inventory.Capacity do
        if inventory.slots[i] == nil then
            inventory.slots[i] = item
            raw(item).ParentInventory = inventory
            raw(item).Container = crate
            return
        end
    end
end

-- ItemInventory.TryPutItem into a crate or a deconstructor (`target`): the first free slot, if
-- CanBePutInSlot (with its patch) allows it.
local function put_in(target, item)
    local inventory = raw(target).OwnInventory
    for i = 1, inventory.Capacity do
        if inventory.slots[i] == nil then
            if not can_put_in(inventory, item, i, true) then return false end
            to_crate(target, item)
            return true
        end
    end
    return false
end

local function new_deconstructor()
    local deconstructor = new_item("deconstructor")
    add_plain(deconstructor, "Deconstructor")
    raw(deconstructor).OwnInventory = new_item_inventory(5, deconstructor)
    return deconstructor
end

-- The character's TryPutItem(item, index, ...) into the hand slot `index` (auto hand's switch-back).
local function give_try_put(character)
    character.Inventory.TryPutItem = function(item, index)
        to_hand(character, SLOT_NAME[index], item)
        return true
    end
end

local function wear(character, arm, side)
    detach(arm)
    character.Inventory.limbs[side .. "HandProsthetic"] = arm
    raw(arm).ParentInventory = character.Inventory
end

-- { character, hand (name), slot (InvSlotType) } for a worn arm, or nil.
local function wearer(arm)
    local inventory = raw(arm).ParentInventory
    local limbs = inventory and rawget(inventory, "limbs")
    if limbs == nil then return nil end
    for _, side in ipairs({ "Left", "Right" }) do
        if limbs[side .. "HandProsthetic"] == arm then
            return { character = inventory.Owner, hand = side .. "Hand", slot = SLOT[side .. "Hand"] }
        end
    end
    return nil
end

local function contents(arm)
    local out = {}
    local inventory = raw(arm).OwnInventory
    for i = 1, inventory.Capacity do
        if inventory.slots[i] ~= nil then out[#out + 1] = inventory.slots[i] end
    end
    return out
end

-- SwappableProsthetic.ValidateMode (:333-349): a mode out of the list's range is 0, with one warning per arm.
local function validate(state, mode)
    if state.linked ~= nil and mode >= 0 and mode <= #state.linked then return mode end
    if mode ~= 0 and not state.warned then
        state.warned = true
        world.invalid_modes = world.invalid_modes + 1
    end
    return 0
end

-- SwappableProsthetic.SetMode inside its Before- and After-patches (:355-407): with no list yet only the
-- pending mode is set; else the mode is validated, the current tool goes back and the next one out.
local function set_mode(arm, character, new_mode)
    local state = state_of(arm)
    local before = patch("Barotrauma.SwappableProsthetic.SetMode", "Before")
    if before then before(state.proxy, { wearer = character, newMode = new_mode, playSound = true }) end
    if state.linked == nil then
        state.pending = new_mode
    else
        new_mode = validate(state, new_mode)
        if new_mode ~= state.mode then
            local from = validate(state, state.mode)
            local current_item = from > 0 and state.linked[from] or nil
            local next_item = new_mode > 0 and state.linked[new_mode] or nil
            if current_item ~= nil then put(arm, current_item) end
            if next_item ~= nil and not raw(next_item).Removed then
                to_hand(character, wearer(arm).hand, next_item)
            end
            state.mode = new_mode
        end
    end
    local after = patch("Barotrauma.SwappableProsthetic.SetMode", "After")
    if after then after(state.proxy, { wearer = character, newMode = new_mode, playSound = true }) end
end

reset_mode = function(arm)
    local state = state_of(arm)
    for _, item in ipairs(state.linked or {}) do
        if raw(item).ParentInventory ~= raw(arm).OwnInventory and not put(arm, item) then
            world.warnings = world.warnings + 1
        end
    end
    state.mode = 0
end

-- SwappableProsthetic.InitializeLinkedItems (:246-269): each tool's index is its position.
local function initialize(list)
    for i, item in ipairs(list) do
        raw(item).ProstheticSwappableIndex = i - 1
        for _, h in ipairs(raw(item).holdables) do h.CanBeUnheld = false end
        raw(item).DisallowSelling = true
    end
end

-- SwappableProsthetic.FindLinkedItems (:203-244) inside its Before- and After-patches. The list is the
-- container's items in slot order (:205), set before anything can throw; on a worn arm the item in the
-- arm's hand with an index is inserted at that index with no range check (:211-214): past the list's end
-- List.Insert throws ArgumentOutOfRangeException, raised here, and the After-patch does not run (a
-- Harmony postfix is skipped when the method throws). Then the tools are marked, and a pending (saved)
-- mode is restored once there is a list (:222-228): ResetMode, SetMode, Mode = ValidateMode(pending).
local function find_linked(arm)
    local state = state_of(arm)
    local guard = patch("Barotrauma.SwappableProsthetic.FindLinkedItems", "Before")
    if guard then guard(state.proxy, {}) end
    local list = contents(arm)
    state.linked = list
    local w = wearer(arm)
    if w ~= nil then
        local held = w.character.Inventory.limbs[w.hand]
        if held ~= nil and raw(held).ProstheticSwappableIndex >= 0 then
            local at = raw(held).ProstheticSwappableIndex
            if at > #list then
                world.insert_errors = world.insert_errors + 1
                error("ArgumentOutOfRangeException: List.Insert(" .. at .. ") on " .. #list .. " items", 0)
            end
            table.insert(list, at + 1, held)
            set_last(state, w.slot)
        end
        initialize(list)
        if state.pending ~= nil and #list > 0 then
            local pending = state.pending
            reset_mode(arm)
            set_mode(arm, w.character, pending)
            state.mode = validate(state, pending)
            state.pending = nil
        end
    else
        initialize(list)
    end
    local after = patch("Barotrauma.SwappableProsthetic.FindLinkedItems", "After")
    if after then after(state.proxy, {}) end
end

-- SwappableProsthetic.Update (server or single player).
local function arm_update(arm)
    local state = state_of(arm)
    if state.linked == nil or #state.linked == 0 then
        if state.linked ~= nil and #contents(arm) == 0 then return end
        find_linked(arm)
    end
    if #state.linked == 0 then return end
    local w = wearer(arm)
    if w == nil then
        set_last(state, SLOT.None)
        reset_mode(arm)
        return
    end
    if w.slot ~= state.last then
        set_last(state, w.slot)
        reset_mode(arm)
        return
    end
    local target = 0
    for i, item in ipairs(state.linked) do
        if w.character.Inventory.IsInLimbSlot(item, w.slot) then
            target = i
            break
        end
    end
    if state.mode ~= target then set_mode(arm, w.character, target) end
end

local function hooks(event)
    return ((world.hooks[world.side] or {})[event]) or {}
end

-- One frame: every arm's Update, then the think hooks (the game runs them after the item updates).
local function tick(arms, frames)
    for _ = 1, frames or 1 do
        for _, arm in ipairs(arms) do arm_update(arm) end
        for _, fn in pairs(hooks("think")) do fn(0.05) end
    end
end

local function fire(event, ...)
    for _, fn in pairs(hooks(event)) do fn(...) end
end

-- A save and reload: the list, the slot type, the allowed hands and DisallowSelling are not saved; the
-- index, CanBeUnheld and the mode (as the pending switch) are (SwappableProsthetic.cs:102-114).
local function save_and_load(arm)
    local state = state_of(arm)
    state.pending = state.mode ~= 0 and state.mode or nil
    state.mode, state.linked, state.last = 0, nil, SLOT.None
    for _, item in ipairs(world.items) do
        raw(item).allowed = nil
        raw(item).DisallowSelling = false
    end
end

-- Loading ---------------------------------------------------------------------------------------------

local stub_globals = {
    "CLIENT", "SERVER", "Game", "Hook", "Item", "InvSlotType", "Character", "LuaUserData", "Networking",
    "DeliveryMethod", "TextManager", "ArmWheel", "Entity", "ItemPrefab",
}

local function install_stubs()
    next_id = 100
    raws = {}
    world = {
        hooks = {}, patches = {}, patch_ids = {}, items = {}, logs = {}, ops = {}, accessible = {},
        warnings = 0, can_put_calls = 0, side = "server", round_started = true, invalid_modes = 0,
        insert_errors = 0, events = {},
    }
    Game = setmetatable({ Paused = false, IsMultiplayer = false }, {
        __index = function(_, key) if key == "RoundStarted" then return world.round_started end end,
    })
    Hook = {
        HookMethodType = { Before = "Before", After = "After" },
        Add = function(event, name, fn)
            world.hooks[world.side] = world.hooks[world.side] or {}
            world.hooks[world.side][event] = world.hooks[world.side][event] or {}
            world.hooks[world.side][event][name] = fn
        end,
        Patch = function(id, class, method, params, fn, kind)
            if world.patch_throws == true or world.patch_throws == id then error("patch refused") end
            if type(params) == "function" and kind == nil then
                params, fn, kind = nil, params, fn -- Hook.Patch(id, class, method, fn, kind): by name only
            end
            assert(params == nil or type(params) == "table", "parameter types are a table")
            assert(type(fn) == "function" and kind ~= nil, "Hook.Patch(id, class, method[, params], fn, kind)")
            local key = class .. "." .. method
            world.patches[world.side] = world.patches[world.side] or {}
            world.patches[world.side][key] = world.patches[world.side][key] or {}
            world.patches[world.side][key][kind] = { id = id, fn = fn, params = params }
            world.patch_ids[#world.patch_ids + 1] = id
        end,
    }
    -- A member named in world.missing does not exist: LuaCs throws (LuaUserDataService.cs:206-208, 274-277).
    LuaUserData = {
        RegisterType = function(name)
            if world.userdata_throws then error("no such type") end
            return { name = name }
        end,
        MakeFieldAccessible = function(_, name)
            if world.missing == name then
                error("tried to make field '" .. name .. "' accessible, but the field doesn't exist.", 0)
            end
            world.accessible[name] = true
        end,
        MakeMethodAccessible = function(_, name)
            if world.missing == name then
                error("tried to make method '" .. name .. "' accessible, but the method doesn't exist.", 0)
            end
            world.accessible[name] = true
        end,
        -- The constructor of a registered type (Item.ComponentStateEventData(component, data)).
        CreateStatic = function(name)
            if world.event_type_throws then error("no such type " .. name) end
            return function(component, data)
                if world.event_make_throws then error("no event of " .. name) end
                return { type = name, component = component, data = data }
            end
        end,
    }
    -- Networking.CreateEntityEvent(entity, data) (LuaCs NetworkingService.cs:378-381): logged in world.events.
    Networking = {
        CreateEntityEvent = function(entity, data)
            world.events[#world.events + 1] = { entity = entity, data = data, list = labels_of(data.component) }
        end,
    }
    Item = setmetatable({}, { __index = function(_, key) if key == "ItemList" then return copy(world.items) end end })
    InvSlotType = {}
    for name, value in pairs(SLOT) do InvSlotType[name] = value end
    Character = {}
    print = function(message) world.logs[#world.logs + 1] = tostring(message) end
end

-- Loads core, auto hand, the mount and the arm light into a fresh ProstheticsPlus and installs the mount
-- for one process: "sp" (single player), "server" (a server process) or "client" (a multiplayer client).
local function load_mount(kind)
    ProstheticsPlus = { Path = mod_dir, VERSION = "test" }
    function ProstheticsPlus.Log(message) print("[ProstheticsPlus] " .. message) end
    for _, file in ipairs({ "core.lua", "autohand.lua", "mount.lua", "quality.lua", "armlight.lua", "battery.lua" }) do
        assert(loadfile(mod_dir .. "/Lua/" .. file))()
    end
    ProstheticsPlus.reset_state()
    world.side = kind == "client" and "client" or "server"
    ProstheticsPlus.Mount.install(kind ~= "client", kind ~= "server")
    return ProstheticsPlus.Mount, ProstheticsPlus
end

-- A fresh Lua state over the same items (a save and reload): new stubs and scripts, the items and
-- their raw fields kept.
local function reload_lua()
    local items, kept = world.items, raws
    install_stubs()
    world.items, raws = items, kept
    return load_mount("sp")
end

local function logs_matching(fragment)
    local n = 0
    for _, line in ipairs(world.logs) do
        if line:find(fragment, 1, true) then n = n + 1 end
    end
    return n
end

local function ops() return table.concat(world.ops, "; ") end

local function labels(list)
    local out = {}
    for i, item in ipairs(list or {}) do out[i] = raw(item).label end
    return table.concat(out, ",")
end

local function listed(arm) return labels(state_of(arm).linked) end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

-- A single-player world with a Security Arm worn on the left and its list built.
local function worn_world()
    install_stubs()
    local M, UAP = load_mount("sp")
    local player = new_character()
    give_try_put(player)
    local arm = new_arm()
    wear(player, arm, "Left")
    tick({ arm })
    return M, UAP, arm, player
end

-- A worn arm with the revolver mounted and listed (and restricted).
local function mounted_world()
    local M, UAP, arm, player = worn_world()
    local weapon = new_weapon("revolver", "W")
    check("the revolver goes into the mount", put(arm, weapon, 3))
    tick({ arm })
    world.ops = {}
    return M, UAP, arm, player, weapon
end

-- Install ----------------------------------------------------------------------------------------------

test("install: one line, the patches for each process, every arm opened", function()
    install_stubs()
    local arm = new_arm()
    load_mount("sp")
    eq("one on line", logs_matching("weapon mount on"), 1)
    eq("no off line", logs_matching("mount off"), 0)
    eq("opened at load while a round runs", raw(arm).container.DrawInventory, true)
    eq("drag and drop on", raw(arm).container.AllowDragAndDrop, true)
    local sp = table.concat(world.patch_ids, ",")
    eq("single player patches", sp, "ProstheticsPlus.mountCanPut,ProstheticsPlus.mountSellable,"
        .. "ProstheticsPlus.mountFindGuard,"
        .. "ProstheticsPlus.mountContained,ProstheticsPlus.mountRemoved,ProstheticsPlus.mountSetModeBefore,"
        .. "ProstheticsPlus.mountSetModeAfter,ProstheticsPlus.mountFindOrder,"
        .. "ProstheticsPlus.mountSlots,ProstheticsPlus.mountSlotPlace")
    local find = world.patches.server["Barotrauma.SwappableProsthetic.FindLinkedItems"]
    eq("FindLinkedItems by its empty parameter list (Before)", #find.Before.params, 0)
    eq("FindLinkedItems by its empty parameter list (After)", #find.After.params, 0)
    local can_put_patch = world.patches.server["Barotrauma.ItemInventory.CanBePutInSlot"].After
    eq("CanBePutInSlot by its four parameters", table.concat(can_put_patch.params, ","),
        "Barotrauma.Item,System.Int32,System.Boolean,System.Boolean")
    local sell_patch = world.patches.server["Barotrauma.CargoManager.IsItemSellable"].After
    eq("IsItemSellable by name only (the only method of that name)", sell_patch.params, nil)
    eq("its id", sell_patch.id, "ProstheticsPlus.mountSellable")
    check("the private members made reachable at load", world.accessible.linkedItems
        and world.accessible.lastSlotType and world.accessible.RestrictLinkedItemHandSlots)

    install_stubs()
    load_mount("server")
    eq("server patches", table.concat(world.patch_ids, ","), "ProstheticsPlus.mountCanPut,"
        .. "ProstheticsPlus.mountSellable,ProstheticsPlus.mountFindGuard,ProstheticsPlus.mountContained,"
        .. "ProstheticsPlus.mountRemoved,ProstheticsPlus.mountSetModeBefore,"
        .. "ProstheticsPlus.mountSetModeAfter,ProstheticsPlus.mountFindOrder")
    check("server think", hooks("think")["ProstheticsPlus.mountThink"] ~= nil)

    install_stubs()
    load_mount("client")
    eq("client patches", table.concat(world.patch_ids, ","), "ProstheticsPlus.mountCanPut,"
        .. "ProstheticsPlus.mountSellable,ProstheticsPlus.mountListBefore,ProstheticsPlus.mountListAfter,"
        .. "ProstheticsPlus.mountSlots,ProstheticsPlus.mountSlotPlace")
    local read = world.patches.client["Barotrauma.SwappableProsthetic.ClientEventRead"]
    eq("ClientEventRead by name only (IReadMessage is an interface LuaCs cannot name)", read.Before.params, nil)
    eq("its After-patch too", read.After.params, nil)
    eq("no client think", hooks("think")["ProstheticsPlus.mountThink"], nil)
end)

test("opening: a new arm at item.created and every arm at round start; other items untouched", function()
    install_stubs()
    world.round_started = false
    local old = new_arm("old")
    load_mount("sp")
    eq("closed before the round", raw(old).container.DrawInventory, false)
    local new = new_arm("new")
    fire("item.created", new)
    eq("a new arm opens", raw(new).container.DrawInventory, true)
    eq("drag and drop too", raw(new).container.AllowDragAndDrop, true)
    local crate = new_crate()
    fire("item.created", crate)
    fire("roundStart")
    eq("round start opens the old arm", raw(old).container.DrawInventory, true)
    eq("one on line", logs_matching("weapon mount on"), 1)
end)

-- Mount ------------------------------------------------------------------------------------------------

test("mount, worn: listed before the flashlight, marked by the game, restricted in think", function()
    local M, UAP, arm, player = worn_world()
    eq("built-in tools listed", listed(arm), "arm.baton,arm.flashlight")
    world.ops = {}
    local weapon = new_weapon("revolver", "W")
    to_hand(player, "RightHand", weapon)
    check("the revolver goes into the mount", put(arm, weapon, 3))
    eq("only the list cleared", ops(), "linked arm=nil")
    world.ops = {}
    tick({ arm })
    eq("rebuilt, then the flashlight moved last", listed(arm), "arm.baton,W,arm.flashlight")
    eq("index 1 (mode 2)", raw(weapon).ProstheticSwappableIndex, 1)
    eq("the flashlight's index 2 (mode 3)", raw(raw(arm).flashlight).ProstheticSwappableIndex, 2)
    eq("the container's layout unchanged", raw(arm).OwnInventory.slots[3], weapon)
    eq("the flashlight still in slot 2", raw(arm).OwnInventory.slots[2], raw(arm).flashlight)
    eq("stuck in the hand once out", unheld(weapon), false)
    eq("not for sale", raw(weapon).DisallowSelling, true)
    eq("the reorder at FindLinkedItems, then the think restricts the new list to the arm's hand", ops(),
        "linked arm=arm.baton,W,arm.flashlight; index W=1; index arm.flashlight=2; restrict arm=LeftHand")
    eq("no event of its own (FindLinkedItems raises one)", #world.events, 0)
    eq("the weapon kept to the left hand", raw(weapon).allowed, SLOT.LeftHand)
    eq("the baton too", raw(raw(arm).baton).allowed, SLOT.LeftHand)
    check("mounted", M.is_mounted(arm, weapon))
    check("auto hand counts it as the arm's", UAP.AutoHand.is_arm_tool(arm, weapon))
    check("not one of the arm's own tools", not UAP.AutoHand.is_own_tool(arm, weapon))
    world.ops = {}
    tick({ arm }, 10)
    eq("nothing more", ops(), "")
    set_mode(arm, player, 1)
    eq("mode 1 the baton", player.Inventory.limbs.LeftHand, raw(arm).baton)
    set_mode(arm, player, 2)
    eq("mode 2 puts the weapon in the arm's hand", player.Inventory.limbs.LeftHand, weapon)
    eq("the baton back in slot 1", raw(arm).OwnInventory.slots[1], raw(arm).baton)
    set_mode(arm, player, 3)
    eq("mode 3 the flashlight", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
    eq("the weapon back in the mount slot", raw(arm).OwnInventory.slots[3], weapon)
    set_mode(arm, player, 0)
    eq("mode 0 the bare hand", player.Inventory.limbs.LeftHand, nil)
    eq("the flashlight back in slot 2", raw(arm).OwnInventory.slots[2], raw(arm).flashlight)
    eq("no write by the mode changes (already in order)", ops(), "")
    eq("no invalid mode", world.invalid_modes, 0)
end)

test("mount with the flashlight out: it keeps its mode, the order waits for a lower mode", function()
    local _, _, arm, player = worn_world()
    set_mode(arm, player, 2)
    eq("flashlight out", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
    local weapon = new_weapon("divingknife", "K")
    check("the knife goes in", put(arm, weapon))
    eq("into the mount slot", raw(arm).OwnInventory.slots[3], weapon)
    world.ops = {}
    tick({ arm }, 3)
    eq("flashlight back at its index, the knife last", listed(arm), "arm.baton,arm.flashlight,K")
    eq("still mode 2", state_of(arm).mode, 2)
    eq("the flashlight stays in the hand", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
    eq("not reordered while the flashlight is the mode", ops(), "restrict arm=LeftHand")
    set_mode(arm, player, 1)
    eq("a lower mode: reordered", listed(arm), "arm.baton,K,arm.flashlight")
    eq("the baton out", player.Inventory.limbs.LeftHand, raw(arm).baton)
    eq("mode 1 kept", state_of(arm).mode, 1)
    eq("the indexes follow", raw(weapon).ProstheticSwappableIndex .. "," .. raw(raw(arm).flashlight).ProstheticSwappableIndex,
        "1,2")
    eq("single player: no event of its own", #world.events, 0)
    set_mode(arm, player, 2)
    eq("mode 2 the knife", player.Inventory.limbs.LeftHand, weapon)
    set_mode(arm, player, 3)
    eq("mode 3 the flashlight", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
end)

test("mount with the baton out: reordered at once, the baton keeps mode 1", function()
    local _, _, arm, player = worn_world()
    set_mode(arm, player, 1)
    local weapon = new_weapon("revolver", "W")
    check("the revolver goes in", put(arm, weapon, 3))
    tick({ arm })
    eq("reordered", listed(arm), "arm.baton,W,arm.flashlight")
    eq("mode 1", state_of(arm).mode, 1)
    eq("the baton stays in the hand", player.Inventory.limbs.LeftHand, raw(arm).baton)
    set_mode(arm, player, 2)
    eq("mode 2 the weapon", player.Inventory.limbs.LeftHand, weapon)
end)

test("a server reorder on a mode change raises the arm's event with the new list; one at FindLinkedItems none",
    function()
    install_stubs()
    load_mount("server")
    local player = new_character()
    local arm = new_arm()
    wear(player, arm, "Left")
    tick({ arm })
    set_mode(arm, player, 2)
    check("the revolver goes in", put(arm, new_weapon("revolver", "W"), 3))
    tick({ arm })
    eq("deferred", listed(arm), "arm.baton,arm.flashlight,W")
    eq("no event yet", #world.events, 0)
    set_mode(arm, player, 0)
    eq("reordered", listed(arm), "arm.baton,W,arm.flashlight")
    eq("one event", #world.events, 1)
    local event = world.events[1]
    eq("for the arm", event.entity, arm)
    eq("ComponentStateEventData", event.data.type, "Barotrauma.Item+ComponentStateEventData")
    eq("of the SwappableProsthetic", event.data.component, state_of(arm).proxy)
    eq("with no extra data", event.data.data, nil)
    eq("its list as sent: the new order", event.list, "arm.baton,W,arm.flashlight")
    set_mode(arm, player, 1)
    eq("already in order: no more events", #world.events, 1)
    local weapon = state_of(arm).linked[2]
    to_crate(new_crate(), weapon)
    tick({ arm })
    check("mounted again", put(arm, weapon, 3))
    tick({ arm })
    eq("reordered at FindLinkedItems", listed(arm), "arm.baton,W,arm.flashlight")
    eq("no event of its own there (the game's carries the list at send time)", #world.events, 1)

    -- The type missing, then its constructor failing.
    for _, broken in ipairs({ "event_type_throws", "event_make_throws" }) do
        install_stubs()
        load_mount("server")
        player = new_character()
        arm = new_arm()
        wear(player, arm, "Left")
        world[broken] = true
        tick({ arm })
        set_mode(arm, player, 2)
        put(arm, new_weapon("revolver", "W"), 3)
        tick({ arm })
        set_mode(arm, player, 0)
        eq(broken .. ": nothing written", listed(arm), "arm.baton,arm.flashlight,W")
        eq(broken .. ": one order-off line", logs_matching("mount order off: "), 1)
        eq(broken .. ": the mount stays on", ProstheticsPlus.Mount.enabled, true)
    end
end)

test("mount, unworn (in a crate): listed, kept in the arm, no hand restriction", function()
    install_stubs()
    load_mount("sp")
    local crate = new_crate()
    local arm = new_arm()
    to_crate(crate, arm)
    tick({ arm })
    local weapon = new_weapon("stungun", "S")
    check("the stun gun goes in", put(arm, weapon, 3))
    world.ops = {}
    tick({ arm }, 3)
    eq("listed before the flashlight", listed(arm), "arm.baton,S,arm.flashlight")
    eq("reordered, then restricted to no hand: its own slots", ops(),
        "linked arm=arm.baton,S,arm.flashlight; index S=1; index arm.flashlight=2; restrict arm=None")
    eq("own slots", raw(weapon).allowed, nil)
    eq("stays in the arm", raw(arm).OwnInventory.slots[3], weapon)
end)

test("an arm removed before its list is rebuilt is dropped from the think's work, with no failure", function()
    install_stubs()
    local M = load_mount("sp")
    local crate = new_crate()
    local arm = new_arm()
    to_crate(crate, arm)
    tick({ arm })
    check("the revolver goes in", put(arm, new_weapon("revolver", "W"), 3))
    check("waiting for the rebuilt list", M.restrict[arm.ID] == arm)
    raw(arm).Removed = true
    world.ops = {}
    tick({}) -- the removed arm has no Update; only the think runs
    eq("forgotten", next(M.restrict), nil)
    eq("no restriction applied", ops(), "")
    eq("no off line", logs_matching("mount off: "), 0)
    eq("still on", M.enabled, true)
end)

-- Unmount ----------------------------------------------------------------------------------------------

test("unmount, worn: the weapon is a plain weapon again, in the order that keeps it out", function()
    local M, UAP, arm, player, weapon = mounted_world()
    local crate = new_crate()
    to_crate(crate, weapon)
    eq("clear the marks, restore slots, then clear the list", ops(),
        "index W=-1; unheld W=true; selling W=false; restrict arm=None; linked arm=nil")
    eq("own slots back", raw(weapon).allowed, nil)
    world.ops = {}
    tick({ arm }, 5)
    eq("rebuilt without it", listed(arm), "arm.baton,arm.flashlight")
    eq("the built-in tools restricted again", ops(), "restrict arm=LeftHand")
    eq("the weapon stays in the crate", raw(weapon).ParentInventory, raw(crate).OwnInventory)
    eq("index stays -1", raw(weapon).ProstheticSwappableIndex, -1)
    check("can be unheld", unheld(weapon))
    eq("sellable", raw(weapon).DisallowSelling, false)
    check("not mounted", not M.is_mounted(arm, weapon))
    check("auto hand: foreign", not UAP.AutoHand.is_arm_tool(arm, weapon))
    eq("the flashlight's index back to 1 by the game", raw(raw(arm).flashlight).ProstheticSwappableIndex, 1)
    set_mode(arm, player, 3)
    eq("no mode 3 left", player.Inventory.limbs.LeftHand, nil)
    set_mode(arm, player, 2)
    eq("mode 2 the flashlight again", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
end)

test("a tool list another mod registered as userdata: mount, one weapon at a time and unmount as with a table",
    function()
    local M, _, arm, player = worn_world()
    world.registered_lists = true
    check("linkedItems reaches Lua as userdata", type(raw(arm).state.proxy.linkedItems) == "userdata")
    local weapon = new_weapon("revolver", "W")
    check("the revolver goes into the mount", put(arm, weapon, 3))
    tick({ arm })
    eq("rebuilt and reordered", listed(arm), "arm.baton,W,arm.flashlight")
    check("mounted", M.is_mounted(arm, weapon))
    set_mode(arm, player, 2)
    eq("mode 2 the weapon", player.Inventory.limbs.LeftHand, weapon)
    local second = new_weapon("stungun", "S")
    to_hand(player, "RightHand", second)
    check("a second is refused while the first is out", not put(arm, second, 3))
    eq("selling: refused with the weapon out", sellable(arm), false)
    set_mode(arm, player, 0)
    local crate = new_crate()
    world.ops = {}
    to_crate(crate, weapon)
    eq("unmounted as with a table", ops(),
        "index W=-1; unheld W=true; selling W=false; restrict arm=None; linked arm=nil")
    tick({ arm }, 5)
    check("not mounted", not M.is_mounted(arm, weapon))
    eq("still on", M.enabled, true)
    eq("no off line", logs_matching("mount off"), 0)
end)

test("a tool list that cannot be read: not mounted, the mount off once, a sale or put refused", function()
    local M, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    world.unreadable_lists = true
    local second = new_weapon("stungun", "S")
    to_hand(player, "RightHand", second)
    eq("a put of a second weapon refused", put(arm, second, 3), false)
    eq("off line", logs_matching("mount off: could not read a Security Arm's tool list: cannot access field Count"), 1)
    eq("off", M.enabled, false)
    check("not mounted", not M.is_mounted(arm, weapon))
    eq("closed", raw(arm).container.DrawInventory, false)
    eq("selling: still refused (public reads)", sellable(arm), false)
end)

test("unmount, worn, straight into the arm's own free hand: held as a plain weapon", function()
    local _, _, arm, player, weapon = mounted_world()
    to_hand(player, "LeftHand", weapon)
    eq("unmounted", ops(), "index W=-1; unheld W=true; selling W=false; restrict arm=None; linked arm=nil")
    tick({ arm }, 3)
    eq("not re-listed from the hand", listed(arm), "arm.baton,arm.flashlight")
    eq("still in the hand", player.Inventory.limbs.LeftHand, weapon)
    eq("mode 0", state_of(arm).mode, 0)
    check("can be unheld", unheld(weapon))
end)

test("unmount, unworn: the arm does not pull the weapon back", function()
    install_stubs()
    load_mount("sp")
    local crate = new_crate()
    local arm = new_arm()
    to_crate(crate, arm)
    local weapon = new_weapon("machinepistol", "P")
    put(arm, weapon, 3)
    tick({ arm }, 2)
    eq("listed", listed(arm), "arm.baton,P,arm.flashlight")
    world.ops = {}
    local player = new_character()
    to_hand(player, "RightHand", weapon)
    eq("unmounted at once", ops(), "index P=-1; unheld P=true; selling P=false; restrict arm=None; linked arm=nil")
    tick({ arm }, 20)
    eq("the weapon stays in the player's hand", player.Inventory.limbs.RightHand, weapon)
    eq("never put back", raw(arm).OwnInventory.slots[3], nil)
    eq("no failed put", world.warnings, 0)
    eq("rebuilt without it", listed(arm), "arm.baton,arm.flashlight")
end)

test("a mode change is not an unmount; nor is auto hand's stow and switch-back", function()
    local M, UAP, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    eq("the weapon is in the hand", player.Inventory.limbs.LeftHand, weapon)
    eq("nothing written", ops(), "")
    eq("still listed", listed(arm), "arm.baton,W,arm.flashlight")
    eq("still stuck in the hand", unheld(weapon), false)
    tick({ arm }, 3)
    eq("mode 2 kept", state_of(arm).mode, 2)
    set_mode(arm, player, 1)
    eq("back in the mount, baton out", raw(arm).OwnInventory.slots[3], weapon)
    eq("baton in the hand", player.Inventory.limbs.LeftHand, raw(arm).baton)
    set_mode(arm, player, 2)
    eq("nothing written by the mode changes", ops(), "")
    eq("no move left marked", next(M.moving), nil)

    local AH = UAP.AutoHand
    local stowed = AH.stow(player, new_item("handcuffs"), function() return true end)
    eq("auto hand stows the weapon", #stowed, 1)
    eq("into its own slot", raw(arm).OwnInventory.slots[3], weapon)
    eq("the entry is the weapon", stowed[1].tool, weapon)
    eq("switched back", AH.try_switch_back(stowed[1]), "done")
    eq("in the hand again", player.Inventory.limbs.LeftHand, weapon)
    eq("nothing written by auto hand", ops(), "")
    eq("still listed after auto hand", listed(arm), "arm.baton,W,arm.flashlight")
    eq("no move left marked after auto hand", next(M.moving), nil)
end)

test("auto hand forgets a weapon unmounted while it was stowed", function()
    local _, UAP, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    local AH = UAP.AutoHand
    local stowed = AH.stow(player, new_item("handcuffs"), function() return true end)
    eq("stowed", #stowed, 1)
    to_crate(new_crate(), weapon)
    eq("gone from the arm: forgotten", AH.try_switch_back(stowed[1]), "forget")
end)

test("one weapon at a time: a second is refused while the first is out, and the first can go back", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    local second = new_weapon("stungun", "S")
    to_hand(player, "RightHand", second)
    check("refused into the free mount slot", not put(arm, second, 3))
    eq("still in the right hand", player.Inventory.limbs.RightHand, second)
    eq("nothing written", ops(), "")
    set_mode(arm, player, 0)
    eq("the first goes back to its slot", raw(arm).OwnInventory.slots[3], weapon)
    tick({ arm })
    eq("mode 0", state_of(arm).mode, 0)
    check("the slot is full: the second still cannot go in", not put(arm, second, 3))
    check("a built-in tool's slot never takes it", not put(arm, second, 1))
end)

test("the arm taken off with the weapon out: the weapon goes back into its arm, still a mode", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    local crate = new_crate()
    to_crate(crate, arm)
    player.Inventory.limbs.LeftHandProsthetic = nil
    tick({ arm }, 3)
    eq("the weapon is back in the mount", raw(arm).OwnInventory.slots[3], weapon)
    eq("no failed put", world.warnings, 0)
    eq("still listed in order", listed(arm), "arm.baton,W,arm.flashlight")
    eq("only the game's restore of the slots", ops(), "")
    wear(player, arm, "Right")
    tick({ arm }, 2)
    set_mode(arm, player, 2)
    eq("a mode on the other side too", player.Inventory.limbs.RightHand, weapon)
    set_mode(arm, player, 3)
    eq("the flashlight still last there", player.Inventory.limbs.RightHand, raw(arm).flashlight)
    set_mode(arm, player, 1)
    eq("the baton first", player.Inventory.limbs.RightHand, raw(arm).baton)
    eq("still in order, nothing rewritten", ops(), "")
    eq("no crash", world.insert_errors, 0)
end)

test("the arm taken off with the flashlight out and put on again, other hand: no crash, same order", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 3)
    eq("the flashlight out", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
    to_crate(new_crate(), arm)
    tick({ arm }, 2)
    eq("the flashlight back in slot 2", raw(arm).OwnInventory.slots[2], raw(arm).flashlight)
    wear(player, arm, "Right")
    tick({ arm }, 2)
    eq("still in order", listed(arm), "arm.baton,W,arm.flashlight")
    for mode, tool in ipairs({ raw(arm).baton, weapon, raw(arm).flashlight }) do
        set_mode(arm, player, mode)
        eq("mode " .. mode .. " on the right", player.Inventory.limbs.RightHand, tool)
    end
    eq("no crash", world.insert_errors, 0)
    eq("no invalid mode", world.invalid_modes, 0)
end)

test("auto hand switches a stowed mounted weapon back while the mount is off: still a mode", function()
    local M, UAP, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    local AH = UAP.AutoHand
    local stowed = AH.stow(player, new_item("handcuffs"), function() return true end)
    eq("stowed into the mount", raw(arm).OwnInventory.slots[3], weapon)
    M.fail("test")
    eq("kept and switched back", AH.try_switch_back(stowed[1]), "done")
    eq("in the arm's hand again", player.Inventory.limbs.LeftHand, weapon)
    eq("still listed by the game", listed(arm), "arm.baton,W,arm.flashlight")
    eq("nothing written", ops(), "")
    eq("one off line", logs_matching("mount off: "), 1)
end)

test("auto hand forgets a stowed built-in tool once the mounted weapon is the arm's mode", function()
    local _, UAP, arm, player, weapon = mounted_world()
    set_mode(arm, player, 1)
    local AH = UAP.AutoHand
    local stowed = AH.stow(player, new_item("handcuffs"), function() return true end)
    eq("the baton stowed", stowed[1].tool, raw(arm).baton)
    set_mode(arm, player, 2)
    eq("the weapon in the arm's hand", player.Inventory.limbs.LeftHand, weapon)
    eq("forgotten: the arm's tool is already in the hand", AH.try_switch_back(stowed[1]), "forget")
    eq("the weapon stays", player.Inventory.limbs.LeftHand, weapon)
end)

test("a destroyed weapon no longer counts as out: another can be mounted", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    raw(weapon).Removed = true
    player.Inventory.limbs.LeftHand = nil
    raw(weapon).ParentInventory = nil
    local second = new_weapon("stungun", "S")
    check("the second goes into the free mount slot", put(arm, second, 3))
end)

test("a SetMode that raised leaves no move marked past the next think: a later removal unmounts", function()
    local M, _, arm, _, weapon = mounted_world()
    patch("Barotrauma.SwappableProsthetic.SetMode", "Before")(state_of(arm).proxy, {})
    eq("marked as moving", M.moving[arm.ID], 1)
    tick({ arm })
    eq("forgotten by the think", next(M.moving), nil)
    to_crate(new_crate(), weapon)
    eq("unmounted", ops(), "index W=-1; unheld W=true; selling W=false; restrict arm=None; linked arm=nil")
end)

test("the mounted weapon is not mounted while the mount is off", function()
    local M, UAP, arm, _, weapon = mounted_world()
    check("mounted while on", M.is_mounted(arm, weapon))
    M.fail("test")
    check("not mounted once off", not M.is_mounted(arm, weapon))
    check("auto hand: foreign", not UAP.AutoHand.is_arm_tool(arm, weapon))
end)

-- Selling and deconstructing ----------------------------------------------------------------------------

test("selling: an arm holding a weapon is not sellable, listed yet or not; an empty mount sells", function()
    install_stubs()
    local M = load_mount("sp")
    local crate = new_crate()
    local arm = new_arm()
    to_crate(crate, arm)
    tick({ arm })
    eq("an empty mount sells", sellable(arm), true)
    local weapon = new_weapon("revolver", "W")
    check("mounted", put(arm, weapon, 3))
    eq("refused before the list is rebuilt", sellable(arm), false)
    tick({ arm })
    eq("refused once listed", sellable(arm), false)
    eq("the weapon itself: the game's mark", sellable(weapon), false)
    eq("a crate sells", sellable(crate), true)
    raw(arm).DisallowSelling = true
    eq("the game's own refusal kept", sellable(arm), false)
    raw(arm).DisallowSelling = false
    local player = new_character()
    to_hand(player, "RightHand", weapon)
    eq("unmounted: sells again", sellable(arm), true)
    eq("the weapon sells too", sellable(weapon), true)
    put(arm, weapon, 3)
    tick({ arm })
    M.fail("test")
    eq("the game alone would sell it, the weapon marked DisallowSelling", game_sellable(arm), true)
    eq("mount off: still refused", sellable(arm), false)
end)

test("selling: a worn arm with its weapon out is not sellable", function()
    local _, _, arm, player = mounted_world()
    set_mode(arm, player, 2)
    eq("refused", sellable(arm), false)
end)

test("deconstructing: an arm holding a weapon is refused and stays where it was; an empty one goes in", function()
    install_stubs()
    load_mount("sp")
    local crate = new_crate()
    local deconstructor = new_deconstructor()
    local arm = new_arm()
    to_crate(crate, arm)
    tick({ arm })
    local weapon = new_weapon("divingknife", "K")
    check("mounted", put(arm, weapon, 3))
    eq("refused before the list is rebuilt", put_in(deconstructor, arm), false)
    tick({ arm })
    eq("refused once listed", put_in(deconstructor, arm), false)
    eq("the arm stays in the crate", raw(arm).ParentInventory, raw(crate).OwnInventory)
    eq("the deconstructor stays empty", raw(deconstructor).OwnInventory.slots[1], nil)
    eq("the weapon stays mounted", raw(arm).OwnInventory.slots[3], weapon)
    check("a loaded arm still goes into a crate", put_in(new_crate(), arm))
    check("other items still go into the deconstructor", put_in(deconstructor, new_item("handcuffs")))
    local player = new_character()
    to_hand(player, "RightHand", weapon)
    check("an empty arm goes in", put_in(deconstructor, arm))
    eq("in the deconstructor", raw(arm).Container, deconstructor)
    eq("a weapon cannot go into an arm in a deconstructor", put(arm, weapon, 3), false)
    eq("the weapon stays in the hand", player.Inventory.limbs.RightHand, weapon)
end)

test("a put into an ordinary container reads only the container's identifier, its components once per kind", function()
    install_stubs()
    local M = load_mount("sp")
    local first, second = new_crate(), new_crate()
    local item = new_item("handcuffs")
    check("into the first crate", put_in(first, item))
    eq("the item's prefab never read", raw(item).prefab_reads, nil)
    eq("the crate's identifier read once", raw(first).prefab_reads, 1)
    raw(second).trap = true
    check("into a second crate of the same kind", put_in(second, item))
    eq("its components not read again", logs_matching("mount off: "), 0)
    eq("still on", M.enabled, true)
    eq("still never the item's prefab", raw(item).prefab_reads, nil)
end)

test("deconstructing: a worn arm with its weapon out is refused", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    eq("refused", put_in(new_deconstructor(), arm), false)
    eq("still worn", player.Inventory.limbs.LeftHandProsthetic, arm)
    eq("the weapon still out", player.Inventory.limbs.LeftHand, weapon)
end)

test("mount off: the sale and deconstructor refusals hold, on public reads only", function()
    install_stubs()
    local M = load_mount("sp")
    local crate, deconstructor = new_crate(), new_deconstructor()
    local stored = new_arm("stored")
    to_crate(crate, stored)
    local empty = new_arm("empty")
    to_crate(crate, empty)
    tick({ stored, empty })
    local weapon = new_weapon("revolver", "W")
    check("mounted", put(stored, weapon, 3))
    tick({ stored, empty })
    check("the empty arm goes into the deconstructor while on", put_in(deconstructor, empty))
    M.fail("test")
    world.swappable_throws = true -- the arm's list and other private members now raise
    eq("the game alone would sell the stored arm", game_sellable(stored), true)
    eq("the stored arm's sale refused", sellable(stored), false)
    eq("the stored arm refused by the deconstructor", put_in(deconstructor, stored), false)
    eq("the stored arm stays in the crate", raw(stored).ParentInventory, raw(crate).OwnInventory)
    eq("a weapon refused by an arm in a deconstructor", put(empty, new_weapon("stungun", "S"), 3), false)
    check("other items still go into the deconstructor", put_in(deconstructor, new_item("handcuffs")))
    eq("an empty arm still sells", sellable(empty), true)
    eq("one off line", logs_matching("mount off: "), 1)

    -- A worn arm with its weapon out as the current mode.
    local M2, _, arm, player, out = mounted_world()
    set_mode(arm, player, 2)
    M2.fail("test")
    world.swappable_throws = true
    eq("worn, weapon out: sale refused", sellable(arm), false)
    eq("worn, weapon out: deconstructor refused", put_in(new_deconstructor(), arm), false)
    eq("the weapon still out", player.Inventory.limbs.LeftHand, out)
end)

test("a refusal check that raises refuses: a sale, a deconstructor put, a put into an arm; elsewhere allows", function()
    local M, _, arm, player = mounted_world()
    set_mode(arm, player, 2)
    world.swappable_throws = true -- the weapon is out: the check reads the arm's list, which raises
    eq("the game alone would sell it", game_sellable(arm), true)
    eq("the sale refused", sellable(arm), false)
    eq("off with one line", logs_matching("mount off: "), 1)
    eq("off", M.enabled, false)
    world.swappable_throws = false

    -- Once off, a check that raises still refuses, and logs nothing more.
    local deconstructor = new_deconstructor()
    local broken = new_arm("broken")
    raw(broken).OwnInventory = nil -- reading its contents raises
    eq("a sale of an arm whose contents cannot be read", sellable(broken), false)
    eq("a deconstructor put of it", put_in(deconstructor, broken), false)
    eq("still one off line", logs_matching("mount off: "), 1)

    install_stubs()
    load_mount("sp")
    local hidden = new_crate()
    raw(hidden).Prefab = nil -- a put into it cannot tell what it is
    check("a put into an ordinary container that raises is allowed", put_in(hidden, new_item("handcuffs")))
    eq("and turns the mount off", logs_matching("mount off: "), 1)
end)

test("an item inside a Security Arm is never sellable: batteries, the mounted weapon, its ammo; others are", function()
    install_stubs()
    local crate = new_crate()
    local arm = new_arm()
    to_crate(crate, arm)
    local M = load_mount("sp") -- opens the arm
    tick({ arm })
    eq("the arm open", raw(arm).container.DrawInventory, true)
    local baton = raw(arm).baton
    give_container(baton, 1)
    local battery = new_item("batterycell", "cell")
    place(baton, battery)
    eq("the game alone would sell the baton's battery", game_sellable(battery), true)
    eq("the battery in the baton of an unworn arm refused", sellable(battery), false)
    local weapon = new_weapon("revolver", "W")
    give_container(weapon, 1)
    check("mounted", put(arm, weapon, 3))
    eq("the game alone would sell the empty weapon before the list is rebuilt", game_sellable(weapon), true)
    eq("the mounted weapon refused", sellable(weapon), false)
    local ammo = new_item("revolverround", "ammo")
    place(weapon, ammo)
    eq("the game alone would sell its ammo", game_sellable(ammo), true)
    eq("the ammo in the mounted weapon refused", sellable(ammo), false)
    local flashlight = new_item("flashlight", "torch")
    give_container(flashlight, 1)
    to_crate(crate, flashlight)
    local other = new_item("batterycell", "other cell")
    place(flashlight, other)
    eq("a battery elsewhere sells", sellable(other), true)
    eq("a flashlight elsewhere sells", sellable(new_item("flashlight")), true)

    -- Mount off: the rule stays (here the arm stays open, as when closing it failed).
    M.fail("test")
    raw(arm).container.DrawInventory = true
    eq("off: the battery refused", sellable(battery), false)
    eq("off: the ammo refused", sellable(ammo), false)
    eq("off: a battery elsewhere sells", sellable(other), true)
end)

-- Save and load ----------------------------------------------------------------------------------------

test("save and load: a mounted weapon is a mode again, the order put back at load", function()
    local M, _, arm, player, weapon = mounted_world()
    save_and_load(arm)
    reload_lua()
    tick({ arm }, 2)
    eq("listed from the container, then reordered", listed(arm), "arm.baton,W,arm.flashlight")
    eq("the reorder the only Lua write", ops(),
        "linked arm=arm.baton,W,arm.flashlight; index W=1; index arm.flashlight=2")
    eq("restricted by the game", raw(weapon).allowed, SLOT.LeftHand)
    check("mounted", ProstheticsPlus.Mount.is_mounted(arm, weapon))
    check("the old state is gone", M ~= ProstheticsPlus.Mount)
    set_mode(arm, player, 2)
    eq("mode 2", player.Inventory.limbs.LeftHand, weapon)
end)

-- The tool each mode puts in the hand, in the new order (bare hand, baton, weapon, flashlight).
local function tool_of(arm, weapon, mode)
    return ({ raw(arm).baton, weapon, raw(arm).flashlight })[mode]
end

test("save and load in each mode with the new order: the same tool in the hand, no crash", function()
    for mode = 0, 3 do
        local _, _, arm, player, weapon = mounted_world()
        set_mode(arm, player, mode)
        save_and_load(arm)
        reload_lua()
        tick({ arm }, 2)
        local tag = "mode " .. mode .. ": "
        eq(tag .. "in order", listed(arm), "arm.baton,W,arm.flashlight")
        eq(tag .. "the same tool in the hand", player.Inventory.limbs.LeftHand, tool_of(arm, weapon, mode))
        eq(tag .. "the same mode", state_of(arm).mode, mode)
        eq(tag .. "no crash", world.insert_errors, 0)
        eq(tag .. "no invalid mode", world.invalid_modes, 0)
        eq(tag .. "no off line", logs_matching(" off: "), 0)
    end
end)

test("save and load with the weapon in the hand: listed from its saved index, a second refused first", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    save_and_load(arm)
    reload_lua()
    local second = new_weapon("revolver", "R2")
    check("refused before the list is built", not put(arm, second, 3))
    tick({ arm }, 2)
    eq("re-listed at its index", listed(arm), "arm.baton,W,arm.flashlight")
    eq("in the hand", player.Inventory.limbs.LeftHand, weapon)
    eq("mode 2 again", state_of(arm).mode, 2)
    set_mode(arm, player, 0)
    eq("goes back to its slot", raw(arm).OwnInventory.slots[3], weapon)
end)

-- A worn arm with the revolver mounted in a 1.0.4 world: the game's order (the weapon after the
-- flashlight, mode 2 the flashlight and 3 the weapon), no script loaded. Then `old_mode` as the saved mode.
local function old_world(old_mode)
    install_stubs()
    local player = new_character()
    local arm = new_arm()
    wear(player, arm, "Left")
    local weapon = new_weapon("revolver", "W")
    check("the revolver goes into the mount", put(arm, weapon, 3))
    tick({ arm })
    eq("the old order", listed(arm), "arm.baton,arm.flashlight,W")
    set_mode(arm, player, old_mode)
    return arm, player, weapon
end

test("a 1.0.4 save (the weapon after the flashlight) in each mode: loads, reordered once the mode allows", function()
    -- old mode -> the tool in the hand at load, the list at load
    local cases = {
        [0] = { tool = nil, list = "arm.baton,W,arm.flashlight" },
        [1] = { tool = "baton", list = "arm.baton,W,arm.flashlight" },
        [2] = { tool = "flashlight", list = "arm.baton,arm.flashlight,W" },
        [3] = { tool = "weapon", list = "arm.baton,arm.flashlight,W" },
    }
    for old_mode = 0, 3 do
        local arm, player, weapon = old_world(old_mode)
        local case = cases[old_mode]
        local want = case.tool == "weapon" and weapon or (case.tool and raw(arm)[case.tool])
        save_and_load(arm)
        reload_lua()
        tick({ arm }, 2)
        local tag = "old mode " .. old_mode .. ": "
        eq(tag .. "the same tool in the hand", player.Inventory.limbs.LeftHand, want)
        eq(tag .. "the list at load", listed(arm), case.list)
        eq(tag .. "the same mode", state_of(arm).mode, old_mode)
        eq(tag .. "no crash", world.insert_errors, 0)
        eq(tag .. "no invalid mode", world.invalid_modes, 0)
        set_mode(arm, player, 0)
        eq(tag .. "in order from the bare hand on", listed(arm), "arm.baton,W,arm.flashlight")
        for mode = 1, 3 do
            set_mode(arm, player, mode)
            eq(tag .. "then mode " .. mode, player.Inventory.limbs.LeftHand, tool_of(arm, weapon, mode))
        end
        eq(tag .. "no off line", logs_matching(" off: "), 0)
    end
end)

-- The same items in a fresh Lua state with no script loaded (LuaCs off, or the mod removed).
local function load_without_lua()
    local items, kept = world.items, raws
    install_stubs()
    world.items, raws = items, kept
end

test("LuaCs off after a save with the new order: the game alone loads each mode, the same tool, no crash", function()
    -- mode -> the list the game builds alone
    local lists = {
        [0] = "arm.baton,arm.flashlight,W", [1] = "arm.baton,arm.flashlight,W",
        [2] = "arm.baton,W,arm.flashlight", [3] = "arm.baton,W,arm.flashlight",
    }
    for mode = 0, 3 do
        local _, _, arm, player, weapon = mounted_world()
        set_mode(arm, player, mode)
        save_and_load(arm)
        load_without_lua()
        tick({ arm }, 2)
        local tag = "mode " .. mode .. ": "
        eq(tag .. "no patch", next(world.patches), nil)
        eq(tag .. "the game's list", listed(arm), lists[mode])
        eq(tag .. "the same tool in the hand", player.Inventory.limbs.LeftHand, tool_of(arm, weapon, mode))
        eq(tag .. "the same mode", state_of(arm).mode, mode)
        eq(tag .. "no crash", world.insert_errors, 0)
        eq(tag .. "no invalid mode", world.invalid_modes, 0)
    end
end)

-- The gun out of the mount -------------------------------------------------------------------------------

test("the weapon taken out of the mount in each mode it can be: the list rebuilt, no crash", function()
    for _, mode in ipairs({ 0, 1, 3 }) do
        local M, _, arm, player, weapon = mounted_world()
        set_mode(arm, player, mode)
        to_crate(new_crate(), weapon)
        local tag = "mode " .. mode .. ": "
        eq(tag .. "unmounted", raw(weapon).ProstheticSwappableIndex, -1)
        tick({ arm }, 2)
        eq(tag .. "the built-in tools listed", listed(arm), "arm.baton,arm.flashlight")
        eq(tag .. "no crash", world.insert_errors, 0)
        eq(tag .. "no off line", logs_matching(" off: "), 0)
        eq(tag .. "the mount on", M.enabled, true)
        local in_hand = ({ [0] = nil, [1] = raw(arm).baton, [3] = raw(arm).flashlight })[mode]
        eq(tag .. "the same tool in the hand", player.Inventory.limbs.LeftHand, in_hand)
        set_mode(arm, player, 2)
        eq(tag .. "mode 2 the flashlight", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
        set_mode(arm, player, 0)
        eq(tag .. "the flashlight back", raw(arm).OwnInventory.slots[2], raw(arm).flashlight)
    end
    -- Mode 2: the weapon is stuck in the hand (CanBeUnheld false), so it cannot be taken out.
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    eq("mode 2: stuck in the hand", unheld(weapon), false)
end)

test("the weapon taken out with the flashlight in the hand: the guard lowers its index; without it the game throws",
    function()
    local M, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 3)
    eq("the flashlight's index 2", raw(raw(arm).flashlight).ProstheticSwappableIndex, 2)
    to_crate(new_crate(), weapon)
    world.ops = {}
    tick({ arm })
    eq("lowered to the one item left in the arm, before the game reads it", ops(),
        "index arm.flashlight=1; restrict arm=LeftHand")
    eq("no crash", world.insert_errors, 0)
    eq("the flashlight listed after the baton", listed(arm), "arm.baton,arm.flashlight")
    eq("still in the hand", player.Inventory.limbs.LeftHand, raw(arm).flashlight)
    tick({ arm })
    eq("the game's sync to mode 2", state_of(arm).mode, 2)
    eq("the game's one warning for mode 3 meanwhile (ValidateMode)", world.invalid_modes, 1)
    eq("no order line", logs_matching("mount order off"), 0)
    eq("the mount on", M.enabled, true)

    -- The same without the guard: List.Insert past the end throws inside FindLinkedItems.
    local _, _, arm2, player2, weapon2 = mounted_world()
    set_mode(arm2, player2, 3)
    world.patches.server["Barotrauma.SwappableProsthetic.FindLinkedItems"].Before = nil
    to_crate(new_crate(), weapon2)
    local ok, err = pcall(tick, { arm2 })
    eq("without the guard: the game throws", ok, false)
    check("the Insert error", tostring(err):find("ArgumentOutOfRangeException", 1, true) ~= nil, tostring(err))
    eq("one Insert error", world.insert_errors, 1)
end)

test("a FindLinkedItems that throws leaves no mark past the next think: a later mode change reorders", function()
    local M, _, arm, player = worn_world()
    local find = world.patches.server["Barotrauma.SwappableProsthetic.FindLinkedItems"]
    find.Before.fn(state_of(arm).proxy, {}) -- the guard ran, then the method threw: no After-patch
    eq("marked as finding", M.finding[arm.ID], true)
    tick({ arm })
    eq("forgotten by the think", next(M.finding), nil)
    set_mode(arm, player, 2)
    put(arm, new_weapon("revolver", "W"), 3)
    tick({ arm })
    set_mode(arm, player, 0)
    eq("reordered on the mode change", listed(arm), "arm.baton,W,arm.flashlight")
end)

test("mount off: the guard still runs, nothing is reordered", function()
    local M, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 3)
    M.fail("test")
    to_crate(new_crate(), weapon)
    state_of(arm).linked = nil -- the next Update rebuilds the list (as after a load)
    tick({ arm })
    eq("no crash", world.insert_errors, 0)
    eq("the flashlight in the hand", player.Inventory.limbs.LeftHand, raw(arm).flashlight)

    local M2, _, arm2, player2 = worn_world()
    M2.fail("test")
    world.ops = {}
    set_mode(arm2, player2, 1)
    local w = new_weapon("revolver", "W2")
    put(arm2, w, 3)
    state_of(arm2).linked = nil
    tick({ arm2 })
    eq("the game's order kept", listed(arm2), "arm.baton,arm.flashlight,W2")
    set_mode(arm2, player2, 0)
    eq("not reordered on a mode change either", listed(arm2), "arm.baton,arm.flashlight,W2")
    eq("no list written", ops():find("linked", 1, true), nil)
end)

test("an order that raises: one order-off line, the game's list kept, the mount stays on", function()
    local M, _, arm, player = worn_world()
    world.mode_throws = true
    local weapon = new_weapon("revolver", "W")
    check("mounted", put(arm, weapon, 3))
    tick({ arm })
    eq("the game's order", listed(arm), "arm.baton,arm.flashlight,W")
    eq("one order-off line", logs_matching("mount order off: "), 1)
    eq("with the reason", logs_matching("the Mode read broke"), 1)
    eq("no mount-off line", logs_matching("mount off: "), 0)
    eq("the mount on", M.enabled, true)
    check("mounted", M.is_mounted(arm, weapon))
    world.mode_throws = false
    set_mode(arm, player, 0)
    eq("no more reordering", listed(arm), "arm.baton,arm.flashlight,W")
    eq("still one line", logs_matching("mount order off: "), 1)
    set_mode(arm, player, 3)
    eq("the game's own mode 3: the weapon", player.Inventory.limbs.LeftHand, weapon)
end)

test("save and load with the weapon in the hand: that weapon itself can go back before the list is built", function()
    local _, _, arm, player, weapon = mounted_world()
    set_mode(arm, player, 2)
    save_and_load(arm)
    reload_lua()
    check("the held weapon is not counted against itself", put(arm, weapon, 3))
    eq("in its slot", raw(arm).OwnInventory.slots[3], weapon)
end)

test("save and load, unmounted before the arm rebuilds its list: never listed again", function()
    local _, _, arm, player, weapon = mounted_world()
    save_and_load(arm)
    reload_lua()
    to_hand(player, "LeftHand", weapon)
    eq("marks cleared, no restriction to undo", ops(), "index W=-1; unheld W=true; selling W=false; linked arm=nil")
    tick({ arm }, 3)
    eq("not listed from the hand", listed(arm), "arm.baton,arm.flashlight")
    eq("still held", player.Inventory.limbs.LeftHand, weapon)
    check("can be unheld", unheld(weapon))
end)

-- Two arms ---------------------------------------------------------------------------------------------

test("two arms: each its own weapon; one unmount leaves the other; a weapon moved from mount to mount", function()
    install_stubs()
    load_mount("sp")
    local player = new_character()
    local left, right = new_arm("L"), new_arm("R")
    wear(player, left, "Left")
    wear(player, right, "Right")
    local a, b = new_weapon("revolver", "A"), new_weapon("divingknife", "B")
    put(left, a, 3)
    put(right, b, 3)
    tick({ left, right }, 2)
    eq("left list", listed(left), "L.baton,A,L.flashlight")
    eq("right list", listed(right), "R.baton,B,R.flashlight")
    eq("left hand only", raw(a).allowed, SLOT.LeftHand)
    eq("right hand only", raw(b).allowed, SLOT.RightHand)
    set_mode(right, player, 2)
    world.ops = {}
    to_crate(new_crate(), a)
    eq("only the left arm touched", ops(), "index A=-1; unheld A=true; selling A=false; restrict L=None; linked L=nil")
    tick({ left, right }, 2)
    eq("right still lists its knife", listed(right), "R.baton,B,R.flashlight")
    eq("the knife still out", player.Inventory.limbs.RightHand, b)
    eq("the knife still stuck", unheld(b), false)
    set_mode(right, player, 0)
    world.ops = {}
    check("the knife moves straight from the right mount to the left", put(left, b, 3))
    eq("unmounted from the right, then mounted on the left", ops(),
        "index B=-1; unheld B=true; selling B=false; restrict R=None; linked R=nil; linked L=nil")
    tick({ left, right }, 2)
    eq("left lists the knife", listed(left), "L.baton,B,L.flashlight")
    eq("right lists its tools only", listed(right), "R.baton,R.flashlight")
    eq("now kept to the left hand", raw(b).allowed, SLOT.LeftHand)
end)

-- Failure ----------------------------------------------------------------------------------------------

test("a failure in the game API: one line, every arm closed, nothing moved, patches stay quiet", function()
    local M, _, arm, player, weapon = mounted_world()
    local other = new_arm("other")
    fire("item.created", other)
    world.swappable_throws = true
    local crate = new_crate()
    to_crate(crate, weapon)
    eq("one off line", logs_matching("mount off: "), 1)
    eq("off", M.enabled, false)
    eq("only the weapon's marks cleared", ops(), "index W=-1; unheld W=true; selling W=false")
    eq("the weapon where the player put it", raw(weapon).ParentInventory, raw(crate).OwnInventory)
    eq("this arm closed", raw(arm).container.DrawInventory, false)
    eq("its drag and drop off", raw(arm).container.AllowDragAndDrop, false)
    eq("the other arm closed", raw(other).container.DrawInventory, false)
    world.swappable_throws = false
    local second = new_weapon("revolver", "R2")
    local ok = pcall(function()
        put(arm, second, 3)
        set_mode(arm, player, 1)
        tick({ arm }, 3)
        fire("item.created", new_arm("late"))
        fire("roundStart")
        M.on_create_slots({ Owner = arm, visualSlots = {} })
        M.before_list(state_of(arm).proxy)
        M.after_list(state_of(arm).proxy)
    end)
    check("no patch or hook raises once off", ok)
    eq("still one off line", logs_matching("mount off: "), 1)
    eq("the other arm stays closed", raw(other).container.DrawInventory, false)
    check("a mounted weapon is foreign while off", not M.is_mounted(arm, second))
end)

test("a failure on the first put of a weapon refuses that put: the weapon stays in the hand", function()
    local M, _, arm, player = worn_world()
    local weapon = new_weapon("revolver", "W")
    to_hand(player, "RightHand", weapon)
    world.ops = {}
    world.swappable_throws = true
    eq("refused", put(arm, weapon, 3), false)
    eq("one off line", logs_matching("mount off: "), 1)
    eq("off", M.enabled, false)
    eq("closed", raw(arm).container.DrawInventory, false)
    eq("nothing written", ops(), "")
    eq("the weapon still in the hand", player.Inventory.limbs.RightHand, weapon)
    eq("the mount slot empty", raw(arm).OwnInventory.slots[3], nil)
    eq("never marked", raw(weapon).ProstheticSwappableIndex, -1)
end)

test("a first failure on an unmount: the weapon's marks are cleared first, and it stays a plain weapon", function()
    local M, _, arm, player, weapon = mounted_world()
    world.swappable_throws = true
    local crate = new_crate()
    to_crate(crate, weapon)
    eq("one off line", logs_matching("mount off: "), 1)
    eq("off", M.enabled, false)
    eq("the marks cleared before the failure", ops(), "index W=-1; unheld W=true; selling W=false")
    eq("index -1", raw(weapon).ProstheticSwappableIndex, -1)
    check("can be unheld", unheld(weapon))
    eq("sellable", raw(weapon).DisallowSelling, false)
    world.swappable_throws = false
    tick({ arm }, 3)
    eq("the weapon stays in the crate", raw(weapon).ParentInventory, raw(crate).OwnInventory)
    eq("the arm's hand stays free", player.Inventory.limbs.LeftHand, nil)
    eq("the crate's weapon sells", sellable(weapon), true)
end)

test("known gap: a first failure on an unmount from an unworn arm; the game pulls the weapon back, kept safe", function()
    install_stubs()
    load_mount("sp")
    local crate, deconstructor = new_crate(), new_deconstructor()
    local arm = new_arm()
    to_crate(crate, arm)
    local weapon = new_weapon("machinepistol", "P")
    check("mounted", put(arm, weapon, 3))
    tick({ arm }, 2)
    world.swappable_throws = true
    local player = new_character()
    to_hand(player, "RightHand", weapon)
    eq("one off line", logs_matching("mount off: "), 1)
    eq("the marks cleared", raw(weapon).ProstheticSwappableIndex, -1)
    world.swappable_throws = false
    tick({ arm }, 2)
    eq("ResetMode put it back in the mount slot", raw(arm).OwnInventory.slots[3], weapon)
    eq("out of the hand", player.Inventory.limbs.RightHand, nil)
    eq("still listed by the game", listed(arm), "arm.baton,P,arm.flashlight")
    eq("the arm stays closed", raw(arm).container.DrawInventory, false)
    eq("its sale refused", sellable(arm), false)
    eq("the deconstructor refuses it", put_in(deconstructor, arm), false)
    eq("the weapon's own sale refused (inside the arm)", sellable(weapon), false)
end)

test("a list that cannot be read when asked whether a weapon is mounted turns the mount off: false", function()
    local M, _, arm, _, weapon = mounted_world()
    world.swappable_throws = true
    eq("not mounted", M.is_mounted(arm, weapon), false)
    eq("one off line", logs_matching("mount off: "), 1)
    eq("off", M.enabled, false)
end)

test("a missing private member turns the mount off at load: no mount patch, no arm opened; the refusals hold", function()
    for _, member in ipairs({ "linkedItems", "lastSlotType", "RestrictLinkedItemHandSlots" }) do
        install_stubs()
        world.missing = member
        local crate, deconstructor = new_crate(), new_deconstructor()
        local arm = new_arm()
        to_crate(crate, arm)
        -- A weapon mounted in an earlier session: in the container, listed by the game with no Lua step.
        local weapon = new_weapon("revolver", "W")
        raw(arm).OwnInventory.slots[3] = weapon
        raw(weapon).ParentInventory, raw(weapon).Container = raw(arm).OwnInventory, arm
        local M = load_mount("sp")
        eq(member .. ": one off line with the reason", logs_matching("mount off: tried to make "), 1)
        eq(member .. ": names the member", logs_matching("'" .. member .. "' accessible"), 1)
        eq(member .. ": no on line", logs_matching("weapon mount on"), 0)
        eq(member .. ": off", M.enabled, false)
        eq(member .. ": only the refusals and the crash guard", table.concat(world.patch_ids, ","),
            "ProstheticsPlus.mountCanPut,ProstheticsPlus.mountSellable,ProstheticsPlus.mountFindGuard")
        eq(member .. ": no hook", next(world.hooks), nil)
        eq(member .. ": the arm stays closed", raw(arm).container.DrawInventory, false)
        tick({ arm })
        eq(member .. ": listed by the game", listed(arm), "arm.baton,arm.flashlight,W")
        eq(member .. ": the game alone would sell the arm", game_sellable(arm), true)
        eq(member .. ": its sale refused", sellable(arm), false)
        eq(member .. ": the deconstructor refuses it", put_in(deconstructor, arm), false)
    end
end)

test("install failure: one off line, no on line, nothing registered half-way is used", function()
    install_stubs()
    local arm = new_arm()
    world.patch_throws = true
    local M = load_mount("sp")
    eq("one off line", logs_matching("mount off: "), 1)
    eq("no on line", logs_matching("weapon mount on"), 0)
    eq("off", M.enabled, false)
    eq("the arm stays closed", raw(arm).container.DrawInventory, false)
end)

-- Client -----------------------------------------------------------------------------------------------

test("client: a Security Arm's two built-in slots are hidden, the mount slot shows; other inventories alone", function()
    install_stubs()
    local M = load_mount("client")
    local arm = new_arm()
    local slots = { { Disabled = false }, { Disabled = false }, { Disabled = false } }
    local inventory = { Owner = arm, visualSlots = slots }
    patch("Barotrauma.Inventory.CreateSlots", "After")(inventory, {})
    eq("slot 1 hidden", slots[1].Disabled, true)
    eq("slot 2 hidden", slots[2].Disabled, true)
    eq("the mount slot shows", slots[3].Disabled, false)
    local crate = new_crate()
    local crate_slots = { { Disabled = false }, { Disabled = false }, { Disabled = false } }
    M.on_create_slots({ Owner = crate, visualSlots = crate_slots })
    eq("a crate's slots untouched", crate_slots[1].Disabled, false)
    eq("on", M.enabled, true)
    M.on_create_slots({ Owner = arm, visualSlots = { { Disabled = false } } })
    eq("unexpected slots: off with one line", logs_matching("mount off: "), 1)
    eq("off", M.enabled, false)
end)

-- Three slots as UpdateSubInventory lays them out: one column away from the arm, the mount slot last.
local function laid_out()
    local slots = {}
    for i = 1, 3 do slots[i] = { Rect = "rect" .. i, InteractRect = "interact" .. i } end
    return slots
end

test("client: the mount slot moves to the first slot's place, next to the arm, in the pop-up only", function()
    install_stubs()
    local M = load_mount("client")
    local arm = new_arm()
    local update = patch("Barotrauma.Inventory.Update", "Before")
    local patched = world.patches.client["Barotrauma.Inventory.Update"].Before
    eq("by its parameters", table.concat(patched.params, ","), "System.Single,Barotrauma.Camera,System.Boolean")
    local slots = laid_out()
    eq("returns nothing", update({ Owner = arm, visualSlots = slots }, { subInventory = true }), nil)
    for i = 1, 3 do
        eq("slot " .. i .. " on the first place", slots[i].Rect, "rect1")
        eq("slot " .. i .. " hovered there", slots[i].InteractRect, "interact1")
    end
    slots = laid_out()
    update({ Owner = arm, visualSlots = slots }, { subInventory = false })
    eq("not as a pop-up: untouched", slots[3].Rect, "rect3")
    slots = laid_out()
    update({ Owner = new_crate(), visualSlots = slots }, { subInventory = true })
    eq("a crate untouched", slots[3].Rect, "rect3")
    M.enabled = false
    update({ Owner = arm, visualSlots = slots }, { subInventory = true })
    eq("nothing while the mount is off", slots[3].Rect, "rect3")
end)

test("client: the mount slot that cannot be moved: one line, the mount stays on", function()
    install_stubs()
    local M = load_mount("client")
    local arm = new_arm()
    M.on_update_slots({ Owner = arm }, { subInventory = true })
    M.on_update_slots({ Owner = arm }, { subInventory = true })
    eq("one line", logs_matching("mount slot not moved next to the arm: "), 1)
    eq("no off line", logs_matching("mount off: "), 0)
    eq("on", M.enabled, true)
    local slots = laid_out()
    M.on_update_slots({ Owner = arm, visualSlots = slots }, { subInventory = true })
    eq("not tried again", slots[3].Rect, "rect3")

    install_stubs()
    world.patch_throws = "ProstheticsPlus.mountSlotPlace"
    arm = new_arm()
    M = load_mount("client")
    eq("a patch that cannot register: one line", logs_matching("mount slot not moved next to the arm: "), 1)
    eq("still on", M.enabled, true)
    eq("the on line", logs_matching("weapon mount on"), 1)
    eq("the arm open", raw(arm).container.DrawInventory, true)
end)

test("multiplayer client: a weapon the server's new list drops loses the arm's marks", function()
    install_stubs()
    load_mount("client")
    local player = new_character()
    local arm = new_arm()
    wear(player, arm, "Left")
    local weapon = new_weapon("revolver", "W")
    raw(arm).OwnInventory.slots[3] = weapon
    raw(weapon).ParentInventory = raw(arm).OwnInventory
    local state = state_of(arm)
    -- The server's first list, as ClientEventRead reads it (client SwappableProsthetic.cs:164-180).
    local function event_read(list)
        patch("Barotrauma.SwappableProsthetic.ClientEventRead", "Before")(state.proxy, {})
        state.linked = list
        for _, item in ipairs(list) do
            for _, h in ipairs(raw(item).holdables) do h.CanBeUnheld = false end
            raw(item).DisallowSelling = true
        end
        set_last(state, SLOT.LeftHand)
        patch("Barotrauma.SwappableProsthetic.ClientEventRead", "After")(state.proxy, {})
    end
    event_read({ raw(arm).baton, raw(arm).flashlight, weapon })
    eq("the first list restricted", ops(), "restrict arm=LeftHand")
    eq("kept to the left hand", raw(weapon).allowed, SLOT.LeftHand)
    world.ops = {}
    raw(arm).OwnInventory.slots[3] = nil
    to_hand(player, "RightHand", weapon)
    event_read({ raw(arm).baton, raw(arm).flashlight })
    eq("restore, restrict the new list, clear the dropped weapon", ops(),
        "restrict arm=None; restrict arm=LeftHand; index W=-1; unheld W=true; selling W=false")
    eq("own slots", raw(weapon).allowed, nil)
    check("can be unheld", unheld(weapon))
    eq("sellable", raw(weapon).DisallowSelling, false)
    world.ops = {}
    event_read({ raw(arm).baton, raw(arm).flashlight })
    eq("a built-in tool is never cleared", ops(), "restrict arm=None; restrict arm=LeftHand")

    -- The server's reordered list: taken as sent, never reordered here (no FindLinkedItems or SetMode
    -- patch on a client).
    raw(arm).OwnInventory.slots[3] = weapon
    raw(weapon).ParentInventory = raw(arm).OwnInventory
    world.ops = {}
    event_read({ raw(arm).baton, weapon, raw(arm).flashlight })
    eq("the new order as sent", listed(arm), "arm.baton,W,arm.flashlight")
    eq("only the restriction written", ops(), "restrict arm=None; restrict arm=LeftHand")
    check("mounted", ProstheticsPlus.Mount.is_mounted(arm, weapon))
    eq("no order patch on a client", world.patches.client["Barotrauma.SwappableProsthetic.FindLinkedItems"], nil)
    eq("no SetMode patch on a client", world.patches.client["Barotrauma.SwappableProsthetic.SetMode"], nil)
end)

-- The other modules ------------------------------------------------------------------------------------

test("the arm light ignores a mounted weapon, stowed or held", function()
    local _, UAP, arm, player, weapon = mounted_world()
    local AL = UAP.ArmLight
    raw(weapon).trap = true
    local ok, err = pcall(AL.arm_off, arm)
    check("stowed: the weapon's components never read", ok, tostring(err))
    raw(weapon).trap = false
    set_mode(arm, player, 2)
    raw(weapon).trap = true
    ok, err = pcall(AL.arm_off, arm)
    check("held: the weapon's components never read", ok, tostring(err))
    raw(weapon).trap = false
    eq("the battery is the flashlight's, not the weapon's", ProstheticsPlus.Battery.of(arm), nil)
end)

-- A worn Security Arm with `id` mounted and its light wanted, as AL.install leaves the arm light: the
-- arm's two glows (Items/securityarm.xml, plain tables: an unequipped side's ParentBody reads nil), a
-- charged cell in the flashlight. Returns AL, arm, player, weapon, rec, left, right, beam, battery.
local function lit_world(id)
    install_stubs()
    local _, UAP = load_mount("sp")
    local player = new_character()
    give_try_put(player)
    local arm = new_arm()
    wear(player, arm, "Left")
    tick({ arm })
    local weapon = new_weapon(id, "W")
    check("the " .. id .. " goes into the mount", put(arm, weapon, 3))
    tick({ arm })
    local AL = UAP.ArmLight
    local left = { Name = "LightComponent", Identifier = identifier("armlightbeam"), IsOn = false, ParentBody = {} }
    local right = { Name = "LightComponent", Identifier = identifier("armlightbeam"), IsOn = false }
    raw(arm).components[#raw(arm).components + 1] = left
    raw(arm).components[#raw(arm).components + 1] = right
    local battery = new_item("batterycell", "cell")
    battery.Condition = 100
    raw(raw(arm).flashlight).OwnInventory.slots[1] = battery
    AL.reset()
    AL.enabled, AL.gun_on = true, true
    local rec = { arm = arm, id = arm.ID, character_id = player.ID }
    AL.wanted[arm.ID] = rec
    return AL, arm, player, weapon, rec, left, right, raw(arm).gun_beam, battery
end

local function glows(left, right) return tostring(left.IsOn) .. "," .. tostring(right.IsOn) end

test("the arm light: each mounted gun out lights the gun beam on the gun's own body; the glows dark", function()
    for _, id in ipairs({ "revolver", "stungun", "machinepistol", "alienpistol", "glooplobber" }) do
        local AL, arm, player, weapon, rec, left, right, beam, battery = lit_world(id)
        set_mode(arm, player, 2)
        raw(weapon).trap = true
        local ok, err = pcall(AL.apply, rec, 0.25)
        check(id .. ": the weapon's components never read", ok, tostring(err))
        raw(weapon).trap = false
        eq(id .. ": the beam on", beam.IsOn, true)
        eq(id .. ": from the gun's body", beam.ParentBody, raw(weapon).body)
        eq(id .. ": both glows dark", glows(left, right), "false,false")
        eq(id .. ": fed by the flashlight's cell", rec.lit_battery, battery)
        AL.apply(rec, 0.25)
        check(id .. ": drained once, as the vanilla flashlight", math.abs(battery.Condition - 99.95) < 1e-9,
            tostring(battery.Condition))
        eq(id .. ": no gun beam line", logs_matching("gun beam off"), 0)
        eq(id .. ": two glows only (the gun beam is not one)", #AL.glows_of(arm), 2)
    end
end)

test("the arm light: each mounted melee weapon out lights the worn side's glow; the gun beam stays off", function()
    for _, id in ipairs({ "divingknife", "divingknifeunique", "ceremonialsword" }) do
        local AL, arm, player, weapon, rec, left, right, beam, battery = lit_world(id)
        set_mode(arm, player, 2)
        eq(id .. ": out", player.Inventory.limbs.LeftHand, weapon)
        AL.apply(rec, 0.25)
        eq(id .. ": the worn side's glow only", glows(left, right), "true,false")
        eq(id .. ": no gun beam", beam.IsOn, false)
        eq(id .. ": no body", beam.ParentBody, nil)
        eq(id .. ": fed by the flashlight's cell", rec.lit_battery, battery)
    end
end)

test("the gun beam goes out and lets go of the gun's body on every way out", function()
    -- Lit, then `out` run, then one pass: off with no ParentBody.
    local function case(name, out, pass)
        local AL, arm, player, weapon, rec, left, right, beam = lit_world("revolver")
        set_mode(arm, player, 2)
        AL.apply(rec, 0.25)
        eq(name .. ": lit first", beam.ParentBody, raw(weapon).body)
        out(AL, arm, player, weapon, rec)
        if pass ~= false then AL.apply(rec, 0.25) end
        eq(name .. ": off", beam.IsOn, false)
        eq(name .. ": no body", beam.ParentBody, nil)
        return AL, left, right
    end
    case("bare hand (stowed)", function(_, arm, player) set_mode(arm, player, 0) end)
    case("the baton out", function(_, arm, player) set_mode(arm, player, 1) end)
    local _, left, right = case("the flashlight out", function(_, arm, player) set_mode(arm, player, 3) end)
    eq("the flashlight out: the glows dark too", glows(left, right), "false,false")
    _, left, right = case("unmounted into the arm's own hand", function(_, arm, player, weapon)
        set_mode(arm, player, 0)
        to_hand(player, "LeftHand", weapon)
    end)
    eq("an unmounted gun in the hand: the bare hand's glow", glows(left, right), "true,false")
    case("the flashlight's cell empty", function(_, arm)
        raw(raw(arm).flashlight).OwnInventory.slots[1].Condition = 0
    end)
    case("no cell in the flashlight", function(_, arm) raw(raw(arm).flashlight).OwnInventory.slots[1] = nil end)
    case("the wearer dead", function(_, _, player) player.IsDead = true end)
    case("the arm put out", function(A, arm) A.put_out(arm) end, false)
    case("the arm taken off (dropped)", function(_, arm, player)
        to_crate(new_crate(), arm)
        player.Inventory.limbs.LeftHandProsthetic = nil
    end)
    case("the gun removed", function(_, _, _, weapon) raw(weapon).Removed = true end)
    case("the arm light switched off", function(A, arm, player) A.set_wanted(arm, player, false) end, false)
    case("the arm's lights off", function(A, arm) A.arm_off(arm) end, false)
    case("a round change", function(A) A.all_off() end, false)
    case("the arm light failing", function(A) A.fail("test") end, false)
end)

test("a gun beam that fails: one line, that beam out, the rest of the arm light on", function()
    local AL, arm, player, weapon, rec, left, right, beam = lit_world("revolver")
    local index
    for i, component in ipairs(raw(arm).components) do
        if component == beam then index = i end
    end
    local fields = beam
    raw(arm).components[index] = setmetatable({}, {
        __index = fields,
        __newindex = function(_, key, value)
            if key == "ParentBody" and value ~= nil then error("ParentBody broke", 0) end
            fields[key] = value
        end,
    })
    set_mode(arm, player, 2)
    AL.apply(rec, 0.25)
    eq("one line", logs_matching("arm light gun beam off: ParentBody broke"), 1)
    eq("no arm-light-off line", logs_matching("arm light off: "), 0)
    eq("the beam off", fields.IsOn, false)
    eq("the arm light on", AL.enabled, true)
    eq("still wanted", AL.wanted[arm.ID], rec)
    AL.apply(rec, 0.25)
    eq("still one line", logs_matching("gun beam off"), 1)
    set_mode(arm, player, 0)
    AL.apply(rec, 0.25)
    eq("the bare hand's glow still lights", glows(left, right), "true,false")
    check("the weapon untouched", raw(weapon).Removed == false)
end)

test("multiplayer client: the gun beam the server lit gets the gun's body here, for every character", function()
    install_stubs()
    local _, UAP = load_mount("client")
    local AL = UAP.ArmLight
    AL.reset()
    AL.enabled, AL.gun_on, AL.mp_client = true, true, true
    -- Two characters: one with a revolver out on the left, one with a knife out on the right.
    local function wearer_of(side, id)
        local player = new_character()
        local arm = new_arm(side)
        wear(player, arm, side)
        local weapon = new_weapon(id, side .. ".W")
        local state = state_of(arm)
        state.linked = { raw(arm).baton, weapon, raw(arm).flashlight } -- the server's list (ClientEventRead)
        player.Inventory.limbs[side .. "Hand"] = weapon
        raw(weapon).ParentInventory = player.Inventory
        raw(arm).gun_beam.IsOn = true -- the server's IsOn
        return player, arm, weapon
    end
    local p1, left_arm, gun = wearer_of("Left", "revolver")
    local p2, right_arm = wearer_of("Right", "divingknife")
    Character.CharacterList = { p1, p2 }
    AL.client_update(AL.TICK)
    eq("the gun's body", raw(left_arm).gun_beam.ParentBody, raw(gun).body)
    eq("a knife: no body", raw(right_arm).gun_beam.ParentBody, nil)
    eq("the server's IsOn untouched", raw(left_arm).gun_beam.IsOn, true)
    -- The gun put away: the next pass takes the body back.
    p1.Inventory.limbs.LeftHand = raw(left_arm).flashlight
    AL.client_update(AL.TICK / 2)
    eq("not before the next pass", raw(left_arm).gun_beam.ParentBody, raw(gun).body)
    AL.client_update(AL.TICK / 2)
    eq("taken back", raw(left_arm).gun_beam.ParentBody, nil)
    p1.Inventory.limbs.LeftHand = gun
    AL.client_update(AL.TICK)
    eq("given again", raw(left_arm).gun_beam.ParentBody, raw(gun).body)
    raw(left_arm).gun_beam.IsOn = false
    AL.client_update(AL.TICK)
    eq("the server put it out: taken back", raw(left_arm).gun_beam.ParentBody, nil)
    raw(left_arm).gun_beam.IsOn = true
    AL.client_update(AL.TICK)
    Character.CharacterList = { p2 } -- the character gone
    AL.client_update(AL.TICK)
    eq("a character gone: taken back", raw(left_arm).gun_beam.ParentBody, nil)
    Character.CharacterList = { p1, p2 }
    AL.client_update(AL.TICK)
    AL.unaim_all()
    eq("all taken back", raw(left_arm).gun_beam.ParentBody, nil)
    -- A gun in the arm's hand that is not one of the arm's tools.
    state_of(left_arm).linked = { raw(left_arm).baton, raw(left_arm).flashlight }
    AL.client_update(AL.TICK)
    eq("a gun that is not mounted: no body", raw(left_arm).gun_beam.ParentBody, nil)
    eq("no line", logs_matching(" off: "), 0)
end)

test("multiplayer client: a round change and a failure take the gun's body back", function()
    for _, way in ipairs({ "roundStart", "roundEnd", "fail" }) do
        install_stubs()
        local _, UAP = load_mount("client")
        local AL = UAP.ArmLight
        ArmWheel = { VERSION = 3, add_light_provider = function() return true end }
        Networking.Receive = function() end
        AL.install(false, true)
        eq(way .. ": installed", AL.enabled, true)
        local player = new_character()
        local arm = new_arm("Left")
        wear(player, arm, "Left")
        local gun = new_weapon("revolver", "W")
        state_of(arm).linked = { raw(arm).baton, gun, raw(arm).flashlight }
        player.Inventory.limbs.LeftHand = gun
        raw(gun).ParentInventory = player.Inventory
        raw(arm).gun_beam.IsOn = true
        Character.CharacterList = { player }
        AL.client_update(AL.TICK)
        eq(way .. ": given first", raw(arm).gun_beam.ParentBody, raw(gun).body)
        if way == "fail" then
            AL.fail("test")
        else
            world.hooks[world.side][way]["ProstheticsPlus.armLight" .. way:gsub("^r", "R")]()
        end
        eq(way .. ": taken back", raw(arm).gun_beam.ParentBody, nil)
    end
end)

test("the upgrade step takes a Security Arm and never counts its mounted weapon as a tool", function()
    local _, UAP, arm = mounted_world()
    eq("an arm of the step", UAP.is_arm(arm), true)
    UAP.reset_state()
    eq("a candidate", UAP.add_candidate(arm), true)
    eq("one candidate", UAP.candidate_count(), 1)
    UAP.process(UAP.state.arms[arm.ID])
    eq("a complete arm with a weapon mounted is dropped", UAP.candidate_count(), 0)
    eq("nothing logged about the arm", logs_matching("#" .. arm.ID), 0)
end)

test("the upgrade step waits while the mounted weapon is out of an arm missing its flashlight", function()
    local _, UAP, arm, player = mounted_world()
    set_mode(arm, player, 2)
    eq("the weapon is in the hand", contents(arm)[3], nil)
    raw(arm).OwnInventory.slots[2] = nil -- an arm saved without its flashlight
    UAP.reset_state()
    UAP.add_candidate(arm)
    local rec = UAP.state.arms[arm.ID]
    UAP.process(rec)
    UAP.state.clock = UAP.state.clock + 2
    UAP.process(rec)
    eq("one waiting line", logs_matching("a tool is out of the arm"), 1)
    eq("nothing queued (no spawner line)", logs_matching("item spawner"), 0)
    eq("still a candidate", UAP.candidate_count(), 1)
end)

test("a weapon that is not on the list, or a built-in tool, is never the mount's", function()
    local M, UAP, arm, player, weapon = mounted_world()
    check("the baton is no weapon", not M.is_mounted(arm, raw(arm).baton))
    check("the baton is the arm's own", UAP.AutoHand.is_own_tool(arm, raw(arm).baton))
    local stranger = new_weapon("revolver", "X")
    check("a revolver the arm does not list", not M.is_mounted(arm, stranger))
    local other = new_arm("other")
    check("another arm's weapon", not M.is_mounted(other, weapon))
    eq("the game refuses a weapon off the list", put(arm, new_weapon("rifle", "Y"), 3), false)
    set_mode(arm, player, 2)
    local baton = raw(arm).baton
    raw(arm).OwnInventory.slots[1] = nil
    raw(baton).ParentInventory = nil
    eq("a built-in tool goes back while the weapon is out", put(arm, baton, 1), true)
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

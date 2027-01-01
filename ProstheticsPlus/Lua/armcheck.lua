-- Prosthetics Plus arm check: what each worn arm of the package holds (its tools, their tanks, the arm's battery),
-- what is wrong with it, and the moves the arm check window asks for (swap, take out, back to one battery). Loaded by
-- Lua/Autorun/init.lua after Lua/battery.lua (it uses UAP.SIDES, UAP.hand_item, UAP.read_list, UAP.is_round_running,
-- AutoHand.tools_of / is_arm_tool and Battery.TOOLS / FLASHLIGHT); its state is ProstheticsPlus.ArmCheck. The window
-- itself is Lua/armcheckui.lua. Not run in game.
--
-- The arms' containers are locked, or on the Security Arm not drawn (Items/*.xml, Lua/mount.lua), so the game's own
-- inventory never shows a stowed tool's tank or cell; only the tool in hand can be loaded by dragging.
--
--   * Reading (every process, public members only): C.read(character) lists the worn arms with their tools in mode
--     order. C.FUELS are the tools that burn a tank, with the tank that is right for each: the welding tool and the
--     plasma cutter accept both kinds (tools.xml, Containable weldingtoolfuel,oxygensource) and explode on the wrong
--     one. The battery tools are the flashlight and Battery.TOOLS (the baton, the sonar); an arm is meant to hold one
--     cell, which Lua/battery.lua moves to the tool in use. One cell in another tool than that (stray) is
--     a problem too, and every battery move ends by putting it where it belongs. All of that only while the shared
--     battery runs (C.shared): without it each tool uses its own cell, as in the game, and none is moved. C.AMMO are
--     the tools whose ammo is moved a stack at a time, with the slots that hold it: the Diver's Arm's harpoon gun (not
--     its gun slot) and both slots of its flare launcher. Everything else (a stored gun, syringes, medicine, HMG ammo,
--     phosphorus, a mounted weapon) is listed and never moved.
--   * Spares: what the character carries loose or in a hand, or inside a storage item it carries (tag
--     mobilecontainer: a toolbelt, backpack or toolbox). Never from a diving suit, a mask or another tool, nor from
--     storage that runs on a battery itself (C.POWERED_TAGS: the Artifact Transport Case, the Cargo Scooter), and
--     nothing is put away there. Only the right tank, or for ammo what the slot itself accepts, and nothing empty.
--   * Moves (single player and a server process): the game's own puts, with their network events, so it syncs them. A
--     spare alone in its slot trades places with the old item (Inventory.TrySwapping, Inventory.cs:785); one from a
--     stack goes in after the old item was put away. That swap can drop an oxygen tank on the floor when the spare's
--     slot does not take it (Inventory.cs:901, allowdroppingonswap), so the slot is asked first. With no room nothing
--     moves. No item is spawned, dropped or deleted. The puts into items name no user, as Lua/battery.lua's do.
--   * Stacks of ammo: as much as fits goes onto a stack of the same kind. Else the stacks trade places when the whole
--     new one fits the slot; a bigger one (up to 32 in a bandolier) fills the slot after the old one was put away, and what
--     does not fit stays where it was. An old stack with room for only a part of it goes back in whole.
--   * Multiplayer: a client sends what it wants (C.NET_DO: the move, the IDs of the arm, the tool and the item, and the slot)
--     and moves nothing. The server looks for all three only on the sender's own character, checks everything again and
--     answers with a result (C.NET_DONE) and the request's number, so a late answer is not taken for another's. A bad
--     message never turns anything off. Once a round the client asks if the shared battery runs there (C.ASK); until
--     the server says so, as one without LuaCs never does, two cells or a stray one are no problem.

local UAP = ProstheticsPlus
local C = UAP.ArmCheck or {}
UAP.ArmCheck = C

C.FUELS = {
    utilityarm_weldingtool = "weldingtoolfuel",
    utilityarm_plasmacutter = "oxygensource",
    flamerarm_flamer = "weldingtoolfuel",
    steamcannonarm_cannon = "weldingtoolfuel",
    prosthetic_propulsionarm_propulsionitem = "incendiumfueltank", -- an identifier, not a tag
}
-- The slots of each tool that hold its ammo, 0-based (Items/diverarm.xml; slot 1 of the gun is the gun slot).
C.AMMO = { diverarm_harpoongun = { 0 }, diverarm_flarelauncher = { 0, 1 } }
C.CELL_TAG = "mobilebattery"
C.STORAGE_TAG = "mobilecontainer"
C.POWERED_TAGS = { "poweredcontainer", "scooter" }
C.NET_DO = "ProstheticsPlus.armCheck.do"
C.NET_DONE = "ProstheticsPlus.armCheck.done"
C.SWAP, C.TAKE, C.TIDY, C.ASK = 1, 2, 3, 4
C.OK, C.NO_ROOM, C.CHANGED, C.REFUSED = 0, 1, 2, 3
C.EMPTIED = 4 -- the new one did not go in and the old one did not go back: it is carried, the tool is empty
C.FULL = 6    -- ammo: the slot is full of the same already, nothing moved
C.STRAY = 5   -- done, but the arm's one cell is still in a tool that does not use it
C.asked = C.asked or 0 -- the number of the last request sent; never set back, so an old answer stays old

-- True while an arm's tools share one battery (Lua/battery.lua) in the process that moves the cells.
function C.shared()
    if C.authoritative then return UAP.Battery.enabled == true end
    return C.server_shares == true
end

local function log_once(err)
    if C.logged then return end
    C.logged = true
    UAP.Log("arm check: " .. tostring(err))
end

-- Reading the world -----------------------------------------------------------------------------------

function C.percent(item)
    return math.floor((tonumber(item.ConditionPercentage) or 0) + 0.5)
end

local function charge_of(item)
    return tonumber(item.Condition) or 0
end

-- True when `item` is what a tool wants: by tag or by identifier.
local function is_right(item, want)
    return item.HasTag(want) == true or UAP.identifier_of(item) == want
end

-- What each occupied slot of a tool holds: { item, count }, in slot order. `slot` is 0-based.
local function contents_of(tool)
    local out = {}
    local inventory = tool.OwnInventory
    if inventory == nil then return out end
    for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
        local item = inventory.GetItemAt(i)
        if item ~= nil then
            local stack = UAP.read_list(inventory.GetItemsAt(i))
            out[#out + 1] = { item = item, count = stack and #stack or 1, slot = i }
        end
    end
    return out
end

-- What the ammo slots of a tool hold: { slot, item, count, stack }, `item` nil for an empty one.
local function loads_of(tool, slots)
    local out = {}
    for i, slot in ipairs(slots) do
        local stack = tool.OwnInventory ~= nil and UAP.read_list(tool.OwnInventory.GetItemsAt(slot)) or {}
        out[i] = { slot = slot, item = stack[1], count = #stack, stack = stack }
    end
    return out
end

local function read_tool(item, mode, held)
    local identifier = UAP.identifier_of(item)
    local entry = { item = item, id = item.ID, identifier = identifier, mode = mode, held = held,
        contents = contents_of(item) }
    if C.FUELS[identifier] ~= nil then
        entry.kind, entry.want = "fuel", C.FUELS[identifier]
    elseif identifier == UAP.Battery.FLASHLIGHT or UAP.Battery.TOOLS[identifier] then
        entry.kind, entry.want = "battery", C.CELL_TAG
    elseif C.AMMO[identifier] ~= nil then
        entry.kind, entry.loads = "ammo", loads_of(item, C.AMMO[identifier])
    end
    local first = entry.contents[1]
    if entry.want ~= nil and first ~= nil then
        entry.loaded = first.item
        entry.wrong = not is_right(first.item, entry.want)
    end
    return entry
end

-- The tool an arm's cell belongs in now: its battery tool in hand, else its flashlight. Nil on an arm without one.
local function home_of(tools)
    local flashlight = nil
    for _, tool in ipairs(tools) do
        if tool.kind == "battery" then
            if tool.identifier == UAP.Battery.FLASHLIGHT then
                flashlight = tool
            elseif tool.held then
                return tool
            end
        end
    end
    return flashlight
end

local function read_arm(arm, side)
    local found, mounted = {}, nil
    local inventory = arm.OwnInventory
    if inventory ~= nil then
        for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
            local item = inventory.GetItemAt(i)
            if item ~= nil then
                if UAP.AutoHand.is_own_tool(arm, item) then
                    found[UAP.identifier_of(item)] = { item = item, held = false }
                else
                    mounted = { item = item, held = false }
                end
            end
        end
    end
    local held = UAP.hand_item(arm)
    if held ~= nil then
        if UAP.AutoHand.is_own_tool(arm, held) then
            found[UAP.identifier_of(held)] = { item = held, held = true }
        elseif UAP.AutoHand.is_arm_tool(arm, held) then
            mounted = { item = held, held = true }
        end
    end
    local out = { item = arm, id = arm.ID, identifier = UAP.identifier_of(arm), side = side, tools = {}, cells = {} }
    for mode, identifier in ipairs(UAP.AutoHand.tools_of(arm)) do
        local entry = found[identifier]
        if entry ~= nil then out.tools[#out.tools + 1] = read_tool(entry.item, mode, entry.held) end
    end
    if mounted ~= nil then
        local entry = read_tool(mounted.item, nil, mounted.held)
        entry.mounted, entry.kind = true, nil
        out.tools[#out.tools + 1] = entry
    end
    out.home = home_of(out.tools)
    for _, tool in ipairs(out.tools) do
        if tool.kind == "battery" and tool.loaded ~= nil then
            if tool == out.home then
                table.insert(out.cells, 1, tool)
            else
                out.cells[#out.cells + 1] = tool
            end
        end
    end
    -- Where the battery row looks: the tool that holds the arm's cell, else the one a new cell goes into.
    out.battery = out.cells[1] or out.home
    out.stray = out.home ~= nil and #out.cells == 1 and out.cells[1] ~= out.home
    return out
end

-- The package's arms `character` wears, left first.
function C.read(character)
    local out = {}
    local inventory = character ~= nil and character.Inventory or nil
    if inventory == nil then return out end
    for _, side in ipairs(UAP.SIDES) do
        local arm = inventory.GetItemInLimbSlot(InvSlotType[side.prosthetic])
        if arm ~= nil and UAP.AutoHand.tools_of(arm) ~= nil then
            out[#out + 1] = read_arm(arm, side.hand == "LeftHand" and "left" or "right")
        end
    end
    return out
end

local function by_id(list, id)
    for _, entry in ipairs(list) do
        if entry.id == id then return entry end
    end
    return nil
end

local function is_storage(item)
    if item.HasTag(C.STORAGE_TAG) ~= true then return false end
    for _, tag in ipairs(C.POWERED_TAGS) do
        if item.HasTag(tag) == true then return false end
    end
    return true
end

-- The storage items the character carries, once each.
local function storages_of(inventory)
    local out, seen = {}, {}
    for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
        local item = inventory.GetItemAt(i)
        if item ~= nil and not seen[item.ID] and is_storage(item) then
            seen[item.ID] = true
            local own = item.OwnInventory
            if own ~= nil and own.Locked ~= true then out[#out + 1] = { item = item, inventory = own } end
        end
    end
    return out
end

local function has_charge(stack)
    for _, item in ipairs(stack) do
        if charge_of(item) > 0 then return true end
    end
    return false
end

-- The order a stack is used in: full ones first, then one that is also in a hand (`twice`), then a used one. The game
-- trades only the held one for a slot's stack, and a lit flare in the hand would keep the full ones out.
local function in_use_order(stack, twice)
    local parts = { {}, {}, {} }
    for _, item in ipairs(stack) do
        local part = parts[item.IsFullCondition ~= true and 3 or (twice[item.ID] and 2 or 1)]
        part[#part + 1] = item
    end
    local out = {}
    for _, part in ipairs(parts) do
        for _, item in ipairs(part) do out[#out + 1] = item end
    end
    return out
end

-- The spares the character carries for `tool` (for ammo: for its slot `slot`), most charge first, then the bigger stack:
-- { item, id, count, stack, storage, index }, `storage` nil for one on the character itself. A stack is one entry.
function C.spares(character, tool, slot)
    local all, out, found, twice = {}, {}, {}, {}
    local target = tool.item.OwnInventory
    if target == nil or (tool.want == nil and tool.kind ~= "ammo") then return out end
    local function look(inventory, storage)
        for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
            local item = inventory.GetItemAt(i)
            if item ~= nil and item.Removed ~= true and (tool.want == nil or is_right(item, tool.want))
                and target.Container.CanBeContained(item, slot or 0) == true then
                local stack = UAP.read_list(inventory.GetItemsAt(i)) or {}
                if #stack == 0 then stack = { item } end
                -- A held item can be in the hand and in its stack's slot too: one entry, the whole stack.
                local entry = nil
                for _, member in ipairs(stack) do entry = entry or found[member.ID] end
                if entry == nil then
                    entry = { count = 0 }
                    all[#all + 1] = entry
                end
                if #stack > entry.count then
                    entry.count, entry.stack, entry.storage, entry.index = #stack, stack, storage, i
                end
                for _, member in ipairs(stack) do
                    twice[member.ID] = found[member.ID] ~= nil
                    found[member.ID] = entry
                end
            end
        end
    end
    look(character.Inventory, nil)
    for _, storage in ipairs(storages_of(character.Inventory)) do look(storage.inventory, storage) end
    for _, entry in ipairs(all) do
        entry.stack = in_use_order(entry.stack, twice)
        entry.item = entry.stack[1]
        entry.id = entry.item.ID
        if has_charge(entry.stack) then out[#out + 1] = entry end
    end
    table.sort(out, function(a, b)
        local charge_a, charge_b = charge_of(a.item), charge_of(b.item)
        if charge_a ~= charge_b then return charge_a > charge_b end
        if tool.kind == "ammo" and a.count ~= b.count then return a.count > b.count end
        return a.id < b.id
    end)
    return out
end

-- True when `id` is one of the stack. A stack's order differs between the client and the server, so any member names it.
local function has_member(stack, id)
    for _, item in ipairs(stack) do
        if item.ID == id then return true end
    end
    return false
end

local function spare_with(character, tool, slot, id)
    for _, spare in ipairs(C.spares(character, tool, slot)) do
        if has_member(spare.stack, id) then return spare end
    end
    return nil
end

-- What is wrong with an arm: { key, kind = "cells" | "stray" | "tank", tool }, the key naming the occurrence.
function C.problems(arm)
    local out = {}
    local shared = C.shared()
    if shared and #arm.cells > 1 then out[1] = { key = "cells:" .. arm.id, kind = "cells" } end
    if shared and arm.stray then out[1] = { key = "stray:" .. arm.id, kind = "stray", tool = arm.cells[1] } end
    for _, tool in ipairs(arm.tools) do
        if tool.kind == "fuel" and tool.wrong then
            out[#out + 1] = { key = "tank:" .. tool.id .. ":" .. tool.loaded.ID, kind = "tank", tool = tool }
        end
    end
    return out
end

-- Moving (authoritative) -------------------------------------------------------------------------------

-- The game's put into slot `index` of an item's inventory (ItemInventory.TryPutItem's index overload), without
-- combining, with no user, with its network event. True when it went in.
local function put(inventory, index, item, swap)
    return inventory.TryPutItem(item, index, swap, false, nil, true, false, true, false, false) == true
end

-- Puts an item away: a free slot of the character, else of a storage item it carries. False, with nothing moved, when
-- there is none. The free slot is asked for first: without one the game would take a held item out of the hand.
local function stow(character, item)
    local inventory = character.Inventory
    if inventory.IsAnySlotAvailable(item) == true and character.TryPutItemInAnySlot(item) == true then return true end
    for _, storage in ipairs(storages_of(inventory)) do
        for i = 0, (tonumber(storage.inventory.Capacity) or 0) - 1 do
            if put(storage.inventory, i, item, false) then return true end
        end
    end
    return false
end

local function swap(character, tool, spare)
    local inventory, old = tool.item.OwnInventory, tool.loaded
    if old == nil then return put(inventory, 0, spare.item, false) and C.OK or C.REFUSED end
    if spare.count == 1 and (spare.storage == nil
        or spare.storage.inventory.Container.CanBeContained(old, spare.index) == true) then
        if put(inventory, 0, spare.item, true) then return C.OK end
        local now = inventory.GetItemAt(0) -- a failed swap puts both back
        if now == nil or now.ID ~= old.ID then return C.CHANGED end
    end
    if not stow(character, old) then return C.NO_ROOM end
    -- The old one is out now, so from here an error must not skip putting it back.
    local ok, done = pcall(put, inventory, 0, spare.item, false)
    if ok and done then return C.OK end
    if not ok then log_once(done) end
    local restored, back = pcall(put, inventory, 0, old, false)
    if restored and back then return C.REFUSED end
    log_once("the old " .. UAP.identifier_of(old) .. " did not go back into the " .. tool.identifier
        .. (restored and "" or ": " .. tostring(back)))
    return C.EMPTIED
end

-- True when the slot holds as many as it takes and the spare is more of the same, which the game would stack with it.
local function is_full_of(load, spare, most)
    return load.count >= most and UAP.identifier_of(load.item) == UAP.identifier_of(spare.item)
        and load.item.Quality == spare.item.Quality
        and load.item.IsFullCondition == true and spare.item.IsFullCondition == true
end

-- Ammo: puts items of `stack` into the slot until one is refused. How many went in.
local function fill(inventory, slot, stack)
    for i, item in ipairs(stack) do
        if not put(inventory, slot, item, false) then return i - 1 end
    end
    return #stack
end

-- Puts a slot's whole stack back after a part of it was put away. True when all of it is in.
local function put_back(tool, load, count)
    local ok, done = pcall(function()
        for i = 1, count do
            if not put(tool.item.OwnInventory, load.slot, load.stack[i], false) then return false end
        end
        return true
    end)
    if ok and done then return true end
    log_once("some of the " .. UAP.identifier_of(load.item) .. " did not go back into the " .. tool.identifier
        .. (ok and "" or ": " .. tostring(done)))
    return false
end

-- Puts a slot's whole stack away, or none of it: OK, NO_ROOM, or EMPTIED when a part stayed out.
local function stow_stack(character, tool, load)
    for i, item in ipairs(load.stack) do
        local ok, done = pcall(stow, character, item)
        if not ok then log_once(done) end
        if not ok or not done then return put_back(tool, load, i - 1) and C.NO_ROOM or C.EMPTIED end
    end
    return C.OK
end

local function swap_stack(character, tool, load, spare)
    local inventory = tool.item.OwnInventory
    if fill(inventory, load.slot, spare.stack) > 0 then return C.OK end -- an empty slot, or more of the same
    if load.item == nil then return C.REFUSED end
    local most = tonumber(inventory.Container.GetMaxStackSize(load.slot)) or 0
    if is_full_of(load, spare, most) then return C.FULL end
    -- The last in use order is a used one when any is: then the stack does not go in whole, and the game would trade one.
    local whole = spare.count == 1 or spare.stack[spare.count].IsFullCondition == true
    if whole and spare.count <= most and (spare.storage == nil
        or spare.storage.inventory.Container.CanBeContained(load.item, spare.index) == true) then
        if put(inventory, load.slot, spare.item, true) then return C.OK end
        local now = loads_of(tool.item, { load.slot })[1] -- a failed swap puts both back, maybe in another order
        if now.count ~= load.count or not has_member(now.stack, load.item.ID) then return C.CHANGED end
        load = now
    end
    local stowed = stow_stack(character, tool, load)
    if stowed ~= C.OK then return stowed end
    local ok, count = pcall(fill, inventory, load.slot, spare.stack)
    if ok and count > 0 then return C.OK end
    if not ok then log_once(count) end
    return put_back(tool, load, load.count) and C.REFUSED or C.EMPTIED
end

local function act_on_ammo(character, op, tool, item_id, slot)
    local load = nil
    for _, entry in ipairs(tool.loads) do
        if entry.slot == slot then load = entry end
    end
    if load == nil then return C.CHANGED end
    if op == C.TAKE then
        if not has_member(load.stack, item_id) then return C.CHANGED end
        return stow_stack(character, tool, load)
    end
    if op ~= C.SWAP then return C.REFUSED end
    local spare = spare_with(character, tool, slot, item_id)
    return spare ~= nil and swap_stack(character, tool, load, spare) or C.CHANGED
end

-- Puts the arm's one cell where the arm uses it. True when it is there, or there is nothing to put.
local function settle(arm)
    if not C.shared() then return true end -- each tool keeps its own
    local now = read_arm(arm.item, arm.side)
    if not now.stray then return true end
    return put(now.home.item.OwnInventory, 0, now.cells[1].loaded, false)
end

-- Back to one cell: the one with the most charge stays, in the tool it belongs in; the others are put away.
local function tidy(character, arm)
    if arm.stray then return settle(arm) and C.OK or C.REFUSED end
    if #arm.cells < 2 then return C.CHANGED end
    local keep = arm.cells[1]
    for _, tool in ipairs(arm.cells) do
        if charge_of(tool.loaded) > charge_of(keep.loaded) then keep = tool end
    end
    for _, tool in ipairs(arm.cells) do
        if tool ~= keep and not stow(character, tool.loaded) then return C.NO_ROOM end
    end
    return settle(arm) and C.OK or C.STRAY
end

-- One move for `character`, everything looked up again on that character: the result code. Raises on an engine error.
-- `slot`: the ammo slot; not used for a tank or a cell.
function C.act(character, op, arm_id, tool_id, item_id, slot)
    if op == C.ASK then return C.shared() and C.OK or C.REFUSED end
    if character == nil or character.IsDead == true or character.CanInteract ~= true or character.Inventory == nil
        or not UAP.is_round_running() then
        return C.REFUSED
    end
    local arm = by_id(C.read(character), arm_id)
    if arm == nil then return C.REFUSED end
    if op == C.TIDY then return C.shared() and tidy(character, arm) or C.REFUSED end
    local tool = by_id(arm.tools, tool_id)
    if tool == nil or tool.kind == nil then return C.CHANGED end
    if tool.kind == "ammo" then return act_on_ammo(character, op, tool, item_id, slot) end
    if op == C.TAKE then
        if tool.loaded == nil or tool.loaded.ID ~= item_id then return C.CHANGED end
        if not stow(character, tool.loaded) then return C.NO_ROOM end
        return (tool.kind ~= "battery" or settle(arm)) and C.OK or C.STRAY
    end
    if op ~= C.SWAP then return C.REFUSED end
    -- A cell goes only where the arm's battery is, never into a second tool.
    if tool.kind == "battery" and tool ~= arm.battery then return C.CHANGED end
    local spare = spare_with(character, tool, nil, item_id)
    if spare == nil then return C.CHANGED end
    local result = swap(character, tool, spare)
    if result == C.OK and tool.kind == "battery" and not settle(arm) then return C.STRAY end
    return result
end

local function guarded_act(...)
    local ok, result = pcall(C.act, ...)
    if ok then return result end
    log_once(result)
    return C.REFUSED
end

-- Asking -------------------------------------------------------------------------------------------------

-- Client: one message to the server. Its number, or nil when it could not be sent.
local function send(op, arm_id, tool_id, item_id, slot)
    if not C.can_hear then return nil end -- the answer could not be received: ask for nothing
    local number = C.asked % 65535 + 1
    C.asked = number
    local ok, err = pcall(function()
        local message = Networking.Start(C.NET_DO)
        message.WriteUInt16(number)
        message.WriteUInt16(op)
        message.WriteUInt16(arm_id or 0)
        message.WriteUInt16(tool_id or 0)
        message.WriteUInt16(item_id or 0)
        message.WriteUInt16(slot or 0)
        Networking.Send(message, DeliveryMethod.Reliable)
    end)
    if ok then return number end
    log_once(err)
    return nil
end

-- Client: asks once a round (C.new_round) if the shared battery runs on the server.
function C.ask_shared()
    if C.authoritative or C.share_asked then return end
    C.share_asked = true
    C.share_number = send(C.ASK)
end

function C.new_round()
    C.share_asked = false
end

-- The window's request for the player's own character: the result code, or nil and the request's number when the server
-- will answer (then C.on_result gets both).
function C.request(character, op, arm_id, tool_id, item_id, slot)
    if C.authoritative then return guarded_act(character, op, arm_id, tool_id or 0, item_id or 0, slot or 0) end
    local number = send(op, arm_id, tool_id, item_id, slot)
    if number == nil then return C.REFUSED end
    return nil, number
end

-- Server: a client's request, for the character that client controls and no other.
function C.on_do_message(message, client)
    local read, number, op, arm_id, tool_id, item_id, slot = pcall(function()
        return message.ReadUInt16(), message.ReadUInt16(), message.ReadUInt16(), message.ReadUInt16(),
            message.ReadUInt16(), message.ReadUInt16()
    end)
    if not read then return end
    local found, character = pcall(function() return client.Character end)
    local result = found and guarded_act(character, op, arm_id, tool_id, item_id, slot) or C.REFUSED
    local ok, err = pcall(function()
        local reply = Networking.Start(C.NET_DONE)
        reply.WriteUInt16(number)
        reply.WriteUInt16(result)
        Networking.Send(reply, client.Connection, DeliveryMethod.Reliable)
    end)
    if not ok then log_once(err) end
end

-- Multiplayer client: the server's answer.
function C.on_done_message(message)
    local ok, number, result = pcall(function() return message.ReadUInt16(), message.ReadUInt16() end)
    if not ok then return end
    if number == C.share_number then
        C.server_shares = result == C.OK
    elseif C.on_result ~= nil then
        C.on_result(result, number)
    end
end

-- `authoritative`: single player or a server process. `client`: single player or a multiplayer client. Never raises.
function C.install(authoritative, client)
    C.authoritative = authoritative == true
    C.logged = nil
    C.on_result = nil
    C.can_hear = false
    C.server_shares, C.share_asked, C.share_number = false, false, nil
    if C.authoritative and client then return end -- single player: no messages
    local ok, err = pcall(function()
        if C.authoritative then
            Networking.Receive(C.NET_DO, C.on_do_message)
        else
            Networking.Receive(C.NET_DONE, C.on_done_message)
            C.can_hear = true
        end
    end)
    if not ok then log_once(err) end
end

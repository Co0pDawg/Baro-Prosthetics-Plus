-- Prosthetics Plus arm light: the switch and the battery for the beams on the arms' tools and the arms'
-- own glow in the bare hand.
-- Loaded by Lua/Autorun/init.lua after Lua/core.lua and Lua/autohand.lua (it uses UAP.SIDES,
-- UAP.to_array, UAP.identifier_of, AutoHand.is_own_tool / tools_of, and AutoHand.ARM_TOOLS while it
-- loads, and Battery.of from Lua/battery.lua once installed); its state is ProstheticsPlus.ArmLight.
--
-- The light of every arm of the package (Items/armlight.xml): one of its tools is the arm flashlight,
-- found by identifier (the Diver's Arm's flare launcher comes after it), which holds the battery and is
-- a vanilla flashlight while it is in the hand; every other tool carries a light, a LightComponent
-- (identifier "armlightbeam") that is
-- lit only when this script sets its IsOn: a beam along the aim on the aimed tools, a round glow on the
-- tools that swing or hang. "Beam" below means either. A weapon mounted on a Security Arm
-- (Lua/mount.lua) is no tool of the arm here: no light is looked for on the weapon itself.
-- Every arm also carries its own glow, the glow tools' light, in the forearm sprite of each of its two
-- Wearables (the diving suit helmet's way): the game gives only the worn side's one a body to shine
-- from (its ParentBody, Wearable.cs:311-313, 342-344), so that one is the one lit here.
-- The Security Arm also carries a gun beam (identifier "armlightgunbeam", the aimed tools' beam, directly
-- under the item): lit while a mounted gun (AL.MOUNT_GUNS) is out in the arm's hand. A light shines from
-- its ParentBody when one is set, taking its place, angle and flip from that body each frame
-- (LightComponent.cs:445; client LightComponent.cs:63-107), so this script sets it to the gun's body
-- while the beam is lit and back to nil otherwise. ParentBody is not sent over the network, so a
-- multiplayer client sets it itself (AL.client_aim); IsOn comes from the server as for every light here.
--
-- "Light wanted": per worn arm, on or off, switched from the tool wheel's light slice (Lua/armwheel.lua
-- light provider). Off by default and kept only in this script's memory, by arm, for the round: it is
-- not saved, and it is dropped when the arm is taken off, when its wearer dies or when the arm is
-- removed. Where the game is authoritative (single player, and the server process in multiplayer,
-- including a host's), a throttled think does, for each arm whose light is wanted:
--   * the arm's own tool in the arm's own hand (if any, and not the flashlight) has its beam on exactly
--     when the arm's battery (Lua/battery.lua, Battery.of: the cell in the arm's flashlight inside the
--     arm, or in the arm's own battery tool out, the baton or the sonar) has charge; every other beam of
--     the arm is off, and so is the arm's glow. Bare hand (none of the arm's tools in its hand: nothing,
--     or an item that is not the arm's, such as a crate or a gun picked up while auto hand stowed the
--     tool): the arm's worn-side glow is on exactly when the battery has charge; the other side's glow
--     and every beam are off. A weapon mounted on a Security Arm out in the hand: a gun lights the arm's
--     gun beam, a melee weapon (it swings) the worn-side glow as in the bare hand, each while the battery
--     has charge; everything else of the arm is off.
--     Flashlight mode: the flashlight lights itself as vanilla does (its Holdable drains its battery);
--     every beam and glow is off and nothing is drained here.
--   * while a beam or a glow was lit, the battery that fed it loses the vanilla flashlight's 0.2 condition per
--     second for that time (tools.xml, flashlight: OnActive Condition="-0.2" times
--     deltaTime, StatusEffect.cs:3250-3255). Item.Condition is set only where the game is authoritative
--     (a client's setter returns, Item.cs:2538); the server syncs it (Item.cs:2601-2618).
--   * a battery that runs out or is taken out puts the light out; a fresh one lights it again with no
--     new switch. The arm taken off, the wearer dead: every beam and glow of the arm goes out.
-- A light's IsOn reaches every client from the server (LightComponent server :12-43, client :190-194;
-- the glows are components of the arm, Wearable.cs:487-493, so their event finds them, server
-- Item.cs:454-467) and is saved (LightComponent.cs:104), so every beam and glow is switched off at
-- round end (the roundEnd hook runs before GameSession.EndRound, LuaCs HarmonyEventPatchesService.cs:71-75,
-- before the campaign saves) and at round start (a light saved lit by a game that ended otherwise).
--
-- Multiplayer: the wheel runs on the client, so the switch is a LuaCs net message to the server,
-- "ProstheticsPlus.armLight.set" (the arm's ID, the wanted state). The server takes the sender from
-- the message (Networking.Receive hands the callback the sending Client, LuaCs NetworkingService.cs
-- shared :119-123, server :38-57), looks for that ID only among the arms the sender's own character
-- wears, so a client can switch no other character's arm (a bot's or another player's), and answers
-- every request that reads as an ID and a state with "ProstheticsPlus.armLight.state" (the ID, the
-- state the server holds now: off for a refused request and while the server's light is off). The
-- client shows its own guess at once and keeps the answer, which corrects it, to show the slice as on
-- or off, and forgets it by the server's rule (arm off, wearer dead, removed).
-- Single player: the slice calls this script directly.
--
-- A failure in the gun beam alone logs "[ProstheticsPlus] arm light gun beam off: <error>" once, puts the
-- gun beams out where it can and stops them for the session; the rest of the arm light goes on.
-- Every engine call is wrapped: a failure logs "[ProstheticsPlus] arm light off: <error>" once,
-- switches the beams and glows it lit off where it can and turns the feature off for the session; the upgrade
-- step, auto hand, saw surgery and the wheel do not depend on it. The wheel's slice then stays, off,
-- dimmed with "not available", and does nothing (AL.state, AL.install: the wheel's own fallback would
-- switch the arms' glows with no battery). Idle (no arm's light wanted) the think returns at once.

local UAP = ProstheticsPlus
local AL = UAP.ArmLight or {}
UAP.ArmLight = AL

AL.FLASHLIGHT = "armflashlight"
AL.BEAM = "armlightbeam"
AL.GUN_BEAM = "armlightgunbeam"
AL.SECURITY_ARM = "securityarmprosthetic"
-- The weapons of the Security Arm's mount that get the gun beam: the guns (a RangedWeapon in the game's
-- item XML). The others (the diving knives, the ceremonial sword) swing, so they get the glow.
-- tests/checks/security_arm.py pins this table against the mount's Containable list and the game.
AL.MOUNT_GUNS = {
    revolver = true, stungun = true, machinepistol = true, alienpistol = true, glooplobber = true,
}
AL.DRAIN_PER_SECOND = 0.2 -- the vanilla flashlight's (tools.xml, flashlight)
AL.TICK = 0.25 -- seconds between passes while an arm's light is wanted
AL.NET_SET = "ProstheticsPlus.armLight.set"
AL.NET_STATE = "ProstheticsPlus.armLight.state"
AL.PROVIDER = "ProstheticsPlus"
AL.NO_BATTERY_KEY = "prostheticsplus.light.nobattery"
AL.NO_BATTERY = "no battery"
AL.UNAVAILABLE_KEY = "prostheticsplus.light.unavailable"
AL.UNAVAILABLE = "not available"
-- The tools that carry a beam or a glow (Items/*.xml; tests/checks/arm_light.py BEAM_TOOLS and GLOW_TOOLS; tests/test_tool_lists.py
-- pins both against the item XML). The round scans do not depend on it: AL.all_off looks for a beam on
-- every tool of the package's arms (AL.PACKAGE_TOOLS).
AL.BEAM_TOOLS = {
    utilityarm_screwdriver = true, utilityarm_wrench = true,
    utilityarm_weldingtool = true, utilityarm_plasmacutter = true, utilityarm_crowbar = true,
    medicarm_bonesaw = true, medicarm_syringegun = true, medicarm_advancedsyringegun = true,
    medicarm_pouch = true, diverarm_harpoongun = true, diverarm_knife = true, diverarm_sonar = true,
    diverarm_flarelauncher = true, securityarm_stunbaton = true,
    flamerarm_flamer = true, prosthetichmgarm_hmg = true, kinetichammer = true, armblade_blade = true,
    prosthetic_propulsionarm_propulsionitem = true, steamcannonarm_cannon = true,
}
-- Every tool identifier of every arm auto hand serves (AutoHand.ARM_TOOLS), built once at load.
AL.PACKAGE_TOOLS = {}
for _, tools in pairs(UAP.AutoHand.ARM_TOOLS) do
    for _, tool in ipairs(tools) do AL.PACKAGE_TOOLS[tool] = true end
end

function AL.reset()
    AL.wanted = {} -- authoritative: arm ID -> { arm, id, character_id, lit_battery }
    AL.mirror = {} -- multiplayer client: arm ID -> { on, character_id }
    AL.aimed = {}  -- multiplayer client: arm ID -> the gun beam it gave a ParentBody
    AL.timer = 0
    AL.aim_timer = 0
    AL.elapsed = 0
end

-- Multiplayer client: asks the server for an arm's light on or off.
local function send_set(arm_id, on)
    local message = Networking.Start(AL.NET_SET)
    message.WriteUInt16(arm_id)
    message.WriteBoolean(on)
    Networking.Send(message, DeliveryMethod.Reliable)
end

-- Turns the arm light off for the session, logging the reason once.
-- Where the game is authoritative, every beam it may have lit is put out first, best effort: the
-- wanted arms' tools one call at a time, then the whole-world scan (AL.all_off, each item on its own),
-- so the same engine error cannot leave a beam lit, undrained and saved lit. A multiplayer client lit
-- no beam (the server's beams reach it from the server): it asks the server, best effort, to switch off
-- each arm it remembers as on, since its own slice no longer can, and forgets its answers. Either way
-- the slice then stays, off and dimmed, and does nothing (AL.state).
function AL.fail(err)
    if AL.enabled == false then return end
    AL.enabled = false
    UAP.Log("arm light off: " .. tostring(err))
    if not AL.mp_client then
        for _, rec in pairs(AL.wanted or {}) do AL.put_out(rec.arm) end
        AL.all_off()
    else
        for arm_id, seen in pairs(AL.mirror or {}) do
            if seen.on == true then pcall(send_set, arm_id, false) end
        end
        AL.unaim_all()
    end
    AL.wanted = {}
    AL.mirror = {}
end

-- Reading the world -----------------------------------------------------------------------------------

-- The beam LightComponent of a tool, or nil (Items/armlight.xml; tools without one have none).
function AL.beam_of(tool)
    if tool == nil then return nil end
    for _, component in ipairs(UAP.to_array(tool.Components)) do
        if tostring(component.Name) == "LightComponent" and string.lower(tostring(component.Identifier)) == AL.BEAM then
            return component
        end
    end
    return nil
end

-- An arm's own glows, in component order: one LightComponent "armlightbeam" in the forearm sprite of
-- each of its two Wearables (Items/*.xml). None on an arm without them.
function AL.glows_of(arm)
    local out = {}
    for _, component in ipairs(UAP.to_array(arm.Components)) do
        if tostring(component.Name) == "LightComponent" and string.lower(tostring(component.Identifier)) == AL.BEAM then
            out[#out + 1] = component
        end
    end
    return out
end

-- A Security Arm's gun beam: its LightComponent "armlightgunbeam" (Items/securityarm.xml), or nil (for
-- any other item, whose components are not read).
function AL.gun_beam_of(arm)
    if UAP.identifier_of(arm) ~= AL.SECURITY_ARM then return nil end
    for _, component in ipairs(UAP.to_array(arm.Components)) do
        if tostring(component.Name) == "LightComponent" and string.lower(tostring(component.Identifier)) == AL.GUN_BEAM then
            return component
        end
    end
    return nil
end

-- True for a gun of the mount's list (AL.MOUNT_GUNS), by identifier.
function AL.is_gun(item)
    return AL.MOUNT_GUNS[UAP.identifier_of(item) or ""] == true
end

-- The position in `glows` of the worn side's glow: the one with a ParentBody. The game sets it to the
-- forearm limb's body when that side's Wearable is equipped and back to null when it is unequipped
-- (Wearable.cs:311-313, 342-344); the other side's Wearable is never equipped while the arm is worn in
-- this slot (Wearable.Equip returns on a slot it is not in, :548-559). Nil when none has one: then
-- nothing is lit (never by component order: the HMG and Kinetic Hammer arms list the right Wearable
-- first). ParentBody is a public field, read as Item.body is (Lua/flare.lua).
local function worn_glow(glows)
    for i, glow in ipairs(glows) do
        if glow.ParentBody ~= nil then return i end
    end
    return nil
end

function AL.is_flashlight(item)
    return UAP.identifier_of(item) == AL.FLASHLIGHT
end

-- True for an arm of the package (one auto hand serves: Lua/autohand.lua, AutoHand.ARM_TOOLS).
function AL.is_arm(item)
    return item ~= nil and UAP.AutoHand.tools_of(item) ~= nil
end

-- Who wears `arm` in a hand-prosthetic slot: { character, inventory, side }, or nil. IsInLimbSlot exists
-- only on a character's inventory (CharacterInventory.cs:277): an arm in a crate, a backpack or a
-- cabinet raises on the read, and is worn by nobody.
function AL.worn(arm)
    local inventory = arm.ParentInventory
    if inventory == nil then return nil end
    for _, side in ipairs(UAP.SIDES) do
        local read, worn = pcall(function() return inventory.IsInLimbSlot(arm, InvSlotType[side.prosthetic]) end)
        if not read then return nil end
        if worn == true then
            local character = inventory.Owner
            if character == nil then return nil end
            return { character = character, inventory = inventory, side = side }
        end
    end
    return nil
end

-- Whatever is in the arm's own hand, or nil.
local function in_hand(worn)
    return worn.inventory.GetItemInLimbSlot(InvSlotType[worn.side.hand])
end

-- The arm's own tool in the arm's own hand, or nil.
local function held_tool(arm, worn)
    local held = in_hand(worn)
    if held == nil or not UAP.AutoHand.is_own_tool(arm, held) then return nil end
    return held
end

-- The arm's own tools inside it (its own container), in slot order. A Security Arm's mounted weapon,
-- in the slot after them, is not one.
local function stowed_tools(arm)
    local out = {}
    local inventory = arm.OwnInventory
    if inventory == nil then return out end
    for i = 0, (tonumber(inventory.Capacity) or 0) - 1 do
        local item = inventory.GetItemAt(i)
        if item ~= nil and UAP.AutoHand.is_own_tool(arm, item) then out[#out + 1] = item end
    end
    return out
end

-- The battery in a flashlight's one slot, or nil.
local function battery_in(flashlight)
    if flashlight == nil or flashlight.OwnInventory == nil then return nil end
    return flashlight.OwnInventory.GetItemAt(0)
end

function AL.has_charge(battery)
    return battery ~= nil and (tonumber(battery.Condition) or 0) > 0
end

-- Switching ------------------------------------------------------------------------------------------

local function set_light(light, on)
    if light ~= nil and light.IsOn ~= on then light.IsOn = on end
end

local function set_beam(tool, on)
    set_light(AL.beam_of(tool), on)
end

-- Turns the gun beams off for the session, logging the reason once; the rest of the arm light goes on.
-- The gun beams lit or aimed here are put out, best effort, one at a time.
function AL.gun_fail(err)
    if AL.gun_on == false then return end
    AL.gun_on = false
    UAP.Log("arm light gun beam off: " .. tostring(err))
    for _, rec in pairs(AL.wanted or {}) do pcall(AL.gun_off, rec.arm) end
    AL.unaim_all()
end

-- Runs fn(...) for the gun beam: an error turns the gun beams off, not the arm light. Returns fn's result.
local function gun_call(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then return result end
    AL.gun_fail(result)
    return nil
end

-- A Security Arm's gun beam out: off, and no ParentBody. Nothing on an arm without one.
function AL.gun_off(arm)
    local beam = AL.gun_beam_of(arm)
    if beam == nil then return end
    set_light(beam, false)
    if beam.ParentBody ~= nil then beam.ParentBody = nil end
end

-- Lights the arm's gun beam from `gun`'s body, or puts it out when `gun` is nil or removed. Returns true
-- when it is lit. The body is set before the light goes on, so its first Update has it.
local function aim_gun(arm, gun)
    local beam = AL.gun_beam_of(arm)
    if beam == nil then return false end
    if gun == nil or gun.Removed == true then
        AL.gun_off(arm)
        return false
    end
    beam.ParentBody = gun.body
    set_light(beam, true)
    return true
end

-- Multiplayer client: takes the ParentBody back from every gun beam it aimed, best effort.
function AL.unaim_all()
    for _, beam in pairs(AL.aimed or {}) do
        pcall(function() if beam.ParentBody ~= nil then beam.ParentBody = nil end end)
    end
    AL.aimed = {}
end

-- Every light of the arm off: its own glows and gun beam, the beams of the tools inside it and of its
-- own tool in its own hand.
function AL.arm_off(arm)
    for _, glow in ipairs(AL.glows_of(arm)) do set_light(glow, false) end
    gun_call(AL.gun_off, arm)
    for _, tool in ipairs(stowed_tools(arm)) do set_beam(tool, false) end
    local worn = AL.worn(arm)
    if worn ~= nil then set_beam(held_tool(arm, worn), false) end
end

-- Charges the battery that fed a lit beam for `elapsed` seconds, once: the record forgets it.
local function drain(rec, elapsed)
    local battery = rec.lit_battery
    rec.lit_battery = nil
    if battery == nil or elapsed <= 0 or battery.Removed == true then return end
    battery.Condition = math.max(0, (tonumber(battery.Condition) or 0) - AL.DRAIN_PER_SECOND * elapsed)
end

-- Sets "light wanted" for an arm `character` wears. Returns the state now. Switched off, the arm's
-- battery is charged for the time lit since the last pass (AL.elapsed, which the next pass charges
-- the other arms for) before the record goes.
function AL.set_wanted(arm, character, on)
    local id = arm.ID
    if on then
        if AL.wanted[id] == nil then
            AL.wanted[id] = { arm = arm, id = id, character_id = character.ID }
        end
        AL.timer = 0 -- applied on the next think
        return true
    end
    if AL.wanted[id] ~= nil then drain(AL.wanted[id], AL.elapsed) end
    AL.wanted[id] = nil
    AL.arm_off(arm)
    return false
end

-- One look at one arm whose light is wanted; `elapsed` is the game time since the last look.
function AL.apply(rec, elapsed)
    -- Drain for the time the beam was lit, from the battery that fed it, also when the arm is dropped.
    drain(rec, elapsed)
    local arm = rec.arm
    local worn = (arm.Removed ~= true) and AL.worn(arm) or nil
    local character = worn and worn.character
    if worn == nil or character.ID ~= rec.character_id or character.IsDead == true or character.Removed == true then
        AL.wanted[rec.id] = nil
        if arm.Removed ~= true then AL.arm_off(arm) end
        return
    end
    local item = in_hand(worn)
    local own = item ~= nil and UAP.AutoHand.is_own_tool(arm, item)
    local held = own and item or nil
    if held ~= nil and AL.is_flashlight(held) then held = nil end -- flashlight mode: vanilla lights it
    -- A weapon mounted on a Security Arm (AutoHand.is_arm_tool asks the mount) out in the hand: a gun
    -- gets the arm's gun beam; a melee weapon swings, so it gets the glow, as the bare hand does.
    local mounted = not own and item ~= nil and UAP.AutoHand.is_arm_tool(arm, item)
    local gun = mounted and AL.is_gun(item) and item or nil
    -- Bare hand: none of the arm's tools in its hand. Nothing, or an item that is not the arm's (a
    -- crate, a gun picked up while auto hand stowed the tool), or a mounted melee weapon.
    local bare = not own and gun == nil
    local battery = UAP.Battery.of(arm)
    local charged = AL.has_charge(battery)
    local lit = held ~= nil and AL.beam_of(held) ~= nil and charged
    local glows = AL.glows_of(arm)
    local glow = bare and charged and worn_glow(glows) or nil
    for _, tool in ipairs(stowed_tools(arm)) do set_beam(tool, false) end
    if held ~= nil then set_beam(held, lit) end
    for i, other in ipairs(glows) do set_light(other, i == glow) end
    local aimed = AL.gun_on == true and gun_call(aim_gun, arm, charged and gun or nil) == true
    if lit or glow ~= nil or aimed then rec.lit_battery = battery end
end

-- Hooks (authoritative) ----------------------------------------------------------------------------

function AL.step(elapsed)
    local ids = {}
    for id in pairs(AL.wanted) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local rec = AL.wanted[id]
        if rec ~= nil then AL.apply(rec, elapsed) end
    end
end

-- think: a pass every AL.TICK seconds while an arm's light is wanted; nothing otherwise. The game
-- time of a paused game is not counted (think keeps running while paused).
function AL.update(delta)
    if AL.enabled ~= true or next(AL.wanted) == nil then return end
    local ok, err = pcall(function()
        if Game.Paused == true then return end
        AL.elapsed = AL.elapsed + (tonumber(delta) or 0)
        AL.timer = AL.timer - (tonumber(delta) or 0)
        if AL.timer > 0 then return end
        AL.timer = AL.TICK
        local elapsed = AL.elapsed
        AL.elapsed = 0
        AL.step(elapsed)
    end)
    if not ok then AL.fail(err) end
end

-- Every beam and glow in the world off (round start and end, a script load mid-round, and when the
-- feature turns itself off): a light's IsOn is saved, and "light wanted" is not. Only the package's
-- tools (AL.PACKAGE_TOOLS) and arms (AutoHand.ARM_TOOLS) are looked at: a tool's beam and every glow
-- of an arm are put out (an arm's from the build with a forearm light may have been saved lit), and a
-- Security Arm's gun beam with its ParentBody.
-- Each item is handled on its own, so one that raises does not keep the others lit. Returns the
-- first error, or nil.
function AL.all_off()
    local listed, items = pcall(function() return UAP.to_array(Item.ItemList) end)
    if not listed then return items end
    local first = nil
    for _, item in ipairs(items) do
        local ok, err = pcall(function()
            local identifier = UAP.identifier_of(item) or ""
            if AL.PACKAGE_TOOLS[identifier] then
                local beam = AL.beam_of(item)
                if beam ~= nil and beam.IsOn == true then beam.IsOn = false end
            elseif UAP.AutoHand.ARM_TOOLS[identifier] then
                for _, glow in ipairs(AL.glows_of(item)) do
                    if glow.IsOn == true then glow.IsOn = false end
                end
                gun_call(AL.gun_off, item)
            end
        end)
        if not ok and first == nil then first = err end
    end
    return first
end

-- One arm's lights out, best effort: its glows, its gun beam, the tool in its hand, then each tool
-- inside it, each on its own.
function AL.put_out(arm)
    pcall(function()
        for _, glow in ipairs(AL.glows_of(arm)) do pcall(set_light, glow, false) end
    end)
    pcall(AL.gun_off, arm)
    pcall(function() set_beam(held_tool(arm, AL.worn(arm)), false) end)
    pcall(function()
        for _, tool in ipairs(stowed_tools(arm)) do pcall(set_beam, tool, false) end
    end)
end

-- Round start and end: every beam out, also while the feature is off (a beam it lit before turning
-- off must not stay lit into the save).
local function round_change()
    local err = AL.all_off()
    AL.reset()
    if err ~= nil then AL.fail(err) end
end

AL.on_round_end = round_change
AL.on_round_start = round_change

-- Server: a client asks for its arm's light. Only an arm the sender's own character wears is found.
-- A sender without a living character with an inventory (a spectator, a client between characters)
-- is dropped: what a client sends never turns the feature off.
function AL.request(client, arm_id, on)
    local found, character, inventory = pcall(function()
        local c = client.Character
        if c == nil or c.IsDead == true then return nil end
        return c, c.Inventory
    end)
    if not found or character == nil or inventory == nil or type(arm_id) ~= "number" then return nil end
    for _, side in ipairs(UAP.SIDES) do
        local arm = inventory.GetItemInLimbSlot(InvSlotType[side.prosthetic])
        if arm ~= nil and arm.ID == arm_id and AL.is_arm(arm) then
            return arm, AL.set_wanted(arm, character, on == true)
        end
    end
    return nil
end

-- Server: tells the client the state this process holds for the arm ID.
local function answer(client, arm_id, on)
    local reply = Networking.Start(AL.NET_STATE)
    reply.WriteUInt16(arm_id)
    reply.WriteBoolean(on)
    Networking.Send(reply, client.Connection, DeliveryMethod.Reliable)
end

-- Every request that reads as an ID and a state is answered with the state the server holds for that
-- ID, so the client's own guess (AL.toggle) is corrected: false for a refused request (not an arm the
-- sender wears, no character) and false while the light is off on the server (best effort: a failure
-- to answer then is ignored).
function AL.on_set_message(message, client)
    -- A message that does not read as an ID and a state is dropped unanswered: what a client sends
    -- never turns the feature off.
    local read, arm_id, on = pcall(function() return message.ReadUInt16(), message.ReadBoolean() end)
    if not read then return end
    if AL.enabled ~= true then
        pcall(answer, client, arm_id, false)
        return
    end
    local ok, err = pcall(function()
        local arm, state = AL.request(client, arm_id, on)
        answer(client, arm_id, arm ~= nil and state == true)
    end)
    if not ok then AL.fail(err) end
end

-- Client: the wheel's light provider -----------------------------------------------------------------

-- The arm's battery (Battery.of), or in flashlight mode the battery in the flashlight in the arm's
-- own hand.
local function any_battery(arm, worn)
    local battery = UAP.Battery.of(arm)
    if battery ~= nil then return battery end
    local held = held_tool(arm, worn)
    if AL.is_flashlight(held) then return battery_in(held) end
    return nil
end

-- The text of `key` (Texts/English.xml), or `fallback` when the game has none.
local function text(key, fallback)
    local ok, value = pcall(function() return TextManager.Get(key).Value end)
    if ok and type(value) == "string" and value ~= "" then return value end
    return fallback
end

local function no_battery_text() return text(AL.NO_BATTERY_KEY, AL.NO_BATTERY) end
local function unavailable_text() return text(AL.UNAVAILABLE_KEY, AL.UNAVAILABLE) end

-- The arm and its wearer when the local controlled character wears it, else nil. Asked of that character's
-- own inventory, whose slots always read; a read that fails raises, unlike AL.worn's, which takes it for
-- an arm nobody wears: a wrong nil here would hand the slice to the wheel's own fallback (AL.state).
local function own_arm(arm)
    local controlled = Character.Controlled
    if controlled == nil or arm == nil or not AL.is_arm(arm) or arm.ParentInventory == nil then return nil end
    local inventory = controlled.Inventory
    for _, side in ipairs(UAP.SIDES) do
        if inventory.IsInLimbSlot(arm, InvSlotType[side.prosthetic]) == true then
            return { character = controlled, inventory = inventory, side = side }
        end
    end
    return nil
end

local function state_of(arm)
    local worn = own_arm(arm)
    if worn == nil then return nil end
    if AL.enabled ~= true then return false, unavailable_text() end
    local on
    if AL.mp_client then
        local seen = AL.mirror[arm.ID]
        on = seen ~= nil and seen.on == true and seen.character_id == worn.character.ID
    else
        on = AL.wanted[arm.ID] ~= nil
    end
    if AL.has_charge(any_battery(arm, worn)) then return on end
    return on, no_battery_text()
end

-- provider.state(arm) -> on, hint (the contract is in Lua/armwheel.lua). Nil only for an arm the local
-- controlled character does not wear. With the feature off (AL.fail, or an install that failed) the
-- slice stays, off and dimmed with "not available", and does nothing: a nil answer, or an error, would
-- send the wheel to its own fallback, which switches the arm's own LightComponents (its two glows)
-- directly, with no battery and no drain (Lua/armwheel.lua light_entry). An error in here turns the
-- feature off and answers the same.
function AL.state(arm)
    local ok, on, hint = pcall(state_of, arm)
    if ok then return on, hint end
    AL.fail(on)
    return false, unavailable_text()
end

-- provider.toggle(arm)
function AL.toggle(arm)
    if AL.enabled ~= true then return end
    local ok, err = pcall(function()
        local worn = own_arm(arm)
        if worn == nil then return end
        -- state_of, not AL.state: an error must stop the toggle here. AL.state would answer "off", and the
        -- switch-on that follows could not be undone (the slice does nothing once the feature is off).
        local on = state_of(arm) == true
        if not AL.mp_client then
            AL.set_wanted(arm, worn.character, not on)
            return
        end
        AL.mirror[arm.ID] = { on = not on, character_id = worn.character.ID }
        send_set(arm.ID, not on)
    end)
    if not ok then AL.fail(err) end
end

AL.provider = {
    state = function(arm) return AL.state(arm) end,
    toggle = function(arm) return AL.toggle(arm) end,
}

-- Client: the server's answer.
function AL.on_state_message(message)
    if AL.enabled ~= true then return end
    local ok, err = pcall(function()
        local arm_id = message.ReadUInt16()
        local on = message.ReadBoolean()
        local controlled = Character.Controlled
        AL.mirror[arm_id] = { on = on, character_id = controlled and controlled.ID }
    end)
    if not ok then AL.fail(err) end
end

-- Multiplayer client: gives each Security Arm's lit gun beam the body of the mounted gun out in the arm's
-- hand, and takes it back from every other (the server lit the beam; the body is this process's own).
-- One look at each character's two prosthetic slots, so a pass costs little when nobody wears a Security
-- Arm. The mounted weapon is read from the arm's tool list, which the server sends (Mount.is_mounted).
function AL.client_aim()
    local seen = {}
    for _, character in ipairs(UAP.to_array(Character.CharacterList)) do
        local inventory = character.Inventory
        if inventory ~= nil then
            for _, side in ipairs(UAP.SIDES) do
                local arm = inventory.GetItemInLimbSlot(InvSlotType[side.prosthetic])
                local beam = arm ~= nil and AL.gun_beam_of(arm) or nil
                if beam ~= nil then
                    local held = inventory.GetItemInLimbSlot(InvSlotType[side.hand])
                    if beam.IsOn == true and held ~= nil and held.Removed ~= true and AL.is_gun(held)
                        and UAP.AutoHand.is_arm_tool(arm, held) then
                        beam.ParentBody = held.body
                        seen[arm.ID] = beam
                    elseif beam.ParentBody ~= nil then
                        beam.ParentBody = nil
                    end
                end
            end
        end
    end
    for id, beam in pairs(AL.aimed) do
        if seen[id] == nil then pcall(function() if beam.ParentBody ~= nil then beam.ParentBody = nil end end) end
    end
    AL.aimed = seen
end

-- Client think: every AL.TICK seconds the gun beams' bodies (AL.client_aim); and forgets an answer by the
-- server's own rule, so a slice never shows a light the server has dropped (about twice a second, and
-- only while the client remembers one).
function AL.client_update(delta)
    if AL.enabled ~= true then return end
    local step = tonumber(delta) or 0
    if AL.gun_on == true then
        AL.aim_timer = AL.aim_timer - step
        if AL.aim_timer <= 0 then
            AL.aim_timer = AL.TICK
            gun_call(AL.client_aim)
        end
    end
    if next(AL.mirror) == nil then return end
    AL.timer = AL.timer - step
    if AL.timer > 0 then return end
    AL.timer = 2 * AL.TICK
    local ok, err = pcall(function()
        local controlled = Character.Controlled
        for id, seen in pairs(AL.mirror) do
            local keep = false
            if controlled ~= nil and controlled.ID == seen.character_id and controlled.IsDead ~= true then
                for _, side in ipairs(UAP.SIDES) do
                    local arm = controlled.Inventory.GetItemInLimbSlot(InvSlotType[side.prosthetic])
                    if arm ~= nil and arm.ID == id then keep = true end
                end
            end
            if not keep then AL.mirror[id] = nil end
        end
    end)
    if not ok then AL.fail(err) end
end

local function client_round_change()
    AL.mirror = {}
    AL.unaim_all()
end

-- Install --------------------------------------------------------------------------------------------

-- Registers what this process needs. `authoritative`: single player or a server process (the think,
-- the round hooks; on a server process also the switch message). `client`: single player or a
-- multiplayer client (the wheel's light provider; on a multiplayer client also the answer message and
-- the client think). A failure turns the feature off; the provider is still registered when the wheel
-- takes it, so the slice stays, dimmed and doing nothing (AL.state), and the wheel never switches the
-- arm's glows itself. With no wheel, or one that takes no provider (before version 3), nothing can stop
-- that wheel's own single-player fallback from switching the glows directly (no battery, no drain); the
-- round start and end still put them out.
local function register_provider()
    if type(ArmWheel) ~= "table" or type(ArmWheel.add_light_provider) ~= "function" then
        error("the tool wheel (ArmWheel " .. tostring(type(ArmWheel) == "table" and ArmWheel.VERSION)
            .. ") takes no light provider; the light slice is not offered", 0)
    end
    if ArmWheel.add_light_provider(AL.PROVIDER, AL.provider) ~= true then
        error("the tool wheel refused the light provider", 0)
    end
end

function AL.install(authoritative, client)
    AL.reset()
    AL.enabled = true
    AL.gun_on = true
    AL.registered = false
    AL.mp_client = client and not authoritative
    local ok, err = pcall(function()
        if UAP.Battery == nil or type(UAP.Battery.of) ~= "function" then
            error("the arm's battery read (Lua/battery.lua) is missing", 0)
        end
        if authoritative then
            Hook.Add("think", "ProstheticsPlus.armLightThink", AL.update)
            Hook.Add("roundEnd", "ProstheticsPlus.armLightRoundEnd", AL.on_round_end)
            Hook.Add("roundStart", "ProstheticsPlus.armLightRoundStart", AL.on_round_start)
            if not client then Networking.Receive(AL.NET_SET, AL.on_set_message) end
            if UAP.is_round_running() then
                local err = AL.all_off()
                if err ~= nil then error(err, 0) end
            end
        end
        if not client then return end
        if AL.mp_client then
            Networking.Receive(AL.NET_STATE, AL.on_state_message)
            Hook.Add("think", "ProstheticsPlus.armLightThink", AL.client_update)
            Hook.Add("roundEnd", "ProstheticsPlus.armLightRoundEnd", client_round_change)
            Hook.Add("roundStart", "ProstheticsPlus.armLightRoundStart", client_round_change)
        end
        register_provider()
        AL.registered = true
    end)
    if not ok then
        AL.fail(err)
        -- Failed before the provider was registered: register it now, so the slice stays dimmed (above).
        if client and AL.registered ~= true then pcall(register_provider) end
    end
end

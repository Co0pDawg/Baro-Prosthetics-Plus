-- Prosthetics Plus Mag-Lock leg: a wearer of the Mag-Lock Cybernetic Leg (maglockleg, Items/legs.xml) standing on
-- a deck is not thrown by a submarine impact, at a battery cost per absorbed impact. Loaded by Lua/Autorun/init.lua
-- after Lua/core.lua (it uses UAP.identifier_of, UAP.to_array and UAP.Log); its state is ProstheticsPlus.MagLock.
-- Not tested in game.
--
-- How the game throws characters (SubmarineBody.ApplyImpact, SubmarineBody.cs:1006-1080): below MinCollisionImpact
-- it does nothing (:1008); otherwise, for each character in the impacted submarine whose KnockbackCooldownTimer is
-- not above 0 (:1046-1049), it sets the timer to Character.KnockbackCooldown (:1051, 5 s, Character.cs:1120),
-- pushes every limb and, unless the character holds a ladder or sits at a Controller, its collider, and at
-- MaxCollisionImpact or more adds impact damage and up to 2 s of stun (:1053-1077). The timer counts down each
-- update (Character.cs:3778). So a character whose timer is above 0 is skipped whole.
--   * A Before-patch on ApplyImpact (private; Hook.Patch resolves non-public instance methods, LuaPatcherService.cs:
--     300, 327, and hands the arguments over by name, :476-490) looks, for that impact, at each character in the
--     instance's submarine (SubmarineBody.Submarine, SubmarineBody.cs:112-114) that wears the leg in a leg prosthetic
--     slot (not merely carried), is standing on a deck (alive, not ragdolled, stunned or unconscious, not in water,
--     not climbing, on the ground), is not holding on (below) and whose timer is not above 0 (the game would skip
--     it anyway: no cost). If the cell in the leg's battery slot can pay the impact's cost, the patch sets the
--     character's timer to the cooldown, and the game then skips that character: no push, no impact damage, no stun.
--   * Holding on: the game itself spares a character that holds a ladder (its SelectedSecondaryItem.IsLadder) or
--     sits at a Controller with limb positions (a periscope or a station: SelectedSecondaryItem or SelectedItem has
--     a Controller whose LimbPositions is not empty) the collider push, the impact damage and the stun
--     (SubmarineBody.cs:1059-1068). Such a wearer absorbs nothing, so it is neither braced nor charged and is left
--     to the game. The members are Character.SelectedItem and SelectedSecondaryItem (Character.cs:1331, :1386),
--     Item.IsLadder (Item.cs:1282) and Controller.LimbPositions (Controller.cs:93, a List`1 that reaches Lua as a
--     table, LuaUserDataService.cs:41-45); the Controller is found by its Name in Item.Components, as
--     Lua/flare.lua finds a RangedWeapon.
--   * The cost, a share of the cell's full condition: M.MIN_COST at MinCollisionImpact rising linearly to
--     M.MAX_COST at MaxCollisionImpact and above. A cell that cannot pay the whole cost pays nothing and the
--     character is thrown as normal; with two legs worn, the first leg (right, then left) whose cell can pay pays.
--   * ApplyImpact runs on every process. Every process sets the timer (so a multiplayer client does not predict a
--     throw the server skips); only where the game is authoritative (single player, a server process) is the cell
--     charged: the server's condition is synced to clients, as Lua/battery.lua's is. A client that sees a cell
--     the server has just emptied can mispredict one impact; the server's positions win.
--   * Side effect: the client skips the camera shake while the controlled character's timer is above 0
--     (SubmarineBody.cs:1033), so a braced wearer's screen does not shake.
--   * The patch never returns a value and never skips the original: everyone else is handled by the game.
-- MinCollisionImpact and MaxCollisionImpact are private constants, unreachable from Lua, so they are copied here
-- (SubmarineBody.cs:37, :39; tests/lua/maglock.lua pins them); KnockbackCooldown is public and read from the game,
-- with the copied 5 as a fallback. Without LuaCs the leg is a plain Cybernetic Leg with an unused battery slot.
-- Every engine read is wrapped: a failure for one character skips that character (logged once); a failure in the
-- install or outside a character logs "mag-lock leg off: <error>" once and turns the feature off.

local UAP = ProstheticsPlus
local M = UAP.MagLock or {}
UAP.MagLock = M

M.LEG = "maglockleg"
-- The leg prosthetic slots, right first (InvSlotType, CharacterInventory.cs:17).
M.SLOTS = { "RightLegProsthetic", "LeftLegProsthetic" }
M.CLASS = "Barotrauma.SubmarineBody"
M.METHOD = "ApplyImpact"
M.PARAMS = { "System.Single", "Microsoft.Xna.Framework.Vector2", "Microsoft.Xna.Framework.Vector2", "System.Boolean" }
-- SubmarineBody.cs:37 and :39 (private const).
M.MIN_IMPACT = 3.0
M.MAX_IMPACT = 5.0
-- Character.cs:1120 (public const), used when Character.KnockbackCooldown cannot be read.
M.KNOCKBACK_COOLDOWN = 5.0
-- The share of a full cell one absorbed impact costs, at MIN_IMPACT and at MAX_IMPACT and above.
M.MIN_COST = 0.05
M.MAX_COST = 0.15

-- Turns the Mag-Lock leg off for the session, logging the reason once.
function M.fail(err)
    if M.enabled == false then return end
    M.enabled = false
    UAP.Log("mag-lock leg off: " .. tostring(err))
end

-- Reading the world -----------------------------------------------------------------------------------

-- The share of a full cell an impact of strength `impact` costs (MIN_COST to MAX_COST, linear in between).
function M.cost_share(impact)
    local t = (impact - M.MIN_IMPACT) / (M.MAX_IMPACT - M.MIN_IMPACT)
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    return M.MIN_COST + (M.MAX_COST - M.MIN_COST) * t
end

-- The game's knockback cooldown, read once per install; the copied value if it cannot be read.
function M.cooldown()
    if M.cooldown_value == nil then
        local ok, value = pcall(function() return Character.KnockbackCooldown end)
        value = ok and tonumber(value) or nil
        M.cooldown_value = (value ~= nil and value > 0) and value or M.KNOCKBACK_COOLDOWN
    end
    return M.cooldown_value
end

-- Whether `character` stands on a deck: alive, not ragdolled, stunned or unconscious, not in water (swimming), not
-- climbing, its feet on the ground.
function M.is_standing(character)
    if character.Removed == true or character.IsDead == true then return false end
    if character.IsRagdolled == true or character.IsIncapacitated == true then return false end
    if (tonumber(character.Stun) or 0) > 0 then return false end
    if character.InWater == true or character.IsClimbing == true then return false end
    local anim = character.AnimController
    return anim ~= nil and anim.OnGround == true
end

-- Whether a list from the game (a converted table, or an iterator a generic `for` would call: a function or
-- MoonSharp's callable enumerable wrapper) has an entry; an iterator's first call gives its first entry.
local function has_any(list)
    if list == nil then return false end
    if type(list) == "table" then return next(list) ~= nil end
    return list() ~= nil
end

-- Whether `item` has a Controller component with limb positions.
local function has_limb_positions(item)
    if item == nil then return false end
    for _, component in ipairs(UAP.to_array(item.Components)) do
        if tostring(component.Name) == "Controller" and has_any(component.LimbPositions) then return true end
    end
    return false
end

-- Whether the game treats `character` as holding on (SubmarineBody.cs:1059-1068): a ladder selected as its
-- secondary item, or a selected item (either) with a Controller that places its limbs.
function M.is_holding_on(character)
    local secondary = character.SelectedSecondaryItem
    if secondary ~= nil and (secondary.IsLadder == true or has_limb_positions(secondary)) then return true end
    return has_limb_positions(character.SelectedItem)
end

-- The cell in the battery slot of the Mag-Lock leg worn in prosthetic slot `slot`, or nil.
local function worn_cell(inventory, slot)
    local leg = inventory.GetItemInLimbSlot(InvSlotType[slot])
    if leg == nil or UAP.identifier_of(leg) ~= M.LEG then return nil end
    local own = leg.OwnInventory
    if own == nil then return nil end
    return own.GetItemAt(0)
end

-- The cell that pays an impact costing `share` of a full cell for `character`, and that cost, or nil when none
-- can: the first worn leg's cell, right then left, whose condition is above 0 and at least the cost.
function M.paying_cell(character, share)
    local inventory = character.Inventory
    if inventory == nil then return nil end
    for _, slot in ipairs(M.SLOTS) do
        local cell = worn_cell(inventory, slot)
        if cell ~= nil and cell.Removed ~= true then
            local condition = tonumber(cell.Condition) or 0
            local cost = share * (tonumber(cell.MaxCondition) or 0)
            if condition > 0 and cost > 0 and condition >= cost then return cell, cost end
        end
    end
    return nil
end

-- Absorbs the impact for `character` when it qualifies; returns true when it did.
function M.brace(character, share)
    if (tonumber(character.KnockbackCooldownTimer) or 0) > 0 then return false end
    if not M.is_standing(character) or M.is_holding_on(character) then return false end
    local cell, cost = M.paying_cell(character, share)
    if cell == nil then return false end
    character.KnockbackCooldownTimer = M.cooldown()
    if M.authoritative then cell.Condition = (tonumber(cell.Condition) or 0) - cost end
    return true
end

local function is_number(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Patch ------------------------------------------------------------------------------------------------

-- Before-patch on SubmarineBody.ApplyImpact(float impact, Vector2 direction, Vector2 impactPos, bool applyDamage).
-- Returns nothing (the original always runs).
function M.on_impact(instance, ptable)
    if M.enabled ~= true or instance == nil or ptable == nil then return end
    local ok, err = pcall(function()
        local impact = ptable["impact"]
        -- The game returns before touching anyone below MinCollisionImpact (:1008) or with an invalid impulse
        -- (:1015-1029): nothing to absorb then.
        if not is_number(impact) or impact < M.MIN_IMPACT then return end
        local direction = ptable["direction"]
        if direction == nil or not is_number(direction.X) or not is_number(direction.Y) then return end
        local submarine = instance.Submarine
        if submarine == nil then return end
        local sub_id = submarine.ID
        local share = M.cost_share(impact)
        for _, character in ipairs(UAP.to_array(Character.CharacterList)) do
            local done, bad = pcall(function()
                if character.Removed == true then return end
                local where = character.Submarine
                if where == nil or where.ID ~= sub_id then return end
                M.brace(character, share)
            end)
            if not done and not M.warned then
                M.warned = true
                UAP.Log("mag-lock leg skipped a character: " .. tostring(bad))
            end
        end
    end)
    if not ok then M.fail(err) end
end

-- Install --------------------------------------------------------------------------------------------

-- Registers the patch on every process; `authoritative` (single player, a server process) also charges the cell.
-- A failure turns the feature off.
function M.install(authoritative)
    M.enabled = true
    M.warned = false
    M.cooldown_value = nil
    M.authoritative = authoritative == true
    local ok, err = pcall(function()
        Hook.Patch("ProstheticsPlus.maglockImpact", M.CLASS, M.METHOD, M.PARAMS, M.on_impact,
            Hook.HookMethodType.Before)
    end)
    if not ok then
        M.fail(err)
        return
    end
    UAP.Log("mag-lock leg on" .. (M.authoritative and "" or " (multiplayer client: the server charges the cell)"))
end

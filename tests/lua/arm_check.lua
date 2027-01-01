-- Unit tests for the arm check (Lua/armcheck.lua, Lua/armcheckui.lua): one suite of tests/run_tests.lua. Loads the real
-- core, auto hand, battery and both arm check files against stand-ins that keep the game's rules for these moves
-- (Inventory.cs:606-670 the put, :785-920 the swap with its drop of an oxygen tank, stacks of full items only) and a
-- small widget tree that records texts and buttons.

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

-- Items and inventories --------------------------------------------------------------------------------

local SLOT = { Any = 1, RightHand = 2, LeftHand = 4, Bag = 256, LeftHandProsthetic = 1024, RightHandProsthetic = 2048 }
local TAGS = {
    weldingfueltank = { "weldingtoolfuel", "smallitem" }, incendiumfueltank = { "weldingtoolfuel", "smallitem" },
    oxygentank = { "oxygensource", "smallitem" }, batterycell = { "mobilebattery", "smallitem" },
    fulguriumbatterycell = { "mobilebattery", "smallitem" }, backpack = { "mobilecontainer" },
    divingsuit = { "diving" }, harpoon = { "harpoonammo" },
    alienharpoon = { "harpoonammo" },
    cargoscooter = { "scooter", "mobilecontainer" },
    artifacttransportcase = { "mobilecontainer", "poweredcontainer" },
}
-- How many of a kind stack in a character's slot (weapons.xml, tools.xml: maxstacksizecharacterinventory).
local STACKS = { harpoon = 6, alienharpoon = 6, flare = 8, alienflare = 8, glowstick = 8 }
local world, next_id

local function has(list, value)
    for _, entry in ipairs(list or {}) do if entry == value then return true end end
    return false
end

local function take_from(item)
    local from = item.ParentInventory
    if from == nil then return end
    for i = 0, from.Capacity - 1 do
        for n = #from.slots[i], 1, -1 do
            if from.slots[i][n] == item then table.remove(from.slots[i], n) end
        end
    end
    item.ParentInventory = nil
end

-- `stack`: the most a slot holds, or a function of the slot and the item.
local function new_inventory(capacity, accepts, stack)
    local inv = { Capacity = capacity, slots = {}, Locked = false }
    for i = 0, capacity - 1 do inv.slots[i] = {} end
    inv.GetItemAt = function(i) return inv.slots[i] and inv.slots[i][1] end
    inv.GetItemsAt = function(i)
        local out = {}
        for n, item in ipairs(inv.slots[i]) do out[n] = item end
        return out
    end
    local function most(i, item)
        if type(stack) == "function" then return stack(i, item) end
        return stack or 1
    end
    inv.Container = { CanBeContained = function(item, i) return accepts(item, i) end,
        GetMaxStackSize = function(i) return most(i) end }
    inv.fits = function(item, i)
        local slot = inv.slots[i]
        if not accepts(item, i) then return false end
        if #slot == 0 then return true end
        return #slot < most(i, item) and slot[1].kind == item.kind and slot[1].ConditionPercentage == 100
            and item.ConditionPercentage == 100
    end
    inv.place = function(item, i)
        take_from(item)
        table.insert(inv.slots[i], item)
        item.ParentInventory = inv
    end
    inv.TryPutItem = function(item, i, swapping, _, user)
        world.puts = world.puts + 1
        eq("an item's put names no user", user, nil)
        if world.refuse and world.refuse(item, inv) then return false end
        if inv.fits(item, i) then
            inv.place(item, i)
            return true
        end
        local old = inv.slots[i][1]
        if not swapping or old == nil or not accepts(item, i) then return false end
        local from, index = item.ParentInventory, nil
        for n = 0, from.Capacity - 1 do if has(from.slots[n], item) then index = index or n end end
        -- the whole stacks first (Inventory.cs, TrySwapping with swapWholeStack), all put back when one item has no place
        local ours, theirs = inv.slots[i], from.slots[index]
        if #ours > 1 or #theirs > 1 then
            inv.slots[i], from.slots[index] = {}, {}
            local done = true
            for _, each_old in ipairs(ours) do
                if done and from.fits(each_old, index) then table.insert(from.slots[index], each_old) else done = false end
            end
            for _, each_new in ipairs(theirs) do
                if done and inv.fits(each_new, i) then table.insert(inv.slots[i], each_new) else done = false end
            end
            if not done then
                inv.slots[i], from.slots[index] = ours, theirs
                if #ours > 1 then -- one for one fails too, and puts the first old one back last (ItemSlot.Add)
                    table.insert(ours, table.remove(ours, 1))
                    return false
                end
                for other = 0, from.Capacity - 1 do -- then one for one, the old one into any slot
                    if from.fits(old, other) then
                        from.place(old, other)
                        inv.place(item, i)
                        return true
                    end
                end
                return false
            end
            for _, each_old in ipairs(ours) do each_old.ParentInventory = from end
            for _, each_new in ipairs(theirs) do each_new.ParentInventory = inv end
            return true
        end
        take_from(item)
        take_from(old)
        if from.fits(old, index) then
            from.place(old, index)
        elseif old.kind == "oxygentank" then
            world.dropped = old -- allowdroppingonswap
        else
            from.place(item, index)
            inv.place(old, i)
            return false
        end
        inv.place(item, i)
        return true
    end
    return inv
end

local function new_item(kind, percent, full)
    next_id = next_id + 1
    local item = {
        ID = next_id, kind = kind, Name = kind, Removed = false, Quality = 0, IsFullCondition = (percent or 100) == 100,
        Prefab = { Identifier = kind, Sprite = "sprite" }, ConditionPercentage = percent or 100,
        Condition = (percent or 100) * (full or 100) / 100,
    }
    item.HasTag = function(tag)
        assert(type(tag) == "string", "HasTag of " .. tostring(tag))
        return has(TAGS[kind], tag)
    end
    return item
end

local function accepting(...)
    local tags = { ... }
    return function(item)
        for _, tag in ipairs(tags) do if item.HasTag(tag) or item.kind == tag then return true end end
        return false
    end
end

local ACCEPTS = {
    utilityarm_weldingtool = accepting("weldingtoolfuel", "oxygensource"),
    utilityarm_plasmacutter = accepting("weldingtoolfuel", "oxygensource"),
    flamerarm_flamer = accepting("weldingtoolfuel"), steamcannonarm_cannon = accepting("weldingtoolfuel"),
    prosthetic_propulsionarm_propulsionitem = accepting("incendiumfueltank"),
    armflashlight = accepting("mobilebattery"), securityarm_stunbaton = accepting("mobilebattery"),
    diverarm_sonar = accepting("mobilebattery"),
    diverarm_harpoongun = function(item, i)
        if i == 1 then return item.kind == "harpooncoilrifle" end
        return item.HasTag("harpoonammo")
    end,
    diverarm_flarelauncher = accepting("flare", "alienflare", "glowstick"),
}

local function new_arm(kind)
    local arm = new_item(kind)
    local tools = ProstheticsPlus.AutoHand.ARM_TOOLS[kind]
    arm.OwnInventory = new_inventory(#tools + 1, function() return true end)
    arm.tool = {}
    for i, name in ipairs(tools) do
        local tool = new_item(name)
        if name == "diverarm_harpoongun" then
            tool.OwnInventory = new_inventory(2, ACCEPTS[name], function(slot) return slot == 0 and 6 or 1 end)
        elseif name == "diverarm_flarelauncher" then
            tool.OwnInventory = new_inventory(2, ACCEPTS[name], 8)
        elseif ACCEPTS[name] then
            tool.OwnInventory = new_inventory(1, ACCEPTS[name])
        end
        arm.OwnInventory.place(tool, i - 1)
        arm.tool[name] = tool
    end
    return arm
end

-- Slots 0-4 plain, 5 right hand, 6 left hand, 7 bag, 8 left arm, 9 right arm.
local TYPES = { [0] = "Any", "Any", "Any", "Any", "Any", "RightHand", "LeftHand", "Bag", "LeftHandProsthetic",
    "RightHandProsthetic", "Any" } -- slot 10: an Any slot read after the hands, as every one is in the game (Human.xml)

local function new_character()
    next_id = next_id + 1
    local inv = new_inventory(11, function() return true end, function(i, item)
        return i ~= 5 and i ~= 6 and STACKS[item.kind] or 1 -- a hand holds one
    end)
    local character = { ID = next_id, IsDead = false, Removed = false, CanInteract = true, Inventory = inv }
    inv.Container = nil
    inv.GetItemInLimbSlot = function(slot)
        for i = 0, 9 do if SLOT[TYPES[i]] == slot and inv.slots[i][1] then return inv.slots[i][1] end end
        return nil
    end
    inv.IsInLimbSlot = function(item, slot)
        for i = 0, 9 do if SLOT[TYPES[i]] == slot and has(inv.slots[i], item) then return true end end
        return false
    end
    local function free()
        for i = 0, 4 do if #inv.slots[i] == 0 then return i end end
        return nil
    end
    local function place_for(item) -- a stack it goes onto, else an empty slot (GetFreeAnySlot)
        for i = 0, 4 do if #inv.slots[i] > 0 and inv.fits(item, i) then return i end end
        return free()
    end
    inv.IsAnySlotAvailable = function(item) return place_for(item) ~= nil end
    character.TryPutItemInAnySlot = function(item)
        assert(place_for(item) ~= nil, "asked for a slot with none free: the game would empty a hand")
        inv.place(item, place_for(item))
        return true
    end
    character.wear = function(arm, side) inv.place(arm, side == "right" and 9 or 8) end
    character.hold = function(item, side) inv.place(item, side == "right" and 5 or 6) end
    character.carry = function(item, i) inv.place(item, i or free()) end
    -- Held and still in its stack's slot (CharacterInventory.cs, TryPutItem).
    character.equip = function(item, side) table.insert(inv.slots[side == "right" and 5 or 6], item) end
    character.bandolier = function(capacity)
        local belt = new_item("backpack")
        belt.OwnInventory = new_inventory(capacity, accepting("harpoonammo"), 32)
        inv.place(belt, 7)
        return belt.OwnInventory
    end
    character.bag = function(capacity, stack)
        local bag = new_item("backpack")
        bag.OwnInventory = new_inventory(capacity, accepting("smallitem"), stack)
        inv.place(bag, 7)
        return bag.OwnInventory
    end
    character.fill = function()
        while free() do inv.place(new_item("junk"), free()) end
    end
    return character
end

local function load_into(tool, item)
    tool.OwnInventory.place(item, 0)
    return item
end

-- Widgets ----------------------------------------------------------------------------------------------------

local function widget(kind)
    return function(rt, a, b)
        if world.gui_fails then error("no style", 0) end
        local made = { kind = kind, children = {}, Text = kind ~= "Image" and a or nil, Enabled = true, BarScroll = 0,
            color = kind == "TextBlock" and b or nil }
        made.RectTransform = rt
        rt.widget = made
        made.Parent = rt.parent and rt.parent.widget
        if made.Parent then made.Parent.children[#made.Parent.children + 1] = made end
        made.RemoveChild = function(child)
            for i, other in ipairs(made.children) do if other == child then table.remove(made.children, i) break end end
            child.Parent = nil
        end
        made.AddToGUIUpdateList = function() world.drawn = made end
        if kind == "ListBox" then
            made.Content = { children = {}, RectTransform = {} }
            made.Content.RectTransform.widget = made.Content
            made.children[1] = made.Content
        end
        return made
    end
end

local function each(node, fn)
    for _, child in ipairs(node.children) do
        fn(child)
        each(child, fn)
    end
end

local function texts()
    local out = {}
    if ProstheticsPlus.ArmCheckUI.frame then
        each(ProstheticsPlus.ArmCheckUI.frame, function(node)
            if node.kind == "TextBlock" and node.Text then out[#out + 1] = node.Text end
        end)
    end
    return table.concat(out, "|")
end

local function shows(fragment) return texts():find(fragment, 1, true) ~= nil end

local function buttons(text)
    local out = {}
    each(ProstheticsPlus.ArmCheckUI.frame, function(node)
        if node.kind == "Button" and node.Text == text then out[#out + 1] = node end
    end)
    return out
end

local function think(delta)
    world.hooks["think/ProstheticsPlus.armCheckThink"](delta or 0.3)
    world.key = false
end

local function click(text, n)
    local found = buttons(text)[n or 1]
    check("a button " .. text, found ~= nil and found.Enabled)
    if found then found.OnClicked() end
    think(0.01)
end

local function press_key()
    world.key = true
    think(0.01)
end

-- The game ------------------------------------------------------------------------------------------------------

local function message()
    local sent = { values = {}, at = 0 }
    sent.WriteUInt16 = function(value)
        assert(type(value) == "number", "WriteUInt16 of " .. tostring(value))
        sent.values[#sent.values + 1] = value
    end
    sent.ReadUInt16 = function()
        sent.at = sent.at + 1
        return assert(sent.values[sent.at], "read past the end")
    end
    return sent
end

local function load_mod(mode)
    ProstheticsPlus = { Path = mod_dir, VERSION = "test" }
    function ProstheticsPlus.Log(text) print("[ProstheticsPlus] " .. text) end
    for _, file in ipairs({ "core", "autohand", "battery", "armcheck", "armcheckui" }) do
        assert(loadfile(mod_dir .. "/Lua/" .. file .. ".lua"))()
    end
    ArmWheel = { add_key_handler = function(_, handler) world.arm_key = handler return true end }
    ProstheticsPlus.Settings = {
        get = function(name)
            if name == "ArmCheckAlt" then return world.alt_box ~= false end
            return name == "ArmWarnings" and world.warnings
        end,
        key_hit = function() return world.key == true end,
    }
    ProstheticsPlus.reset_state()
    ProstheticsPlus.Battery.enabled = world.shared ~= false -- as Battery.install leaves it
    ProstheticsPlus.ArmCheck.install(mode ~= "client", mode ~= "server")
    ProstheticsPlus.ArmCheckUI.install(mode ~= "server")
    return ProstheticsPlus.ArmCheck, ProstheticsPlus.ArmCheckUI
end

local function reset_world()
    next_id = 0
    world = { hooks = {}, patches = {}, logs = {}, puts = 0, said = {}, sent = {}, receives = {}, commands = {},
        warnings = true, rich = {} }
    Game = {
        RoundStarted = true, Paused = false,
        AddCommand = function(name, _, fn) world.commands[name] = fn end,
        RemoveCommand = function(name) world.commands[name] = nil end,
    }
    Hook = {
        HookMethodType = { Before = "Before", After = "After" },
        Add = function(event, name, fn) world.hooks[event .. "/" .. name] = fn end,
        Patch = function(id, _, _, a, b) world.patches[id] = type(a) == "function" and a or b end,
    }
    InvSlotType = SLOT
    Character = { Controlled = nil }
    DeliveryMethod = { Reliable = 1 }
    Networking = {
        Start = function(name) local sent = message() sent.name = name return sent end,
        Send = function(sent, to) sent.to = to world.sent[#world.sent + 1] = sent end,
        Receive = function(name, fn) world.receives[name] = fn end,
    }
    Keys = { Escape = "Escape", F9 = "F9" }
    PlayerInput = {
        IsAltDown = function() return world.alt == true end,
        KeyHit = function(key) return world.hit == key end,
        PrimaryMouseButtonHeld = function() return world.held == true end,
        PrimaryMouseButtonClicked = function() return false end,
    }
    TextManager = { Get = function(key)
        return { Value = ({ ["armwheel.utilityarmprosthetic.mode3"] = "Welding Tool",
            ["armwheel.utilityarmprosthetic.mode4"] = "Plasma Cutter" })[key] or "" }
    end }
    Vector2 = function(x, y) return { X = x, Y = y } end
    Color = function(r, g, b, a) return { R = r, G = g, B = b, A = a } end
    RichString = { Rich = function(text) -- keeps the text a player reads, and the colored parts
        if world.no_rich then error("no rich text", 0) end
        for color, part in text:gmatch("‖color:([%d,]+)‖(.-)‖color:end‖") do world.rich[part] = color end
        return (text:gsub("‖color:[%d,]+‖(.-)‖color:end‖", "%1"))
    end }
    GUI = {
        GUI = { PauseMenuOpen = false, SettingsMenuOpen = false, KeyboardDispatcher = {},
            AddMessage = function(text) world.said[#world.said + 1] = text end },
        Style = {}, Anchor = {}, Alignment = {},
        RectTransform = function(size, parent) return { RelativeSize = size, parent = parent } end,
        Screen = { Selected = {} },
    }
    for _, kind in ipairs({ "Frame", "LayoutGroup", "ListBox", "TextBlock", "Button", "Image" }) do GUI[kind] = widget(kind) end
    GUI.Screen.Selected.Frame = GUI.Frame({})
    print = function(text) world.logs[#world.logs + 1] = tostring(text) end
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

-- A character with a utility arm on the left, controlled by the player.
local function utility()
    local character, arm = new_character(), new_arm("utilityarmprosthetic")
    character.wear(arm, "left")
    Character.Controlled = character
    return character, arm, arm.tool.utilityarm_weldingtool, arm.tool.utilityarm_plasmacutter
end

local function security()
    local character, arm = new_character(), new_arm("securityarmprosthetic")
    character.wear(arm, "right")
    Character.Controlled = character
    return character, arm, arm.tool.securityarm_stunbaton, arm.tool.armflashlight
end

local function inside(tool) return tool.OwnInventory.GetItemAt(0) end

-- Reading --------------------------------------------------------------------------------------------------------

test("reads each worn arm, its tools in mode order and the one in hand", function()
    local C = load_mod()
    local character, arm, welder = utility()
    local other = new_arm("securityarmprosthetic")
    character.wear(other, "right")
    character.hold(welder, "left")
    load_into(welder, new_item("weldingfueltank", 82))
    local arms = C.read(character)
    eq("two arms", #arms, 2)
    eq("left first", arms[1].id, arm.ID)
    eq("its side", arms[1].side, "left")
    eq("the other side", arms[2].side, "right")
    eq("six tools", #arms[1].tools, 6)
    for i, tool in ipairs(arms[1].tools) do
        eq("mode " .. i, tool.mode, i)
        eq("in hand " .. i, tool.held, i == 3)
    end
    eq("the tank", C.percent(arms[1].tools[3].loaded), 82)
    eq("no problems", #C.problems(arms[1]) + #C.problems(arms[2]), 0)
    eq("no character", #C.read(nil), 0)
    eq("no arms", #C.read(new_character()), 0)
end)

test("the battery: the tool in hand, else the flashlight; the flashlight in hand too", function()
    local C = load_mod()
    local character, _, _, flashlight = security()
    eq("empty: into the flashlight", C.read(character)[1].battery.id, flashlight.ID)
    local cell = load_into(flashlight, new_item("batterycell", 64))
    eq("in the stowed flashlight", C.read(character)[1].battery.loaded, cell)
    character.hold(flashlight, "right")
    eq("in the held flashlight", C.read(character)[1].battery.loaded, cell)
    local character2, _, baton2 = security()
    character2.hold(baton2, "right")
    eq("empty with the baton out: into the baton", C.read(character2)[1].battery.id, baton2.ID)
end)

test("two cells and a wrong tank are problems; the right tanks are not", function()
    local C = load_mod()
    local character, _, baton, flashlight = security()
    load_into(flashlight, new_item("batterycell", 64))
    load_into(baton, new_item("batterycell", 100))
    local found = C.problems(C.read(character)[1])
    eq("one", #found, 1)
    eq("two cells", found[1].kind, "cells")
    for tool, tanks in pairs({ utilityarm_weldingtool = { oxygentank = true, weldingfueltank = false, incendiumfueltank = false },
        utilityarm_plasmacutter = { oxygentank = false, weldingfueltank = true } }) do
        for tank, bad in pairs(tanks) do
            local wearer, arm = utility()
            load_into(arm.tool[tool], new_item(tank))
            eq(tank .. " in " .. tool, #C.problems(C.read(wearer)[1]), bad and 1 or 0)
        end
    end
end)

test("spares: the right tank only, not empty, on the body or in a bag, most charge first", function()
    local C = load_mod()
    local character = utility()
    local bag = character.bag(4, 8)
    local loose, in_bag = new_item("weldingfueltank", 40), new_item("weldingfueltank", 90)
    character.carry(loose)
    character.carry(new_item("oxygentank"))
    character.carry(new_item("weldingfueltank", 0))
    bag.place(in_bag, 0)
    local full1, full2 = new_item("weldingfueltank"), new_item("weldingfueltank")
    bag.place(full1, 1)
    bag.place(full2, 1)
    local suit = new_item("divingsuit")
    suit.OwnInventory = new_inventory(1, function() return true end)
    suit.OwnInventory.place(new_item("weldingfueltank"), 0)
    character.carry(suit)
    local spares = C.spares(character, C.read(character)[1].tools[3])
    eq("three", #spares, 3)
    eq("the stack first", spares[1].item, full1)
    eq("as one entry of two", spares[1].count, 2)
    eq("then 90%", spares[2].item, in_bag)
    eq("then 40%", spares[3].item, loose)
    eq("loose: no storage", spares[3].storage, nil)
    bag.Locked = true
    eq("a locked bag is left alone", #C.spares(character, C.read(character)[1].tools[3]), 1)
end)

test("the propulsion arm takes incendium only", function()
    local C = load_mod()
    local character, arm = new_character(), new_arm("prosthetic_propulsionarm")
    character.wear(arm, "left")
    character.carry(new_item("weldingfueltank"))
    character.carry(new_item("incendiumfueltank"))
    local spares = C.spares(character, C.read(character)[1].tools[1])
    eq("one", #spares, 1)
    eq("incendium", spares[1].item.kind, "incendiumfueltank")
end)

-- Moves -------------------------------------------------------------------------------------------------------------

test("swap: alone, from a stack, into an empty tool, out of a hand", function()
    local C = load_mod()
    local character, arm, welder, cutter = utility()
    local old, new = load_into(welder, new_item("weldingfueltank", 10)), new_item("weldingfueltank", 90)
    character.carry(new, 2)
    eq("alone", C.act(character, C.SWAP, arm.ID, welder.ID, new.ID), C.OK)
    eq("in", inside(welder), new)
    eq("the old one took its slot", character.Inventory.GetItemAt(2), old)
    local bag = character.bag(3, 8)
    local a, b = new_item("weldingfueltank"), new_item("weldingfueltank")
    bag.place(a, 0)
    bag.place(b, 0)
    eq("from a stack", C.act(character, C.SWAP, arm.ID, welder.ID, a.ID), C.OK)
    eq("in too", inside(welder), a)
    eq("the 90% one is kept", new.ParentInventory, character.Inventory)
    eq("its stack mate stays", bag.GetItemAt(0), b)
    local c, d = new_item("weldingfueltank"), new_item("weldingfueltank")
    bag.place(c, 1)
    bag.place(d, 1)
    eq("by any of the stack", C.act(character, C.SWAP, arm.ID, welder.ID, d.ID), C.OK)
    eq("one of them", inside(welder), c)
    local tank = new_item("oxygentank", 50)
    character.hold(tank, "right")
    eq("into the empty cutter", C.act(character, C.SWAP, arm.ID, cutter.ID, tank.ID), C.OK)
    eq("from the hand", inside(cutter), tank)
end)

test("a full inventory: a stack cannot be used, nothing is dropped and nothing moves", function()
    local C = load_mod()
    local character, arm, _, cutter = utility()
    local bag = character.bag(1, 8)
    local old = load_into(cutter, new_item("oxygentank", 10))
    local a = new_item("oxygentank")
    bag.place(a, 0)
    bag.place(new_item("oxygentank"), 0)
    character.fill()
    eq("swap", C.act(character, C.SWAP, arm.ID, cutter.ID, a.ID), C.NO_ROOM)
    eq("take out", C.act(character, C.TAKE, arm.ID, cutter.ID, old.ID), C.NO_ROOM)
    eq("still in", inside(cutter), old)
    eq("nothing dropped", world.dropped, nil)
end)

test("a storage slot that refuses the old tank is not swapped with: the game would drop it", function()
    local C = load_mod()
    local character, arm, _, cutter = utility()
    local bag = character.bag(1)
    local old, new = load_into(cutter, new_item("oxygentank", 10)), new_item("oxygentank", 90)
    bag.place(new, 0)
    bag.Container.CanBeContained = function(item) return item == new end
    eq("done the other way", C.act(character, C.SWAP, arm.ID, cutter.ID, new.ID), C.OK)
    eq("nothing dropped", world.dropped, nil)
    eq("the old one is on the body", old.ParentInventory, character.Inventory)
end)

test("a tool that refuses the spare gets its old tank back", function()
    local C = load_mod()
    local character, arm, welder = utility()
    local old, new = load_into(welder, new_item("weldingfueltank", 10)), new_item("weldingfueltank", 90)
    character.carry(new)
    world.refuse = function(item, inv) return item == new and inv == welder.OwnInventory end
    eq("refused", C.act(character, C.SWAP, arm.ID, welder.ID, new.ID), C.REFUSED)
    eq("the old one is back", inside(welder), old)
end)

test("take out goes to the body, else to the bag", function()
    local C = load_mod()
    local character, arm, welder = utility()
    local tank = load_into(welder, new_item("weldingfueltank", 10))
    eq("not what it holds any more", C.act(character, C.TAKE, arm.ID, welder.ID, tank.ID + 1), C.CHANGED)
    eq("body", C.act(character, C.TAKE, arm.ID, welder.ID, tank.ID), C.OK)
    eq("on the body", tank.ParentInventory, character.Inventory)
    load_into(welder, tank)
    character.fill()
    local bag = character.bag(2)
    eq("bag", C.act(character, C.TAKE, arm.ID, welder.ID, tank.ID), C.OK)
    eq("in the bag", tank.ParentInventory, bag)
end)

test("one battery again: the most charge stays, where the arm uses it", function()
    local C = load_mod()
    -- { cell in the flashlight, cell in the baton, baton in hand, which is kept, where }
    for name, case in pairs({
        ["the flashlight's"] = { 90, 10, false, "flashlight", "flashlight" },
        ["the stowed baton's moves to the flashlight"] = { 10, 90, false, "baton", "flashlight" },
        ["the held baton's stays"] = { 10, 90, true, "baton", "baton" },
        ["the flashlight's moves to the held baton"] = { 90, 10, true, "flashlight", "baton" },
    }) do
        local character, arm, baton, flashlight = security()
        local tools = { baton = baton, flashlight = flashlight }
        local cells = { flashlight = load_into(flashlight, new_item("batterycell", case[1])),
            baton = load_into(baton, new_item("batterycell", case[2])) }
        if case[3] then character.hold(baton, "right") end
        eq(name, C.act(character, C.TIDY, arm.ID, 0, 0), C.OK)
        eq(name .. ": in place", inside(tools[case[5]]), cells[case[4]])
        eq(name .. ": one cell", #C.read(character)[1].cells, 1)
        eq(name .. ": again does nothing", C.act(character, C.TIDY, arm.ID, 0, 0), C.CHANGED)
    end
    local character, arm, baton, flashlight = security()
    local big = load_into(baton, new_item("fulguriumbatterycell", 60, 200))
    load_into(flashlight, new_item("batterycell", 100))
    eq("fulgurium", C.act(character, C.TIDY, arm.ID, 0, 0), C.OK)
    eq("charge counts, not percent", inside(flashlight), big)
end)

test("after each battery move the arm's one cell is where the arm uses it", function()
    local C = load_mod()
    local character, arm, baton, flashlight = security()
    local first, second = load_into(flashlight, new_item("batterycell", 60)), load_into(baton, new_item("batterycell", 90))
    eq("take out the arm battery of two", C.act(character, C.TAKE, arm.ID, flashlight.ID, first.ID), C.OK)
    eq("the other took its place", inside(flashlight), second)
    eq("and powers the arm", ProstheticsPlus.Battery.of(arm), second)
    take_from(second)
    load_into(baton, second)
    eq("swap one in the wrong tool", C.act(character, C.SWAP, arm.ID, baton.ID, first.ID), C.OK)
    eq("the new one powers the arm", ProstheticsPlus.Battery.of(arm), first)
    take_from(first)
    load_into(baton, first)
    world.refuse = function(_, inv) return inv == flashlight.OwnInventory end
    eq("put back: refused", C.act(character, C.TIDY, arm.ID, 0, 0), C.REFUSED)
    eq("a swap that ends there says so", C.act(character, C.SWAP, arm.ID, baton.ID, second.ID), C.STRAY)
    load_into(flashlight, first)
    eq("a take out too", C.act(character, C.TAKE, arm.ID, flashlight.ID, first.ID), C.STRAY)
    load_into(flashlight, first)
    first.Condition = 1
    eq("keep the fullest too", C.act(character, C.TIDY, arm.ID, 0, 0), C.STRAY)
    world.refuse = nil
    load_into(flashlight, first)
    character.fill()
    eq("no room: nothing moves", C.act(character, C.TIDY, arm.ID, 0, 0), C.NO_ROOM)
    eq("still two", #C.read(character)[1].cells, 2)
end)

test("storage that runs on a battery is left alone, both ways", function()
    local C = load_mod()
    for _, kind in ipairs({ "cargoscooter", "artifacttransportcase" }) do
        local character, arm, _, flashlight = security()
        local old = load_into(flashlight, new_item("batterycell", 5))
        local powered = new_item(kind)
        powered.OwnInventory = new_inventory(2, function() return true end)
        local own = new_item("batterycell", 90)
        powered.OwnInventory.place(own, 0)
        character.carry(powered)
        eq(kind .. ": its cell is no spare", #C.spares(character, C.read(character)[1].battery), 0)
        eq(kind .. ": nor taken", C.act(character, C.SWAP, arm.ID, flashlight.ID, own.ID), C.CHANGED)
        character.fill()
        eq(kind .. ": nothing put in", C.act(character, C.TAKE, arm.ID, flashlight.ID, old.ID), C.NO_ROOM)
    end
end)

test("the flamer and the steam cannon take welding fuel; a lone spare trades places with the old one in a bag", function()
    local C = load_mod()
    for kind, tool in pairs({ flamerarmprosthetic = "flamerarm_flamer", steamcannonarmprosthetic = "steamcannonarm_cannon" }) do
        local character, arm = new_character(), new_arm(kind)
        character.wear(arm, "left")
        local bag = character.bag(1)
        local old, new = load_into(arm.tool[tool], new_item("weldingfueltank", 5)), new_item("incendiumfueltank")
        bag.place(new, 0)
        character.carry(new_item("oxygentank"))
        character.fill()
        eq(kind .. ": swapped", C.act(character, C.SWAP, arm.ID, arm.tool[tool].ID, new.ID), C.OK)
        eq(kind .. ": in", inside(arm.tool[tool]), new)
        eq(kind .. ": the old one is in the bag", bag.GetItemAt(0), old)
    end
end)

test("the new one is refused and the old one does not go back: it says the tool is empty", function()
    local C = load_mod()
    for _, how in ipairs({ "refused", "error" }) do
        local character, arm, welder = utility()
        local old, new = load_into(welder, new_item("weldingfueltank", 10)), new_item("weldingfueltank")
        character.bag(2, 8).place(new, 0)
        new.ParentInventory.place(new_item("weldingfueltank"), 0)
        world.refuse = function(item, inv)
            if inv ~= welder.OwnInventory then return false end
            if how == "error" and item == new then error("engine", 0) end
            return true
        end
        eq(how, C.act(character, C.SWAP, arm.ID, welder.ID, new.ID), C.EMPTIED)
        eq(how .. ": the old one is carried", old.ParentInventory, character.Inventory)
        load_into(welder, old)
        world.refuse = function(_, inv)
            if inv == welder.OwnInventory then error("engine", 0) end
            return false
        end
        eq(how .. ": both puts raise", C.act(character, C.SWAP, arm.ID, welder.ID, new.ID), C.EMPTIED)
        world.refuse = function(item)
            if item == new then error("engine", 0) end
            return false
        end
        load_into(welder, old)
        eq(how .. ": an error still puts it back", C.act(character, C.SWAP, arm.ID, welder.ID, new.ID), C.REFUSED)
        eq(how .. ": back", inside(welder), old)
    end
end)

test("a cell goes only where the arm's battery is", function()
    local C = load_mod()
    local character, arm, baton, flashlight = security()
    load_into(flashlight, new_item("batterycell", 10))
    local cell = new_item("batterycell", 90)
    character.carry(cell)
    eq("not a second one", C.act(character, C.SWAP, arm.ID, baton.ID, cell.ID), C.CHANGED)
    eq("the battery", C.act(character, C.SWAP, arm.ID, flashlight.ID, cell.ID), C.OK)
end)

test("refused: the dead, the stunned, no round, another's arm, a wrong tank, an unknown move, ammo", function()
    local C = load_mod()
    local character, arm, welder = utility()
    local tank, oxygen = new_item("weldingfueltank"), new_item("oxygentank")
    character.carry(tank)
    character.carry(oxygen)
    local function act(...) return C.act(character, C.SWAP, arm.ID, welder.ID, ...) end
    eq("a wrong tank", act(oxygen.ID), C.CHANGED)
    eq("an item nobody carries", act(9999), C.CHANGED)
    character.IsDead = true
    eq("dead", act(tank.ID), C.REFUSED)
    character.IsDead, character.CanInteract = false, false
    eq("stunned", act(tank.ID), C.REFUSED)
    character.CanInteract, Game.RoundStarted = true, false
    eq("no round", act(tank.ID), C.REFUSED)
    Game.RoundStarted = true
    eq("another's arm", C.act(new_character(), C.SWAP, arm.ID, welder.ID, tank.ID), C.REFUSED)
    eq("unknown move", C.act(character, 9, arm.ID, welder.ID, tank.ID), C.REFUSED)
    eq("a tool with nothing to load", C.act(character, C.TAKE, arm.ID, arm.tool.utilityarm_wrench.ID, tank.ID), C.CHANGED)
    eq("nothing moved", world.puts, 0)
    eq("and then it works", act(tank.ID), C.OK)
end)

-- Ammo ---------------------------------------------------------------------------------------------------------------------

local function diver()
    local character, arm = new_character(), new_arm("diverarmprosthetic")
    character.wear(arm, "left")
    Character.Controlled = character
    return character, arm, arm.tool.diverarm_harpoongun, arm.tool.diverarm_flarelauncher
end

-- `count` new items in one slot.
local function stack_in(inventory, i, kind, count)
    local out = {}
    for n = 1, count do
        out[n] = new_item(kind)
        inventory.place(out[n], i)
    end
    return out
end

-- "harpoon x6", or "empty".
local function held_in(inventory, i)
    local slot = inventory.slots[i]
    for _, item in ipairs(slot) do
        eq("one kind in a slot", item.kind, slot[1].kind)
        eq("knows where it is", item.ParentInventory, inventory)
    end
    return #slot == 0 and "empty" or slot[1].kind .. " x" .. #slot
end

test("ammo: into an empty slot, onto the same kind, and as much as fits", function()
    local C = load_mod()
    local character, arm, gun, launcher = diver()
    local first = stack_in(character.Inventory, 0, "harpoon", 4)
    eq("load", C.act(character, C.SWAP, arm.ID, gun.ID, first[1].ID, 0), C.OK)
    eq("all four", held_in(gun.OwnInventory, 0), "harpoon x4")
    local more = stack_in(character.Inventory, 1, "harpoon", 6)
    eq("more", C.act(character, C.SWAP, arm.ID, gun.ID, more[1].ID, 0), C.OK)
    eq("full", held_in(gun.OwnInventory, 0), "harpoon x6")
    eq("the rest stays", held_in(character.Inventory, 1), "harpoon x4")
    local flares = stack_in(character.Inventory, 2, "flare", 8)
    eq("the launcher's second slot", C.act(character, C.SWAP, arm.ID, launcher.ID, flares[1].ID, 1), C.OK)
    eq("there", held_in(launcher.OwnInventory, 1), "flare x8")
    eq("not in the first", held_in(launcher.OwnInventory, 0), "empty")
end)

test("ammo: another kind trades places, also with every slot full", function()
    local C = load_mod()
    local character, arm, gun = diver()
    stack_in(gun.OwnInventory, 0, "harpoon", 6)
    local new = stack_in(character.Inventory, 2, "alienharpoon", 3)
    character.fill()
    eq("swap", C.act(character, C.SWAP, arm.ID, gun.ID, new[1].ID, 0), C.OK)
    eq("in", held_in(gun.OwnInventory, 0), "alienharpoon x3")
    eq("out", held_in(character.Inventory, 2), "harpoon x6")
end)

test("ammo: a stack bigger than the slot fills it after the old one was put away", function()
    local C = load_mod()
    local character, arm, gun = diver()
    local bag = character.bandolier(1)
    stack_in(gun.OwnInventory, 0, "harpoon", 5)
    local new = stack_in(bag, 0, "alienharpoon", 20)
    eq("swap", C.act(character, C.SWAP, arm.ID, gun.ID, new[1].ID, 0), C.OK)
    eq("full", held_in(gun.OwnInventory, 0), "alienharpoon x6")
    eq("the rest stays", held_in(bag, 0), "alienharpoon x14")
    eq("the old one is carried", held_in(character.Inventory, 0), "harpoon x5")
end)

test("ammo: more of the same onto a full slot moves nothing; a worn or better one still trades places", function()
    local C, U = load_mod()
    local character, arm, gun = diver()
    stack_in(gun.OwnInventory, 0, "harpoon", 5)
    local more = stack_in(character.Inventory, 0, "harpoon", 3)
    eq("tops up", C.act(character, C.SWAP, arm.ID, gun.ID, more[1].ID, 0), C.OK)
    eq("full", C.act(character, C.SWAP, arm.ID, gun.ID, more[2].ID, 0), C.FULL)
    eq("still six", held_in(gun.OwnInventory, 0), "harpoon x6")
    eq("two left", held_in(character.Inventory, 0), "harpoon x2")
    press_key()
    click("Swap")
    click("Use")
    check("says so", shows("It is already full of these."), texts())
    U.close()
    for name, item in pairs({ worn = new_item("harpoon", 50), better = new_item("harpoon") }) do
        if name == "better" then item.Quality = 2 end
        character.carry(item, 3)
        local real = gun.OwnInventory.fits
        gun.OwnInventory.fits = function(new, i) return not (new == item and #gun.OwnInventory.slots[i] > 0) and real(new, i) end
        eq(name, C.act(character, C.SWAP, arm.ID, gun.ID, item.ID, 0), C.OK)
        eq(name .. " is in", inside(gun), item)
        gun.OwnInventory.fits = real
        C.act(character, C.TAKE, arm.ID, gun.ID, item.ID, 0)
        take_from(item)
        for i = 0, 4 do for _, old in ipairs(character.Inventory.GetItemsAt(i)) do take_from(old) end end
        stack_in(gun.OwnInventory, 0, "harpoon", 6)
    end
end)

test("ammo: one in the hand replaces a stack, and the stack in hand is used whole", function()
    local C = load_mod()
    local character, arm, _, launcher = diver()
    stack_in(launcher.OwnInventory, 0, "glowstick", 8)
    local flare = new_item("flare")
    character.hold(flare, "right")
    eq("a single one in the hand", C.act(character, C.SWAP, arm.ID, launcher.ID, flare.ID, 0), C.OK)
    eq("in", held_in(launcher.OwnInventory, 0), "flare x1")
    eq("the old ones are carried", held_in(character.Inventory, 0), "glowstick x8")
    for _, slot in ipairs({ 1, 10 }) do -- read before and after the hand
        local stack = stack_in(character.Inventory, slot, "alienflare", 8)
        character.equip(stack[1], "right")
        local spares, n = C.spares(character, C.read(character)[1].tools[5], 1), 0
        for _, spare in ipairs(spares) do if spare.item.kind == "alienflare" then n = n + spare.count end end
        eq("listed once, as eight", n, 8)
        eq("loaded whole", C.act(character, C.SWAP, arm.ID, launcher.ID, stack[1].ID, 1), C.OK)
        eq("eight", held_in(launcher.OwnInventory, 1), "alienflare x8")
        eq("the hand is empty", #character.Inventory.slots[5], 0)
        for _, item in ipairs(stack) do take_from(item) end
    end
end)

test("ammo: from a stack with one in the hand the full ones go in, not the held one alone", function()
    local cases = { -- loaded before, charge of the held one, result, loaded after
        { "glowstick", 1, 100, "OK", 8 }, { "flare", 8, 60, "FULL", 8 }, { "flare", 3, 60, "OK", 8 },
        { "flare", 0, 60, "OK", 7 }, { "glowstick", 8, 60, "OK", 7 }, { "glowstick", 1, 0, "OK", 7 }, { "glowstick", 1, 60, "OK", 7 },
        { "flare", 0, 60, "OK", 7, put_away = true },
    }
    for _, slot in ipairs({ 1, 10 }) do
        for n, case in ipairs(cases) do
            local C = load_mod()
            local character, arm, _, launcher = diver()
            stack_in(launcher.OwnInventory, 0, case[1], case[2])
            local held = new_item("flare", case[3])
            character.Inventory.place(held, slot) -- the lowest charge comes first (ItemSlot.Add)
            stack_in(character.Inventory, slot, "flare", 7)
            if not case.put_away then character.equip(held, "right") end
            local name = "slot " .. slot .. ", case " .. n
            eq(name, C.act(character, C.SWAP, arm.ID, launcher.ID, held.ID, 0), C[case[4]])
            eq(name .. ": loaded", held_in(launcher.OwnInventory, 0), "flare x" .. case[5])
            if case[3] < 100 then eq(name .. ": not the lit one", held.ParentInventory, character.Inventory) end
        end
    end
end)

test("ammo: a stack that changed its order is still that stack", function()
    local C = load_mod()
    local character, arm, gun = diver()
    local old = stack_in(gun.OwnInventory, 0, "harpoon", 6)
    stack_in(character.Inventory, 0, "harpoon", 3)
    character.fill()
    eq("no room", C.act(character, C.TAKE, arm.ID, gun.ID, old[1].ID, 0), C.NO_ROOM)
    check("another order", inside(gun) ~= old[1])
    take_from(character.Inventory.GetItemAt(1))
    eq("the same request", C.act(character, C.TAKE, arm.ID, gun.ID, old[1].ID, 0), C.OK)
    eq("out", held_in(gun.OwnInventory, 0), "empty")
    eq("and in again by any of them", C.act(character, C.SWAP, arm.ID, gun.ID, character.Inventory.GetItemsAt(1)[2].ID, 0), C.OK)
end)

test("ammo: a slot that refuses the old kind is not traded with", function()
    local C = load_mod()
    local character, arm, gun = diver()
    stack_in(gun.OwnInventory, 0, "harpoon", 1)
    local belt = character.bandolier(1)
    local new = stack_in(belt, 0, "alienharpoon", 2)
    local asked = false
    belt.Container.CanBeContained = function(item) return item.kind == "alienharpoon" end
    local real = gun.OwnInventory.TryPutItem
    gun.OwnInventory.TryPutItem = function(item, i, swapping, ...)
        asked = asked or swapping
        return real(item, i, swapping, ...)
    end
    eq("swap", C.act(character, C.SWAP, arm.ID, gun.ID, new[1].ID, 0), C.OK)
    eq("without the game's swap", asked, false)
    eq("in", held_in(gun.OwnInventory, 0), "alienharpoon x2")
    eq("the old one is on the body", held_in(character.Inventory, 0), "harpoon x1")
end)

test("ammo: a single old one is not traded for one of a big stack", function()
    local C = load_mod()
    local character, arm, gun = diver()
    stack_in(gun.OwnInventory, 0, "harpoon", 1)
    local many = stack_in(character.bandolier(3), 0, "alienharpoon", 20)
    eq("swap", C.act(character, C.SWAP, arm.ID, gun.ID, many[1].ID, 0), C.OK)
    eq("full", held_in(gun.OwnInventory, 0), "alienharpoon x6")
end)

test("ammo: with room for only a part of the old stack nothing moves", function()
    local C = load_mod()
    local character, arm, gun = diver()
    local old = stack_in(gun.OwnInventory, 0, "harpoon", 6)
    stack_in(character.Inventory, 0, "harpoon", 4)
    local bag = character.bandolier(1)
    local new = stack_in(bag, 0, "alienharpoon", 20)
    character.fill()
    eq("take out", C.act(character, C.TAKE, arm.ID, gun.ID, old[1].ID, 0), C.NO_ROOM)
    eq("all six in", held_in(gun.OwnInventory, 0), "harpoon x6")
    eq("swap", C.act(character, C.SWAP, arm.ID, gun.ID, new[1].ID, 0), C.NO_ROOM)
    eq("still all six", held_in(gun.OwnInventory, 0), "harpoon x6")
    eq("the carried ones too", held_in(character.Inventory, 0), "harpoon x4")
    eq("and the new ones", held_in(bag, 0), "alienharpoon x20")
    eq("no complaint in the console", #world.logs, 1)
end)

test("ammo: when the new stack is refused the old one goes back, or it says what happened", function()
    local C = load_mod()
    local character, arm, gun = diver()
    stack_in(gun.OwnInventory, 0, "harpoon", 6)
    local new = stack_in(character.Inventory, 0, "alienharpoon", 2)
    world.refuse = function(item, inv) return item.kind == "alienharpoon" and inv == gun.OwnInventory end
    eq("refused", C.act(character, C.SWAP, arm.ID, gun.ID, new[1].ID, 0), C.REFUSED)
    eq("back", held_in(gun.OwnInventory, 0), "harpoon x6")
    eq("nothing left outside", held_in(character.Inventory, 1), "empty")
    world.refuse = function(_, inv) return inv == gun.OwnInventory end
    eq("neither goes in", C.act(character, C.SWAP, arm.ID, gun.ID, new[1].ID, 0), C.EMPTIED)
    eq("the old one is carried", held_in(character.Inventory, 1), "harpoon x6")
    check("one line says so", world.logs[#world.logs]:find("did not go back into the diverarm_harpoongun", 1, true) ~= nil)
end)

test("ammo: an engine error halfway puts back what was taken out", function()
    local C = load_mod()
    local character, arm, gun = diver()
    local old = stack_in(gun.OwnInventory, 0, "harpoon", 6)
    local real, calls = character.TryPutItemInAnySlot, 0
    character.TryPutItemInAnySlot = function(item)
        calls = calls + 1
        if calls == 4 then error("disposed", 0) end
        return real(item)
    end
    eq("no room", C.act(character, C.TAKE, arm.ID, gun.ID, old[1].ID, 0), C.NO_ROOM)
    eq("all in", held_in(gun.OwnInventory, 0), "harpoon x6")
end)

test("ammo: take out moves one slot's stack; the stored gun and an unknown slot are left alone", function()
    local C = load_mod()
    local character, arm, gun, launcher = diver()
    local coil = new_item("harpooncoilrifle")
    gun.OwnInventory.place(coil, 1)
    stack_in(launcher.OwnInventory, 0, "flare", 8)
    local second = stack_in(launcher.OwnInventory, 1, "glowstick", 3)
    eq("not in that slot", C.act(character, C.TAKE, arm.ID, launcher.ID, second[1].ID, 0), C.CHANGED)
    eq("take out", C.act(character, C.TAKE, arm.ID, launcher.ID, second[1].ID, 1), C.OK)
    eq("that one", held_in(character.Inventory, 0), "glowstick x3")
    eq("not the other", held_in(launcher.OwnInventory, 0), "flare x8")
    eq("the gun slot", C.act(character, C.TAKE, arm.ID, gun.ID, coil.ID, 1), C.CHANGED)
    eq("no such slot", C.act(character, C.TAKE, arm.ID, launcher.ID, second[1].ID, 7), C.CHANGED)
    eq("an unknown move", C.act(character, 9, arm.ID, launcher.ID, second[1].ID, 0), C.REFUSED)
    eq("the gun is in", held_in(gun.OwnInventory, 1), "harpooncoilrifle x1")
end)

test("ammo: the spares are what the slot accepts, the bigger stack first, nothing burned out", function()
    local C = load_mod()
    local character, _, gun = diver()
    stack_in(character.Inventory, 0, "flare", 2)
    stack_in(character.Inventory, 1, "harpoon", 3)
    stack_in(character.Inventory, 2, "glowstick", 5)
    character.carry(new_item("flare", 40))
    character.carry(new_item("flare", 0))
    character.hold(new_item("harpooncoilrifle"), "right")
    local tools = C.read(character)[1].tools
    eq("the launcher", tools[5].identifier, "diverarm_flarelauncher")
    local got = {}
    for i, spare in ipairs(C.spares(character, tools[5], 1)) do got[i] = spare.item.kind .. " x" .. spare.count end
    eq("flares", table.concat(got, ", "), "glowstick x5, flare x2, flare x1")
    eq("harpoons only", #C.spares(character, tools[1], 0), 1)
    eq("the gun", tools[1].item, gun)
    eq("what it stores is no cell or tank", tools[1].loaded, nil)
end)

test("ammo in the window: a row for each flare slot, its own list, and the slot goes with the click", function()
    local _, U = load_mod()
    local character, _, _, launcher = diver()
    stack_in(launcher.OwnInventory, 0, "flare", 8)
    stack_in(character.Inventory, 0, "alienflare", 5)
    local burning = new_item("glowstick", 64)
    character.carry(burning)
    press_key()
    check("first", shows("|diverarm_flarelauncher, slot 1|flare x8|"), texts())
    check("second", shows("|diverarm_flarelauncher, slot 2|Empty|"), texts())
    click("Load", 3) -- the battery, the harpoons, the second flare slot
    check("its list", shows("alienflare x5 (Inventory)") and shows("glowstick 64% (Inventory)"), texts())
    eq("once", #buttons("Use"), 2)
    burning.ConditionPercentage = 63
    think()
    check("the charge moves along", shows("glowstick 63% (Inventory)"), texts())
    click("Swap")
    eq("the first slot's list instead", U.picking_slot, 0)
    eq("still one list", #buttons("Use"), 2)
    check("under that slot", shows("slot 1|flare x8|alienflare x5 (Inventory)"), texts())
    click("Swap")
    eq("closed by its own button", #buttons("Use"), 0)
    click("Load", 3)
    click("Use")
    eq("into the second slot", held_in(launcher.OwnInventory, 1), "alienflare x5")
    eq("the first is as it was", held_in(launcher.OwnInventory, 0), "flare x8")
    check("says so", shows("alienflare is now in the diverarm_flarelauncher, slot 2."), texts())
    click("Take out", 2)
    eq("out again", held_in(launcher.OwnInventory, 1), "empty")
    eq("no failure", #world.logs, 1)
end)

test("ammo over the network: the slot is in the message", function()
    local C, U = load_mod("client")
    local character, _, _, launcher = diver()
    stack_in(launcher.OwnInventory, 1, "flare", 2)
    press_key()
    world.sent = {}
    click("Take out")
    local asked = world.sent[1]
    eq("slot", asked.values[6], 1)
    eq("nothing moved here", held_in(launcher.OwnInventory, 1), "flare x2")
    U.close()
    world.sent = {}
    load_mod("server")
    world.receives[C.NET_DO](asked, { Character = character, Connection = "owner" })
    eq("done", world.sent[1].values[2], C.OK)
    eq("out", held_in(launcher.OwnInventory, 1), "empty")
end)

-- Multiplayer ----------------------------------------------------------------------------------------------------------

test("a client asks and moves nothing; the server does it for the sender's own character and answers", function()
    local C = load_mod("client")
    local character, arm, welder = utility()
    local tank = new_item("weldingfueltank")
    character.carry(tank)
    C.asked = 41
    eq("an answer will come", C.request(character, C.SWAP, arm.ID, welder.ID, tank.ID), nil)
    eq("nothing moved here", inside(welder), nil)
    local asked = world.sent[1]
    eq("the message", asked.name, C.NET_DO)
    C.request(character, C.TIDY, arm.ID)
    eq("no tool, no item: zeros", world.sent[2].values[4] + world.sent[2].values[5], 0)
    eq("numbered", world.sent[2].values[1], asked.values[1] + 1)
    world.sent = {}
    local S = load_mod("server")
    local thief = { Character = new_character(), Connection = "thief" }
    world.receives[S.NET_DO](asked, thief)
    eq("not another's arm", world.sent[1].values[2], S.REFUSED)
    eq("with the request's number", world.sent[1].values[1], asked.values[1])
    eq("still nothing", inside(welder), nil)
    asked.at = 0
    world.receives[S.NET_DO](asked, { Character = character, Connection = "owner" })
    eq("done", world.sent[2].values[2], S.OK)
    eq("to the sender", world.sent[2].to, "owner")
    eq("it is in", inside(welder), tank)
end)

test("bad messages and a sender without a character turn nothing off", function()
    local S = load_mod("server")
    world.receives[S.NET_DO](message(), { Connection = "x" })
    eq("unreadable: no answer", #world.sent, 0)
    local asked = message()
    for _ = 1, 6 do asked.WriteUInt16(1) end
    world.receives[S.NET_DO](asked, { Connection = "x" })
    eq("no character: refused", world.sent[1].values[2], S.REFUSED)
    asked.at = 0
    local broken = setmetatable({}, { __index = function() error("disposed") end })
    world.receives[S.NET_DO](asked, { Character = broken, Connection = "x" })
    eq("an engine error: refused", world.sent[2].values[2], S.REFUSED)
    eq("no window on a server", world.hooks["think/ProstheticsPlus.armCheckThink"], nil)
end)

-- The window --------------------------------------------------------------------------------------------------------------

test("the key opens it with every tool, a swap by clicks, and the key closes it", function()
    load_mod()
    local character, _, welder = utility()
    local old = load_into(welder, new_item("weldingfueltank", 10))
    local new = new_item("weldingfueltank", 90)
    character.carry(new)
    press_key()
    check("open", ProstheticsPlus.ArmCheckUI.frame ~= nil)
    for _, text in ipairs({ "Left arm: utilityarmprosthetic (Normal)", "Arm battery", "Welding Tool", "Plasma Cutter",
        "utilityarm_crowbar", "Nothing to load", "Uses the arm battery", "10%", "Empty" }) do
        check("shows " .. text, shows(text), texts())
    end
    check("no spares yet", #buttons("Use") == 0)
    click("Swap")
    check("lists the spare", shows("weldingfueltank (Inventory)"), texts())
    click("Use")
    eq("swapped", inside(welder), new)
    eq("the old one is carried", old.ParentInventory, character.Inventory)
    check("says so", shows("weldingfueltank is now in the Welding Tool."), texts())
    check("the list is closed", #buttons("Use") == 0)
    click("Take out")
    eq("taken out", inside(welder), nil)
    press_key()
    eq("closed", ProstheticsPlus.ArmCheckUI.frame, nil)
    eq("off the screen", #GUI.Screen.Selected.Frame.children, 0)
    eq("no failure", #world.logs, 1)
end)

test("Alt + an arm's key opens and closes it, marks that arm and takes the press", function()
    local _, U = load_mod()
    local character, arm = utility()
    local other = new_arm("securityarmprosthetic")
    character.wear(other, "right")
    eq("without Alt the key is the arm's", world.arm_key(other), false)
    think()
    eq("closed", U.frame, nil)
    world.alt = true
    eq("taken", world.arm_key(other), true)
    eq("not inside the key's own call", U.frame, nil)
    think(0.01)
    check("open", U.frame ~= nil)
    eq("that arm", U.marked, other.ID)
    for _ = 1, 3 do
        eq("the same turn of a mouse wheel: taken", world.arm_key(other), true)
        think(0.01)
    end
    check("still open", U.frame ~= nil)
    think(0.4)
    eq("taken again", world.arm_key(arm), true)
    think(0.01)
    eq("closed again", U.frame, nil)
    think(0.4)
    world.alt_box = false
    eq("box unticked: the arm's key", world.arm_key(arm), false)
    world.alt_box = true
    U.enabled = false
    eq("window off: the arm's key", world.arm_key(arm), false)
end)

test("no spare says so; a full inventory says so", function()
    load_mod()
    local character, _, welder = utility()
    load_into(welder, new_item("weldingfueltank", 10))
    character.fill()
    press_key()
    click("Swap")
    check("nothing fits", shows("Nothing you carry fits."))
    click("Take out")
    check("no room", shows("No room"), texts())
end)

test("the banners and their buttons", function()
    load_mod()
    local _, _, baton, flashlight = security()
    local low = load_into(flashlight, new_item("batterycell", 64))
    load_into(baton, new_item("batterycell", 100))
    press_key()
    check("two batteries", shows("2 batteries in one arm: 64% in the armflashlight and 100% in the securityarm_stunbaton"), texts())
    low.ConditionPercentage = 63
    think()
    check("the baton's row shows its cell", shows("securityarm_stunbaton|batterycell|100%"), texts())
    check("the banner follows the charge", shows("one arm: 63% in the armflashlight"), texts())
    click("Keep the fullest")
    check("gone", not shows("2 batteries"))
    eq("kept", inside(flashlight).ConditionPercentage, 100)
    ProstheticsPlus.ArmCheckUI.close()
    local other, _, welder = utility()
    load_into(welder, new_item("oxygentank"))
    other.carry(new_item("weldingfueltank"))
    press_key()
    check("wrong tank", shows("the wrong tank: it explodes when used"), texts())
    click("Swap tank")
    eq("the right one is offered", #buttons("Use"), 1)
end)

test("charges change in place; the rows are built again only when something else does", function()
    local _, U = load_mod()
    local _, _, welder = utility()
    local tank = load_into(welder, new_item("weldingfueltank", 80))
    press_key()
    local frame = U.frame
    tank.ConditionPercentage = 15
    think()
    check("the charge", shows("15%") and not shows("80%"), texts())
    eq("same window", U.frame, frame)
    welder.OwnInventory.slots[0] = {}
    world.held = true
    think()
    eq("not while the mouse is down", U.frame, frame)
    world.held = false
    think()
    check("built again", U.frame ~= frame and U.frame ~= nil)
    eq("one window on screen", #GUI.Screen.Selected.Frame.children, 1)
end)

test("it closes for Escape, no arms, death, another character and round end; not in a menu or while typing", function()
    local _, U = load_mod()
    local character, arm = utility()
    local ptable = {}
    press_key()
    world.patches["ProstheticsPlus.armCheckEscape"](nil, ptable)
    eq("no Escape: the game's", ptable.PreventExecution, nil)
    world.hit = "Escape"
    world.patches["ProstheticsPlus.armCheckEscape"](nil, ptable)
    eq("Escape closes it", U.frame, nil)
    eq("in place of the menu", ptable.PreventExecution, true)
    ptable = {}
    world.patches["ProstheticsPlus.armCheckEscape"](nil, ptable)
    eq("closed: the game's again", ptable.PreventExecution, nil)
    world.hit = nil
    for name, change in pairs({
        ["no arms"] = function() take_from(arm) end, dead = function() character.IsDead = true end,
        ["another character"] = function()
            Character.Controlled = new_character()
            Character.Controlled.wear(new_arm("securityarmprosthetic"), "left")
        end,
        ["no character"] = function() Character.Controlled = nil end,
        ["round end"] = function() world.hooks["roundEnd/ProstheticsPlus.armCheckRoundEnd"]() end,
    }) do
        U.close()
        character.IsDead, Character.Controlled = false, character
        character.wear(arm, "left")
        press_key()
        check(name .. ": open first", U.frame ~= nil)
        change()
        think()
        eq(name, U.frame, nil)
        eq(name .. ": off the screen", #GUI.Screen.Selected.Frame.children, 0)
    end
    character.IsDead, Character.Controlled = false, character
    if arm.ParentInventory == nil then character.wear(arm, "left") end
    for name, set in pairs({
        typing = function(on) GUI.GUI.KeyboardDispatcher.Subscriber = on and {} or nil end,
        paused = function(on) Game.Paused = on end,
        ["pause menu"] = function(on) GUI.GUI.PauseMenuOpen = on end,
        ["settings menu"] = function(on) GUI.GUI.SettingsMenuOpen = on end,
    }) do
        set(true)
        press_key()
        eq(name .. ": the key does nothing", U.frame, nil)
        set(false)
    end
    world.commands.pp_armcheck()
    check("the command opens it", U.frame ~= nil)
    world.patches["ProstheticsPlus.armCheckDraw"]()
    eq("drawn", world.drawn, U.frame)
end)

test("a client that cannot hear the answer asks for nothing", function()
    local receive = Networking.Receive
    Networking.Receive = function() error("no such thing", 0) end
    local C = load_mod("client")
    Networking.Receive = receive
    local character, arm, welder = utility()
    local tank = load_into(welder, new_item("weldingfueltank"))
    eq("refused here", C.request(character, C.TAKE, arm.ID, welder.ID, tank.ID), C.REFUSED)
    eq("nothing sent", #world.sent, 0)
end)

test("request numbers go round", function()
    local C = load_mod("client")
    local character, arm = utility()
    C.asked = 65534
    C.request(character, C.TIDY, arm.ID)
    C.request(character, C.TIDY, arm.ID)
    eq("the last", world.sent[1].values[1], 65535)
    eq("then one", world.sent[2].values[1], 1)
    C.asked = 0
end)

test("without the shared battery each tool keeps its own cell: no complaint and no move of it", function()
    world.shared = false
    local C = load_mod()
    local character, arm, baton, flashlight = security()
    local first, own = load_into(flashlight, new_item("batterycell", 60)), load_into(baton, new_item("batterycell", 90))
    for _ = 1, 3 do think(1.1) end
    eq("two are fine", #world.said, 0)
    press_key()
    check("both are shown", shows("60%") and shows("90%"), texts())
    check("the baton does not claim to share", not shows("securityarm_stunbaton|Uses the arm battery"), texts())
    own.ConditionPercentage = 85
    think()
    check("its charge follows", shows("85%"), texts())
    eq("nothing to tidy", C.act(character, C.TIDY, arm.ID, 0, 0), C.REFUSED)
    eq("take out the flashlight's", C.act(character, C.TAKE, arm.ID, flashlight.ID, first.ID), C.OK)
    eq("the baton keeps its own", inside(baton), own)
    think()
    check("the empty flashlight says so", shows("armflashlight|Empty"), texts())
    eq("one in the baton is fine", #C.problems(C.read(character)[1]), 0)
end)

test("a client asks once a round if the server shares the battery, and complains only if it does", function()
    local C, U = load_mod("client")
    local _, _, baton, flashlight = security()
    load_into(baton, new_item("batterycell"))
    local function look() for _ = 1, 3 do think(1.1) end end
    look()
    press_key()
    eq("one question", #world.sent, 1)
    eq("which", world.sent[1].values[2], C.ASK)
    eq("no answer, as without LuaCs there: no message", #world.said, 0)
    check("no banner", not shows("which uses it now"), texts())
    local question = world.sent[1]
    for _, case in ipairs({ { false, C.REFUSED, 0 }, { true, C.OK, 1 } }) do
        world.shared = case[1]
        local client_mod, client_character = ProstheticsPlus, Character.Controlled
        local S = load_mod("server")
        question.at = 0
        world.receives[S.NET_DO](question, { Connection = "x" })
        eq("the server says", world.sent[#world.sent].values[2], case[2])
        ProstheticsPlus, Character.Controlled = client_mod, client_character
        world.receives[C.NET_DONE](world.sent[#world.sent])
        eq("the client knows", C.shared(), case[1])
        U.update(1.1)
        U.update(1.1)
        eq("said", #world.said, case[3])
    end
    check("the banner", shows("which uses it now"), texts())
    load_into(flashlight, new_item("batterycell"))
    U.update(1.1)
    U.update(1.1)
    eq("two cells too", #world.said, 2)
    world.sent = {}
    U.reset()
    U.update(0.1)
    U.update(0.1)
    eq("asked again next round", #world.sent, 1)
end)

test("a request that cannot be sent is refused, and one line says why", function()
    local C = load_mod("client")
    local character, arm, welder = utility()
    Networking.Send = function() error("offline", 0) end
    eq("refused", C.request(character, C.TAKE, arm.ID, welder.ID, 1), C.REFUSED)
    eq("again", C.request(character, C.TAKE, arm.ID, welder.ID, 1), C.REFUSED)
    check("why", world.logs[#world.logs]:find("arm check: offline", 1, true) ~= nil)
    eq("once", #world.logs, 2)
end)

test("two arms: two columns, their quality, the tool in hand and a warning each", function()
    local _, U = load_mod()
    local character, arm, welder = utility()
    local other = new_arm("securityarmprosthetic")
    other.Quality = 3
    character.wear(other, "right")
    character.hold(welder, "left")
    load_into(welder, new_item("oxygentank"))
    load_into(other.tool.securityarm_stunbaton, new_item("batterycell"))
    load_into(other.tool.armflashlight, new_item("batterycell"))
    press_key()
    for _, text in ipairs({ "Left arm: utilityarmprosthetic (Normal)", "Right arm: securityarmprosthetic (Masterwork)",
        "Welding Tool  (in hand)", "2 batteries", "the wrong tank" }) do
        check("shows " .. text, shows(text), texts())
    end
    eq("two lists", (U.lists[arm.ID] and 1 or 0) + (U.lists[other.ID] and 1 or 0), 2)
    think(1.1)
    think(1.1)
    eq("both said", #world.said, 2)
    click("Swap")
    check("the list is open", U.picking == welder.ID)
    take_from(welder)
    think()
    eq("the tool is gone: the list closes", U.picking, nil)
end)

-- The color a whole text was made with, as "r,g,b".
local function color_of(text)
    local found = nil
    each(ProstheticsPlus.ArmCheckUI.frame, function(node)
        if node.kind == "TextBlock" and node.Text == text then
            found = node.color.R .. "," .. node.color.G .. "," .. node.color.B
        end
    end)
    return found
end

test("an arm's name has its quality's color, and the pressed arm's side is green", function()
    local _, U = load_mod()
    local character, arm = utility()
    local other = new_arm("securityarmprosthetic")
    character.wear(other, "right")
    for level, color in pairs({ [0] = "255,255,255", "144,238,144", "173,216,230", "147,112,219", [7] = "255,255,255" }) do
        arm.Quality = level
        U.open(other.ID)
        eq("level " .. level, color_of("Left arm: utilityarmprosthetic (" .. (U.QUALITY[level + 1] or "") .. ")"), color)
    end
    eq("not the arm pressed", world.rich["Left arm:"], "220,225,215")
    eq("the arm pressed", world.rich["Right arm:"], "111,208,140")
    world.no_rich = true
    U.open(other.ID)
    eq("without rich text", color_of("Right arm: securityarmprosthetic (Normal)"), "255,255,255")
    eq("still on", U.enabled, true)
end)

test("the battery's row names the tool it is in beside the title, so the cell's own name has its line", function()
    load_mod()
    local _, _, _, flashlight = security()
    press_key()
    check("none: no tool named", shows("|Arm battery|Empty|"), texts())
    load_into(flashlight, new_item("batterycell", 64))
    think()
    check("one", shows("|Arm battery (armflashlight)|batterycell|64%|"), texts())
end)

test("without an arm the key says so", function()
    local _, U = load_mod()
    Character.Controlled = new_character()
    press_key()
    eq("closed", U.frame, nil)
    eq("one line", world.said[1], U.NOTHING)
end)

test("a client's window waits for the answer, or says none came", function()
    local C, U = load_mod("client")
    local _, _, welder = utility()
    load_into(welder, new_item("weldingfueltank", 10))
    press_key()
    eq("only the question about the battery so far", world.sent[1].values[2], C.ASK)
    world.sent = {}
    click("Take out")
    check("asking", shows("Asking the server"), texts())
    eq("buttons off meanwhile", buttons("Take out")[1].Enabled, false)
    local function answer(asked, result)
        local reply = message()
        reply.WriteUInt16(asked.values[1])
        reply.WriteUInt16(result)
        world.receives[C.NET_DONE](reply)
        think()
    end
    answer(world.sent[1], C.NO_ROOM)
    check("the answer", shows("No room"), texts())
    click("Take out")
    think(3.1)
    check("none came", shows("No answer from the server"), texts())
    eq("buttons on again", buttons("Take out")[1].Enabled, true)
    answer(world.sent[2], C.OK)
    check("a late answer changes nothing", shows("No answer from the server"))
    click("Take out")
    answer(world.sent[2], C.OK)
    check("nor does it answer the next request", shows("Asking the server"), texts())
    U.close()
    press_key()
    click("Take out")
    answer(world.sent[3], C.OK)
    check("also after closing and opening", shows("Asking the server"), texts())
    answer(world.sent[4], C.OK)
    check("its own answer does", shows("weldingfueltank taken out of the Welding Tool."), texts())
    world.receives[C.NET_DONE](message())
    eq("on after an unreadable answer", U.enabled, true)
end)

test("warnings: on the second look, once, again after it came back, and not when unticked", function()
    load_mod()
    local _, _, baton, flashlight = security()
    load_into(flashlight, new_item("batterycell", 64))
    local cell = load_into(baton, new_item("batterycell", 100))
    think(1.1)
    eq("not at once", #world.said, 0)
    think(1.1)
    eq("said", #world.said, 1)
    check("what and where", world.said[1]:find("Right arm: 2 batteries in one arm", 1, true) == 1, world.said[1])
    for _ = 1, 3 do think(1.1) end
    eq("once", #world.said, 1)
    take_from(cell)
    think(1.1)
    load_into(baton, cell)
    think(1.1)
    think(1.1)
    eq("again", #world.said, 2)
    take_from(cell)
    think(1.1)
    load_into(baton, cell)
    world.warnings = false
    for _ = 1, 3 do think(1.1) end
    eq("unticked", #world.said, 2)
end)

test("changing to another character and back does not say it again; the window can be opened for each", function()
    load_mod()
    local first, _, welder = utility()
    load_into(welder, new_item("oxygentank"))
    think(1.1)
    think(1.1)
    eq("said", #world.said, 1)
    local second = utility()
    for _ = 1, 3 do think(1.1) end
    eq("nothing wrong with the second", #world.said, 1)
    Character.Controlled = nil
    think(1.1)
    Character.Controlled = first
    for _ = 1, 3 do think(1.1) end
    eq("not again", #world.said, 1)
    Character.Controlled = second
    press_key()
    check("open", ProstheticsPlus.ArmCheckUI.frame ~= nil)
end)

test("one battery in a tool that does not use it: said, and one click puts it back", function()
    local C = load_mod()
    local character, arm, baton, flashlight = security()
    local cell = load_into(baton, new_item("batterycell", 80))
    eq("it powers nothing", ProstheticsPlus.Battery.of(arm), nil)
    eq("a problem", C.problems(C.read(character)[1])[1].kind, "stray")
    press_key()
    check("the banner", shows("The arm's battery is in the securityarm_stunbaton, not in the armflashlight, which uses it now."), texts())
    click("Put it back")
    eq("back", inside(flashlight), cell)
    eq("it powers the arm", ProstheticsPlus.Battery.of(arm), cell)
    check("the banner is gone", not shows("which uses it now"), texts())
end)

test("a widget that fails turns the window off with one line, and leaves the moves", function()
    local C, U = load_mod()
    local character, arm, welder = utility()
    local tank = load_into(welder, new_item("weldingfueltank"))
    world.gui_fails = true
    press_key()
    press_key()
    eq("off", U.enabled, false)
    eq("no window", U.frame, nil)
    eq("two lines: on, off", #world.logs, 2)
    check("why", world.logs[2]:find("arm check window off: ", 1, true) ~= nil)
    eq("a move still works", C.act(character, C.TAKE, arm.ID, welder.ID, tank.ID), C.OK)
end)

test("other ammo, a stored gun and a mounted weapon are listed and have no buttons", function()
    load_mod()
    local character, arm = new_character(), new_arm("diverarmprosthetic")
    character.wear(arm, "left")
    Character.Controlled = character
    for _ = 1, 3 do arm.tool.diverarm_harpoongun.OwnInventory.place(new_item("harpoon"), 0) end
    arm.OwnInventory.place(new_item("revolver"), 5)
    press_key()
    check("the stack", shows("harpoon x3"), texts())
    check("the weapon", shows("revolver"), texts())
    eq("Load: the battery and both flare slots", #buttons("Load"), 3)
    eq("Take out: the harpoons", #buttons("Take out"), 1)
    arm.tool.diverarm_harpoongun.OwnInventory.place(new_item("harpooncoilrifle"), 1)
    think()
    check("the stored gun's own row", shows("|harpooncoilrifle|Stored in the diverarm_harpoongun|"), texts())
    eq("without a button", #buttons("Take out"), 1)
end)

for _, t in ipairs(tests) do
    current = t.name
    reset_world()
    local ok, err = xpcall(t.fn, debug.traceback)
    print = real_print
    if not ok then
        failed = failed + 1
        real_print("ERROR [" .. current .. "] " .. tostring(err))
    end
end

return passed, failed

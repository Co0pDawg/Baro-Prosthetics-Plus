-- Prosthetics Plus arm check window: one window for what is in each worn arm, with Swap, Take out and the warnings.
-- Loaded by Lua/Autorun/init.lua after Lua/armcheck.lua, which reads the arms and moves the items, and Lua/settings.lua
-- (the key and the warnings' box); its state is ProstheticsPlus.ArmCheckUI. Client only. Not run in game.
--
--   * Opens and closes with Alt + an arm's mode key (on_arm_key, through the tool wheel's key handlers; its box on the
--     Mod Settings page turns that off), the key from that page (F9 at first) or the console command pp_armcheck; closes
--     too with its X, with Escape, when the arms come off, when the character dies or changes and at round end.
--   * Escape: a Before patch on GUI.TogglePauseMenu(), the one call the game makes for an Escape nothing else took
--     (GameMain.cs:929), closes the window in place of opening the pause menu.
--   * Drawn from an After patch on GameScreen.AddToGUIUpdateList. The frame takes the mouse, so a click on it is no
--     shot (Character.IsMouseOnUI, client Character.cs:227).
--   * Looked at again every U.REFRESH seconds. The rows are built again only when something other than a charge changed
--     (U.signature) and never while the mouse button is down, so a click is not lost; charges are written in place.
--     A click only marks what to do; the think does it, so no button is removed inside its own click.
--   * Warnings: while the box is ticked, two cells in one arm, a cell in another tool than the one using it or the
--     wrong tank in a tool are said once on screen, when seen on two looks in a row (U.WARN_EVERY apart), so a cell on
--     its way between tools says nothing. Kept per character, so changing to another and back does not say it again.
-- A failure logs "arm check window off: <error>" once, closes the window and turns it off for the session.

local UAP = ProstheticsPlus
local C = UAP.ArmCheck
local U = UAP.ArmCheckUI or {}
UAP.ArmCheckUI = U

U.HOOK = "ProstheticsPlus.armCheckThink"
U.HANDLER = "ProstheticsPlus.armCheck"
U.KEY_WAIT = 0.3 -- seconds until Alt + the arm key counts again: a mouse wheel key hits many times in one turn
U.COMMAND = "pp_armcheck"
U.REFRESH = 0.25
U.WARN_EVERY = 1.0
U.ANSWER_TIME = 3.0
U.QUALITY = { "Normal", "Good", "Excellent", "Masterwork" }
-- The colors the game writes item names in (Content/UI/style.xml, ItemQualityColor*).
U.QUALITY_COLORS = { { 255, 255, 255 }, { 144, 238, 144 }, { 173, 216, 230 }, { 147, 112, 219 } }
U.WIDTH = { 0.34, 0.56 } -- of the screen, with one arm and with two
U.HEIGHT = 0.62
-- Row heights, of the list's height.
U.ROW, U.LINE, U.BANNER = 0.115, 0.075, 0.17
U.NOTHING = "Not wearing a prosthetic arm of this mod."

local RESULT_TEXT = {
    [C.NO_ROOM] = "No room: free a slot in your inventory or bag first.",
    [C.CHANGED] = "That changed in the meantime. Try again.",
    [C.REFUSED] = "That can't be moved right now.",
    [C.EMPTIED] = "That didn't fit. What was loaded is in your inventory or bag: check the tool.",
    [C.FULL] = "It is already full of these.",
    [C.STRAY] = "Done, but the arm's battery is still in a tool that doesn't use it.",
}
local NO_ANSWER = "No answer from the server, which needs Lua For Barotrauma and this version of the mod. "
    .. "Check the arm before trying again: it may have moved."
local RIGHT_TANK = { weldingtoolfuel = "welding fuel tank", oxygensource = "oxygen tank" }

-- Texts --------------------------------------------------------------------------------------------------

local function name_of(item)
    return tostring(item.Name)
end

-- A tool's name as the tool wheel has it (Texts/English.xml, armwheel.<arm>.mode<n>), else the item's.
local function tool_name(arm, tool)
    if tool.mode ~= nil then
        local ok, value = pcall(function()
            return TextManager.Get("armwheel." .. arm.identifier .. ".mode" .. tool.mode).Value
        end)
        if ok and type(value) == "string" and value ~= "" then return value end
    end
    return name_of(tool.item)
end

local function side_name(arm)
    return arm.side == "left" and "Left arm" or "Right arm"
end

-- "64% in the Flashlight and 100% in the Stun Baton".
local function cells_text(arm)
    local parts = {}
    for i, tool in ipairs(arm.cells) do
        parts[i] = C.percent(tool.loaded) .. "% in the " .. tool_name(arm, tool)
    end
    return table.concat(parts, " and ")
end

function U.problem_text(arm, problem)
    if problem.kind == "cells" then
        return #arm.cells .. " batteries in one arm: " .. cells_text(arm) .. ". It should hold one."
    end
    if problem.kind == "stray" then
        return "The arm's battery is in the " .. tool_name(arm, problem.tool) .. ", not in the "
            .. tool_name(arm, arm.home) .. ", which uses it now."
    end
    return "The " .. tool_name(arm, problem.tool) .. " holds a " .. name_of(problem.tool.loaded)
        .. ", the wrong tank: it explodes when used."
end

-- The window's state ---------------------------------------------------------------------------------------

local function reset_window()
    U.frame, U.status, U.lists = nil, nil, {}
    U.shown = nil      -- the signature the rows were built for
    U.updaters = {}    -- write the charges into the rows
    U.picking = nil    -- the ID of the tool whose spares are listed
    U.picking_slot = nil -- and its ammo slot, nil for a tank or a cell
    U.todo = nil       -- the move clicked, done at the next think
    U.waiting = nil    -- { text, left, number }: a request the server has not answered
    U.message = ""
    U.wearer = nil
    U.marked = nil     -- the ID of the arm whose key opened the window
    U.timer = 0
end

function U.close()
    local frame = U.frame
    reset_window()
    if frame == nil then return end
    pcall(function()
        if frame.Parent ~= nil then frame.Parent.RemoveChild(frame) end
    end)
end

function U.reset()
    U.close()
    C.new_round()
    U.arm_key = nil    -- the arm whose key was pressed with Alt, until the next think
    U.key_wait = 0
    U.warn_timer = 0
    U.warned = {}      -- character ID -> problem key -> 1 seen once, 2 said
end

function U.fail(err)
    if U.enabled == false then return end
    U.enabled = false
    U.close()
    UAP.Log("arm check window off: " .. tostring(err))
end

-- The player's own living character, or nil.
local function own_character()
    local character = Character.Controlled
    if character == nil or character.IsDead == true or character.Removed == true then return nil end
    return character
end

local function set_message(text)
    U.message = text
    if U.status ~= nil then U.status.Text = text end
end

-- Building ---------------------------------------------------------------------------------------------------

local function rect(width, height, parent, anchor)
    if anchor == nil then return GUI.RectTransform(Vector2(width, height), parent.RectTransform) end
    return GUI.RectTransform(Vector2(width, height), parent.RectTransform, anchor)
end

local function colors()
    return {
        text = Color(220, 225, 215, 255), dim = Color(150, 160, 155, 255), bad = Color(235, 105, 95, 255),
        good = Color(111, 208, 140, 255), low = Color(240, 179, 67, 255), back = Color(20, 28, 28, 255),
        banner = Color(95, 65, 20, 200), red = Color(100, 30, 28, 200),
    }
end

local function label(parent, width, height, text, color, font, wrap)
    local block = GUI.TextBlock(rect(width, height, parent), text, color, font or GUI.Style.SmallFont,
        GUI.Alignment.CenterLeft, wrap == true)
    block.CanBeFocused = false
    if wrap ~= true then block.OverflowClip = true end
    return block
end

local function row(parent, width, height, background)
    local frame = GUI.Frame(rect(width, height, parent), nil, background or Color(0, 0, 0, 0))
    frame.CanBeFocused = false
    local layout = GUI.LayoutGroup(rect(0.98, 0.96, frame, GUI.Anchor.Center), true, GUI.Anchor.CenterLeft)
    layout.Stretch = true
    layout.RelativeSpacing = 0.015
    return layout
end

-- A button; `click` runs at the next think. Off while a request waits for the server.
local function button(parent, width, height, text, click)
    local made = GUI.Button(rect(width, height, parent), text, GUI.Alignment.Center, "GUIButtonSmall")
    made.Enabled = U.waiting == nil
    made.OnClicked = function()
        U.todo = click
        return true
    end
    return made
end

local function icon(parent, item)
    local holder = GUI.Frame(rect(0.09, 1, parent), nil, Color(0, 0, 0, 0))
    holder.CanBeFocused = false
    pcall(function() -- a row without its picture is still a row
        local prefab = item.Prefab
        local image = GUI.Image(rect(1, 0.9, holder, GUI.Anchor.Center), prefab.InventoryIcon or prefab.Sprite, true)
        image.CanBeFocused = false
    end)
end

-- A tank's or cell's name, bar and charge; the bar and the charge are kept up to date.
local function charge(parent, item, palette, text, color)
    label(parent, 0.6, 1, text, color)
    local back = GUI.Frame(rect(0.2, 0.35, parent), nil, palette.back)
    back.CanBeFocused = false
    local bar = GUI.Frame(rect(1, 1, back, GUI.Anchor.CenterLeft), nil, palette.good)
    bar.CanBeFocused = false
    local number = label(parent, 0.2, 1, "", palette.text)
    local last = nil
    local function update()
        local percent = C.percent(item)
        if percent == last then return end
        last = percent
        number.Text = percent .. "%"
        bar.RectTransform.RelativeSize = Vector2(math.max(0, math.min(1, percent / 100)), 1)
        bar.Color = percent >= 50 and palette.good or (percent >= 20 and palette.low or palette.bad)
    end
    update()
    U.updaters[#U.updaters + 1] = update
end

-- A move: the request, and the line shown once it is done.
local function move(op, arm, tool, item, done)
    return function()
        local character = own_character()
        if character == nil then return end
        U.picking = nil
        local result, number = C.request(character, op, arm.id, tool and tool.id, item and item.ID,
            tool and tool.slot)
        if result == nil then
            U.waiting = { text = done, left = U.ANSWER_TIME, number = number }
            set_message("Asking the server...")
        else
            set_message(result == C.OK and done or RESULT_TEXT[result] or RESULT_TEXT[C.REFUSED])
        end
    end
end

local function toggle_picker(tool)
    return function()
        local open = U.picking == tool.id and U.picking_slot == tool.slot
        U.picking = not open and tool.id or nil
        U.picking_slot = not open and tool.slot or nil
    end
end

-- Ammo: "Flare x8", with the charge of one that is not full (a flare that burned for a while), kept up to date.
local function stack_line(parent, item, count, palette, color, where)
    local function text()
        local percent = C.percent(item)
        return name_of(item) .. (count > 1 and " x" .. count or "") .. (percent < 100 and " " .. percent .. "%" or "")
            .. (where or "")
    end
    local last = text()
    local block = label(parent, 1, 1, last, color or palette.dim)
    U.updaters[#U.updaters + 1] = function()
        local now = text()
        if now == last then return end
        last = now
        block.Text = now
    end
end

-- The spares of the tool being swapped, one line each.
local function add_spares(list, arm, tool, spares, palette, name)
    if #spares == 0 then
        label(list, 1, U.LINE, "    Nothing you carry fits.", palette.dim)
        return
    end
    for _, spare in ipairs(spares) do
        local line = row(list, 1, U.LINE, palette.back)
        local middle = GUI.LayoutGroup(rect(0.8, 1, line), true, GUI.Anchor.CenterLeft)
        middle.Stretch = true
        local where = spare.storage ~= nil and name_of(spare.storage.item) or "Inventory"
        if tool.kind == "ammo" then
            stack_line(middle, spare.item, spare.count, palette, palette.text, " (" .. where .. ")")
        else
            local text = name_of(spare.item) .. (spare.count > 1 and " x" .. spare.count or "") .. " (" .. where .. ")"
            charge(middle, spare.item, palette, text, palette.text)
        end
        button(line, 0.2, 0.9, "Use", move(C.SWAP, arm, tool, spare.item,
            name_of(spare.item) .. " is now in the " .. name .. "."))
    end
end

-- One tool, one of its ammo slots, or the arm's battery (`title`): its name, what it holds and its buttons.
local function add_tool(list, arm, tool, spares, palette, title)
    local name = tool_name(arm, tool) .. (tool.label or "")
    local line = row(list, 1, U.ROW)
    icon(line, title ~= nil and tool.loaded or tool.item)
    local loadable = title ~= nil or tool.kind == "fuel" or tool.kind == "ammo"
    local middle = GUI.LayoutGroup(rect(loadable and 0.55 or 0.89, 1, line))
    middle.Stretch = true
    local heading = name .. (tool.held and "  (in hand)" or "")
    if title ~= nil then heading = title .. (tool.loaded ~= nil and " (" .. name .. ")" or "") end
    label(middle, 1, 0.5, heading, palette.text, GUI.Style.Font)
    local below = GUI.LayoutGroup(rect(1, 0.5, middle), true, GUI.Anchor.CenterLeft)
    below.Stretch = true
    if tool.kind == "ammo" and tool.loaded ~= nil then
        stack_line(below, tool.loaded, tool.count, palette)
    elseif loadable and tool.loaded ~= nil then
        charge(below, tool.loaded, palette, name_of(tool.loaded), tool.wrong and palette.bad or palette.dim)
    elseif loadable then
        label(below, 1, 1, "Empty", palette.low)
    elseif tool.kind == "battery" and tool.loaded ~= nil and tool ~= arm.battery then -- a cell of its own
        charge(below, tool.loaded, palette, name_of(tool.loaded), palette.dim)
    elseif tool.kind == "battery" then
        local own = tool.loaded == nil and not C.shared()
        label(below, 1, 1, own and "Empty" or "Uses the arm battery", palette.dim)
    else
        local parts = {}
        for i, held in ipairs(tool.contents) do
            parts[i] = name_of(held.item) .. (held.count > 1 and " x" .. held.count or "")
        end
        local empty = tool.item.OwnInventory ~= nil and "Empty" or "Nothing to load"
        label(below, 1, 1, #parts > 0 and table.concat(parts, ", ") or empty, palette.dim)
    end
    if not loadable then return end
    local item = tool.loaded
    button(line, 0.16, 0.7, item ~= nil and "Swap" or "Load", toggle_picker(tool))
    if item ~= nil then
        button(line, 0.2, 0.7, "Take out", move(C.TAKE, arm, tool, item,
            name_of(item) .. " taken out of the " .. name .. "."))
    end
    if U.picking == tool.id and U.picking_slot == tool.slot then add_spares(list, arm, tool, spares, palette, name) end
end

-- A tool with ammo: a row for each ammo slot, and one without buttons for anything else in it (the stored gun).
local function add_ammo(list, arm, tool, spares, palette)
    for i, load in ipairs(tool.loads) do
        add_tool(list, arm, { item = tool.item, id = tool.id, mode = tool.mode, held = tool.held, kind = "ammo",
            slot = load.slot, loaded = load.item, count = load.count,
            label = #tool.loads > 1 and ", slot " .. i or nil }, spares, palette)
    end
    for _, held in ipairs(tool.contents) do
        local is_ammo = false
        for _, load in ipairs(tool.loads) do is_ammo = is_ammo or load.slot == held.slot end
        if not is_ammo then
            local line = row(list, 1, U.ROW)
            icon(line, held.item)
            local middle = GUI.LayoutGroup(rect(0.89, 1, line))
            middle.Stretch = true
            label(middle, 1, 0.5, name_of(held.item), palette.text, GUI.Style.Font)
            label(middle, 1, 0.5, "Stored in the " .. tool_name(arm, tool), palette.dim)
        end
    end
end

local function add_problem(list, arm, problem, palette)
    local line = row(list, 1, U.BANNER, problem.kind == "tank" and palette.red or palette.banner)
    local text = U.problem_text(arm, problem)
    local block = label(line, 0.68, 1, text, palette.text, nil, true)
    if problem.kind == "cells" then
        button(line, 0.32, 0.6, "Keep the fullest", move(C.TIDY, arm, nil, nil, "The arm is back to one battery."))
        U.updaters[#U.updaters + 1] = function() -- the charges it names
            local now = U.problem_text(arm, problem)
            if now == text then return end
            text = now
            block.Text = now
        end
    elseif problem.kind == "stray" then
        button(line, 0.32, 0.6, "Put it back", move(C.TIDY, arm, nil, nil, "The battery is back where the arm uses it."))
    else
        local tool = problem.tool
        button(line, 0.32, 0.6, "Swap tank", function() U.picking, U.picking_slot = tool.id, nil end).ToolTip =
            "Lists each " .. (RIGHT_TANK[tool.want] or "tank") .. " you carry"
    end
end

-- "Left arm: <name> (<quality>)": the name in the quality's color, the side green on the arm whose key was pressed.
local function add_heading(column, arm, palette)
    local level = (tonumber(arm.item.Quality) or 0) + 1
    local color = U.QUALITY_COLORS[level] or U.QUALITY_COLORS[1]
    local side = side_name(arm) .. ":"
    local rest = " " .. name_of(arm.item) .. " (" .. (U.QUALITY[level] or "") .. ")"
    local block = label(column, 1, 0.08, side .. rest, Color(color[1], color[2], color[3], 255), GUI.Style.Font)
    pcall(function() -- without the side's own color it is still a heading
        local own = U.marked == arm.id and palette.good or palette.text
        block.Text = RichString.Rich("‖color:" .. own.R .. "," .. own.G .. "," .. own.B .. "‖" .. side .. "‖color:end‖"
            .. rest)
    end)
end

local function add_arm(parent, width, arm, spares, palette)
    local column = GUI.LayoutGroup(rect(width, 1, parent))
    column.Stretch = true
    add_heading(column, arm, palette)
    local list = GUI.ListBox(rect(1, 0.92, column))
    U.lists[arm.id] = list
    for _, problem in ipairs(C.problems(arm)) do add_problem(list.Content, arm, problem, palette) end
    if arm.battery ~= nil then add_tool(list.Content, arm, arm.battery, spares, palette, "Arm battery") end
    for _, tool in ipairs(arm.tools) do
        (tool.kind == "ammo" and add_ammo or add_tool)(list.Content, arm, tool, spares, palette)
    end
end

-- What the rows show apart from the charges: another signature means building them again.
function U.signature(arms, spares)
    local parts = { tostring(U.picking), tostring(U.picking_slot), tostring(U.waiting ~= nil), tostring(C.shared()) }
    local n = #parts
    local function add(value)
        n = n + 1
        parts[n] = tostring(value)
    end
    for _, arm in ipairs(arms) do
        add("arm") add(arm.id) add(arm.side) add(arm.item.Quality) add(arm.battery and arm.battery.id)
        for _, tool in ipairs(arm.tools) do
            add("tool") add(tool.id) add(tool.held)
            for _, held in ipairs(tool.contents) do add(held.slot) add(held.item.ID) add(held.count) end
        end
    end
    for _, spare in ipairs(spares) do
        add("spare") add(spare.id) add(spare.count) add(spare.storage and spare.storage.item.ID)
    end
    return table.concat(parts, ",")
end

local function build(arms, spares)
    local scroll = {}
    for id, list in pairs(U.lists) do scroll[id] = list.BarScroll end
    local old = U.frame
    local palette = colors()
    local parent = GUI.Screen.Selected.Frame
    local frame = GUI.Frame(rect(U.WIDTH[math.min(#arms, 2)], U.HEIGHT, parent, GUI.Anchor.Center))
    U.frame, U.lists, U.updaters = frame, {}, {}
    if old ~= nil and old.Parent ~= nil then old.Parent.RemoveChild(old) end
    frame.CanBeFocused = true
    local root = GUI.LayoutGroup(rect(0.95, 0.94, frame, GUI.Anchor.Center))
    root.Stretch = true
    root.RelativeSpacing = 0.01
    local header = GUI.LayoutGroup(rect(1, 0.07, root), true, GUI.Anchor.CenterLeft)
    header.Stretch = true
    label(header, 0.92, 1, "Arm check", palette.text, GUI.Style.SubHeadingFont)
    local close = GUI.Button(rect(0.08, 1, header), "X", GUI.Alignment.Center, "GUIButtonSmall")
    close.OnClicked = function()
        U.todo = U.close
        return true
    end
    local columns = GUI.LayoutGroup(rect(1, 0.86, root), true)
    columns.Stretch = true
    columns.RelativeSpacing = 0.02
    for _, arm in ipairs(arms) do add_arm(columns, 1 / #arms, arm, spares, palette) end
    U.status = label(root, 1, 0.07, U.message, palette.low, nil, true)
    for id, list in pairs(U.lists) do
        if scroll[id] ~= nil then pcall(function() list.BarScroll = scroll[id] end) end
    end
end

-- The arms again; the rows again when they changed. Closes the window when no arm is left.
local function refresh(character)
    local arms = C.read(character)
    if #arms == 0 then
        U.close()
        return
    end
    local spares = {}
    if U.picking ~= nil then
        local found = nil
        for _, arm in ipairs(arms) do
            for _, tool in ipairs(arm.tools) do
                if tool.id == U.picking then found = tool end
            end
        end
        if found ~= nil then spares = C.spares(character, found, U.picking_slot) else U.picking = nil end
    end
    local signature = U.signature(arms, spares)
    if signature ~= U.shown then
        build(arms, spares)
        U.shown = signature
    else
        for _, update in ipairs(U.updaters) do update() end
    end
end

-- `arm_id`: the arm whose key opened it, or nil.
function U.open(arm_id)
    U.close()
    if U.enabled ~= true or not UAP.is_round_running() then return end
    local character = own_character()
    if character == nil then return end
    if #C.read(character) == 0 then
        GUI.GUI.AddMessage(U.NOTHING, Color(255, 200, 100, 255))
        return
    end
    U.wearer = character.ID
    U.marked = arm_id
    refresh(character)
end

function U.toggle(arm_id)
    if U.frame ~= nil then U.close() else U.open(arm_id) end
end

-- The tool wheel's key handler: true takes the press of `arm`'s mode key, so the arm does not switch.
local function on_arm_key(arm)
    if U.enabled ~= true or not UAP.Settings.get("ArmCheckAlt") or PlayerInput.IsAltDown() ~= true then return false end
    if U.key_wait <= 0 then U.arm_key = arm.ID end
    return true
end

-- Warnings -------------------------------------------------------------------------------------------------------

-- Each problem of the arms worn now, said once when seen on two looks in a row; forgotten once it is gone.
function U.warn(character)
    local before, now = U.warned[character.ID] or {}, {}
    for _, arm in ipairs(C.read(character)) do
        for _, problem in ipairs(C.problems(arm)) do
            local seen = before[problem.key]
            if seen == 1 then
                GUI.GUI.AddMessage(side_name(arm) .. ": " .. U.problem_text(arm, problem), Color(255, 170, 70, 255))
            end
            now[problem.key] = seen == nil and 1 or 2
        end
    end
    U.warned[character.ID] = now
end

-- Per frame --------------------------------------------------------------------------------------------------------

-- False while the player types or a menu is open: the key then belongs to that.
local function can_use_key()
    if Game.Paused == true or GUI.GUI.PauseMenuOpen == true or GUI.GUI.SettingsMenuOpen == true then return false end
    local dispatcher = GUI.GUI.KeyboardDispatcher
    return dispatcher == nil or dispatcher.Subscriber == nil
end

local function step(delta)
    U.key_wait = math.max(0, U.key_wait - delta)
    local arm_key = U.arm_key
    U.arm_key = nil
    if can_use_key() then
        if arm_key ~= nil then
            U.key_wait = U.KEY_WAIT
            U.toggle(arm_key)
        elseif UAP.Settings.key_hit() then
            U.toggle()
        end
    end
    local character = own_character()
    if character ~= nil and UAP.is_round_running() then C.ask_shared() end
    if U.frame ~= nil then
        if character == nil or character.ID ~= U.wearer or not UAP.is_round_running() then
            U.close()
        else
            if U.waiting ~= nil then
                U.waiting.left = U.waiting.left - delta
                if U.waiting.left <= 0 then
                    U.waiting = nil
                    set_message(NO_ANSWER)
                end
            end
            local todo = U.todo
            U.todo = nil
            if todo ~= nil then todo() end
            U.timer = U.timer - delta
            if U.frame ~= nil and (todo ~= nil or (U.timer <= 0 and PlayerInput.PrimaryMouseButtonHeld() ~= true
                and PlayerInput.PrimaryMouseButtonClicked() ~= true)) then
                U.timer = U.REFRESH
                refresh(character)
            end
        end
    end
    U.warn_timer = U.warn_timer - delta
    if U.warn_timer > 0 then return end
    U.warn_timer = U.WARN_EVERY
    if not UAP.is_round_running() or not UAP.Settings.get("ArmWarnings") then
        U.warned = {}
    elseif character ~= nil then
        U.warn(character)
    end
end

function U.update(delta)
    if U.enabled ~= true then return end
    local ok, err = pcall(step, tonumber(delta) or 0)
    if not ok then U.fail(err) end
end

-- The server's answer to request `number`; one that came too late for its request is ignored.
function U.on_result(result, number)
    if U.waiting == nil or U.waiting.number ~= number then return end
    local done = U.waiting.text
    U.waiting = nil
    U.timer = 0
    set_message(result == C.OK and done or RESULT_TEXT[result] or RESULT_TEXT[C.REFUSED])
end

-- Install ------------------------------------------------------------------------------------------------------------

local function on_draw_list()
    if U.frame == nil then return end
    local ok, err = pcall(function() U.frame.AddToGUIUpdateList(false, 0) end)
    if not ok then U.fail(err) end
end

local function on_toggle_pause_menu(_, ptable)
    if U.frame == nil then return end
    local ok, hit = pcall(function()
        return GUI.GUI.PauseMenuOpen ~= true and GUI.GUI.SettingsMenuOpen ~= true
            and PlayerInput.KeyHit(Keys.Escape) == true
    end)
    if not ok or not hit then return end
    U.close()
    ptable.PreventExecution = true -- this Escape closed the window
end

function U.install(client)
    U.reset()
    U.enabled = client == true
    if not U.enabled then return end
    local ok, err = pcall(function()
        local kinds = Hook.HookMethodType
        Hook.Patch("ProstheticsPlus.armCheckDraw", "Barotrauma.GameScreen", "AddToGUIUpdateList", {}, on_draw_list,
            kinds.After)
        Hook.Patch("ProstheticsPlus.armCheckEscape", "Barotrauma.GUI", "TogglePauseMenu", {}, on_toggle_pause_menu,
            kinds.Before)
        Hook.Add("think", U.HOOK, U.update)
        Hook.Add("roundEnd", "ProstheticsPlus.armCheckRoundEnd", U.reset)
        Hook.Add("stop", "ProstheticsPlus.armCheckStop", U.close)
        C.on_result = U.on_result
    end)
    if not ok then
        U.fail(err)
        return
    end
    local added, why = pcall(function()
        Game.RemoveCommand(U.COMMAND) -- a Lua reload adds it once
        Game.AddCommand(U.COMMAND, U.COMMAND .. ": opens or closes the arm check window (Prosthetics Plus).", function()
            local toggled, problem = pcall(U.toggle)
            if not toggled then U.fail(problem) end
        end)
    end)
    if type(ArmWheel) == "table" and type(ArmWheel.add_key_handler) == "function" then
        ArmWheel.add_key_handler(U.HANDLER, on_arm_key)
    else
        UAP.Log("arm check: Alt + an arm's mode key is unavailable: the tool wheel has no key handlers")
    end
    if not added then UAP.Log("arm check: no " .. U.COMMAND .. " command (" .. tostring(why) .. ")") end
    UAP.Log("arm check on: press Alt + an arm's mode key, or the arm check key (F9 unless changed in Mod Settings)"
        .. (added and " or run " .. U.COMMAND or ""))
end

-- Prosthetics Plus health key shortcut: Shift + the health key opens the health window straight on its
-- "Augments and prostheses" view, and with the player's own health window open flips between that view and the
-- health view without closing it. The plain health key works as the game has it. Loaded by
-- Lua/Autorun/init.lua; its state is ProstheticsPlus.HealthKey. Client-side only; not tested in game.
--
-- Engine facts it relies on (Barotrauma 1.15.34.1 client source; the four CharacterHealth members named below are
-- in the 1.15.38.1 client the mod targets too):
--   * The health key is the player's binding for InputType.Health: PlayerInput.KeyHit(InputType.Health)
--     (PlayerInput.cs:426-428). Shift is the game's own shift state, PlayerInput.IsShiftDown() (:462-465: either
--     Shift key, read from the keyboard). The game's binding ignores Shift, so Shift + the health key is also a
--     plain health key hit to the game.
--   * The game handles that hit before this script sees it: in a frame, GameMain runs PlayerInput.Update
--     (GameMain.cs:747), then Screen.Selected.Update (:999, the characters and their CharacterHealth.UpdateHUD,
--     client Character.cs:884 and CharacterHUD.cs:324), then CoroutineManager.Update (:1044), whose postfix runs
--     LuaCs's think hooks (LuaCs HarmonyEventPatchesService.cs:53-57). Draw comes after the whole update, so what
--     this script changes in think is what the player sees: no close is drawn.
--   * On a hit, UpdateHUD (CharacterHealth.cs:848-860) closes an open window; with none open, it opens the
--     controlled character's own window unless a focused character has a usable one (the shared
--     DoInteractionUpdate then opens that character's, Character.cs:3579-3597). Not while a text box has the
--     keyboard (GUI.KeyboardDispatcher.Subscriber), while the character cannot act (AllowInput) or when the window
--     was already set this frame (toggledThisFrame).
--   * CharacterHealth.OpenHealthWindow (static, public get and set, :143-175): the setter refuses a window whose
--     UseHealthWindow is false or whose character has DisableHealthWindow (:154), and unticks the prostheses box
--     of every window it opens (:166); closing leaves that box as it was. ProsthesisOverlayEnabled (:140) reads
--     the box, SetProsthesisInterfaceOpen(isOpen, flashTickBox) (:718-729) sets it, and
--     CanAccessProsthesisInterface(accessor) (:707-711) says whether the accessor may see the prostheses view
--     (UpdateHUD unticks the box when not, :742-749).
--   * Globals: CharacterHealth (LuaCs LibShared.lua:73), InputType (:50), PlayerInput (LibClient.lua:36) and
--     GUI.GUI (:40-41); all are registered by default, so nothing is registered here.
--
-- What it does, in a client-side think, remembering one value, the window open at the end of the last frame:
--   * Every frame: the two keys, and CharacterHealth.OpenHealthWindow to remember it; the rest (the gates, the
--     windows' members) only on a Shift + health key hit.
--   * No window was open and the game has just opened one (the player's own, or a focused character's): the
--     prostheses view is shown in it, when the player may access it.
--   * The player's own window was open and the game has just closed it: it is opened again, in the same frame, on
--     the other view. The setter's side effects run again, as for a plain open (the hovered limb is forgotten, the
--     inventory highlights cleared, interaction held off, a selected item deselected, the health hint).
--   * The player's own window was open and is still open (the game skipped the hit): the view is flipped.
--   * Another character's window was open: nothing; it closes as with the plain key. The game deselects that
--     character on both sides on a health key hit (shared Character.cs:3567-3570; a multiplayer client sends the
--     hit to the server, CharacterNetworking.cs:65), and UpdateHUD drops a window that is neither the controlled
--     character's nor the selected character's (:736-741), so Lua cannot keep it open.
--   * Never while paused or with the pause or settings menu open, while a text box has the keyboard, with no
--     controlled character, while it cannot act, when its window is disabled or the view is not accessible.
--   * Multiplayer: the server gets the same health key hit as for a plain press and does what it does for one;
--     the window and its view are only on this client. A server needs no Lua for it.
--
-- Every engine call and the registration are wrapped: a failure logs "health key shortcut off: <error>" once and
-- turns the feature off for the session. The other features do not depend on it.

local PAP = ProstheticsPlus
local HK = PAP.HealthKey or {}
PAP.HealthKey = HK

HK.HOOK = "ProstheticsPlus.healthKeyThink"

-- Turns the feature off for the session, logging the reason once.
function HK.fail(err)
    if HK.enabled == false then return end
    HK.enabled = false
    PAP.Log("health key shortcut off: " .. tostring(err))
end

-- The ID of the character whose health `health` is, or nil.
local function owner_id(health)
    if health == nil then return nil end
    local character = health.Character
    if character == nil then return nil end
    return character.ID
end

-- True when `health` is a window the game lets open and `controlled` may see its prostheses view.
local function is_usable(health, controlled)
    if health.UseHealthWindow ~= true then return false end
    local character = health.Character
    if character == nil or character.DisableHealthWindow == true then return false end
    return health.CanAccessProsthesisInterface(controlled) == true
end

-- True while the player can use the key: not paused, no text box with the keyboard, a controlled character
-- that can act. Returns that character too.
local function can_act()
    if Game.Paused == true or GUI.GUI.PauseMenuOpen == true or GUI.GUI.SettingsMenuOpen == true then
        return false
    end
    local dispatcher = GUI.GUI.KeyboardDispatcher
    if dispatcher ~= nil and dispatcher.Subscriber ~= nil then return false end
    local controlled = Character.Controlled
    if controlled == nil or controlled.AllowInput ~= true then return false end
    return true, controlled
end

-- On a Shift + health key frame, after the game's own handling: `before` is the window open at the end of the
-- last frame, `now` the one open now.
function HK.on_hit(before, now)
    local ok, controlled = can_act()
    if not ok then return end
    local own = controlled.ID
    if now ~= nil and owner_id(now) ~= owner_id(before) then
        -- The game has just opened a window: show its prostheses view.
        if is_usable(now, controlled) then now.SetProsthesisInterfaceOpen(true, false) end
        return
    end
    if before == nil or owner_id(before) ~= own then return end
    if not is_usable(before, controlled) then return end
    -- The player's own window: read its view before any open, which unticks the box.
    local prosthetics = before.ProsthesisOverlayEnabled == true
    if now == nil then
        -- The game's public static setter (CharacterHealth.cs:148); luacheck lists CharacterHealth as read-only.
        CharacterHealth.OpenHealthWindow = before -- luacheck: ignore 122
        if owner_id(CharacterHealth.OpenHealthWindow) ~= own then return end
    end
    before.SetProsthesisInterfaceOpen(not prosthetics, false)
end

-- think: reads the two keys every frame and remembers the open window; acts only on a Shift + health key hit.
function HK.update()
    if HK.enabled ~= true then return end
    local ok, err = pcall(function()
        local before = HK.last_window
        if PlayerInput.KeyHit(InputType.Health) == true and PlayerInput.IsShiftDown() == true then
            HK.on_hit(before, CharacterHealth.OpenHealthWindow)
        end
        HK.last_window = CharacterHealth.OpenHealthWindow
    end)
    if not ok then HK.fail(err) end
end

-- Registers the think hook on a client (single player or a multiplayer client: CLIENT is true in both); a
-- dedicated server registers nothing. Hook.Add replaces a hook of the same name, so a Lua reload does not add a
-- second one.
function HK.install(is_client)
    HK.enabled = nil
    HK.last_window = nil
    if not is_client then
        PAP.Log("health key shortcut is client-side; nothing to do on a dedicated server")
        return
    end
    local ok, err = pcall(function() Hook.Add("think", HK.HOOK, HK.update) end)
    if not ok then
        HK.fail(err)
        return
    end
    HK.enabled = true
    PAP.Log("health key shortcut on (v" .. PAP.VERSION
        .. "): Shift + the health key opens Augments and prostheses, or flips your own open health window")
end

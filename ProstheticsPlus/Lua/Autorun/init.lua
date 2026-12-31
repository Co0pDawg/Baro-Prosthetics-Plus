-- Prosthetics Plus: the arms, their tools, the arm flashlight, the tools' beams, the arms' glows and the texts are
-- XML. This one start-up file loads sixteen Lua features; without LuaCs the rest of the mod works (the
-- flashlight mode too; the beams and glows stay off; the Security Arm's weapon mount and the Diver's Arm gun's gun
-- slot stay closed; the flare launcher loads and unloads flares but fires nothing; tools keep their own
-- quality and their own battery slot at the full cost; a prosthetic arm is drawn as the game draws it; the
-- harness implant and a worn Safety Harness reach the game's 100% flow resistance; the Mag-Lock leg is a plain
-- Cybernetic Leg; bots leave their leg batteries alone; there is no arm check window; a campaign that finished a gating research before
-- 1.0.6 must buy the items it gates):
--   * the upgrade step (Lua/core.lua): an arm of the package saved with fewer tools gets the missing
--     ones it gained since (the utility arms' plasma cutter, crowbar and flashlight, every other arm's
--     flashlight, the Diver's Arm's flare launcher), in their own slots; new arms get all their tools from
--     the XML;
--   * auto hand (Lua/autohand.lua): picking up something that needs the hand of one of the package's
--     arms stows the arm's tool, and the tool comes back when that hand is free;
--   * the weapon mount (Lua/mount.lua): opens the Security Arm's mount slot and makes a mounted
--     one-handed weapon a mode of the arm (before the flashlight), and an unmounted one a plain weapon again;
--   * arm quality (Lua/quality.lua): each arm's quality level goes to its built-in tools, and the Diver's
--     Arm gun's gun slot gives the gun a stored Harpoon Gun's or Harpoon Coil-Rifle's quality (and the
--     coil-rifle's firing values and look, on the arm's battery); its console command pp_armquality sets
--     the quality of the arms a character wears;
--   * saw surgery (Lua/saw.lua): with the health window open, a double-click on a medic arm's saw in
--     its hand slot applies it like a vanilla bone saw;
--   * the tool wheel (Lua/armwheel.lua, shared unchanged with other arm mods, global ArmWheel): hold
--     an arm's mode key to pick a mode;
--   * the arm light (Lua/armlight.lua): the wheel's light slice switches the beam on the arm's tool in
--     hand, or the arm's own glow in the bare hand, fed by the arm's battery;
--   * the arm battery (Lua/battery.lua): the battery in the arm's flashlight moves into the arm's stun
--     baton or sonar while it is out and back after, and a baton hit, a sonar ping or a coil shot costs
--     less battery on a better arm (100% normal to 50% masterwork);
--   * the arm in front (Lua/armdepth.lua): a character wearing an arm prosthetic has its left arm drawn
--     in front of the body while it faces right and its right arm while it faces left, held items with it;
--   * the flare launcher (Lua/flare.lua): the Diver's Arm's flare launcher fires its loaded flares, lit,
--     a tap for a short lob and a held shot up to a second for a far one;
--   * the harness cap (Lua/chest.lua): the Integrated Safety Harness implant worn with a vanilla Safety
--     Harness gives 95% water-flow resistance from the two, not 100%; the implant alone keeps its 60%;
--   * the Mag-Lock leg (Lua/maglock.lua): a wearer of the Mag-Lock Cybernetic Leg standing on a deck is not
--     thrown by a submarine impact, at a cost to the leg's battery per absorbed impact;
--   * the leg battery (Lua/legbattery.lua): a bot wearing a leg prosthetic whose battery cell is below 20% swaps in
--     the fullest spare it carries;
--   * the arm check (Lua/armcheck.lua, Lua/armcheckui.lua): a window (F9, pp_armcheck) with the tank in each tool and
--     the battery of each worn arm, to swap them or take them out, and a warning for two batteries or a wrong tank;
--   * the health key shortcut (Lua/healthkey.lua): Shift + the health key opens the health window on its
--     "Augments and prostheses" view, and flips the player's own open health window between its two views;
--   * the research step (Lua/research.lua): once a round in a campaign it starts the mod's event
--     (Events/research.xml), which waits for a player and, for each of the DLC's Sterile Facilities, Cybernetic
--     Enhancement and Combat Cybernetics researches that is finished, unlocks the recipes 1.0.6 gates behind it
--     (the Subdermal Regenerator and Immuno-Enhancer, the Medic Arm, the Security Arm); its console command
--     pp_research shows what it sees and changes nothing.
--
-- Three of them follow the player's own choices on the game's Mod Settings page (Lua/settings.lua, ModConfig.xml,
-- Config/Settings.xml): the arm in front can be turned off, a tap of a mode key can pass over the flashlight, and the arm check has
-- its key and its warnings' box.
--
-- ModConfig.xml lists this file as LuaCs's autorun, so it runs only while the mod is enabled (STANDARDS.md); with
-- that file LuaCs no longer scans Lua/Autorun by itself. CLIENT is true in single player and
-- on a multiplayer client, false on a dedicated server; a hosted game is a multiplayer client of its
-- own server process (MainMenuScreen.cs:1162-1165), so the host gets both columns below.
--
--   feature                          single player  joined client  dedicated server  host
--   upgrade step (think, hooks)      yes            no             yes               server process
--   auto hand pickup patch + think   yes            no             yes               server process
--   auto hand inventory-move patch   yes            yes (inert)    yes (inert)       both processes
--   mount: open, put, sale patches   yes            yes            yes               both processes
--   mount: mount/unmount patches     yes            no             yes               server process
--   mount: built-in slots hidden     yes            yes            no                game (client)
--   mount: list update patch         no             yes            no                game (client)
--   arm quality (but the shot cost)  yes            yes            yes               both processes
--   arm quality: coil shot cost      yes            no             yes               server process
--   saw surgery                      yes            yes            no                game (client)
--   tool wheel                       yes            yes            no                game (client)
--   arm light: beams, drain, switch  yes            no             yes (net message) server process
--   arm light: wheel slice           yes (direct)   yes (message)  no                game (client)
--   arm battery: moves, use cost     yes            no             yes               server process
--   arm in front                     yes            yes            no                game (client)
--   flare launcher (think, hooks)    yes            no             yes               server process
--   harness cap (patches, hooks)     yes            yes            yes               both processes
--   mag-lock leg: impact patch       yes            yes            yes               both processes
--   mag-lock leg: battery cost       yes            no             yes               server process
--   leg battery (think)              yes            no             yes               server process
--   arm check: window, warnings      yes            yes            no                game (client)
--   arm check: moves                 yes (direct)   no (message)   yes (message)     server process
--   health key shortcut              yes            yes            no                game (client)
--   settings page, flashlight skip   yes            yes            no                game (client)
--   research step (think, hooks)     yes            no             yes               server process
--   pp_armquality command            yes            to the server  yes (admins)      server process
--   pp_research command              yes            to the server  yes (admins)      server process
--
-- Order: the scripts only define functions while they load (core, settings, auto hand, mount, quality, saw,
-- arm light, arm battery, arm in front, flare launcher, harness cap, mag-lock leg, leg battery, arm check and its window, health
-- key, research step; nothing calls the game). Then the settings are read and the features register: auto hand, the mount, arm
-- quality, saw surgery, the tool wheel (and the flashlight skip, its cycle filter), the arm light (after the wheel,
-- whose light provider it registers), the arm battery, the arm in front, the flare launcher, the harness cap, the
-- mag-lock leg, the leg battery, the arm check, the health key shortcut and the research step, whose installs are wrapped and never
-- raise; then the multiplayer-client return; then the upgrade step's own hooks. Those Hook.Add calls are not
-- wrapped, so they come last: a failure there cannot keep the client-side features from loading, and a joined client
-- reaches the mount, arm quality, the saw, the wheel, the arm light's slice, the arm in front, the harness cap, the
-- mag-lock leg, the arm check and the health key shortcut before the return (tests/lua/bundle.lua checks both).

ProstheticsPlus = {}
ProstheticsPlus.Path = ...
ProstheticsPlus.VERSION = "1.0.10"

function ProstheticsPlus.Log(message)
    print("[ProstheticsPlus] " .. message)
end

local PAP = ProstheticsPlus

dofile(PAP.Path .. "/Lua/core.lua")
dofile(PAP.Path .. "/Lua/settings.lua")
dofile(PAP.Path .. "/Lua/autohand.lua")
dofile(PAP.Path .. "/Lua/mount.lua")
dofile(PAP.Path .. "/Lua/quality.lua")
dofile(PAP.Path .. "/Lua/saw.lua")
dofile(PAP.Path .. "/Lua/armlight.lua")
dofile(PAP.Path .. "/Lua/battery.lua")
dofile(PAP.Path .. "/Lua/armdepth.lua")
dofile(PAP.Path .. "/Lua/flare.lua")
dofile(PAP.Path .. "/Lua/chest.lua")
dofile(PAP.Path .. "/Lua/maglock.lua")
dofile(PAP.Path .. "/Lua/legbattery.lua")
dofile(PAP.Path .. "/Lua/armcheck.lua")
dofile(PAP.Path .. "/Lua/armcheckui.lua")
dofile(PAP.Path .. "/Lua/healthkey.lua")
dofile(PAP.Path .. "/Lua/research.lua")

PAP.reset_state()

-- The player's settings: client-side (single player or a multiplayer client), before the features that read
-- them. Its install never raises.
PAP.Settings.install(CLIENT == true)

-- Auto hand's inventory-move patch is registered on a client too, where those moves are decided (it
-- acts only in single player for now; see Lua/autohand.lua); its pickup patch and think only where the
-- game is authoritative.
local is_mp_client = CLIENT and Game.IsMultiplayer
PAP.AutoHand.install(is_mp_client == true)

-- The weapon mount: its mount and unmount logic where the game is authoritative, the built-in slots
-- hidden on a client, the server's list followed on a multiplayer client. Its install never raises.
PAP.Mount.install(is_mp_client ~= true, CLIENT == true)

-- Arm quality: on every process, since the game does not sync a later quality change; the coil-rifle's shot
-- cost to the arm's battery only where the game is authoritative. Its install never raises.
PAP.Quality.install(is_mp_client ~= true)

-- Saw surgery: client-side (single player or a multiplayer client); a dedicated server registers
-- nothing. The saw acts only with the health window open, the wheel never then.
PAP.Saw.install(CLIENT == true)

-- armwheel.lua installs itself (or steps aside for a copy of the same or a newer version from another
-- mod) and wraps every engine call.
if CLIENT == true then
    dofile(PAP.Path .. "/Lua/armwheel.lua")
    PAP.Settings.install_filter()
end

-- The arm light: its think and switch where the game is authoritative (single player, a server
-- process), its wheel slice on a client (single player, a multiplayer client).
PAP.ArmLight.install(is_mp_client ~= true, CLIENT == true)

-- The arm battery: its moves and use cost where the game is authoritative (single player, a server
-- process); a multiplayer client registers nothing (the server's moves and charges are synced). Its
-- install never raises.
PAP.Battery.install(is_mp_client ~= true)

-- The arm in front: drawing state, so client-side only (single player, a multiplayer client, a host's
-- own game); a dedicated server registers nothing.
PAP.ArmDepth.install(CLIENT == true)

-- The flare launcher: its charge and shot where the game is authoritative (single player, a server
-- process); a multiplayer client registers nothing (the server's drop, launch and light are synced). Its
-- install never raises.
PAP.Flare.install(is_mp_client ~= true)

-- The harness cap: on every process (single player, a multiplayer client, a server process), each from the
-- inventories it already has; nothing is sent. Its install never raises.
PAP.Chest.install()

-- The Mag-Lock leg: its impact patch on every process (so a multiplayer client does not predict a throw the
-- server skips), the battery cost only where the game is authoritative (single player, a server process). Its
-- install never raises.
PAP.MagLock.install(is_mp_client ~= true)

-- The leg battery: where the game is authoritative (single player, a server process); a multiplayer client
-- registers nothing (the server's moves are synced). Its install never raises.
PAP.LegBattery.install(is_mp_client ~= true)

-- The arm check: the moves where the game is authoritative, with a server's message handler; the window and the
-- warnings on a client. Neither install raises.
PAP.ArmCheck.install(is_mp_client ~= true, CLIENT == true)
PAP.ArmCheckUI.install(CLIENT == true)

-- The health key shortcut: client-side (single player or a multiplayer client); a dedicated server registers
-- nothing. Its install never raises.
PAP.HealthKey.install(CLIENT == true)

-- The research step: where the game is authoritative (single player, a server process); a multiplayer client
-- registers nothing (the server sends the recipe). Its install never raises.
PAP.Research.install(is_mp_client ~= true)

if is_mp_client then
    PAP.Log("loaded (v" .. PAP.VERSION .. ", multiplayer client): the server upgrades the arms.")
    return
end

-- Hook.Add replaces a hook with the same name, so a Lua reload does not add a second copy.
Hook.Add("think", "ProstheticsPlus.think", PAP.guarded("think", PAP.update))
Hook.Add("item.created", "ProstheticsPlus.itemCreated", PAP.guarded("item.created", PAP.on_item_created))
Hook.Add("roundStart", "ProstheticsPlus.roundStart", PAP.guarded("roundStart", PAP.on_round_start))
Hook.Add("roundEnd", "ProstheticsPlus.roundEnd", PAP.guarded("roundEnd", PAP.on_round_end))

-- After cl_reloadlua / reloadlua mid-round, pick up the arms that already exist.
if PAP.is_round_running() then PAP.scan() end

PAP.Log("loaded (v" .. PAP.VERSION .. ")")

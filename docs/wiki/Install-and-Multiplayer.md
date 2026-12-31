# Install and Multiplayer

This page covers requirements, installation, what requires Lua For Barotrauma (LuaCs), console commands, compatibility, multiplayer setup, and removing the mod.

## Requirements

- **Barotrauma** with the **Home & Harbor** DLC. The mod uses the DLC's art and will not load without it. (The package targets Barotrauma 1.15.41.0; vanilla and DLC numbers in this wiki were read from 1.15.38.1.)
- **Load order: keep Prosthetics Plus above Home & Harbor.** The mod declares the DLC as a dependency in its filelist, because its research unlock is a content type that the DLC adds. The game loads the mod list from the bottom up, so the DLC must sit below the mod. With the game's auto order setting on (the default), the game puts the mod above the DLC by itself when it starts and when you press Apply. With auto order off and the DLC above the mod, the game refuses to load Prosthetics Plus. Read from the game's source, not run in game.
- **Optional: Lua For Barotrauma (LuaCs)**, Steam Workshop id `2559634234`. Only Lua is required; **Enable CSharp** can stay off. Every item in the mod loads and works without LuaCs, while sixteen extra features use Lua.

## Installing the mod

### Steam Workshop

1. Subscribe to [Prosthetics Plus](https://steamcommunity.com/sharedfiles/filedetails/?id=3853019943) (Steam Workshop id `3853019943`).
2. Open Barotrauma, go to **Settings -> Mods**, and enable **Prosthetics Plus**.
3. If you want the optional Lua features, also enable **Lua For Barotrauma**.

### Local install

1. Copy the `ProstheticsPlus` folder into your Barotrauma `LocalMods` folder so it sits at `LocalMods/ProstheticsPlus`.
2. Open **Settings -> Mods** and enable **Prosthetics Plus** (and **Lua For Barotrauma** if you use it).

### Replacing older mods

Prosthetics Plus combines the older **Utility Arm Plus** and **Medic Arm** mods into one package.

1. Disable or unsubscribe from **Utility Arm Plus** and **Medic Arm**.
2. If you installed locally, delete any old `UtilityArmPlus`, `MedicArm`, or development `ProstheticArmsPlus` folders from `LocalMods`.
3. Enable **Prosthetics Plus**.

Saves made with those older mods keep their arms because the item identifiers did not change, and a local copy of Prosthetics Plus recognizes the three old package names.

## With LuaCs vs. without LuaCs

Without LuaCs, every new prosthetic, built-in tool, flashlight mode, eye prosthetic, leg, and chest implant still loads and works (the Mag-Lock leg as a plain Cybernetic Leg). The sixteen features below require LuaCs:

| Feature | With LuaCs | Without LuaCs | Page |
|---|---|---|---|
| Upgrade saved arms | Arms saved before an update automatically gain newly added tools within seconds of round start | New arms have all tools; arms from older saves keep only the tools they already had | [Utility Arm](Utility-Arm.md) |
| Tool wheel | Hold an arm's mode key to open a radial wheel and pick any mode or toggle the arm light | Mode keys cycle through modes one by one as in the DLC | [Tool Wheel](Tool-Wheel.md) |
| Automatic hand | Arms stow their tool when you pick up an item that needs that hand, then bring it back when the hand is free | Switch to bare hand manually before picking items up | [Tool Wheel](Tool-Wheel.md) |
| Arm light (beams and glows) | Tool wheel light slice switches on a range-480 beam on aimed tools or a range-200 glow on swinging/hanging tools, or the arm's own range-200 glow in the bare hand, fed by the arm's battery | Only the flashlight mode produces light; tool beams, tool glows and the arm's glow stay off | [Arm Light and Battery](Arm-Light-and-Battery.md) |
| One battery per arm and quality cost | The flashlight's battery moves into the stun baton or wrist sonar while out and back after; battery use drops with arm quality (100% down to 50%) | Each battery tool uses its own battery slot at full vanilla drain | [Arm Light and Battery](Arm-Light-and-Battery.md) |
| Arm quality and Diver's Arm gun slot | Arm quality passes to built-in tools; Diver's Arm gun slot takes a Harpoon Gun or Harpoon Coil-Rifle; `pp_armquality` command works | Tools keep their current quality (Normal on new arms); Diver's Arm gun slot stays closed; **remove any stored gun before turning LuaCs off or it may be lost on load** | [Quality](Quality.md), [Diver's Arm](Divers-Arm.md) |
| Medic Arm saw surgery | Double-click the Medic Arm's bone saw in your hand slot while the health window is open to amputate | Keep a vanilla Bone Saw for surgery | [Medic Arm](Medic-Arm.md) |
| Diver's Arm flare launcher | Fires loaded flares, alien flares, or glow sticks (hold shoot up to 1 s for longer range) | Launcher loads and unloads flares, but fires nothing | [Diver's Arm](Divers-Arm.md) |
| Security Arm weapon mount | Opens the mount slot so one supported one-handed weapon becomes mode 2, before the flashlight | Security Arm has Stun Baton and Flashlight only; a weapon already mounted stays a mode and cannot be removed until LuaCs is enabled again | [Security Arm](Security-Arm.md) |
| Arm in front | Draws the left prosthetic arm in front when facing right and the right arm in front when facing left | Game always draws the left arm behind the body | [Tool Wheel](Tool-Wheel.md) |
| Arm check window (1.0.10) | **Alt** + an arm's mode key, or **F9**, shows the battery and tanks in each arm, swaps them, and warns of two batteries or a wrong tank. In multiplayer the buttons and battery warnings need LuaCs on the server too. Not run in game | Change a battery or tank with its tool in your hand | [Arm Light and Battery](Arm-Light-and-Battery.md#arm-check-window) |
| Harness cap | Caps Integrated Safety Harness plus a worn vanilla Safety Harness at 95% water-flow resistance | Wearing both reaches 100% water-flow resistance | [Chest Implants](Chest-Implants.md) |
| Shift + health key: straight to Augments and prostheses | Shift + the health key (your binding; either Shift) opens the health window as the key alone does, already on **Augments and prostheses** (when you may reach those slots); with your own health window open it flips between that view and the health view without closing it; another character's window closes as with the key alone; not while typing, paused or stunned. Not run in game. Unrelated to Shift + an arm's mode key (bare hand) | Tick **Augments and prostheses** in the health window yourself | - |
| Mag-Lock leg hold | A Mag-Lock Cybernetic Leg wearer standing on a deck is not thrown by a submarine impact, at 5 to 15 battery charge per impact (a full normal cell holds 100) (not on a ladder or at a station, where the game already holds you) | A plain Cybernetic Leg with an unused battery slot | [Leg](Leg.md) |
| Bots' leg batteries (1.0.9) | A bot whose leg battery is below 20% swaps in the spare with the most charge it carries. Not run in game | Bots never change the battery in their leg | [Leg](Leg.md#bots-change-their-own-leg-batteries) |
| Research step (1.0.6) | A campaign that finished Sterile Facilities, Cybernetic Enhancement or Combat Cybernetics before 1.0.6 learns the gated recipes (Subdermal Regenerator, Subdermal Immuno-Enhancer, Medic Arm, Security Arm) of each one it finished at the next round start, through a hidden event of the mod's own; `pp_research` shows what it sees. Run in game by the owner on 2026-12-16: the recipes unlocked at the round start | That campaign cannot craft those four and must buy them from the Descendant merchants; a new campaign unlocks them with the research either way | [Chest Implants](Chest-Implants.md#research-gates-106) |

## Console commands and settings

### Settings

Requires LuaCs on your own game. New in 1.0.10, not run in game. Open **Settings -> Mod Settings** and pick **Prosthetics Plus**. A change counts when you press **Apply**; you can change it mid-round.

| Setting | Default | What it does |
|---|---|---|
| Arm in front | On | With an arm prosthetic worn, the left arm is drawn in front when facing right and the right arm when facing left ([Arm in Front](Tool-Wheel.md#arm-in-front)). Off: arms are drawn as in the game without the mod |
| Skip the flashlight when cycling | Off | Tapping an arm's mode key passes over the flashlight. Hold the key to pick it from the [Tool Wheel](Tool-Wheel.md), for example to change the arm's battery. Leave it off if your mode key is the mouse wheel: a scroll cannot open the Tool Wheel, so you could not reach the flashlight |
| Alt + arm key opens the arm check | On | Alt + an arm's mode key opens and closes the [arm check window](Arm-Light-and-Battery.md#arm-check-window); the arm does not switch tools. Alt is also the game's default key for item labels |
| Arm check key | F9 | Opens and closes the [arm check window](Arm-Light-and-Battery.md#arm-check-window) |
| Warn about my arms | On | A message on screen when an arm holds more than one battery or one in the wrong tool, or a welding tool or plasma cutter holds the wrong tank |

They change only your own game. They are saved on your computer and not sent to the server, so each player chooses for themselves.
If the page cannot be read, the defaults are used and the console says `settings page unavailable`.

### Console command: `pp_armquality`

Requires LuaCs. Open the console with **F3**. This command has not been run in game yet.

```text
pp_armquality <0-3|normal|good|excellent|masterwork> [character name]
```

- **What it does:** Sets the quality level of every Prosthetics Plus arm worn by the named character (or your own character if no name is given) and passes that level down to its built-in tools.
- **Levels:** `0` (`normal`), `1` (`good`), `2` (`excellent`), or `3` (`masterwork`), case-insensitive.
- **Multiplayer:** Runs on the server. The host can use it, as can a player given permission with `givecommandperm`. Every client (including yours) sees the new quality level starting on the next round or campaign load.

### Console command: `pp_armcheck`

Requires LuaCs on your own game. New in 1.0.10, not run in game. Type `pp_armcheck` with no arguments. It opens or closes the [arm check window](Arm-Light-and-Battery.md#arm-check-window), as the **F9** key does.

### Console command: `pp_research`

Requires LuaCs. Read from the source, not run in game. Type `pp_research` with no arguments. It prints whether the mod's research event is loaded, whether it started this round, and, for each of the four gated recipes by name (Subdermal Regenerator, Subdermal Immuno-Enhancer, Medic Arm, Security Arm), whether you have it: yes, no or unknown. Lua cannot see the researches themselves, so it does not show them. It changes nothing. In multiplayer it runs on the server, like `pp_armquality`.

### Short tool names after updating

The tool wheel uses short tool names from the mod's text files. Barotrauma loads text files only at startup or when the mod list changes. If the wheel shows full names such as "Medic Arm (Bone Saw)" after an update, restart Barotrauma.

## Multiplayer

Multiplayer has not been played in game yet. The table below reflects how the mod's Lua is split between the server and clients.

**Every player needs Prosthetics Plus enabled.** When you host a game from inside Barotrauma, your host runs both the server and your client. A dedicated server registers no client-side features.

| Feature | Server needs LuaCs | Joined player needs LuaCs | Notes |
|---|---|---|---|
| Upgrade saved arms | Yes | No | Server adds missing tools to older arms |
| Automatic hand | Yes | No | Server handles floor pickups; inventory drag and container double-click stowing run in single player only |
| Tool wheel | No | Yes (players who want it) | Client-side UI; players without LuaCs cycle modes with keys |
| Medic Arm saw surgery | No | Yes (players who use it) | Client-side health-window action |
| Arm in front | No | Yes (players who want it) | Client-side drawing only; does not affect other players |
| Shift + health key | No | Yes (players who want it) | Client-side: the window and its view are on your game only; the server sees an ordinary health key press |
| One battery per arm | Yes | No | Server moves the battery cell and scales drain; the game syncs both |
| Diver's Arm flare launcher | Yes | No | Server launches and lights flares; joined players may see the flare light up to 0.5 s late |
| Arm light (beams and glows) | Yes | Yes (to toggle via wheel) | Server switches lights and drains battery; client wheel sends the toggle |
| Security Arm weapon mount | Yes | Yes | Server mounts and unmounts; client opens the mount slot and hides built-in slots |
| Arm quality and gun slot | Yes | Yes | Every machine computes tool quality and opens the gun slot locally |
| Harness cap | Yes | Yes | Every machine applies the 95% cap locally from worn items |
| Mag-Lock leg hold | Yes | Yes | The impact patch runs on every machine, so a joined player's game does not show a throw the server skipped; only the server charges the battery cell, and the game syncs the charge |
| Bots' leg batteries | Yes | No | Server moves the cells; the game syncs them |
| Arm check window and warnings (1.0.10) | For the buttons | Yes | The window asks; the server checks the arm and the item are yours and moves it |
| `pp_armquality` command | Yes | No (needs permission) | Runs on the server; clients see the change from the next round or load |
| Research step and `pp_research` | Yes | No | Server starts the event, which unlocks the recipes, and the game sends them to the clients; the command needs permission like `pp_armquality` |

## Compatibility

- **Overrides:** Prosthetics Plus overrides these Home & Harbor DLC items: the **Utility Arm Prosthetic** (`utilityarmprosthetic`, plus its description text) and its built-in **welding tool**, **screwdriver** and **wrench** (`utilityarm_weldingtool`, `utilityarm_screwdriver`, `utilityarm_wrench`), and the five [Descendant Arms](Descendant-Arms.md) with their weapons: `flamerarmprosthetic` and `flamerarm_flamer`, `prosthetichmgarm` and `prosthetichmgarm_hmg`, `kinetichammerprosthetic` and `kinetichammer`, `armbladeprosthetic` and `armblade_blade`, `prosthetic_propulsionarm` and `prosthetic_propulsionarm_propulsionitem` (plus the description texts of the Flamer, HMG and Kinetic Hammer arms and of the kinetic hammer). Another mod that also overrides any of those will conflict, and the mod higher in the load order wins. If another mod's arm wins and has fewer tool slots than this mod's version (6 on the Utility Arm, 2 on the Descendant Arms), Prosthetics Plus's Lua leaves that arm alone and logs a notice in the console. The crude DLC arms are not overridden.
- **New items (no overrides):** The Medic Arm, Advanced Medic Arm, Diver's Arm, Security Arm, Steam Cannon Arm Prosthetic, the three eye prosthetics, the scooter leg, the Mag-Lock leg, and the seven chest and throat implants are new items. They do not override vanilla or DLC items, texts, or research files, and work alongside other prosthetic mods. You can wear any prosthetic arm on either side.
- **Research:** Since 1.0.6 the mod adds three research unlocks of its own (`prostheticsplus_medicalimplants` for the DLC's Sterile Facilities, `prostheticsplus_medicarm` for Cybernetic Enhancement, `prostheticsplus_securityarm` for Combat Cybernetics). They replace none of the DLC's research unlocks. This takes away recipes that 1.0.4 players have now: the Medic Arm, the Security Arm and the Immuno-Enhancer need their research (or a Descendant merchant). It also adds one hidden event of its own (`prostheticsplus_research`), in no event set, so the game never picks it by itself; it overrides no event.
- **Do not enable Utility Arm Plus or Medic Arm** alongside Prosthetics Plus.
- **Mining Sonar Plus:** The Diver's Arm wrist sonar inherits from the active Handheld Sonar, so it picks up Mining Sonar Plus changes automatically. See [Diver's Arm](Divers-Arm.md).
- **EK Utility:** If EK Utility is installed, the Diver's Arm flare launcher also accepts EK chemlights and electro flares.
- **Shared tool wheel:** Other arm mods can ship the same tool wheel; only the newest copy runs, and older copies step aside automatically.

## Removing the mod

Before disabling or removing Prosthetics Plus from a campaign save, **take all loose items out of your prosthetics first**, or they will be lost:

1. **Utility Arm:** Remove the oxygen tank from the plasma cutter and the battery from the flashlight. After removal, the plasma cutter, crowbar, and flashlight vanish and the arm reverts to its 4 DLC modes; the screwdriver, wrench, and welding tool revert to the DLC's, with no light.
2. **Medic Arm and Advanced Medic Arm:** Empty the medicine pouch, syringe gun, and flashlight battery.
3. **Diver's Arm:** Remove spears, any stored Harpoon Gun or Harpoon Coil-Rifle, loaded flares, and batteries (sonar and flashlight).
4. **Security Arm:** Unmount any mounted weapon and remove batteries (stun baton and flashlight).
5. **Cybernetic Descendant Scooter Leg and Mag-Lock Cybernetic Leg:** Remove the battery cell.
6. **Flamer, HMG, Kinetic Hammer, Armblade, Propulsion and Steam Cannon arms:** Take the battery out of the arm's flashlight, and the fuel tank out of the Steam Cannon Arm's cannon. After removal the flashlight is lost, and the Flamer, HMG and Kinetic Hammer arms are locked to their weapon again.

All new items added by the mod (Medic Arms, Diver's Arm, Security Arm, Steam Cannon Arm Prosthetic, the three eye prosthetics, the seven chest and throat implants, the scooter leg, and the Mag-Lock leg) disappear from the save when the mod is removed.

See also: [Home](Home.md), [Balance](Balance.md), [Tool Wheel](Tool-Wheel.md), [Quality](Quality.md).

Source: ProstheticsPlus/filelist.xml, ProstheticsPlus/Lua/Autorun/init.lua, ProstheticsPlus/Lua/quality.lua, docs/reference.md, TESTING.md

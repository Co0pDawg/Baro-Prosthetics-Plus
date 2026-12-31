# Prosthetics Plus

Adds new arm prosthetics (a Medic Arm, a Diver's Arm and a Security Arm), more tools for the Home & Harbor DLC's Utility Arm and weapon arms, eye and leg prosthetics, and chest implants to Barotrauma.

<!-- screenshot: docs/images/prosthetics-plus.png (in-game, added later) -->

## Get it

[Prosthetics Plus on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3853019943) (id 3853019943). To install it from this repo instead, copy the `ProstheticsPlus` folder to `<Barotrauma install>\LocalMods\ProstheticsPlus`, then enable **Prosthetics Plus** in **Settings → Mods** (and **Lua For Barotrauma** too if you have it).

Requirements:

- Barotrauma **1.15.40.0 or newer** with the **Home & Harbor** DLC. The mod uses the DLC's arm art and needs the DLC to load.
- Keep Prosthetics Plus **above Home & Harbor** in the mod list. The mod declares the DLC as a dependency, and the game's auto order puts it there by itself; with auto order off and the DLC above the mod, the game refuses the mod ([docs/reference.md](docs/reference.md#requirements)).
- Optional: **Lua For Barotrauma (LuaCs)**, Workshop id 2559634234, Lua only ("Enable CSharp" can stay off). Everything else works without it. LuaCs adds the tool wheel, the automatic hand, the arm light's beams, arm quality, the weapon mount and more; what needs it, and on whose machine, is in the [full requirements](docs/reference.md#requirements).

**This mod was "Utility Arm Plus" and "Medic Arm" before.** It is both of them in one mod. Don't enable an old copy of either next to it: disable or remove them, and remove the old `UtilityArmPlus` and `MedicArm` folders from `LocalMods`, and the `ProstheticArmsPlus` folder of a development copy of this mod. Saves made with them keep their arms: the item ids are unchanged, and a local copy of this mod also answers to the three old package names (Prosthetic Arms Plus, Utility Arm Plus and Medic Arm).

## What it does

- The DLC's **Utility Arm** gets three more tools: a **plasma cutter**, a **crowbar** and a **flashlight**.
- A new **Medic Arm** with a **bone saw**, a **syringe gun** and a **medicine pouch**, and an **Advanced Medic Arm** with an advanced syringe gun instead.
- A new **Diver's Arm** with a **harpoon gun**, a **diving knife**, a **wrist-mounted sonar** and a flare launcher.
- A new **Security Arm** with a **stun baton** and, with LuaCs, a mount for one one-handed weapon.
- The DLC's Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms get a flashlight mode, and the first three a bare hand.
- A new **Steam Cannon Arm Prosthetic**: a Flamer Arm rebuilt around a Prototype Steam Cannon, with a bare hand and a flashlight. It works underwater and starts no fires.
- Every arm of the mod has a **flashlight mode** that holds a battery.
- Since 1.0.6 the Medic Arm needs the Home & Harbor **Cybernetic Enhancement** research to craft, and the Security Arm needs **Combat Cybernetics**. The Descendant Medical Merchant still sells the Medic Arm, and the Descendant Arms Dealer now sells the Security Arm.
- Three eye prosthetics: the **Ocular Thermal Illuminators** (the DLC's flashlight eyes and thermal eyes in one), the **Ocular Medical Scanners** (a health scanner in the eye slot) and the **Ocular Omni-Peepers** (those two in one).
- Two legs: the **Cybernetic Descendant Scooter Leg** (the DLC's Descendant leg with the scooter leg's motor) and the **Mag-Lock Cybernetic Leg** (the vanilla leg with a battery slot; with LuaCs it keeps you on your feet when the submarine is hit). With LuaCs, a bot changes a low battery in its leg for a spare it carries.
- Chest implants for the health interface slot: the **Subdermal Body Armor**, **Subdermal Descendant Armor** and **Integrated Safety Harness** (two thirds of the original's protection), and four medical implants: the **Subdermal Regenerator** (slow healing of wounds, bleeding and burns), the **Subdermal Immuno-Enhancer** (clears infected wounds and keeps up husk resistance, with a slight alcohol sensitivity), the **Tracheal Calyxanide Infuser** (husk immunity) and the **Subdermal Panacea Weave** (the Infuser and the Immuno-Enhancer in one). Since 1.0.6 the Regenerator and the Immuno-Enhancer need the Sterile Facilities research to craft, and the Descendant Medical Merchant sells them.
- With LuaCs: a tool wheel to pick any arm's mode directly, an automatic hand that stows the arm's tool when you pick something up, an arm light with beams on the tools and a glow from the arm in the bare hand, one battery per arm, an arm check window (Alt + an arm's mode key, or F9) to see and swap the tanks and batteries in your arms, arm quality levels, and a Shift + health key shortcut that opens the health window on Augments and prostheses. Arms already in a save get the tools their arm gained since.

The full feature list is in [docs/reference.md](docs/reference.md).

## The arms

| Arm | Modes |
|---|---|
| **Utility Arm** (the DLC's, changed by this mod) | 0 bare hand, 1 screwdriver, 2 wrench, 3 welding tool, 4 **plasma cutter**, 5 **crowbar**, 6 **flashlight** |
| **Medic Arm** (new) | 0 bare hand, 1 **bone saw**, 2 **syringe gun**, 3 **medicine pouch**, 4 **flashlight** |
| **Advanced Medic Arm** (new) | 0 bare hand, 1 **bone saw**, 2 **advanced syringe gun**, 3 **medicine pouch**, 4 **flashlight** |
| **Diver's Arm** (new) | 0 bare hand, 1 **harpoon gun**, 2 **diving knife**, 3 **wrist sonar**, 4 **flashlight**, 5 **flare launcher** |
| **Security Arm** (new) | 0 bare hand, 1 **stun baton**, 2 **flashlight**; with LuaCs and a one-handed weapon mounted: 2 **the weapon**, 3 **flashlight** |
| **Flamer Arm**, **HMG Arm**, **Kinetic Hammer** (the DLC's, changed by this mod) | 0 **bare hand**, 1 the arm's weapon, 2 **flashlight** (see [Descendant arms](docs/reference.md#descendant-arms)) |
| **Armblade**, **Propulsion Arm** (the DLC's, changed by this mod) | 0 bare hand, 1 armblade or propulsor, 2 **flashlight** |
| **Steam Cannon Arm Prosthetic** (new) | 0 **bare hand**, 1 **steam cannon**, 2 **flashlight** |


## Testing status

- The Lua logic has offline tests (plain Lua against stub game globals), and Python checks compare the XML with your game install.
- In game (single player, Barotrauma 1.15.38.1, version 1.0.3, 2026-12-10): the changed Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms, the three armor and harness chest implants, the flare launcher, the tool wheel, the automatic hand and the arm light were run with no fault found. On 2026-12-13 the four medical implants' effects were run in single player with no fault found. On 2026-12-16 the 1.0.6 Security Arm (gun slot, gun order, gun beam) and the recipes of finished research unlocking at a round start were run with no fault found.
- Not yet run in game: the 1.0.10 arm check window (F9) and settings page, the 1.0.9 bots' leg batteries, the 1.0.7 wheel with a menu open, the mouse wheel as the mode key, a focus loss or a character switch with the button held, the Mag-Lock Cybernetic Leg, the 1.0.4 health key shortcut, the 1.0.6 Steam Cannon Arm Prosthetic, the 1.0.6 research gates (Medic Arm, Security Arm, Regenerator, Immuno-Enhancer) in a new campaign, their store sales, and several other parts listed in [docs/reference.md](docs/reference.md#tested-in-game).
- Multiplayer has not been played.
- The in-game check list is [TESTING.md](TESTING.md).

## Compatibility

- The utility arm part and the DLC weapon arms override some DLC items, so another mod that overrides the same items conflicts with this one; only one version can be active, and the load order decides which. The list of overridden items is in [docs/reference.md](docs/reference.md#compatibility).
- The medic arms, the Diver's Arm, the Security Arm, the Steam Cannon Arm Prosthetic, the three eye prosthetics, the seven chest and throat implants, the scooter leg and the Mag-Lock leg are new items. They override no game or DLC item, text or research file, so they work next to other mods. You can wear any of the arms on either side, together with another prosthetic arm.
- Since 1.0.6 the mod adds three research unlocks of its own (`prostheticsplus_medicalimplants`, `prostheticsplus_medicarm`, `prostheticsplus_securityarm`): the DLC's Sterile Facilities research now also unlocks the Subdermal Regenerator and the Subdermal Immuno-Enhancer, Cybernetic Enhancement the Medic Arm, and Combat Cybernetics the Security Arm. They replace none of the DLC's unlocks. With LuaCs, a campaign that finished one of these researches before 1.0.6 learns its recipes at the next round start, through a hidden event of the mod's own (run in game on 2026-12-16). Without LuaCs such a campaign cannot craft these items and must buy them. Outside a campaign nothing unlocks them. This takes away recipes that 1.0.4 players have now: the Medic Arm, the Security Arm and the Immuno-Enhancer.
- **Don't enable Utility Arm Plus or Medic Arm next to this mod**: it already contains both.
- Every player needs the mod in multiplayer. Removing the mod and multiplayer details are in [docs/reference.md](docs/reference.md).

## Documentation

Player-facing guides live in [the wiki](docs/wiki/Home.md):

- [Home](docs/wiki/Home.md) — overview and index
- [Utility Arm](docs/wiki/Utility-Arm.md) — plasma cutter, crowbar, flashlight, and saved-arm upgrades
- [Medic Arm](docs/wiki/Medic-Arm.md) — Medic Arm, Advanced Medic Arm, bone saw surgery, syringe guns, and pouch
- [Diver's Arm](docs/wiki/Divers-Arm.md) — harpoon gun, gun slot, diving knife, wrist sonar, and flare launcher
- [Security Arm](docs/wiki/Security-Arm.md) — stun baton and one-handed weapon mount
- [Descendant Arms](docs/wiki/Descendant-Arms.md) — the DLC's Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms with a flashlight mode, and a bare hand on the first three, and the new Steam Cannon Arm Prosthetic
- [Tool Wheel](docs/wiki/Tool-Wheel.md) — radial tool wheel, automatic hand, and arm in front
- [Arm Light and Battery](docs/wiki/Arm-Light-and-Battery.md) — flashlight mode, tool beams and glows, and one battery per arm
- [Quality](docs/wiki/Quality.md) — arm quality levels, scaling, and `pp_armquality`
- [Eyes](docs/wiki/Eyes.md) — Ocular Thermal Illuminators, Ocular Medical Scanners and Ocular Omni-Peepers
- [Leg](docs/wiki/Leg.md) — Cybernetic Descendant Scooter Leg and Mag-Lock Cybernetic Leg
- [Chest Implants](docs/wiki/Chest-Implants.md) — Subdermal Body Armor, Subdermal Descendant Armor, Integrated Safety Harness, harness cap, and the medical implants (Subdermal Regenerator, Subdermal Immuno-Enhancer, Tracheal Calyxanide Infuser, Subdermal Panacea Weave)
- [Install and Multiplayer](docs/wiki/Install-and-Multiplayer.md) — requirements, LuaCs breakdown, commands, compatibility, and multiplayer
- [Balance](docs/wiki/Balance.md) — full comparison against vanilla and Home & Harbor DLC items

## For developers

The code layout, the Lua, lint and XML check commands and the Workshop publishing notes are in [docs/development.md](docs/development.md); the full reference for every arm and feature is [docs/reference.md](docs/reference.md). Run the Lua tests with `lua tests/run_tests.lua`, the other tests with `python -m unittest discover -s tests -p "test_*.py"`, and lint with `luacheck ProstheticsPlus/Lua tests/run_tests.lua tests/lua`. Coding standards: [STANDARDS.md](STANDARDS.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## License

MIT, see [LICENSE](LICENSE). The MIT license covers this mod's code and XML. The mod ships no art: it uses the Home & Harbor DLC's arm, eye, leg and Descendant armor art, the game's Cybernetic Leg, body armor, safety harness, crowbar, bone saw, syringe gun, harpoon gun, diving knife, handheld sonar, flare and flashlight art, the Plastiseal, antibiotics, Calyxanide and Antibiotic Glue icons and, for the tool wheel, the game's own interface art, fonts and item icons, all from your own install. The Workshop preview image in `docs/workshop/previews/` is drawn from the DLC's arm, eye, leg and Descendant armor art and the game's body armor and safety harness icons, which belong to their owner; it is not part of the mod package and not covered by the MIT license.

<sub>🤖 Generated with [Claude Code](https://claude.com/claude-code), built with [Orc-istration](https://github.com/Co0pDawg/Orc-istration) 🧌 in [Orca ADE](https://github.com/stablyai/orca) 🐋</sub>

# Prosthetics Plus: reference

The full reference for every arm, implant and feature, moved out of the README. The player guides are in [the wiki](wiki/Home.md).

## Features in full

A Barotrauma mod for the Home & Harbor DLC's arm prosthetics:

- the DLC's **Utility Arm** gets three more tools, a **plasma cutter**, a **crowbar** and a **flashlight**;
- a new **Medic Arm**, with a **bone saw**, a **syringe gun** and a **medicine pouch**, and the **Advanced Medic Arm**, made from a Medic Arm and an advanced syringe gun, with the advanced syringe gun instead;
- a new **Diver's Arm**, made from the DLC's Harpoon Gun Arm, a diving knife and a handheld sonar: the harpoon arm with a hand, and a **harpoon gun**, a **diving knife**, a **wrist-mounted sonar** and a [flare launcher](#the-flare-launcher);
- a new **Security Arm**, with a **stun baton** and, with LuaCs, a [mount for one one-handed weapon](#the-weapon-mount) that becomes its mode 2, before the flashlight;
- five of the DLC's weapon arms, the [Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms](#descendant-arms), get the flashlight mode, and the first three a **bare hand**;
- a new [Steam Cannon Arm Prosthetic](#steam-cannon-arm), the mod's Flamer Arm rebuilt around a vanilla Prototype Steam Cannon (1.0.6);
- three new eye prosthetics, the [Ocular Thermal Illuminators](#ocular-thermal-illuminators) (the DLC's flashlight eyes and thermal eyes in one), the [Ocular Medical Scanners](#ocular-medical-scanners) (a health scanner in the eye slot) and the [Ocular Omni-Peepers](#ocular-omni-peepers) (those two in one), and two new legs, the [Cybernetic Descendant Scooter Leg](#cybernetic-descendant-scooter-leg) (the DLC's Descendant leg with the scooter leg's motor) and the [Mag-Lock Cybernetic Leg](#mag-lock-cybernetic-leg) (the vanilla leg with a battery slot; with LuaCs it keeps you on your feet when the submarine is hit);
- three [chest implants](#chest-implants), the vanilla Body Armor, the DLC's Descendant Body Armor and the vanilla Safety Harness worn as implants in the health interface slot, with two thirds of the original's protection (with LuaCs, the [harness cap](#the-harness-cap) holds the harness implant and a worn Safety Harness at 95% flow resistance together);
- four [medical implants](#medical-implants) for the same slot: the **Subdermal Regenerator** (slow healing of wounds, bleeding and burns), the **Subdermal Immuno-Enhancer** (clears infected wounds and keeps up husk resistance, with a slight alcohol sensitivity), the **Tracheal Calyxanide Infuser** (husk immunity) and the **Subdermal Panacea Weave** (the Infuser and the Immuno-Enhancer in one);
- every arm of the mod has a [flashlight mode](#arm-light) as its last mode (on the Security Arm too, after a mounted weapon since 1.0.6; on the Diver's Arm, the last before its flare launcher; mode 2 on the DLC's weapon arms): a flashlight in the arm's hand that holds a battery;
- with LuaCs: [arms from an existing save](#arms-from-an-existing-save) get the tools their arm gained since (every arm of the mod), the Diver's Arm's [flare launcher](#the-flare-launcher) fires its flares, an [automatic hand](#automatic-hand) on every arm of the mod, [surgery with the medic arm's saw](#surgery-with-the-medic-arms-saw), a [tool wheel](#tool-wheel) to pick any arm's mode directly, and the [arm light](#arm-light): a beam (or a glow) on the tool in the arm's hand, switched from the tool wheel and fed by the arm's battery, [one battery per arm](#one-battery-per-arm) for the flashlight, the stun baton, the sonar and the coil-rifle mode, costing less on a better arm, and the [arm in front](#arm-in-front): while you wear an arm prosthetic, your left arm is drawn in front of the body while you face right and your right arm while you face left, and the [health key shortcut](#health-key-shortcut): Shift + the health key opens the health window straight on Augments and prostheses;
- with LuaCs, an [arm check window](#arm-check) (Alt + an arm's mode key, or F9) shows the tanks and batteries in your arms and swaps them;
- with LuaCs, [bots change a low battery in their leg](#bots-and-leg-batteries) for a spare they carry;
- every arm of the mod has a [quality](#quality) level, which the fabricator can raise from the maker's skill and talents; with LuaCs its tools take it, a [console command](#setting-an-arms-quality) sets it, and the Diver's Arm's harpoon gun gets [a slot](#the-gun-slot) for a real Harpoon Gun or Harpoon Coil-Rifle whose quality (and, for the coil-rifle, firing and look) it takes.

## Tested in game

**Tested in game:** on 2026-12-10 (single player, Barotrauma 1.15.38.1, version 1.0.3) the changed Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms and their quality bonus, the three armor and harness chest implants, the flare launcher, the tool wheel, the automatic hand and the arm light were run with no fault found. Before that, the utility arm part was played through on Barotrauma 1.15.34.1 in single player, with no issues found; multiplayer has not been played yet. The medic arm part was run in game once: that build showed one fault, the bone saw floating past the end of the arm, which this version fixes. The first tool wheel was run once in single player on a Medic Arm: holding the key opened it and a mode could be picked. The forearm light of an earlier build was run once in single player: the tool wheel's light slice switched it (that light was then replaced, see [Arm light](#arm-light)). The beams that replaced it were run once in single player: the switch lit every tool, but on the crowbar, bone saw, diving knife and handheld sonar the beam flailed around with the tool, and on the tools that hang down it pointed down, so those tools now glow instead. The new saw placement, the Advanced Medic Arm and its always-on health scanner, the hidden hand in syringe gun mode, the automatic hand on the medic arms, the new look of the tool wheel, most of the Diver's Arm, the Security Arm and its weapon mount, the DLC weapon arms' bare hand and flashlight modes, arm quality and the Diver's Arm gun slot, the rest of the light (the flashlight mode, the glow, the battery drain, the wheel switch in multiplayer, utility arms gaining the flashlight), one battery per arm and its cost by quality, the Diver's Arm's flare launcher, the upgrade step on the medic arms, the Diver's Arm and the Security Arm, the `pp_armquality` command, the two eye prosthetics, the chest implants and the scooter leg have not been run in game yet. The arm in front was run once in single player on 2026-12-07, in its first direction (it exchanged the arms while facing left), with a left-arm prosthetic: the exchange happened on turning and no error line appeared. It was then asked for the other way round; this flipped version is seen in the owner's 1.0.7 screenshots of 2026-12-22 and 2026-12-23 (standing, both arms worn, a two-handed item held), and the owner wants it kept as it is; one-handed held items have not been checked in game. On 2026-12-13 (single player, build 6d4a6d0, the implants spawned) the four medical implants' effects were run: the Subdermal Regenerator, the Subdermal Immuno-Enhancer, the Tracheal Calyxanide Infuser and the Subdermal Panacea Weave treated the afflictions as described, with no fault found; crafting or deconstructing any of them, the Infuser's and the Weave's port position, and multiplayer were not run. The other items new in 1.0.4, the Ocular Omni-Peepers and the Mag-Lock Cybernetic Leg, have not been run in game, nor have the 1.0.4 glow on the Utility Arm's screwdriver and wrench and the 1.0.4 [health key shortcut](#health-key-shortcut). On 2026-12-16 (1.0.6, build 7a32e6b) the Security Arm's gun slot, the gun's place before the flashlight, the gun beam, taking the gun out with the flashlight in the hand, and the [research step](#research-gates) at a round start were run with no fault found, reported as a whole, not step by step. Not reported for 1.0.6: the [Steam Cannon Arm](#steam-cannon-arm), the arm's [glow in the bare hand](#arm-light), the research gates in a new campaign, and the store sales. 1.0.7: the tool wheel on a mouse button and the light slice's indicator light icon were run in game by the owner on 2026-12-18 and worked (click, hold, Shift + the button, the keyboard keys, the icon lit, unlit and with no battery); the cases of a menu or the health window open, the mouse wheel as the mode key, a focus loss, a character switch with the button held, and multiplayer are not run. 1.0.9: the [bots' leg batteries](#bots-and-leg-batteries) have not been run in game. [TESTING.md](../TESTING.md) is the in-game check list.

## The arms

| Arm | Modes |
|---|---|
| **Utility Arm** (the DLC's, changed by this mod) | 0 bare hand, 1 screwdriver, 2 wrench, 3 welding tool, 4 **plasma cutter**, 5 **crowbar**, 6 **flashlight** |
| **Medic Arm** (new) | 0 bare hand, 1 **bone saw**, 2 **syringe gun**, 3 **medicine pouch**, 4 **flashlight** |
| **Advanced Medic Arm** (new) | 0 bare hand, 1 **bone saw**, 2 **advanced syringe gun**, 3 **medicine pouch**, 4 **flashlight** |
| **Diver's Arm** (new) | 0 bare hand, 1 **harpoon gun**, 2 **diving knife**, 3 **wrist sonar**, 4 **flashlight**, 5 **flare launcher** |
| **Security Arm** (new) | 0 bare hand, 1 **stun baton**, 2 **flashlight**; with LuaCs and a one-handed weapon mounted: 2 **the weapon**, 3 **flashlight** |
| **Flamer Arm**, **HMG Arm**, **Kinetic Hammer** (the DLC's, changed by this mod) | 0 **bare hand**, 1 the arm's weapon, 2 **flashlight** (see [Descendant arms](#descendant-arms)) |
| **Armblade**, **Propulsion Arm** (the DLC's, changed by this mod) | 0 bare hand, 1 armblade or propulsor, 2 **flashlight** |
| **Steam Cannon Arm Prosthetic** (new in 1.0.6) | 0 **bare hand**, 1 **steam cannon**, 2 **flashlight** (see [Steam Cannon Arm](#steam-cannon-arm)) |

You switch modes with an arm's mode keys, as with the DLC arms: the previous and next fire mode keys, one key for each arm (by default **N** for the left arm and **M** for the right arm). With LuaCs you can also hold **Shift** and press the key to put the arm's tool away (back to the bare hand), or hold the key to pick a mode from the [tool wheel](#tool-wheel). An arm's tools are part of the arm: you can't drop or sell them, and they disappear if they ever end up outside the arm.

## Requirements

- Barotrauma **1.15.40.0 or newer** with the **Home & Harbor** DLC. The mod uses the DLC's arm art and needs the DLC to load.
- **Keep Prosthetics Plus above Home & Harbor** in the mod list. The mod's filelist declares the DLC as a dependency (`<Dependency ... steamappids="3714450" isoptional="false" order="Above" />`), because its research unlock (`Research/recipeunlocks.xml`) is a content type the DLC's plugin adds. The game loads the list from the bottom up, so the DLC's plugin is loaded first (`ContentPackageManager.cs:189-205`). With the game's auto order setting on, it puts the mod above the DLC by itself (`ContentPackageManager.cs:236-262`). With auto order off and the DLC above the mod, the unlock file loads before its type exists and the game refuses the whole mod (`DynamicallyLoadedFile.cs:56-80`). Read from the game's source, not run in game.
- Optional: **Lua For Barotrauma (LuaCs)**, Workshop id 2559634234, Lua only ("Enable CSharp" can stay off). Everything else works without it. It is needed for:
  - upgrading arms that were already in a save (on the server, or your own game in single player); without it every new arm still has all its modes, while arms already in your save keep the modes they had;
  - firing the Diver's Arm's [flare launcher](#the-flare-launcher) (the server, or your own game in single player); without it the launcher loads and unloads flares but fires nothing;
  - the arms' [automatic hand](#automatic-hand) (server and single player); without it, switch to the bare hand before picking things up, as in the DLC;
  - [surgery with the medic arm's saw](#surgery-with-the-medic-arms-saw) (your own game); without it, keep a vanilla bone saw for surgery;
  - the [tool wheel](#tool-wheel) (your own game); without it the mode keys cycle as usual;
  - the [arm light](#arm-light)'s beams and glows on the tools, the arm's own glow in the bare hand, and their switch (the server, or your own game in single player, and the wheel on your own game); without it only the flashlight mode lights;
  - the [research step](#research-gates) (the server, or your own game in single player); without it a campaign that finished Sterile Facilities, Cybernetic Enhancement or Combat Cybernetics before 1.0.6 can't craft the items 1.0.6 put behind that research and must buy them;
  - the Security Arm's [weapon mount](#the-weapon-mount) (your own game in single player; in multiplayer the server and your game); without it the Security Arm has its stun baton and flashlight only, and a weapon already mounted stays a mode but can't be taken out until LuaCs is back;
  - the [arm in front](#arm-in-front) (your own game); without it the game draws the left arm behind the body whichever way you face;
  - the [arm check](#arm-check) window (your own game; in multiplayer the server too for its buttons); without it, change a tank or battery with its tool in the hand;
  - the [health key shortcut](#health-key-shortcut) (your own game); without it, tick **Augments and prostheses** in the health window yourself;
  - the [harness cap](#the-harness-cap) (the server and every player's game); without it the harness implant and a worn Safety Harness together reach the game's 100% flow resistance;
  - the [Mag-Lock leg](#mag-lock-cybernetic-leg)'s hold on the deck (the server and every player's game); without it the Mag-Lock leg is a plain Cybernetic Leg with an unused battery slot;
  - the [bots' leg batteries](#bots-and-leg-batteries) (the server, or your own game in single player); without it a bot never changes the battery in its leg;
  - [arm quality](#quality) (the server and every player's game) and its `pp_armquality` command; without it tools keep the quality level they already have (normal for a new arm's tools), the Diver's Arm gun slot takes nothing, and after a load a gun that was stored in it no longer fits: the game leaves it out of the slot (an arm in a cabinet or on the floor, `ItemContainer.cs:1190-1216`) or, on an arm you wear or carry, finds no place for it (`Character.cs:6048-6131`; the duffel bag it spawns takes only small items, `Content/Items/Jobgear/misc.xml:49`), so the stored gun may be lost: take it out before turning LuaCs off; the arm's gun keeps the quality it last had.

## Utility Arm

The DLC's arm keeps its screwdriver, wrench and welding tool, and gets three more modes:

| Mode | Tool |
|---|---|
| 4 | **Plasma cutter**: looks like the arm's welding tool, with the plasma cutter's purple flame. It cuts walls and unwelds doors like a vanilla plasma cutter, and needs an **oxygen tank** inside, just as the vanilla one does. Never put a welding fuel tank in it: as with the vanilla plasma cutter, a welding fuel tank explodes when you use the cutter. |
| 5 | **Crowbar**: a small crowbar that pops out into the arm's hand; the hand stays visible, gripping it. It pries open unpowered doors, like a vanilla crowbar. |
| 6 | **Flashlight**: the [arm light](#arm-light)'s flashlight, in the arm's visible hand. It holds a battery cell. |

The DLC's worn utility arm (`utilityarmprosthetic_damaged`) is a variant of the arm, so it gets the seven modes too. The arm's description lists all six tools. The arm's own welding tool is the DLC's, overridden only to carry the [arm light](#arm-light)'s beam and to keep the vanilla welding tool's [quality](#quality) stats. Its screwdriver and wrench are the DLC's too, overridden only to carry the arm light's glow and the small body it needs.

The arm's recipe is the DLC's (a Descendant fabricator, once researched) with one addition: it asks for **mechanical 50**, so the arm can get a [quality](#quality) level. Anyone can still make it; at mechanical 50 it takes the DLC's time, more skill is faster and less is much slower.

### Arms from an existing save

The game puts an arm's tools in it only once, when the arm is first made, so arms saved before you enabled the mod, or before a version that gave the arm a new tool, have no room for the new tools by themselves. With LuaCs, the mod adds them within a couple of seconds of the round starting, wherever the arm is. This is done for every arm of the mod:

| Arm | Tools it always had | Tools added to an older arm, each in its own mode |
|---|---|---|
| Utility Arm (and the DLC's worn one) | screwdriver, wrench, welding tool | plasma cutter (4), crowbar (5), flashlight (6) |
| Medic Arm, Advanced Medic Arm | bone saw, syringe gun (advanced on the Advanced Medic Arm), pouch | flashlight (4) |
| Diver's Arm | harpoon gun, diving knife, sonar | flashlight (4), flare launcher (5) |
| Security Arm | stun baton | flashlight (2); a mounted weapon stays mounted, before the flashlight |
| The DLC's Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms | their one weapon | flashlight (2); what the weapon holds is not touched |

- An arm saved before the mod was enabled (three DLC tools) gets the plasma cutter, the crowbar and the flashlight. An arm saved by an earlier version of this mod (five tools) gets the flashlight as its sixth tool. A Diver's Arm saved before the flare launcher (four tools) gets it as mode 5; the modes it had keep their numbers.
- An arm in bare hand mode, or not worn, simply gets the tools.
- A worn arm with a tool out is switched to the bare hand for a moment, gets the tools, and is then switched back to the tool you had out. If that does not work (the console says `a tool is out of the arm; ...`), switch to the bare hand yourself and it is upgraded then.

The console (F3) shows `[ProstheticsPlus] utilityarmprosthetic #<id>: added plasma cutter, crowbar and flashlight; ...` (or `added flashlight; ...`), ending with either `the new modes are ready.` (cycle to the new modes right away) or `the new modes appear after the next save and reload.` (save, quit to the menu and load the save again). For the other arms the line names the arm and its new tools the same way (`diverarmprosthetic #<id>: added flare launcher; ...`). An arm that already has all its tools is never given more, even when one of its new tools is the one in your hand. A Security Arm with its mounted weapon out in the hand waits until the weapon is back in the arm (the console says `a tool is out of the arm; ...`).

## Automatic hand

With LuaCs, every arm of the mod (the Utility Arm and the DLC's worn utility arm, the Medic Arm, the Advanced Medic Arm, the Diver's Arm and the Security Arm, its mounted weapon included, the DLC's five [weapon arms](#descendant-arms) and the [Steam Cannon Arm](#steam-cannon-arm)) gets out of the way when you pick something up. If you try to pick up something that needs the arm's hand (a crate, or a one-handed item when your other hand is full) while one of the arm's tools is out, the arm stows the tool, you pick the item up, and once that hand is free again (you put the item down or away) the arm switches back to the tool you had out. In single player, taking such an item out of a container (double-clicking a crate or an ammo box in a deconstructor, a fabricator, a cabinet or an ammo shelf), dragging an item onto either hand slot in your inventory, or equipping one from the quick-use buttons, stows the tool the same way. Taking from a container was added after it was found missing in play; the fix has not been run in game.

- Only the arm whose tool is in the way stows it: a crude arm blade or another mod's prosthetic, and the mod's arm on the other side when the item does not need that hand, keep their tools out.
- It does nothing for bots, for items that would have gone somewhere else anyway (a free inventory slot, your other hand, or a diving suit you wear with Select, which goes in the suit slot), and for handcuffs, which keep their vanilla handling. A diving suit you *carry* with Use needs both hands, so the arm stows its tool for it and takes it back when you put the suit down.
- With one of the mod's arms on each side (any two of them), picking a one-handed item up from the floor frees one hand only (the other arm keeps its tool); something that needs both hands, like a crate, frees both. Dragging a one-handed item onto a hand slot, or equipping it from the quick-use buttons, stows both arms; the one that was not needed comes back a moment later.
- Dragging an item onto a held tool that can take it still puts it into the tool, as in the DLC: an oxygen tank onto the held plasma cutter, a fuel tank onto the held welding tool, syringes onto a medic arm's held syringe gun (either gun), medicine onto the held medicine pouch, spears onto the Diver's Arm's held harpoon gun, a battery onto its held sonar, onto the Security Arm's held stun baton or onto any arm's held flashlight. Something the tool cannot take, such as a bone saw onto the pouch, stows the tool instead.
- [Surgery with the medic arm's saw](#surgery-with-the-medic-arms-saw) is not a pickup: double-clicking the held saw never stows it. The Advanced Medic Arm's scanner is part of the arm, not a tool, so it never gets in the way; the flashlight is a tool like the others.
- The switch back is only for a character you control: if you switch to another crew member while carrying, the first character's arm stays in the bare hand.
- If another mod's own pickup fix has already put the item in your hands, the arm leaves its tool out.
- If you pick a mode yourself while carrying, take the arm off, or die, the arm stays as you left it. A new round, or a save and reload while you carry the item, also forgets the switch back; the arm then stays in the bare hand until you pick a mode.
- **Multiplayer:** the server handles picking things up from the floor, so that works for every player and every arm of the mod when the server has LuaCs and the mod. Dragging an item onto the arm's hand slot, or the quick-use equip, works in single player only for now: in multiplayer your game decides those first, and the server would refuse a tool that only your game had stowed, so the mod leaves them as in the DLC (switch to the bare hand first).
- The console says `[ProstheticsPlus] auto hand on` at load. If something in the game does not behave as the mod expects, it says `auto hand off: <reason>` once and turns only this feature off; upgrading old arms keeps working.
- Upgrading [arms from an existing save](#arms-from-an-existing-save) is a separate step; it works on every arm of the mod.

## Medic Arm

The medic's version of the DLC's Utility Arm. It looks like the DLC's arm blade with a pale green tint.

### Wearing it

Like every prosthesis, the arm goes on only where that forearm and hand are missing: the game refuses a prosthesis on an intact limb. Once the arm has been lost (or amputated with a bone saw), open the health window, tick **Augments and prostheses**, and drag the Medic Arm onto the empty arm slot.

### Modes

| Mode | Tool |
|---|---|
| 0 | Bare hand |
| 1 | **Bone saw**: comes out of the wrist and is held like the arm blade's extended blade. Its handle sits back inside the forearm, with no gap at the wrist. On the right arm the forearm covers the handle; on the left arm the game draws a held item in front of the arm, so the handle shows over the forearm. You can swing it as a melee tool, like a vanilla bone saw. With LuaCs you can also use it for [surgery](#surgery-with-the-medic-arms-saw); without LuaCs, keep a vanilla bone saw for that. |
| 2 | **Syringe gun**: a small, one-handed regular syringe gun. The arm's hand is hidden in this mode and the gun is held by its pistol grip, so its back end reaches over the end of the forearm, the way the DLC's harpoon gun arm mounts its gun. It needs the same skills as the vanilla one. |
| 3 | **Medicine pouch**: the arm's hand holds a pouch with one slot for medicine. In the inventory it shows the game's belt-of-pouches icon (the toolbelt's and medicine belt's). |
| 4 | **Flashlight**: the [arm light](#arm-light)'s flashlight, in the arm's hand. |

With LuaCs, a Medic Arm saved before the flashlight (three tools) gets it as mode 4 from the [upgrade step](#arms-from-an-existing-save).

### Getting one

- **Buy it** from the Descendants' medical merchant, at a base price of 700 marks (the store adjusts it), with at least 20 reputation with the Descendants. The merchant stocks at least two.
- **Fabricate it** at a Descendant fabricator from 3 titanium-aluminium alloy, 2 plastic and 2 rubber, once the Home & Harbor **Cybernetic Enhancement** research is done (since 1.0.6, [Research gates](#research-gates)). Anyone can make it then. The recipe's base time is 20 seconds; the game divides it by the fabricator's speed and by a skill factor (`Fabricator.cs:861-889`). At **medical 50** the skill factor is 1, so a Descendant fabricator on a submarine (speed 1.2) takes about 17 seconds and one in an outpost (speed 5.0, `DescendantDevices.xml`) about 4 seconds. More skill makes it faster, up to twice as fast at medical 150. Below 50 it is much slower: about 4 times at medical 49 and 16 times at medical 0 (about 4.5 minutes on a submarine, about 1 minute in an outpost). Fabricator upgrades and talents speed it up further.
- Deconstructing the arm gives 2 titanium-aluminium alloy and 1 plastic. Empty the pouch and the syringe gun, and take the battery out of the flashlight, first. By the game's code, deconstructing or selling the arm destroys what its tools hold along with the arm: both remove the arm with `EntitySpawner.AddItemToRemoveQueue`, which removes everything inside it too (`EntitySpawner.cs:399-414`; deconstructing: `Deconstructor.cs:352-367`; selling: the shared `CargoManager.cs:539-545` lets the arm be sold with its tools inside, then the client `CargoManager.cs:183` and server `CargoManager.cs:58` remove it).
- The arm never shows up as loot: that is on purpose (the DLC's utility arm can turn up in Descendant medical cabinets; the Medic Arm is bought or made).

### Advanced Medic Arm

The Medic Arm with the **advanced syringe gun** in mode 2 instead of the regular one, and a **health scanner that is always on**. Everything else is the same: the bare hand, the bone saw (surgery included), the medicine pouch, how you wear it and switch modes. It is tinted pale blue, so you can tell it from the pale green Medic Arm in your inventory and on your arm.

- **Health scanner:** while you wear the arm, in every mode, you see the health of people near your cursor, as with the vanilla health scanner or the advanced syringe gun in your hand (same range, 500), and the screen has the scanner's faint green edge glow, as with the vanilla headset. It needs no battery. It goes away when you take the arm off; the regular Medic Arm has none.
- **The advanced syringe gun** in the arm works like the vanilla one, one-handed: two syringe slots of up to 8 each and the same skills (weapons 30, medical 50). Its own scanner is left out, since the arm's is already on; the arm's hand is hidden in this mode, as on the Medic Arm.
- **Make it** at a **medical fabricator** from one **Medic Arm** and one **Advanced Syringe Gun**. Base time 20 seconds, with the same skill factor as the Medic Arm (1 at medical 50, faster above, much slower below). No research of its own is needed (the Medic Arm it takes needs Cybernetic Enhancement or is bought), but the advanced syringe gun is a doctor talent item, so you need one first: this recipe does not give you one.
- **Both ingredients must be undamaged.** A recipe ingredient must be at full condition unless the recipe says otherwise (`ItemPrefab.cs:322-323`).
- **Empty the ingredients first.** By the game's code (`Fabricator.cs:442-458`, `EntitySpawner.cs:399-414`): the Medic Arm's tools are destroyed with the arm, together with the medicine in its pouch and the syringes in its syringe gun. Syringes loaded in the Advanced Syringe Gun drop loose at the fabricator.
- **A worn Medic Arm counts as an ingredient.** The fabricator also takes ingredients from your own inventory, prosthetic slots included (`Fabricator.cs:938-942`, `Inventory.cs:357`), so it may take the arm you are wearing. Put the arm you want to use in the fabricator's input slots, which it uses first (`Fabricator.cs:972-991`), or take your worn arm off first.
- **Deconstructing** it (15 seconds) gives back one Medic Arm, with a fresh bone saw, regular syringe gun and pouch. The advanced syringe gun is not returned. Empty the pouch and the gun first, as for the Medic Arm.
- **No store sells it.** You can sell it, at a base price of 1000 marks (the Medic Arm's 700 plus the advanced gun's 310, rounded down; the store adjusts it).
- Like the Medic Arm, it never shows up as loot.

### Loading the syringe gun and the pouch

While the gun or the pouch is out, its slot shows next to the arm's hand slot, the same way a held welding tool shows its fuel slot.

- **Syringe gun:** drag syringes into its slot, up to a stack of 4, as with the vanilla gun.
- **Medicine pouch:** drag medicine into its slot: bandages, syringes and anything else the game tags as medical or chemical, as one stack, up to the game's stack size for that item. Tools and weapons don't fit. Medicine stays in the pouch when you switch modes or take the arm off. In the hand the pouch shows the game's belt-of-pouches icon in the hand slot (the pouch itself stays invisible in the hand). Its own slot shows the medicine.

### Arm light

Every arm of the mod (the utility arm and the DLC's worn utility arm, both medic arms, the Diver's Arm, the Security Arm, the five [DLC weapon arms](#descendant-arms), the Steam Cannon Arm) has the same light, in three parts. There is no panel on the screen.

- **Flashlight mode** (the arm's last built-in mode: 6 on the utility arm, 2 on the Security Arm (3 with a weapon mounted) and the DLC weapon arms, 4 on the others): a flashlight in the arm's hand, as bright as a vanilla flashlight (range 800) and working the same way: it shines while it is in the hand and has a charged battery, and uses the battery while it is in the hand (0.2 of a battery's 100 per second, about 8 minutes on a full battery cell). **Load it** by dragging a battery cell onto the held flashlight, as onto a held welding tool; swap it the same way. The arm comes with an empty flashlight. Needs no LuaCs.
- **Beams on the aimed tools** (needs LuaCs): with the light **switched on**, the welding tool, plasma cutter, syringe guns, harpoon gun, flare launcher, flamer, HMG and steam cannon in the arm's hand shine a beam along their own aim, as a flashlight mounted on a gun does. It points where the tool points, also while you aim and use it. The beam is the flashlight's cone at 60% of its range (480), so the flashlight mode stays the stronger light. It runs on **the arm's battery**, the cell in the arm's flashlight (which stays in the arm while another tool is out; see [One battery per arm](#one-battery-per-arm)), and uses it at the flashlight's own rate while it shines. With no battery, or an empty one, the beam stays off; put a charged battery back in the flashlight and the beam comes back without switching it again. The beam starts at the middle of the tool, ahead of the hand on most tools, not at its tip.
- **A glow on the tools that swing or hang** (needs LuaCs): the screwdriver, wrench, crowbar, bone saw, medicine pouch, diving knife, handheld sonar, stun baton, kinetic hammer, armblade and propulsor light a short round glow around the hand instead, because a beam on a tool that swings or hangs points wherever the tool does (run in game, it flailed around with the tool and pointed at the floor). The glow is as large as a diving suit helmet's light (200) and works like the beam: same switch, same battery (in the stun baton or the sonar while it is out), same rate. The DLC's screwdriver and wrench have no body in the game, and a light on a tool without one never shines (`LightComponent.cs:445-451`), so this mod gives each a tiny one (1 by 1) to shine from; the arm still draws them as before. New in 1.0.4 and not run in game: [TESTING.md](../TESTING.md) rows L6 and L6b check where their glow sits and a repair with each.
- **The arm glows in the bare hand** (needs LuaCs, new in 1.0.6): with the light switched on and none of the arm's tools in its hand, the arm itself gives off the same short round glow (200), from the forearm of the side you wear it on. It works the same: same switch, same battery in the arm's flashlight, same rate. It also glows while you carry something in that hand (a crate, a gun you picked up while the [automatic hand](#automatic-hand) put the tool away). Take a tool out and the glow goes out while the tool lights; put it away and the glow comes back. In flashlight mode only the flashlight shines. Each arm carries a glow in each of its two forearm pictures, and the game gives a body to shine from only to the side you wear (`Wearable.cs:311-313`, `:342-344`), so only that side lights. An arm from an older save gets the glow with no upgrade step: a saved item keeps the parts of the item that its save lacks (`Item.cs:4759`, `:4801-4804`). The glow offers no in-game editing panel (`allowingameediting="false"`). Read from the game's source (1.15.40.0), not run in game.
- **If the arm light stops** (the console says `[ProstheticsPlus] arm light off: ...`), the light slice stays on the wheel, off and dimmed with **not available**, and does nothing until the next game start. The beams and glows it lit are put out.
- **A weapon mounted on a Security Arm** (needs LuaCs, new in 1.0.6): with the light switched on, a mounted gun out in the arm's hand (revolver, stun gun, machine pistol, alien pistol, Gloop Lobber) shines the beam (480) along the gun's aim. The arm carries that beam itself and the mod gives it the gun's body to shine from (`LightComponent.cs:445`), so it follows the gun. A mounted diving knife, Europan Handshake or ceremonial sword out gets the arm's round glow, as the bare hand. Same switch, battery and rate. Put away, unmounted or dropped, the beam goes out. In multiplayer each player's game gives the beam the gun's body itself. If only the beam fails, the console says `arm light gun beam off: ...` once and the rest of the light works on. The gun beam was run in game by the owner on 2026-12-16 with no fault found (not reported for each gun or side); the glow on a mounted knife or sword was not reported.
- **Switch it** with the [tool wheel](#tool-wheel)'s light slice (hold the arm's mode key and pick the round indicator light icon). The slice reads **Light: on** or **Light: off** and switches whether the arm's tools, or the arm in the bare hand, shine. With no charged arm battery the slice is dimmed and says **no battery**, and it still switches. Each arm has its own switch.
- **Empty the flashlight first**: the battery in an arm's flashlight is destroyed with the arm when you deconstruct or sell it (the arm and everything inside it are removed together, `EntitySpawner.cs:399-414`), and lost with the flashlight when the mod is removed. Take it out in flashlight mode first.
- **The switch is not kept**: it starts off, and goes off when you take the arm off, when you die, at the end of a round and when a save is loaded. Switching tools or going to the bare hand keeps it. A glow or beam left on in a save is put out at round start.

| Light | Range | Power |
|---|---|---|
| Flashlight (held, or the arm's flashlight mode) | 800 | its battery |
| **Arm beam** (an aimed tool in the arm's hand, switched on) | 480 | the arm's battery |
| **Arm glow** (a swinging or hanging tool in the arm's hand, switched on) | 200 | the arm's battery |
| **The arm's own glow** (the bare hand, switched on) | 200 | the arm's battery |
| Diving suit helmet light | 200 | none (the suit powers it) |

#### One battery per arm

Needs LuaCs. Each arm has one battery: the cell in its flashlight. It feeds the flashlight mode, the beams and glows, the Diver's Arm's [coil-rifle mode](#the-gun-slot), and the two tools that need a battery of their own in vanilla, the Security Arm's **stun baton** and the Diver's Arm's **wrist sonar**.

- **The cell moves with the mode:** switch to the baton or the sonar and the cell goes from the flashlight into it (a moment after the switch); switch away (mode key, tool wheel, Shift + mode key, the automatic hand putting the tool away, taking the arm off) and it goes back into the flashlight. The tool then uses it as the vanilla tool uses its own cell.
- **Nothing goes into a taken slot:** a baton or sonar that already holds a cell (a save from before this, or one you put in) uses its own, and nothing is moved into it. When the mode leaves the tool, its cell goes to the flashlight only if the flashlight is empty; otherwise it stays in the tool. No cell is ever dropped, spawned or deleted.
- **At the end of a round** the tool in the hand stays there with its cell, as the game keeps it across a save; the cell goes back at the next switch.
- **A better arm uses less battery** per baton hit, sonar ping or coil shot: the share of the vanilla cost by the arm's own quality level. The flashlight's and the beams' drain per second is not changed.

| Arm quality | Share | Baton hit (vanilla 12.5) | Sonar ping (vanilla 1.0) | Coil shot (vanilla 8.3) |
|---|---|---|---|---|
| Normal | 100% | 12.5 | 1.0 | 8.3 |
| Good | 85% | 10.6 | 0.85 | 7.1 |
| Excellent | 70% | 8.75 | 0.7 | 5.8 |
| Masterwork | 50% | 6.25 | 0.5 | 4.15 |

- A use that empties the cell leaves it empty, as in vanilla. The share is taken where the game decides (your game in single player, the server in multiplayer); every game follows the cell.
- **Without LuaCs** each tool uses its own cell at the full vanilla cost.
- The console says `[ProstheticsPlus] arm battery on` at load. If something in the game does not behave as the mod expects, it says `arm battery off: <reason>` once: cells stay where they are and every use costs the full vanilla amount.
- Read from the game's code; not run in game yet.

- **Multiplayer** (read from the game's and LuaCs's code; not yet tried in game): the wheel runs on your own game and sends the switch to the server as a LuaCs message; the server checks that your own character wears that arm, switches it, and lights the beams and glows for everyone. It needs LuaCs and the mod on the server and on your game. A client can switch only the arms its own character wears.
- The console says `[ProstheticsPlus] arm light off: <reason>` once if something in the game does not behave as the mod expects; the beams and glows then stay off, and the rest of the mod keeps working.

### Surgery with the medic arm's saw

Needs LuaCs (see [Requirements](#requirements)).

1. Put the arm in mode 1, so the saw is out.
2. Open the health window on the patient, which can be yourself or a crew member you selected, and select the limb to remove.
3. **Double-click the saw in your hand slot**, both clicks on the saw. Each double-click applies the saw once to the selected limb, exactly as double-clicking a vanilla bone saw in your inventory would. Repeat until the limb comes off. Anesthesia, skills, bleeding and trauma all work as with a vanilla saw.

The saw stays in the arm's hand the whole time. Dragging the saw onto the limb still does not work: the game won't let you drag a tool held by an arm.

- **Why a script:** an arm's tool is locked in its hand, so the game ignores drags and double-clicks on it. The script watches for a double-click on the arm's saw while the health window is open, and then makes the same call the game makes for a double-clicked medical item.
- **Multiplayer:** only the player doing the surgery needs LuaCs and the mod's Lua. The server needs neither: it receives the same treatment request a vanilla saw sends.
- **Without LuaCs:** double-clicking the arm's saw does nothing. Use a vanilla bone saw for surgery.
- **Console:** at load the console (F3) shows `[ProstheticsPlus] arm saw surgery on (v1.0.10): ...`. If something in the game does not behave as the script expects, it shows `[ProstheticsPlus] arm saw surgery off: <reason>` once and turns only this feature off.

### Not in this version

- **A worn (damaged) Medic Arm.**

## Diver's Arm

The DLC's Harpoon Gun Arm, rebuilt with a working hand and two more tools. It looks like the DLC's harpoon arm with a pale teal tint, so you can tell the two apart, and its forearm is cut off just below the wrist band so the hand joins it there (the DLC forearm's rounded end would cover the hand). The DLC's harpoon arm is locked in gun mode and has no hand; the Diver's Arm has a bare hand and switches modes like the other arms. Its inventory icon is the arm itself (its forearm, as worn), not the DLC arm's harpoon gun icon. The icon and the wrist sonar below are new and have not been run in game yet.

| Mode | Tool |
|---|---|
| 0 | Bare hand |
| 1 | **Harpoon gun**: the DLC harpoon arm's own one-handed gun, mounted the same way (the hand is hidden in this mode). It loads spears (up to 6) and fires as the DLC arm's gun does, with no weapons skill needed. With LuaCs it has a [gun slot](#the-gun-slot) for a Harpoon Gun or Harpoon Coil-Rifle. |
| 2 | **Diving knife**: a normal diving knife in the arm's hand, held exactly like the vanilla one. |
| 3 | **Wrist sonar**: a vanilla handheld sonar built into the wrist. The hand stays free and relaxed, not holding anything. The small sonar drawn lengthwise along the wrist is part of the arm in every mode; switching to this mode is looking at it. While this mode is on you see its sonar display and can ping as with the vanilla one. It runs on the [arm's battery](#one-battery-per-arm) (without LuaCs, on a **battery cell** of its own: drag one onto the arm's hand slot, where the sonar's icon shows, as onto a held welding tool). Swimming, that hand paddles slowly, as with any held tool (the game slows a hand with an item in its slot). |
| 4 | **Flashlight**: the [arm light](#arm-light)'s flashlight, in the arm's hand. It holds the arm's battery cell. |
| 5 | **Flare launcher**: the arm's harpoon gun as it looks in mode 1, with the next flare showing at its muzzle, that fires flares (see [The flare launcher](#the-flare-launcher)). The hand is hidden in this mode. |

It has the [arm light](#arm-light), the [automatic hand](#automatic-hand) and the [tool wheel](#tool-wheel), like the other arms. The flare launcher came after the flashlight, so it is mode 5 and a Diver's Arm from an older save keeps its mode numbers; with LuaCs it gets the launcher from the [upgrade step](#arms-from-an-existing-save).

### The flare launcher

Firing needs LuaCs (in multiplayer on the server). Read from the game's code; not run in game yet.

- **Loading:** the launcher has two slots of eight. They take **flares**, **alien flares** and **glowsticks**, and, when EK Utility ("EK Utility - H&H Updated") is installed, its **chemlights** and **electro flares** (nothing here needs EK Utility). With the flare launcher mode out, open the held launcher's slots and drag them in, as you load spears into the harpoon gun. Without LuaCs you can still load and unload it; it fires nothing.
- **Firing:** aim (hold the aim key) and press the shoot key. The launcher fires when you let go of the shoot key: a tap gives a short lob that lands a little in front of you, and holding the key charges the shot, up to full range at one second (the 40 mm grenade's launch speed). Each shot takes one item from the loaded stacks (the first slot's, then the second's), lights it and launches it from the end of the launcher toward the cursor; when a wall or a closed door is between your shoulder and the end of the launcher, it starts from you instead, as a thrown flare does. The flare is the real item: it burns down and can be picked up like a thrown one. Shots are at least half a second apart. With nothing loaded nothing happens (no click).
- **No shot:** a charge is dropped without a shot if you switch modes, take the arm off, let go of the aim key while still holding the shoot key, are stunned or knocked out, or die. As with a vanilla flare, the launcher does not charge or fire while you hold a gun in the other hand (a Security Arm's mounted gun too) or look through a periscope.
- **Keys let go by the game:** the game releases your keys when the cursor goes over a menu or button, you open the chat box, the console or the pause menu, and, on a server, after half a second without input from you (a lag spike). That counts as letting go of the shoot key, so a charge fires then, as a vanilla throw you have started still completes.
- **Multiplayer:** the server fires; every player sees the flare fly as the game moves any dropped item. The light comes on through the game's own sync, so other players (and you) can see the flare lit up to half a second after it leaves the launcher.
- **Look:** the launcher is the arm's harpoon gun as it looks now, so it reads as that gun shooting a flare: the plain gun, or, with LuaCs, the dark grey coil-rifle look while the same arm's gun shows it (a Coil-Rifle stored and the arm's battery charged, see [The gun slot](#the-gun-slot)). It goes back to the plain look when the battery empties, the coil-rifle comes out, at round end and on an `arm quality off` line, and is worked out again at round start and load. Without LuaCs it always looks plain.
- **The loaded flare shows:** the item the next shot fires is drawn in the barrel with its front out of the muzzle, with its own sprite and colour, as a spear shows in a harpoon gun: a stack draws as one item, and with two stacks the first slot's is drawn in front of the second's. Empty: nothing at the muzzle. The first slot empty and the second loaded: the second's, which is the one fired. Two stacks of different items: the second slot's can show around the edges of the first's where it is bigger (a flare behind a glowstick). EK Utility's chemlights and electro flares are turned to lie along the barrel. A flare or alien flare you lit before loading it keeps burning, and while the launcher is held and that flare is the one shown at the muzzle, both its light and its smoke (and underwater bubbles) show at the muzzle; none when it is unlit, spent, absent or stowed in the arm (glowsticks and EK Utility's chemlights and electro flares show no smoke). The launcher lights a flare only as it fires it. Nothing shows while the launcher is in the arm.
- **Selling and deconstructing:** with LuaCs, a Diver's Arm whose launcher holds anything (in the arm or out in its hand) can't be put into a deconstructor and is not offered for sale, nor are the loaded launcher and the flares in it on their own: either would destroy the flares with the arm. This refusal stays on after an `arm quality off` line. Without LuaCs nothing stops it: loaded flares are destroyed with the launcher when the arm is sold, deconstructed or removed, so unload the launcher first (see also [Removing the mod](#removing-the-mod)).
- The launcher has no quality level: a flare goes as far whatever the arm's quality.
- In single player and on a server, the console says `[ProstheticsPlus] flare launcher on` at load (a multiplayer client's game runs no launcher code). If something in the game does not behave as the mod expects, it says `flare launcher off: <reason>` once and stops firing; flares still loaded stay in the launcher.

### The gun slot

Needs LuaCs (in multiplayer on the server and on every player's game). Read from the game's code; not run in game yet.

- **What it takes:** one vanilla **Harpoon Gun** or **Harpoon Coil-Rifle**, the real item (no other mod's variant of them). Nothing else goes in, and without LuaCs it takes nothing: the slot lists both guns and also excludes both, and only the mod's Lua lifts the exclusion while it runs. The spear slot works the same with or without LuaCs. The vanilla harpoon gun's flashlight slot is removed (the arm has its own flashlight mode and beam), so the gun has two slots: spears and the gun slot.
- **Empty slot:** it shows a faint Harpoon Gun as its hint, as the spear slot shows its spear.
- **Load and unload:** with the harpoon gun mode out, open the held gun's slots (as you load spears) and drag the gun into its slot; drag it out to take it back. The stored gun is not changed in any way.
- **Nothing stored:** the arm's gun has the arm's [quality](#quality) and its own firing values.
- **A Harpoon Gun stored:** the arm's gun takes the stored gun's quality level; its firing stays its own.
- **A Harpoon Coil-Rifle stored:** the arm's gun takes the coil-rifle's quality level and, while the arm's battery has charge (see **Power**), its firing values: launch impulse 30, charge time 0.25 s, reload 1.5 s, damage ×1.25, spread 0.2° (5° unskilled) and its hold-trigger flag, read from the installed coil-rifle. As with the real coil-rifle, each shot then needs the trigger held for 0.25 s first; a shorter click does not fire (`RangedWeapon.cs:193-194`, `250`). While charging and firing in coil mode it plays the coil-rifle's charge-up sound and shot sounds (and not the harpoon gun's); with coil mode off, the harpoon gun's own shot sounds and no charge sound. The hold-trigger flag changes only how bots fire it (`AIObjectiveCombat.cs:1676`). It is drawn dark grey with one block of the coil-rifle's orange and green slats on its thick middle, and so is the arm's [flare launcher](#the-flare-launcher). Taking the coil-rifle out gives the gun back exactly its own values, look and sounds.
- **Power:** the coil-rifle mode runs on the arm's one battery, the battery cell in the arm's [flashlight](#arm-light) (inside the arm while the gun is out), which also feeds the arm light. Each coil shot takes from it what a real coil-rifle shot takes from its own battery (8.3 of a plain battery cell's 100 (a fulgurium cell holds 200, so about twice the shots), read from the installed coil-rifle, `weapons.xml:1855-1858`), times the arm's [quality share](#one-battery-per-arm): about 12 shots a battery on a normal arm, 24 on a masterwork one. With no battery, an empty one or the flashlight out in the hand, the gun fires as the plain arm gun (its own values, look and shot sound) and keeps the coil-rifle's quality level; the shot that empties the battery ends the coil mode for the next shot (in single player that shot already plays the harpoon gun's shot sound, as the mod ends the mode before the game plays it; a multiplayer client hears the coil-rifle's), and a charged battery brings it back. A gun still winding up or down when the coil mode ends keeps the coil charge time until the charge has run out, so its charge-up sound always fades out. A stored Harpoon Gun needs no battery. The charge is taken where the game decides (your game in single player, the server in multiplayer); every game follows the battery's charge.
- **What stays the arm gun's:** it holds 6 spears as before (not the coil-rifle's magazine).
- **The stored gun's spears:** they stay in the stored gun. The arm's gun fires its own spears first and then the stored gun's, as a vanilla gun reaches into the items it holds.
- **Selling and deconstructing:** a Diver's Arm whose gun holds a stored gun can't be put into a deconstructor and is not offered for sale, nor are its gun and the stored gun on their own: either would remove the stored gun with the arm. A gun can't be stored in an arm that sits in a deconstructor. These refusals stay on after an `arm quality off` line.
- **Saving:** the stored gun is saved in the slot. The coil-rifle's damage and charge time are saved with an item, so the mod gives every arm gun its own values back before the game saves: at round end, and at single-player **Save & Quit**, which saves without ending the round (the mod restores them as Save & Quit starts). It applies the coil-rifle again at round start and at load. A save made any other way while a round runs (not at its end) would keep the coil values; with LuaCs that makes no difference, and without it the arm's gun fires with them until LuaCs is back.
- A Diver's Arm saved before the slot existed loads with the slot empty. In a save from the earlier three-slot build (read from the game source, not run in game): on a worn or carried arm (gun in the arm or in the hand), with LuaCs a stored Harpoon Gun or Coil-Rifle moves into the new slot 1; without LuaCs it may be lost: the duffel bag the game spawns takes only small items (`Content/Items/Jobgear/misc.xml:49`) and both guns are medium items, so the gun is left in no slot (as before this change: the slot was already closed without LuaCs); a flashlight saved in the old slot 1 goes into a spawned duffel bag (`Character.cs:6050-6131`); in a cabinet or on the floor (`ItemContainer.cs:1190-1217`), either is left loose, out of the gun.
- **Removing the mod** destroys a stored gun with the arm (see [Removing the mod](#removing-the-mod)).

### Getting one

You need the DLC's **Harpoon Gun Arm** first (bought from the Descendants' armory merchant, or made at a Descendant fabricator once researched). The crude harpoon arms do not count: the recipe asks for the Harpoon Gun Arm by its id.

- **Make it** at a regular **fabricator** from one **Harpoon Gun Arm**, one **diving knife** and one **handheld sonar**. Base time 20 seconds, **weapons 50**, no research. The DLC harpoon arm's recipe has no skill; this one has it so the arm can get a [quality](#quality) level. Anyone can make it: at weapons 50 it takes the base time (divided by the fabricator's speed), more skill makes it faster (twice as fast at weapons 150), below 50 it is much slower (about 4 times at 49, 16 times at 0; `Fabricator.cs:861-889`), and the maker gains a little weapons skill (`Fabricator.cs:575-585`).
- **All three ingredients must be undamaged** (`ItemPrefab.cs:322-323`).
- **Empty the ingredients first.** By the game's code (`Fabricator.cs:446-458`, `EntitySpawner.cs:399-414`): the spears loaded in the Harpoon Gun Arm's gun are destroyed with the arm. The battery in the handheld sonar drops loose at the fabricator.
- **A worn Harpoon Gun Arm counts as an ingredient.** The fabricator also takes ingredients from your own inventory, prosthetic slots included (`Fabricator.cs:938-942`, `Inventory.cs:357`), so it may take the arm you are wearing. Put the arm you want to use in the fabricator's input slots, which it uses first (`Fabricator.cs:972-991`), or take your worn arm off first. Taking it off first is the safe choice: a worn Harpoon Gun Arm keeps its gun in your hand, not inside the arm, so if the fabricator uses the worn arm the gun is left stuck in your hand.
- **Deconstructing** it (15 seconds) gives back one Harpoon Gun Arm. The knife and the sonar are not returned. Unload the gun and the flare launcher and take the batteries out of the sonar and the flashlight first: they are destroyed with the arm. With LuaCs an arm whose gun holds a stored gun or whose flare launcher is loaded is refused (see [The gun slot](#the-gun-slot) and [The flare launcher](#the-flare-launcher)).
- **No store sells it.** You can sell it, at a base price of 1000 marks (the Harpoon Gun Arm's 900 plus the diving knife's 29 and the handheld sonar's 150, rounded down; the store adjusts it).
- It never shows up as loot.

### With Mining Sonar Plus

The arm's sonar is a variant of the game's handheld sonar, so it always uses the handheld sonar that is active. With **Mining Sonar Plus** enabled it gets that mod's sonar: the longer range (9000), and with its O'Clock Look add-on the new ping sound, blips and overlay. Its LuaCs Extras find sonars by their sonar part, not by name, so the arm's sonar gets the biome colours, ore echoes and tinted border too. The Plant Scanner upgrade goes only on the submarine's sonar monitor, status monitor and nav terminal, so the arm's sonar, like a vanilla handheld sonar, never shows plants. Without Mining Sonar Plus it is the vanilla handheld sonar.

## Security Arm

A new arm with the Medic Arm's look (the DLC arm blade's arm and hand) in a pale red tint, a stun baton and a flashlight built in, and, with LuaCs, a mount for one one-handed weapon, which becomes the arm's mode 2, before the flashlight.

| Mode | Tool |
|---|---|
| 0 | Bare hand |
| 1 | **Stun baton**: the vanilla stun baton in the arm's hand, with its attack and stun. Like the vanilla one it stuns only with a battery inside: with LuaCs it takes the [arm's battery](#one-battery-per-arm); without, drag a battery cell onto the held baton, as onto the held flashlight. With the [arm light](#arm-light) switched on it glows. |
| 2 | **The mounted weapon** (needs LuaCs), while one is mounted: held in the arm's hand and used as that weapon always is. With nothing mounted, mode 2 is the flashlight. |
| 3 | **Flashlight** (mode 2 with nothing mounted): the [arm light](#arm-light)'s flashlight. It holds the arm's battery cell. |

The [tool wheel](#tool-wheel) shows the weapon and the flashlight by their own names. Before 1.0.6 the weapon came after the flashlight. The arm's slots did not change: the mod only reorders the arm's tool list, after the game builds it and after each mode change, and only while the hand holds nothing or the baton, so a tool in the hand keeps its mode. An arm saved by 1.0.4 loads in its saved mode and takes the new order from the next bare hand or baton on. Without LuaCs an arm saved with the weapon or the flashlight in the hand loads with the same tool there; one saved at the bare hand or the baton loads in the game's order, the flashlight before the weapon. If the reordering fails, the console says `mount order off: ...` once and the mount works on in the game's order. Taking the weapon out of the mount while the flashlight is in the hand can log one game warning about an invalid mode for the arm: harmless, the arm moves to the right mode on its next update. Run in game by the owner on 2026-12-16 with no fault found (not reported for each side or weapon).

It has the [arm light](#arm-light), the [automatic hand](#automatic-hand) and the tool wheel, like the other arms.

### The weapon mount

Needs LuaCs (in multiplayer on the server and on your game). Without it the arm has its two built-in tools only: its slots can't be opened and nothing can be mounted. An arm saved with a weapon mounted keeps that weapon as a mode without LuaCs, but you can't take it out until LuaCs is back, so unmount it before you turn LuaCs off. Without LuaCs nothing keeps the arm out of a deconstructor or off the sell list, so deconstructing or selling it then destroys the mounted weapon with it. With LuaCs those two protections stay on even after a `mount off` line. With LuaCs, nothing inside a Security Arm can be sold on its own either (its baton's and flashlight's batteries, a mounted weapon and its ammo): take it out first.

- **What it takes:** one of the revolver, stun gun, machine pistol, alien pistol, Gloop Lobber (Home & Harbor), diving knife, Europan Handshake and ceremonial sword. One at a time; nothing else goes in. The weapon's own ammunition or battery stays inside the weapon.
- **Mount:** hover over the arm, worn (open the health window and tick **Augments and prostheses**) or in your inventory. One slot opens next to it, the mount slot (the stun baton's and the flashlight's slots are hidden). Drag the weapon into it. The weapon is then the arm's mode 2 and the flashlight mode 3. Before 1.0.6 the slot opened two empty places away from the arm. An arm inside a cabinet does not open: take it into your inventory first. That a worn arm opens is read from the game's code, not confirmed in game; if it does not, take the arm off, mount the weapon and put the arm back on.
- **Unmount:** switch the arm away from the weapon first (a weapon in the arm's hand is locked there, as the arm's other tools are), then drag the weapon out of the mount slot. It is an ordinary weapon again: you can hold it in either hand, drop it and sell it, and the arm is back to three modes.
- **One weapon at a time:** while the mounted weapon is out in the arm's hand, the empty mount slot takes no other weapon, so the weapon always has its slot to go back to.
- **Taking the arm off** with the weapon out puts the weapon back in its mount, as the arm's other tools go back inside the arm. Saving and loading keeps it mounted, in the arm or in its hand.
- **Death:** a weapon out in the arm's hand stays in that hand on the body, as the arm's other tools do. If the arm is taken off the body, the weapon goes back into its mount.
- **Deconstructing and selling:** an arm holding a weapon (in its mount, or out in its hand) can't be put into a deconstructor and is not offered for sale, because both would remove the weapon with the arm. A weapon can't be mounted on an arm that sits in a deconstructor. Take the weapon out first. No fabricator recipe takes a Security Arm (checked against the game's, the DLC's and this mod's recipes). Removing the mod still destroys a mounted weapon (see [Removing the mod](#removing-the-mod)).
- **Bought weapons:** a weapon you buy goes to your inventory; if that is full, the game puts it in the first container you carry that is open, which can be a carried Security Arm's free mount. It then is that arm's mode 2; drag it out to unmount it. Nothing is lost (read from the game's code, `CargoManager.cs`, not tried).
- Automatic hand stows and returns a mounted weapon like the arm's other tools. The arm light gives a mounted gun its beam and a mounted knife or sword the arm's glow (see [Arm light](#arm-light)).
- With two Security Arms, each mounts its own weapon.
- **Multiplayer** (read from the game's and LuaCs's code; not yet tried in game): the server mounts and unmounts, and your game opens the mount slot and hides the other two. It needs LuaCs and the mod on the server and on your game. Also read from the code, not run:
  - The stun baton's and the flashlight's slots are hidden on your game only; the server does not check whether a slot is shown before it applies a player's move.
  - A server without LuaCs still accepts a mount from a player whose game has it; the weapon is then not unmounted there (it stays a mode once the arm lists it). Keep LuaCs on the server.
  - Between a mount or an unmount and the arm's next update, the server has no tool list for the arm; if the arm sends its network event in that moment, the server logs an error for it and, as the game's code reads, the player who receives that event can be dropped from the server with a read error. Not seen in game; it would take a mode switch in the same instant as a mount or an unmount.
  - A bot wearing the arm that draws the mounted weapon directly, instead of switching the arm's mode, unmounts it: the bot then holds it as a plain weapon and the arm no longer lists it. Nothing is lost.
  - The gun beam's body is not sent over the network: each player's game sets it from its own copy of the arm's tool list, a quarter second at most after the gun comes out.
  - The server checks only the submarine's items before a sale, not those in your inventory, so the sale refusal for an arm you carry comes from your own game's copy of the mod.
- The console says `[ProstheticsPlus] weapon mount on` at load. If something in the game does not behave as the mod expects, it says `mount off: <reason>` once (a `mount slot not moved next to the arm:` line only means that the slot opens farther from the arm): the mount slot closes again (a weapon already mounted stays a mode, but can't be taken out until the mount is on again after a reload), the arm still can't be sold or deconstructed with a weapon in it, and the rest of the mod keeps working. If the line comes while you are dragging a weapon out of an arm you are not wearing, the game puts the weapon back into the closed arm.

### Getting one

- **Make it** at a **Descendant fabricator** (as the Medic Arm) from 3 titanium-aluminium alloy, 2 steel and 1 stun baton, once the Home & Harbor **Combat Cybernetics** research is done (since 1.0.6, [Research gates](#research-gates)). Base time 20 seconds, weapons skill 50.
- **Deconstructing** it (15 seconds) gives 2 titanium-aluminium alloy and 1 steel. Take the batteries in the stun baton and the flashlight out first: they are destroyed with the arm. An arm holding a weapon is refused (see above).
- **Buy it** (since 1.0.6) from the **Descendant Arms Dealer**, as the DLC's Harpoon Gun Arm, with at least 40 reputation with the Descendants. The dealer stocks at least two. Base price 900 marks (the Medic Arm's 700 plus the stun baton's 200, the same as the Harpoon Gun Arm's; the store adjusts it). You can sell it at that price too.
- It never shows up as loot.

## Descendant arms

Five of the DLC's weapon arms are changed (`Items/descendantarms.xml`), each kept as the DLC has it apart from what is listed here. The crude versions are not changed.

| Arm | Modes |
|---|---|
| **Flamer Arm** | 0 **bare hand** (new), 1 flamer, 2 **flashlight** (new) |
| **HMG Arm** | 0 **bare hand** (new), 1 heavy machine gun, 2 **flashlight** (new) |
| **Kinetic Hammer** | 0 **bare hand** (new), 1 kinetic hammer, 2 **flashlight** (new) |
| **Armblade** | 0 bare hand, 1 armblade, 2 **flashlight** (new) |
| **Propulsion Arm** | 0 bare hand, 1 propulsor, 2 **flashlight** (new) |

- **A hand on the Flamer, HMG and Kinetic Hammer arms.** The DLC locks these three in weapon mode with no hand (`ForceMode="1"`). Here they switch modes like the arm blade, with its switch sound. The forearm is cut at the wrist as on the Diver's Arm, and mode 0 draws the arm blade's hand; the weapon modes hide the hand as the DLC does. Their descriptions, and the kinetic hammer's own, now say they have a working hand and a flashlight.
- **The flashlight** is the [arm light](#arm-light)'s flashlight, mode 2 on all five. The arm blade draws it with its bare-hand sprites (on both sides, see below), the propulsion arm looks the same in every mode, as in the DLC.
- **The HMG's flashlight slot is gone**: the DLC's arm HMG keeps the vanilla HMG's second slot for a flashlight; the arm's own flashlight mode replaces it. Its ammunition slot is unchanged.
- **Quality**: each recipe asks for **weapons 50** first, and each arm has a [quality](#quality) level. With LuaCs, which hands the arm's level down to its weapon, the HMG gains the vanilla HMG's firepower bonus and the kinetic hammer and armblade the diving knife's striking power bonus, which the DLC cleared: +10% per level, so up to +30% at masterwork. The hammer's phosphorus blast gains +10% explosion damage per level too (1.0.6), as the vanilla explosives do. The flamer and the propulsor have none.
- **Arm light** (LuaCs): a beam on the flamer and the HMG, a glow on the kinetic hammer, the armblade and the propulsor.
- With LuaCs they get the [automatic hand](#automatic-hand) and the [tool wheel](#tool-wheel), like the mod's other arms.
- **Getting one** is unchanged: price, ingredients, stores, loot, research and deconstruct output are the DLC's. Take the battery out of the flashlight before you deconstruct or sell the arm.
- **Arms from an existing save:** with LuaCs an arm saved before this change gets its flashlight as mode 2 (see [Arms from an existing save](#arms-from-an-existing-save)), in a cabinet or worn, with its weapon out too: the weapon goes back into the arm for a moment and then back into the hand, and what it holds is not touched. Without LuaCs it keeps its one weapon; the Flamer, HMG and Kinetic Hammer arms then switch between the bare hand and the weapon. A worn Flamer, HMG or Kinetic Hammer arm was saved in mode 1, so it loads in mode 1, the weapon out and the hand hidden.
- **A flashlight stored in the HMG's old slot** is not deleted (read from the game's code, not run in game): on an arm you wear or carry, the game puts it in a duffel bag it spawns on the floor of the hull you are in, or in the main sub's cargo area when you are not in a main-sub hull, never in your inventory (`Character.cs:6050-6131`, `6096-6108`); on an arm in a cabinet or on the floor it is left loose, out of the HMG (`ItemContainer.cs:1197-1203`).
- **The left arm blade's hand:** the DLC's left side shows "Armblade Hand Extended" in mode 1 instead of mode 0, so its bare hand draws no hand; here it is mode 0, as on the right side, so both sides draw the hand in modes 0 and 2 and hide it in mode 1. Every other left-side value is the DLC's.
- **Not run in game.** How bots use the added mode on an arm blade they wear has not been checked.

### Steam Cannon Arm

New in 1.0.6 (`Items/steamcannonarm.xml`). Not run in game.

- **What it is:** a copy of this mod's Flamer Arm (its modes, look, sounds, quality and flashlight), tinted copper, with a vanilla **Prototype Steam Cannon** (`flamerunique`) as its weapon. Modes: 0 bare hand, 1 steam cannon (hand hidden), 2 flashlight.
- **The steam cannon** (`steamcannonarm_cannon`) is a variant of the vanilla steam cannon named after it, built the way the DLC builds its arm flamer from the flamer: one-handed, the DLC's "Prosthetic Flamer" sprite and icon, no skill check, welding fuel only (no oxygen tank, so its oxygen explosion cannot happen). Every vanilla steam cannon effect is kept: it works underwater, burns 1.5 per hit without setting anyone burning, starts no fires and uses 10 fuel per use. `tests/check_xml.py` merges it onto your installed steam cannon and checks that every vanilla status effect, the range 500, the ballast flora damage (`firedamage`) 20 and the fire probability 0 survive. The numbers are for a welding fuel tank. An incendium fuel tank fits too, as in the vanilla cannon: 2 fuel per use, 3.0 more burn and a 10% chance of a short stun.
- **Getting one:** a regular fabricator, 20 s, weapons 50, from a Flamer Arm Prosthetic and a Prototype Steam Cannon. The steam cannon is hidden from menus, so the recipe names it with a header text. No research of its own; no store sells it; never loot. Base price 1955 (1200 + 755). Deconstructing (15 s) gives the Flamer Arm back; the steam cannon is lost.
- **Quality:** the arm gets a level like the other arms, and with LuaCs hands it to its tools, but it changes nothing on the steam cannon: neither the flamer nor the vanilla steam cannon has quality stats.
- **Arm light** (LuaCs): a beam on the steam cannon, as on the flamer. With LuaCs it gets the automatic hand and the tool wheel. A new item, so no upgrade step.

## Quality

Every arm of the mod has a quality level (normal, good, excellent or masterwork), like a vanilla weapon. The fabricator gives a level only to an item with a Quality component (`Fabricator.cs:663`), and only from the recipe's required skill and your talents (`Fabricator.cs:660-735`), so every arm's recipe asks for a skill at 50: medical for the medic arms, mechanical for the Utility Arm (added: the DLC's recipe has none), weapons for the Diver's Arm, the Security Arm, the Steam Cannon Arm and the DLC's five [weapon arms](#descendant-arms) (added: the DLC's recipes have none). Above 60 in that skill you have a chance of good quality, and above 80 a further chance of excellent; both grow with the skill and are certain at 100, so at 100 you always make an excellent arm (`Fabricator.cs:618-619`, `632-645`, `681-717`). Talents that raise fabrication quality add to it. The skill also sets the time (the base time at 50, faster above, much slower below) and gives you a little of that skill; anyone can still make the arm. An arm's own quality does nothing by itself; with LuaCs it goes to the arm's built-in tools, which carry the stats their vanilla counterparts have:

| Tool | Stat per quality level (from the vanilla item) |
|---|---|
| Utility Arm welding tool | structure repair +10% (welding tool) |
| Utility Arm plasma cutter | structure cutting +10%, detaching +10% faster (plasma cutter) |
| Utility Arm crowbar | striking power +10% (crowbar; the arm's crowbar does not strike, so it has no effect) |
| Diver's Arm harpoon gun | firepower +10% (harpoon gun) |
| Diver's Arm diving knife | striking power +10% (diving knife) |
| Security Arm stun baton | striking power +25% (stun baton) |
| HMG Arm heavy machine gun | firepower +10% (HMG; the DLC clears it) |
| Kinetic Hammer | striking power +10% (diving knife, its parent; the DLC clears it); explosion damage +10%, its phosphorus blast (1.0.6; the vanilla explosives' value) |
| Armblade | striking power +10% (diving knife, its parent; the DLC clears it) |

- **No stats:** the medic arms' bone saw, syringe guns and pouch, the Diver's Arm's sonar and every arm's flashlight, the Flamer Arm's flamer, the Steam Cannon Arm's cannon and the Propulsion Arm's propulsor: their vanilla counterparts (bone saw, syringe guns, handheld sonar, flashlight, flamer, steam cannon) have none, and the pouch and the propulsor have no counterpart. The Utility Arm's screwdriver and wrench are the DLC's own items, which clear their quality, and their overrides (for the arm light's glow) keep it cleared: the vanilla screwdriver's and wrench's one stat, repair speed, is read from the device being repaired, not from the tool.
- **Hand-down (LuaCs):** a tool takes its arm's level when it goes into the arm, when the arm or the tool is made, at round start and when the Lua loads mid-round; a tool in the arm's hand counts too. Every player's game and the server work it out for themselves, because the game does not send a quality change after an item is made.
- **Battery use (LuaCs):** the arm's level also sets how much of its battery a baton hit, a sonar ping or a coil shot uses, from 100% at normal to 50% at masterwork: see [One battery per arm](#one-battery-per-arm).
- A weapon mounted on a Security Arm keeps its own quality.
- The Diver's Arm's harpoon gun can instead take a stored gun's quality: see [The gun slot](#the-gun-slot).
- **Without LuaCs** tools keep the quality level they have; a new arm's tools are normal quality.
- The console says `[ProstheticsPlus] arm quality on` at load. If something in the game does not behave as the mod expects, it says `arm quality off: <reason>` once: every gun slot closes again, every arm gun gets its own firing values back, every flare launcher the plain look, tools keep the quality they have, and the selling and deconstructing refusals stay on. A firing value the game will not let the mod set is named once (`cannot set the harpoon gun's <value>`) and left as it is. A coil shot cost the mod cannot read from the installed coil-rifle is named once (`cannot read the harpooncoilrifle's shot cost`) and the vanilla 8.3 is taken instead; arm quality stays on. While arm quality is off, a gun already stored still comes out of the gun slot; none goes in until the next load.
- Read from the game's code; not run in game yet.

### Setting an arm's quality

With LuaCs, the console command `pp_armquality <0-3|normal|good|excellent|masterwork> [character name]` sets the quality level of the mod's arms a character wears (yours when no name is given), and so of their tools. A name may have spaces and any case; on a dedicated server's own console a name is needed. It answers in the console, for example `pp_armquality: 2 of <name>'s arms set to excellent`.

- **Single player:** type it in the console (F3).
- **Multiplayer:** it runs on the server. The host can always use it; another player needs the console permission and this command (for example `givecommandperm <player> pp_armquality` on the server console). The change is the server's: the game sends an item's quality only when it spawns the item, so every player, you included, sees the new level only from the next round or load of a campaign (the server's tools work with the new level at once).
- Read from the game's code; not run in game yet.

## Eye prosthetics

Three new eye prosthetics, made from the Home & Harbor DLC's eyes. They need no Lua. A character has one health interface slot (the eye slot), so **only one item can be worn there at a time**: the DLC's flashlight eyes and thermal eyes, these three eyes, the [chest implants](#chest-implants) and the gene splicer all take that slot. The separate Health Interface Second Slot mod (optional, not required, not part of this mod) adds a second one.

### Ocular Thermal Illuminators

The DLC's **flashlight eyes** and **thermal eyes** in one item, tinted amber so you can tell it apart. While you wear it you see the thermal view, as with the thermal eyes, and holding the aim key (right mouse button) lights the red beam from your eyes, as with the flashlight eyes. It needs no battery. That the beam and the thermal view work together is read from the game's code; it has not been seen in game.

- **Make it** at a **Descendant fabricator** from one **flashlight eyes** and one **thermal eyes**, as the flashlight eyes are made: base time 10 seconds, mechanical 25 (the skill sets only the speed). No research is needed: the recipe is open to anyone with the two eyes. Both must be undamaged. The fabricator also takes ingredients from your own inventory, the eye slot included (`Fabricator.cs:938-942`), so take off worn eyes you want to keep.
- **Deconstructing** it gives what deconstructing both eyes gives: aluminium, a light component, copper, two plastic and fulgurium.
- **No store sells it.** You can sell it, at a base price of 1050 marks (the two eyes' 250 and 800). It never shows up as loot.

### Ocular Medical Scanners

Eye prosthetics with the vanilla **health scanner**'s display: while you wear them you see the health of the characters around you, as with a worn health scanner, but in the eye slot, so your head slot stays free for a helmet. They look like the DLC's thermal eyes (with the same faint red glow on the face), tinted pale green, and have no thermal view and no light.

- **Make them** at a **medical fabricator** or a **Descendant fabricator** from one **health scanner**, one **FPGA circuit** and two **plastic**: base time 20 seconds, medical 40 (the skill sets only the speed). The health scanner must be undamaged; a worn one counts as an ingredient too.
- **Deconstructing** them gives an FPGA circuit and a plastic.
- **No store sells them.** You can sell them, at a base price of 250 marks (the health scanner's 150 plus 100). They never show up as loot.

### Ocular Omni-Peepers

The two eyes above in one item, tinted violet: everything the Ocular Thermal Illuminators do (the thermal view at range 3000, the red beam on the aim key, the faint red face glow, and monsters noticing you at sight range 3000) plus the Ocular Medical Scanners' health readouts over nearby characters (range 500). It needs no battery. It carries two health displays: the scanner's comes first, with its green screen-edge glow turned off so only the thermal view's red glow shows. That the two displays, the beam and the readouts work together is read from the game's code; it has not been run in game.

- **Make it** at a **Descendant fabricator** from one **Ocular Thermal Illuminators** and one **Ocular Medical Scanners**: base time 20 seconds, medical 40 (the skill sets only the speed). No research is needed. Both must be undamaged; worn eyes count as an ingredient, so take off eyes you want to keep.
- **Deconstructing** it (20 seconds) gives what deconstructing both eyes gives: aluminium, a light component, copper, two plastic, fulgurium, an FPGA circuit and a plastic.
- **No store sells it.** You can sell it, at a base price of 1300 marks (the two eyes' 1050 and 250). It never shows up as loot.

## Chest implants

Three implants that protect like a vest from under the skin: **Subdermal Body Armor** (from the vanilla body armor), **Subdermal Descendant Armor** (from the DLC's Descendant body armor) and the **Integrated Safety Harness** (from the vanilla safety harness). They need no Lua; with LuaCs the [harness cap](#the-harness-cap) keeps the harness implant and a worn Safety Harness together at 95% flow resistance.

- **Worn in the health interface slot** (the game's tooltip calls it "Head augments"), as the eye prosthetics are: open the health window and put it in that slot, and take it out the same way. No surgery, no amputation. A character has one health interface slot, so **only one item can be worn there at a time**: one chest implant, one eye prosthetic or the gene splicer. The separate Health Interface Second Slot mod (optional, not required, not part of this mod) adds a second one, so an implant and eyes can be worn together.
- **Two thirds of the original's protection.** Each damage multiplier `m` of the original becomes `1 - (1 - m) * 2/3`, and the harness's flow resistance `v` becomes `v * 2/3`, rounded to two decimals; the afflictions, armor sector, hit sound and projectile deflection are the original's.

  | Implant | Burns | Blunt trauma, lacerations, gunshot wounds | Bite wounds, explosions | Bleeding | Stun | Flow resistance |
  |---|---|---|---|---|---|---|
  | Body Armor (original) | 0.9 | 0.3 | 0.5 | 0.2 | | |
  | Subdermal Body Armor, Subdermal Descendant Armor | 0.93 | 0.53 | 0.67 | 0.47 | | |
  | Safety Harness (original) | 0.1 | 0.1 (lacerations only) | | | 0.25 | 0.9 |
  | Integrated Safety Harness | 0.40 | 0.40 (lacerations only) | | | 0.50 | 0.60 |

  A multiplier is the share of the damage that gets through. The armor implants protect the torso, as the vests do; the harness implant protects the torso, arms and hands, as the harness does (it carries blank pictures on those limbs for that). Worn with a vest, both apply and their multipliers multiply (`Limb.cs:961-969`); flow resistance adds up (`Character.cs:6601-6632`) and the game caps it at 100% (`Ragdoll.cs:1815`). With LuaCs, a Safety Harness worn over the harness implant (90% + 60%) gives 95% from the two, so strong water flow still pushes you a little (see [The harness cap](#the-harness-cap)); without LuaCs the pair reaches the game's 100% and water flow does not push you at all.
- **The look:** a small metal port on the chest (the DLC prosthetic arms' joint disc), tinted pale blue, pale violet or amber, with a faint glow of the same hue (range 12; a flashlight's is 800). It hides no limb, uniform or other clothing. It shares the uniform's layer, so whichever of the two was put on last is in front (a uniform put on after the implant covers the port), and a vest always covers it; a diving suit hides the port, but not its glow. The glow draws no monsters (no AI target, no provocative tag). Not seen in game: the port's picture, size, place and the glow's colour and range are named in the comment at the top of `Items/chest.xml`, to tune.
- **Make it** at a **fabricator** (the **Descendant fabricator** for the Descendant armor) from the original item and two **titanium-aluminium alloy**: base time 30 seconds, as the original; weapons 50 for the armors, mechanical 50 for the harness (the skill sets only the speed). No research or talent: the harness implant does not need the Safety First talent the harness recipe needs, since a harness goes in (one also comes from a crewmate with the talent, or the DLC story). The original must be undamaged; the fabricator also takes it from your own inventory, a worn one included, so take off a vest you want to keep.
- **Deconstructing** it gives the original item back; the alloy is lost.
- **No store sells them.** You can sell them, at the original's base price plus the alloy's 300: 780, 800 and 420 marks (the store adjusts it). They never show up as loot.

### The harness cap

Needs LuaCs (in multiplayer on the server and on every player's game). Read from the game's code; not run in game yet.

- **The rule:** while a character wears the **Integrated Safety Harness** in the health interface slot and a vanilla **Safety Harness** in the outer clothing slot, the two give **95%** flow resistance together, not the game's 100%. The implant alone keeps its 60% and the harness alone its 90%; a harness carried in the inventory but not worn does not count. With a mod that adds a second health interface slot (Health Interface Second Slot), the implant counts in either slot, and two implants make 95% with or without the harness, never the game's 100% (read from the code, not run in game). Taking either off brings the other's own value back. Other sources of flow resistance (talents, afflictions, other items) still add on top, up to the game's 100%.
- **How:** `Lua/chest.lua` gives the character -55% flow resistance as a stat of its own (`Character.ChangeStat`, the sum the game reads beside the worn items) while it wears both, and takes it back when it stops. The items keep their own values, nothing is saved, and characters without the implant are never touched. It is worked out again after each equip or unequip, at round start (a loaded save's harness and implant included) and after a talent respec; at round end, on a Lua reload and if it ever logs `chest cap off`, every character gets its own values back.
- **Multiplayer:** each machine works it out for itself from the inventories it already has; nothing is sent.

### Medical implants

Four implants new in 1.0.4 that treat the wearer instead of protecting: the **Subdermal Regenerator**, the **Subdermal Immuno-Enhancer**, the **Tracheal Calyxanide Infuser** and the **Subdermal Panacea Weave**. They need no Lua, take the same health interface slot (one item at a time), and give no protection against damage. The Regenerator and the Immuno-Enhancer wear the small port on the chest, tinted green and pale yellow; the Infuser wears it at the throat, tinted the husk-resistance icon's green, and the Panacea Weave at the throat too, tinted cyan. `tests/check_xml.py` reads the copied numbers (the gene's heal, the resistance maximum, the drunk decay, the antibiotics' rate, the symbiosis purge), the ingredients' prices and the icons from the installed game; recipes, times, tints and the alcohol hold are fixed in the tests. Their effects were run in game once (2026-12-13, single player, spawned): each treated the afflictions as described, with no fault found. Not run: crafting or deconstructing them, the Infuser's and the Weave's port position, multiplayer.

- **Subdermal Regenerator:** while worn it heals as the Hammerhead Matriarch gene does at its weakest (the gene's strength 0-20): every 0.1 seconds 0.01 of wound damage and 0.0025 of bleeding, and 0.01 of burns as well (the gene heals no burns), so about 0.1 damage and 0.1 burns per second. Made at a **medical fabricator**, once Sterile Facilities is researched, from two titanium-aluminium alloy, an FPGA circuit, two Plastiseal and two Stabilozine: 30 seconds, medical 50. Deconstructs (40 seconds) into the two alloy and the circuit. Base price 560 marks.
- **Subdermal Immuno-Enhancer:** trickles broad-spectrum antibiotics into the bloodstream. While worn it keeps **husk infection resistance** full (600, as a shot of antibiotics gives; it halves new husk infection) and clears **infected wounds** at the antibiotics' rate (1.25 per second), but it does not cure a husk infection already there. The catch: a slight **alcohol sensitivity**, held at about 10 of Drunk Vulnerability, so drinks make you about 50% drunker. Made at a **medical fabricator**, once Sterile Facilities is researched (since 1.0.6), from two broad-spectrum antibiotics, an FPGA circuit and a titanium-aluminium alloy: 20 seconds, medical 40. Deconstructs (40 seconds) into the circuit and the alloy. Base price 350 marks.
- **Tracheal Calyxanide Infuser:** the husk parasite settles in the throat; the implant releases trace Calyxanide there. While worn the wearer cannot be infected by husks: any husk infection is removed at once, as Husk Symbiosis removes it, and husk infection resistance stays full. Husk Symbiosis itself (the husk cult's gift) is left alone. No infected-wound clearing and no alcohol sensitivity. Made at a **medical fabricator** from a Subdermal Immuno-Enhancer, two Calyxanide and an FPGA circuit: 30 seconds, medical 60. Deconstructs (40 seconds) into the circuit and a titanium-aluminium alloy. Base price 1450 marks.
- **Subdermal Panacea Weave:** a mesh woven under the skin of the throat and chest that does what the Infuser and the Immuno-Enhancer do together: husk infection is removed as it appears, husk infection resistance stays full, infected wounds are cleared at the antibiotics' rate (1.25 per second), and the same slight alcohol sensitivity (Drunk Vulnerability held at about 10). Husk Symbiosis is left alone. `tests/check_xml.py` checks that its effects are exactly the two implants' together, the resistance top-up once. Made at a **medical fabricator** from a Tracheal Calyxanide Infuser, two broad-spectrum antibiotics and an alien power cell (full: an ingredient must be undamaged, and a cell's condition is its charge): 30 seconds, medical 60. Deconstructs (40 seconds) into an FPGA circuit and a titanium-aluminium alloy. Base price 1790 marks (1450 + 2 x 60 + 220). Its icon is Antibiotic Glue's, tinted.
- **Two at once** (with the Health Interface Second Slot mod; read from the code, not run in game): two Regenerators heal twice as fast (0.2 per second, still below the gene's next tier at 0.35); two Immuno-Enhancers still hold the alcohol sensitivity near 10.
- **No store sells them**, and they never show up as loot, except the Regenerator and the Immuno-Enhancer since 1.0.6 (below). Being new items, nothing in a save needs converting.

#### Research gates

New in 1.0.6. Only the research step was run in game (below). Covers four items: the two implants above, the [Medic Arm](#medic-arm) and the [Security Arm](#security-arm).

- **Research:** four recipes need a Home & Harbor research (`requiresrecipe`). **Sterile Facilities**: the Subdermal Regenerator and the Subdermal Immuno-Enhancer. **Cybernetic Enhancement** (the research that unlocks the DLC's Utility Arm): the Medic Arm. **Combat Cybernetics** (the one that unlocks the DLC's weapon arms): the Security Arm. The mod adds three recipe unlocks of its own (`Research/recipeunlocks.xml`, ids `prostheticsplus_medicalimplants`, `prostheticsplus_medicarm` and `prostheticsplus_securityarm`). The DLC unlocks every unlock prefab of a technology when the research finishes, so these replace none of the DLC's unlocks. The research screen does not list them (its lines are the DLC's own), so each item's description names its research. Nothing else is gated: the Advanced Medic Arm follows the Medic Arm, and the Tracheal Calyxanide Infuser and the Subdermal Panacea Weave follow the Immuno-Enhancer, through their ingredients.
- **Stores:** the Descendant Medical Merchant (`merchantmedicaldescendants`) sells the Regenerator and the Immuno-Enhancer at reputation 20 with the Descendants, at least one of each in stock, base prices 560 and 350, and the Medic Arm as before (700, at least two). The Descendant Arms Dealer (`merchantarmorydescendants`) sells the Security Arm with the DLC Harpoon Gun Arm's entry: reputation 40, at least two, base price 900. The Infuser and the Panacea Weave are still not sold.
- **Research step** (LuaCs, `Lua/research.lua`, `Events/research.xml`): a campaign that finished one of the three researches before 1.0.6 never gets the new unlocks from the DLC. Lua cannot read the DLC's research: with C# scripting off (the LuaCs default) LuaCs refuses every `HomeAndHarbor` type, so no Lua file names one. Instead, once a round in a campaign, the step starts the mod's hidden event `prostheticsplus_research` (`EventManager.TryTriggerEvent`). The event tags a Team1 player (TagAction `player`, which keeps looking until one is there; a downed player counts), then asks the DLC's `CheckTechnologyAction` about Sterile Facilities, Cybernetic Enhancement and Combat Cybernetics in turn. The three checks are actions of the event itself, none nested in another and none with a Failure: a check that fails without one counts as finished (`BinaryOptionAction.DetermineFinished`), so the event goes on to the next. For each finished research a status effect (`unlockrecipe`) unlocks its recipes for that player's team, so a campaign with only some of the researches gets their recipes. It shows no dialog and no text; the game shows its own "recipe unlocked" message. Round start arms the step, and the first think of the round starts the event, once. A Lua reload mid-round starts it again, which is harmless: the game ignores a recipe already known. A research finished later in the round unlocks its recipes through the DLC itself. Only where the game is authoritative (single player, the server); the server sends the recipes to the clients. Console: `[ProstheticsPlus] research step on (v1.0.10): ...` at load; `[ProstheticsPlus] research step: started the research check (prostheticsplus_research)` once; `[ProstheticsPlus] research step off: <reason>` once on a failure or a missing event, which turns only this step off. Run in game by the owner on 2026-12-16: the recipes unlocked at the round start.
- **`pp_research`:** prints whether the event is loaded, whether the step started it this round, and for each of the four recipes by name (Subdermal Regenerator, Subdermal Immuno-Enhancer, Medic Arm, Security Arm) whether you have it: yes, no, or unknown when no character asks. Lua cannot see the researches themselves, so it does not show them. It starts and changes nothing. In multiplayer it runs on the server, with the same permission as `pp_armquality`.
- **Without LuaCs**, a campaign that finished one of these researches before 1.0.6 cannot craft its items and must buy them. **Outside a campaign** nothing unlocks these four recipes.
- **Upgrade:** the gates change no saved item. They take away recipes that 1.0.4 players have now (the Medic Arm, the Security Arm and the Immuno-Enhancer) until the research is done or, in an old campaign with the research already done, until the research step runs.

## Cybernetic Descendant Scooter Leg

The DLC's **Descendant leg** with the **scooter leg**'s motor attached behind the calf, tinted a warm grey. It needs no Lua and does what both legs do:

- walking: the Descendant leg's 10% faster movement and its bite wound protection;
- swimming: the scooter leg's faster swimming. It holds one **battery cell**; while you swim fast it drains the battery, blows bubbles and makes the scooter's sound, and lets you swim fast while dragging someone or carrying something heavy, exactly as the scooter leg does.

**Both speed bonuses need a charged battery cell in the leg.** The leg keeps the scooter leg's battery requirement, and the game applies a worn item's speed bonuses only while that requirement is met (`Character.cs:6608`), so without a charged, unbroken battery it walks and swims at normal speed. The bite wound protection works without one.

The motor is a second picture on the same leg, placed by its origin; that it shows on both legs and both facings is read from the game's code and drawn by `tools/render_leg.ps1`, not seen in game.

- **Make it** at a **Descendant fabricator** from one **Descendant leg** and one **scooter leg**: base time 20 seconds, medical 50 (the skill sets only the speed), no research. Both must be undamaged. Take the battery out of the scooter leg first: by the game's code it drops loose at the fabricator (`Fabricator.cs:446-458`).
- **A worn leg counts as an ingredient.** The fabricator also takes ingredients from your own inventory, prosthetic slots included (`Fabricator.cs:938-942`), so take off a Descendant or scooter leg you wear and want to keep.
- **Deconstructing** it (15 seconds) gives what the Descendant leg gives: two titanium-aluminium alloy, two steel and an FPGA circuit. Take its battery out first; by the game's code it comes out with the outputs (`Deconstructor.cs:352-362`).
- **No store sells it.** You can sell it, at a base price of 1200 marks (the Descendant leg's 800 plus the scooter leg's 400). It never shows up as loot.

## Mag-Lock Cybernetic Leg

New in 1.0.4, not run in game. The vanilla **Cybernetic Leg** with magnetic clamps in the foot and one **battery cell** slot, tinted steel blue. It walks like the vanilla leg. **With LuaCs**, when the submarine you are in takes an impact strong enough to throw the crew, the clamps lock to the deck: a wearer standing on a deck is not thrown, and takes none of the impact damage or stun the strongest impacts give. Without LuaCs it is a plain Cybernetic Leg with an unused battery slot.

- **Standing on a deck** means alive, on your feet with the floor under you, not in water, not climbing a ladder, not knocked down, stunned or unconscious. Swimming, climbing, a flooded room, or being outside the submarine (or in another one): the leg does nothing. On a ladder or seated at a station (a periscope, the helm or another station that places your limbs) the game already keeps you from being thrown, so the leg leaves you to the game and costs no charge.
- **Each absorbed impact costs the cell** 5 charge for the weakest impact that throws anyone, rising evenly to 15 for the strongest. The cost is the same for every cell (since 1.0.9), so one that holds more lasts longer: a full normal battery cell (100) holds you through 7 to 20 impacts, a masterwork one (130) 9 to 26, a normal Fulgurium Battery Cell (200) 14 to 40. A cell with any charge holds you; one holding less than the cost is emptied to 0. An empty cell, or no cell, does not, and you are thrown as normal. With two Mag-Lock legs, the right leg's cell pays if it holds the whole cost, otherwise the left's; when neither does, the first with any charge (right, then left) is emptied.
- The game leaves a thrown character alone for 5 seconds afterwards; an absorbed impact starts the same 5 seconds, so no impact in that time costs anything, and your screen does not shake for an absorbed impact.
- **Multiplayer:** the server (with LuaCs and the mod) charges the cell; every player's game holds its wearers too, so it does not show a throw the server skipped.
- **Make it** at a **fabricator** from a **Cybernetic Leg**, two **steel bars** and an **FPGA circuit**: base time 20 seconds, mechanical 40, no research. A worn Cybernetic Leg counts as an ingredient, as with the scooter leg.
- **Deconstructing** it (20 seconds) gives back the two steel bars and the circuit, not the Cybernetic Leg. Take its battery out first.
- **No store sells it.** You can sell it, at a base price of 1136 marks (the leg's 1000, the steel's 2 x 28 and the circuit's 80). It never shows up as loot. Being a new item, nothing in a save needs converting.

## Bots and leg batteries

Needs LuaCs (on the server, or your own game in single player). New in 1.0.9, not run in game. The game's bots change the battery of a handheld scooter once it is empty, but never check how full a worn leg's is. With this feature, a **bot** wearing a leg prosthetic whose battery cell is **below 20%** swaps in the spare with the most charge it carries (90% of a fulgurium cell beats a full normal one).

- **Which legs:** any worn leg with a battery cell in its first slot: the DLC's Underwater Scooter Leg, the Cybernetic Descendant Scooter Leg, the Mag-Lock Cybernetic Leg, and other mods' legs built the same way. An empty slot stays empty, also when the game itself has emptied it (by the code, a fighting bot can take its leg's cell for a stun baton that has none).
- **Who:** bots only, checked every five seconds while they can use their hands (not while unconscious, stunned or handcuffed). Your own character and other players' are never touched.
- **The spare** is a cell in the bot's plain inventory slots or in the toolbelt or backpack it wears. A cell in its hand or inside another tool is never taken. The spare needs at least 20% and more charge than the old cell; if the leg's cell is completely empty, any charge will do.
- **The old cell** is kept: it takes the spare's place, or goes to a free slot of the inventory or the bag. If the spare comes from a stack and there is no free slot, the bot uses a spare that is alone in its slot, and without one nothing is moved. This feature does not put the old cell in a charger.
- **Bots do not fetch cells** from cabinets or chargers with this feature: give them a spare.
- The console says `[ProstheticsPlus] leg battery on` at load and one line per swap, such as `Ada changed a leg battery (15% for 100%)`. If it fails, it says `leg battery off: <reason>` once and stops until the next load.
- Nothing is saved and no item changes, so legs in an existing save need no converting.

## Tool wheel

Needs LuaCs on your own game (see [Requirements](#requirements)). It works for every arm prosthetic with several modes: the utility arm, the medic arms, the DLC's arm blade and the other [DLC weapon arms](#descendant-arms) this mod changes, and other mods' arms.

- **Tap** the arm's mode key: the arm switches to the next mode, as without the wheel, but when you let go of the key instead of when you press it. With [Skip the flashlight when cycling](#settings) ticked, a tap (or a turn of the mouse wheel, if that is your mode key) passes over the flashlight.
- **Hold** the key for about a quarter of a second: a compact wheel (about 300 pixels across at normal interface scale, larger with a larger HUD scale) opens around the mouse cursor. It is drawn from the game's own art: the sonar display's dark band, pale ring and tick marks, the game's hand slot icon for the bare hand at the top, and each tool's own inventory icon clockwise from there. Slices show only icons, never text: a tool with no picture of its own shows the game's bag slot icon, and the light slice shows a round indicator light, the game's power indicator bulb (since 1.0.7, run in game by the owner): lit while the light is on, unlit while it is off, and unlit and dimmer while it cannot shine. A green dot on the rim marks the mode you are in. Move the cursor towards a slice: it glows green and its name shows in the middle, in the game's heading font, on one line or two (a name too long for the hub moves to the small font), with **release to select** under it. Let go of the key to switch straight to it. With the cursor back in the middle the centre reads **Cancel** and **release to keep mode**, and letting go changes nothing. All text stays inside the hub.
- The wheel also has a **Light: on/off** slice for every arm of this mod: it switches the [arm light](#arm-light)'s beams and glows, in single player and in multiplayer. Another mod's arm with a light of its own gets the slice in single player, as before.
- The art, fonts and colours all come from your own install; the mod ships no image. If a picture cannot be loaded, that part of the wheel is drawn with plain lines instead, and the console says so once.
- Each key drives its own arm: the left-arm key the left arm's wheel, the right-arm key the right arm's. By default the left-arm key (previous fire mode) is **N** and the right-arm key (next fire mode) is **M**; change them in Settings, Controls.
- The wheel stays out of the way while the game is paused, a menu, the console, the tab menu, an event dialog or the chat is open, the health window is open, or your character is stunned, unconscious or has locked hands: the key then works as without the wheel.
- A mode key bound to a mouse button (such as Mouse 4 or Mouse 5) works as a key does (since 1.0.7): a click cycles when you let go, a hold opens the wheel. The game reports a mouse button as hit only when it is released, so the wheel starts the press when the button goes down and skips the game's own cycle on the release. A mode key bound to the mouse wheel only cycles, one mode per scroll step: a scroll cannot be held, and turning the wheel on and on never opens the tool wheel. A mouse button press whose release the game never sees (the window lost focus while the button was held) is cancelled: nothing is picked and nothing cycles. A button still held after you switch character or put the arm back on counts as a new press. In multiplayer, or in single player with pause on focus loss turned off, a keyboard key held while the window loses focus still ends as a release, as in 1.0.6: a short press cycles and an open wheel picks its highlighted slice (with the default setting single player pauses and the press is dropped). A keyboard key already held when the wheel first reads it (held while the game loads or while a menu closes, before its first normal press) can open the wheel once if you keep holding, but letting go changes nothing; after its first normal press it is known as a keyboard key, and the kind is forgotten when the wheel reloads. With Shift held as well it does nothing, and the first Shift + mouse button press after the wheel loads puts the tool away when the button is let go, not as it goes down. In multiplayer two clicks faster than the server's answer can count as one, as with the game's own mode keys. Run in game by the owner on 2026-12-18: a click, a hold, Shift + the button and the keyboard keys worked. Not run: the menu, focus loss, character switch, mouse wheel and held-at-load cases above, and multiplayer.
- **Multiplayer**: the wheel asks the server to switch the same way the game does, so the server needs no Lua. This has not been run in game. When you host, your game is also a client of your own server, so the same applies. If the request call fails outright, the console shows `[ArmWheel] tool wheel off: <reason>` once and the keys cycle as usual. The game writes the request out later, outside the script: if instead the console shows red errors about the arm's event and taps do nothing, the wheel cannot notice. Report it; until it is fixed, playing without LuaCs gives back the normal mode keys.
- **Short names** such as "Bone Saw" come from the mod's texts. The game loads texts only when it starts or the mod list changes, so after updating the mod restart the game; until then the hub shows the tools' full names ("Medic Arm (Bone Saw)").
- **Console**: at load, `[ArmWheel] tool wheel on (v6): ...`. Other mods can ship the same wheel; only the newest copy runs, and an older copy that loads later steps aside.

## Settings

Needs LuaCs on your own game (see [Requirements](#requirements)). New in 1.0.10; not run in game. The game's **Settings > Mod Settings** page has a key and four boxes for Prosthetics Plus. A change counts when you press Apply, also mid-round.

- **Arm in front** (on by default): the [arm in front](#arm-in-front) drawing. Off: within half a second every character's arms and held items are drawn as the game draws them.
- **Skip the flashlight when cycling** (off by default): tapping an arm's mode key goes from the tool before the flashlight to the one after it, or to the bare hand. The flashlight stays in the arm, with its mode number and its battery, and on the [tool wheel](#tool-wheel): on most arms the battery goes in through the held flashlight or the [arm check](#arm-check) window. Leave it off if your mode key is the mouse wheel: a scroll cannot open the tool wheel, so you could not reach the flashlight. When the wheel is off or stays out of the way (for example with the health window open), the keys cycle through every mode as in the game, the flashlight too.
- **Alt + arm key opens the arm check** (on by default): off, only the arm check key and the console command open the window.
- **Arm check key** (F9) and **Warn about my arms** (on by default): the [arm check](#arm-check) window's key and its on-screen warnings.
- **Per player:** saved on your own computer, never sent; a server has no page and no say.
- **Console:** at load, `[ProstheticsPlus] settings page on`. If the page cannot be read, `[ProstheticsPlus] settings page unavailable, using the defaults: <reason>` once, and every box keeps its default. If the key cannot be read, alone or with the page, also `arm check key setting unavailable, using F9: <reason>`.

## Arm check

Needs LuaCs on your own game, and in multiplayer on the server too for the buttons (see [Requirements](#requirements)). New in 1.0.10; not run in game. **Alt + an arm's mode key** (either Alt; the arm keeps its tool, and its side is green in the window), **F9** (change it in the [settings](#settings)) or the console command `pp_armcheck` opens and closes a window with one column per arm of this mod you wear, each arm's name in the color of its quality.

- **Arm battery:** the arm's one cell, its charge and the tool it is in now ([one battery per arm](wiki/Arm-Light-and-Battery.md)). A cell in another of the arm's tools shows in that tool's row.
- **Tanks:** the welding tool, plasma cutter, flamer, steam cannon and propulsor each show their own tank.
- **Harpoons and flares** (the Diver's Arm): the harpoon gun's spears have buttons too, and the flare launcher has a row for each of its two slots. They move as stacks. **Load** or **Swap** lists every stack you carry that the slot takes, and **Use** puts in as much as fits: more of the same kind tops the stack up (a full one stays as it is), another kind replaces it. The launcher fires slot 1 first.
- **Everything else** (a gun stored in the harpoon gun, syringes, medicine, HMG ammo, phosphorus, a mounted weapon) is listed without buttons.
- **Swap / Load:** lists what you carry that is right for that tool, fullest first, from your inventory, your hands and the storage items you carry (toolbelt, backpack, toolbox). Not from a diving suit, a mask, another tool or storage that runs on a battery itself (the Artifact Transport Case, the Cargo Scooter), and nothing empty. The old tank or cell goes to your inventory or bag.
- **Take out:** puts it in your inventory, else in a storage item you carry. With no room nothing moves, and the window says so.
- **Warnings:** a banner in the window, and one message on screen when it happens. *More than one battery in an arm*: **Keep the fullest** keeps the cell with the most charge and puts the others away. A second cell usually comes from a time without LuaCs, when each tool uses its own. *A battery in another tool than the one using it* (alone in a stowed baton or sonar, say): **Put it back** moves it to where the arm uses it; every battery move in the window does that too. Both are said only while the arms share one battery: with that off, or on a server without LuaCs, each tool uses its own cell. *Wrong tank*: the welding tool and the plasma cutter accept both kinds of tank and explode on the wrong one.
- **It closes** with the key, its X or Escape, when you take the arms off, when you die or change character, and at round end. Nothing is paused.
- **Multiplayer:** the window only asks; the server checks that the arm and the item are yours, moves it and answers. Without LuaCs and this version on the server the window still shows everything, and a button says `No answer from the server`. The same line comes up when only the answer was lost, so look at the arm before trying again.
- **Console:** at load, `[ProstheticsPlus] arm check on: ...`. A failure logs `[ProstheticsPlus] arm check window off: <reason>` once.

## Arm in front

Needs LuaCs on your own game (see [Requirements](#requirements)). On unless you turn it off in the [settings](#settings). The game draws a character's right arm in front of the body and the left arm behind it, and when the character turns it mirrors the picture without changing that order, so a left arm prosthetic is behind the body whichever way you face. With this feature and an arm prosthetic worn, the **left arm is drawn in front while you face right** and the **right arm while you face left**.

- **Who:** human characters wearing anything in the left or right arm prosthetic slot: this mod's arms, the DLC's, vanilla ones and other mods'. Everyone else is left as the game draws them.
- **What:** facing right, the left arm, forearm and hand take the right ones' draw depths and the right ones take the left's, so the left arm is in front. Facing left, nothing changes: the right arm is in front, as the game draws it. The values the game set are exchanged, never replaced, and a limb's exclusive conditional sprites (sprites that replace it while a condition holds) are exchanged with it. Worn sprites that follow their limb's depth follow it here too; every arm sprite in this mod does.
- **Held items** follow their hand: a tool in the front arm's hand is drawn in front with that arm, a tool in the back arm's hand behind the body, and a two-handed item in the front hand's place, between the arms. The game's rule for the head stays: the front hand's tool is drawn in front of the head, the back hand's behind it.
- **When:** checked every frame, after the game moves the characters and before it draws them, so a turn is never drawn with the old order. A new wearer is found within half a second. Taking the arm off, a round ending and the mod stopping give every character the game's order back. When the game rebuilds a character's draw order (a new limb, a reset), the swap is applied again; it is never applied twice.
- **Per player:** it only changes how your own game draws characters. Nothing is sent to the server or to other players, and a player without the mod or LuaCs sees the game's order. A dedicated server registers nothing for it.
- **Limits** (read from the game's code, not seen in game):
  - Torso and back items that set their depth from the left arm (the grenade launcher and the heavy machine gun worn on the back, and some security and engineer talent items) are drawn in front of the body while their wearer faces right with an arm prosthetic.
  - A character from another mod whose ragdoll puts the left arm in front by default keeps a stable order, but the opposite arm ends up in front when it faces right.
  - On a diving suit, the sleeves follow their arm, but where an upper sleeve meets a lower one the overlap at the elbow can look different facing right.
  - Handcuffs draw their right-hand part at a fixed depth in front of the body, so facing right it stays in front while the right arm goes behind.
  - The held-item rule patches a game method by its compiled name. A game update can rename it: then the patch fails, the console says `arm depth off: <reason>` and the whole feature turns itself off, giving every character the game's order back.
  - Reading the facing and exchanging the limbs' depths worked in the first build's run in game; whether held items followed was not reported. If an engine call fails, the console says `arm depth off: <reason>` once, every changed character gets the game's order back, and the feature stops until the next load.
- **Console**: at load, `arm depth on` (on your own game only; a dedicated server shows nothing for it).

## Health key shortcut

Needs LuaCs on your own game (see [Requirements](#requirements)). New in 1.0.4; not run in game.

- **Shift + health key: straight to Augments and prostheses.** With no health window open, hold **Shift** (either one) and press the health key (whatever you bound to Health; H by default): the health window opens as it does for the health key alone, already on its **Augments and prostheses** view, where prostheses, eyes and implants are worn. Where the game opens a focused crew member's window instead of yours, that window opens on that view when you may reach their augment slots, and on the health view otherwise.
- **With your own health window open**, Shift + the health key flips it between Augments and prostheses and the health view without closing it. The game closes the window on the key and the script opens it again in the same update, before anything is drawn, so no closed frame should show (read from the game's code). As on any open, the limb under the mouse is forgotten.
- **Another character's health window** closes as with the health key alone: the game deselects that character on your game and on the server, so it cannot stay open.
- **The health key alone** works as before. Shift is also the game's default run key, so pressing the health key while running opens Augments and prostheses, and with your own window open flips its view where the key alone would close it (release Shift to close). It is unrelated to Shift + an arm's mode key, which puts the arm's tool away (the bare hand).
- **Not:** while the game is paused or the pause or settings menu is open, while you type in a text box (the chat or the console), with no character of your own, while your character cannot act (stunned or unconscious), when your health window is disabled, or when you may not reach the augment slots.
- **Multiplayer:** it runs on your own game only; the server sees the same health key press as without it and needs no Lua for it. Not run in multiplayer.
- **Console:** at load, `[ProstheticsPlus] health key shortcut on (v1.0.10): ...`. If a game call fails, `[ProstheticsPlus] health key shortcut off: <reason>` once, and the health key works as without the script.

## Compatibility

- **Overridden game items**: the utility arm part overrides the DLC's `utilityarmprosthetic` (and the arm's description text), the DLC's `utilityarm_weldingtool` (only to give it the beam and keep its quality stats), and the DLC's `utilityarm_screwdriver` and `utilityarm_wrench` (only to give them the glow and the small body it needs); the [Descendant arms](#descendant-arms) override the DLC's `flamerarmprosthetic`, `prosthetichmgarm`, `kinetichammerprosthetic`, `armbladeprosthetic` and `prosthetic_propulsionarm`, their tools `flamerarm_flamer`, `prosthetichmgarm_hmg`, `kinetichammer`, `armblade_blade` and `prosthetic_propulsionarm_propulsionitem`, and the description texts of the first three arms and of the kinetic hammer. Any other mod that also overrides one of them conflicts with this one; only one version can be active, and the load order decides which (the mod higher in the list wins). If the other mod's arm wins and has fewer tool slots than this mod's (six on the utility arm, two on the DLC weapon arms), this mod's Lua leaves that arm alone and says so in the console. The crude DLC arms are not overridden.
- The medic arms, the Diver's Arm, the Security Arm, the Steam Cannon Arm, the three eye prosthetics, the seven chest and throat implants, the scooter leg and the Mag-Lock leg are new items. They override no game or DLC item, text or research file, so they work next to other mods. You can wear any of the arms on either side, together with another prosthetic arm.
- **Research:** since 1.0.6 the mod adds three research unlocks of its own (`prostheticsplus_medicalimplants` for the DLC's Sterile Facilities, `prostheticsplus_medicarm` for Cybernetic Enhancement, `prostheticsplus_securityarm` for Combat Cybernetics). They replace none of the DLC's unlocks. It also adds one hidden event of its own (`prostheticsplus_research`), in no event set, so the game never picks it by itself; it overrides no event.
- **Don't enable Utility Arm Plus or Medic Arm next to this mod**: it already contains both.
- If a DLC update changes the utility arm or one of the five weapon arms or their tools, this mod's copy of it stays as it is until the mod is updated. `tests/check_xml.py` detects that.

## Removing the mod

- Take the oxygen tank out of the utility arm's plasma cutter and the battery out of its flashlight first, or they are lost with the tools. When the mod is disabled, the plasma cutter, crowbar and flashlight vanish from every utility arm and the arm goes back to its four DLC modes; its screwdriver, wrench and welding tool stay and go back to the DLC's, with no light.
- The DLC's Flamer, HMG, Kinetic Hammer, Armblade and Propulsion arms go back to the DLC's versions: the flashlight vanishes from them with the battery in it (take it out first), and the first three lose the bare hand again.
- Medic Arms, Advanced Medic Arms, Diver's Arms and Security Arms disappear with the mod, together with what their pouches, guns, sonars, batons, flashlights and flare launchers hold, a weapon mounted on a Security Arm and a gun stored in a Diver's Arm's gun (take them out first). So do the three eye prosthetics, the seven chest and throat implants, the scooter leg and the Mag-Lock leg, with the battery in each leg.

## Multiplayer

Every player needs the mod.

- **Upgrade step and automatic hand:** the server (or, when you host, your server) adds the tools to old arms and handles automatic hand pickups for every arm; LuaCs is needed on the server for those. A joined client's console says `auto hand on (multiplayer client: the server handles pickups)` and `loaded (..., multiplayer client): the server upgrades the arms.` See [Automatic hand](#automatic-hand) for how it behaves in multiplayer.
- **Medic arms:** saw surgery and the tool wheel run on each player's own game, so only the players who use them need LuaCs; the server needs no Lua for them.
- **Security Arm's weapon mount:** needs LuaCs and the mod on the server (it mounts and unmounts) and on each player's game (it opens the mount slot); see [The weapon mount](#the-weapon-mount).
- **Arm light:** the flashlight mode needs no Lua. The beams and glows need LuaCs on the server (it lights them and drains the batteries) and on the game of the player who switches them (the wheel sends the switch); see [Arm light](#arm-light).
- **One battery per arm:** needs LuaCs on the server only (it moves the cells and sets their charge; the game sends both to every player). Not run in multiplayer.
- **Arm quality:** runs on the server and on each player's game (each works the levels and the gun slot out from what it sees); every machine needs LuaCs for it. The `pp_armquality` command runs on the server, and players see its change from the next round or load. Not run in multiplayer.
- **Harness cap:** runs on the server and on each player's game (each works it out from what it sees); every machine needs LuaCs for it. Not run in multiplayer.
- **Flare launcher:** firing needs LuaCs on the server only (it fires; the game sends the flare's flight and light to every player, the light up to half a second late). Its coil-rifle look is arm quality's, worked out on each player's game; the loaded flare is drawn by the game itself. Not run in multiplayer.
- **Arm in front:** runs on each player's own game, for what that player sees; the server needs no Lua for it. Not run in multiplayer.
- **Arm check:** the window and its warnings run on each player's own game; the moves run on the server, which needs LuaCs and this version for them and for the battery warnings (the client asks it once a round if the arms share one battery). Not run in multiplayer.
- **Health key shortcut:** runs on each player's own game; the server sees an ordinary health key press and needs no Lua for it. Not run in multiplayer.
- **Research step:** runs on the server only (the event runs there too); the game sends the unlocked recipes to every player. `pp_research` runs on the server. Read from the source, not run in game.
- **Mag-Lock leg:** runs on the server and on each player's game (each keeps the braced wearer from being thrown; only the server charges the cell, and the game sends its charge to every player); the server and every player's game need LuaCs for it. Not run in multiplayer.
- **Bots' leg batteries:** runs on the server only; the game sends the moved cells to every player. Not run in multiplayer.
- A dedicated server registers nothing client-side.


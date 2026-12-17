# Chest Implants

Prosthetics Plus adds three chest implants built from the vanilla **Body Armor**, the Home & Harbor DLC's **Body Armor (Descendants)**, and the vanilla **Safety Harness**. They are worn in the **Health Interface** slot, leaving your Outer Clothing slot free for a diving suit or another vest. Version 1.0.4 adds four [medical implants](#medical-implants) for the same slot, the **Subdermal Regenerator**, the **Subdermal Immuno-Enhancer**, the **Tracheal Calyxanide Infuser** and the **Subdermal Panacea Weave**, which treat the wearer instead of protecting.

The three armor and harness implants were run in game on 2026-12-10 (single player, Barotrauma 1.15.38.1): each showed its port and description, installed in the health window, worked under a diving suit, and two were worn together with the Health Interface Second Slot mod. The harness cap has not been run in game yet. On 2026-12-13 the four medical implants' effects were run in game (single player, build 6d4a6d0, the implants spawned): the Subdermal Regenerator, the Subdermal Immuno-Enhancer, the Tracheal Calyxanide Infuser and the Subdermal Panacea Weave treated the afflictions as described, with no fault found. Not run: crafting or deconstructing any of them, the Infuser's and the Weave's port position, and multiplayer.

## How they work

- **Slot:** Health Interface (the same slot as eye prosthetics and the Gene Splicer). You install and remove them by hand in the health window; no amputation or surgery is required.
- **One slot in vanilla:** Because Barotrauma has one Health Interface slot, you cannot wear a chest implant at the same time as an [eye prosthetic](Eyes.md) or a Gene Splicer. A separate mod, Health Interface Second Slot (not yet published), is planned to add a second slot.
- **Two-thirds protection:** Every armor or harness implant provides two-thirds of the original item's damage reduction and water-flow resistance.
- **Look:** Each implant adds a small tinted port on the chest (the Calyxanide Infuser's and the Panacea Weave's at the throat) with a faint glow (range 12, no shadows). It does not attract monsters. Outer armor draws over the port, and a diving suit hides the port (its faint glow still shows).
- **LuaCs requirement:** All seven implants work without Lua For Barotrauma (LuaCs). With LuaCs enabled, the **harness cap** applies when wearing both the Integrated Safety Harness and a vanilla Safety Harness.

## How to get them

All three implants are craft-only: none is sold in stores and none spawns as loot. All crafting ingredients must be undamaged. Deconstructing returns the original armor or harness, while the 2 Titanium-Aluminum Alloy are not returned.

| Implant | Fabricator | Time | Skill | Ingredients | Deconstruct | Base value | Port tint |
|---|---|---|---|---|---|---|---|
| **Subdermal Body Armor** | Fabricator | 30 s | Weapons 50 | 1 Body Armor, 2 Titanium-Aluminum Alloy | 40 s -> 1 Body Armor | 780 | Pale blue |
| **Subdermal Descendant Armor** | Fabricator (Descendants) | 30 s | Weapons 50 | 1 Body Armor (Descendants), 2 Titanium-Aluminum Alloy | 40 s -> 1 Body Armor (Descendants) | 800 | Pale violet |
| **Integrated Safety Harness** | Fabricator | 30 s | Mechanical 50 | 1 Safety Harness, 2 Titanium-Aluminum Alloy | 20 s -> 1 Safety Harness | 420 | Amber |

The Integrated Safety Harness recipe does not require the Mechanic's Safety First talent, since it takes an existing Safety Harness as an ingredient.

## How to use them

1. Craft the implant at its fabricator from the original armor or harness plus 2 Titanium-Aluminum Alloy.
2. Open the health window and place the implant in the Health Interface slot.
3. Protection applies automatically while worn, and your Outer Clothing slot remains free.

## Compared with vanilla

### Subdermal Body Armor and Subdermal Descendant Armor

Both cover the **torso** only, deflect projectiles, and play the armor hit sound. In the game files, vanilla Body Armor and DLC Body Armor (Descendants) have identical protection values, so both subdermal implants have identical protection as well.

| Stat | Body Armor / Body Armor (Descendants) | Subdermal Implant | Why |
|---|---|---|---|
| Slot | Outer Clothing | Health Interface | Leaves Outer Clothing free for another suit or armor |
| Protected limb | Torso | Torso | Matches the original armor |
| Burn damage taken | 0.90x (10% reduction) | 0.93x (7% reduction) | Two-thirds of original reduction |
| Blunt trauma, lacerations, gunshot wounds | 0.30x (70% reduction) | 0.53x (47% reduction) | Two-thirds of original reduction |
| Bite wounds, explosions | 0.50x (50% reduction) | 0.67x (33% reduction) | Two-thirds of original reduction |
| Bleeding | 0.20x (80% reduction) | 0.47x (53% reduction) | Two-thirds of original reduction |
| Deflects projectiles | Yes | Yes | Kept from the original armor |
| Fabricate | 30 s, Weapons 40, 3 Ballistic Fiber | 30 s, Weapons 50, 1 original armor + 2 Titanium-Aluminum Alloy | Upgrade on top of an existing armor |
| Base value | 480 (Body Armor) / 500 (Descendant) | 780 / 800 (not sold, not loot) | Original value plus 300 for 2 Titanium-Aluminum Alloy |
| Deconstruct | 40 s -> 2 Ballistic Fiber | 40 s -> 1 original armor | Recovers the original armor; alloy is spent |

### Integrated Safety Harness

Covers the **torso, both upper arms, both forearms, and both hands** (the same limbs as the vanilla Safety Harness, without hiding your arms).

| Stat | Vanilla Safety Harness | Integrated Safety Harness | Why |
|---|---|---|---|
| Slot | Outer Clothing | Health Interface | Leaves Outer Clothing free while keeping harness protection |
| Protected limbs | Torso, both upper arms, forearms, hands | Torso, both upper arms, forearms, hands | Matches the original harness |
| Laceration damage taken | 0.10x (90% reduction) | 0.40x (60% reduction) | Two-thirds of original reduction |
| Burn damage taken | 0.10x (90% reduction) | 0.40x (60% reduction) | Two-thirds of original reduction |
| Stun taken | 0.25x (75% reduction) | 0.50x (50% reduction) | Two-thirds of original reduction |
| Water-flow resistance | 90% (0.90) | 60% (0.60) | Two-thirds of original resistance |
| Talent required to craft | Safety First (Mechanic) | None (takes an existing Safety Harness) | Anyone who owns a harness can implant it |
| Fabricate | Fabricator, 30 s, Mechanical 25; 2 Rubber, 1 Steel Bar, 2 Organic Fiber | Fabricator, 30 s, Mechanical 50; 1 Safety Harness, 2 Titanium-Aluminum Alloy | Upgrade on top of an existing harness |
| Base value | 120 | 420 (not sold, not loot) | Original value plus 300 for 2 Titanium-Aluminum Alloy |
| Deconstruct | 20 s -> 1 Rubber, 1 Steel Bar, 1 Organic Fiber | 20 s -> 1 Safety Harness | Recovers the harness; alloy is spent |

## The harness cap (LuaCs)

Without a cap, wearing an Integrated Safety Harness (60%) together with a vanilla Safety Harness (90%) adds up to 150%, which Barotrauma clamps to **100%** water-flow resistance.

With Lua For Barotrauma (LuaCs) enabled:

- Wearing **both** the Integrated Safety Harness and a vanilla Safety Harness caps the pair at **95%** water-flow resistance (instead of 100%).
- Wearing only the Integrated Safety Harness gives **60%**, and wearing only a vanilla Safety Harness gives **90%**.
- Carrying a vanilla Safety Harness in your inventory without wearing it does not trigger the cap.
- With the Health Interface Second Slot mod, the implant counts in either health interface slot, and two implants make 95% with or without the harness, never the game's 100% (read from the code, not run in game).
- Other sources of water-flow resistance (talents, afflictions, or other gear) still add on top of the pair up to 100%.
- In multiplayer, every machine (the server and each player's game) calculates the cap locally, so every machine needs LuaCs for it. See [Install and Multiplayer](Install-and-Multiplayer.md).
- Without LuaCs, wearing both items together reaches 100% water-flow resistance.

## Medical implants

New in 1.0.4. Four implants for the Health Interface slot that treat the wearer instead of protecting: they give no damage reduction. Each wears the small port with a faint glow (range 12, no shadows, no monster attraction): the Regenerator and the Immuno-Enhancer on the chest, the Calyxanide Infuser and the Panacea Weave at the throat. Every effect runs while the implant is worn (a Wearable `OnWearing` effect on the wearer, which the game applies every frame while the item is worn in that slot, `Wearable.cs:546-560`, `:748-777`). None needs LuaCs, none causes lasting organ damage, and none touches Husk Symbiosis. `tests/check_xml.py` reads these from the installed game: the gene's heal, the husk infection resistance maximum, Drunk Vulnerability's decay, the antibiotics' infection rate, Husk Symbiosis' purge, the ingredients' prices and the icons. The recipes, times, tints and the alcohol hold (10, added at 2 per second) are fixed in the tests. **Effects run in game once** (2026-12-13, single player, spawned): each treated the afflictions as described, no fault found; crafting, deconstructing, the throat ports' position and multiplayer not run.

All four are made at the **Medical Fabricator**. Since 1.0.6 the Subdermal Regenerator and the Subdermal Immuno-Enhancer need research and are also sold ([below](#research-gates-106)); the Infuser and the Panacea Weave need no research of their own (they take an Immuno-Enhancer, or an Infuser) and are not sold. None spawns as loot. A worn implant counts as an ingredient (the fabricator also takes from your own inventory, worn items included, `Fabricator.cs:938-942`), so take off an Immuno-Enhancer or Infuser you want to keep before making the next one. All ingredients must be undamaged (for the Panacea Weave's Alien Power Cell, whose condition is its charge, that means a full cell; read from the item files, not run in game).

| Implant | Time | Skill | Ingredients | Deconstruct | Base value | Port |
|---|---|---|---|---|---|---|
| **Subdermal Regenerator** (Sterile Facilities research) | 30 s | Medical 50 | 2 Titanium-Aluminum Alloy, 1 FPGA Circuit, 2 Plastiseal, 2 Stabilozine | 40 s -> 2 Titanium-Aluminum Alloy, 1 FPGA Circuit | 560 | Chest, green |
| **Subdermal Immuno-Enhancer** (Sterile Facilities research) | 20 s | Medical 40 | 2 Broad-spectrum Antibiotics, 1 FPGA Circuit, 1 Titanium-Aluminum Alloy | 40 s -> 1 FPGA Circuit, 1 Titanium-Aluminum Alloy | 350 | Chest, pale yellow |
| **Tracheal Calyxanide Infuser** | 30 s | Medical 60 | 1 Subdermal Immuno-Enhancer, 2 Calyxanide, 1 FPGA Circuit | 40 s -> 1 FPGA Circuit, 1 Titanium-Aluminum Alloy | 1450 | Throat, husk-resistance green |
| **Subdermal Panacea Weave** | 30 s | Medical 60 | 1 Tracheal Calyxanide Infuser, 2 Broad-spectrum Antibiotics, 1 Alien Power Cell | 40 s -> 1 FPGA Circuit, 1 Titanium-Aluminum Alloy | 1790 | Throat, cyan |

The base value is the ingredients' base values summed. The inventory icon is the main medicine's (Plastiseal, Antibiotics, Calyxanide), tinted; the Panacea Weave's is Antibiotic Glue's, which no other implant uses.

**Two at once** (with the Health Interface Second Slot mod; read from the code, not run in game): each copy runs its own effects, so two Regenerators heal twice as fast (0.2 wound damage and 0.2 burns per second, still below the gene's next tier at 0.35), and two Immuno-Enhancers still hold the alcohol sensitivity near 10.

### Subdermal Regenerator

Heals slowly while worn, at the Hammerhead Matriarch gene's weakest strength (healdamage, strength 0-20), and heals burns at the same rate as wounds.

| Stat | Hammerhead Matriarch gene, weakest (vanilla) | Subdermal Regenerator | Why |
|---|---|---|---|
| Slot | Gene Splicer (Health Interface) | Health Interface | Same slot, no gene needed |
| Wound damage healed | 0.01 every 0.1 s (0.1 per second) | 0.01 every 0.1 s (0.1 per second) | Copied from the gene |
| Bleeding healed | 0.0025 every 0.1 s (0.025 per second) | 0.0025 every 0.1 s (0.025 per second) | Copied from the gene |
| Burns healed | None | 0.01 every 0.1 s (0.1 per second) | Burns at the wound rate |
| Medical skill gained | None | None (the wearer heals themselves) | No skill farming |

### Research gates (1.0.6)

Since 1.0.6 four recipes are locked until your campaign finishes a Home & Harbor outpost research:

| Item | Research | Also sold by |
|---|---|---|
| Subdermal Regenerator | **Sterile Facilities** | Descendant Medical Merchant: reputation 20, at least 1, base 560 |
| Subdermal Immuno-Enhancer | **Sterile Facilities** | Descendant Medical Merchant: reputation 20, at least 1, base 350 |
| [Medic Arm](Medic-Arm.md) | **Cybernetic Enhancement** | Descendant Medical Merchant: reputation 20, at least 2, base 700 (as before) |
| [Security Arm](Security-Arm.md) | **Combat Cybernetics** | Descendant Arms Dealer: reputation 40, at least 2, base 900 (the DLC Harpoon Gun Arm's entry) |

The mod adds three research unlocks of its own (`prostheticsplus_medicalimplants`, `prostheticsplus_medicarm`, `prostheticsplus_securityarm`, in `Research/recipeunlocks.xml`). They replace none of the DLC's unlocks, so each research still unlocks everything it did. Each item's description names its research. The Advanced Medic Arm, the Tracheal Calyxanide Infuser and the Subdermal Panacea Weave need no research of their own: they follow through their ingredients. This takes away recipes that 1.0.4 players have now (the Medic Arm, the Security Arm and the Immuno-Enhancer).

- **A new campaign:** finish the research and the recipes unlock with the rest of it.
- **A campaign that finished a research before 1.0.6, with LuaCs:** at the next round start its recipes unlock. `Lua/research.lua` starts a hidden event of the mod's own. The event waits for a player, then asks the DLC about Sterile Facilities, Cybernetic Enhancement and Combat Cybernetics in turn and, for each one finished, unlocks its recipes; the game shows its "recipe unlocked" message. A campaign with only some of the researches gets their recipes. The console line is `[ProstheticsPlus] research step: started the research check (prostheticsplus_research)`. In multiplayer the server does it and sends the recipes to the clients.
- **The same campaign without LuaCs:** you cannot craft them. Buy them from the merchants above.
- **Outside a campaign** (a mission, a sandbox round): nothing unlocks these recipes.
- The console command `pp_research` shows whether the event is loaded, whether it started this round and, for each of the four recipes by name, whether you have it (yes, no or unknown). Lua cannot see the researches themselves. It changes nothing.

The unlock at a round start was run in game by the owner on 2026-12-16; the rest is read from the source.

### Subdermal Immuno-Enhancer

Trickles broad-spectrum antibiotics into the bloodstream.

| Stat | Broad-spectrum Antibiotics (vanilla, one shot) | Subdermal Immuno-Enhancer | Why |
|---|---|---|---|
| Husk infection resistance | 600 on use, then down 1 per second (halves new husk infection while above 0) | Topped up to 600 every second while worn | A standing antibiotic dose |
| Husk infection already there | Reduced 0.5 per second for 60 s (below 75) | Not reduced | Resistance only; the Calyxanide Infuser cures |
| Infected wounds | Reduced 1.25 per second for 60 s | Reduced 1.25 per second while worn | The antibiotics' rate |
| Organ damage | 0.55 per second for 60 s on the treated limb | None | No lasting harm |
| Alcohol sensitivity | Drunk Vulnerability +10 per second for 5 s | Drunk Vulnerability held at about 10 (drunk resistance -0.5: drinks about 50% stronger) | The catch |

The alcohol sensitivity is added only while Drunk Vulnerability is below 10, at 2 per second against its 1 per second decay, so it climbs to 10 and stays there; a shot of antibiotics still adds its own on top, which wears off back to 10.

### Tracheal Calyxanide Infuser

The husk parasite settles in the throat; the implant releases trace Calyxanide there. The port sits at the throat (about 2 px forward of and 7 px below the head's centre; tune by its origin in `Items/chest.xml`, untested in game).

| Stat | Vanilla | Tracheal Calyxanide Infuser | Why |
|---|---|---|---|
| Husk infection | Calyxanide: reduced 100 over one second on a successful injection; Husk Symbiosis: reduced 1000 per second | Reduced 1000 per second while worn, as Husk Symbiosis does | Full husk immunity |
| Husk infection resistance | 600 from a shot of antibiotics | Topped up to 600 every second while worn | As the Immuno-Enhancer |
| Husk Symbiosis | Given by a husk cult event | Not touched: only `huskinfection` is reduced, by identifier | Keeps the symbiosis path open |
| Infected wounds, alcohol sensitivity | None | None | Husk immunity only |

### Subdermal Panacea Weave

A mesh woven under the skin of the throat and chest: the Tracheal Calyxanide Infuser and the Subdermal Immuno-Enhancer in one implant. It is made from an Infuser, two Broad-spectrum Antibiotics and an Alien Power Cell. Its port sits at the throat, where the Infuser's does, tinted cyan (`90,215,230,255`). Its effects were run in game once with the other three (above); its crafting, deconstruction and port position were not. `tests/check_xml.py` checks that its effects are exactly the two implants' together, read from the same installed values, with the resistance top-up once.

| Stat | Tracheal Calyxanide Infuser | Subdermal Immuno-Enhancer | Subdermal Panacea Weave |
|---|---|---|---|
| Husk infection | Reduced 1000 per second while worn | Not reduced | Reduced 1000 per second while worn |
| Husk infection resistance | Topped up to 600 every second | Topped up to 600 every second | Topped up to 600 every second (once, not twice) |
| Infected wounds | None | Reduced 1.25 per second | Reduced 1.25 per second |
| Alcohol sensitivity | None | Drunk Vulnerability held at about 10 | Drunk Vulnerability held at about 10 |
| Husk Symbiosis | Not touched | Not touched | Not touched: only `huskinfection` is reduced, by identifier |
| Organ damage | None | None | None |

## Upgrading saves

The seven implants are new items; nothing in a saved game needs converting, so there is no upgrade step for them. The one exception is the 1.0.6 recipes of the Regenerator and the Immuno-Enhancer in a campaign that finished Sterile Facilities earlier: see [the research gates](#research-gates-106).

See also: [Eye Prosthetics](Eyes.md), [Balance](Balance.md), [Install and Multiplayer](Install-and-Multiplayer.md), [Home](Home.md).

Source: ProstheticsPlus/Items/chest.xml, ProstheticsPlus/Research/recipeunlocks.xml, ProstheticsPlus/Lua/chest.lua, ProstheticsPlus/Events/research.xml, ProstheticsPlus/Lua/research.lua, ProstheticsPlus/Texts/English.xml, tests/checks/chest.py, tests/checks/research.py

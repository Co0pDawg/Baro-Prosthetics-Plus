"""The chest implants' checks: Subdermal Body Armor, Subdermal Descendant Armor and
Integrated Safety Harness.

Each is a new item (no override, no variant) made from an installed original
(``IMPLANTS``: vanilla ``bodyarmor``, the DLC's ``bodyarmordescendant``, vanilla
``safetyharness``), so every value taken from the original is compared with the
installed item and a game update that changes one fails the check:

* it is worn in the health interface slot only (``Any,HealthInterface``; Wearable.Equip
  returns unless the item is in every non-Any slot it lists, Wearable.cs:548-560), as
  one Wearable on the torso, with no Holdable and no ``prostheticslimbtypes``;
* each damage modifier is the original's, in order, with its multiplier ``m`` turned
  into ``1 - (1 - m) * SHARE`` and each StatValue ``v`` into ``v * SHARE``, both
  rounded to two decimals; every other attribute, and every other Wearable child but
  the sprites (skill modifiers, status effects, sounds), is the original's unchanged;
* its sprites cover every limb the original's sprites cover (a damage modifier acts
  on the limbs that carry one of the Wearable's sprites, Limb.cs:932-934), and none
  hides a limb or other wearables;
* its look is one torso port sprite (``PORT_TEXTURE``, ``PORT_RECT``) holding the only
  LightComponent, whose range is at most ``LIGHT_MAX_RANGE`` and which casts no
  shadows; every other sprite is the blank ``BLANK_RECT``; it has no AiTarget and no
  ``provocative`` tag, so the glow draws no monster;
* it is made at the original's fabricators and time with ``SKILLS``, from the original
  and ``ALLOY_AMOUNT`` titanium-aluminium alloy, without ``requiresrecipe``; it
  deconstructs into the original at the original's deconstruct time, worth no more
  than went in (``checks/eyes.py``'s rule); it costs the original's base price plus the
  alloy's, sold nowhere, and is not loot;
* its InventoryIcon is the original's; its category, cargo container and impact sound
  are the original's, its tags ``TAGS``; it is tinted (both colours set, equal, not
  white, its ``TINTS`` entry, and no other item's tint in the package).

``bodyarmordescendant`` is a variant of ``bodyarmor`` whose Price holds a ``<Clear>``
that the variant merge does not reproduce: its Price is left out of the merge (the
merged item gives the Wearable, recipe and root) and its base price is read from its
own definition.

The medical implants (``MEDICAL``, 1.0.4: Subdermal Regenerator, Subdermal
Immuno-Enhancer, Tracheal Calyxanide Infuser, Subdermal Panacea Weave) have no
original. Each is checked against the installed afflictions (the ``<Afflictions>``
files Vanilla.xml registers, read by ``load_afflictions``) and medicines:

* its Wearable holds only OnWearing StatusEffects on the Character and its port sprite,
  in the health interface slot only, with the port, glow and root rules above (the
  Infuser's and the Weave's port on the head, at the torso port's size,
  ``ignorelimbscale``);
* each StatusEffect holds only Affliction, ReduceAffliction and Conditional children
  (``EFFECT_CHILDREN``), the first two setting only ``ENTRY_ATTRIBUTES``, so nothing the
  comparison below ignores can change what it does;
* its effects are ``wanted_effects``: the Regenerator the ``healdamage`` gene's weakest
  tick plus burns at its damage rate; the Immuno-Enhancer ``huskinfectionresistance``
  topped up to its maximum, ``infection`` cleared at the antibiotics' success rate and
  ``drunkweakness`` held below ``DRUNK_HOLD`` at a rate that beats its decay; the
  Infuser the same top-up and Husk Symbiosis' ``huskinfection`` purge; the Weave the
  Infuser's effects followed by the Immuno-Enhancer's it lacks (the union, the top-up
  once), each read as for those two;
* no effect names ``organdamage``, ``husksymbiosis`` or the ``alieninfection`` type
  (which would reach Husk Symbiosis), and every affliction named is installed;
* its recipe, deconstruct output and time are its ``MedicalSpec``'s, its price the
  ingredients' base prices summed, its icon its ``MedicalSpec.icon`` item's.

The Subdermal Regenerator (``GATED``, 1.0.6) is the one item behind research: its
Fabricate needs ``requiresrecipe``, and ``check_unlocks`` reads the recipe unlocks the
mod's filelist registers. ``UNLOCK_ID`` must be one of them, for the installed
``UNLOCK_TECHNOLOGY``, unlocking it; no unlock reuses an installed unlock id (it would
replace that unlock). It is also sold, at ``STORE`` only, with the reputation
``check_store_price`` pins, so a campaign that cannot research it can still buy it. The
other medical implants stay unsold and ungated.

A campaign that finished the research before 1.0.6 learns the recipe through the
mod's scripted event ``EVENT_ID``, which Lua/research.lua starts once a round:
``check_event`` reads the ``RandomEvents`` files the filelist registers and wants that
event once, with commonness 0, tagging the Team1 player (``TAG_CRITERIA``, a
predicate, so it waits for the player), asking one CheckTechnologyAction for
``UNLOCK_TECHNOLOGY`` (installed) and, in its Success only, unlocking exactly the
``GATED`` recipes (defined by the package) on the tag the TagAction sets.
``check_lua`` wants no ``LUA_FORBIDDEN`` in the mod's executable Lua (comments
blanked): with C# scripting off, the LuaCs sandbox registers no DLC type.
"""

import copy
import re
import xml.etree.ElementTree as ET
from collections.abc import Iterator, Mapping, Sequence
from dataclasses import dataclass
from pathlib import Path

from checks.engine import (
    PARSE_ERRORS,
    VANILLA_FILELIST,
    GameIndex,
    MergeError,
    attr,
    children,
    diff_elements,
    is_true,
    parse_float,
    parse_xml,
    research_prefabs,
    resolve_item,
    resolve_path,
    split_list,
)
from checks.eyes import (
    LOOT_ATTRIBUTES,
    PACKAGE_TINTS,
    UNTINTED,
    Recipe,
    check_copied_parts,
    check_deconstruct,
    check_price,
    check_recipe,
    comparable,
    deconstruct_times,
    with_mod_items,
)
from checks.medic_arm import TINT_ATTRIBUTES, base_price

# Each implant and the installed original it is made from.
IMPLANTS = {
    "chestimplant_bodyarmor": "bodyarmor",
    "chestimplant_bodyarmordescendant": "bodyarmordescendant",
    "chestimplant_safetyharness": "safetyharness",
}
REGENERATOR = "chestimplant_regenerator"
IMMUNO = "chestimplant_immunoenhancer"
INFUSER = "throatimplant_calyxanide"
WEAVE = "throatimplant_panaceaweave"
OVERRIDE_IDS: tuple[str, ...] = ()
SLOTS = ["any", "healthinterface"]
# The share of the original's protection the implant gives.
SHARE = 2 / 3
ALLOY = "titaniumaluminiumalloy"
ALLOY_AMOUNT = 2
FPGA = "fpgacircuit"
PLASTISEAL = "antibleeding2"
STABILOZINE = "stabilozine"
ANTIBIOTICS = "antibiotics"
CALYXANIDE = "calyxanide"
ALIEN_CELL = "alienpowercell"
ANTIBIOTIC_GLUE = "antibleeding3"
# The Regenerator's research gate (1.0.6): the recipe unlock the mod adds for a DLC
# technology, with an id of its own (the game unlocks every prefab for a technology, so
# a new id replaces none of the DLC's), and the store that sells it.
GATED = (REGENERATOR,)
UNLOCK_ID = "prostheticsplus_regenerator"
UNLOCK_TECHNOLOGY = "sterilefacilities"
STORE = "merchantmedicaldescendants"
STORE_FACTION = "descendants"
STORE_REPUTATION = 20.0
STORE_MIN_AVAILABLE = 1.0
MOD_FILELIST = "filelist.xml"
UNLOCK_ENTRY = "TechnologyRecipeUnlock"
EVENT_ID = "prostheticsplus_regeneratorresearch"
EVENT_ENTRY = "RandomEvents"
TAG_CRITERIA = "player"
TAG_TEAM = "Team1"
LUA_FORBIDDEN = "HomeAndHarbor"


@dataclass(frozen=True)
class MedicalSpec:
    """What a medical implant must be: the port's limb, icon, recipe and deconstruct."""

    limb: str
    icon: str
    recipe: Recipe
    deconstruct: list[tuple[str, int]]
    deconstruct_time: float


MEDICAL = {
    REGENERATOR: MedicalSpec(
        "torso",
        PLASTISEAL,
        Recipe(
            ["medicalfabricator"],
            30.0,
            [("medical", 50.0)],
            [(ALLOY, 2), (FPGA, 1), (PLASTISEAL, 2), (STABILOZINE, 2)],
        ),
        [(ALLOY, 2), (FPGA, 1)],
        40.0,
    ),
    IMMUNO: MedicalSpec(
        "torso",
        ANTIBIOTICS,
        Recipe(
            ["medicalfabricator"],
            20.0,
            [("medical", 40.0)],
            [(ANTIBIOTICS, 2), (FPGA, 1), (ALLOY, 1)],
        ),
        [(FPGA, 1), (ALLOY, 1)],
        40.0,
    ),
    INFUSER: MedicalSpec(
        "head",
        CALYXANIDE,
        Recipe(
            ["medicalfabricator"],
            30.0,
            [("medical", 60.0)],
            [(IMMUNO, 1), (CALYXANIDE, 2), (FPGA, 1)],
        ),
        [(FPGA, 1), (ALLOY, 1)],
        40.0,
    ),
    WEAVE: MedicalSpec(
        "head",
        ANTIBIOTIC_GLUE,
        Recipe(
            ["medicalfabricator"],
            30.0,
            [("medical", 60.0)],
            [(INFUSER, 1), (ANTIBIOTICS, 2), (ALIEN_CELL, 1)],
        ),
        [(FPGA, 1), (ALLOY, 1)],
        40.0,
    ),
}
REQUIRED_IDS = tuple(IMPLANTS) + tuple(MEDICAL)
# The medical implants' root attributes (no original to keep them from).
MEDICAL_ROOT = {
    "category": "Equipment,Medical",
    "cargocontaineridentifier": "metalcrate",
    "impactsoundtag": "impact_soft",
}
# The Wearable children a medical implant may have.
MEDICAL_CHILDREN = ("statuseffect", "sprite")
# A medical implant's StatusEffect attributes: OnWearing, on the wearer.
EFFECT_TYPE = "onwearing"
EFFECT_TARGET = "character"
EFFECT_ATTRIBUTES = ("type", "target", "interval", "disabledeltatime")
# A medical implant's StatusEffect children (the ones ``effect_of`` compares), and the
# Affliction and ReduceAffliction attributes ``entry_of`` reads.
EFFECT_CHILDREN = ("affliction", "reduceaffliction", "conditional")
ENTRY_ATTRIBUTES = ("identifier", "type", "amount")
# The afflictions the effects are read from or must leave alone.
HEAL_GENE = "healdamage"
HUSK = "huskinfection"
SYMBIOSIS = "husksymbiosis"
HUSK_TYPE = "alieninfection"
HUSK_RESISTANCE = "huskinfectionresistance"
INFECTION = "infection"
DRUNK_WEAKNESS = "drunkweakness"
ORGAN_DAMAGE = "organdamage"
# The Regenerator heals burns (an affliction type of its own) at the gene's damage rate.
BURN_TYPE = "burn"
DAMAGE_TYPE = "damage"
# The resistance top-up runs once a second (an amount per tick, disabledeltatime).
RESIST_INTERVAL = 1.0
# drunkweakness is added while below DRUNK_HOLD, at DRUNK_RATE per second.
DRUNK_HOLD = 10.0
DRUNK_RATE = 2.0
SKILLS = {
    "chestimplant_bodyarmor": [("weapons", 50.0)],
    "chestimplant_bodyarmordescendant": [("weapons", 50.0)],
    "chestimplant_safetyharness": [("mechanical", 50.0)],
}
TAGS = "smallitem,prosthetic"
# The root attributes kept from the original (tags are pinned to TAGS).
ROOT_KEPT = ("category", "cargocontaineridentifier", "impactsoundtag")
TINTS = {
    "chestimplant_bodyarmor": "170,205,255,255",
    "chestimplant_bodyarmordescendant": "205,180,255,255",
    "chestimplant_safetyharness": "255,190,120,255",
    REGENERATOR: "120,235,120,255",
    IMMUNO: "255,235,140,255",
    INFUSER: "10,193,114,255",
    WEAVE: "90,215,230,255",
}
# The worn look: a DLC arm joint disc on the torso, the other limbs' sprites blank.
PORT_TEXTURE = (
    "%ModDir:Home & Harbor Expansion%/Content/Items/Prosthetics/Prosthetics.png"
)
PORT_RECT = "166,1,15,13"
PORT_DEPTH = "0.001"
BLANK_RECT = "0,0,1,1"
# The glow's range cap (world pixels): a flashlight's is 800, the DLC eyes' face glow 2.
LIGHT_MAX_RANGE = 16.0
MODIFIER = "damagemodifier"
STAT = "statvalue"
# Wearable children compared as numbers scaled by SHARE, and the sprites checked apart.
SCALED = {MODIFIER: "damagemultiplier", STAT: "value"}
SPRITE = "sprite"

Defined = Mapping[str, tuple[str, ET.Element, bool]]


def original(identifier: str, index: GameIndex) -> ET.Element | None:
    """Return the installed original as the game builds it, or None when missing.

    A variant is merged onto its parent with its own Price left out (the module
    docstring says why).
    """
    raw = index.items.get(identifier)
    if raw is None or attr(raw, "variantof") is None:
        return raw
    trimmed = copy.deepcopy(raw)
    for price in children(trimmed, "Price"):
        trimmed.remove(price)
    try:
        return resolve_item(identifier, {**index.items, identifier: trimmed})
    except MergeError:
        return None


def shared(name: str, value: str | None) -> float | None:
    """Return the implant's value for an original's multiplier or stat value."""
    number = parse_float(value)
    if number is None:
        return None
    if name == "damagemultiplier":
        return round(1 - (1 - number) * SHARE, 2)
    return round(number * SHARE, 2)


def wearable_of(item: ET.Element, label: str) -> tuple[ET.Element | None, list[str]]:
    """Return the item's one Wearable (or None) and the problems finding it."""
    wearables = children(item, "Wearable")
    if len(wearables) != 1:
        return None, [f"{label}: want one Wearable, found {len(wearables)}"]
    return wearables[0], []


def check_protection(
    mine: ET.Element, theirs: ET.Element, source: str, label: str
) -> Iterator[str]:
    """Yield a problem where a Wearable child is not the original's at SHARE.

    Args:
        mine: The implant's Wearable.
        theirs: The original's Wearable.
        source: The original's identifier, for messages.
        label: How to name the item in messages.
    """
    tags = {c.tag.lower() for c in (*mine, *theirs)} - {SPRITE}
    for tag in sorted(tags):
        ours, wanted = children(mine, tag), children(theirs, tag)
        if len(ours) != len(wanted):
            yield f"{label}: {len(ours)} <{tag}> vs {source}'s {len(wanted)}"
            continue
        scaled = SCALED.get(tag)
        for number, (a, b) in enumerate(zip(ours, wanted), 1):
            if scaled is None:
                difference = diff_elements(a, b)
                if difference is not None:
                    yield (
                        f"{label}: <{tag}> {number} differs from {source}'s: "
                        f"{difference}"
                    )
                continue
            want = shared(scaled, attr(b, scaled))
            got = parse_float(attr(a, scaled))
            if want is None or got is None or round(got, 2) != want:
                yield (
                    f"{label}: <{tag}> {number} {scaled} is {attr(a, scaled)}, want "
                    f"{want} ({source}'s {attr(b, scaled)} at two thirds)"
                )
            rest_a = {k.lower(): v for k, v in a.attrib.items() if k.lower() != scaled}
            rest_b = {k.lower(): v for k, v in b.attrib.items() if k.lower() != scaled}
            if rest_a != rest_b or len(a) or len(b):
                yield (
                    f"{label}: <{tag}> {number} attributes {rest_a} are not "
                    f"{source}'s {rest_b}"
                )


def check_look(
    wearable: ET.Element, theirs: ET.Element, label: str, limb: str = "torso"
) -> Iterator[str]:
    """Yield the worn look's problems: limbs, the port, the blanks and the glow.

    Args:
        wearable: The implant's Wearable.
        theirs: The original's Wearable, whose sprites' limbs it must cover.
        label: How to name the item in messages.
        limb: The limb the port sits on (lower case).
    """
    sprites = children(wearable, SPRITE)
    limbs = {(attr(s, "limb") or "head").lower() for s in sprites}
    wanted = {(attr(s, "limb") or "head").lower() for s in children(theirs, SPRITE)}
    if not wanted <= limbs:
        yield (
            f"{label}: sprites cover {sorted(limbs)}, not every limb the original "
            f"covers {sorted(wanted)}, so it protects fewer limbs"
        )
    ports = [s for s in sprites if attr(s, "sourcerect") == PORT_RECT]
    for sprite in sprites:
        where = f"{label}: the {attr(sprite, 'limb')} sprite"
        hides = (attr(sprite, "hidelimb"), attr(sprite, "hideotherwearables"))
        if any(is_true(value) for value in hides):
            yield f"{where} hides a limb or other wearables"
        if sprite not in ports and attr(sprite, "sourcerect") != BLANK_RECT:
            yield f"{where} is neither the port nor blank ({BLANK_RECT})"
        if attr(sprite, "texture") != PORT_TEXTURE:
            yield f"{where} texture is {attr(sprite, 'texture')}, want {PORT_TEXTURE}"
    if len(ports) != 1 or (attr(ports[0], "limb") or "").lower() != limb:
        yield f"{label}: want one port sprite ({PORT_RECT}) on the {limb}"
        return
    port = ports[0]
    inherits = (attr(port, "inheritscale"), attr(port, "inheritlimbdepth"))
    if not all(is_true(value) for value in inherits):
        yield f"{label}: the port must inherit the torso's scale and depth"
    if attr(port, "depth") != PORT_DEPTH:
        # Sprite.cs:78 clamps depth to 0.001-0.999; a smaller number reads as a layer it cannot have.
        yield f"{label}: the port's depth is {attr(port, 'depth')}, want {PORT_DEPTH}"
    lights = [e for e in wearable.iter() if e.tag.lower() == "lightcomponent"]
    glows = children(port, "LightComponent")
    if len(lights) != 1 or len(glows) != 1:
        yield (
            f"{label}: want one LightComponent, in the port sprite; found "
            f"{len(lights)}"
        )
        return
    light = glows[0]
    reach = parse_float(attr(light, "range"))
    if reach is None or not 0 < reach <= LIGHT_MAX_RANGE:
        yield (
            f"{label}: glow range {attr(light, 'range')}, want above 0 and at most "
            f"{LIGHT_MAX_RANGE}"
        )
    if attr(light, "castshadows") is None or is_true(attr(light, "castshadows")):
        yield f'{label}: the glow needs castshadows="false"'


def check_root_and_tint(
    item: ET.Element, source: ET.Element, identifier: str, label: str
) -> Iterator[str]:
    """Yield the root attribute, tint, loot and variant problems."""
    if attr(item, "variantof") is not None:
        yield f"{label}: is a variant; it is written as a full item"
    for name in ROOT_KEPT:
        if (attr(item, name) or "").lower() != (attr(source, name) or "").lower():
            yield (
                f"{label}: {name} is {attr(item, name)!r}, want the original's "
                f"{attr(source, name)!r}"
            )
    tags = split_list(attr(item, "tags"))
    if tags != split_list(TAGS):
        yield f"{label}: tags are {tags}, want {split_list(TAGS)}"
    if children(item, "AiTarget"):
        yield f"{label}: has an AiTarget; the glow must draw no monster"
    for container in children(item, "PreferredContainer"):
        found = [n for n in LOOT_ATTRIBUTES if attr(container, n) is not None]
        if found:
            yield f"{label}: a PreferredContainer sets {found}, so it spawns as loot"
    tint = [attr(item, name) for name in TINT_ATTRIBUTES]
    others = set(PACKAGE_TINTS.values()) | {
        t for i, t in TINTS.items() if i != identifier
    }
    if None in tint or tint[0] != tint[1] or tint[0] in (UNTINTED, *others):
        yield (
            f"{label}: InventoryIconColor, SpriteColor are {tint}; want both set, "
            "equal, not white and no other item's"
        )
    elif tint[0] != TINTS.get(identifier):
        yield f"{label}: tint {tint[0]} is not the one TINTS records"


def check_implant(
    item: ET.Element, identifier: str, index: GameIndex, label: str
) -> Iterator[str]:
    """Yield one chest implant's problems (see the module docstring)."""
    source_id = IMPLANTS[identifier]
    source = original(source_id, index)
    if source is None:
        yield f"{label}: the installed game has no {source_id} to compare with"
        return
    wearable, problems = wearable_of(item, label)
    yield from problems
    theirs = children(source, "Wearable")
    if children(item, "Holdable"):
        yield f"{label}: has a Holdable; it is worn only"
    if any(attr(e, "prostheticslimbtypes") is not None for e in item.iter()):
        yield f"{label}: sets prostheticslimbtypes; it replaces no limb"
    if wearable is not None:
        slots = split_list(attr(wearable, "slots"))
        if slots != SLOTS:
            yield f"{label}: <Wearable> slots are {slots}, want {SLOTS}"
        if len(theirs) != 1:
            yield f"{label}: cannot read {source_id}'s one Wearable"
        else:
            yield from check_protection(wearable, theirs[0], source_id, label)
            yield from check_look(wearable, theirs[0], label)
    yield from check_root_and_tint(item, source, identifier, label)
    mine_icon = children(comparable(item), "InventoryIcon")
    their_icon = children(comparable(source), "InventoryIcon")
    if len(mine_icon) != 1 or len(their_icon) != 1:
        yield (
            f"{label}: <InventoryIcon> count {len(mine_icon)} vs {source_id}'s "
            f"{len(their_icon)}"
        )
    else:
        difference = diff_elements(mine_icon[0], their_icon[0])
        if difference is not None:
            yield f"{label}: <InventoryIcon> differs from {source_id}'s: {difference}"
    own = base_price(index.items.get(source_id))
    alloy = base_price(index.items.get(ALLOY))
    total = None if own is None or alloy is None else own + alloy * ALLOY_AMOUNT
    yield from check_price(item, total, label)
    ingredients = [(source_id, 1), (ALLOY, ALLOY_AMOUNT)]
    recipes = children(source, "Fabricate")
    if len(recipes) != 1:
        yield f"{label}: cannot read {source_id}'s one Fabricate"
    else:
        want = Recipe(
            split_list(attr(recipes[0], "suitablefabricators")),
            parse_float(attr(recipes[0], "requiredtime")),
            SKILLS[identifier],
            ingredients,
        )
        yield from check_recipe(item, want, index, label)
    yield from check_deconstruct(item, [(source_id, 1)], ingredients, index, label)
    mine = [parse_float(attr(d, "time")) for d in children(item, "Deconstruct")]
    want_times = [parse_float(attr(d, "time")) for d in children(source, "Deconstruct")]
    if mine != want_times:
        yield f"{label}: Deconstruct time is {mine}, want {source_id}'s {want_times}"


# Medical implants ---------------------------------------------------------------

# One Affliction (add) or ReduceAffliction (reduce) of a StatusEffect: (kind, the
# lower-case identifier or "type:<type>", amount).
Entry = tuple[str, str, float | None]


@dataclass(frozen=True)
class Effect:
    """A StatusEffect as compared: its timing, conditionals and affliction entries."""

    interval: float | None
    per_tick: bool
    conditionals: tuple[tuple[str, str], ...]
    entries: tuple[Entry, ...]

    def describe(self) -> str:
        """Return the effect in words, for messages."""
        what = ", ".join(
            f"{kind} {key} {'?' if amount is None else format(amount, 'g')}"
            for kind, key, amount in self.entries
        )
        when = f"every {self.interval:g} s" if self.interval else "every frame"
        unit = "per tick" if self.per_tick else "per second"
        cond = "".join(f" while {n} {v}" for n, v in self.conditionals)
        return f"[{what}] {when}, {unit}{cond}"


def entry_of(element: ET.Element) -> Entry | None:
    """Return an Affliction or ReduceAffliction element as an Entry, else None."""
    tag = element.tag.lower()
    if tag not in ("affliction", "reduceaffliction"):
        return None
    identifier = attr(element, "identifier")
    key = identifier.lower() if identifier else "type:" + (attr(element, "type") or "").lower()
    kind = "add" if tag == "affliction" else "reduce"
    return kind, key, parse_float(attr(element, "amount"))


def effect_of(element: ET.Element) -> Effect:
    """Return a StatusEffect element as compared."""
    entries = [entry_of(child) for child in element]
    return Effect(
        parse_float(attr(element, "interval")),
        is_true(attr(element, "disabledeltatime")),
        tuple(
            (name.lower(), value)
            for conditional in children(element, "Conditional")
            for name, value in conditional.attrib.items()
        ),
        tuple(e for e in entries if e is not None),
    )


def load_afflictions(game_dir: Path) -> tuple[dict[str, ET.Element], list[str]]:
    """Read the afflictions the installed Vanilla filelist registers.

    Args:
        game_dir: The Barotrauma install folder.

    Returns:
        The affliction elements by lower-case identifier (the first definition wins;
        an ``<Override>``'s children count too), and a problem for each file that
        cannot be read.
    """
    afflictions: dict[str, ET.Element] = {}
    filelist = game_dir / VANILLA_FILELIST
    try:
        root = parse_xml(filelist)
    except PARSE_ERRORS as err:
        return {}, [f"{filelist}: cannot read the affliction files it registers: {err}"]
    problems: list[str] = []
    for entry in children(root, "Afflictions"):
        path = game_dir / (attr(entry, "file") or "")
        try:
            file_root = parse_xml(path)
        except PARSE_ERRORS as err:
            problems.append(f"{path}: cannot read the installed afflictions: {err}")
            continue
        for element in file_root:
            listed = list(element) if element.tag.lower() == "override" else [element]
            for affliction in listed:
                identifier = attr(affliction, "identifier")
                if identifier:
                    afflictions.setdefault(identifier.lower(), affliction)
    return afflictions, problems


def status_effects(element: ET.Element | None) -> list[ET.Element]:
    """Return every StatusEffect under an element (none for None)."""
    if element is None:
        return []
    return [e for e in element.iter() if e.tag.lower() == "statuseffect"]


def gene_tick(afflictions: Mapping[str, ET.Element]) -> Effect | None:
    """Return the healdamage gene's weakest tier's StatusEffect (minstrength 0), or None."""
    gene = afflictions.get(HEAL_GENE)
    if gene is None:
        return None
    tiers = [
        e for e in children(gene, "Effect") if parse_float(attr(e, "minstrength")) == 0.0
    ]
    effects = status_effects(tiers[0]) if len(tiers) == 1 else []
    return effect_of(effects[0]) if len(effects) == 1 else None


def max_strength(afflictions: Mapping[str, ET.Element], identifier: str) -> float | None:
    """Return an installed affliction's maxstrength, or None."""
    affliction = afflictions.get(identifier)
    return None if affliction is None else parse_float(attr(affliction, "maxstrength"))


def decay(afflictions: Mapping[str, ET.Element], identifier: str) -> float | None:
    """Return how much an affliction loses per second (its first Effect's strengthchange)."""
    affliction = afflictions.get(identifier)
    effects = children(affliction, "Effect") if affliction is not None else []
    change = parse_float(attr(effects[0], "strengthchange")) if effects else None
    return None if change is None else -change


def antibiotic_rate(index: GameIndex) -> float | None:
    """Return the antibiotics' success ``infection`` reduction per second, or None."""
    for effect in status_effects(index.items.get(ANTIBIOTICS)):
        if (attr(effect, "type") or "").lower() != "onsuccess":
            continue
        for kind, key, amount in effect_of(effect).entries:
            if kind == "reduce" and key == INFECTION:
                return amount
    return None


def symbiosis_purge(afflictions: Mapping[str, ET.Element]) -> Effect | None:
    """Return Husk Symbiosis' first OnActive StatusEffect (its huskinfection purge)."""
    for effect in status_effects(afflictions.get(SYMBIOSIS)):
        if (attr(effect, "type") or "").lower() == "onactive":
            return effect_of(effect)
    return None


def wanted_effects(
    identifier: str, afflictions: Mapping[str, ET.Element], index: GameIndex
) -> tuple[list[Effect], list[str]]:
    """Return the effects a medical implant must have, read from the installed game.

    Returns:
        The effects in order, and a problem for each installed value that is missing.
    """
    problems: list[str] = []
    resist = max_strength(afflictions, HUSK_RESISTANCE)
    if resist is None:
        problems.append(f"the installed game has no {HUSK_RESISTANCE} maxstrength")
    top_up = Effect(RESIST_INTERVAL, True, (), (("add", HUSK_RESISTANCE, resist),))
    if identifier == REGENERATOR:
        tick = gene_tick(afflictions)
        if tick is None:
            return [], [f"the installed game has no {HEAL_GENE} tier at strength 0"]
        rate = {key: amount for _, key, amount in tick.entries}.get(f"type:{DAMAGE_TYPE}")
        burns = ("reduce", f"type:{BURN_TYPE}", rate)
        return [Effect(tick.interval, tick.per_tick, (), (*tick.entries, burns))], []
    if identifier == IMMUNO:
        rate = antibiotic_rate(index)
        if rate is None:
            problems.append(f"the installed {ANTIBIOTICS} reduce no {INFECTION}")
        lost = decay(afflictions, DRUNK_WEAKNESS)
        if lost is None or DRUNK_RATE <= lost:
            problems.append(
                f"{DRUNK_WEAKNESS} decays {lost} per second; DRUNK_RATE {DRUNK_RATE:g} "
                "must beat it to reach the hold"
            )
        hold = (DRUNK_WEAKNESS, f"lt {DRUNK_HOLD:g}")
        return [
            top_up,
            Effect(None, False, (), (("reduce", INFECTION, rate),)),
            Effect(None, False, (hold,), (("add", DRUNK_WEAKNESS, DRUNK_RATE),)),
        ], problems
    if identifier == WEAVE:
        infuser, problems = wanted_effects(INFUSER, afflictions, index)
        immuno, more = wanted_effects(IMMUNO, afflictions, index)
        effects = [*infuser, *(e for e in immuno if e not in infuser)]
        return effects, [*problems, *(p for p in more if p not in problems)]
    purge = symbiosis_purge(afflictions)
    if purge is None:
        return [top_up], [*problems, f"the installed {SYMBIOSIS} has no OnActive purge"]
    return [top_up, purge], problems


def check_effects(
    wearable: ET.Element,
    identifier: str,
    afflictions: Mapping[str, ET.Element],
    index: GameIndex,
    label: str,
) -> Iterator[str]:
    """Yield a problem where a medical implant's StatusEffects are not ``wanted_effects``."""
    effects = children(wearable, "StatusEffect")
    for number, effect in enumerate(effects, 1):
        kind = ((attr(effect, "type") or "").lower(), (attr(effect, "target") or "").lower())
        if kind != (EFFECT_TYPE, EFFECT_TARGET):
            yield (
                f"{label}: StatusEffect {number} is {kind}, want "
                f"({EFFECT_TYPE!r}, {EFFECT_TARGET!r})"
            )
        extra = sorted(k for k in effect.attrib if k.lower() not in EFFECT_ATTRIBUTES)
        if extra:
            yield f"{label}: StatusEffect {number} sets {extra}"
        for child in effect:
            tag = child.tag.lower()
            if tag not in EFFECT_CHILDREN:
                yield (
                    f"{label}: StatusEffect {number} has <{child.tag}>; only Affliction, "
                    "ReduceAffliction and Conditional are compared"
                )
            elif tag != "conditional":
                unread = sorted(k for k in child.attrib if k.lower() not in ENTRY_ATTRIBUTES)
                if unread:
                    yield f"{label}: StatusEffect {number} <{child.tag}> sets {unread}"
    want, problems = wanted_effects(identifier, afflictions, index)
    yield from (f"{label}: {problem}" for problem in problems)
    mine = [effect_of(e) for e in effects]
    if len(mine) != len(want):
        yield f"{label}: want {len(want)} StatusEffects, found {len(mine)}"
        return
    for number, (got, wanted) in enumerate(zip(mine, want), 1):
        if got != wanted:
            yield (
                f"{label}: StatusEffect {number} is {got.describe()}, want "
                f"{wanted.describe()}"
            )


def check_afflictions_named(
    item: ET.Element, afflictions: Mapping[str, ET.Element], label: str
) -> Iterator[str]:
    """Yield the forbidden or unknown afflictions an item's effects name."""
    types = {(attr(a, "type") or "").lower() for a in afflictions.values()}
    for element in item.iter():
        entry = entry_of(element)
        if entry is None:
            continue
        kind, key, _ = entry
        if key == ORGAN_DAMAGE:
            yield f"{label}: {kind}s {ORGAN_DAMAGE}; no implant does lasting organ damage"
        if key in (SYMBIOSIS, f"type:{HUSK_TYPE}"):
            yield f"{label}: {kind}s {key}, which reaches Husk Symbiosis"
        known = key[len("type:"):] in types if key.startswith("type:") else key in afflictions
        if not known:
            yield f"{label}: names affliction {key}, which the installed game lacks"


def check_medical(
    item: ET.Element,
    identifier: str,
    index: GameIndex,
    afflictions: Mapping[str, ET.Element],
    label: str,
) -> Iterator[str]:
    """Yield one medical implant's problems (see the module docstring).

    Args:
        item: The mod's item.
        identifier: Its identifier, a key of ``MEDICAL``.
        index: The game index merged with the mod's items (``with_mod_items``).
        afflictions: The installed afflictions by identifier (``load_afflictions``).
        label: How to name the item in messages.
    """
    spec = MEDICAL[identifier]
    wearable, problems = wearable_of(item, label)
    yield from problems
    if children(item, "Holdable"):
        yield f"{label}: has a Holdable; it is worn only"
    if any(attr(e, "prostheticslimbtypes") is not None for e in item.iter()):
        yield f"{label}: sets prostheticslimbtypes; it replaces no limb"
    if wearable is not None:
        slots = split_list(attr(wearable, "slots"))
        if slots != SLOTS:
            yield f"{label}: <Wearable> slots are {slots}, want {SLOTS}"
        others = sorted({c.tag for c in wearable if c.tag.lower() not in MEDICAL_CHILDREN})
        if others:
            yield f"{label}: the Wearable has {others}; it holds only effects and its port"
        yield from check_look(wearable, ET.Element("Wearable"), label, spec.limb)
        ports = [s for s in children(wearable, SPRITE) if attr(s, "sourcerect") == PORT_RECT]
        if spec.limb != "torso" and not all(
            is_true(attr(p, "ignorelimbscale")) for p in ports
        ):
            yield (
                f'{label}: the {spec.limb} port needs ignorelimbscale="true" to draw at '
                "the torso port's size"
            )
        yield from check_effects(wearable, identifier, afflictions, index, label)
    yield from check_afflictions_named(item, afflictions, label)
    root = ET.Element("Item", MEDICAL_ROOT)
    yield from check_root_and_tint(item, root, identifier, label)
    yield from check_copied_parts(item, [("InventoryIcon", spec.icon)], index, label)
    price = ingredient_price(spec.recipe.ingredients, index)
    gated = identifier in GATED
    if gated:
        yield from check_store_price(item, price, label)
    else:
        yield from check_price(item, price, label)
    yield from check_recipe(item, spec.recipe, index, label, requires_recipe=gated)
    yield from check_deconstruct(
        item, spec.deconstruct, spec.recipe.ingredients, index, label
    )
    times = deconstruct_times(item)
    if times != [spec.deconstruct_time]:
        yield f"{label}: Deconstruct time is {times}, want [{spec.deconstruct_time}]"


def ingredient_price(
    ingredients: Sequence[tuple[str, int]], index: GameIndex
) -> int | None:
    """Return the ingredients' base prices summed, or None when one is unknown."""
    prices = [base_price(index.items.get(i)) for i, _ in ingredients]
    if None in prices:
        return None
    return sum((p or 0) * n for p, (_, n) in zip(prices, ingredients))


def check_store_price(item: ET.Element, want: int | None, label: str) -> Iterator[str]:
    """Yield a problem unless the item is sold at ``STORE`` only, as the gate needs.

    One Price with base price ``want``, ``requiredfaction`` ``STORE_FACTION`` and not
    ``sold="false"``, holding one store Price for ``STORE`` with ``minavailable``
    ``STORE_MIN_AVAILABLE`` and one Reputation of ``STORE_FACTION`` at least
    ``STORE_REPUTATION``. Whether the store exists is check_items' rule.
    """
    prices = children(item, "Price")
    if want is None:
        yield f"{label}: cannot read the base prices its price is summed from"
    elif len(prices) != 1 or base_price(item) != want:
        yield (
            f"{label}: want one Price with baseprice {want}, found {len(prices)} "
            f"Price(s), baseprice {base_price(item)}"
        )
    if len(prices) != 1:
        return
    price = prices[0]
    if (attr(price, "requiredfaction") or "").lower() != STORE_FACTION:
        yield (
            f"{label}: its Price needs requiredfaction=\"{STORE_FACTION}\", found "
            f"{attr(price, 'requiredfaction')!r}"
        )
    stores = children(price, "Price")
    sold = [attr(p, "sold") for p in (price, *stores)]
    if any((value or "").strip().lower() == "false" for value in sold):
        yield f'{label}: a Price sets sold="false"; the {STORE} store must sell it'
    names = [(attr(p, "storeidentifier") or "").lower() for p in stores]
    if names != [STORE]:
        yield f"{label}: store Price entries are {names}, want only [{STORE!r}]"
        return
    store = stores[0]
    if parse_float(attr(store, "minavailable")) != STORE_MIN_AVAILABLE:
        yield (
            f"{label}: the {STORE} entry's minavailable is "
            f"{attr(store, 'minavailable')}, want {STORE_MIN_AVAILABLE:g}"
        )
    reputations = [
        ((attr(r, "faction") or "").lower(), parse_float(attr(r, "min")))
        for r in children(store, "Reputation")
    ]
    if reputations != [(STORE_FACTION, STORE_REPUTATION)]:
        yield (
            f"{label}: the {STORE} entry's Reputation is {reputations}, want "
            f"[({STORE_FACTION!r}, {STORE_REPUTATION:g})]"
        )


def mod_unlocks(
    game_dir: Path, mod_dir: Path, index: GameIndex
) -> tuple[list[tuple[str, ET.Element]], list[str]]:
    """Read the recipe unlocks the mod's filelist registers.

    Returns:
        (file as written, TechnologyRecipeUnlock element) for each unlock, and a problem
        for each registered file that cannot be read.
    """
    filelist = mod_dir / MOD_FILELIST
    try:
        root = parse_xml(filelist)
    except PARSE_ERRORS as err:
        return [], [f"{filelist}: cannot read the recipe unlocks it registers: {err}"]
    unlocks: list[tuple[str, ET.Element]] = []
    problems: list[str] = []
    for entry in children(root, UNLOCK_ENTRY):
        value = attr(entry, "file") or ""
        path, reason = resolve_path(value, game_dir, mod_dir, index.packages)
        if path is None:
            problems.append(f"{MOD_FILELIST}: {UNLOCK_ENTRY} {value!r} {reason}")
            continue
        try:
            file_root = parse_xml(path)
        except PARSE_ERRORS as err:
            problems.append(f"{value}: cannot read the recipe unlocks: {err}")
            continue
        for prefab in research_prefabs(file_root):
            if isinstance(prefab.tag, str) and prefab.tag.lower() == UNLOCK_ENTRY.lower():
                unlocks.append((value, prefab))
            elif isinstance(prefab.tag, str):
                problems.append(f"{value}: <{prefab.tag}> is not a {UNLOCK_ENTRY}")
    return unlocks, problems


def check_unlocks(
    defined: Defined, game_dir: Path, mod_dir: Path, index: GameIndex
) -> Iterator[str]:
    """Yield a problem where the mod's recipe unlocks are not the Regenerator's gate.

    Each unlock has an id of its own (none of the installed ones, which it would
    replace, and no other of the mod's), an installed technology and items that exist,
    each with ``requiresrecipe``. ``UNLOCK_ID`` must be among them, for
    ``UNLOCK_TECHNOLOGY``, unlocking every item in ``GATED``.
    """
    unlocks, problems = mod_unlocks(game_dir, mod_dir, index)
    yield from problems
    seen: set[str] = set()
    for source, unlock in unlocks:
        identifier = (attr(unlock, "overrideidentifier") or "").lower()
        label = f"{source}: recipe unlock {identifier or '(no id)'}"
        if not identifier:
            yield f"{label}: needs an overrideidentifier of its own"
        elif identifier in index.recipe_unlocks:
            yield (
                f"{label}: reuses the installed unlock id {identifier}, so it replaces "
                f"that unlock (of {index.recipe_unlocks[identifier]})"
            )
        elif identifier in seen:
            yield f"{label}: the mod defines this unlock id twice"
        seen.add(identifier)
        technology = (attr(unlock, "technologyprefab") or "").lower()
        if technology not in index.technologies:
            yield f"{label}: technology {technology!r} is not one the installed game has"
        items = split_list(attr(unlock, "unlockitemidentifiers"))
        if not items:
            yield f"{label}: unlocks no item"
        for item_id in items:
            if item_id in defined:
                recipes = children(defined[item_id][1], "Fabricate")
                if not any(is_true(attr(r, "requiresrecipe")) for r in recipes):
                    yield f"{label}: {item_id} has no requiresrecipe, so it needs no unlock"
            elif item_id not in index.items:
                yield f"{label}: unlocks {item_id}, which is no item of the game or mod"
        if identifier == UNLOCK_ID:
            if technology != UNLOCK_TECHNOLOGY:
                yield f"{label}: technology is {technology!r}, want {UNLOCK_TECHNOLOGY!r}"
            missing = [i for i in GATED if i not in items]
            if missing:
                yield f"{label}: does not unlock {missing}"
    if UNLOCK_ID not in seen:
        yield (
            f"{MOD_FILELIST}: no registered {UNLOCK_ENTRY} {UNLOCK_ID}; nothing unlocks "
            f"{list(GATED)}"
        )


def event_prefabs(root: ET.Element) -> Iterator[ET.Element]:
    """Yield the event prefabs of a RandomEvents file, as RandomEventsFile reads them.

    The children of each ``<EventPrefabs>`` under the root, and under an
    ``<Override>`` among them (RandomEventsFile.cs:10-42).
    """
    for child in root:
        if not isinstance(child.tag, str):
            continue
        tag = child.tag.lower()
        if tag == "eventprefabs":
            yield from (e for e in child if isinstance(e.tag, str))
        elif tag == "override":
            yield from event_prefabs(child)


def mod_events(
    game_dir: Path, mod_dir: Path, index: GameIndex
) -> tuple[list[tuple[str, ET.Element]], list[str]]:
    """Read the event prefabs the mod's filelist registers.

    Returns:
        (file as written, event element) for each event, and a problem for each
        registered file that cannot be read.
    """
    filelist = mod_dir / MOD_FILELIST
    try:
        root = parse_xml(filelist)
    except PARSE_ERRORS as err:
        return [], [f"{filelist}: cannot read the events it registers: {err}"]
    events: list[tuple[str, ET.Element]] = []
    problems: list[str] = []
    for entry in children(root, EVENT_ENTRY):
        value = attr(entry, "file") or ""
        path, reason = resolve_path(value, game_dir, mod_dir, index.packages)
        if path is None:
            problems.append(f"{MOD_FILELIST}: {EVENT_ENTRY} {value!r} {reason}")
            continue
        try:
            file_root = parse_xml(path)
        except PARSE_ERRORS as err:
            problems.append(f"{value}: cannot read the events: {err}")
            continue
        events.extend((value, event) for event in event_prefabs(file_root))
    return events, problems


def tagged(event: ET.Element, name: str) -> list[ET.Element]:
    """Return every element named ``name`` (any case) inside the event, in order."""
    return [e for e in event.iter() if isinstance(e.tag, str) and e.tag.lower() == name]


def check_event(
    defined: Defined, game_dir: Path, mod_dir: Path, index: GameIndex
) -> Iterator[str]:
    """Yield a problem where the research event is not the one Lua/research.lua needs.

    One registered ScriptedEvent ``EVENT_ID``, commonness 0, with one TagAction on
    ``TAG_CRITERIA`` of ``TAG_TEAM`` that counts the downed and waits (no
    ``ContinueIfNoTargetsFound``); it asks one CheckTechnologyAction for
    ``UNLOCK_TECHNOLOGY`` (installed) and, in its Success only, unlocks exactly the
    ``GATED`` recipes (defined by the package) on the tag a TagAction of the event sets.
    The TagAction comes first: the actions run in order.
    """
    events, problems = mod_events(game_dir, mod_dir, index)
    yield from problems
    found = [(s, e) for s, e in events if (attr(e, "identifier") or "").lower() == EVENT_ID]
    if not found:
        yield (
            f"{MOD_FILELIST}: no registered {EVENT_ENTRY} file defines the event "
            f"{EVENT_ID}, which Lua/research.lua starts"
        )
        return
    if len(found) > 1:
        yield f"{MOD_FILELIST}: the event {EVENT_ID} is defined {len(found)} times"
    source, event = found[0]
    label = f"{source}: event {EVENT_ID}"
    if event.tag.lower() != "scriptedevent":
        yield f"{label}: is a <{event.tag}>, want a <ScriptedEvent>"
    if parse_float(attr(event, "commonness")) != 0:
        yield (
            f"{label}: commonness is {attr(event, 'commonness')}, want 0 (the game must "
            "never pick it on its own)"
        )
    checks = tagged(event, "checktechnologyaction")
    technologies = [(attr(c, "technologyidentifier") or "").lower() for c in checks]
    if technologies != [UNLOCK_TECHNOLOGY]:
        yield (
            f"{label}: its CheckTechnologyAction technologies are {technologies}, want "
            f"[{UNLOCK_TECHNOLOGY!r}]"
        )
    for technology in technologies:
        if technology not in index.technologies:
            yield f"{label}: technology {technology!r} is not one the installed game has"
    gated: list[str] = []
    for check in checks:
        for success in children(check, "Success"):
            for effect in tagged(success, "statuseffect"):
                gated += split_list(attr(effect, "unlockrecipe") or attr(effect, "unlockrecipes"))
    every: list[str] = []
    for effect in tagged(event, "statuseffect"):
        every += split_list(attr(effect, "unlockrecipe") or attr(effect, "unlockrecipes"))
    if sorted(every) != sorted(gated):
        yield f"{label}: unlocks a recipe outside its CheckTechnologyAction's Success"
    if sorted(set(every)) != sorted(GATED):
        yield f"{label}: unlocks {every}, want the gated {list(GATED)}"
    for recipe in every:
        if recipe not in defined:
            yield f"{label}: unlocks {recipe}, which the package does not define"
    tag_actions = tagged(event, "tagaction")
    if len(tag_actions) != 1:
        yield f"{label}: has {len(tag_actions)} TagActions, want one"
    for action in tag_actions:
        criteria = (attr(action, "criteria") or "").strip().lower()
        if criteria != TAG_CRITERIA:
            yield (
                f"{label}: its TagAction criteria is {criteria!r}, want {TAG_CRITERIA!r} (a "
                "predicate, so the event waits for the player)"
            )
        team = (attr(action, "team") or "").strip().lower()
        if team != TAG_TEAM.lower():
            yield f"{label}: its TagAction team is {team!r}, want {TAG_TEAM!r}"
        downed = (attr(action, "ignoreincapacitatedcharacters") or "").strip().lower()
        if downed != "false":
            yield (
                f"{label}: its TagAction IgnoreIncapacitatedCharacters is {downed!r}, want "
                "'false' (a downed player counts)"
            )
        if is_true(attr(action, "continueifnotargetsfound")):
            yield (
                f'{label}: its TagAction sets ContinueIfNoTargetsFound="true"; it must wait '
                "for the player"
            )
    order = [child.tag.lower() for child in event if isinstance(child.tag, str)]
    if order != ["tagaction", "checktechnologyaction"]:
        yield (
            f"{label}: its actions are {order}, want the TagAction and then the "
            "CheckTechnologyAction (they run in order, and the unlock needs the tagged player)"
        )
    tags = sorted((attr(t, "tag") or "").lower() for t in tag_actions)
    targets = [(attr(a, "targettag") or "").lower() for a in tagged(event, "statuseffectaction")]
    if not targets:
        yield f"{label}: has no StatusEffectAction to unlock the recipe"
    for target in targets:
        if target not in tags:
            yield (
                f"{label}: its StatusEffectAction targets {target!r}, which no TagAction "
                f"of the event sets ({tags})"
            )


def lua_code(text: str) -> str:
    """Return Lua source with its comments blanked, keeping the line numbers.

    Long comments (``--[[ ]]``, ``--[==[ ]==]``) and line comments; a ``--`` inside a
    string also starts one here, which only hides more of the line.
    """
    out: list[str] = []
    position = 0
    while position < len(text):
        start = text.find("--", position)
        if start < 0:
            out.append(text[position:])
            break
        out.append(text[position:start])
        opening = re.match(r"--\[(=*)\[", text[start:])
        if opening:
            close = "]" + opening.group(1) + "]"
            end = text.find(close, start + len(opening.group(0)))
            end = len(text) if end < 0 else end + len(close)
        else:
            end = text.find("\n", start)
            end = len(text) if end < 0 else end
        out.append("\n" * text.count("\n", start, end))
        position = end
    return "".join(out)


def check_lua(mod_dir: Path) -> Iterator[str]:
    """Yield a problem for each ``LUA_FORBIDDEN`` name in the mod's executable Lua.

    With C# scripting off (the LuaCs default) the script's LuaUserData registers only
    Barotrauma.* types (SafeLuaUserDataService.cs:74-106), so code that names a DLC
    type would switch itself off for most players. Comments may name it.
    """
    folder = mod_dir / "Lua"
    for path in sorted(folder.rglob("*.lua")) if folder.is_dir() else []:
        code = lua_code(path.read_text(encoding="utf-8"))
        for number, line in enumerate(code.splitlines(), start=1):
            if LUA_FORBIDDEN in line:
                yield (
                    f"{path.relative_to(mod_dir).as_posix()}:{number}: names "
                    f"{LUA_FORBIDDEN} in code; the LuaCs sandbox refuses every "
                    f"{LUA_FORBIDDEN} type"
                )


def check_part(
    defined: Defined,
    game_dir: Path,
    mod_dir: Path,
    index: GameIndex,
    mod_keys: set[str],
) -> Iterator[str]:
    """Yield the chest implants' problems in the mod's registered item files.

    Args:
        defined: Every item the registered Item files define.
        game_dir: The Barotrauma install folder (paths are checked by check_items;
            the medical implants' afflictions are read from it).
        mod_dir: The content package folder.
        index: The game index.
        mod_keys: The text keys the mod's Text files define (checked by check_items).
    """
    for identifier in IMPLANTS:
        if identifier in defined:
            source, item, _ = defined[identifier]
            yield from check_implant(item, identifier, index, f"{source}: {identifier}")
    if any(identifier in defined for identifier in GATED):
        yield from check_unlocks(defined, game_dir, mod_dir, index)
        yield from check_event(defined, game_dir, mod_dir, index)
        yield from check_lua(mod_dir)
    medical = [identifier for identifier in MEDICAL if identifier in defined]
    if not medical:
        return
    afflictions, problems = load_afflictions(game_dir)
    yield from problems
    merged = with_mod_items(index, defined)
    for identifier in medical:
        source, item, _ = defined[identifier]
        yield from check_medical(
            item, identifier, merged, afflictions, f"{source}: {identifier}"
        )

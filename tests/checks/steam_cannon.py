"""The Steam Cannon Arm's checks (1.0.6): the arm and its cannon.

``Items/steamcannonarm.xml`` defines two new items. The arm (``ARM_ID``) is a copy of
this mod's Flamer Arm (``FLAMER_ARM``, the override in ``Items/descendantarms.xml``), so
it is compared with it, and every difference but these fails:

* the identifier, the tint (``InventoryIconColor`` and ``SpriteColor``: both set, equal,
  not white, ``checks/eyes.py``'s ``PACKAGE_TINTS`` entry, and no other item's tint) and
  the ItemContainer's ``spawnwithid`` (``TOOLS``: the cannon, then ``armflashlight``);
* the Price: one, base price the Flamer Arm's plus the installed ``CANNON_BASE``'s,
  ``sold="false"`` and no store entry;
* the Fabricate: ``RECIPE`` (a regular fabricator, no ``requiresrecipe``), and each
  ingredient the installed game hides from menus names itself with a ``header`` text key
  of the mod (the fabricator's ingredient tooltip skips hidden items, client
  Fabricator.cs:789);
* the Deconstruct's items: one Flamer Arm, worth no more than ``eyes``' share of its price;
* no loot: the Flamer Arm's spawning PreferredContainer is left out, and none may spawn.

The arm also passes the medic arms' arm rules (one container, modes, Wearables; the hand
hidden in mode 1 only, where the cannon draws itself) and the quality rules.

The cannon (``TOOL_ID``) is a variant of the installed ``CANNON_BASE`` (named after it),
built as the DLC builds its arm flamer (``DLC_FLAMER``) from the flamer. As the game
builds it (merged onto the installed ``CANNON_BASE``):

* it passes the medic arms' tool rules (the Remove effect, one Body, one one-handed
  Holdable, its grip, the parent's shop and craft parts cleared);
* every StatusEffect of every installed ``CANNON_BASE`` component survives unchanged (a
  variant child merges into the parent's child of the same name and index, so an effect
  added to its RepairTool would replace one of the parent's: the bug 1.0.5 fixed);
* its one RepairTool keeps ``PINNED`` (range, ballast flora damage, no fire), each equal to the
  installed ``CANNON_BASE``'s, has no ``usablein`` (it works underwater) and no
  RequiredSkill (no skill check, as the DLC arm flamer);
* it shows its own description (``descriptionidentifier``) and is not offered as extra
  cargo (``allowasextracargo``, true on ``CANNON_BASE``), where it would come without the arm;
* its containers accept only ``FUEL`` (no oxygen tank, so the oxygen explosions never
  fire);
* its Holdable's attributes, and its Sprite's and InventoryIcon's texture, drawn area
  (``texture_rect``) and origin, are the installed ``DLC_FLAMER``'s as the game builds it; its SpriteColor is the arm's tint.
"""

import copy
import xml.etree.ElementTree as ET
from collections.abc import Iterator, Mapping
from pathlib import Path

from checks import chest, eyes
from checks.diver_arm import check_icon
from checks.engine import (
    GameIndex,
    MergeError,
    attr,
    children,
    diff_elements,
    is_true,
    parse_float,
    resolve_item,
    texture_rect,
)
from checks.medic_arm import (
    FLASHLIGHT_TOOL,
    TINT_ATTRIBUTES,
    accepted,
    base_price,
    check_arm,
    check_saw_effects,
    check_tool,
    remove_attributes,
)
from checks.quality import check_quality

ARM_ID = "steamcannonarmprosthetic"
TOOL_ID = "steamcannonarm_cannon"
FLAMER_ARM = "flamerarmprosthetic"
CANNON_BASE = "flamerunique"
DLC_FLAMER = "flamerarm_flamer"
TOOLS = (TOOL_ID, FLASHLIGHT_TOOL)
# The hand sprite is the 1x1 hiding sprite in mode 1 only: the cannon draws itself, and
# the flashlight (mode 2) is held in the hand.
HIDDEN_MODES = (1,)
RECIPE = eyes.Recipe(
    ["fabricator"], 20.0, [("weapons", 50.0)], [(FLAMER_ARM, 1), (CANNON_BASE, 1)]
)
DECONSTRUCT = [(FLAMER_ARM, 1)]
FUEL = "weldingtoolfuel"
# The RepairTool values the cannon keeps from CANNON_BASE (lower-case name, value).
PINNED = {"range": 500.0, "firedamage": 20.0, "fireprobability": 0.0}
REQUIRED_IDS = (ARM_ID, TOOL_ID)
OVERRIDE_IDS: tuple[str, ...] = ()

# (mod-relative file name, element, is an <Override>) by lower-case identifier.
Defined = Mapping[str, tuple[str, ET.Element, bool]]


def strip_intended(arm: ET.Element) -> ET.Element:
    """Return a copy of an arm without the parts the two arms are meant to differ in.

    Removed: the identifier and tint attributes, every Price and spawning
    PreferredContainer, the Fabricate's fabricators, ``requiresrecipe`` and RequiredItems,
    the Deconstruct's Items and the ItemContainer's ``spawnwithid``. Each is pinned on
    its own.
    """
    out = copy.deepcopy(arm)
    remove_attributes(out, "identifier", *TINT_ATTRIBUTES)
    for child in list(out):
        tag = child.tag.lower()
        loot = any(attr(child, name) is not None for name in eyes.LOOT_ATTRIBUTES)
        if tag == "price" or (tag == "preferredcontainer" and loot):
            out.remove(child)
        elif tag == "fabricate":
            remove_attributes(child, "suitablefabricators", "requiresrecipe")
            for entry in children(child, "RequiredItem"):
                child.remove(entry)
        elif tag == "deconstruct":
            for entry in children(child, "Item"):
                child.remove(entry)
        elif tag == "itemcontainer":
            remove_attributes(child, "spawnwithid")
    return out


def check_headers(
    arm: ET.Element, index: GameIndex, mod_keys: set[str], label: str
) -> Iterator[str]:
    """Yield a problem for a hidden ingredient that does not name itself with a header."""
    for recipe in children(arm, "Fabricate"):
        for ref in children(recipe, "RequiredItem"):
            ingredient = index.items.get((attr(ref, "identifier") or "").lower())
            if ingredient is None or not is_true(attr(ingredient, "hideinmenus")):
                continue
            header = (attr(ref, "header") or "").lower()
            if not header or header not in mod_keys:
                yield (
                    f"{label}: ingredient {attr(ref, 'identifier')} is hidden from menus, "
                    "so the fabricator tooltip skips it; give its RequiredItem a header "
                    f"text key the mod defines (found {attr(ref, 'header')!r})"
                )


def check_steam_arm(
    arm: ET.Element,
    flamer_arm: ET.Element,
    index: GameIndex,
    mod_keys: set[str],
    label: str,
) -> Iterator[str]:
    """Yield the arm's problems (see the module docstring).

    Args:
        arm: The mod's Steam Cannon Arm.
        flamer_arm: The mod's Flamer Arm it is a copy of.
        index: The game index merged with the mod's items (``eyes.with_mod_items``).
        mod_keys: The text keys the mod's Text files define.
        label: How to name the arm in messages.
    """
    yield from eyes.check_new_item(arm, label)
    tint = attr(arm, TINT_ATTRIBUTES[0])
    if tint is not None and tint in chest.TINTS.values():
        yield f"{label}: tint {tint} is a chest implant's"
    difference = diff_elements(strip_intended(arm), strip_intended(flamer_arm))
    if difference is not None:
        yield f"{label}: differs from the mod's {FLAMER_ARM}: {difference}"
    yield from check_arm(arm, label, TOOLS, HIDDEN_MODES)
    own, cannon = base_price(flamer_arm), base_price(index.items.get(CANNON_BASE))
    total = None if own is None or cannon is None else own + cannon
    yield from eyes.check_price(arm, total, label)
    yield from eyes.check_recipe(arm, RECIPE, index, label)
    yield from check_headers(arm, index, mod_keys, label)
    yield from eyes.check_deconstruct(arm, DECONSTRUCT, RECIPE.ingredients, index, label)


def check_cannon(
    tool: ET.Element, arm: ET.Element | None, index: GameIndex, label: str
) -> Iterator[str]:
    """Yield the cannon's problems (see the module docstring).

    Args:
        tool: The mod's cannon as written.
        arm: The mod's Steam Cannon Arm, whose tint the cannon shares, or None.
        index: The game index.
        label: How to name the cannon in messages.
    """
    for name in ("variantof", "nameidentifier"):
        if (attr(tool, name) or "").lower() != CANNON_BASE:
            yield f"{label}: {name} is {attr(tool, name)!r}, want {CANNON_BASE!r}"
    try:
        base = resolve_item(CANNON_BASE, index.items)
        dlc_flamer = resolve_item(DLC_FLAMER, index.items)
    except MergeError as err:
        yield f"{label}: cannot build the installed {CANNON_BASE} or {DLC_FLAMER}: {err}"
        return
    if base is None or dlc_flamer is None:
        yield f"{label}: the installed game lacks {CANNON_BASE} or {DLC_FLAMER}"
        return
    try:
        merged = resolve_item(TOOL_ID, {**index.items, TOOL_ID: tool})
    except MergeError as err:
        yield f"{label}: cannot reproduce the merge: {err}"
        return
    if merged is None:
        yield f"{label}: cannot build it on {CANNON_BASE}"
        return
    if (attr(merged, "descriptionidentifier") or "").lower() != TOOL_ID:
        yield (
            f"{label}: descriptionidentifier is {attr(merged, 'descriptionidentifier')!r}, want "
            f"{TOOL_ID!r}: the game would show {CANNON_BASE}'s description"
        )
    if (attr(merged, "allowasextracargo") or "").lower() != "false":
        yield f"{label}: allowasextracargo is not false; servers could pick it without the arm"
    label = f"{label} (merged onto {CANNON_BASE})"
    yield from check_tool(merged, label)
    yield from check_icon(merged, label)
    yield from check_saw_effects(merged, base, label)
    tools, theirs = children(merged, "RepairTool"), children(base, "RepairTool")
    if len(tools) != 1 or len(theirs) != 1:
        yield f"{label}: want one RepairTool, found {len(tools)} ({CANNON_BASE}: {len(theirs)})"
    else:
        for name, want in PINNED.items():
            got = parse_float(attr(tools[0], name))
            installed = parse_float(attr(theirs[0], name))
            if got != want or installed != want:
                yield (
                    f"{label}: RepairTool {name} is {attr(tools[0], name)}, installed "
                    f"{CANNON_BASE}'s {attr(theirs[0], name)}; want both {want:g}"
                )
        if attr(tools[0], "usablein") is not None:
            yield f"{label}: the RepairTool sets usablein; it works underwater"
        if children(tools[0], "RequiredSkill"):
            yield f"{label}: the RepairTool keeps a RequiredSkill; clear it (<RequiredSkill />)"
    takes = sorted({item for c in children(merged, "ItemContainer") for item in accepted(c)})
    if takes != [FUEL]:
        yield f"{label}: its containers accept {takes}, want only [{FUEL!r}]"
    yield from check_flamer_look(merged, dlc_flamer, label)
    want_tint = None if arm is None else attr(arm, TINT_ATTRIBUTES[0])
    if attr(tool, "spritecolor") != want_tint:
        yield f"{label}: SpriteColor is {attr(tool, 'spritecolor')}, want the arm's {want_tint}"


def check_flamer_look(
    merged: ET.Element, dlc_flamer: ET.Element, label: str
) -> Iterator[str]:
    """Yield a problem where the hold or look is not the installed DLC arm flamer's."""
    mine, theirs = eyes.comparable(merged), eyes.comparable(dlc_flamer)
    holds = [children(e, "Holdable") for e in (mine, theirs)]
    if len(holds[0]) != 1 or len(holds[1]) != 1:
        yield f"{label}: want one Holdable, as the installed {DLC_FLAMER}"
    else:
        ours, wanted = ({k.lower(): v for k, v in h[0].attrib.items()} for h in holds)
        if ours != wanted:
            yield f"{label}: Holdable is {ours}, want the installed {DLC_FLAMER}'s {wanted}"
    for part in ("Sprite", "InventoryIcon"):
        ours_part, their_part = children(mine, part), children(theirs, part)
        if len(ours_part) != 1 or len(their_part) != 1:
            yield f"{label}: want one <{part}>, as the installed {DLC_FLAMER}"
            continue
        # The area the game draws (a sheetindex wins over the parent's sourcerect).
        looks = [
            (attr(e, "texture"), (texture_rect(e) or ("", None))[1], attr(e, "origin"))
            for e in (ours_part[0], their_part[0])
        ]
        if looks[0] != looks[1]:
            yield (
                f"{label}: <{part}> (texture, drawn area, origin) is {looks[0]}, want "
                f"the installed {DLC_FLAMER}'s {looks[1]}"
            )


def check_part(
    defined: Defined,
    game_dir: Path,
    mod_dir: Path,
    index: GameIndex,
    mod_keys: set[str],
) -> Iterator[str]:
    """Yield the Steam Cannon Arm's problems in the mod's registered item files.

    Args:
        defined: Every item the registered Item files define.
        game_dir: The Barotrauma install folder (paths are checked by check_items).
        mod_dir: The content package folder.
        index: The game index.
        mod_keys: The text keys the mod's Text files define.
    """
    yield from check_quality(REQUIRED_IDS, defined, index)
    arm = defined.get(ARM_ID)
    if arm is not None:
        source, item, _ = arm
        label = f"{source}: {ARM_ID}"
        if FLAMER_ARM not in defined:
            yield f"{label}: the mod defines no {FLAMER_ARM} to compare it with"
        else:
            merged = eyes.with_mod_items(index, defined)
            yield from check_steam_arm(
                item, defined[FLAMER_ARM][1], merged, mod_keys, label
            )
    if TOOL_ID in defined:
        source, tool, _ = defined[TOOL_ID]
        yield from check_cannon(
            tool, arm[1] if arm is not None else None, index, f"{source}: {TOOL_ID}"
        )


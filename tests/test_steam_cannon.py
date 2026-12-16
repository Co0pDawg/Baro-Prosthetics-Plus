"""Tests for the Steam Cannon Arm's checks (tests/checks/steam_cannon.py).

Run from the repo root with ``python -m unittest discover -s tests -p "test_*.py"``
(or pytest, or ``python tests/test_steam_cannon.py``). The arm tests run the checks on the
real ``Items/steamcannonarm.xml`` and the real Flamer Arm (``Items/descendantarms.xml``)
against stand-ins for the installed items they read. The cannon is merged onto the
installed Prototype Steam Cannon and compared with the installed DLC arm flamer, so those
tests are skipped when the game is not installed.

Each bite changes one rule in a fresh copy of the real items (or of a stand-in, as a game
update would) and asserts that the change is named.
"""

import copy
import dataclasses
import os
import sys
import unittest
import xml.etree.ElementTree as ET
from collections.abc import Callable
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_xml  # noqa: E402
from checks import chest, engine, steam_cannon  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
PACKAGE = REPO / "ProstheticsPlus"
GAME_DIR = Path(os.environ.get("BAROTRAUMA_DIR", check_xml.DEFAULT_GAME_DIR))
ARM, TOOL, FLAMER_ARM = steam_cannon.ARM_ID, steam_cannon.TOOL_ID, steam_cannon.FLAMER_ARM
SOURCE = "Items/steamcannonarm.xml"
# The installed items the arm's checks read (tools.xml's flamerunique, price and flag only).
STAND_INS = (
    '<Item identifier="flamerunique" hideinmenus="true"><Price baseprice="755" sold="false"/></Item>',
    '<Item identifier="fabricator"/>',
    '<Item identifier="flamerarmprosthetic"><Price baseprice="1200"/></Item>',
)

Defined = dict[str, tuple[str, ET.Element, bool]]


def package_items() -> Defined:
    """Return the cannon arm's items and the Flamer Arm as check_items collects them."""
    out: Defined = {}
    for name in ("steamcannonarm.xml", "descendantarms.xml"):
        root = engine.parse_xml(PACKAGE / "Items" / name)
        for item, overriding in engine.loaded_prefabs(root):
            identifier = (item.get("identifier") or "").lower()
            out[identifier] = (f"Items/{name}", copy.deepcopy(item), overriding)
    return out


def mod_keys() -> set[str]:
    """Return the text keys of the real English texts."""
    keys, _ = check_xml.text_keys([engine.parse_xml(PACKAGE / "Texts" / "English.xml")])
    return keys


def has(problems: list[str], text: str) -> bool:
    """Tell whether one of the problems contains the text."""
    return any(text in problem for problem in problems)


def arm_problems(
    change: Callable[[ET.Element], object] = lambda _: None,
    game: Callable[[dict[str, ET.Element]], object] = lambda _: None,
    flamer: Callable[[ET.Element], object] = lambda _: None,
    keys: set[str] | None = None,
) -> list[str]:
    """Return the arm's problems after ``change``, against the stand-ins.

    Args:
        change: Breaks the copy of the Steam Cannon Arm.
        game: Changes the stand-in installed items, as a game update would.
        flamer: Changes the copy of the mod's Flamer Arm.
        keys: The mod's text keys (default: the real texts').
    """
    items = package_items()
    defined = {i: items[i] for i in (ARM, FLAMER_ARM)}
    change(defined[ARM][1])
    flamer(defined[FLAMER_ARM][1])
    installed = {
        (e.get("identifier") or ""): e for e in (ET.fromstring(t) for t in STAND_INS)
    }
    game(installed)
    index = engine.GameIndex(items=installed)
    found = mod_keys() if keys is None else keys
    return list(steam_cannon.check_part(defined, GAME_DIR, PACKAGE, index, found))


def hand(arm: ET.Element, mode: int) -> ET.Element:
    """Return the arm's first Wearable's hand sprite for ``mode``."""
    for sprite in arm.find("Wearable").findall("Sprite"):
        conditional = sprite.find("Conditional")
        if conditional is not None and conditional.get("mode") == str(mode):
            return sprite
    raise AssertionError(mode)


class ArmTest(unittest.TestCase):
    """The arm: a copy of the mod's Flamer Arm but for the named differences."""

    def test_clean(self) -> None:
        """The real arm passes against the real Flamer Arm and the stand-ins."""
        assert arm_problems() == []

    def test_a_difference_from_the_flamer_arm_fails(self) -> None:
        """A changed sprite on either arm, or a dropped Quality, is named."""
        def sprite(arm: ET.Element) -> None:
            arm.find("Wearable/Sprite").set("scale", "1.2")

        want = "differs from the mod's flamerarmprosthetic"
        assert has(arm_problems(sprite), want)
        assert has(arm_problems(flamer=sprite), want)
        assert has(arm_problems(lambda a: a.remove(a.find("Quality"))), want)

    def test_the_tint(self) -> None:
        """Both colours set, equal, not white, its own, no chest implant's."""
        def tint(value: str, *keys: str) -> Callable[[ET.Element], None]:
            return lambda arm: [arm.set(k, value) for k in keys]

        both = ("InventoryIconColor", "SpriteColor")
        assert has(arm_problems(tint("255,255,255,255", *both)), "not white")
        assert has(arm_problems(tint("1,2,3,255", "SpriteColor")), "want both set, equal")
        assert has(arm_problems(tint("185,225,195,255", *both)), "no other item's")
        chest_tint = chest.TINTS[chest.REGENERATOR]
        assert has(arm_problems(tint(chest_tint, *both)), "is a chest implant's")

    def test_no_loot(self) -> None:
        """The Flamer Arm's spawning PreferredContainer is not copied."""
        def loot(arm: ET.Element) -> None:
            ET.SubElement(arm, "PreferredContainer", secondary="descendantmedcabinet", amount="1")

        assert has(arm_problems(loot), "so it spawns as loot")

    def test_the_price(self) -> None:
        """The Flamer Arm's plus the installed cannon's, unsold."""
        problems = arm_problems(lambda a: a.find("Price").set("baseprice", "2000"))
        assert has(problems, "want one Price with baseprice 1955"), problems

        def dearer(items: dict[str, ET.Element]) -> None:
            items["flamerunique"].find("Price").set("baseprice", "800")

        assert has(arm_problems(game=dearer), "want one Price with baseprice 2000")
        sold = arm_problems(lambda a: a.find("Price").attrib.pop("sold"))
        assert has(sold, 'needs sold="false"'), sold
        stocked = arm_problems(
            lambda a: ET.SubElement(a.find("Price"), "Price", storeidentifier="merchantoutpost")
        )
        assert has(stocked, "has a store Price entry"), stocked

    def test_the_recipe(self) -> None:
        """A regular fabricator, 20 s, weapons 50, the two items, no research gate."""
        problems = arm_problems(lambda a: a.find("Fabricate").set("requiresrecipe", "true"))
        assert has(problems, "requiresrecipe is true"), problems
        problems = arm_problems(
            lambda a: a.find("Fabricate").set("suitablefabricators", "descendantfabricator")
        )
        assert has(problems, "want ['fabricator']"), problems
        problems = arm_problems(lambda a: a.find("Fabricate/RequiredItem[2]").set("amount", "2"))
        assert has(problems, "('flamerunique', 2)]"), problems
        problems = arm_problems(lambda a: a.find("Fabricate/RequiredSkill").set("level", "60"))
        assert has(problems, "RequiredSkills are [('weapons', 60.0)]"), problems

    def test_the_hidden_ingredient_names_itself(self) -> None:
        """The hidden flamerunique needs a header the mod's texts define."""
        problems = arm_problems(lambda a: a.find("Fabricate/RequiredItem[2]").attrib.pop("header"))
        assert has(problems, "ingredient flamerunique is hidden from menus"), problems
        problems = arm_problems(keys=mod_keys() - {"prostheticsplus.ingredient.flamerunique"})
        assert has(problems, "ingredient flamerunique is hidden from menus"), problems

        def shown(items: dict[str, ET.Element]) -> None:
            items["flamerunique"].attrib.pop("hideinmenus")

        bare = arm_problems(lambda a: a.find("Fabricate/RequiredItem[2]").attrib.pop("header"), shown)
        assert not has(bare, "hidden from menus"), bare

    def test_the_deconstruct(self) -> None:
        """One Flamer Arm back, the cannon kept."""
        problems = arm_problems(
            lambda a: ET.SubElement(a.find("Deconstruct"), "Item", identifier="flamerunique")
        )
        assert has(problems, "want one Deconstruct giving [('flamerarmprosthetic', 1)]"), problems

    def test_the_modes(self) -> None:
        """The cannon then the flashlight; the hand hidden in mode 1 only."""
        problems = arm_problems(
            lambda a: a.find("ItemContainer").set("spawnwithid", "armflashlight,steamcannonarm_cannon")
        )
        assert has(problems, "spawnwithid is armflashlight,steamcannonarm_cannon"), problems
        problems = arm_problems(lambda a: hand(a, 2).set("sourcerect", "0,0,1,1"))
        assert has(problems, "mode 2 sprite has sourcerect"), problems


@unittest.skipUnless((GAME_DIR / "Content").is_dir(), "Barotrauma is not installed")
class CannonTest(unittest.TestCase):
    """The cannon merged onto the installed Prototype Steam Cannon."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.index = check_xml.build_game_index(GAME_DIR)

    def cannon_problems(
        self,
        change: Callable[[ET.Element], object] = lambda _: None,
        game: Callable[[dict[str, ET.Element]], object] = lambda _: None,
    ) -> list[str]:
        """Return the cannon's problems after ``change`` (and a changed install)."""
        items = package_items()
        tool = items[TOOL][1]
        change(tool)
        installed = {k: copy.deepcopy(v) for k, v in self.index.items.items()}
        game(installed)
        index = dataclasses.replace(self.index, items=installed)
        return list(steam_cannon.check_cannon(tool, items[ARM][1], index, TOOL))

    def test_the_real_package_is_clean(self) -> None:
        """The arm and the cannon pass against the installed game, quality rules too."""
        items = package_items()
        defined = {i: items[i] for i in (ARM, TOOL, FLAMER_ARM)}
        assert list(steam_cannon.check_part(defined, GAME_DIR, PACKAGE, self.index, mod_keys())) == []
        assert self.cannon_problems() == []

    def test_the_installed_items(self) -> None:
        """The items the cannon and arm are made from, as installed."""
        for identifier in ("flamerunique", "flamerarmprosthetic", "flamerarm_flamer", "flamer"):
            assert identifier in self.index.items, identifier
        assert self.index.items["flamerunique"].get("hideinmenus") == "true"

    def test_an_effect_in_the_repair_tool_fails(self) -> None:
        """An effect added to the RepairTool replaces the parent's first one."""
        def added(tool: ET.Element) -> None:
            effect = ET.SubElement(tool.find("RepairTool"), "StatusEffect", type="OnUse", target="This")
            ET.SubElement(effect, "Remove")

        problems = self.cannon_problems(added)
        assert has(problems, "<RepairTool> StatusEffect[0] (OnFailure) does not survive"), problems

    def test_the_pinned_values(self) -> None:
        """Range 500, burn 20, no fire, in the mod and the install."""
        problems = self.cannon_problems(lambda t: t.find("RepairTool").set("range", "400"))
        assert has(problems, "RepairTool range is 400"), problems
        problems = self.cannon_problems(lambda t: t.find("RepairTool").set("fireprobability", "0.2"))
        assert has(problems, "RepairTool fireprobability is 0.2"), problems

        def updated(items: dict[str, ET.Element]) -> None:
            items["flamerunique"].find("RepairTool").set("firedamage", "25.0")

        problems = self.cannon_problems(game=updated)
        assert has(problems, "installed flamerunique's 25.0; want both 20"), problems

    def test_underwater_and_no_skill(self) -> None:
        """No usablein; the RequiredSkill cleared."""
        problems = self.cannon_problems(lambda t: t.find("RepairTool").set("usablein", "Air"))
        assert has(problems, "sets usablein"), problems
        problems = self.cannon_problems(
            lambda t: t.find("RepairTool").remove(t.find("RepairTool/RequiredSkill"))
        )
        assert has(problems, "keeps a RequiredSkill"), problems

    def test_fuel_only(self) -> None:
        """No oxygen source: the explosions never fire."""
        problems = self.cannon_problems(
            lambda t: t.find("ItemContainer/Containable").set("items", "weldingtoolfuel,oxygensource")
        )
        assert has(problems, "accept ['oxygensource', 'weldingtoolfuel']"), problems

    def test_the_dlc_flamer_hold_and_look(self) -> None:
        """The Holdable's attributes and the drawn look are the DLC arm flamer's."""
        problems = self.cannon_problems(lambda t: t.find("Holdable").set("holdangle", "-30"))
        assert has(problems, "Holdable is"), problems
        problems = self.cannon_problems(lambda t: t.find("Sprite").set("sourcerect", "287,208,145,57"))
        assert has(problems, "<Sprite> (texture, drawn area, origin)"), problems
        problems = self.cannon_problems(lambda t: t.find("InventoryIcon").set("sheetindex", "5,2"))
        assert has(problems, "<InventoryIcon> (texture, drawn area, origin)"), problems

    def test_the_tool_rules(self) -> None:
        """The Remove effect, its parent and name, the arm's tint."""
        problems = self.cannon_problems(lambda t: t.remove(t.find("ItemComponent")))
        assert has(problems, "no OnNotContained StatusEffect"), problems
        problems = self.cannon_problems(lambda t: t.set("nameidentifier", "flamer"))
        assert has(problems, "nameidentifier is 'flamer'"), problems
        problems = self.cannon_problems(lambda t: t.attrib.pop("descriptionidentifier"))
        assert has(problems, "descriptionidentifier is None"), problems
        problems = self.cannon_problems(lambda t: t.attrib.pop("allowasextracargo"))
        assert has(problems, "allowasextracargo is not false"), problems
        problems = self.cannon_problems(lambda t: t.set("SpriteColor", "255,255,255,255"))
        assert has(problems, "want the arm's 230,170,140,255"), problems
        problems = self.cannon_problems(lambda t: t.find("ClearAll").remove(t.find("ClearAll/Price")))
        assert has(problems, "the parent's <Price> survives"), problems


if __name__ == "__main__":
    unittest.main()

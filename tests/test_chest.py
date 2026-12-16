"""Tests for tests/checks/chest.py (the seven chest implants) on the real item file.

Run from the repo root with ``python -m unittest discover -s tests -p "test_*.py"``
(or pytest, or ``python tests/test_chest.py``). Most tests run the checks on the real
``Items/chest.xml`` against stand-ins for the originals it is made from (vanilla body
armor and safety harness, the DLC's Descendant body armor as the variant it is, their
read parts copied from the installed files) and for the alloy and fabricators, then
break one rule on a copy, or change a stand-in as a game update would, and expect that
rule's message. The medical implants run against stand-ins for the medicines they are
made from and for the afflictions their effects copy (their read parts copied from the
installed Afflictions.xml and AfflictionsGeneticMaterial.xml). The last classes read the
real texts and filelist, and run against the installed game (skipped when it is not
installed).
"""

import contextlib
import copy
import io
import os
import shutil
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from collections.abc import Callable
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_xml  # noqa: E402
from checks import chest, engine  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
PACKAGE = REPO / "ProstheticsPlus"
GAME_DIR = Path(os.environ.get("BAROTRAUMA_DIR", check_xml.DEFAULT_GAME_DIR))
ARMOR, DESCENDANT, HARNESS = tuple(chest.IMPLANTS)
REGEN, IMMUNO, INFUSER, WEAVE = tuple(chest.MEDICAL)
WORKSHOP_ID = "3853019943"

# The originals (securityofficer_gear.xml:221-251, DLC DescendantSecurityOfficerGear.xml:71-99,
# mechanic_talent_items.xml:123-160; loot entries, store prices and comments left out).
BODYARMOR = """<Item name="" identifier="bodyarmor" category="Equipment" tags="smallitem,clothing,armor" scale="0.35" cargocontaineridentifier="metalcrate" description="" impactsoundtag="impact_soft">
  <Price baseprice="480"><Price storeidentifier="merchantmilitary" multiplier="0.9" minavailable="3" /></Price>
  <Deconstruct time="40"><Item identifier="ballisticfiber" amount="2" /></Deconstruct>
  <Fabricate suitablefabricators="fabricator" requiredtime="30">
    <RequiredSkill identifier="weapons" level="40" />
    <RequiredItem identifier="ballisticfiber" amount="3" />
  </Fabricate>
  <InventoryIcon texture="Content/Items/InventoryIconAtlas.png" sourcerect="960,256,64,64" origin="0.5,0.5" />
  <Sprite name="Security Vest Item" texture="Content/Items/Jobgear/Mechanic/safetyharness.png" sourcerect="4,32,126,183" depth="0.6" origin="0.5,0.35" />
  <Body width="85" height="90" density="25" />
  <Wearable slots="Any,OuterClothes" msg="ItemMsgPickUpSelect">
    <damagemodifier afflictiontypes="burn" armorsector="0.0,360.0" damagemultiplier="0.9" />
    <damagemodifier afflictionidentifiers="blunttrauma,lacerations,gunshotwound" armorsector="0.0,360.0" damagemultiplier="0.3" damagesound="LimbArmor" deflectprojectiles="true" />
    <damagemodifier afflictionidentifiers="bitewounds,explosiondamage" armorsector="0.0,360.0" damagemultiplier="0.5" damagesound="LimbArmor" deflectprojectiles="true" />
    <damagemodifier afflictiontypes="bleeding" armorsector="0.0,360.0" damagemultiplier="0.2" damagesound="LimbArmor" deflectprojectiles="true" />
    <sprite name="Security Vest Wearable" texture="Content/Items/Jobgear/Mechanic/safetyharness.png" limb="Torso" hidelimb="false" inheritscale="true" scale="0.65" inheritorigin="false" origin="0.5,0.5" inheritsourcerect="false" sourcerect="4,32,126,183" />
  </Wearable>
</Item>"""
DESCENDANTARMOR = """<Item name="" identifier="bodyarmordescendant" variantof="bodyarmor" subcategory="descendants">
  <Price baseprice="500" requiredfaction="descendants">
    <Clear />
    <Price storeidentifier="merchantarmorydescendants" multiplier="0.9" minavailable="3" />
  </Price>
  <Deconstruct time="40"><Item identifier="ballisticfiber" amount="2" /></Deconstruct>
  <Fabricate suitablefabricators="descendantfabricator" requiredtime="30">
    <RequiredSkill identifier="weapons" level="40" />
    <RequiredItem identifier="ballisticfiber" amount="3" />
  </Fabricate>
  <InventoryIcon texture="%ModDir%/Content/Items/Jobgear/Security/SecurityGears.png" sourcerect="128,0,128,128" origin="0.5,0.5" />
  <Sprite name="Security Vest Item" texture="%ModDir%/Content/Items/Jobgear/Security/SecurityGears.png" sourcerect="4,20,126,173" depth="0.6" origin="0.5,0.5" />
  <Body width="85" height="90" density="25" />
  <Wearable slots="Any,OuterClothes" msg="ItemMsgPickUpSelect">
    <damagemodifier afflictiontypes="burn" armorsector="0.0,360.0" damagemultiplier="0.9" />
    <damagemodifier afflictionidentifiers="blunttrauma,lacerations,gunshotwound" armorsector="0.0,360.0" damagemultiplier="0.3" damagesound="LimbArmor" deflectprojectiles="true" />
    <damagemodifier afflictionidentifiers="bitewounds,explosiondamage" armorsector="0.0,360.0" damagemultiplier="0.5" damagesound="LimbArmor" deflectprojectiles="true" />
    <damagemodifier afflictiontypes="bleeding" armorsector="0.0,360.0" damagemultiplier="0.2" damagesound="LimbArmor" deflectprojectiles="true" />
    <sprite name="Descendant Armor Wearable" texture="%ModDir%/Content/Items/Jobgear/Security/SecurityGears.png" limb="Torso" hidelimb="false" inheritscale="true" scale="0.65" inheritorigin="false" origin="0.5,0.55" inheritsourcerect="false" sourcerect="4,20,126,173" />
  </Wearable>
</Item>"""
SAFETYHARNESS = """<Item name="" identifier="safetyharness" category="Equipment" tags="smallitem,clothing" scale="0.35" cargocontaineridentifier="metalcrate" allowasextracargo="true" description="" impactsoundtag="impact_soft">
  <Price baseprice="120" sold="false"><Price storeidentifier="merchantoutpost" multiplier="1.2" /></Price>
  <Deconstruct time="20"><Item identifier="rubber" /><Item identifier="steel" /><Item identifier="organicfiber" /></Deconstruct>
  <Fabricate suitablefabricators="fabricator" requiredtime="30" requiresrecipe="true">
    <RequiredSkill identifier="mechanical" level="25" />
    <RequiredItem identifier="rubber" amount="2" />
    <RequiredItem identifier="steel" />
    <RequiredItem identifier="organicfiber" amount="2" />
  </Fabricate>
  <InventoryIcon texture="Content/Items/JobGear/TalentGear.png" sourcerect="198,132,67,57" origin="0.5,0.5" />
  <Sprite texture="Content/Items/JobGear/TalentGear.png" sourcerect="58,326,143,40" depth="0.6" origin="0.5,0.5" />
  <Body width="120" height="35" density="15" />
  <Wearable slots="Any,OuterClothes" msg="ItemMsgPickUpSelect">
    <damagemodifier afflictionidentifiers="lacerations" armorsector="0.0,360.0" damagemultiplier="0.1" />
    <damagemodifier afflictiontypes="burn" armorsector="0.0,360.0" damagemultiplier="0.1" />
    <damagemodifier afflictiontypes="stun" armorsector="0.0,360.0" damagemultiplier="0.25" />
    <sprite name="safetyharness Torso" texture="safetyharness.png" limb="Torso" hidelimb="false" inherittexturescale="true" hideotherwearables="false" origin="0.45,0.5" inheritsourcerect="false" SourceRect="160,0,112,192" />
    <sprite name="safetyharness Right Hand" texture="safetyharness.png" limb="RightHand" hidelimb="true" inherittexturescale="true" hideotherwearables="true" inheritorigin="true" inheritsourcerect="true" />
    <sprite name="safetyharness Left Hand" texture="safetyharness.png" limb="LeftHand" hidelimb="true" inherittexturescale="true" hideotherwearables="true" inheritorigin="true" inheritsourcerect="true" />
    <sprite name="safetyharness Right Lower Arm" texture="safetyharness.png" limb="RightArm" hidelimb="true" inherittexturescale="true" hideotherwearables="true" inheritorigin="true" inheritsourcerect="true" />
    <sprite name="safetyharness Left Lower Arm" texture="safetyharness.png" limb="LeftArm" hidelimb="true" inherittexturescale="true" hideotherwearables="true" inheritorigin="true" inheritsourcerect="true" />
    <sprite name="safetyharness Right Upper Arm" texture="safetyharness.png" limb="RightForearm" hidelimb="true" inherittexturescale="true" hideotherwearables="true" inheritorigin="true" inheritsourcerect="true" />
    <sprite name="safetyharness Left Upper Arm" texture="safetyharness.png" limb="LeftForearm" hidelimb="true" inherittexturescale="true" hideotherwearables="true" inheritorigin="true" inheritsourcerect="true" />
    <StatValue stattype="FlowResistance" value="0.9" />
  </Wearable>
</Item>"""
# The medicines the medical implants are made from or take their icon from
# (medical.xml:60-76, :106-124, :684-712, :1332-1394, :1408-1412; loot, stores and most
# effects left out).
PLASTISEAL = """<Plastiseal name="" identifier="antibleeding2">
  <Price baseprice="50"><Price storeidentifier="merchantmedical" minavailable="12" /></Price>
  <InventoryIcon texture="Content/Items/InventoryIconAtlas.png" sourcerect="959,771,63,59" origin="0.5,0.5" />
</Plastiseal>"""
STABILOZINE = """<Stabilozine name="" identifier="stabilozine">
  <Price baseprice="40"><Price storeidentifier="merchantoutpost" minavailable="6" /></Price>
</Stabilozine>"""
CALYXANIDE = """<Calyxanide name="" identifier="calyxanide">
  <Price baseprice="510"><Price storeidentifier="merchantoutpost" minavailable="5" /></Price>
  <InventoryIcon texture="Content/Items/InventoryIconAtlas.png" sourcerect="897,449,63,63" origin="0.5,0.5" />
</Calyxanide>"""
ANTIBIOTIC_GLUE = """<AntibioticGlue name="" identifier="antibleeding3">
  <Price baseprice="220" />
  <InventoryIcon texture="Content/Items/InventoryIconAtlas.png" sourcerect="0,448,64,64" origin="0.5,0.5" />
</AntibioticGlue>"""
ANTIBIOTICS = """<Antibiotics name="" identifier="antibiotics">
  <Price baseprice="60"><Price storeidentifier="merchantoutpost" minavailable="6" /></Price>
  <InventoryIcon texture="Content/Items/InventoryIconAtlas.png" sourcerect="576,704,64,64" origin="0.5,0.5" />
  <MeleeWeapon>
    <StatusEffect type="OnSuccess" target="UseTarget" disabledeltatime="true">
      <Affliction identifier="huskinfectionresistance" amount="600" />
    </StatusEffect>
    <StatusEffect statuseffecttags="medical" type="OnSuccess" target="UseTarget" duration="60">
      <ReduceAffliction identifier="infection" amount="1.25" />
    </StatusEffect>
    <StatusEffect statuseffecttags="medical" type="OnFailure" target="UseTarget" duration="60">
      <ReduceAffliction identifier="infection" amount="0.75" />
    </StatusEffect>
  </MeleeWeapon>
</Antibiotics>"""
# The afflictions the effects copy or must leave alone (Afflictions.xml:327-329, :644-664,
# :725-779, :2542-2558, :2984-2992, :3028-3052, AfflictionsGeneticMaterial.xml:162-185;
# descriptions, icons and the higher tiers left out).
AFFLICTIONS = """<Afflictions>
  <Affliction identifier="healdamage" type="geneticmaterialbuff" maxstrength="100">
    <Effect minstrength="0" maxstrength="20">
      <StatusEffect target="Character" interval="0.1" disabledeltatime="true">
        <ReduceAffliction type="damage" amount="0.01" />
        <ReduceAffliction type="bleeding" amount="0.0025" />
      </StatusEffect>
    </Effect>
    <Effect minstrength="20" maxstrength="40">
      <StatusEffect target="Character" interval="0.1" disabledeltatime="true">
        <ReduceAffliction type="damage" amount="0.035" />
        <ReduceAffliction type="bleeding" amount="0.0088" />
      </StatusEffect>
    </Effect>
  </Affliction>
  <Affliction identifier="burn" type="burn" maxstrength="200" />
  <Affliction identifier="lacerations" type="damage" maxstrength="200" />
  <Affliction identifier="bleeding" type="bleeding" maxstrength="100" />
  <Affliction identifier="organdamage" type="damage" maxstrength="200" />
  <AfflictionHusk identifier="huskinfection" type="alieninfection" maxstrength="100" />
  <AfflictionHusk identifier="husksymbiosis" type="alieninfection" isbuff="true" maxstrength="100">
    <Effect minstrength="0" maxstrength="75" resistancefor="huskinfection">
      <StatusEffect target="Character" type="OnActive">
        <ReduceAffliction identifier="huskinfection" amount="1000" />
      </StatusEffect>
    </Effect>
  </AfflictionHusk>
  <Affliction identifier="huskinfectionresistance" type="resistance" isbuff="true" maxstrength="600">
    <Effect minstrength="0" maxstrength="600" strengthchange="-1" resistancefor="huskinfection" minresistance="0.5" maxresistance="0.5"/>
  </Affliction>
  <Infection identifier="infection" type="infection" limbspecific="true" maxstrength="200" />
  <Affliction identifier="drunkweakness" type="debuff" maxstrength="100">
    <Effect minstrength="0" maxstrength="100" strengthchange="-1" resistancefor="drunk" minresistance="0" maxresistance="-5"/>
  </Affliction>
</Afflictions>"""
# The items the prices and deconstruct outputs name, with their installed base prices
# (the alien power cell: Content/Items/Alien/alienitems.xml:876-877).
PRICED = {
    "titaniumaluminiumalloy": 150, "ballisticfiber": 40, "fpgacircuit": 80, "alienpowercell": 220
}
FABRICATORS = ("fabricator", "descendantfabricator", "medicalfabricator")


def stand_ins() -> dict[str, ET.Element]:
    """Return the stand-in game items by identifier."""
    items = {
        (element.get("identifier") or ""): element
        for element in (
            ET.fromstring(text)
            for text in (
                BODYARMOR, DESCENDANTARMOR, SAFETYHARNESS, PLASTISEAL, STABILOZINE, CALYXANIDE,
                ANTIBIOTICS, ANTIBIOTIC_GLUE
            )
        )
    }
    for identifier, price in PRICED.items():
        items[identifier] = ET.fromstring(
            f'<Item identifier="{identifier}"><Price baseprice="{price}"/></Item>'
        )
    for identifier in FABRICATORS:
        items[identifier] = ET.Element("Item", identifier=identifier)
    return items


ROOT = engine.parse_xml(PACKAGE / "Items" / "chest.xml")
IMPLANTS = {(i.get("identifier") or ""): i for i, _ in engine.loaded_prefabs(ROOT)}


def problems_of(
    identifier: str,
    change: Callable[[ET.Element], object] = lambda _: None,
    game: Callable[[dict[str, ET.Element]], object] = lambda _: None,
) -> list[str]:
    """Return the problems of a copy of an implant after ``change``.

    Args:
        identifier: One of ``chest.REQUIRED_IDS``.
        change: Breaks the copy of the item.
        game: Changes the stand-in game items, as a game update would.
    """
    element = copy.deepcopy(IMPLANTS[identifier])
    change(element)
    items = stand_ins()
    game(items)
    index = engine.GameIndex(items=items)
    return list(chest.check_implant(element, identifier, index, identifier))


def ailments() -> dict[str, ET.Element]:
    """Return the stand-in afflictions by identifier."""
    return {(a.get("identifier") or ""): a for a in ET.fromstring(AFFLICTIONS)}


def medical_problems(
    identifier: str,
    change: Callable[[ET.Element], object] = lambda _: None,
    game: Callable[[dict[str, ET.Element]], object] = lambda _: None,
    afflictions: Callable[[dict[str, ET.Element]], object] = lambda _: None,
) -> list[str]:
    """Return the problems of a copy of a medical implant after ``change``.

    Args:
        identifier: One of ``chest.MEDICAL``.
        change: Breaks the copy of the item.
        game: Changes the stand-in items (the mod's Immuno-Enhancer and Infuser among
            them), as a game update would.
        afflictions: Changes the stand-in afflictions, as a game update would.
    """
    element = copy.deepcopy(IMPLANTS[identifier])
    change(element)
    items = stand_ins()
    items[IMMUNO] = copy.deepcopy(IMPLANTS[IMMUNO])
    items[INFUSER] = copy.deepcopy(IMPLANTS[INFUSER])
    game(items)
    found = ailments()
    afflictions(found)
    index = engine.GameIndex(items=items)
    return list(chest.check_medical(element, identifier, index, found, identifier))


def effect(element: ET.Element, number: int) -> ET.Element:
    """Return the implant's Wearable StatusEffect ``number`` (1-based)."""
    return element.findall("Wearable/StatusEffect")[number - 1]


def has(problems: list[str], text: str) -> bool:
    """Tell whether one of the problems contains the text."""
    return any(text in problem for problem in problems)


def modifier(element: ET.Element, number: int) -> ET.Element:
    """Return the implant's damage modifier ``number`` (1-based)."""
    return element.findall("Wearable/damagemodifier")[number - 1]


class CleanTest(unittest.TestCase):
    """The real item file passes every check against the stand-ins."""

    def test_all_seven_are_clean(self) -> None:
        """Each implant passes its checks."""
        for identifier in chest.IMPLANTS:
            with self.subTest(identifier=identifier):
                assert problems_of(identifier) == []
        for identifier in chest.MEDICAL:
            with self.subTest(identifier=identifier):
                assert medical_problems(identifier) == []

    def test_written_as_new_items(self) -> None:
        """Seven items, none an <Override> or a variant."""
        assert [o for _, o in engine.loaded_prefabs(ROOT)] == [False] * 7
        assert sorted(IMPLANTS) == sorted(chest.REQUIRED_IDS)


class ProtectionTest(unittest.TestCase):
    """Two thirds of the original's protection, computed from the original."""

    def test_the_built_values(self) -> None:
        """The table as built: 0.9 -> 0.93, 0.3 -> 0.53, 0.5 -> 0.67, 0.2 -> 0.47 ..."""
        for identifier in (ARMOR, DESCENDANT):
            got = [m.get("damagemultiplier") for m in IMPLANTS[identifier].iter("damagemodifier")]
            assert got == ["0.93", "0.53", "0.67", "0.47"], (identifier, got)
        got = [m.get("damagemultiplier") for m in IMPLANTS[HARNESS].iter("damagemodifier")]
        assert got == ["0.40", "0.40", "0.50"], got
        assert IMPLANTS[HARNESS].find("Wearable/StatValue").get("value") == "0.60"
        assert chest.shared("damagemultiplier", "0.25") == 0.5
        assert chest.shared("value", "0.9") == 0.6

    def test_a_multiplier_off_the_formula(self) -> None:
        """A changed multiplier names the original's value at two thirds."""
        problems = problems_of(ARMOR, lambda e: modifier(e, 2).set("damagemultiplier", "0.3"))
        assert has(problems, "<damagemodifier> 2 damagemultiplier is 0.3, want 0.53")
        problems = problems_of(HARNESS, lambda e: modifier(e, 3).set("damagemultiplier", "0.25"))
        assert has(problems, "<damagemodifier> 3 damagemultiplier is 0.25, want 0.5")

    def test_the_stat_value_is_scaled(self) -> None:
        """The flow resistance is v * 2/3, not the multiplier formula."""
        problems = problems_of(
            HARNESS, lambda e: e.find("Wearable/StatValue").set("value", "0.93")
        )
        assert has(problems, "<statvalue> 1 value is 0.93, want 0.6")

    def test_a_game_update_moves_the_value(self) -> None:
        """A changed original multiplier or stat is named against the implant."""
        def weaker(items: dict[str, ET.Element]) -> None:
            items["bodyarmor"].findall("Wearable/damagemodifier")[3].set("damagemultiplier", "0.4")

        assert has(problems_of(ARMOR, game=weaker), "damagemultiplier is 0.47, want 0.6")

        def descendant(items: dict[str, ET.Element]) -> None:
            items["bodyarmordescendant"].findall("Wearable/damagemodifier")[0].set(
                "damagemultiplier", "0.6"
            )

        assert has(problems_of(DESCENDANT, game=descendant), "is 0.93, want 0.73")

        def flow(items: dict[str, ET.Element]) -> None:
            items["safetyharness"].find("Wearable/StatValue").set("value", "0.75")

        assert has(problems_of(HARNESS, game=flow), "value is 0.60, want 0.5")

    def test_other_attributes_and_children_are_the_originals(self) -> None:
        """Afflictions, sector, sound and deflection kept; no modifier added or lost."""
        problems = problems_of(ARMOR, lambda e: modifier(e, 2).set("deflectprojectiles", "false"))
        assert has(problems, "<damagemodifier> 2 attributes")
        problems = problems_of(HARNESS, lambda e: modifier(e, 1).set("afflictionidentifiers", "burn"))
        assert has(problems, "<damagemodifier> 1 attributes")
        problems = problems_of(ARMOR, lambda e: e.find("Wearable").remove(modifier(e, 4)))
        assert has(problems, "3 <damagemodifier> vs bodyarmor's 4")

        def skilled(items: dict[str, ET.Element]) -> None:
            ET.SubElement(
                items["safetyharness"].find("Wearable"), "SkillModifier",
                skillidentifier="mechanical", skillvalue="5",
            )

        assert has(problems_of(HARNESS, game=skilled), "0 <skillmodifier> vs safetyharness's 1")


class SlotTest(unittest.TestCase):
    """The health interface slot only, worn, no limb replaced."""

    def test_slots(self) -> None:
        """Adding OuterClothes (it would never equip) or dropping the slot is named."""
        for slots in ("Any,OuterClothes,HealthInterface", "Any,OuterClothes"):
            with self.subTest(slots=slots):
                problems = problems_of(ARMOR, lambda e, s=slots: e.find("Wearable").set("slots", s))
                assert has(problems, "<Wearable> slots are"), problems

    def test_worn_only(self) -> None:
        """No Holdable, no prostheticslimbtypes, one Wearable."""
        holdable = ET.fromstring('<Holdable slots="Any,HealthInterface"/>')
        assert has(problems_of(ARMOR, lambda e: e.append(holdable)), "has a Holdable")
        problems = problems_of(
            ARMOR, lambda e: e.find("Wearable").set("prostheticslimbtypes", "Torso")
        )
        assert has(problems, "sets prostheticslimbtypes")
        problems = problems_of(ARMOR, lambda e: e.append(copy.deepcopy(e.find("Wearable"))))
        assert has(problems, "want one Wearable, found 2")


class LookTest(unittest.TestCase):
    """One small port with a faint glow; blank sprites elsewhere; nothing hidden."""

    def test_the_glow(self) -> None:
        """Range above 0 and under the cap, no shadows, only in the port."""
        light = "Wearable/sprite/LightComponent"
        problems = problems_of(ARMOR, lambda e: e.find(light).set("range", "100"))
        assert has(problems, "glow range 100, want above 0 and at most 16.0")
        problems = problems_of(ARMOR, lambda e: e.find(light).set("castshadows", "true"))
        assert has(problems, 'the glow needs castshadows="false"')

        def second(element: ET.Element) -> None:
            blank = element.findall("Wearable/sprite")[1]
            ET.SubElement(blank, "LightComponent", range="5", castshadows="false")

        assert has(problems_of(HARNESS, second), "want one LightComponent, in the port sprite")

    def test_the_port(self) -> None:
        """One torso port at PORT_RECT, inheriting scale and depth."""
        problems = problems_of(
            ARMOR, lambda e: e.find("Wearable/sprite").set("sourcerect", "4,32,126,183")
        )
        assert has(problems, "is neither the port nor blank")
        assert has(problems, "want one port sprite")
        problems = problems_of(ARMOR, lambda e: e.find("Wearable/sprite").set("inheritscale", "false"))
        assert has(problems, "must inherit the torso's scale and depth")
        problems = problems_of(ARMOR, lambda e: e.find("Wearable/sprite").set("depth", "0.0001"))
        assert has(problems, "the port's depth is 0.0001, want 0.001")

    def test_hides_nothing(self) -> None:
        """No sprite hides a limb or other wearables."""
        for name in ("hidelimb", "hideotherwearables"):
            problems = problems_of(
                HARNESS, lambda e, n=name: e.findall("Wearable/sprite")[2].set(n, "true")
            )
            assert has(problems, "hides a limb or other wearables"), name

    def test_covers_the_originals_limbs(self) -> None:
        """Dropping a blank arm sprite loses that limb's protection, and is named."""
        def one_less(element: ET.Element) -> None:
            wearable = element.find("Wearable")
            wearable.remove(wearable.findall("sprite")[-1])

        assert has(problems_of(HARNESS, one_less), "not every limb the original covers")

    def test_no_ai_target_or_provocative_tag(self) -> None:
        """The glow must not draw monsters."""
        problems = problems_of(ARMOR, lambda e: ET.SubElement(e, "AiTarget", sightrange="3000"))
        assert has(problems, "has an AiTarget")
        problems = problems_of(ARMOR, lambda e: e.set("Tags", "smallitem,prosthetic,provocative"))
        assert has(problems, "tags are ['smallitem', 'prosthetic', 'provocative']")


class RecipeTest(unittest.TestCase):
    """The original plus two alloy, at the original's fabricator; back to the original."""

    def test_recipe(self) -> None:
        """Fabricator, time, skill, ingredients and no requiresrecipe."""
        problems = problems_of(
            DESCENDANT, lambda e: e.find("Fabricate").set("suitablefabricators", "fabricator")
        )
        assert has(problems, "want ['descendantfabricator']")
        problems = problems_of(HARNESS, lambda e: e.find("Fabricate").set("requiresrecipe", "true"))
        assert has(problems, "requiresrecipe is true")
        problems = problems_of(
            HARNESS, lambda e: e.find("Fabricate/RequiredSkill").set("level", "25")
        )
        assert has(problems, "RequiredSkills are [('mechanical', 25.0)], want [('mechanical', 50.0)]")
        problems = problems_of(
            ARMOR, lambda e: e.find("Fabricate/RequiredItem[2]").set("amount", "1")
        )
        assert has(problems, "want [('bodyarmor', 1), ('titaniumaluminiumalloy', 2)]")

        def slower(items: dict[str, ET.Element]) -> None:
            items["bodyarmor"].find("Fabricate").set("requiredtime", "40")

        assert has(problems_of(ARMOR, game=slower), "requiredtime is 30.0, want 40.0")

    def test_deconstruct(self) -> None:
        """One original back, at the original's time."""
        problems = problems_of(
            ARMOR, lambda e: e.find("Deconstruct/Item").set("identifier", "ballisticfiber")
        )
        assert has(problems, "want one Deconstruct giving [('bodyarmor', 1)]")
        problems = problems_of(HARNESS, lambda e: e.find("Deconstruct").set("time", "40"))
        assert has(problems, "Deconstruct time is [40.0], want safetyharness's [20.0]")

    def test_price_store_and_loot(self) -> None:
        """Original plus alloy, sold nowhere, not loot."""
        problems = problems_of(ARMOR, lambda e: e.find("Price").set("baseprice", "480"))
        assert has(problems, "want one Price with baseprice 780")

        def dearer(items: dict[str, ET.Element]) -> None:
            items["titaniumaluminiumalloy"].find("Price").set("baseprice", "200")

        assert has(problems_of(HARNESS, game=dearer), "baseprice 520")
        problems = problems_of(DESCENDANT, lambda e: e.find("Price").set("baseprice", "780"))
        assert has(problems, "want one Price with baseprice 800")
        problems = problems_of(ARMOR, lambda e: e.find("Price").attrib.pop("sold"))
        assert has(problems, 'its Price needs sold="false"')

        def stocked(element: ET.Element) -> None:
            ET.SubElement(element.find("Price"), "Price", storeidentifier="merchantcity")

        assert has(problems_of(ARMOR, stocked), "has a store Price entry")

        def looted(element: ET.Element) -> None:
            ET.SubElement(element, "PreferredContainer", primary="secarmcab", amount="1")

        assert has(problems_of(ARMOR, looted), "so it spawns as loot")


class RootTest(unittest.TestCase):
    """Icon, root attributes and tint."""

    def test_icon_is_the_originals(self) -> None:
        """The original's InventoryIcon, the DLC's path written in full."""
        problems = problems_of(
            DESCENDANT, lambda e: e.find("InventoryIcon").set("sourcerect", "0,0,128,128")
        )
        assert has(problems, "<InventoryIcon> differs from bodyarmordescendant's")

    def test_root(self) -> None:
        """Category, crate and impact sound are the original's (a variant's, merged)."""
        problems = problems_of(DESCENDANT, lambda e: e.set("category", "Medical"))
        assert has(problems, "category is 'Medical', want the original's 'Equipment'")

        def crate(items: dict[str, ET.Element]) -> None:
            items["bodyarmor"].set("cargocontaineridentifier", "crate")

        assert has(problems_of(DESCENDANT, game=crate), "want the original's 'crate'")

    def test_tint(self) -> None:
        """Both colours set and equal, its own, no other item's in the package."""
        problems = problems_of(ARMOR, lambda e: e.set("SpriteColor", "255,255,255,255"))
        assert has(problems, "want both set, equal, not white and no other item's")

        def eyes_tint(element: ET.Element) -> None:
            for key in ("InventoryIconColor", "SpriteColor"):
                element.set(key, "175,230,190,255")

        assert has(problems_of(ARMOR, eyes_tint), "no other item's")

        def harness_tint(element: ET.Element) -> None:
            for key in ("InventoryIconColor", "SpriteColor"):
                element.set(key, chest.TINTS[HARNESS])

        assert has(problems_of(ARMOR, harness_tint), "no other item's")
        problems = problems_of(ARMOR, lambda e: e.set("variantof", "bodyarmor"))
        assert has(problems, "is a variant")

    def test_missing_original(self) -> None:
        """An original gone from the game is named."""
        def gone(items: dict[str, ET.Element]) -> None:
            del items["safetyharness"]

        assert problems_of(HARNESS, game=gone) == [
            f"{HARNESS}: the installed game has no safetyharness to compare with"
        ]


class RegeneratorTest(unittest.TestCase):
    """The Subdermal Regenerator heals at the healdamage gene's weakest tier, burns too."""

    def test_the_built_effect(self) -> None:
        """Every 0.1 s, per tick: damage 0.01, bleeding 0.0025, burn 0.01."""
        got = chest.effect_of(effect(IMPLANTS[REGEN], 1))
        assert got == chest.Effect(
            0.1, True, (),
            (("reduce", "type:damage", 0.01), ("reduce", "type:bleeding", 0.0025),
             ("reduce", "type:burn", 0.01)),
        )

    def test_a_changed_heal_is_named(self) -> None:
        """A heal amount, the burn line or the tick off the gene's is named."""
        problems = medical_problems(
            REGEN, lambda e: effect(e, 1).find("ReduceAffliction").set("amount", "0.02")
        )
        assert has(problems, "StatusEffect 1 is [reduce type:damage 0.02"), problems
        assert has(problems, "want [reduce type:damage 0.01, reduce type:bleeding 0.0025, "
                   "reduce type:burn 0.01] every 0.1 s, per tick")
        problems = medical_problems(
            REGEN, lambda e: effect(e, 1).remove(effect(e, 1).findall("ReduceAffliction")[2])
        )
        assert has(problems, "StatusEffect 1 is [reduce type:damage 0.01, reduce type:bleeding 0.0025]")
        problems = medical_problems(REGEN, lambda e: effect(e, 1).set("interval", "1"))
        assert has(problems, "every 1 s, per tick, want")
        problems = medical_problems(REGEN, lambda e: effect(e, 1).attrib.pop("disabledeltatime"))
        assert has(problems, "every 0.1 s, per second, want")

    def test_a_gene_update_moves_the_heal(self) -> None:
        """The heal and burn rates follow the installed gene's weakest tier."""
        def stronger(found: dict[str, ET.Element]) -> None:
            found["healdamage"].find("Effect/StatusEffect/ReduceAffliction").set("amount", "0.02")

        problems = medical_problems(REGEN, afflictions=stronger)
        assert has(problems, "want [reduce type:damage 0.02, reduce type:bleeding 0.0025, "
                   "reduce type:burn 0.02]"), problems

        def gone(found: dict[str, ET.Element]) -> None:
            del found["healdamage"]

        assert has(medical_problems(REGEN, afflictions=gone), "no healdamage tier at strength 0")

    def test_effect_kind(self) -> None:
        """OnWearing on the wearer only, no other attribute."""
        problems = medical_problems(REGEN, lambda e: effect(e, 1).set("type", "OnUse"))
        assert has(problems, "StatusEffect 1 is ('onuse', 'character'), want ('onwearing', 'character')")
        problems = medical_problems(REGEN, lambda e: effect(e, 1).set("duration", "5"))
        assert has(problems, "StatusEffect 1 sets ['duration']")


class ImmunoTest(unittest.TestCase):
    """The Subdermal Immuno-Enhancer: husk resistance, infection, alcohol sensitivity."""

    def test_the_built_effects(self) -> None:
        """Resistance 600 every second; infection 1.25/s; drunkweakness 2/s below 10."""
        got = [chest.effect_of(e) for e in IMPLANTS[IMMUNO].findall("Wearable/StatusEffect")]
        assert got == [
            chest.Effect(1.0, True, (), (("add", "huskinfectionresistance", 600.0),)),
            chest.Effect(None, False, (), (("reduce", "infection", 1.25),)),
            chest.Effect(None, False, (("drunkweakness", "lt 10"),),
                         (("add", "drunkweakness", 2.0),)),
        ]

    def test_a_changed_effect_is_named(self) -> None:
        """The top-up, the infection rate and the alcohol hold are each pinned."""
        problems = medical_problems(
            IMMUNO, lambda e: effect(e, 1).find("Affliction").set("amount", "300")
        )
        assert has(problems, "StatusEffect 1 is [add huskinfectionresistance 300]"), problems
        problems = medical_problems(
            IMMUNO, lambda e: effect(e, 2).find("ReduceAffliction").set("amount", "0.75")
        )
        assert has(problems, "StatusEffect 2 is [reduce infection 0.75]"), problems
        problems = medical_problems(
            IMMUNO, lambda e: effect(e, 3).find("Conditional").set("drunkweakness", "lt 20")
        )
        assert has(problems, "while drunkweakness lt 20, want"), problems
        problems = medical_problems(
            IMMUNO, lambda e: effect(e, 3).remove(effect(e, 3).find("Conditional"))
        )
        assert has(problems, "StatusEffect 3 is [add drunkweakness 2] every frame, per second, want")

    def test_an_interval_with_the_games_f_suffix_is_named(self) -> None:
        """interval="30f" is 30 s to the game (it drops one trailing f), not every frame."""
        assert engine.parse_float("30f") == 30.0
        assert engine.parse_float("30F") is None
        problems = medical_problems(IMMUNO, lambda e: effect(e, 2).set("interval", "30f"))
        assert has(problems, "StatusEffect 2 is [reduce infection 1.25] every 30 s, per second, want"), problems

    def test_it_does_not_reduce_husk_infection(self) -> None:
        """A huskinfection reduction is not the Immuno-Enhancer's."""
        def purge(element: ET.Element) -> None:
            ET.SubElement(effect(element, 2), "ReduceAffliction", identifier="huskinfection", amount="1")

        problems = medical_problems(IMMUNO, purge)
        assert has(problems, "StatusEffect 2 is [reduce infection 1.25, reduce huskinfection 1]")

    def test_game_updates_move_the_values(self) -> None:
        """The antibiotics' rate and the resistance's maximum come from the game."""
        def weaker(items: dict[str, ET.Element]) -> None:
            items["antibiotics"].findall(".//ReduceAffliction")[0].set("amount", "1.5")

        assert has(medical_problems(IMMUNO, game=weaker), "want [reduce infection 1.5]")

        def none(items: dict[str, ET.Element]) -> None:
            del items["antibiotics"]

        assert has(medical_problems(IMMUNO, game=none), "the installed antibiotics reduce no infection")

        def higher(found: dict[str, ET.Element]) -> None:
            found["huskinfectionresistance"].set("maxstrength", "900")

        problems = medical_problems(IMMUNO, afflictions=higher)
        assert has(problems, "want [add huskinfectionresistance 900]"), problems

        def faster(found: dict[str, ET.Element]) -> None:
            found["drunkweakness"].find("Effect").set("strengthchange", "-2")

        assert has(medical_problems(IMMUNO, afflictions=faster), "DRUNK_RATE 2 must beat it")


class InfuserTest(unittest.TestCase):
    """The Tracheal Calyxanide Infuser: Husk Symbiosis' purge, worn at the throat."""

    def test_the_built_effects(self) -> None:
        """Resistance 600 every second; huskinfection 1000 per second."""
        got = [chest.effect_of(e) for e in IMPLANTS[INFUSER].findall("Wearable/StatusEffect")]
        assert got == [
            chest.Effect(1.0, True, (), (("add", "huskinfectionresistance", 600.0),)),
            chest.Effect(None, False, (), (("reduce", "huskinfection", 1000.0),)),
        ]

    def test_the_purge_is_the_symbiosis(self) -> None:
        """The purge is Husk Symbiosis' OnActive one, by identifier."""
        problems = medical_problems(
            INFUSER, lambda e: effect(e, 2).find("ReduceAffliction").set("amount", "100")
        )
        assert has(problems, "StatusEffect 2 is [reduce huskinfection 100]"), problems

        def stronger(found: dict[str, ET.Element]) -> None:
            found["husksymbiosis"].find(".//ReduceAffliction").set("amount", "2000")

        assert has(medical_problems(INFUSER, afflictions=stronger), "want [reduce huskinfection 2000]")

        def by_type(element: ET.Element) -> None:
            reduce = effect(element, 2).find("ReduceAffliction")
            del reduce.attrib["identifier"]
            reduce.set("type", "alieninfection")

        problems = medical_problems(INFUSER, by_type)
        assert has(problems, "reduces type:alieninfection, which reaches Husk Symbiosis"), problems

    def test_no_infection_or_alcohol(self) -> None:
        """The Immuno-Enhancer's other effects are not the Infuser's."""
        extra = ET.fromstring(
            '<StatusEffect type="OnWearing" target="Character">'
            '<ReduceAffliction identifier="infection" amount="1.25" /></StatusEffect>'
        )
        problems = medical_problems(INFUSER, lambda e: e.find("Wearable").insert(2, extra))
        assert has(problems, "want 2 StatusEffects, found 3")

    def test_the_throat_port(self) -> None:
        """One port on the head, at the torso port's size."""
        port = "Wearable/sprite"
        problems = medical_problems(INFUSER, lambda e: e.find(port).attrib.pop("ignorelimbscale"))
        assert has(problems, 'the head port needs ignorelimbscale="true"')
        problems = medical_problems(INFUSER, lambda e: e.find(port).set("limb", "Torso"))
        assert has(problems, f"want one port sprite ({chest.PORT_RECT}) on the head")
        problems = medical_problems(INFUSER, lambda e: e.find(port).set("hidelimb", "true"))
        assert has(problems, "hides a limb or other wearables")

    def test_recipe_from_the_immuno_enhancer(self) -> None:
        """Made from the mod's Immuno-Enhancer; priced from it."""
        problems = medical_problems(
            INFUSER, lambda e: e.find("Fabricate/RequiredItem").set("identifier", "antibiotics")
        )
        assert has(problems, "want [('chestimplant_immunoenhancer', 1), ('calyxanide', 2)")

        def dearer(items: dict[str, ET.Element]) -> None:
            items[IMMUNO].find("Price").set("baseprice", "400")

        assert has(medical_problems(INFUSER, game=dearer), "want one Price with baseprice 1500")


class WeaveTest(unittest.TestCase):
    """The Subdermal Panacea Weave: the Infuser and the Immuno-Enhancer in one."""

    def test_the_built_effects(self) -> None:
        """The Infuser's two effects, then the Immuno-Enhancer's infection and alcohol."""
        got = [chest.effect_of(e) for e in IMPLANTS[WEAVE].findall("Wearable/StatusEffect")]
        assert got == [
            chest.Effect(1.0, True, (), (("add", "huskinfectionresistance", 600.0),)),
            chest.Effect(None, False, (), (("reduce", "huskinfection", 1000.0),)),
            chest.Effect(None, False, (), (("reduce", "infection", 1.25),)),
            chest.Effect(None, False, (("drunkweakness", "lt 10"),),
                         (("add", "drunkweakness", 2.0),)),
        ]

    def test_wanted_is_the_union(self) -> None:
        """Wanted: the Infuser's effects, then the Immuno-Enhancer's but its top-up."""
        index = engine.GameIndex(items=stand_ins())
        found = ailments()
        infuser, _ = chest.wanted_effects(INFUSER, found, index)
        immuno, _ = chest.wanted_effects(IMMUNO, found, index)
        weave, problems = chest.wanted_effects(WEAVE, found, index)
        assert problems == []
        assert immuno[0] == infuser[0]
        assert weave == [*infuser, *immuno[1:]]

    def test_game_updates_move_the_values(self) -> None:
        """The purge, the antibiotics' rate and the resistance follow the installed game."""
        def stronger(found: dict[str, ET.Element]) -> None:
            found["husksymbiosis"].find(".//ReduceAffliction").set("amount", "2000")

        assert has(medical_problems(WEAVE, afflictions=stronger), "want [reduce huskinfection 2000]")

        def weaker(items: dict[str, ET.Element]) -> None:
            items["antibiotics"].findall(".//ReduceAffliction")[0].set("amount", "1.5")

        assert has(medical_problems(WEAVE, game=weaker), "want [reduce infection 1.5]")

        def higher(found: dict[str, ET.Element]) -> None:
            found["huskinfectionresistance"].set("maxstrength", "900")

        problems = medical_problems(WEAVE, afflictions=higher)
        assert has(problems, "want [add huskinfectionresistance 900]"), problems

        def gone(found: dict[str, ET.Element]) -> None:
            del found["huskinfectionresistance"]

        problems = medical_problems(WEAVE, afflictions=gone)
        wanted = [p for p in problems if "has no huskinfectionresistance maxstrength" in p]
        assert len(wanted) == 1, problems

    def test_a_changed_effect_is_named(self) -> None:
        """The purge, the infection rate and the alcohol hold are each pinned."""
        problems = medical_problems(WEAVE, lambda e: effect(e, 2).remove(
            effect(e, 2).find("ReduceAffliction")
        ))
        assert has(problems, "StatusEffect 2 is [] every frame, per second, want"), problems
        problems = medical_problems(
            WEAVE, lambda e: effect(e, 3).find("ReduceAffliction").set("amount", "0.75")
        )
        assert has(problems, "StatusEffect 3 is [reduce infection 0.75]"), problems
        problems = medical_problems(
            WEAVE, lambda e: effect(e, 4).remove(effect(e, 4).find("Conditional"))
        )
        assert has(problems, "StatusEffect 4 is [add drunkweakness 2] every frame, per second, want")

    def test_the_top_up_once(self) -> None:
        """A second resistance top-up is one StatusEffect too many."""
        problems = medical_problems(
            WEAVE, lambda e: e.find("Wearable").insert(1, copy.deepcopy(effect(e, 1)))
        )
        assert has(problems, "want 4 StatusEffects, found 5"), problems

    def test_husk_symbiosis_untouched(self) -> None:
        """The purge names huskinfection, never the alieninfection type."""
        def by_type(element: ET.Element) -> None:
            reduce = effect(element, 2).find("ReduceAffliction")
            del reduce.attrib["identifier"]
            reduce.set("type", "alieninfection")

        problems = medical_problems(WEAVE, by_type)
        assert has(problems, "reduces type:alieninfection, which reaches Husk Symbiosis"), problems

    def test_the_throat_port(self) -> None:
        """One port on the head, at the torso port's size."""
        port = "Wearable/sprite"
        problems = medical_problems(WEAVE, lambda e: e.find(port).attrib.pop("ignorelimbscale"))
        assert has(problems, 'the head port needs ignorelimbscale="true"')
        problems = medical_problems(WEAVE, lambda e: e.find(port).set("limb", "Torso"))
        assert has(problems, f"want one port sprite ({chest.PORT_RECT}) on the head")

    def test_recipe_price_and_icon(self) -> None:
        """Made from the Infuser, two antibiotics and an alien power cell; priced from them."""
        problems = medical_problems(
            WEAVE, lambda e: e.find("Fabricate/RequiredItem[3]").set("identifier", "batterycell")
        )
        assert has(problems, "want [('throatimplant_calyxanide', 1), ('antibiotics', 2), "
                   "('alienpowercell', 1)]"), problems
        problems = medical_problems(WEAVE, lambda e: e.find("Price").set("baseprice", "1450"))
        assert has(problems, "want one Price with baseprice 1790"), problems

        def dearer(items: dict[str, ET.Element]) -> None:
            items[INFUSER].find("Price").set("baseprice", "1500")

        assert has(medical_problems(WEAVE, game=dearer), "want one Price with baseprice 1840")

        def cell(items: dict[str, ET.Element]) -> None:
            items["alienpowercell"].find("Price").set("baseprice", "300")

        assert has(medical_problems(WEAVE, game=cell), "want one Price with baseprice 1870")
        problems = medical_problems(
            WEAVE, lambda e: e.find("InventoryIcon").set("sourcerect", "897,449,63,63")
        )
        assert has(problems, "<InventoryIcon> differs from antibleeding3's"), problems


class MedicalRulesTest(unittest.TestCase):
    """Rules every medical implant shares: harm, slots, recipe, price, icon, root, tint."""

    def test_no_organ_damage_or_unknown_affliction(self) -> None:
        """No organdamage; every affliction named is installed."""
        def harm(element: ET.Element) -> None:
            ET.SubElement(effect(element, 1), "Affliction", identifier="organdamage", amount="1")

        assert has(medical_problems(REGEN, harm), "adds organdamage; no implant does lasting")
        problems = medical_problems(
            IMMUNO, lambda e: effect(e, 2).find("ReduceAffliction").set("identifier", "infections")
        )
        assert has(problems, "names affliction infections, which the installed game lacks")

        def symbiosis(element: ET.Element) -> None:
            ET.SubElement(effect(element, 1), "ReduceAffliction", identifier="husksymbiosis", amount="1")

        assert has(medical_problems(IMMUNO, symbiosis), "reduces husksymbiosis, which reaches Husk")

    def test_wearable_holds_only_effects_and_port(self) -> None:
        """No armor modifier, one Wearable, the health interface slot only, worn only."""
        def armored(element: ET.Element) -> None:
            ET.SubElement(element.find("Wearable"), "damagemodifier", damagemultiplier="0.5")

        assert has(medical_problems(REGEN, armored), "the Wearable has ['damagemodifier']")
        problems = medical_problems(
            IMMUNO, lambda e: e.find("Wearable").set("slots", "Any,OuterClothes")
        )
        assert has(problems, "<Wearable> slots are ['any', 'outerclothes']")
        holdable = ET.fromstring('<Holdable slots="Any,HealthInterface"/>')
        assert has(medical_problems(REGEN, lambda e: e.append(holdable)), "has a Holdable")
        problems = medical_problems(
            REGEN, lambda e: e.find("Wearable/sprite/LightComponent").set("range", "100")
        )
        assert has(problems, "glow range 100")

    def test_recipe_deconstruct_and_price(self) -> None:
        """Each MedicalSpec's recipe and output; the ingredients' prices summed."""
        problems = medical_problems(
            REGEN, lambda e: e.find("Fabricate/RequiredItem[4]").set("amount", "1")
        )
        assert has(problems, "('stabilozine', 1)], want [('titaniumaluminiumalloy', 2)")
        problems = medical_problems(
            IMMUNO, lambda e: e.find("Fabricate/RequiredSkill").set("level", "50")
        )
        assert has(problems, "RequiredSkills are [('medical', 50.0)], want [('medical', 40.0)]")
        problems = medical_problems(INFUSER, lambda e: e.find("Fabricate").set("requiredtime", "20"))
        assert has(problems, "requiredtime is 20.0, want 30.0")
        problems = medical_problems(
            REGEN, lambda e: e.find("Fabricate").set("suitablefabricators", "fabricator")
        )
        assert has(problems, "want ['medicalfabricator']")
        problems = medical_problems(
            REGEN, lambda e: e.find("Deconstruct/Item").set("amount", "1")
        )
        assert has(problems, "want one Deconstruct giving [('titaniumaluminiumalloy', 2), ('fpgacircuit', 1)]")
        problems = medical_problems(IMMUNO, lambda e: e.find("Deconstruct").set("time", "20"))
        assert has(problems, "Deconstruct time is [20.0], want [40.0]")
        problems = medical_problems(REGEN, lambda e: e.find("Price").set("baseprice", "600"))
        assert has(problems, "want one Price with baseprice 560")

        def cheaper(items: dict[str, ET.Element]) -> None:
            items["antibleeding2"].find("Price").set("baseprice", "40")

        assert has(medical_problems(REGEN, game=cheaper), "want one Price with baseprice 540")

        def stocked(element: ET.Element) -> None:
            ET.SubElement(element.find("Price"), "Price", storeidentifier="merchantmedical")

        assert has(medical_problems(IMMUNO, stocked), "has a store Price entry")

    def test_icon_root_and_tint(self) -> None:
        """The main medicine's icon, a medical category, its own tint."""
        problems = medical_problems(
            INFUSER, lambda e: e.find("InventoryIcon").set("sourcerect", "576,704,64,64")
        )
        assert has(problems, "<InventoryIcon> differs from calyxanide's")
        problems = medical_problems(REGEN, lambda e: e.set("category", "Equipment"))
        assert has(problems, "category is 'Equipment', want the original's 'Equipment,Medical'")
        problems = medical_problems(IMMUNO, lambda e: e.set("Tags", "smallitem,prosthetic,medical"))
        assert has(problems, "tags are ['smallitem', 'prosthetic', 'medical']")

        def armor_tint(element: ET.Element) -> None:
            for key in ("InventoryIconColor", "SpriteColor"):
                element.set(key, chest.TINTS[ARMOR])

        assert has(medical_problems(REGEN, armor_tint), "no other item's")

    def test_every_tint_in_the_package_is_its_own(self) -> None:
        """No two items of the package, eyes and implants alike, share a tint."""
        tints = [*chest.TINTS.values(), *chest.PACKAGE_TINTS.values()]
        assert len(tints) == len(set(tints)), tints

    def test_load_afflictions(self) -> None:
        """The files Vanilla.xml registers are read, <Override> children included."""
        with tempfile.TemporaryDirectory() as tmp:
            game = Path(tmp)
            packages = game / "Content" / "ContentPackages"
            packages.mkdir(parents=True)
            (packages / "Vanilla.xml").write_text(
                '<contentpackage><Afflictions file="Content/A.xml"/>'
                '<Afflictions file="Content/B.xml"/><Afflictions file="Content/C.xml"/>'
                "</contentpackage>",
                encoding="utf-8",
            )
            (game / "Content" / "A.xml").write_text(
                '<Afflictions><Affliction identifier="One"/></Afflictions>', encoding="utf-8"
            )
            (game / "Content" / "B.xml").write_text(
                '<Afflictions><Override><Infection identifier="two"/></Override></Afflictions>',
                encoding="utf-8",
            )
            found, problems = chest.load_afflictions(game)
        assert sorted(found) == ["one", "two"]
        assert len(problems) == 1 and "C.xml: cannot read the installed afflictions" in problems[0]

    def test_an_uncompared_child_is_named(self) -> None:
        """A StatusEffect child the comparison does not read (a RequiredItem) is named."""
        problems = medical_problems(
            IMMUNO,
            lambda e: ET.SubElement(effect(e, 2), "RequiredItem", {"items": "antibiotics"}),
        )
        assert has(problems, "StatusEffect 2 has <RequiredItem>"), problems

    def test_an_uncompared_entry_attribute_is_named(self) -> None:
        """An Affliction or ReduceAffliction attribute entry_of does not read is named."""
        problems = medical_problems(
            IMMUNO, lambda e: effect(e, 1).find("Affliction").set("probability", "0")
        )
        assert has(problems, "StatusEffect 1 <Affliction> sets ['probability']"), problems
        problems = medical_problems(
            REGEN, lambda e: effect(e, 1).find("ReduceAffliction").set("probability", "0")
        )
        assert has(problems, "StatusEffect 1 <ReduceAffliction> sets ['probability']"), problems


UNLOCK = (
    '<TechnologyRecipeUnlock overrideidentifier="prostheticsplus_regenerator" '
    'technologyprefab="sterilefacilities" unlockitemidentifiers="chestimplant_regenerator" />'
)
UNLOCK_ENTRY = '<TechnologyRecipeUnlock file="%ModDir%/Research/recipeunlocks.xml" />'
# The DLC's research as the gate checks read it: a technology and one of its unlocks.
DLC_UNLOCKS = {"combatimplants_homeandharbor": "combatimplants"}


def unlock_problems(
    unlocks: str = UNLOCK,
    entries: str = UNLOCK_ENTRY,
    change: Callable[[ET.Element], object] = lambda _: None,
) -> list[str]:
    """Return check_unlocks' problems for a mod folder with these recipe unlocks.

    Args:
        unlocks: The TechnologyRecipeUnlock elements of Research/recipeunlocks.xml.
        entries: The filelist's content entries.
        change: Breaks the copy of the Regenerator the mod defines.
    """
    regenerator = copy.deepcopy(IMPLANTS[REGEN])
    change(regenerator)
    defined = {REGEN: ("Items/chest.xml", regenerator, False)}
    index = engine.GameIndex(
        items=stand_ins(), technologies={"sterilefacilities"}, recipe_unlocks=dict(DLC_UNLOCKS)
    )
    with tempfile.TemporaryDirectory() as tmp:
        mod = Path(tmp)
        (mod / "Research").mkdir()
        (mod / "Research" / "recipeunlocks.xml").write_text(
            f"<TechnologyRecipeUnlocks>{unlocks}</TechnologyRecipeUnlocks>", encoding="utf-8"
        )
        (mod / "filelist.xml").write_text(
            f'<contentpackage name="P">{entries}</contentpackage>', encoding="utf-8"
        )
        return list(chest.check_unlocks(defined, mod, mod, index))


class GateTest(unittest.TestCase):
    """The Subdermal Regenerator's research gate, its recipe unlock and its store entry."""

    def test_the_gate(self) -> None:
        """The Regenerator needs requiresrecipe; the other medical implants refuse it."""
        problems = medical_problems(
            REGEN, lambda e: e.find("Fabricate").attrib.pop("requiresrecipe")
        )
        assert has(problems, 'needs requiresrecipe="true"'), problems
        for identifier in (IMMUNO, INFUSER, WEAVE):
            with self.subTest(identifier=identifier):
                problems = medical_problems(
                    identifier, lambda e: e.find("Fabricate").set("requiresrecipe", "true")
                )
                assert has(problems, "requiresrecipe is true; nothing unlocks"), problems

    def test_the_store_entry(self) -> None:
        """Sold at the Descendant medical store only, with its reputation, never unsold."""
        def store(element: ET.Element) -> ET.Element:
            return element.find("Price/Price")

        cases = (
            (lambda e: e.find("Price").attrib.pop("requiredfaction"), "requiredfaction"),
            (lambda e: store(e).set("storeidentifier", "merchantmedical"),
             "store Price entries are ['merchantmedical']"),
            (lambda e: ET.SubElement(e.find("Price"), "Price", storeidentifier="merchantoutpost"),
             "want only ['merchantmedicaldescendants']"),
            (lambda e: e.find("Price").remove(store(e)), "store Price entries are []"),
            (lambda e: store(e).set("minavailable", "2"), "minavailable is 2, want 1"),
            (lambda e: store(e).find("Reputation").set("min", "40"),
             "Reputation is [('descendants', 40.0)]"),
            (lambda e: store(e).remove(store(e).find("Reputation")), "Reputation is []"),
            (lambda e: e.find("Price").set("sold", "false"), 'a Price sets sold="false"'),
            (lambda e: store(e).set("sold", "false"), 'a Price sets sold="false"'),
        )
        for number, (change, message) in enumerate(cases):
            with self.subTest(number=number):
                assert has(medical_problems(REGEN, change), message), message
        stocked = medical_problems(
            IMMUNO,
            lambda e: ET.SubElement(e.find("Price"), "Price", storeidentifier=chest.STORE),
        )
        assert has(stocked, "has a store Price entry"), stocked

    def test_the_unlock_file(self) -> None:
        """One unlock with an id of its own, for an installed technology, unlocks it."""
        assert unlock_problems() == []
        reused = UNLOCK.replace("prostheticsplus_regenerator", "combatimplants_homeandharbor")
        assert has(unlock_problems(reused), "reuses the installed unlock id"), reused
        assert has(unlock_problems(reused), "no registered TechnologyRecipeUnlock")
        other = UNLOCK.replace('"sterilefacilities"', '"medicalfacilities"')
        problems = unlock_problems(other)
        assert has(problems, "technology 'medicalfacilities' is not one the installed game")
        assert has(problems, "want 'sterilefacilities'")
        missing = UNLOCK.replace("chestimplant_regenerator", "chestimplant_immunoenhancer")
        problems = unlock_problems(missing)
        assert has(problems, "does not unlock ['chestimplant_regenerator']"), problems
        assert has(problems, "which is no item of the game or mod"), problems
        assert has(unlock_problems(UNLOCK + UNLOCK), "defines this unlock id twice")
        assert has(unlock_problems(entries=""), "no registered TechnologyRecipeUnlock")
        assert has(
            unlock_problems(UNLOCK.replace(' overrideidentifier="prostheticsplus_regenerator"', "")),
            "needs an overrideidentifier of its own",
        )
        ungated = unlock_problems(change=lambda e: e.find("Fabricate").attrib.pop("requiresrecipe"))
        assert has(ungated, "has no requiresrecipe, so it needs no unlock"), ungated
        broken = unlock_problems(entries='<TechnologyRecipeUnlock file="%ModDir%/Research/none.xml" />')
        assert has(broken, "cannot read the recipe unlocks"), broken

    def test_the_index_reads_research(self) -> None:
        """build_game_index reads the technologies and unlocks the filelists register."""
        with tempfile.TemporaryDirectory() as tmp:
            game = Path(tmp)
            packages = game / "Content" / "ContentPackages"
            packages.mkdir(parents=True)
            (packages / "Vanilla.xml").write_text("<contentpackage />", encoding="utf-8")
            dlc = game / "DLC" / "D"
            (dlc / "R").mkdir(parents=True)
            (dlc / "filelist.xml").write_text(
                '<contentpackage name="D"><Technology file="%ModDir%/R/t.xml"/>'
                '<TechnologyRecipeUnlock file="%ModDir%/R/u.xml"/>'
                '<TechnologyRecipeUnlock file="%ModDir%/R/gone.xml"/></contentpackage>',
                encoding="utf-8",
            )
            (dlc / "R" / "t.xml").write_text(
                '<Technologies><Technology identifier="SterileFacilities"/>'
                '<Override><Technology identifier="other"/></Override></Technologies>',
                encoding="utf-8",
            )
            (dlc / "R" / "u.xml").write_text(
                '<TechnologyRecipeUnlocks><TechnologyRecipeUnlock overrideidentifier="A" '
                'technologyprefab="SterileFacilities"/></TechnologyRecipeUnlocks>',
                encoding="utf-8",
            )
            index = engine.build_game_index(game)
        assert index.technologies == {"sterilefacilities", "other"}
        assert index.recipe_unlocks == {"a": "sterilefacilities"}
        assert any("gone.xml" in str(path) for path, _ in index.unreadable)


TAG_PLAYER = (
    '<TagAction criteria="player" team="Team1" tag="ppplayer" '
    'IgnoreIncapacitatedCharacters="false" />'
)
EVENT = (
    '<ScriptedEvent identifier="prostheticsplus_regeneratorresearch" commonness="0">'
    f"{TAG_PLAYER}"
    '<CheckTechnologyAction TechnologyIdentifier="sterilefacilities"><Success>'
    '<StatusEffectAction targettag="ppplayer">'
    '<StatusEffect target="Character" unlockrecipe="chestimplant_regenerator" />'
    "</StatusEffectAction></Success></CheckTechnologyAction></ScriptedEvent>"
)
EVENT_ENTRY = '<RandomEvents file="%ModDir%/Events/regeneratorresearch.xml" />'


def event_problems(events: str = EVENT, entries: str = EVENT_ENTRY) -> list[str]:
    """Return check_event's problems for a mod folder with these event prefabs.

    Args:
        events: The children of ``<EventPrefabs>`` in Events/regeneratorresearch.xml.
        entries: The filelist's content entries.
    """
    defined = {REGEN: ("Items/chest.xml", copy.deepcopy(IMPLANTS[REGEN]), False)}
    index = engine.GameIndex(items=stand_ins(), technologies={"sterilefacilities"})
    with tempfile.TemporaryDirectory() as tmp:
        mod = Path(tmp)
        (mod / "Events").mkdir()
        (mod / "Events" / "regeneratorresearch.xml").write_text(
            f"<Randomevents><EventPrefabs>{events}</EventPrefabs></Randomevents>",
            encoding="utf-8",
        )
        (mod / "filelist.xml").write_text(
            f'<contentpackage name="P">{entries}</contentpackage>', encoding="utf-8"
        )
        return list(chest.check_event(defined, mod, mod, index))


def lua_problems(source: str) -> list[str]:
    """Return check_lua's problems for a mod folder with one Lua file."""
    with tempfile.TemporaryDirectory() as tmp:
        mod = Path(tmp)
        (mod / "Lua" / "Autorun").mkdir(parents=True)
        (mod / "Lua" / "Autorun" / "step.lua").write_text(source, encoding="utf-8")
        return list(chest.check_lua(mod))


class ResearchEventTest(unittest.TestCase):
    """The event Lua/research.lua starts, and no DLC type in the mod's Lua."""

    def test_the_event_id(self) -> None:
        """The event is registered once under its id, with commonness 0."""
        assert event_problems() == []
        renamed = EVENT.replace("prostheticsplus_regeneratorresearch", "other")
        assert has(event_problems(renamed), "no registered RandomEvents file defines"), renamed
        assert has(event_problems(entries=""), "no registered RandomEvents file defines")
        assert has(event_problems(EVENT + EVENT), "is defined 2 times")
        common = event_problems(EVENT.replace('commonness="0"', 'commonness="1"'))
        assert has(common, "commonness is 1, want 0"), common
        assert has(event_problems(EVENT.replace(' commonness="0"', "")), "commonness is None")
        broken = event_problems(entries='<RandomEvents file="%ModDir%/Events/none.xml" />')
        assert has(broken, "cannot read the events"), broken

    def test_the_technology(self) -> None:
        """It asks for the gate's technology, which the installed game has."""
        other = event_problems(EVENT.replace('"sterilefacilities"', '"medicalfacilities"'))
        want = "technologies are ['medicalfacilities'], want ['sterilefacilities']"
        assert has(other, want), other
        assert has(other, "technology 'medicalfacilities' is not one the installed game"), other

    def test_the_recipe(self) -> None:
        """It unlocks the gated recipe the package defines, in the Success only."""
        other = event_problems(EVENT.replace(REGEN, IMMUNO))
        assert has(other, "want the gated ['chestimplant_regenerator']"), other
        assert has(other, "which the package does not define"), other
        outside = EVENT.replace(
            "<CheckTechnologyAction",
            '<StatusEffectAction targettag="ppplayer"><StatusEffect target="Character" '
            'unlockrecipe="chestimplant_regenerator" /></StatusEffectAction>'
            "<CheckTechnologyAction",
        )
        problems = event_problems(outside)
        assert has(problems, "outside its CheckTechnologyAction's Success"), problems

    def test_the_tags_match(self) -> None:
        """The effect targets the tag the event's TagAction sets."""
        moved = event_problems(EVENT.replace('targettag="ppplayer"', 'targettag="others"'))
        assert has(moved, "targets 'others', which no TagAction of the event sets"), moved
        twice = event_problems(EVENT.replace("<Check", TAG_PLAYER + "<Check"))
        assert has(twice, "has 2 TagActions, want one"), twice
        late = event_problems(
            EVENT.replace(TAG_PLAYER, "").replace("</ScriptedEvent>", TAG_PLAYER + "</ScriptedEvent>")
        )
        assert has(late, "want the TagAction and then the CheckTechnologyAction"), late

    def test_the_tag_waits_for_a_team1_player(self) -> None:
        """Criteria player (a predicate that waits), team Team1, downed counted, no give-up."""
        crew = event_problems(EVENT.replace('criteria="player"', 'criteria="crew"'))
        assert has(crew, "TagAction criteria is 'crew', want 'player'"), crew
        team = event_problems(EVENT.replace('team="Team1"', 'team="Any"'))
        assert has(team, "TagAction team is 'any', want 'Team1'"), team
        assert has(event_problems(EVENT.replace(' team="Team1"', "")), "team is '', want 'Team1'")
        downed = event_problems(EVENT.replace('Characters="false"', 'Characters="true"'))
        assert has(downed, "IgnoreIncapacitatedCharacters is 'true', want 'false'"), downed
        gives_up = event_problems(
            EVENT.replace('criteria="player"', 'criteria="player" ContinueIfNoTargetsFound="true"')
        )
        assert has(gives_up, 'sets ContinueIfNoTargetsFound="true"'), gives_up
        waits = EVENT.replace('criteria="player"', 'criteria="player" ContinueIfNoTargetsFound="false"')
        assert event_problems(waits) == []

    def test_no_dlc_type_in_lua(self) -> None:
        """Code naming HomeAndHarbor is named with its line; comments are not."""
        code = 'local a = 1\nLuaUserData.RegisterType("HomeAndHarbor.ResearchManager")\n'
        assert lua_problems(code) == [
            "Lua/Autorun/step.lua:2: names HomeAndHarbor in code; the LuaCs sandbox "
            "refuses every HomeAndHarbor type"
        ]
        comments = (
            "-- HomeAndHarbor in a line comment\n--[[ HomeAndHarbor\nin a long comment ]]\n"
            "--[==[ HomeAndHarbor ]==] local b = HomeAndHarbor\n"
        )
        assert lua_problems(comments) == [
            "Lua/Autorun/step.lua:4: names HomeAndHarbor in code; the LuaCs sandbox "
            "refuses every HomeAndHarbor type"
        ]
        assert list(chest.check_lua(PACKAGE)) == []


class PackageTest(unittest.TestCase):
    """The texts and the filelist of the real package."""

    def test_texts(self) -> None:
        """Each implant has a name and a description that states the slot rule and share."""
        texts = engine.parse_xml(PACKAGE / "Texts" / "English.xml")
        for identifier in chest.IMPLANTS:
            with self.subTest(identifier=identifier):
                name = texts.find(f"entityname.{identifier}")
                description = texts.find(f"entitydescription.{identifier}")
                assert name is not None and (name.text or "").strip()
                text = (description.text or "") if description is not None else ""
                for phrase in ("health interface slot", "eye prosthetic", "gene splicer", "two thirds"):
                    assert phrase in text, (identifier, phrase)

    def test_medical_texts(self) -> None:
        """Each medical implant's name, slot rule and effect are in its description."""
        texts = engine.parse_xml(PACKAGE / "Texts" / "English.xml")
        names = {
            REGEN: ("Subdermal Regenerator", ("heals", "bleeding", "burns", "Sterile Facilities")),
            IMMUNO: (
                "Subdermal Immuno-Enhancer",
                ("broad-spectrum antibiotics", "infected wounds", "husk", "alcohol"),
            ),
            INFUSER: ("Tracheal Calyxanide Infuser", ("throat", "Calyxanide", "husk")),
            WEAVE: (
                "Subdermal Panacea Weave",
                ("throat and chest", "husk infection", "infected wounds", "alcohol",
                 "does not affect Husk Symbiosis"),
            ),
        }
        for identifier, (name, phrases) in names.items():
            with self.subTest(identifier=identifier):
                assert (texts.findtext(f"entityname.{identifier}") or "") == name
                text = texts.findtext(f"entitydescription.{identifier}") or ""
                for phrase in (
                    "health interface slot", "eye prosthetic", "gene splicer", *phrases
                ):
                    assert phrase in text, (identifier, phrase)

    def test_filelist(self) -> None:
        """chest.xml, the unlock and the event are registered, the Workshop id is unchanged,
        the version is 1.0.6."""
        filelist = engine.parse_xml(PACKAGE / "filelist.xml")
        assert filelist.get("steamworkshopid") == WORKSHOP_ID
        assert filelist.get("modversion") == "1.0.6"
        files = [(e.tag, e.get("file")) for e in filelist]
        for entry in (
            ("Item", "%ModDir%/Items/chest.xml"),
            ("TechnologyRecipeUnlock", "%ModDir%/Research/recipeunlocks.xml"),
            ("RandomEvents", "%ModDir%/Events/regeneratorresearch.xml"),
        ):
            assert entry in files, entry
            assert entry in check_xml.REGISTERED_FILES, entry


@unittest.skipUnless((GAME_DIR / "Content").is_dir(), "Barotrauma is not installed")
class InstalledGameTest(unittest.TestCase):
    """The real implants against the installed game and DLC."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.index = check_xml.build_game_index(GAME_DIR)

    def test_clean(self) -> None:
        """All seven pass against the installed originals, medicines and afflictions."""
        defined = {
            i: ("Items/chest.xml", copy.deepcopy(e), False) for i, e in IMPLANTS.items()
        }
        assert list(chest.check_part(defined, GAME_DIR, PACKAGE, self.index, set())) == []
        merged = chest.original("bodyarmordescendant", self.index)
        assert merged is not None and merged.get("category") == "Equipment"
        # The gate's research, the store and the DLC's own unlock ids, from the install.
        assert chest.UNLOCK_TECHNOLOGY in self.index.technologies
        assert chest.STORE in self.index.stores
        assert len(self.index.recipe_unlocks) >= 13
        assert chest.UNLOCK_ID not in self.index.recipe_unlocks

    def test_installed_effects(self) -> None:
        """The effects the medical implants copy, as the installed game defines them."""
        found, problems = chest.load_afflictions(GAME_DIR)
        assert problems == []
        regen, _ = chest.wanted_effects(REGEN, found, self.index)
        assert [e.describe() for e in regen] == [
            "[reduce type:damage 0.01, reduce type:bleeding 0.0025, reduce type:burn 0.01] "
            "every 0.1 s, per tick"
        ]
        immuno, problems = chest.wanted_effects(IMMUNO, found, self.index)
        assert problems == []
        assert [e.describe() for e in immuno] == [
            "[add huskinfectionresistance 600] every 1 s, per tick",
            "[reduce infection 1.25] every frame, per second",
            "[add drunkweakness 2] every frame, per second while drunkweakness lt 10",
        ]
        infuser, problems = chest.wanted_effects(INFUSER, found, self.index)
        assert problems == []
        assert infuser[1].describe() == "[reduce huskinfection 1000] every frame, per second"
        weave, problems = chest.wanted_effects(WEAVE, found, self.index)
        assert problems == []
        assert [e.describe() for e in weave] == [
            "[add huskinfectionresistance 600] every 1 s, per tick",
            "[reduce huskinfection 1000] every frame, per second",
            "[reduce infection 1.25] every frame, per second",
            "[add drunkweakness 2] every frame, per second while drunkweakness lt 10",
        ]
        assert weave == [*infuser, *immuno[1:]]
        assert (found["husksymbiosis"].get("type"), found["huskinfection"].get("type")) == (
            "alieninfection", "alieninfection"
        )

    def test_only_chest(self) -> None:
        """``--only chest`` passes a package of the implants alone, and bites."""
        with tempfile.TemporaryDirectory() as tmp:
            mod = Path(tmp) / "Chest"
            (mod / "Items").mkdir(parents=True)
            (mod / "Texts").mkdir()
            (mod / "Research").mkdir()
            (mod / "Events").mkdir()
            shutil.copy(PACKAGE / "Items" / "chest.xml", mod / "Items")
            shutil.copy(PACKAGE / "Texts" / "English.xml", mod / "Texts")
            shutil.copy(PACKAGE / "Research" / "recipeunlocks.xml", mod / "Research")
            shutil.copy(PACKAGE / "Events" / "regeneratorresearch.xml", mod / "Events")
            (mod / "filelist.xml").write_text(
                '<contentpackage name="Chest">'
                '<Dependency steamappids="3714450" isoptional="false" order="Above"/>'
                '<Item file="%ModDir%/Items/chest.xml"/>'
                f"{UNLOCK_ENTRY}{EVENT_ENTRY}"
                '<Text file="%ModDir%/Texts/English.xml"/></contentpackage>',
                encoding="utf-8",
            )
            args = [str(mod), "--game-dir", str(GAME_DIR), "--only", "chest"]
            with contextlib.redirect_stdout(io.StringIO()):
                assert check_xml.main(args) == 0
            unlocks = mod / "Research" / "recipeunlocks.xml"
            original_unlocks = unlocks.read_text(encoding="utf-8")
            unlocks.write_text(
                original_unlocks.replace(
                    '"prostheticsplus_regenerator"', '"combatimplants_homeandharbor"'
                ),
                encoding="utf-8",
            )
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                assert check_xml.main(args) == 1
            assert "reuses the installed unlock id combatimplants_homeandharbor" in out.getvalue()
            unlocks.write_text(original_unlocks, encoding="utf-8")
            path = mod / "Items" / "chest.xml"
            text = path.read_text(encoding="utf-8")
            path.write_text(
                text.replace('damagemultiplier="0.53"', 'damagemultiplier="0.3"', 1),
                encoding="utf-8",
            )
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                assert check_xml.main(args) == 1
            assert "damagemultiplier is 0.3, want 0.53" in out.getvalue()


if __name__ == "__main__":
    unittest.main()

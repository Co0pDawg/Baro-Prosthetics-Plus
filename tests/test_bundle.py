"""Tests for the bundle: tests/check_xml.py's bundle checks, the shared armwheel.lua and the
game method the arm in front (Lua/armdepth.lua) patches.

Run from the repo root with ``python -m unittest discover -s tests -p "test_*.py"``
(or pytest, or ``python tests/test_bundle.py``). The tests against the installed game are
skipped when the game is not installed.
"""

import hashlib
import os
import re
import shutil
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_xml  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
PACKAGE = REPO / "ProstheticsPlus"
# armwheel.lua is shared unchanged with other arm mods (its global ArmWheel is a public
# contract): the SHA-256 of version 6 (cycle filters; version 5, the wheel on a mouse
# button and the light slice's bulb, is tests/lua/armwheel_v5.lua;
# version 4, Shift + a mode key for the bare hand, is tests/lua/armwheel_v4.lua; version 3,
# light providers, is tests/lua/armwheel_v3.lua; version 2, the game-art look, is
# tests/lua/armwheel_v2.lua; version 1 was the copy from the Medic Arm repo at commit
# 610f8b6). A change to the file is a new shared version, made on purpose in every mod that
# ships it.
ARMWHEEL_SHA256 = "f57bc1a91501b31ac14ace361a8bc98d721c8271ce5f44ffe110f64917addffa"
# The previous versions, kept byte for byte for the load-order tests (tests/lua/medic_arm.lua).
ARMWHEEL_V5_SHA256 = "0ea0906be111700976d1aba91605e673b37d180599c63f370159f9e5ac064999"
ARMWHEEL_V4_SHA256 = "8350e177f1d3f15cb61daee68816f9e2934e465f15cc8f249d006d295e279a96"
ARMWHEEL_V3_SHA256 = "95ea51c44875dad336efff3ff47b8a4cee4285c6d929cd87066ee67b15e29b37"
ARMWHEEL_V2_SHA256 = "e2506db8099205e42754181777ded8d32218fa4b84fc4f01f40692151ed5718f"
GAME_DIR = Path(os.environ.get("BAROTRAUMA_DIR", check_xml.DEFAULT_GAME_DIR))
# The compiled name of Item.Draw's local function GetHeldItemDepth (client Item.cs:501), which
# Lua/armdepth.lua patches by name; a game build that changes Item.cs can rename it.
ARMDEPTH = PACKAGE / "Lua" / "armdepth.lua"
HELD_METHOD = re.compile(r'^AD\.HELD_METHOD = "([^"]+)"$', re.MULTILINE)

ALT = ' altnames="Prosthetic Arms Plus, Utility Arm Plus, Medic Arm"'
FILES = (
    ("Item", "%ModDir%/Items/utilityarm.xml"),
    ("Item", "%ModDir%/Items/medicarm.xml"),
    ("Item", "%ModDir%/Items/diverarm.xml"),
    ("Item", "%ModDir%/Items/securityarm.xml"),
    ("Item", "%ModDir%/Items/descendantarms.xml"),
    ("Item", "%ModDir%/Items/armlight.xml"),
    ("Item", "%ModDir%/Items/eyes.xml"),
    ("Item", "%ModDir%/Items/legs.xml"),
    ("Item", "%ModDir%/Items/chest.xml"),
    ("Item", "%ModDir%/Items/steamcannonarm.xml"),
    ("TechnologyRecipeUnlock", "%ModDir%/Research/recipeunlocks.xml"),
    ("RandomEvents", "%ModDir%/Events/research.xml"),
    ("Text", "%ModDir%/Texts/English.xml"),
)
LINES = [f'  <{tag} file="{file}" />' for tag, file in FILES]
FILELIST = "\n".join(
    [f'<contentpackage name="Prosthetics Plus"{ALT}>', *LINES, "</contentpackage>"]
)


def bundle_problems(filelist: str) -> list[str]:
    """Run the bundle checks on a filelist string."""
    return list(check_xml.check_bundle(ET.fromstring(filelist)))


class ArmWheelTest(unittest.TestCase):
    """The shared tool wheel file is the recorded version, byte for byte."""

    def test_armwheel_is_unchanged(self) -> None:
        """Its bytes hash to the recorded SHA-256."""
        data = (PACKAGE / "Lua" / "armwheel.lua").read_bytes()
        assert hashlib.sha256(data).hexdigest() == ARMWHEEL_SHA256

    def test_previous_version_fixture_is_version_5(self) -> None:
        """The load-order tests' version 5 is the shipped version 5, byte for byte."""
        data = (REPO / "tests" / "lua" / "armwheel_v5.lua").read_bytes()
        assert hashlib.sha256(data).hexdigest() == ARMWHEEL_V5_SHA256

    def test_previous_version_fixture_is_version_4(self) -> None:
        """The load-order tests' version 4 is the shipped version 4, byte for byte."""
        data = (REPO / "tests" / "lua" / "armwheel_v4.lua").read_bytes()
        assert hashlib.sha256(data).hexdigest() == ARMWHEEL_V4_SHA256

    def test_previous_version_fixture_is_version_3(self) -> None:
        """The load-order tests' version 3 is the shipped version 3, byte for byte."""
        data = (REPO / "tests" / "lua" / "armwheel_v3.lua").read_bytes()
        assert hashlib.sha256(data).hexdigest() == ARMWHEEL_V3_SHA256

    def test_previous_version_fixture_is_version_2(self) -> None:
        """The load-order tests' version 2 is the shipped version 2, byte for byte."""
        data = (REPO / "tests" / "lua" / "armwheel_v2.lua").read_bytes()
        assert hashlib.sha256(data).hexdigest() == ARMWHEEL_V2_SHA256


class ArmDepthMethodTest(unittest.TestCase):
    """The arm in front names the held-item method once, in its compiled form."""

    def test_held_method_is_named_once(self) -> None:
        """One AD.HELD_METHOD line, naming Item.Draw's local function."""
        names = HELD_METHOD.findall(ARMDEPTH.read_text(encoding="utf-8"))
        assert names == ["<Draw>g__GetHeldItemDepth|50_3"], names


@unittest.skipUnless((GAME_DIR / "Barotrauma.dll").is_file(), "Barotrauma is not installed")
class InstalledArmDepthMethodTest(unittest.TestCase):
    """The installed game has the method the arm in front patches."""

    def test_installed_game_has_the_held_method(self) -> None:
        """The name is in the game's metadata string heap, whole (null on both sides)."""
        name = HELD_METHOD.findall(ARMDEPTH.read_text(encoding="utf-8"))[0]
        data = (GAME_DIR / "Barotrauma.dll").read_bytes()
        assert b"\x00" + name.encode("utf-8") + b"\x00" in data, name
        renamed = name.replace("|50_3", "|50_9")  # the check bites on another build's name
        assert b"\x00" + renamed.encode("utf-8") + b"\x00" not in data, renamed


class BundleTest(unittest.TestCase):
    """Check 7: the name, the old names and the registered files."""

    def test_clean_filelist(self) -> None:
        """The name, the three old names (trimmed) and the thirteen files pass."""
        assert bundle_problems(FILELIST) == []

    def test_old_names_must_be_listed_exactly(self) -> None:
        """Each old package name must be in altnames, matched case-sensitively."""
        problems = bundle_problems(FILELIST.replace(", Medic Arm", ""))
        assert problems == [
            'filelist.xml: altnames lacks "Medic Arm", so a save that lists the old '
            "package would not find this one"
        ]
        lowered = FILELIST.replace("Utility Arm Plus", "utility arm plus")
        problems = bundle_problems(lowered)
        assert len(problems) == 1 and '"Utility Arm Plus"' in problems[0]
        assert len(bundle_problems(FILELIST.replace(ALT, ""))) == 3

    def test_name_and_files(self) -> None:
        """The package name and each of the thirteen files are required."""
        renamed = FILELIST.replace("Prosthetics Plus", "Medic Arm")
        assert bundle_problems(renamed) == [
            'filelist.xml: name is "Medic Arm", want "Prosthetics Plus"'
        ]
        for (tag, file), line in zip(FILES, LINES):
            problems = bundle_problems(FILELIST.replace(line + "\n", ""))
            want = f'filelist.xml: does not register <{tag} file="{file}">'
            assert problems == [want], problems


DLC = "home & harbor expansion"
DEPENDENCY = '<Dependency identifier="homeandharbor" steamappids="3714450" isoptional="false" order="Above" />'


def dependency_problems(dependency: str) -> list[str]:
    """Run check 9 on the bundle's filelist with ``dependency`` as its first child."""
    index = check_xml.GameIndex()
    index.plugin_types = {"technologyrecipeunlock": DLC, "technology": DLC}
    index.steam_app_ids = {DLC: "3714450"}
    filelist = FILELIST.replace(">\n", ">\n" + dependency + "\n", 1)
    return list(check_xml.check_dependencies(ET.fromstring(filelist), index))


class DependencyTest(unittest.TestCase):
    """Check 9: a DLC plugin's content type needs the DLC as a dependency, above it."""

    def test_the_dependency_passes(self) -> None:
        """The form the game's own message gives, in any attribute case, passes."""
        assert dependency_problems(DEPENDENCY) == []
        assert dependency_problems(DEPENDENCY.replace("Above", "above")) == []
        assert dependency_problems(DEPENDENCY.replace(' isoptional="false"', "")) == []
        assert dependency_problems(
            DEPENDENCY.replace('steamappids="3714450"', 'SteamAppIds="1, 3714450"')
        ) == []

    def test_no_dependency(self) -> None:
        """Without one, the unlock file's type has no plugin loaded first."""
        problems = dependency_problems("")
        assert len(problems) == 1, problems
        assert "<TechnologyRecipeUnlock> is a content type of the home & harbor" in problems[0]
        assert 'no <Dependency steamappids="3714450"' in problems[0]

    def test_wrong_app_id(self) -> None:
        """A dependency on another app id does not name the DLC."""
        problems = dependency_problems(DEPENDENCY.replace("3714450", "602960"))
        assert len(problems) == 1 and "no <Dependency" in problems[0], problems

    def test_optional(self) -> None:
        """An optional dependency is refused."""
        problems = dependency_problems(DEPENDENCY.replace('"false"', '"true"'))
        assert problems == [
            'filelist.xml: the <Dependency steamappids="3714450"> is optional; '
            "<TechnologyRecipeUnlock> needs the home & harbor expansion plugin, so it must not be"
        ], problems

    def test_order_below_or_missing(self) -> None:
        """Below, or no order, does not put the DLC's plugin first."""
        for old, new, shown in (
            ('order="Above"', 'order="Below"', "Below"),
            (' order="Above"', "", "None"),
        ):
            problems = dependency_problems(DEPENDENCY.replace(old, new))
            assert problems == [
                f'filelist.xml: the <Dependency steamappids="3714450"> has order "{shown}", '
                'want "Above" (the plugin must load before <TechnologyRecipeUnlock>)'
            ], problems

    def test_no_plugin_type_needs_nothing(self) -> None:
        """A filelist of the game's own types needs no dependency."""
        index = check_xml.GameIndex()
        index.steam_app_ids = {DLC: "3714450"}
        assert list(check_xml.check_dependencies(ET.fromstring(FILELIST), index)) == []


class DuplicateTest(unittest.TestCase):
    """No identifier or text key is defined twice across the bundle's files."""

    def test_identifier_in_both_item_files(self) -> None:
        """The same id in the utility and the medic item file is named once."""
        one = ET.fromstring('<Items><Item identifier="medicarm_pouch"/></Items>')
        two = ET.fromstring('<Items><Item identifier="medicarm_pouch"/></Items>')
        problems = list(
            check_xml.check_items(
                [("Items/utilityarm.xml", one), ("Items/medicarm.xml", two)],
                Path("."), Path("."), check_xml.GameIndex(), set(), parts=(),
            )
        )
        assert (
            "Items/medicarm.xml: identifier medicarm_pouch is defined more than once "
            "(first in Items/utilityarm.xml)"
        ) in problems

    def test_text_key_twice(self) -> None:
        """A key twice (in one file or two) is named; an Override key counts apart."""
        text = ET.fromstring(
            "<infotexts><a.b>x</a.b><c>y</c>"
            "<Override><a.b>z</a.b></Override></infotexts>"
        )
        assert list(check_xml.check_text_keys([text])) == []
        again = ET.fromstring(
            "<infotexts><A.B>w</A.B><Override><a.b>v</a.b></Override></infotexts>"
        )
        assert list(check_xml.check_text_keys([text, again])) == [
            "Texts: text key a.b is defined more than once",
            "Texts: text key a.b is defined more than once in <Override>",
        ]


@unittest.skipUnless((GAME_DIR / "Content").is_dir(), "Barotrauma is not installed")
class RealPackageTest(unittest.TestCase):
    """The real package against the installed game and DLC."""

    def test_real_package_is_clean_and_the_rules_bite(self) -> None:
        """No problems; a copy with a changed arm sprite fails the drift check."""
        index = check_xml.build_game_index(GAME_DIR)
        assert check_xml.check_package(GAME_DIR, PACKAGE, index) == []
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / "ProstheticsPlus"
            shutil.copytree(PACKAGE, copy)
            arm = copy / "Items" / "utilityarm.xml"
            text = arm.read_text(encoding="utf-8")
            old, new = 'sourcerect="144,1,21,72"', 'sourcerect="144,1,21,71"'
            arm.write_text(text.replace(old, new, 1), encoding="utf-8")
            problems = check_xml.check_package(GAME_DIR, copy, index)
        want = "drifted from the installed DLC arm"
        assert any(want in p for p in problems), problems

    def test_real_dlc_dependency(self) -> None:
        """The installed DLC's plugin defines the unlock file's type; without the dependency the package fails."""
        index = check_xml.build_game_index(GAME_DIR)
        assert index.plugin_types.get("technologyrecipeunlock") == DLC, index.plugin_types
        assert index.steam_app_ids.get(DLC) == "3714450", index.steam_app_ids
        for engine_type in ("item", "text", "randomevents", "itemextensions", "plugininfo"):
            assert engine_type not in index.plugin_types, engine_type
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / "ProstheticsPlus"
            shutil.copytree(PACKAGE, copy)
            filelist = copy / "filelist.xml"
            text = filelist.read_text(encoding="utf-8")
            assert DEPENDENCY in text
            filelist.write_text(text.replace(DEPENDENCY, ""), encoding="utf-8")
            problems = check_xml.check_package(GAME_DIR, copy, index)
        assert len(problems) == 1 and "<TechnologyRecipeUnlock>" in problems[0], problems

    def test_real_welder_override_drift_bites(self) -> None:
        """A changed DLC welder override, beam aside, is drift against the install."""
        index = check_xml.build_game_index(GAME_DIR)
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / "ProstheticsPlus"
            shutil.copytree(PACKAGE, copy)
            arm = copy / "Items" / "utilityarm.xml"
            text = arm.read_text(encoding="utf-8")
            start = text.index('<Item identifier="utilityarm_weldingtool"')
            old = '<RepairTool barrelpos="18,2"/>'
            changed = text[:start] + text[start:].replace(old, '<RepairTool barrelpos="19,2"/>', 1)
            arm.write_text(changed, encoding="utf-8")
            problems = check_xml.check_package(GAME_DIR, copy, index)
        want = "utilityarm_weldingtool drifted from the installed DLC welder"
        assert any(want in p for p in problems), problems


if __name__ == "__main__":
    unittest.main()

"""Tests for tests/checks/research.py (the research gates) on the real package files.

Run from the repo root with ``python -m unittest discover -s tests -p "test_*.py"``
(or pytest, or ``python tests/test_research.py``). The unlock and event tests write the
real ``Research/recipeunlocks.xml`` and ``Events/research.xml``, or a copy broken in one
place, into a temporary mod folder and run the rule against the real gated items and a
stand-in index of the installed research; each break must name its rule. The last class
runs against the installed game and DLC (skipped when it is not installed): the gates'
technologies, stores and the Harpoon Gun Arm's store entry come from the install.
"""

import copy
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
from checks import engine, research, security_arm  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
PACKAGE = REPO / "ProstheticsPlus"
GAME_DIR = Path(os.environ.get("BAROTRAUMA_DIR", check_xml.DEFAULT_GAME_DIR))
REGEN, IMMUNO = "chestimplant_regenerator", "chestimplant_immunoenhancer"
MEDIC, SECURITY = "medicarmprosthetic", "securityarmprosthetic"
UNLOCK_ENTRY = '<TechnologyRecipeUnlock file="%ModDir%/Research/recipeunlocks.xml" />'
EVENT_ENTRY = '<RandomEvents file="%ModDir%/Events/research.xml" />'
UNLOCKS = (PACKAGE / "Research" / "recipeunlocks.xml").read_text(encoding="utf-8")
EVENTS = (PACKAGE / "Events" / "research.xml").read_text(encoding="utf-8")
# The installed research as the gate checks read it: the three technologies and one DLC unlock.
TECHNOLOGIES = {"sterilefacilities", "cyberneticenhancement", "combatimplants"}
DLC_UNLOCKS = {"combatimplants_homeandharbor": "combatimplants"}


def package_items() -> dict[str, tuple[str, ET.Element, bool]]:
    """Return the package's items in the three files that hold gated items."""
    out: dict[str, tuple[str, ET.Element, bool]] = {}
    for name in ("chest.xml", "medicarm.xml", "securityarm.xml"):
        root = engine.parse_xml(PACKAGE / "Items" / name)
        for item, _ in engine.loaded_prefabs(root):
            out[(item.get("identifier") or "").lower()] = (f"Items/{name}", item, False)
    return out


ITEMS = package_items()


def has(problems: list[str], text: str) -> bool:
    """Tell whether one of the problems contains the text."""
    return any(text in problem for problem in problems)


def run_rule(
    rule: Callable[..., object],
    unlocks: str = UNLOCKS,
    events: str = EVENTS,
    entries: str = UNLOCK_ENTRY + EVENT_ENTRY,
    defined: dict[str, tuple[str, ET.Element, bool]] | None = None,
    technologies: set[str] | None = None,
) -> list[str]:
    """Return a rule's problems for a mod folder with these research files.

    Args:
        rule: ``research.check_unlocks`` or ``research.check_event``.
        unlocks: The text of Research/recipeunlocks.xml.
        events: The text of Events/research.xml.
        entries: The filelist's content entries.
        defined: The mod's items (default: copies of the real ones).
        technologies: The installed technologies (default: ``TECHNOLOGIES``).
    """
    if defined is None:
        defined = {i: (s, copy.deepcopy(e), o) for i, (s, e, o) in ITEMS.items()}
    index = engine.GameIndex(
        technologies=set(TECHNOLOGIES if technologies is None else technologies),
        recipe_unlocks=dict(DLC_UNLOCKS),
    )
    with tempfile.TemporaryDirectory() as tmp:
        mod = Path(tmp)
        (mod / "Research").mkdir()
        (mod / "Events").mkdir()
        (mod / "Research" / "recipeunlocks.xml").write_text(unlocks, encoding="utf-8")
        (mod / "Events" / "research.xml").write_text(events, encoding="utf-8")
        (mod / "filelist.xml").write_text(
            f'<contentpackage name="P">{entries}</contentpackage>', encoding="utf-8"
        )
        return list(rule(defined, mod, mod, index))  # type: ignore[operator]


def unlock_problems(unlocks: str = UNLOCKS, **kwargs: object) -> list[str]:
    """Return check_unlocks' problems (see ``run_rule``)."""
    return run_rule(research.check_unlocks, unlocks=unlocks, **kwargs)  # type: ignore[arg-type]


def event_problems(events: str = EVENTS, **kwargs: object) -> list[str]:
    """Return check_event's problems (see ``run_rule``)."""
    return run_rule(research.check_event, events=events, **kwargs)  # type: ignore[arg-type]


def swap(text: str, old: str, new: str) -> str:
    """Return ``text`` with ``old`` (which must occur once) replaced by ``new``."""
    assert text.count(old) == 1, old
    return text.replace(old, new)


def check_block(technology: str) -> str:
    """Return the real event's CheckTechnologyAction for one technology, as written."""
    start = EVENTS.index(f'<CheckTechnologyAction TechnologyIdentifier="{technology}">')
    end = EVENTS.index("</CheckTechnologyAction>", start) + len("</CheckTechnologyAction>")
    return EVENTS[start:end]


class TableTest(unittest.TestCase):
    """GATES, the one table: four items under three technologies, each id the mod's own."""

    def test_the_table(self) -> None:
        """The owner's table: two implants, the Medic Arm and the Security Arm."""
        assert research.TECHNOLOGY_OF == {
            REGEN: "sterilefacilities",
            IMMUNO: "sterilefacilities",
            MEDIC: "cyberneticenhancement",
            SECURITY: "combatimplants",
        }
        ids = [gate.unlock_id for gate in research.GATES.values()]
        assert len(set(ids)) == 3 and all(i.startswith("prostheticsplus_") for i in ids), ids

    def test_gated_recipe(self) -> None:
        """requiresrecipe exactly when the table gates the item."""
        for identifier in research.GATED:
            with self.subTest(identifier=identifier):
                item = copy.deepcopy(ITEMS[identifier][1])
                assert list(research.check_gated_recipe(item, identifier, "x")) == []
                item.find("Fabricate").attrib.pop("requiresrecipe")
                problems = list(research.check_gated_recipe(item, identifier, "x"))
                assert has(problems, 'needs requiresrecipe="true"'), problems
        for identifier in ("medicarmprosthetic_advanced", "throatimplant_calyxanide"):
            with self.subTest(identifier=identifier):
                item = copy.deepcopy(ITEMS[identifier][1])
                item.find("Fabricate").set("requiresrecipe", "true")
                problems = list(research.check_gated_recipe(item, identifier, "x"))
                assert has(problems, "requiresrecipe is true; nothing unlocks"), problems


class UnlockTest(unittest.TestCase):
    """The recipe unlocks: each gate's own id, technology and items."""

    def test_clean(self) -> None:
        """The real unlock file passes."""
        assert unlock_problems() == []

    def test_ids(self) -> None:
        """An id of the mod's own, from the table, once; the file must be registered."""
        reused = swap(UNLOCKS, '"prostheticsplus_medicarm"', '"combatimplants_homeandharbor"')
        problems = unlock_problems(reused)
        assert has(problems, "reuses the installed unlock id"), problems
        assert has(problems, "no registered TechnologyRecipeUnlock prostheticsplus_medicarm")
        renamed = swap(UNLOCKS, '"prostheticsplus_securityarm"', '"prostheticsplus_other"')
        problems = unlock_problems(renamed)
        assert has(problems, "prostheticsplus_other: is not an unlock id of"), problems
        assert has(problems, "no registered TechnologyRecipeUnlock prostheticsplus_securityarm")
        nameless = swap(UNLOCKS, 'overrideidentifier="prostheticsplus_medicarm"', "")
        assert has(unlock_problems(nameless), "needs an overrideidentifier of its own")
        twice = UNLOCKS.replace(
            "</TechnologyRecipeUnlocks>",
            '<TechnologyRecipeUnlock overrideidentifier="prostheticsplus_medicarm" '
            'technologyprefab="cyberneticenhancement" unlockitemidentifiers="medicarmprosthetic"/>'
            "</TechnologyRecipeUnlocks>",
        )
        assert has(unlock_problems(twice), "defines this unlock id twice")
        problems = unlock_problems(entries=EVENT_ENTRY)
        assert has(problems, "no registered TechnologyRecipeUnlock prostheticsplus_medicalimplants")
        broken = unlock_problems(
            entries='<TechnologyRecipeUnlock file="%ModDir%/Research/none.xml" />'
        )
        assert has(broken, "cannot read the recipe unlocks"), broken

    def test_each_item_missing(self) -> None:
        """Each gated item left out of its unlock is named."""
        cases = (
            (REGEN, 'unlockitemidentifiers="chestimplant_regenerator,chestimplant_immunoenhancer"',
             'unlockitemidentifiers="chestimplant_immunoenhancer"'),
            (IMMUNO, 'unlockitemidentifiers="chestimplant_regenerator,chestimplant_immunoenhancer"',
             'unlockitemidentifiers="chestimplant_regenerator"'),
            (MEDIC, 'unlockitemidentifiers="medicarmprosthetic"', 'unlockitemidentifiers=""'),
            (SECURITY, 'unlockitemidentifiers="securityarmprosthetic"', 'unlockitemidentifiers=""'),
        )
        for identifier, old, new in cases:
            with self.subTest(identifier=identifier):
                problems = unlock_problems(swap(UNLOCKS, old, new))
                assert has(problems, f"does not unlock ['{identifier}']"), problems

    def test_each_item_under_the_wrong_technology(self) -> None:
        """An item moved to another gate's unlock, or an unlock with another technology."""
        moved = swap(
            swap(UNLOCKS, ',chestimplant_immunoenhancer"', '"'),
            'unlockitemidentifiers="securityarmprosthetic"',
            'unlockitemidentifiers="securityarmprosthetic,chestimplant_immunoenhancer"',
        )
        problems = unlock_problems(moved)
        want = "unlocks chestimplant_immunoenhancer under 'combatimplants', want 'sterilefacilities'"
        assert has(problems, want), problems
        cases = (
            (MEDIC, 'technologyprefab="cyberneticenhancement"', "combatimplants",
             "cyberneticenhancement"),
            (SECURITY, 'technologyprefab="combatimplants"', "cyberneticenhancement",
             "combatimplants"),
            (REGEN, 'technologyprefab="sterilefacilities"', "combatimplants", "sterilefacilities"),
        )
        for identifier, old, wrong, right in cases:
            with self.subTest(identifier=identifier):
                problems = unlock_problems(swap(UNLOCKS, old, f'technologyprefab="{wrong}"'))
                assert has(problems, f"technology is '{wrong}', want '{right}'"), problems
                assert has(problems, f"unlocks {identifier} under '{wrong}', want '{right}'")

    def test_technologies_from_the_install(self) -> None:
        """An unlock's technology, and each of the table's, must be installed."""
        other = swap(UNLOCKS, '"sterilefacilities"', '"medicalfacilities"')
        problems = unlock_problems(other)
        assert has(problems, "technology 'medicalfacilities' is not one the installed game"), problems
        problems = unlock_problems(technologies=TECHNOLOGIES - {"combatimplants"})
        want = "GATES: technology 'combatimplants' is not one the installed game has"
        assert has(problems, want), problems

    def test_items(self) -> None:
        """Each unlocked item exists, needs its recipe and is in the table."""
        defined = {i: (s, copy.deepcopy(e), o) for i, (s, e, o) in ITEMS.items()}
        defined[SECURITY][1].find("Fabricate").attrib.pop("requiresrecipe")
        problems = unlock_problems(defined=defined)
        assert has(problems, "securityarmprosthetic has no requiresrecipe, so it needs no unlock")
        extra = swap(
            UNLOCKS, '"medicarmprosthetic"', '"medicarmprosthetic,medicarmprosthetic_advanced"'
        )
        problems = unlock_problems(extra)
        assert has(problems, "medicarmprosthetic_advanced has no requiresrecipe"), problems
        assert has(problems, "unlocks medicarmprosthetic_advanced, which checks/research.py GATES")
        ghost = swap(UNLOCKS, '"medicarmprosthetic"', '"medicarmprosthetic,nosuchitem"')
        assert has(unlock_problems(ghost), "unlocks nosuchitem, which is no item of the game or mod")

    def test_a_partial_package(self) -> None:
        """A package of the implants alone needs only the Sterile Facilities unlock."""
        implants = {i: v for i, v in ITEMS.items() if v[0] == "Items/chest.xml"}
        start = UNLOCKS.index("<TechnologyRecipeUnlock\n    overrideidentifier=\"prostheticsplus_medicarm\"")
        end = UNLOCKS.index("</TechnologyRecipeUnlocks>")
        trimmed = UNLOCKS[:start] + UNLOCKS[end:]
        assert unlock_problems(trimmed, defined=implants) == []
        assert has(unlock_problems(trimmed), "no registered TechnologyRecipeUnlock prostheticsplus_medicarm")


class EventTest(unittest.TestCase):
    """The event Lua/research.lua starts: one check per gate, each unlocking its own items."""

    def test_clean(self) -> None:
        """The real event passes."""
        assert event_problems() == []

    def test_the_event_id(self) -> None:
        """The event is registered once under its id, with commonness 0."""
        renamed = swap(EVENTS, '"prostheticsplus_research"', '"other"')
        assert has(event_problems(renamed), "no registered RandomEvents file defines"), renamed
        assert has(event_problems(entries=UNLOCK_ENTRY), "no registered RandomEvents file defines")
        start = EVENTS.index("<ScriptedEvent")
        end = EVENTS.index("</ScriptedEvent>") + len("</ScriptedEvent>")
        twice = EVENTS[:end] + EVENTS[start:end] + EVENTS[end:]
        assert has(event_problems(twice), "is defined 2 times")
        common = event_problems(swap(EVENTS, 'commonness="0"', 'commonness="1"'))
        assert has(common, "commonness is 1, want 0"), common
        assert has(event_problems(swap(EVENTS, ' commonness="0"', "")), "commonness is None")
        broken = event_problems(entries='<RandomEvents file="%ModDir%/Events/none.xml" />')
        assert has(broken, "cannot read the events"), broken

    def test_the_technologies(self) -> None:
        """One check per gate, each for an installed technology."""
        other = event_problems(swap(EVENTS, '"sterilefacilities"', '"medicalfacilities"'))
        assert has(other, "technology 'medicalfacilities' is not one the installed game"), other
        assert has(other, "want one each of ['combatimplants', 'cyberneticenhancement', "), other
        dropped = event_problems(swap(EVENTS, check_block("combatimplants"), ""))
        assert has(dropped, "unlocks securityarmprosthetic nowhere"), dropped
        assert has(dropped, "want the TagAction and then 3 CheckTechnologyActions"), dropped

    def test_each_item_missing(self) -> None:
        """Each gated item left out of the event is named."""
        cases = (
            (REGEN, 'unlockrecipe="chestimplant_regenerator,chestimplant_immunoenhancer"',
             'unlockrecipe="chestimplant_immunoenhancer"'),
            (IMMUNO, 'unlockrecipe="chestimplant_regenerator,chestimplant_immunoenhancer"',
             'unlockrecipe="chestimplant_regenerator"'),
            (MEDIC, 'unlockrecipe="medicarmprosthetic"', 'unlockrecipe=""'),
            (SECURITY, 'unlockrecipe="securityarmprosthetic"', 'unlockrecipe=""'),
        )
        for identifier, old, new in cases:
            with self.subTest(identifier=identifier):
                problems = event_problems(swap(EVENTS, old, new))
                assert has(problems, f"unlocks {identifier} nowhere"), problems

    def test_each_item_under_another_technology(self) -> None:
        """An item unlocked in another research's check is named for both checks."""
        medic = event_problems(
            swap(
                swap(EVENTS, 'unlockrecipe="medicarmprosthetic"', 'unlockrecipe=""'),
                'unlockrecipe="securityarmprosthetic"',
                'unlockrecipe="securityarmprosthetic,medicarmprosthetic"',
            )
        )
        want = "the combatimplants check unlocks ['medicarmprosthetic', 'securityarmprosthetic']"
        assert has(medic, want), medic
        assert has(medic, "the cyberneticenhancement check unlocks [], want ['medicarmprosthetic']")
        security = event_problems(
            swap(
                swap(EVENTS, 'unlockrecipe="securityarmprosthetic"', 'unlockrecipe=""'),
                'unlockrecipe="medicarmprosthetic"',
                'unlockrecipe="medicarmprosthetic,securityarmprosthetic"',
            )
        )
        assert has(security, "the combatimplants check unlocks [], want ['securityarmprosthetic']")
        immuno = event_problems(
            swap(
                swap(EVENTS, ',chestimplant_immunoenhancer"', '"'),
                'unlockrecipe="medicarmprosthetic"',
                'unlockrecipe="medicarmprosthetic,chestimplant_immunoenhancer"',
            )
        )
        want = "the sterilefacilities check unlocks ['chestimplant_regenerator'], want"
        assert has(immuno, want), immuno

    def test_a_check_nested_in_another(self) -> None:
        """A check inside another's Success would be skipped when the outer one fails."""
        inner, outer = check_block("cyberneticenhancement"), check_block("sterilefacilities")
        nested = swap(
            swap(EVENTS, inner, ""), outer, outer.replace("</Success>", inner + "</Success>")
        )
        problems = event_problems(nested)
        assert has(problems, "1 CheckTechnologyAction(s) sit inside another action"), problems
        assert has(problems, "unlocks a recipe outside the own Success"), problems

    def test_no_failure(self) -> None:
        """A Failure branch is refused: the event must go on to the next check."""
        failing = swap(
            EVENTS,
            "</Success>\n      </CheckTechnologyAction>\n    </ScriptedEvent>",
            "</Success><Failure/>\n      </CheckTechnologyAction>\n    </ScriptedEvent>",
        )
        assert has(event_problems(failing), "the combatimplants check has a Failure")

    def test_unlocks_only_in_a_success(self) -> None:
        """An unlock before the checks would run without the research."""
        outside = swap(
            EVENTS,
            '<CheckTechnologyAction TechnologyIdentifier="sterilefacilities">',
            '<StatusEffectAction targettag="prostheticsplus_researchplayer"><StatusEffect '
            'target="Character" unlockrecipe="medicarmprosthetic" /></StatusEffectAction>'
            '<CheckTechnologyAction TechnologyIdentifier="sterilefacilities">',
        )
        problems = event_problems(outside)
        assert has(problems, "unlocks a recipe outside the own Success"), problems
        ghost = swap(EVENTS, 'unlockrecipe="medicarmprosthetic"', 'unlockrecipe="medicarmprosthetic,x"')
        assert has(event_problems(ghost), "unlocks x, which the package does not define")

    def test_the_tags_match(self) -> None:
        """Each effect targets the tag the event's TagAction sets; the TagAction comes first."""
        moved = event_problems(
            swap(
                EVENTS,
                '<StatusEffectAction targettag="prostheticsplus_researchplayer">\n'
                '            <StatusEffect target="Character" unlockrecipe="medicarmprosthetic" />',
                '<StatusEffectAction targettag="others">\n'
                '            <StatusEffect target="Character" unlockrecipe="medicarmprosthetic" />',
            )
        )
        assert has(moved, "targets 'others', which no TagAction of the event sets"), moved
        start = EVENTS.index("<TagAction")
        tag = EVENTS[start:EVENTS.index("/>", start) + 2]
        twice = event_problems(swap(EVENTS, tag, tag + tag))
        assert has(twice, "has 2 TagActions, want one"), twice
        late = event_problems(
            swap(swap(EVENTS, tag, ""), "</ScriptedEvent>", tag + "</ScriptedEvent>")
        )
        assert has(late, "want the TagAction and then 3 CheckTechnologyActions"), late

    def test_the_tag_waits_for_a_team1_player(self) -> None:
        """Criteria player (a predicate that waits), team Team1, downed counted, no give-up."""
        crew = event_problems(swap(EVENTS, 'criteria="player"', 'criteria="crew"'))
        assert has(crew, "TagAction criteria is 'crew', want 'player'"), crew
        team = event_problems(swap(EVENTS, 'team="Team1"', 'team="Any"'))
        assert has(team, "TagAction team is 'any', want 'Team1'"), team
        assert has(event_problems(swap(EVENTS, ' team="Team1"', "")), "team is '', want 'Team1'")
        downed = event_problems(swap(EVENTS, 'Characters="false"', 'Characters="true"'))
        assert has(downed, "IgnoreIncapacitatedCharacters is 'true', want 'false'"), downed
        gives_up = event_problems(
            swap(EVENTS, 'criteria="player"', 'criteria="player" ContinueIfNoTargetsFound="true"')
        )
        assert has(gives_up, 'sets ContinueIfNoTargetsFound="true"'), gives_up
        waits = swap(EVENTS, 'criteria="player"', 'criteria="player" ContinueIfNoTargetsFound="false"')
        assert event_problems(waits) == []


def lua_problems(source: str) -> list[str]:
    """Return check_lua's problems for a mod folder with one Lua file."""
    with tempfile.TemporaryDirectory() as tmp:
        mod = Path(tmp)
        (mod / "Lua" / "Autorun").mkdir(parents=True)
        (mod / "Lua" / "Autorun" / "step.lua").write_text(source, encoding="utf-8")
        return list(research.check_lua(mod))


class LuaTest(unittest.TestCase):
    """No DLC type in the mod's Lua."""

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
        assert list(research.check_lua(PACKAGE)) == []


class IndexTest(unittest.TestCase):
    """build_game_index reads the technologies and unlocks the filelists register."""

    def test_the_index_reads_research(self) -> None:
        """Technologies (an <Override> too) and unlock ids; a missing file is named."""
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


@unittest.skipUnless((GAME_DIR / "Content").is_dir(), "Barotrauma is not installed")
class InstalledGameTest(unittest.TestCase):
    """The gates against the installed game and DLC."""

    index: engine.GameIndex

    @classmethod
    def setUpClass(cls) -> None:
        cls.index = check_xml.build_game_index(GAME_DIR)

    def test_the_install_has_what_the_gates_name(self) -> None:
        """The three technologies, the two stores and the Harpoon Gun Arm's store entry are
        installed; no unlock id of the table is installed."""
        for technology, gate in research.GATES.items():
            assert technology in self.index.technologies, technology
            assert gate.unlock_id not in self.index.recipe_unlocks, gate.unlock_id
        assert len(self.index.recipe_unlocks) >= 13
        for store in ("merchantarmorydescendants", "merchantmedicaldescendants"):
            assert store in self.index.stores, store
        harpoon = self.index.items[security_arm.STORE_LIKE]
        mine = ITEMS[SECURITY][1].find("Price")
        assert engine.diff_elements(mine, harpoon.find("Price")) is None

    def test_each_description_names_its_research(self) -> None:
        """Each gated item's description names its research as the installed DLC shows it:
        the research screen does not list the mod's items."""
        dlc = GAME_DIR / "DLC" / "Home & Harbor" / "Content" / "Texts" / "English"
        names: dict[str, str] = {}
        for path in sorted(dlc.glob("*.xml")):
            for entry in engine.parse_xml(path):
                if isinstance(entry.tag, str) and entry.text:
                    names.setdefault(entry.tag.lower(), entry.text.strip())
        texts = engine.parse_xml(PACKAGE / "Texts" / "English.xml")
        for item, technology in research.TECHNOLOGY_OF.items():
            name = names[f"technologyname.{technology}"]
            description = texts.findtext(f"entitydescription.{item}") or ""
            clause = f"Crafting it needs the {name} outpost research."
            assert clause in description, (item, clause)

    def test_the_package_is_clean_and_the_rules_bite(self) -> None:
        """The real package passes; an installed unlock id in the copy fails the run."""
        defined = {i: (s, copy.deepcopy(e), o) for i, (s, e, o) in ITEMS.items()}
        assert list(research.check_part(defined, GAME_DIR, PACKAGE, self.index, set())) == []
        with tempfile.TemporaryDirectory() as tmp:
            mod = Path(tmp) / "ProstheticsPlus"
            shutil.copytree(PACKAGE, mod)
            unlocks = mod / "Research" / "recipeunlocks.xml"
            unlocks.write_text(
                swap(UNLOCKS, '"prostheticsplus_securityarm"', '"combatimplants_homeandharbor"'),
                encoding="utf-8",
            )
            problems = check_xml.check_package(GAME_DIR, mod, self.index)
        assert has(problems, "reuses the installed unlock id combatimplants_homeandharbor"), problems


if __name__ == "__main__":
    unittest.main()

"""Tests for the Mod Settings page's files (ModConfig.xml, Config/Settings.xml, its texts).

Run from the repo root with ``python tests/test_settings.py``.
"""

import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

PACKAGE = Path(__file__).resolve().parent.parent / "ProstheticsPlus"
DEFAULTS = re.compile(r"^S\.DEFAULTS = \{ (.+) \}", re.MULTILINE)


def package_file(value: str) -> Path:
    """Return the path a ``%ModDir%/`` value names."""
    prefix = "%ModDir%/"
    assert value.startswith(prefix), value
    return PACKAGE / value.removeprefix(prefix)


class SettingsPageTest(unittest.TestCase):
    """LuaCs finds the start-up file and the settings, and every setting has its texts."""

    def setUp(self) -> None:
        """Parse the page's two files."""
        self.config = ET.parse(PACKAGE / "ModConfig.xml").getroot()
        self.settings = ET.parse(PACKAGE / "Config" / "Settings.xml").getroot()

    def test_the_start_up_file_is_the_autorun_everywhere(self) -> None:
        """With a ModConfig.xml LuaCs runs only what it lists; a Target would leave a side out."""
        assert self.config.tag == "ModConfig"
        want = {"File": "%ModDir%/Lua/Autorun/init.lua", "IsAutorun": "true"}
        assert [lua.attrib for lua in self.config.findall("Lua")] == [want]
        assert package_file(want["File"]).is_file()
        autorun = [path.name for path in (PACKAGE / "Lua" / "Autorun").glob("*.lua")]
        assert autorun == ["init.lua"], autorun

    def test_the_page_is_client_only(self) -> None:
        """One Config element, on the client, naming the settings file."""
        want = {"File": "%ModDir%/Config/Settings.xml", "Target": "Client"}
        assert [config.attrib for config in self.config.findall("Config")] == [want]
        assert package_file(want["File"]).is_file()

    def test_the_defaults_match_the_script(self) -> None:
        """Lua/settings.lua falls back to the same values the page starts with."""
        assert self.settings.tag == "Configuration"
        rows = self.settings.findall("Settings/Setting")
        keys = {row.get("Name"): row.get("Value") for row in rows if row.get("Type") == "control"}
        page = {row.get("Name"): row.get("Value") for row in rows if row.get("Type") == "bool"}
        assert len(keys) + len(page) == len(rows)
        found = DEFAULTS.search((PACKAGE / "Lua" / "settings.lua").read_text(encoding="utf-8"))
        assert found is not None
        script = dict(pair.split(" = ") for pair in found.group(1).split(", "))
        want = {"ArmInFront": "true", "SkipFlashlight": "false", "ArmWarnings": "true", "ArmCheckAlt": "true"}
        assert page == script == want
        assert keys == {"ArmCheckKey": "F9"}
        source = (PACKAGE / "Lua" / "settings.lua").read_text(encoding="utf-8")
        assert 'S.KEY_NAME, S.KEY_DEFAULT = "ArmCheckKey", "F9"' in source

    def test_every_setting_has_its_texts(self) -> None:
        """The keys are the package name with encoded spaces, the setting and the field."""
        name = ET.parse(PACKAGE / "filelist.xml").getroot().get("name", "")
        prefix = name.replace(" ", "_x0020_")
        texts = {
            element.tag: element.text
            for element in ET.parse(PACKAGE / "Texts" / "English.xml").getroot()
            if isinstance(element.tag, str)
        }
        want = {
            f"{prefix}.{row.get('Name')}.{field}"
            for row in self.settings.findall("Settings/Setting")
            for field in ("DisplayName", "Tooltip", "DisplayCategory")
        }
        assert want == {key for key in texts if key.startswith(prefix)}
        assert all(texts[key] for key in want)


if __name__ == "__main__":
    unittest.main()

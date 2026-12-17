"""The research gates' checks (1.0.6): which items need a Home & Harbor research.

``GATES`` is the one table of the gates: each DLC technology (its identifier, which
``build_game_index`` must find among the installed technologies) with the mod's own
recipe unlock id and the items it unlocks. Every rule here, and the recipe rule of each
part (``check_gated_recipe``, ``checks/chest.py``), reads it:

* ``check_unlocks``: the recipe unlocks the mod's filelist registers. Each has an id of
  its own (none of the installed ones, which it would replace, and no other of the
  mod's), one of the table's, an installed technology, and items that exist, each with
  ``requiresrecipe`` and each under its own gate's technology. Each gate whose items the
  package defines has its unlock, for its technology, unlocking all its items.
* ``check_event``: the mod's scripted event ``EVENT_ID``, which Lua/research.lua starts
  once a round so a campaign that finished a research before 1.0.6 learns its recipes.
  Registered once, commonness 0; one TagAction on ``TAG_CRITERIA`` of ``TAG_TEAM`` (a
  predicate, so it waits for the player) that counts the downed and does not give up;
  then one CheckTechnologyAction per gate, each an action of the event itself (not
  nested in another's Success, where a failed outer check would skip it), each for an
  installed technology, with no Failure, its own Success unlocking exactly its gate's
  items (defined by the package) on the tag the TagAction sets. A check that fails
  without a Failure counts as finished, so the event goes on to the next one.
* ``check_lua``: no ``LUA_FORBIDDEN`` in the mod's executable Lua (comments blanked):
  with C# scripting off, the LuaCs sandbox registers no DLC type.
* ``check_gated_recipe``: an item has ``requiresrecipe`` exactly when the table gates it.

The rules run on the whole package only (``check_xml.py`` part ``research``); a gate
counts when the package defines one of its items.
"""

import re
import xml.etree.ElementTree as ET
from collections.abc import Iterator, Mapping
from dataclasses import dataclass
from pathlib import Path

from checks.engine import (
    PARSE_ERRORS,
    GameIndex,
    attr,
    children,
    is_true,
    parse_float,
    parse_xml,
    research_prefabs,
    resolve_path,
    split_list,
)


@dataclass(frozen=True)
class Gate:
    """One research gate: the mod's recipe unlock id and the items it unlocks."""

    unlock_id: str
    items: tuple[str, ...]


# Technology (the DLC's identifier) -> the mod's unlock id and the items it gates.
GATES: dict[str, Gate] = {
    "sterilefacilities": Gate(
        "prostheticsplus_medicalimplants",
        ("chestimplant_regenerator", "chestimplant_immunoenhancer"),
    ),
    "cyberneticenhancement": Gate("prostheticsplus_medicarm", ("medicarmprosthetic",)),
    "combatimplants": Gate("prostheticsplus_securityarm", ("securityarmprosthetic",)),
}
# Each gated item and the technology that unlocks it.
TECHNOLOGY_OF = {item: tech for tech, gate in GATES.items() for item in gate.items}
GATED = tuple(TECHNOLOGY_OF)
MOD_FILELIST = "filelist.xml"
UNLOCK_ENTRY = "TechnologyRecipeUnlock"
EVENT_ID = "prostheticsplus_research"
EVENT_ENTRY = "RandomEvents"
TAG_CRITERIA = "player"
TAG_TEAM = "Team1"
LUA_FORBIDDEN = "HomeAndHarbor"
REQUIRED_IDS: tuple[str, ...] = ()
OVERRIDE_IDS: tuple[str, ...] = ()

# (mod-relative file name, element, is an <Override>) by lower-case identifier.
Defined = Mapping[str, tuple[str, ET.Element, bool]]


def wanted_gates(defined: Defined) -> list[tuple[str, Gate]]:
    """Return (technology, gate) for each gate one of whose items the package defines."""
    return [(t, g) for t, g in GATES.items() if any(i in defined for i in g.items)]


def check_gated_recipe(item: ET.Element, identifier: str, label: str) -> Iterator[str]:
    """Yield a problem unless the item has ``requiresrecipe`` exactly when ``GATES`` gates it."""
    gated = any(is_true(attr(r, "requiresrecipe")) for r in children(item, "Fabricate"))
    technology = TECHNOLOGY_OF.get(identifier)
    if technology is not None and not gated:
        yield (
            f'{label}: needs requiresrecipe="true"; the {technology} research gates it '
            "(checks/research.py GATES)"
        )
    if technology is None and gated:
        yield f"{label}: requiresrecipe is true; nothing unlocks this item's recipe"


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
    """Yield a problem where the mod's recipe unlocks are not the gates of ``GATES``.

    See the module docstring.
    """
    unlocks, problems = mod_unlocks(game_dir, mod_dir, index)
    yield from problems
    table_ids = {gate.unlock_id for gate in GATES.values()}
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
        if identifier and identifier not in table_ids:
            yield f"{label}: is not an unlock id of checks/research.py GATES"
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
            want = TECHNOLOGY_OF.get(item_id)
            if want is None:
                yield f"{label}: unlocks {item_id}, which checks/research.py GATES does not gate"
            elif want != technology:
                yield f"{label}: unlocks {item_id} under {technology!r}, want {want!r}"
    for technology, gate in wanted_gates(defined):
        if technology not in index.technologies:
            yield (
                f"checks/research.py GATES: technology {technology!r} is not one the "
                "installed game has"
            )
        found = [
            u for _, u in unlocks
            if (attr(u, "overrideidentifier") or "").lower() == gate.unlock_id
        ]
        if not found:
            yield (
                f"{MOD_FILELIST}: no registered {UNLOCK_ENTRY} {gate.unlock_id}; nothing "
                f"unlocks {list(gate.items)} when {technology} is researched"
            )
            continue
        unlock = found[0]
        label = f"recipe unlock {gate.unlock_id}"
        found_technology = (attr(unlock, "technologyprefab") or "").lower()
        if found_technology != technology:
            yield f"{label}: technology is {found_technology!r}, want {technology!r}"
        items = split_list(attr(unlock, "unlockitemidentifiers"))
        missing = [i for i in gate.items if i not in items]
        if missing:
            yield f"{label}: does not unlock {missing}"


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


def recipes_of(effect: ET.Element) -> list[str]:
    """Return the recipes a StatusEffect unlocks (``unlockrecipe`` or ``unlockrecipes``)."""
    return split_list(attr(effect, "unlockrecipes") or attr(effect, "unlockrecipe"))


def own_unlocks(check: ET.Element) -> list[str]:
    """Return the recipes a CheckTechnologyAction's own Success unlocks.

    A CheckTechnologyAction nested in that Success, and what it unlocks, is left out.
    """
    out: list[str] = []
    pending = [c for success in children(check, "Success") for c in success]
    while pending:
        element = pending.pop(0)
        if not isinstance(element.tag, str):
            continue
        tag = element.tag.lower()
        if tag == "checktechnologyaction":
            continue
        if tag == "statuseffect":
            out += recipes_of(element)
        pending.extend(element)
    return out


def check_event(
    defined: Defined, game_dir: Path, mod_dir: Path, index: GameIndex
) -> Iterator[str]:
    """Yield a problem where the research event is not the one Lua/research.lua needs.

    See the module docstring. The actions run in order, so the TagAction comes first.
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
    wanted = wanted_gates(defined)
    actions = [c for c in event if isinstance(c.tag, str)]
    order = [c.tag.lower() for c in actions]
    if order != ["tagaction"] + ["checktechnologyaction"] * len(wanted):
        yield (
            f"{label}: its actions are {order}, want the TagAction and then "
            f"{len(wanted)} CheckTechnologyActions, one per research (they run in order, "
            "and the unlock needs the tagged player)"
        )
    direct = [c for c in actions if c.tag.lower() == "checktechnologyaction"]
    every_check = tagged(event, "checktechnologyaction")
    nested = [c for c in every_check if not any(c is d for d in direct)]
    if nested:
        yield (
            f"{label}: {len(nested)} CheckTechnologyAction(s) sit inside another action; "
            "each must be an action of the event itself, or a failed outer check skips it"
        )
    technologies = [(attr(c, "technologyidentifier") or "").lower() for c in direct]
    want_technologies = sorted(t for t, _ in wanted)
    if sorted(technologies) != want_technologies:
        yield (
            f"{label}: its CheckTechnologyAction technologies are {technologies}, want "
            f"one each of {want_technologies}"
        )
    for check in every_check:
        technology = (attr(check, "technologyidentifier") or "").lower()
        if technology not in index.technologies:
            yield f"{label}: technology {technology!r} is not one the installed game has"
    in_success: list[str] = []
    for check, technology in zip(direct, technologies):
        unlocked = own_unlocks(check)
        in_success += unlocked
        gate = GATES.get(technology)
        want = sorted(gate.items) if gate is not None else []
        if sorted(unlocked) != want:
            yield f"{label}: the {technology} check unlocks {sorted(unlocked)}, want {want}"
        if children(check, "Failure"):
            yield (
                f"{label}: the {technology} check has a Failure; without one a failed check "
                "counts as finished and the event goes on"
            )
    every: list[str] = []
    for effect in tagged(event, "statuseffect"):
        every += recipes_of(effect)
    if sorted(every) != sorted(in_success):
        yield (
            f"{label}: unlocks a recipe outside the own Success of a CheckTechnologyAction "
            "of the event"
        )
    for _, gate in wanted:
        for item_id in gate.items:
            if item_id not in every:
                yield f"{label}: unlocks {item_id} nowhere"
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
    tags = sorted((attr(t, "tag") or "").lower() for t in tag_actions)
    targets = [(attr(a, "targettag") or "").lower() for a in tagged(event, "statuseffectaction")]
    if not targets:
        yield f"{label}: has no StatusEffectAction to unlock the recipes"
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
    """Yield the research gates' problems when the package defines a gated item.

    Args:
        defined: Every item the registered Item files define.
        game_dir: The Barotrauma install folder.
        mod_dir: The content package folder.
        index: The game index (its technologies and recipe unlocks).
        mod_keys: The text keys the mod's Text files define (not read).
    """
    if not wanted_gates(defined):
        return
    yield from check_unlocks(defined, game_dir, mod_dir, index)
    yield from check_event(defined, game_dir, mod_dir, index)
    yield from check_lua(mod_dir)

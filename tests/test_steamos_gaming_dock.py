"""Atajo de Modo Gaming de SteamOS en el dock de fábrica."""

from __future__ import annotations

import json
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
FACTORY_DOCK = REPOSITORY_ROOT / "integration" / "config" / "caparazon" / "dock.json"
GAMING_COMMAND = ["steamosctl", "switch-to-game-mode"]
GAMING_SHORTCUT = (
    REPOSITORY_ROOT / "integration" / "shortcuts" / "steamos-gaming-mode.desktop"
)


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def pinned_entries(path: Path) -> list[dict]:
    payload = load_json(path)
    assert isinstance(payload, dict), path
    pinned = payload.get("pinned")
    assert isinstance(pinned, list), path
    return [entry for entry in pinned if isinstance(entry, dict)]


def gaming_entries(path: Path) -> list[dict]:
    return [
        entry
        for entry in pinned_entries(path)
        if entry.get("command") == GAMING_COMMAND
    ]


def test_factory_dock_is_valid_json() -> None:
    payload = load_json(FACTORY_DOCK)
    assert isinstance(payload, dict)
    assert isinstance(payload.get("pinned"), list)


def test_factory_dock_contains_steamos_gaming_mode_pin() -> None:
    entries = gaming_entries(FACTORY_DOCK)
    assert len(entries) == 1, f"{FACTORY_DOCK}: falta un único pin de Modo Gaming"

    entry = entries[0]
    assert entry.get("pinned") is True
    assert entry.get("command") == GAMING_COMMAND
    assert entry.get("newCommand") == GAMING_COMMAND
    assert entry.get("icon") == "gaming-return"
    assert entry.get("entryId") == "steamos-gaming-mode.desktop"
    assert entry.get("key") == "gaming-mode"
    assert entry.get("name") == "Modo Gaming"

    matches = entry.get("matches")
    assert isinstance(matches, list)
    for alias in ("steamos-gaming-mode", "gaming-mode", "gaming-return"):
        assert alias in matches, f"{FACTORY_DOCK}: falta el alias {alias}"


def test_steamos_gaming_mode_desktop_shortcut_matches_pin() -> None:
    assert GAMING_SHORTCUT.is_file()
    lines = GAMING_SHORTCUT.read_text(encoding="utf-8").splitlines()
    fields = {}
    for line in lines:
        if "=" in line and not line.lstrip().startswith("#"):
            key, value = line.split("=", 1)
            fields.setdefault(key.strip(), value.strip())

    assert fields.get("Type") == "Application"
    assert fields.get("Name") == "Modo Gaming"
    assert fields.get("Exec") == " ".join(GAMING_COMMAND)
    assert fields.get("Icon") == "gaming-return"


def test_dock_fallback_default_also_keeps_the_gaming_pin() -> None:
    contents = (REPOSITORY_ROOT / "modules" / "dock" / "DockEntries.js").read_text(
        encoding="utf-8"
    )
    assert 'key: "gaming-mode"' in contents
    assert 'icon: "gaming-return"' in contents
    assert 'command: ["steamosctl", "switch-to-game-mode"]' in contents
    assert 'entryId: "steamos-gaming-mode.desktop"' in contents

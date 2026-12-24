"""Persistencia y ajuste opcional del recolor de iconos del dock.

El recolor vive en ``DockRecolor.js`` y se puede apagar desde la tarjeta
«Dock» de Barra y dock. La preferencia se guarda en ``dock.json`` como
``dockRecolor`` y todos los adaptadores que escriben ese archivo deben
declararla para no borrarla al anclar apps o mover el dock.
"""

from __future__ import annotations

import json
import subprocess
from pathlib import Path
from typing import Any, cast

import pytest

from tests.support.backend_helpers import build_backend

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarDockPanel.qml"
APPMENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
DEFAULT_DOCK = REPOSITORY_ROOT / "integration" / "config" / "caparazon" / "dock.json"


def _contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _matching_brace(contents: str, start: int) -> int:
    """Índice justo después de la llave que cierra la abierta en ``start``."""
    depth = 0
    index = start
    quote: str | None = None
    while index < len(contents):
        char = contents[index]
        if quote is not None:
            if char == "\\":
                index += 2
                continue
            if char == quote:
                quote = None
        elif char in ('"', "'"):
            quote = char
        elif contents.startswith("//", index):
            newline = contents.find("\n", index)
            index = len(contents) if newline < 0 else newline + 1
            continue
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return index + 1
        index += 1
    raise AssertionError("bloque sin cerrar")


def _json_adapter(contents: str, adapter_id: str) -> str:
    marker = f"id: {adapter_id}"
    marker_at = contents.index(marker)
    start = contents.rfind("JsonAdapter {", 0, marker_at)
    assert start >= 0, f"no se encuentra el JsonAdapter {adapter_id}"
    end = _matching_brace(contents, contents.index("{", start))
    return contents[start:end]


def _dock_card(contents: str) -> str:
    marker = 'title: "Dock"'
    title_at = contents.index(marker)
    start = contents.rfind("ConfigCard {", 0, title_at)
    assert start >= 0, "no se encuentra la tarjeta Dock"
    end = _matching_brace(contents, contents.index("{", start))
    return contents[start:end]


def _setting_switch(contents: str) -> str:
    start = contents.index("SettingSwitch {")
    end = _matching_brace(contents, contents.index("{", start))
    return contents[start:end]


def test_dock_reads_dock_recolor_and_passes_it_to_both_delegates() -> None:
    contents = _contents(DOCK)
    adapter = _json_adapter(contents, "pinsAdapter")

    assert "property bool dockRecolor: true" in adapter
    assert "property real dockRecolorStrength: 1.0" in adapter
    assert "readonly property bool recolorEnabled: pinsAdapter.dockRecolor !== false" in contents
    assert "readonly property real recolorStrength:" in contents

    row_start = contents.index("id: dockRowRepeater")
    column_start = contents.index("id: dockColumnRepeater")
    column_end = contents.index("function animateDockWidth", column_start)
    row_block = contents[row_start:column_start]
    column_block = contents[column_start:column_end]

    assert "recolorEnabled: dock.recolorEnabled" in row_block
    assert "recolorEnabled: dock.recolorEnabled" in column_block
    assert contents.count("recolorEnabled: dock.recolorEnabled") == 2
    assert "recolorStrength: dock.recolorStrength" in row_block
    assert "recolorStrength: dock.recolorStrength" in column_block
    assert contents.count("recolorStrength: dock.recolorStrength") == 2


def test_app_menu_adapter_preserves_dock_recolor_when_saving_pinned() -> None:
    contents = _contents(APPMENU)
    adapter = _json_adapter(contents, "pinsAdapter")

    assert "property var pinned: []" in adapter
    assert "property bool dockRecolor: true" in adapter
    assert "property real dockRecolorStrength: 1.0" in adapter
    # Al anclar se reescribe el adaptador completo: la clave debe sobrevivir.
    assert "pinsAdapter.pinned = list;" in contents
    assert "pinsFile.writeAdapter();" in contents


def test_dock_panel_exposes_set_dock_recolor_and_adapter() -> None:
    contents = _contents(PANEL)
    adapter = _json_adapter(contents, "dockAdapter")

    assert "property bool dockRecolor: true" in contents
    assert "property real dockRecolorStrength: 1.0" in contents
    assert "property bool dockRecolor: true" in adapter
    assert "property real dockRecolorStrength: 1.0" in adapter
    assert "root.dockRecolor = dockAdapter.dockRecolor !== false;" in contents
    assert "root.dockRecolorStrength =" in contents

    assert "function setDockRecolor(enabled)" in contents
    start = contents.index("function setDockRecolor(enabled)")
    end = contents.index("function setDockRecolorStrength(value)", start)
    block = contents[start:end]
    assert "const wanted = enabled === true;" in block
    assert "if (root.dockRecolor === wanted)" in block
    assert "root.dockRecolor = wanted;" in block
    assert '"caparazon-state", "set", root.dockPath' in block
    assert '"dockRecolor", wanted ? "true" : "false"' in block
    assert "dockWriter.running = true;" in block

    assert "function setDockRecolorStrength(value)" in contents
    start = contents.index("function setDockRecolorStrength(value)")
    end = contents.index("function movePinned", start)
    strength_block = contents[start:end]
    assert "const wanted = root.normalizeRecolorStrength(value);" in strength_block
    assert "root.dockRecolorStrength = wanted;" in strength_block
    assert '"dockRecolorStrength", String(wanted)' in strength_block
    assert "dockWriter.running = true;" in strength_block
    assert "function normalizeRecolorStrength(value)" in contents
    assert "python3" not in contents


def test_dock_panel_has_the_recolor_switch_in_the_dock_card() -> None:
    contents = _contents(PANEL)
    card = _dock_card(contents)

    assert "SettingSwitch {" in card
    switch = _setting_switch(card)
    assert "Layout.fillWidth: true" in switch
    assert 'label: "Recolorear iconos"' in switch
    assert "Tiñe los iconos con la paleta elegida y su estado." in switch
    assert "Apágalo para ver sus colores originales." in switch
    assert "value: root.dockRecolor" in switch
    assert "onToggled: root.setDockRecolor(!root.dockRecolor)" in switch
    assert "Theme." not in switch  # SettingSwitch ya aporta los tokens del tema

    # La intensidad del tinte se ajusta en la misma tarjeta del dock.
    label_at = card.index('label: "Intensidad del tinte"')
    start = card.rfind("SettingSlider {", 0, label_at)
    assert start >= 0
    slider = card[start:_matching_brace(card, card.index("{", start))]
    assert 'label: "Intensidad del tinte"' in slider
    assert "from: 20" in slider
    assert "to: 100" in slider
    assert "value: Math.round(root.dockRecolorStrength * 100)" in slider
    assert "onCommitted: (value) => root.setDockRecolorStrength(value / 100)" in slider
    assert "QtQuick.Controls" not in contents


@pytest.fixture(scope="module")
def state_binary(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend("caparazon-state", tmp_path_factory.mktemp("state-bin"))


def test_dock_updates_write_recolor_atomically_and_keep_the_rest(
    state_binary: Path, tmp_path: Path
) -> None:
    dock_file = tmp_path / "dock.json"
    seed: dict[str, Any] = {
        "dockPinned": True,
        "dockScale": 0.95,
        "pinned": [{"key": "zen"}],
        "extra": "se conserva",
    }
    dock_file.write_text(json.dumps(seed), encoding="utf-8")

    def run_op(*args: str) -> dict[str, Any]:
        result = subprocess.run(  # noqa: S603
            [str(state_binary), *args],
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
        assert result.returncode == 0, result.stderr
        assert not list(tmp_path.glob("*.tmp"))
        return cast(
            "dict[str, Any]",
            json.loads(dock_file.read_text(encoding="utf-8")),
        )

    disabled = run_op("set", str(dock_file), "dockRecolor", "false")
    assert disabled["dockRecolor"] is False
    assert disabled["dockPinned"] is True
    assert disabled["dockScale"] == 0.95
    assert disabled["pinned"] == seed["pinned"]
    assert disabled["extra"] == seed["extra"]

    pinned_off = run_op("set", str(dock_file), "dockPinned", "false")
    assert pinned_off["dockPinned"] is False
    assert pinned_off["dockRecolor"] is False

    enabled = run_op("set", str(dock_file), "dockRecolor", "true")
    assert enabled["dockRecolor"] is True
    assert enabled["dockPinned"] is False
    assert enabled["pinned"] == seed["pinned"]

    soft = run_op("set", str(dock_file), "dockRecolorStrength", "0.55")
    assert soft["dockRecolorStrength"] == 0.55
    assert soft["dockRecolor"] is True
    low = run_op("set", str(dock_file), "dockRecolorStrength", "0.01")
    assert low["dockRecolorStrength"] == 0.2
    high = run_op("set", str(dock_file), "dockRecolorStrength", "7")
    assert high["dockRecolorStrength"] == 1.0
    broken = run_op("set", str(dock_file), "dockRecolorStrength", "no-es-numero")
    assert broken["dockRecolorStrength"] == 1.0

    scaled = run_op("set", str(dock_file), "dockScale", "1.1")
    assert scaled["dockScale"] == 1.1


def test_dock_list_operations_reorder_and_remove_pinned(
    state_binary: Path, tmp_path: Path
) -> None:
    dock_file = tmp_path / "dock.json"
    dock_file.write_text(
        json.dumps({"pinned": ["a", "b", "c"], "keep": True}),
        encoding="utf-8",
    )
    for args in (
        ("list-move", str(dock_file), "pinned", "0", "1"),
        ("list-move", str(dock_file), "pinned", "2", "-1"),
        ("list-remove", str(dock_file), "pinned", "1"),
    ):
        result = subprocess.run(  # noqa: S603
            [str(state_binary), *args],
            capture_output=True,
            text=True,
            check=False,
        )
        assert result.returncode == 0, result.stderr
    data = json.loads(dock_file.read_text(encoding="utf-8"))
    assert data == {"pinned": ["b", "a"], "keep": True}


def test_default_dock_config_declares_recolor_enabled() -> None:
    data = cast(
        "dict[str, Any]",
        json.loads(_contents(DEFAULT_DOCK)),
    )

    assert data["dockRecolor"] is True
    assert data["dockRecolorStrength"] == 1.0

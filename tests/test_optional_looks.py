"""Dos opciones de aspecto, apagadas mientras nadie las encienda.

- Barra completa: de borde a borde, sin la forma de muesca.
- Dock con los iconos originales del tema de KDE, sin el tinte del estilo.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
SMART_HIDE = REPOSITORY_ROOT / "modules" / "bar" / "BarSmartHide.js"
DOCK_APP = REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


@pytest.mark.parametrize("option", ["barFull", "dockOriginalIcons"])
def test_the_option_is_off_by_default_and_is_saved(option: str) -> None:
    contents = read(LAYOUT)

    # Una vez en ShellLayout y otra en el adaptador del archivo.
    assert contents.count(f"property bool {option}: false") == 2
    assert f'\\"{option}\\":" + (root.{option} ? "true" : "false")' in contents
    assert f"root.{option} = adapter.{option} === true;" in contents
    signal = f"on{option[0].upper()}{option[1:]}Changed"
    assert f"{signal}: if (!root.syncing) root.save()" in contents


def test_the_saved_file_is_valid_json() -> None:
    """save() arma el JSON a mano: una coma de más borraría los ajustes."""
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    body = re.search(
        r'"bash",\n\s*("\{.*?\}"),\n\s*root\.configPath', read(LAYOUT), re.DOTALL
    )
    assert body is not None
    script = f"""
        const root = {{barOnPrimary: true, barOnSecondary: false, dockOnPrimary: true,
            dockOnSecondary: true, barPosition: "top", dockPosition: "bottom",
            barAnchored: true, barWidth: 0.88, mareaActive: false,
            savedBarPosition: "top", savedDockPosition: "bottom", savedBarWidth: 0.88,
            barFull: true, dockOriginalIcons: true}};
        process.stdout.write({body.group(1)});
    """
    result = subprocess.run(
        [node, "-e", script], capture_output=True, text=True, check=True
    )
    saved = json.loads(result.stdout)

    assert saved["barFull"] is True
    assert saved["dockOriginalIcons"] is True
    assert saved["savedBarWidth"] == 0.88


def test_the_full_bar_has_no_notch() -> None:
    contents = read(BAR)

    assert "readonly property bool full: ShellLayout.barFull && !bar.marea" in contents
    assert "readonly property int rt: bar.full ? 0 : Theme.radiusTop" in contents
    assert "readonly property int rb: bar.full ? 0 : Theme.radius" in contents


def test_the_full_bar_is_clickable_up_to_the_corners() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    metrics = {
        "position": "top", "surfaceWidth": 1536, "surfaceHeight": 52,
        "barThickness": 40, "shadowPad": 12, "sidePad": 0, "hotEdge": 6,
    }
    script = f"""{read(SMART_HIDE)}
        console.log(JSON.stringify(maskRect('anchored', {json.dumps(metrics)})));
    """
    result = subprocess.run(
        [node, "-e", script], capture_output=True, text=True, check=True
    )

    assert json.loads(result.stdout) == {"x": 0, "y": 0, "width": 1536, "height": 40}
    assert "sidePad: bar.full ? 0 : Theme.shadowPad" in read(BAR)


def test_the_dock_can_show_the_original_icons() -> None:
    contents = read(DOCK_APP)

    assert "colorization: ShellLayout.dockOriginalIcons ? 0.0 : 1.0" in contents


def test_the_panel_offers_both_switches() -> None:
    """En su propia fila: con tres por fila los nombres quedaban cortados."""
    contents = read(PANEL)

    assert '"Barra completa" : "Iconos originales"' in contents
    assert "ShellLayout.setBarFull(!ShellLayout.barFull)" in contents
    assert (
        "ShellLayout.setDockOriginalIcons(!ShellLayout.dockOriginalIcons)" in contents
    )


def test_the_full_bar_switch_is_hidden_in_marea() -> None:
    """Marea ya usa todo el ancho, y con su aviso la fila no cabía."""
    contents = read(PANEL)
    end = contents.index('"Barra completa" : "Iconos originales"')
    block = contents[contents.rindex("CompactToggle {", 0, end) : end]

    assert 'visible: root.configuring !== "bar" || !ShellLayout.mareaActive' in block

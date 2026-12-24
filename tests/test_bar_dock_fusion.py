"""Barra unificada: el dock se dibuja en la misma línea que la barra.

Cuando barra y dock comparten borde, el panel independiente del dock se
oculta y sus apps se integran en la fila/columna de la barra. Nunca se apilan
ni se superponen dos superficies.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
FUSION_JS = REPOSITORY_ROOT / "theme" / "BarDockFusion.js"
SHELL_LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
INTEGRATED = REPOSITORY_ROOT / "modules" / "dock" / "IntegratedDock.qml"


def text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def node() -> str:
    found = shutil.which("node")
    if found is None:
        pytest.skip("node no disponible")
    return found


def run_js(source: str):
    script = (
        f"const F = require({json.dumps(str(FUSION_JS))});\n"
        + source
    )
    result = subprocess.run(
        [node(), "-e", script],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_same_edge_unifies_default_and_integrated_but_not_floating_marea() -> None:
    assert run_js("""
const out = {
  top: F.sameEdge('top', 'top', 'default', false),
  bottom: F.sameEdge('bottom', 'bottom', 'default', false),
  left: F.sameEdge('left', 'left', 'default', false),
  right: F.sameEdge('right', 'right', 'default', false),
  integrated: F.sameEdge('top', 'top', 'integrated', false),
  other: F.sameEdge('top', 'bottom', 'default', false),
  floating: F.sameEdge('top', 'top', 'floating', false),
  marea: F.sameEdge('top', 'top', 'default', true)
};
process.stdout.write(JSON.stringify(out));
""") == {
        "top": True,
        "bottom": True,
        "left": True,
        "right": True,
        "integrated": True,
        "other": False,
        "floating": False,
        "marea": False,
    }


def test_inline_room_leaves_space_for_center_modules_and_edges() -> None:
    assert run_js("""
const out = {
  room: F.inlineRoom(120, 900, 160, 8),
  tight: F.inlineRoom(120, 300, 260, 8),
  invalid: F.inlineRoom(-10, 100, -5, -1),
  center: F.inlineCenterX(120, 900, 300, 12),
  centerTight: F.inlineCenterX(120, 300, 500, 12),
  widthNatural: F.inlineDockWidth(280, 400),
  widthClamped: F.inlineDockWidth(280, 180),
  widthZero: F.inlineDockWidth(280, 0)
};
process.stdout.write(JSON.stringify(out));
""") == {
        "room": 612,
        "tight": 0,
        "invalid": 100,
        "center": 360,
        "centerTight": 132,
        "widthNatural": 280,
        "widthClamped": 180,
        "widthZero": 0,
    }


def test_shell_layout_fuses_only_when_both_are_shown_on_the_same_edge() -> None:
    layout = text(SHELL_LAYOUT)
    assert "function dockShownFor(screen)" in layout
    assert "function barAndDockFused(screen)" in layout
    assert "root.effectiveBarPosition === root.effectiveDockPosition" in layout
    assert "root.barShownFor(screen)" in layout
    assert "root.dockShownFor(screen)" in layout
    assert "!root.mareaActive" in layout
    # Ya no existe el estado de superficies superpuestas de la versión anterior.
    assert "barRevealByScreen" not in layout
    assert "dockStateByScreen" not in layout
    assert "setDockState" not in layout
    assert "setBarReveal" not in layout


def test_bar_hosts_integrated_dock_in_the_same_line() -> None:
    bar = text(BAR)
    assert 'import "../dock"' in bar
    assert 'import "../../theme/BarDockFusion.js" as BarDockFusion' in bar
    assert "BarDockFusion.sameEdge(" in bar
    assert "ShellLayout.barAndDockFused(bar.screen)" in bar
    assert "readonly property bool fusedWithDock:" in bar
    # El dock integrado vive dentro del carril central (horizontal) y de la
    # columna central (vertical), como una sola línea.
    assert "IntegratedDock {" in bar
    assert "active: bar.fusedWithDock" in bar
    assert "maxLength: horizontalBar.inlineDockRoom" in bar
    assert "vertical: true" in bar
    assert "if (bar.fusedWithDock)" in bar
    assert "BarDockFusion.inlineRoom(" in bar
    assert "BarDockFusion.inlineCenterX(" in bar
    assert "onMusicRequested: bar.openMusicMenu()" in bar
    assert "onSwipeRequested: function(direction)" in bar
    assert "readonly property int sideMargin: bar.fusedWithDock ? 0" in bar
    # La superficie de la barra vuelve a ser la suya, sin fusiones apiladas.
    assert "fusionVisual" not in bar
    assert "fusionGeometry" not in bar
    assert "fusionEdgeMargin" not in bar
    assert "fused: bar.fusionVisual" not in bar


def test_dock_window_hides_the_independent_panel_when_it_is_integrated() -> None:
    dock = text(DOCK)
    assert 'import "../../theme/BarDockFusion.js" as BarDockFusion' in dock
    assert "BarDockFusion.sameEdge(" in dock
    assert "ShellLayout.barAndDockFused(dock.screen)" in dock
    assert "readonly property bool integratedIntoBar:" in dock
    assert "visible: ShellLayout.loaded && !dock.integratedIntoBar" in dock
    assert "exclusiveZone: dock.integratedIntoBar ? 0" in dock
    assert 'variant: "dock"' in dock
    assert "showBorder: true" in dock
    assert "fillColor: dock.dockBaseColor" in dock
    assert "fusionVisual" not in dock
    assert "fusionGeometry" not in dock
    assert "fusionEdgeMargin" not in dock


def test_integrated_dock_uses_real_dock_apps_and_single_line_layout() -> None:
    integrated = text(INTEGRATED)
    assert "DockEntries.defaultPinnedApps()" in integrated
    assert 'configHome + "/caparazon/dock.json"' in integrated
    assert "property var windowAppIds: []" in integrated
    assert "property string activeAppId: \"\"" in integrated
    assert "readonly property int buttonBox: 40" in integrated
    assert "MusicWidget {" in integrated
    assert "hasMusic: musicWidget.hasPlayer" in integrated
    assert "onActivated: root.musicRequested()" in integrated
    assert "DockApp {" in integrated
    assert "scale: root.compactScale" in integrated
    assert "dragEnabled: false" in integrated
    assert "swipeEnabled: true" in integrated
    assert "swipeRequested" in integrated
    assert "fitRatio" in integrated
    assert "scale: root.fitRatio" in integrated
    assert "Flickable {" in integrated
    assert "contentWidth: root.vertical" in integrated
    assert "DockMenu {" in integrated
    assert "menuClickCatcher" in integrated
    assert '"caparazon-wm", "window-action"' in integrated
    assert "QtQuick.Controls" not in integrated

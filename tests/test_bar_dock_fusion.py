"""Barra y dock comparten superficie cuando viven en el mismo borde."""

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
STYLED = REPOSITORY_ROOT / "components" / "StyledSurface.qml"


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


def test_same_edge_rejects_other_edge_floating_dock_and_marea() -> None:
    assert run_js("""
const out = {
  top: F.sameEdge('top', 'top', 'default', false),
  bottom: F.sameEdge('bottom', 'bottom', 'default', false),
  left: F.sameEdge('left', 'left', 'default', false),
  right: F.sameEdge('right', 'right', 'default', false),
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
        "other": False,
        "floating": False,
        "marea": False,
    }


def test_geometry_joins_the_dock_to_the_inner_edge_of_the_bar() -> None:
    base = {
        "screenWidth": 1920,
        "screenHeight": 1080,
        "barHeight": 40,
        "dockHeight": 52,
        "barWidthFrac": 0.88,
        "barInset": 0,
        "dockWidth": 500,
        "dockCollapsedLength": 500,
    }
    script = f"""
const base = {json.dumps(base)};
const out = {{}};
for (const position of ['top', 'bottom', 'left', 'right'])
  out[position] = F.geometry(Object.assign({{}}, base, {{ position }}));
process.stdout.write(JSON.stringify(out));
"""
    result = run_js(script)
    top = result["top"]
    assert top["barX"] == 115
    assert top["barWidth"] == 1690
    assert top["barY"] == 0
    assert top["dockX"] == 710
    assert top["dockY"] == 40
    assert top["dockWidth"] == 500
    assert top["dockHeight"] == 52
    assert top["unionY"] == 0
    assert top["unionHeight"] == 92
    assert top["barOriginY"] == 0
    assert top["dockOriginY"] == 40
    assert top["unionX"] == top["barX"]
    assert top["unionWidth"] == top["barWidth"]

    bottom = result["bottom"]
    assert bottom["barY"] == 1040
    assert bottom["dockY"] == 988
    assert bottom["barOriginY"] == 52
    assert bottom["dockOriginY"] == 0

    left = result["left"]
    assert left["barX"] == 0
    assert left["dockX"] == 40
    assert left["barWidth"] == 40
    assert left["dockWidth"] == 52
    assert left["unionWidth"] == 92
    assert left["unionHeight"] == 1080

    right = result["right"]
    assert right["barX"] == 1880
    assert right["dockX"] == 1828
    assert right["unionX"] == 1828
    assert right["unionWidth"] == 92
    assert right["barOriginX"] == 52
    assert right["dockOriginX"] == 0


def test_margins_keep_the_bar_outer_when_both_are_dynamic() -> None:
    info = {
        "barHeight": 40,
        "barInset": 0,
        "dockHeight": 52,
    }
    assert run_js(f"""
const info = {json.dumps(info)};
const out = {{
  exposed: F.dockMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: false, barRevealed: true }})),
  hidden: F.dockMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: false, barRevealed: false }})),
  anchoredBar: F.dockMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: true, barRevealed: true }})),
  anchoredDockRevealed: F.barMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: false, barRevealed: true, dockAnchored: true }})),
  anchoredDockHidden: F.barMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: false, barRevealed: false, dockAnchored: true }})),
  dynamicDock: F.barMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: false, barRevealed: true, dockAnchored: false }})),
  anchoredBarMargin: F.barMargin(Object.assign({{}}, info, {{
    active: true, barAnchored: true, barRevealed: true, dockAnchored: true }})),
  inactive: F.dockMargin(Object.assign({{}}, info, {{
    active: false, barAnchored: false, barRevealed: true }}))
}};
process.stdout.write(JSON.stringify(out));
""") == {
        "exposed": 40,
        "hidden": 0,
        "anchoredBar": 0,
        "anchoredDockRevealed": -92,
        "anchoredDockHidden": -52,
        "dynamicDock": 0,
        "anchoredBarMargin": 0,
        "inactive": 0,
    }


def test_shell_layout_tracks_live_state_for_the_fusion() -> None:
    layout = text(SHELL_LAYOUT)
    assert "property var barRevealByScreen: ({})" in layout
    assert "property var dockStateByScreen: ({})" in layout
    assert "function setBarReveal(screen, revealed)" in layout
    assert "function setDockState(screen, anchored, active, width, collapsedLength)" in layout
    assert "function barRevealedFor(screen)" in layout
    assert "function dockAnchoredFor(screen)" in layout
    assert "function dockActiveFor(screen)" in layout
    assert "function dockShownFor(screen)" in layout
    assert "function barAndDockFused(screen)" in layout
    assert "root.effectiveBarPosition === root.effectiveDockPosition" in layout


def test_bar_and_dock_wire_fusion_state_margins_and_surface() -> None:
    bar = text(BAR)
    dock = text(DOCK)
    assert 'import "../../theme/BarDockFusion.js" as BarDockFusion' in bar
    assert 'import "../../theme/BarDockFusion.js" as BarDockFusion' in dock
    assert "readonly property bool fusedWithDock:" in bar
    assert "readonly property bool fusionVisual:" in bar
    assert "BarDockFusion.geometry({" in bar
    assert "BarDockFusion.barMargin({" in bar
    assert "ShellLayout.setBarReveal(bar.screen, bar.wantsReveal)" in bar
    assert "top: bar.position === \"top\" ? bar.fusionEdgeMargin : 0" in bar
    assert "fused: bar.fusionVisual" in bar
    assert "fusedX: bar.fusionGeometry.barOriginX" in bar
    assert "fusedWidth: bar.fusionGeometry.unionWidth" in bar

    assert "readonly property bool fusedWithBar:" in dock
    assert "readonly property bool fusionVisual:" in dock
    assert "BarDockFusion.geometry({" in dock
    assert "BarDockFusion.dockMargin({" in dock
    assert "ShellLayout.setDockState(dock.screen, dock.dockPinned," in dock
    assert "top: dock.position === \"top\" ? dock.fusionEdgeMargin : 0" in dock
    assert "variant: dock.fusionVisual ? \"bar\" : \"dock\"" in dock
    assert "showBorder: !dock.fusionVisual" in dock
    assert "fused: dock.fusionVisual" in dock
    assert "fusedX: dock.fusionGeometry.dockOriginX" in dock
    assert "fillColor: dock.fusionVisual" in dock


def test_styled_surface_draws_one_continuous_opaque_surface_when_fused() -> None:
    surface = text(STYLED)
    assert "property bool fused: false" in surface
    assert "property real fusedX: 0" in surface
    assert "property real fusedY: 0" in surface
    assert "property real fusedWidth: 0" in surface
    assert "property real fusedHeight: 0" in surface
    assert "const fusedOpaque = root.fused && opacity > 0.01 && opacity < 0.99;" in surface
    assert "ctx.globalAlpha = fusedOpaque ? 1 : 0.55;" in surface
    assert "const fullW = root.fused && root.fusedWidth > 0 ? root.fusedWidth : w;" in surface
    assert "const fullH = root.fused && root.fusedHeight > 0 ? root.fusedHeight : h;" in surface
    assert "ctx.translate(-offX / fullW, -offY / fullH);" in surface
    assert "const centerX = fullW / 2;" in surface
    assert "const px = centerX + relX - offX;" in surface
    assert "onFusedChanged: canvas.requestPaint()" in surface

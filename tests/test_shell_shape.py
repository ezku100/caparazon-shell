"""La forma del shell se elige aparte del estilo y de la paleta."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
STYLE_PROFILES = REPOSITORY_ROOT / "theme" / "StyleProfiles.js"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
THEME_STYLE = REPOSITORY_ROOT / "theme" / "ThemeStyle.qml"
FORMA_PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "FormaPanel.qml"
APPEARANCE_PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "AppearancePanel.qml"
SHELL_PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")


def _node() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


def _shape_payload() -> dict:
    script = r"""
"use strict";
const S = require(__MODULE__);
const base = S.profile("liquid-glass");
const before = JSON.stringify(base);
const auto = S.applyShape("liquid-glass", { bar: "auto", dock: "auto", corners: "auto" });
const custom = S.applyShape("liquid-glass", { bar: "lip", dock: "default", corners: "square" });
const island = S.applyShape("liquid-glass", { bar: "lip", dock: "island" });
const cut = S.applyShape("liquid-glass", { bar: "contained", dock: "integrated", corners: "cut" });
const lithicRound = S.applyShape("lithic", { corners: "round" });
const retroRound = S.applyShape("retro", { corners: "round" });
const caparazonAuto = S.applyShape("caparazon", { bar: "auto", dock: "auto", corners: "auto" });
const invalid = S.applyShape("liquid-glass", { bar: "nope", dock: "nope", corners: "nope" });
const unknownProfile = S.applyShape("no-existe", { bar: "pill" });
process.stdout.write(JSON.stringify({
  before, after: JSON.stringify(S.profile("liquid-glass")),
  auto, custom, island, cut, lithicRound, retroRound, caparazonAuto, invalid, unknownProfile
}));
""".replace("__MODULE__", json.dumps(str(STYLE_PROFILES)))
    result = subprocess.run(  # noqa: S603
        [_node(), "-e", script], capture_output=True, text=True, timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_apply_shape_overrides_only_the_requested_axes() -> None:
    data = _shape_payload()

    # No muta el catálogo original.
    assert data["before"] == data["after"]
    # auto mantiene la forma propia del perfil.
    auto = data["auto"]
    assert auto["bar"]["shape"] == "pill"
    assert auto["dock"]["variant"] == "floating"
    assert auto["corners"] == "round"
    assert auto["roundness"] == 14
    # Barra, dock y esquinas se pueden cambiar por separado.
    custom = data["custom"]
    assert custom["bar"]["shape"] == "lip"
    assert custom["dock"]["variant"] == "default"
    assert custom["corners"] == "round"
    assert custom["roundness"] == 0
    assert custom["chamfer"] == 0
    assert custom["id"] == "liquid-glass"
    # "island" es el alias amigable de la isla (dock flotante) y no toca la barra.
    island = data["island"]
    assert island["bar"]["shape"] == "lip"
    assert island["dock"]["variant"] == "floating"
    # El chaflán a 45° activa corners "cut" y anula el redondeo.
    cut = data["cut"]
    assert cut["bar"]["shape"] == "contained"
    assert cut["dock"]["variant"] == "integrated"
    assert cut["corners"] == "cut"
    assert cut["roundness"] == 0
    assert cut["chamfer"] == 8
    # Un perfil cortado puede volver a esquinas redondeadas.
    assert data["lithicRound"]["corners"] == "round"
    assert data["lithicRound"]["chamfer"] == 0
    assert data["lithicRound"]["roundness"] == 16
    assert data["retroRound"]["corners"] == "round"
    assert data["retroRound"]["roundness"] == 16
    assert data["retroRound"]["chamfer"] == 0
    # Entradas inválidas se ignoran sin romper la forma del perfil.
    assert data["invalid"]["bar"]["shape"] == "pill"
    assert data["invalid"]["dock"]["variant"] == "floating"
    assert data["invalid"]["corners"] == "round"
    assert data["unknownProfile"]["id"] == "caparazon"
    assert data["unknownProfile"]["bar"]["shape"] == "pill"


def test_theme_resolves_effective_profile_with_shape_overrides() -> None:
    theme = THEME.read_text(encoding="utf-8")

    assert "readonly property var shapeOverrides:" in theme
    assert 'readonly property string shapeBarPreference: ThemeStyle.shapeBar || "auto"' in theme
    assert 'readonly property string shapeDockPreference: ThemeStyle.shapeDock || "auto"' in theme
    assert 'readonly property string shapeCornersPreference: ThemeStyle.shapeCorners || "auto"' in theme
    assert "bar: theme.shapeBarPreference" in theme
    assert "dock: theme.shapeDockPreference" in theme
    assert "corners: theme.shapeCornersPreference" in theme
    assert "StyleProfiles.applyShape(" in theme
    assert "StyleProfiles.profile(theme.profileId)" in theme
    assert "readonly property string barShape: theme.barStyle.shape" in theme
    assert "readonly property string dockVariant: theme.dockStyle.variant" in theme
    assert "StyleProfiles.roundnessOf(theme.styleProfile)" in theme
    assert "StyleProfiles.cornersOf(theme.styleProfile)" in theme


def test_theme_style_persists_shape_independently_from_profile_and_palette() -> None:
    contents = THEME_STYLE.read_text(encoding="utf-8")

    for token in (
        'property string shapeBar: "auto"',
        'property string shapeDock: "auto"',
        'property string shapeCorners: "auto"',
        "function setShapeBar(value)",
        "function setShapeDock(value)",
        "function setShapeCorners(value)",
        "function setShape(bar, dock, corners)",
        "root.shapeBarOptions.indexOf(adapter.shapeBar)",
        'const adapterDock = adapter.shapeDock === "island"',
        "root.shapeDockOptions.indexOf(adapterDock)",
        "root.shapeCornerOptions.indexOf(adapter.shapeCorners)",
        "onShapeBarChanged: if (!root.syncing) root.save()",
        "onShapeDockChanged: if (!root.syncing) root.save()",
        "onShapeCornersChanged: if (!root.syncing) root.save()",
        '\\"shapeBar\\":',
        '\\"shapeDock\\":',
        '\\"shapeCorners\\":',
    ):
        assert token in contents, token


def test_forma_panel_offers_independent_shape_controls() -> None:
    contents = FORMA_PANEL.read_text(encoding="utf-8")

    for token in (
        "ColumnLayout {",
        'label: "Del estilo"',
        'label: "Labio"',
        'label: "Contenida"',
        'label: "Píldora"',
        'label: "Clásico"',
        'label: "Isla"',
        'label: "Integrado"',
        'label: "Redondeadas"',
        'label: "Rectas"',
        'label: "Chaflán 45°"',
        "ThemeStyle.setShapeBar(key)",
        "ThemeStyle.setShapeDock(key)",
        "ThemeStyle.setShapeCorners(key)",
        'ThemeStyle.setShape("auto", "auto", "auto")',
        "Theme.surfaceItemColor(",
        "component ShapePreviewCard: StyledSurface {",
        "Canvas {",
        "function paintPreview(",
        "function barLipPath(",
        "function dockLipPath(",
        'onPicked: (key) => shapePanel.pickBar(key)',
        'onPicked: (key) => shapePanel.pickDock(key)',
        "selected: ThemeStyle.shapeBar === modelData.key",
        "selected: ThemeStyle.shapeDock === modelData.key",
    ):
        assert token in contents, token
    assert "QtQuick.Controls" not in contents
    assert not HEX_COLOR.search(contents)
    # No depende de presets/escenas.
    assert "Preset" not in contents


def test_appearance_and_shell_panels_use_forma_not_presets() -> None:
    appearance = APPEARANCE_PANEL.read_text(encoding="utf-8")
    shell = SHELL_PANEL.read_text(encoding="utf-8")

    assert "FormaPanel {" in appearance
    assert "StyleProfilesPanel {" in appearance
    assert "PresetsPanel {" not in appearance
    assert 'label: "Perfiles"' not in appearance
    assert "FormaPanel" in appearance
    assert "PresetsPanel {" not in shell


def test_island_is_the_friendly_alias_of_floating_dock() -> None:
    style = THEME_STYLE.read_text(encoding="utf-8")
    panel = FORMA_PANEL.read_text(encoding="utf-8")
    assert 'if (value === "island")' in style
    assert 'value = "floating";' in style
    assert 'adapter.shapeDock === "island"' in style
    assert 'label: "Isla"' in panel
    assert 'label: "Isla", note: "Dock flotante' in panel

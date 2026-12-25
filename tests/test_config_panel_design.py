"""Contrato visual del rediseño de Configs de Caparazón Shell.

La propuesta original era una FloatingWindow independiente. En Caparazón la
categoría vive dentro del menú secundario, así que el tablero debe seguir
usando el rail global, el scroll del panel y los tokens del tema.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"
PANEL = SECOND_MENU / "ShellConfigPanel.qml"
CARD = SECOND_MENU / "ConfigCard.qml"
ICON = SECOND_MENU / "ConfigIcon.qml"
TOGGLE = SECOND_MENU / "CompactToggle.qml"
POSITION = SECOND_MENU / "PositionPicker.qml"
SCALE = SECOND_MENU / "ScalePicker.qml"


def test_the_proposal_is_adapted_inside_the_existing_category() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "FloatingWindow" not in contents
    assert "ShellRoot" not in contents
    assert "ConfigCard {" in contents
    assert "Flickable {" in contents
    assert "contentHeight: body.implicitHeight" in contents
    assert 'text: "Configs de Caparazón Shell"' not in contents
    assert "AppearancePanel {" in contents
    assert "height: Math.max(leftColumn.implicitHeight" in contents


def test_the_dashboard_keeps_the_existing_functional_blocks() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    appearance = (SECOND_MENU / "AppearancePanel.qml").read_text(encoding="utf-8")
    for block in (
        'title: "Barra y dock"',
        'title: "Escala"',
        'title: "Música"',
        'title: "Shell"',
        'title: "Batería"',
    ):
        assert block in contents
    assert 'title: "Apariencia"' in appearance
    assert 'title: "Estilo visual"' in appearance or 'label: "Estilo visual"' in appearance
    assert 'label: "Paleta"' in appearance
    assert 'label: "Forma"' in appearance
    assert 'label: "Perfiles"' not in appearance

    assert "openBarDockRequested" in contents
    bar_dock = (SECOND_MENU / "BarDockPanel.qml").read_text(encoding="utf-8")
    assert "ShellLayout.setBarOnPrimary" in bar_dock
    assert "ShellLayout.setBarOnSecondary" in bar_dock
    assert "ShellLayout.setDockOnPrimary" in bar_dock
    assert "ShellLayout.setDockOnSecondary" in bar_dock
    assert "ThemeStyle.setStyle(paletteCard.modelData.key)" in appearance
    assert "root.setScale(scaleChip.modelData.key)" in contents
    assert "root.musicSettings.setVisualizer" in contents


def test_the_dashboard_uses_theme_tokens_instead_of_the_proposal_palette() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Theme.m3Primary" in contents
    bar_dock = (SECOND_MENU / "BarDockPanel.qml").read_text(encoding="utf-8")
    assert "Theme.m3SurfaceContainer" in bar_dock
    assert "Theme.textDim" in contents
    card = CARD.read_text(encoding="utf-8")
    assert "StyledSurface {" in card
    assert 'variant: "card"' in card
    assert "radius: Theme.radiusCard" in card
    assert "color: Theme.chip" not in card
    for hard_coded_color in ("#9333ea", "#a855f7", "#121214", "#1b1b1f"):
        assert hard_coded_color not in contents


def test_the_new_components_are_small_and_reusable() -> None:
    for component in (CARD, ICON, TOGGLE, POSITION, SCALE):
        assert component.is_file()
        assert component.stat().st_size < 12_000

    icon = ICON.read_text(encoding="utf-8")
    assert "Canvas" not in icon
    assert "QtQuick.Controls" not in icon
    assert 'import "../icons"' in icon
    assert 'import "../icons/LineIcons.js" as LineIcons' in icon
    assert "LineIcon {" in icon
    assert "LineIcons.lineName(root.kind)" in icon
    assert "property string kind" in icon
    assert "property color color" in icon
    assert "implicitWidth: 18" in icon
    assert "implicitHeight: 18" in icon
    assert 'return resolved.length > 0 ? resolved : "layout";' in icon

    scale = SCALE.read_text(encoding="utf-8")
    assert "required property var options" in scale
    assert "signal picked(string key)" in scale
    assert "root.indexForX(mouseX)" in scale

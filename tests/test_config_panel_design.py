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
    assert "height: root.height" in contents


def test_the_dashboard_keeps_the_existing_functional_blocks() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    for block in (
        'title: "Apariencia"',
        'title: "Barra y dock"',
        'title: "Estilo"',
        'title: "Shell"',
    ):
        assert block in contents

    # La tarjeta Música se retiró por ahora: el visualizador compacto queda
    # en vinilo por defecto y el de fondo sigue en la categoría Diseño.
    assert 'title: "Música"' not in contents
    assert "musicSettings" not in contents
    assert "visualizerRows" not in contents
    assert 'label: "Vinilo"' not in contents
    assert 'label: "Cassette"' not in contents

    assert "ShellLayout.setBarOnPrimary" in contents
    assert "ShellLayout.setBarOnSecondary" in contents
    assert "ShellLayout.setDockOnPrimary" in contents
    assert "ShellLayout.setDockOnSecondary" in contents
    assert "ThemeStyle.setStyle(row.modelData.key)" in contents
    assert "root.setScale(scaleChip.modelData.key)" in contents
    assert "desktopVisualizer" not in contents
    assert 'text: "Compacto"' not in contents

    # La tarjeta Estilo acoge las formas, el filo de énfasis y el tinte de
    # iconos con chips compactos, sin descripciones largas; la escala vive
    # ahora en la tarjeta Shell junto a actualización y sonidos.
    assert "property var shellShapeRows" in contents
    assert "ShellLayout.setShellShape(shellStyleChip.modelData.key)" in contents
    assert "ShellLayout.setShellBorder(!ShellLayout.shellBorder)" in contents
    for label in ('label: "Caparazón"', 'label: "Cápsula"', 'label: "Retro"',
                  'label: "Filo de énfasis"',
                  'label: "Dock"', 'label: "Menú"'):
        assert label in contents
    assert "ShellLayout.setDockIconTint(!ShellLayout.dockIconTint)" in contents
    assert "ShellLayout.setAppMenuIconTint(!ShellLayout.appMenuIconTint)" in contents
    assert "shellBorderWidthRows" in contents
    assert 'text: "Tinte"' in contents


def test_the_design_category_moves_the_background_visualizer_settings() -> None:
    design = (SECOND_MENU / "DesignPanel.qml").read_text(encoding="utf-8")
    panel = PANEL.read_text(encoding="utf-8")
    menu = (SECOND_MENU / "SecondMenu.qml").read_text(encoding="utf-8")

    assert "root.musicSettings.setDesktopVisualizerMode" in design
    assert "root.musicSettings.setDesktopVisualizerSecondary" in design
    assert "setVisualizer" not in design
    assert 'label: "Diseño"' in menu
    assert "musicSettings" not in panel


def test_the_dashboard_uses_theme_tokens_instead_of_the_proposal_palette() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Theme.m3Primary" in contents
    assert "Theme.m3SurfaceContainer" in contents
    assert "Theme.textDim" in contents
    assert "color: Theme.chip" in CARD.read_text(encoding="utf-8")
    for hard_coded_color in ("#9333ea", "#a855f7", "#121214", "#1b1b1f"):
        assert hard_coded_color not in contents


def test_the_new_components_are_small_and_reusable() -> None:
    # ConfigIcon creció al añadir los iconos de los cuatro estilos nuevos.
    for component, limit in ((CARD, 12_000), (ICON, 16_000),
                             (TOGGLE, 12_000), (POSITION, 12_000),
                             (SCALE, 12_000)):
        assert component.is_file()
        assert component.stat().st_size < limit

    icon = ICON.read_text(encoding="utf-8")
    assert "Canvas" in icon
    assert 'root.kind === "palette"' in icon
    assert 'root.kind === "layout"' in icon

    scale = SCALE.read_text(encoding="utf-8")
    assert "required property var options" in scale
    assert "signal picked(string key)" in scale
    assert "root.indexForX(mouseX)" in scale

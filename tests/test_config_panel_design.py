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
PREVIEW = SECOND_MENU / "StylePreview.qml"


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
    ):
        assert block in contents

    # La pestaña Shell va sin cabecera de tarjeta: su hero (emblema,
    # versión y estado) hace de cabecera; la categoría sigue etiquetada
    # en la pestaña superior.
    assert 'label: "Shell"' in contents
    assert "showHeader: false" in contents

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

    # La tarjeta Estilo acoge las formas, el filo de énfasis, el tinte de
    # iconos, la escala y los sonidos; la tarjeta Shell queda dedicada a
    # las actualizaciones con su estado y acción principal.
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


def test_the_panel_uses_four_filling_tabs_without_sliders() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    for tab in ('label: "Colores"', 'label: "Estilo"',
                'label: "Barra y dock"', 'label: "Shell"'):
        assert tab in contents
    assert 'property string tab: "colores"' in contents
    assert "root.tab === " in contents
    assert "readonly property real dashboardHeight" in contents
    assert "SettingSlider" not in contents
    assert "QuickSlider" not in contents


def test_the_shell_tab_uses_the_split_update_layout() -> None:
    """La pestaña Shell es un split 40/60: a la izquierda el hero con su
    anillo de progreso con glow y las acciones; a la derecha la información
    del sistema, el historial reciente y las opciones de actualización."""
    contents = PANEL.read_text(encoding="utf-8")

    # Columna izquierda: hero al 40% con anillo de progreso y glow.
    assert "* 0.40)" in contents
    assert "id: emblemRing" in contents
    assert "shadowBlur" in contents
    assert "ringSweep" in contents
    # Metadatos clave y acciones.
    assert 'text: "Caparazón Shell v"' in contents
    assert '"Sistema actualizado"' in contents
    assert '"Registro de cambios"' in contents

    # Columna derecha: los tres paneles con sus datos en vivo.
    assert 'text: "Información del sistema"' in contents
    assert 'text: "Historial reciente"' in contents
    assert 'text: "Opciones de actualización"' in contents
    assert "UpdateStatus.setAutoCheck" in contents
    assert "UpdateStatus.setBackgroundDownload" in contents
    assert "UpdateStatus.setChannel" in contents
    assert "root.shellChannelRows" in contents

    # Los paneles miden lo que su contenido necesita y la columna se
    # desplaza si el submenú fuese más bajo que la pila: las tarjetas
    # nunca recortan su contenido.
    assert "contentHeight: shellRightColumn.implicitHeight" in contents
    for content in ("systemInfoContent", "historyContent", "optionsContent"):
        assert f"{content}.implicitHeight + 20" in contents


def test_the_color_cards_render_their_own_style_preview() -> None:
    """Cada estilo de Apariencia se distingue sin leer el nombre: la
    tarjeta pinta el shader real de su familia con los colores de su
    propia paleta (StylePreview), no una muestra genérica."""
    contents = PANEL.read_text(encoding="utf-8")
    preview = PREVIEW.read_text(encoding="utf-8")

    # La tarjeta usa la miniatura real con la paleta de su estilo.
    assert "StylePreview {" in contents
    assert "styleKey: row.modelData.key" in contents
    assert "palette: root.previewFor(" in contents

    # La miniatura viste cada familia con su ShaderEffect vivo y le
    # inyecta los colores de la paleta del estilo (sin tocar los
    # componentes: asignación en la instancia).
    for surface in ("ComicSurface", "PixelSurface", "CrtSurface",
                    "NebulaSurface", "NevadaSurface", "AcuarelaSurface",
                    "TelaSurface", "LiquidGlass"):
        assert surface in preview
    for role in ("uPrimary", "uSecondary", "uTertiary", "uSurface",
                 "fill:"):
        assert role in preview
    # Las paletas sin shader enseñan bloques de color con sus acentos.
    assert "visible: !root.hasShader" in preview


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
    card = CARD.read_text(encoding="utf-8")
    assert "fill: Theme.chip" in card
    for hard_coded_color in ("#9333ea", "#a855f7", "#121214", "#1b1b1f"):
        assert hard_coded_color not in contents


def test_the_new_components_are_small_and_reusable() -> None:
    # ConfigIcon creció al añadir los iconos de los cuatro estilos nuevos.
    for component, limit in ((CARD, 12_000), (ICON, 17_000),
                             (TOGGLE, 12_000), (POSITION, 12_000),
                             (SCALE, 12_000), (PREVIEW, 12_000)):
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

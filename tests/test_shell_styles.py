"""Contrato de los estilos de shell y del tinte de iconos.

Las formas de la shell son Caparazón, Cápsula y Retro (ShellLayout.
shellShape); el filo de énfasis ya no forma parte de la forma: es un
interruptor aparte (shellBorder, apagado por defecto) con grosor y color
propios (Theme.shellOutlineWidth/shellOutlineColor). El filo llega a barra,
dock y las dos tarjetas: en barra y dock por trazo Shape y en las tarjetas
por el componente ShellOutline (el border de Rectangle se pixela en las
curvas). El tinte de los iconos del dock y del menú de apps se puede
encender o apagar por separado y todas las preferencias viven en
display.json junto al resto de la disposición.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
DOCK_APP = REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml"
MUSIC_BUTTON = REPOSITORY_ROOT / "modules" / "dock" / "MusicButton.qml"
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
APP_TILE = REPOSITORY_ROOT / "modules" / "appmenu" / "AppTile.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_theme_resolves_the_shell_outline_tokens() -> None:
    """El filo lee grosor y color de ShellLayout: sin color propio, el
    acento de la paleta."""
    theme = contents(THEME)

    assert "readonly property real  shellOutlineWidth: ShellLayout.shellBorderWidth" in theme
    assert "readonly property color shellOutlineColor:" in theme
    assert "? ShellLayout.shellBorderCustomColor : m3Primary" in theme


def test_the_layout_persists_shapes_borders_and_icon_tints() -> None:
    layout = contents(LAYOUT)
    adapter = layout.split("JsonAdapter {", 1)[1]

    # La forma y el filo son claves independientes; el filo nace apagado.
    assert 'property string shellShape: "caparazon"' in layout
    assert "property bool shellBorder: false" in layout
    assert "readonly property var shellBorderWidths: [1, 1.5, 2, 2.5, 3, 3.5, 4]" in layout
    assert "property real shellBorderWidth: 1.5" in layout
    assert 'property string shellBorderCustomColor: ""' in layout
    assert 'readonly property bool shellCapsule: root.shellShape === "capsula"' in layout
    assert '|| root.shellShape === "retro"' in layout
    assert "readonly property bool shellAccentBorder: root.shellBorder" in layout
    assert "property bool dockIconTint: true" in layout
    assert "property bool appMenuIconTint: false" in layout
    assert "property bool barAttachedToEdge: true" in layout
    assert "property bool dockAttachedToEdge: true" in layout
    assert "property int barFloatingGap: 10" in layout
    assert "property int dockFloatingGap: 10" in layout

    for key in (
        r'\"shellShape\"',
        r'\"shellBorder\"',
        r'\"shellBorderWidth\"',
        r'\"shellBorderCustomColor\"',
        r'\"dockIconTint\"',
        r'\"appMenuIconTint\"',
        r'\"barAttachedToEdge\"',
        r'\"dockAttachedToEdge\"',
        r'\"barFloatingGap\"',
        r'\"dockFloatingGap\"',
    ):
        assert key in layout
    assert "property bool dockIconTint: true" in adapter
    assert "property bool appMenuIconTint: false" in adapter
    assert "property bool barAttachedToEdge: true" in adapter
    assert "property bool dockAttachedToEdge: true" in adapter
    assert "property int barFloatingGap: 10" in adapter
    assert "property int dockFloatingGap: 10" in adapter

    assert "function validShellShape(value)" in layout
    assert 'return value === "caparazon" || value === "capsula"' in layout
    assert "function setShellShape(value)" in layout
    assert "function setShellBorder(value)" in layout
    assert "function validShellBorderWidth(value)" in layout
    assert "function setShellBorderWidth(value)" in layout
    assert "function setShellBorderCustomColor(value)" in layout
    assert "function setDockIconTint(value)" in layout
    assert "function setAppMenuIconTint(value)" in layout
    assert "function setBarAttachedToEdge(value)" in layout
    assert "function setDockAttachedToEdge(value)" in layout
    assert "function validFloatingGap(value)" in layout
    assert "function setBarFloatingGap(value)" in layout
    assert "function setDockFloatingGap(value)" in layout
    assert "onShellShapeChanged: if (!root.syncing) root.save()" in layout
    assert "onShellBorderChanged: if (!root.syncing) root.save()" in layout
    assert "onShellBorderWidthChanged: if (!root.syncing) root.save()" in layout
    assert "onShellBorderCustomColorChanged: if (!root.syncing) root.save()" in layout
    assert "onDockIconTintChanged: if (!root.syncing) root.save()" in layout
    assert "onAppMenuIconTintChanged: if (!root.syncing) root.save()" in layout
    assert "onBarAttachedToEdgeChanged: if (!root.syncing) root.save()" in layout
    assert "onDockAttachedToEdgeChanged: if (!root.syncing) root.save()" in layout
    assert "onBarFloatingGapChanged: if (!root.syncing) root.save()" in layout
    assert "onDockFloatingGapChanged: if (!root.syncing) root.save()" in layout
    assert "adapter.dockIconTint !== false" in layout
    assert "adapter.appMenuIconTint === true" in layout
    assert "adapter.barAttachedToEdge !== false" in layout
    assert "adapter.dockAttachedToEdge !== false" in layout
    assert "root.validFloatingGap(adapter.barFloatingGap)" in layout
    assert "root.validFloatingGap(adapter.dockFloatingGap)" in layout

    # Legado: display.json antiguo guardaba forma y filo en una sola clave
    # (shellStyle: "capsula-borde"…). Se parte al cargar y el adapter
    # conserva la clave para leerla.
    assert "function legacyShellShape(style)" in layout
    assert "function legacyShellBorder(style)" in layout
    assert 'if (style === "capsula-borde")\n            return "capsula";' in layout
    assert 'return style === "borde" || style === "capsula-borde"' in layout
    assert "property string shellStyle: \"\"" in adapter
    assert "property string shellShape: \"\"" in adapter
    assert "property bool shellBorder: false" in adapter
    assert "property real shellBorderWidth: 1.5" in adapter
    assert "property string shellBorderCustomColor: \"\"" in adapter
    assert "if (root.validShellShape(adapter.shellShape))" in layout
    assert "const legacyShape = root.legacyShellShape(adapter.shellStyle);" in layout
    assert "root.shellBorder = root.legacyShellBorder(adapter.shellStyle);" in layout
    assert "root.validShellBorderWidth(adapter.shellBorderWidth)" in layout


def test_the_bar_width_modes_and_full_width_gap() -> None:
    """Los tres modos de ancho del panel —Normal (0.88), Compacto (0.72)
    y Completo (1.0)—. El ancho se persiste con el resto. En Completo se
    puede elegir un aire lateral de 0/5/10/15/20/30 px."""
    layout = contents(LAYOUT)
    bar = contents(BAR)
    panel = contents(PANEL)

    assert "function setBarWidthPreset(preset)" in layout
    assert 'const width = preset === "full" ? 1.0' in layout
    assert r'\"barWidth\":' in layout
    # Aire lateral del modo Completo: opciones, valor por defecto 0 y
    # persistencia independiente. En Marea no aplica.
    assert "readonly property var fullWidthGapOptions: [0, 5, 10, 15, 20, 30]" in layout
    assert "property int barFullWidthGap: 0" in layout
    assert "function validFullWidthGap(value)" in layout
    assert "function setBarFullWidthGap(value)" in layout
    assert "onBarFullWidthGapChanged: if (!root.syncing) root.save()" in layout
    assert r'\"barFullWidthGap\":' in layout
    assert "property int barFullWidthGap: 0" in layout.split("JsonAdapter {", 1)[1]
    assert "root.validFullWidthGap(adapter.barFullWidthGap)" in layout
    assert "readonly property bool barFullWidth: !root.mareaActive" in layout
    # La barra usa ese aire como margen lateral en modo ancho; si no, su
    # fracción de siempre.
    assert "readonly property int sideMargin: ShellLayout.barFullWidth" in bar
    assert "? ShellLayout.barFullWidthGap" in bar
    assert ": Math.round(((screen ? screen.width : 1920) * (1 - ShellLayout.effectiveBarWidth)) / 2)" in bar
    # El panel ofrece las fichas de aire 0/5/10/15/20/30 en Completo.
    assert "property var fullWidthGapRows" in panel
    assert "ShellLayout.fullWidthGapOptions.map(" in panel
    assert "&& ShellLayout.barFullWidth" in panel
    assert "ShellLayout.setBarFullWidthGap(" in panel


def test_the_accent_border_reaches_bar_dock_menu_and_submenu() -> None:
    """Barra y dock pintan el filo con su trazo Shape; las tarjetas lo
    pintan con ShellOutline (un border de Rectangle se pixela en las
    curvas). El color lo resuelve Theme.shellOutlineColor."""
    bar = contents(BAR)
    dock = contents(DOCK)
    menu = contents(APP_MENU)
    second = contents(SECOND_MENU)

    for surface in (bar, dock):
        assert "ShellLayout.shellAccentBorder" in surface
        assert "Theme.shellOutlineWidth" in surface
        assert "Theme.shellOutlineColor" in surface
        # El trazo se apaga sin filo y no toca la trayectoria existente.
        assert "strokeWidth: ShellLayout.shellAccentBorder" in surface
        assert "? Theme.shellOutlineWidth : 0" in surface
        assert "shape.strokeColor" not in surface
        assert surface.count("ShapePath {") >= 1

    for surface in (menu, second):
        block = surface[surface.index("id: cardSurface"):]
        # El border estructural del Rectangle ya no lleva el acento.
        assert "ShellLayout.shellAccentBorder && !Theme.liquidGlass" in block
        assert "border.color: Theme.m3OutlineVariant" in block
        # El filo lo pinta ShellOutline, hermana de la superficie, fuera
        # de Liquid Glass (ahí lo pinta el shader de la tarjeta).
        assert "ShellOutline {" in block
        assert "radius: cardSurface.radius" in block
        assert "outlineColor: Theme.shellOutlineColor" in block
        assert "outlineWidth: Theme.shellOutlineWidth" in block
        assert "visible: ShellLayout.shellAccentBorder && !Theme.liquidGlass" in block


def test_the_shell_outline_component_draws_an_antialiased_stroke() -> None:
    """ShellOutline: trazo Shape antialiased sobre una silueta
    redondeada; el border de Rectangle no se antialiasa en las curvas."""
    outline = contents(REPOSITORY_ROOT / "components" / "ShellOutline.qml")

    assert "antialiasing: true" in outline
    assert "preferredRendererType: Shape.CurveRenderer" in outline
    assert "strokeColor: root.outlineColor" in outline
    assert "strokeWidth: root.outlineWidth" in outline
    # Las cuatro esquinas son arcos Clockwise; con radius 0 salen rectas.
    assert outline.count("direction: PathArc.Clockwise") == 4
    assert "startX: root.radius" in outline


def test_dock_icon_tint_can_be_switched_off() -> None:
    for path in (DOCK_APP, MUSIC_BUTTON):
        widget = contents(path)
        assert "ShellLayout.dockIconTint ? 1.0 : 0.0" in widget


def test_app_menu_icon_tint_can_be_switched_on() -> None:
    tile = contents(APP_TILE)
    menu = contents(APP_MENU)

    assert "layer.enabled: ShellLayout.appMenuIconTint" in tile
    assert "Theme.iconTint" in tile
    assert "layer.enabled: ShellLayout.appMenuIconTint" in menu
    assert "modelData.kind === \"app\"" in menu
    assert "? ShellLayout.appMenuIconTint" in menu
    assert menu.count("layer.enabled: ShellLayout.appMenuIconTint") >= 3


def test_the_shell_card_offers_shapes_border_and_tint_chips() -> None:
    panel = contents(PANEL)

    # Tres formas (sin sufijo de filo) + interruptor de filo aparte.
    assert "property var shellShapeRows" in panel
    assert "ShellLayout.setShellShape(" in panel
    assert 'label: "Caparazón"' in panel
    assert 'label: "Cápsula"' in panel
    assert 'label: "Retro"' in panel
    assert "ShellLayout.setShellBorder(!ShellLayout.shellBorder)" in panel
    assert '"Filo de énfasis"' in panel
    # Grosor (1–4 en pasos finos) y color (acento o propio) del filo.
    assert "property var shellBorderWidthRows" in panel
    assert "ShellLayout.setShellBorderWidth(parseFloat(key))" in panel
    assert "property var shellBorderRows" in panel
    assert 'ShellLayout.setShellBorderCustomColor("")' in panel
    # El selector libre vive dentro del panel (ShellColorPicker), con los
    # tokens del tema: no abre una ventana nativa detrás de la shell.
    picker = (REPOSITORY_ROOT / "components" / "ShellColorPicker.qml").read_text(
        encoding="utf-8")
    assert "import QtQuick.Dialogs" not in panel
    assert "ColorDialog {" not in panel
    assert "ShellColorPicker {" in panel
    assert "borderColorPicker.open(" in panel
    assert "onAccepted: (hex) => ShellLayout.setShellBorderCustomColor(hex)" in panel
    for token in ("property color chosen", "function open(value)",
                  "signal accepted(string hex)", "Qt.hsva(", "hexField",
                  "MouseArea", "Theme.m3Primary", "ShellLayout.retroRadius"):
        assert token in picker, token
    # La muestra del color del filo enseña el color real aplicado.
    assert "color: Theme.shellOutlineColor" in panel
    assert "ShellLayout.setDockIconTint(" in panel
    assert "ShellLayout.setAppMenuIconTint(" in panel
    assert 'label: "Dock"' in panel
    assert 'label: "Menú"' in panel
    assert 'text: "Tinte"' in panel
    # Pegar/flotar sólo existe en Cápsula y Retro: Caparazón siempre nace
    # pegada al filo, así que el toggle vuelve a estar detrás del gate.
    assert 'label: attachRow.attached ? "Pegada al borde" : "Pegada"' in panel
    assert "ShellLayout.shellCapsule" in panel
    assert "ShellLayout.setBarAttachedToEdge(" in panel
    assert "ShellLayout.setDockAttachedToEdge(" in panel
    # Al soltar la pieza del filo se elige el aire: 5, 10 o 15 px.
    assert "property var floatingGapRows" in panel
    assert "ShellLayout.setBarFloatingGap(" in panel
    assert "ShellLayout.setDockFloatingGap(" in panel
    # Los tres modos de ancho de la barra: Normal, Compacto y Completo.
    assert 'label: "Normal"' in panel
    assert 'label: "Compacto"' in panel
    assert 'label: "Completo"' in panel
    assert "value: ShellLayout.barWidthPreset" in panel
    assert "ShellLayout.setBarWidthPreset(" in panel


def test_liquid_glass_style_replaces_bar_dock_and_cards() -> None:
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        contents = path.read_text(encoding="utf-8")
        assert "layer.enabled: (Theme.liquidGlass || Theme.comic)" in contents
        assert "!GameMode.active" in contents
        assert "LiquidGlass {" in contents
        assert "ComicSurface {" in contents
    for path in (APP_MENU, SECOND_MENU):
        block = path.read_text(encoding="utf-8")
        block = block[block.index("id: cardSurface"):]
        assert "visible: Theme.liquidGlass || Theme.comic || GameMode.active" in block


def test_comic_style_is_registered_everywhere() -> None:
    """Cómic es un estilo de color más: paleta propia, selector, ciclo
    rápido, instalador y shader de tinta/trama/brillo por máscara.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"comic"' in style
    assert "colors-comic.json" in style
    theme = contents(THEME)
    assert 'readonly property bool comic: ThemeStyle.style === "comic"' in theme
    panel = contents(PANEL)
    assert 'key: "comic"' in panel
    assert 'label: "Cómic"' in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'comic: "Cómic"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "comic.frag")
    assert "uDotAmount" in frag
    assert "uWobble" in frag
    assert (REPOSITORY_ROOT / "components" / "comic.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "integration" / "theme"
            / "quickshell-comic.json").exists()
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-comic" in installer
    # Variantes con el énfasis saturado de Mamba Negra.
    assert '"vidrio-mamba"' in style
    assert '"tinta-mamba"' in style
    assert 'label: "Vidrio Mamba"' in panel
    assert 'label: "Tinta Mamba"' in panel
    for key in ("vidrio-mamba", "tinta-mamba"):
        template = contents(REPOSITORY_ROOT / "integration" / "theme"
                            / f"quickshell-{key}.json")
        assert "{{colors.primary.light.hex}}" in template


def test_pixel_style_is_registered_everywhere() -> None:
    """Pixel 8 Bits y Pixel Mamba: paleta propia, selector, ciclo
    rápido, instalador y shader de contorno escalonado por máscara,
    aplicado en barra, dock, menú, submenú y tarjetas.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"pixel"' in style
    assert '"pixel-mamba"' in style
    assert "colors-pixel.json" in style
    assert "colors-pixel-mamba.json" in style
    theme = contents(THEME)
    assert 'readonly property bool pixel: ThemeStyle.style === "pixel"' in theme
    panel = contents(PANEL)
    assert 'key: "pixel"' in panel
    assert 'label: "Pixel 8 Bits"' in panel
    assert 'label: "Pixel Mamba"' in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'pixel: "Pixel 8 Bits"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "pixel.frag")
    assert "uDither" in frag
    assert "uPixel" in frag
    assert (REPOSITORY_ROOT / "components" / "pixel.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "components" / "PixelSurface.qml").exists()
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        assert "PixelSurface {" in path.read_text(encoding="utf-8")
    assert (REPOSITORY_ROOT / "integration" / "theme"
            / "quickshell-pixel.json").exists()
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-pixel" in installer
    template = contents(REPOSITORY_ROOT / "integration" / "theme"
                        / "quickshell-pixel-mamba.json")
    assert "{{colors.primary.light.hex}}" in template


def test_neon_palette_is_registered_for_accent_changes() -> None:
    """Neón sigue el énfasis de color: su paleta se registra en
    accent-theme (instalador) y en el tema de apps, como las demás;
    sin eso colors-neon.json quedaba congelada en el acento viejo.
    """
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-neon" in installer
    assert "colors-neon.json" in installer
    wm = contents(REPOSITORY_ROOT / "integration" / "bin" / "caparazon-wm.py")
    assert '"neon": "colors-neon.json"' in wm
    panel = contents(PANEL)
    assert 'palettePathFor("neon")' in panel


def test_acuarela_style_is_registered_everywhere() -> None:
    """Tinta Acuarela y Acuarela Mamba: paleta propia registrada para
    seguir el énfasis, selector, ciclo rápido, instalador y shader
    de lavado por máscara en barra, dock, menú, submenú y tarjetas.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"acuarela"' in style
    assert '"acuarela-mamba"' in style
    assert "colors-acuarela.json" in style
    assert "colors-acuarela-mamba.json" in style
    theme = contents(THEME)
    assert 'readonly property bool acuarela: ThemeStyle.style === "acuarela"' in theme
    panel = contents(PANEL)
    assert 'key: "acuarela"' in panel
    assert 'label: "Tinta Acuarela"' in panel
    assert 'label: "Acuarela Mamba"' in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'acuarela: "Tinta Acuarela"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "acuarela.frag")
    assert "uWash" in frag
    assert "uGrain" in frag
    assert (REPOSITORY_ROOT / "components" / "acuarela.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "components" / "AcuarelaSurface.qml").exists()
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        assert "AcuarelaSurface {" in path.read_text(encoding="utf-8")
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-acuarela" in installer
    template = contents(REPOSITORY_ROOT / "integration" / "theme"
                        / "quickshell-acuarela-mamba.json")
    assert "{{colors.primary.light.hex}}" in template


def test_crt_style_is_registered_everywhere() -> None:
    """Terminal CRT, estilo único con énfasis OLED: paleta registrada para seguir
    el énfasis, selector, ciclo rápido, instalador y shader de
    fósforo/scanlines por máscara en barra, dock, menú y tarjetas.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"crt"' in style
    assert '"crt-mamba"' not in style
    assert "colors-crt.json" in style
    theme = contents(THEME)
    assert 'readonly property bool crt: ThemeStyle.style === "crt"' in theme
    panel = contents(PANEL)
    assert 'key: "crt"' in panel
    assert 'label: "Terminal CRT"' in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'crt: "Terminal CRT"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "crt.frag")
    assert "uScan" in frag
    assert "uGrille" in frag
    assert (REPOSITORY_ROOT / "components" / "crt.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "components" / "CrtSurface.qml").exists()
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        assert "CrtSurface {" in path.read_text(encoding="utf-8")
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-crt" in installer
    template = contents(REPOSITORY_ROOT / "integration" / "theme"
                        / "quickshell-crt.json")
    assert "{{colors.primary.dark.hex}}" in template


def test_tela_style_is_registered_everywhere() -> None:
    """Tela y Tela Mamba: paleta propia registrada para seguir el
    énfasis, selector, ciclo rápido, instalador y shader de tejido
    acolchado con costura por máscara en barra, dock, menú, submenú
    y tarjetas.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"tela"' in style
    assert '"tela-mamba"' in style
    assert "colors-tela.json" in style
    assert "colors-tela-mamba.json" in style
    theme = contents(THEME)
    assert 'readonly property bool tela: ThemeStyle.style === "tela"' in theme
    panel = contents(PANEL)
    assert 'key: "tela"' in panel
    assert 'label: "Tela"' in panel
    assert 'label: "Tela Mamba"' in panel
    assert "columns: 8" in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'tela: "Tela"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "tela.frag")
    assert "uWeave" in frag
    assert "uQuilt" in frag
    assert "uThread" in frag
    assert (REPOSITORY_ROOT / "components" / "tela.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "components" / "TelaSurface.qml").exists()
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        assert "TelaSurface {" in path.read_text(encoding="utf-8")
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-tela" in installer
    template = contents(REPOSITORY_ROOT / "integration" / "theme"
                        / "quickshell-tela-mamba.json")
    assert "{{colors.primary.light.hex}}" in template


def test_nebula_style_is_registered_everywhere() -> None:
    """Nebulosa y Nebulosa Mamba: paleta propia registrada para seguir
    el énfasis, selector, ciclo rápido, instalador y shader de gas y
    estrellas por máscara en barra, dock, menú, submenú y tarjetas.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"nebula"' in style
    assert '"nebula-mamba"' in style
    assert "colors-nebula.json" in style
    assert "colors-nebula-mamba.json" in style
    theme = contents(THEME)
    assert 'readonly property bool nebula: ThemeStyle.style === "nebula"' in theme
    panel = contents(PANEL)
    assert 'key: "nebula"' in panel
    assert 'label: "Nebulosa"' in panel
    assert 'label: "Nebulosa Mamba"' in panel
    assert "columns: 8" in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'nebula: "Nebulosa"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "nebula.frag")
    assert "uGas" in frag
    assert "uStars" in frag
    assert "uGlow" in frag
    assert (REPOSITORY_ROOT / "components" / "nebula.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "components" / "NebulaSurface.qml").exists()
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        assert "NebulaSurface {" in path.read_text(encoding="utf-8")
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-nebula" in installer
    template = contents(REPOSITORY_ROOT / "integration" / "theme"
                        / "quickshell-nebula-mamba.json")
    assert "{{colors.primary.light.hex}}" in template


def test_nevada_style_is_registered_everywhere() -> None:
    """Nevada y Nevada Mamba: paleta propia registrada para seguir el
    énfasis, selector, ciclo rápido, instalador y shader animado de
    copos por máscara en barra, dock, menú, submenú y tarjetas.
    """
    style = contents(REPOSITORY_ROOT / "theme" / "ThemeStyle.qml")
    assert '"nevada"' in style
    assert '"nevada-mamba"' in style
    assert "colors-nevada.json" in style
    assert "colors-nevada-mamba.json" in style
    theme = contents(THEME)
    assert 'readonly property bool nevada: ThemeStyle.style === "nevada"' in theme
    panel = contents(PANEL)
    assert 'key: "nevada"' in panel
    assert 'label: "Nevada"' in panel
    assert 'label: "Nevada Mamba"' in panel
    assert "columns: 8" in panel
    cycle = contents(REPOSITORY_ROOT / "modules" / "secondmenu"
                     / "StyleCycle.js")
    assert 'nevada: "Nevada"' in cycle
    frag = contents(REPOSITORY_ROOT / "components" / "nevada.frag")
    assert "uSnowAmt" in frag
    assert "uTime" in frag
    assert (REPOSITORY_ROOT / "components" / "nevada.frag.qsb").exists()
    assert (REPOSITORY_ROOT / "components" / "NevadaSurface.qml").exists()
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        assert "NevadaSurface {" in path.read_text(encoding="utf-8")
    installer = contents(REPOSITORY_ROOT / "install.sh")
    assert "caparazon-shell-nevada" in installer
    template = contents(REPOSITORY_ROOT / "integration" / "theme"
                        / "quickshell-nevada-mamba.json")
    assert "{{colors.primary.light.hex}}" in template


def test_liquid_glass_inner_cards_are_slightly_translucent() -> None:
    theme = contents(THEME)

    assert "readonly property real glassCardAlpha: liquidGlass ? 0.72 : 1.0" in theme
    assert "readonly property real glassCardHoverAlpha: liquidGlass ? 0.84 : 1.0" in theme
    cards = theme[theme.index("readonly property color chip:"):]
    cards = cards[:cards.index("readonly property color hairline")]
    assert "glassCardAlpha)" in cards
    assert "glassCardHoverAlpha)" in cards
    # La superficie de la silueta sigue opaca: es la máscara alfa del shader.
    assert "readonly property color surface:  m3SurfaceContainer" in theme


def test_liquid_glass_keeps_the_shell_accent_border_visible() -> None:
    shader = contents(REPOSITORY_ROOT / "components" / "liquidglass.frag")
    glass = contents(REPOSITORY_ROOT / "components" / "LiquidGlass.qml")

    assert "property real borderStrength: ShellLayout.shellAccentBorder ? 1.0 : 0.0" in glass
    assert "property real uBorder: borderStrength" in glass
    assert "if (uBorder > 0.5)" in shader
    assert "rimCol = mix(uPrimary.rgb, vec3(1.0, 0.99, 0.97)," in shader

    # El filo vive sólo en las superficies exteriores: las tarjetas internas
    # (GlassCard) apagan borderStrength; su acento es el tinte, no el borde.
    card = contents(REPOSITORY_ROOT / "components" / "GlassCard.qml")
    assert "borderStrength: 0.0" in card


def test_liquid_glass_corners_are_not_bitten() -> None:
    """La rampa de borde del shader no se multiplica en las esquinas y
    las tarjetas de menú/submenú se posan en píxeles enteros con
    mipmaps, para que el radio no salga recortado a mordiscos.
    """
    frag = (REPOSITORY_ROOT / "components" / "liquidglass.frag").read_text(
        encoding="utf-8")
    assert "return a * min(pad.x, pad.y);" in frag
    assert "pad.x * pad.y" not in frag
    for name in ("modules/secondmenu/SecondMenu.qml",
                 "modules/appmenu/AppMenu.qml"):
        menu = (REPOSITORY_ROOT / name).read_text(encoding="utf-8")
        assert "x: Math.round((parent.width - width) / 2 * ShellLayout.uiScale)" in menu
        assert "layer.mipmap" not in menu

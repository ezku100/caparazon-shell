"""Contrato de los estilos de shell y del tinte de iconos.

Los estilos Caparazón ("borde"/"liso") conservan la silueta curva actual de
barra, dock, menú de apps y submenú; los estilos Cápsula ("capsula-borde"/
"capsula-liso") cambian sólo la barra y el dock a un rectángulo redondeado
común. El sufijo Borde añade el filo fino `Theme.m3Primary` en barra, dock
y las dos tarjetas. El tinte de los iconos del dock y del menú de apps se
puede encender o apagar por separado y todas las preferencias viven en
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


def test_the_theme_declares_the_shell_outline_width() -> None:
    theme = contents(THEME)

    assert "readonly property real  shellOutlineWidth: 1.5" in theme


def test_the_layout_persists_style_and_icon_tints() -> None:
    layout = contents(LAYOUT)
    adapter = layout.split("JsonAdapter {", 1)[1]

    assert 'property string shellStyle: "borde"' in layout
    assert "readonly property bool shellCapsule" in layout
    assert 'root.shellStyle === "capsula-borde"' in layout
    assert 'root.shellStyle === "capsula-liso"' in layout
    assert "readonly property bool shellAccentBorder" in layout
    assert 'root.shellStyle === "borde"' in layout
    assert '|| root.shellStyle === "capsula-borde"' in layout
    assert "property bool dockIconTint: true" in layout
    assert "property bool appMenuIconTint: false" in layout
    assert "property bool barAttachedToEdge: true" in layout
    assert "property bool dockAttachedToEdge: true" in layout
    assert "property int barFloatingGap: 10" in layout
    assert "property int dockFloatingGap: 10" in layout

    for key in (
        r'\"shellStyle\"',
        r'\"dockIconTint\"',
        r'\"appMenuIconTint\"',
        r'\"barAttachedToEdge\"',
        r'\"dockAttachedToEdge\"',
        r'\"barFloatingGap\"',
        r'\"dockFloatingGap\"',
    ):
        assert key in layout
    assert 'property string shellStyle: "borde"' in adapter
    assert "property bool dockIconTint: true" in adapter
    assert "property bool appMenuIconTint: false" in adapter
    assert "property bool barAttachedToEdge: true" in adapter
    assert "property bool dockAttachedToEdge: true" in adapter
    assert "property int barFloatingGap: 10" in adapter
    assert "property int dockFloatingGap: 10" in adapter

    assert "function validShellStyle(value)" in layout
    assert '|| value === "capsula-borde" || value === "capsula-liso"' in layout
    assert "function setShellStyle(value)" in layout
    assert "function setDockIconTint(value)" in layout
    assert "function setAppMenuIconTint(value)" in layout
    assert "function setBarAttachedToEdge(value)" in layout
    assert "function setDockAttachedToEdge(value)" in layout
    assert "function validFloatingGap(value)" in layout
    assert "function setBarFloatingGap(value)" in layout
    assert "function setDockFloatingGap(value)" in layout
    assert "onShellStyleChanged: if (!root.syncing) root.save()" in layout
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


def test_the_accent_border_reaches_bar_dock_menu_and_submenu() -> None:
    bar = contents(BAR)
    dock = contents(DOCK)
    menu = contents(APP_MENU)
    second = contents(SECOND_MENU)

    for surface in (bar, dock):
        assert "ShellLayout.shellAccentBorder" in surface
        assert "Theme.shellOutlineWidth" in surface
        assert "Theme.m3Primary" in surface
        # El trazo se apaga en "liso" y no toca la trayectoria existente.
        assert "strokeWidth: ShellLayout.shellAccentBorder" in surface
        assert "? Theme.shellOutlineWidth : 0" in surface
        assert "shape.strokeColor" not in surface
        assert surface.count("ShapePath {") >= 1

    for surface in (menu, second):
        block = surface[surface.index("id: cardSurface"):]
        assert "ShellLayout.shellAccentBorder" in block
        assert "Theme.shellOutlineWidth" in block
        assert "Theme.m3Primary" in block
        assert "Theme.m3OutlineVariant" in block
        assert "? Theme.shellOutlineWidth : 1" in block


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


def test_the_shell_card_offers_styles_and_tint_chips() -> None:
    panel = contents(PANEL)

    assert "property var shellStyleRows" in panel
    assert "ShellLayout.setShellStyle(" in panel
    assert "ShellLayout.setDockIconTint(" in panel
    assert "ShellLayout.setAppMenuIconTint(" in panel
    assert 'label: "Caparazón Borde"' in panel
    assert 'label: "Caparazón Liso"' in panel
    assert 'label: "Cápsula Borde"' in panel
    assert 'label: "Cápsula Liso"' in panel
    assert 'label: "Dock"' in panel
    assert 'label: "Menú"' in panel
    assert 'text: "Tinte"' in panel
    assert "ShellLayout.shellCapsule" in panel
    assert 'label: attachRow.attached ? "Pegada al borde" : "Pegada"' in panel
    assert "ShellLayout.setBarAttachedToEdge(" in panel
    assert "ShellLayout.setDockAttachedToEdge(" in panel
    # Al soltar la pieza del filo se elige el aire: 5, 10 o 15 px.
    assert "property var floatingGapRows" in panel
    assert "ShellLayout.setBarFloatingGap(" in panel
    assert "ShellLayout.setDockFloatingGap(" in panel


def test_liquid_glass_style_replaces_bar_dock_and_cards() -> None:
    for path in (BAR, DOCK, APP_MENU, SECOND_MENU):
        contents = path.read_text(encoding="utf-8")
        assert "layer.enabled: Theme.liquidGlass" in contents
        assert "layer.effect: LiquidGlass {" in contents
        assert "Theme.liquidGlass" in contents
    for path in (APP_MENU, SECOND_MENU):
        block = path.read_text(encoding="utf-8")
        block = block[block.index("id: cardSurface"):]
        assert "visible: Theme.liquidGlass" in block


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

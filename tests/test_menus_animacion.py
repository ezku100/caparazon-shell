"""Contrato del lenguaje de animacion de los menus.

AppMenu (lanzador) y SecondMenu aparecen en fundido con OutQuart, sin
desplazarse desde abajo ni crecer con rebote. Los tiles del lanzador mantienen
su ola de fundido y los submenus flotantes (menu contextual del tile,
FloatingMenu y DropdownChoice) tambien aparecen solo con opacidad. El menu de
sesion (PowerMenu) aparece en fundido con desenfoque, sin desplazarse desde
abajo, sobre un velo suave que deja ver el escritorio desenfocado. Abrir
260 ms, cerrar 170 ms: agil.

La sombra del borde es estatica (0.38): se probo un brillo que llegaba
70 ms tarde y no se apreciaba, asi que se descarto.

Ademas las ventanas de menu se montan cuando se abren: si el Loader las
recreara al abrir, el componente naceria ya en reposo y ningun Behavior
tendria nada que animar.
"""

import re
from pathlib import Path

WAVE_STEP_MS = 10
MAX_WAVE_MS = 150
RAIL_STEP_MS = 45

APPMENU = Path("modules/appmenu/AppMenu.qml")
SECONDMENU = Path("modules/secondmenu/SecondMenu.qml")
QUICKSETTINGS = Path("modules/secondmenu/QuickSettingsPanel.qml")
DROPDOWN = Path("modules/secondmenu/DropdownChoice.qml")
POWERMENU = Path("modules/bar/PowerMenu.qml")
BAR = Path("modules/bar/Bar.qml")


def source(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def card_block(path: Path, marker: str, end: str | None = None) -> str:
    text = source(path)
    start = text.index(marker)
    text = text[start:]
    if end is not None:
        return text[:text.index(end)]
    return text[:20000]


def grid_block() -> str:
    text = source(APPMENU)
    start = text.index("delegate: Item {")
    return text[start:text.index("Keys.onEscapePressed", start)]


def loader_block(component: str) -> str:
    bar = source(BAR)
    at = bar.index(f"sourceComponent: {component}")
    start = bar.rindex("Loader {", 0, at)
    return bar[start:bar.index("}", at)]


def test_los_tres_menus_declaran_tiempos_abrir_y_cerrar() -> None:
    for path in (APPMENU, SECONDMENU, POWERMENU):
        text = source(path)
        assert re.search(r"readonly property int animOpen: 260\b", text), (
            f"{path}: falta animOpen: 260"
        )
        assert re.search(r"readonly property int animClose: 170\b", text), (
            f"{path}: falta animClose: 170"
        )


def test_la_tarjeta_aparece_en_fundido_sin_desplazarse_desde_abajo() -> None:
    for path, marker, end in (
        (APPMENU, "id: card", "id: searchBox"),
        (SECONDMENU, "id: card", "MultiEffect"),
    ):
        block = card_block(path, marker, end)
        assert "opacity: root.active ? 1 : 0" in block, (
            f"{path}: la tarjeta debe aparecer por opacidad"
        )
        assert "Behavior on opacity" in block, f"{path}: falta el fundido"
        assert "easing.type: Easing.OutQuart" in block, (
            f"{path}: el fundido debe usar OutQuart"
        )
        assert "transform: Translate" not in block, (
            f"{path}: la tarjeta no debe entrar desde abajo"
        )
        assert "y: root.active ? 0 : 14" not in block, (
            f"{path}: la tarjeta no debe conservar el desplazamiento de 14 px"
        )
        assert "scale:" not in block, (
            f"{path}: la tarjeta no debe aparecer con pop de escala"
        )
        assert "Behavior on scale" not in block, (
            f"{path}: sobra la animación de escala"
        )


def test_la_opacidad_de_la_tarjeta_abre_en_200ms_y_cierra_con_animclose() -> None:
    for path, marker, end in (
        (APPMENU, "id: card", "id: searchBox"),
        (SECONDMENU, "id: card", "MultiEffect"),
    ):
        block = card_block(path, marker, end)
        assert "duration: root.active ? 200 : root.animClose" in block, (
            f"{path}: la opacidad debe correr 200 ms al abrir y animClose al cerrar"
        )


def test_el_menu_de_sesion_aparece_en_fundido_sin_deslizarse() -> None:
    text = source(POWERMENU)
    block = card_block(POWERMENU, "id: content", "Fase de despedida")

    assert "property real entryBlur: root.active ? 0 : 1" in text
    assert "Behavior on entryBlur" in text
    assert "blurEnabled: root.entryBlur > 0.01" in block
    assert "blur: root.entryBlur" in block
    assert "easing.type: Easing.OutQuart" in block
    # Ya no entra desde abajo: sin Translate de entrada en contenido/acciones.
    assert "y: root.active ? 0 : 14" not in block
    assert "y: (root.active ? 0 : 18)" not in text
    assert "root.active ? 0 : 14" not in text
    assert "root.active ? 0 : 18" not in text
    assert "scale: root.farewell ? 0.92" not in block
    # El hover sigue teniendo su micro-elevación.
    assert "y: actionHover.hovered && !actionMouse.pressed ? -3 : 0" in text


def test_la_despedida_del_menu_de_sesion_aparece_en_fundido() -> None:
    text = source(POWERMENU)
    block = text[text.index("id: farewellLayer"):text.index("TextMetrics {", text.index("id: farewellLayer"))]
    assert "opacity: root.farewellVisible ? 1 : 0" in block
    assert "Behavior on opacity" in block
    assert "easing.type: Easing.OutQuart" in block
    assert "scale:" not in block
    assert "Behavior on scale" not in block
    assert "transform: Translate" not in block
    assert "Behavior on y" not in block


def test_las_tarjetas_de_la_barra_aparecen_en_fundido_en_su_posicion() -> None:
    popup = source(Path("modules/bar/BarPopup.qml"))
    assert "property bool revealed: false" in popup
    assert "opacity: root.revealed ? 1 : 0" in popup
    assert "Behavior on opacity" in popup
    assert "transform: Translate" not in popup
    assert "scale:" not in popup

    clock = source(Path("modules/bar/Clock.qml"))
    options = clock[clock.index("id: optionsBody"):clock.index("MultiEffect {", clock.index("id: optionsBody"))]
    assert "opacity: optionsPopup.revealed ? 1 : 0" in options
    assert "Behavior on opacity" in options
    assert "transform: Translate" not in options
    assert "scale:" not in options
    # El reloj y las píldoras de captura/aviso también se funden sin pop.
    for marker in ("id: row", "id: column", "id: capturePill", "id: toastPill"):
        block = clock[clock.index(marker):clock.index("Behavior on opacity", clock.index(marker))]
        assert "scale:" not in block, marker
        assert "transform: Translate" not in block, marker

    dialog = source(Path("modules/secondmenu/CalendarLinkDialog.qml"))
    assert "opacity: root.opened ? 1 : 0" in dialog
    assert "Behavior on opacity" in dialog
    assert "transform: Translate" not in dialog
    assert "scale:" not in dialog


def test_menus_y_tarjetas_salen_con_fundido_manteniendo_la_ventana() -> None:
    tray = source(Path("modules/bar/TrayMenu.qml"))
    assert "property bool closing: false" in tray
    assert "visible: opened || closing" in tray
    assert "opacity: root.opened ? 1 : 0" in tray
    assert re.search(
        r"id: closeTimer\s*\n\s*interval: Theme\.dur \+ 20", tray
    ), "TrayMenu debe esperar el fundido antes de desmapear"
    assert "NumberAnimation { duration: Theme.dur; easing.type: Easing.OutQuart }" in tray
    tray_close = tray[tray.index("function close()"):tray.index("function toggle()")]
    assert tray_close.index("closing = true") < tray_close.index("opened = false")

    dock = source(Path("modules/dock/DockMenu.qml"))
    assert "property bool closing: false" in dock
    assert "visible: opened || closing" in dock
    assert "opacity: root.opened ? 1 : 0" in dock
    assert re.search(
        r"id: closeTimer\s*\n\s*interval: Theme\.dur \+ 20", dock
    ), "DockMenu debe esperar el fundido antes de desmapear"
    assert "NumberAnimation { duration: Theme.dur; easing.type: Easing.OutQuart }" in dock
    dock_close = dock[dock.index("function close()"):dock.index("function launchAction")]
    assert dock_close.index("closing = true") < dock_close.index("opened = false")

    popup = source(Path("modules/bar/BarPopup.qml"))
    assert "property bool closing: false" in popup
    assert "visible: (root.opened || root.closing || root.revealed)" in popup
    assert "root.revealed = false;\n            root.closing = true;" in popup
    assert re.search(
        r"id: closeTimer\s*\n\s*interval: Theme\.dur \+ 20", popup
    ), "BarPopup debe mantener la ventana el tiempo del fundido de salida"

    for name, text_prop in (
        ("ResourceRing.qml", "tipText"),
        ("BatteryIndicator.qml", "tooltipText"),
    ):
        card = source(Path("modules/bar") / name)
        assert f"active: root.{text_prop} !== \"\"" in card, name
        assert "opened: root.tipVisible" in card, name

    clock = source(Path("modules/bar/Clock.qml"))
    assert "active: root.tipText !== \"\" && root.tipTarget !== null" in clock
    assert "opened: root.tipVisible" in clock
    assert re.search(
        r"id: tipCloseTimer\s*\n\s*interval: Theme\.dur \+ 20", clock
    ), "el globo de ayuda conserva el ancla durante el fundido de salida"
    assert "property bool optionsClosing: false" in clock
    assert "active: (root.optionsOpen || root.optionsClosing) && root.captureMode" in clock
    assert "readonly property bool revealed: root.optionsOpen" in clock
    assert re.search(
        r"id: optionsCloseTimer\s*\n\s*interval: Theme\.dur \+ 20", clock
    ), "las opciones de captura deben mantenerse para el fundido de salida"
    close_options = clock[
        clock.index("function closeOptions()"):clock.index("function takeScreenshot()")
    ]
    assert close_options.index("root.optionsClosing = true") < close_options.index(
        "root.optionsOpen = false"
    )

    for name in ("powerMenuState", "appMenuState", "secondMenuState"):
        state = source(Path("shell.qml"))
        block = state[state.index(f"property QtObject {name}"):]
        block = block[:block.index("function finishClose")]
        close_fn = block[block.index("function close()"):]
        assert close_fn.index("closing = true") < close_fn.index("opened = false"), (
            f"{name}: closing debe activarse antes de abrir=false para que "
            "el Loader no destruya la ventana durante el fade de salida"
        )


def test_la_sombra_del_borde_es_estatica() -> None:
    for path in (APPMENU, SECONDMENU):
        text = source(path)
        assert "shadowOpacity: 0.38" in text, (
            f"{path}: la sombra debe quedarse fija en 0.38"
        )
        assert "Behavior on shadowOpacity" not in text, (
            f"{path}: el brillo animado se descarto, no volver a meterlo"
        )


def test_los_menus_no_oscurecen_el_escritorio() -> None:
    for path in (APPMENU, SECONDMENU):
        assert "id: scrim" not in source(path), (
            f"{path}: el menu ya no lleva velo negro al abrir"
        )


def test_los_tiles_del_menu_de_apps_entran_en_ola_de_fundido() -> None:
    grid = grid_block()
    wave = f"Math.min(index * {WAVE_STEP_MS}, {MAX_WAVE_MS})"
    assert wave in grid, "falta la ola capped de los tiles"
    assert "root.active ?" in grid, "la ola debe anularse al cerrar"
    assert "Behavior on opacity" in grid, "los tiles deben fundirse"
    assert "transform: Translate" not in grid, (
        "los tiles no deben subir desde abajo"
    )
    assert "Behavior on y" not in grid, "sobra la animación vertical de los tiles"
    assert "scale:" not in grid and "Behavior on scale" not in grid, (
        "los tiles no deben entrar con pop de escala"
    )


def test_el_menu_de_sesion_conserva_su_velo_suave_y_farewell() -> None:
    text = source(POWERMENU)
    assert "readonly property real scrimOpacity: 0.32" in text
    assert "scrim.opacity = root.scrimOpacity" in text
    assert "farewellHold" in text, "el menu de sesion conserva su farewell"
    # El fondo se ve: desenfoque de toda la ventana y velo suave.
    blur = text[text.index("BackgroundEffect.blurRegion"):text.index("WlrLayershell.layer")]
    assert "width: root.width" in blur and "height: root.height" in blur
    assert "scrim.opacity = 0.52" not in text


def test_el_submenu_acompana_con_rail_y_panel_en_fundido() -> None:
    text = source(SECONDMENU)
    assert f"index * {RAIL_STEP_MS}" in text, "falta el desfase del rail"
    assert "panelLoader" in text, "el panel debe tener fundido propio"
    panel = text[text.index("id: panelLoader"):text.index("sourceComponent:", text.index("id: panelLoader"))]
    assert "opacity: root.active ? 1 : 0" in panel
    assert "Behavior on opacity" in panel
    assert "transform: Translate" not in panel, (
        "el panel no debe subir desde abajo"
    )
    assert "y: root.active ? 0 : 16" not in text


def test_los_submenus_flotantes_aparecen_solo_con_fundido() -> None:
    appmenu = source(APPMENU)
    tile_menu = appmenu[appmenu.index("id: tileMenu"):appmenu.index("id: tileMenuHolder")]
    assert "opacity: tileMenu.open ? 1 : 0" in tile_menu
    assert "visible: opacity > 0" in tile_menu
    assert "Behavior on opacity" in tile_menu
    assert "scale:" not in tile_menu and "Behavior on scale" not in tile_menu
    assert "transform: Translate" not in tile_menu
    assert "Behavior on y" not in tile_menu

    quick = source(QUICKSETTINGS)
    floating = quick[quick.index("component FloatingMenu"):quick.index("StyledSurface {", quick.index("component FloatingMenu"))]
    assert "opacity: menu.open ? 1 : 0" in floating
    assert "visible: opacity > 0" in floating
    assert "Behavior on opacity" in floating
    assert "scale:" not in floating and "Behavior on scale" not in floating
    assert "transform: Translate" not in floating
    assert "Behavior on y" not in floating

    dropdown = source(DROPDOWN)
    listing = dropdown[dropdown.index("id: list"):dropdown.index("Column {", dropdown.index("id: list"))]
    assert "opacity: root.open ? 1 : 0" in listing
    assert "visible: opacity > 0" in listing
    assert "Behavior on opacity" in listing
    assert "scale:" not in listing and "Behavior on scale" not in listing
    assert "transform: Translate" not in listing
    assert "Behavior on y" not in listing


def test_los_tres_menus_solo_se_montan_mientras_estan_abiertos() -> None:
    # Cada ventana de menu se carga bajo demanda al abrirse y se destruye al
    # cerrarse, para no mantener vivas las tres en cada barra. `armed` retrasa
    # un turno el estado activo para conservar la animacion de entrada.
    for component in ("PowerMenu", "AppMenu", "SecondMenu"):
        block = loader_block(component)
        assert "active: true" not in block, (
            f"el Loader de {component} no debe montar la ventana siempre"
        )
        assert ".opened" in block, (
            f"el Loader de {component} debe montarse al abrir"
        )
        assert ".closing" in block, (
            f"el Loader de {component} debe seguir vivo durante el cierre"
        )
    for path in (APPMENU, SECONDMENU, POWERMENU):
        text = source(path)
        assert "property bool armed: false" in text, (
            f"{path}: falta el retraso de un turno para la animacion de entrada"
        )
        assert "root.armed = true" in text, f"{path}: armed nunca se enciende"


def test_los_menus_solo_se_mapean_en_la_pantalla_que_abrio() -> None:
    for path in (APPMENU, SECONDMENU, POWERMENU):
        assert "root.menuState.activeScreen === root.menuScreen" in source(path), (
            f"{path}: el menu debe mapearse solo en su pantalla"
        )
    # La pantalla llega como valor plano (menuScreen): leer `screen` dentro
    # del menu re-resuelve la ventana y el binding de `visible` cyclicalia.
    bar = source(BAR)
    assert bar.count("menuScreen: bar.modelData") == 3, (
        "la barra debe pasar su pantalla a los tres menus"
    )


def test_el_cierre_no_espera_mas_de_lo_que_dura_la_animacion() -> None:
    for path in (APPMENU, SECONDMENU, POWERMENU):
        assert re.search(
            r"id: closeTimer\s*\n\s*interval: root\.animClose \+ 20", source(path)
        ), f"{path}: closeTimer debe esperar animClose + 20"

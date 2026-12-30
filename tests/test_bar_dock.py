"""Contrato de la Barra dock: un solo modo de barra que absorbe el dock.

La Barra dock reutiliza la ventana de la barra (forma, borde, márgenes,
sombra, ocultación inteligente y estilos) y añade en ella las apps del dock,
la música, el reloj/aviso, la bandeja y los controles de sistema. El dock
independiente desaparece mientras el modo está activo y su estado de apps
sigue viviendo en dock.json.
"""

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
TRAY = REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml"
HORIZONTAL = REPOSITORY_ROOT / "modules" / "bar" / "BarDockHorizontal.qml"
VERTICAL = REPOSITORY_ROOT / "modules" / "bar" / "BarDockVertical.qml"
CLOCK_SLOT = REPOSITORY_ROOT / "modules" / "bar" / "BarDockClockSlot.qml"
STATUS = REPOSITORY_ROOT / "modules" / "bar" / "BarDockStatusIcons.qml"
MUSIC_MINI = REPOSITORY_ROOT / "modules" / "bar" / "BarDockMusicMini.qml"
MUSIC_VERTICAL = REPOSITORY_ROOT / "modules" / "bar" / "BarDockMusicVertical.qml"
MUSIC_CONTROLS = REPOSITORY_ROOT / "modules" / "bar" / "BarDockMusicControls.qml"
MUSIC_WIDGET = REPOSITORY_ROOT / "modules" / "dock" / "MusicWidget.qml"
OVERFLOW_BUTTON = REPOSITORY_ROOT / "modules" / "bar" / "BarDockOverflowButton.qml"
OVERFLOW_POPUP = REPOSITORY_ROOT / "modules" / "bar" / "BarDockOverflowPopup.qml"
CLICK_CATCHER = REPOSITORY_ROOT / "modules" / "bar" / "BarDockClickCatcher.qml"
APPS = REPOSITORY_ROOT / "modules" / "dock" / "DockApps.qml"

COMPONENTS = (
    HORIZONTAL, VERTICAL, CLOCK_SLOT, STATUS, MUSIC_MINI, MUSIC_VERTICAL,
    MUSIC_CONTROLS, OVERFLOW_BUTTON, OVERFLOW_POPUP, CLICK_CATCHER, APPS,
)


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_bar_dock_is_persisted_in_display_json_and_hides_the_dock() -> None:
    contents = read(LAYOUT)

    assert "property bool barDockActive: false" in contents
    assert "function setBarDockActive(value)" in contents
    assert "root.barDockActive = wanted;" in contents
    assert '\\"barDockActive\\":' in contents
    assert "root.barDockActive ? \"true\" : \"false\"" in contents
    assert '\\"barDockActive\\":false' in contents
    assert "property bool barDockActive: false" in contents
    assert "root.barDockActive = adapter.barDockActive === true;" in contents
    assert "onBarDockActiveChanged: if (!root.syncing) root.save()" in contents
    # Con la Barra dock activa el dock independiente no se instancia.
    assert "readonly property var dockScreens: root.barDockActive" in contents
    assert "? []" in contents
    assert "root.screensFor(root.dockOnPrimary, root.dockOnSecondary)" in contents


def test_the_shell_passes_window_state_to_the_bar_for_shared_apps() -> None:
    shell = read(SHELL)
    bar = read(BAR)

    assert "windowAppIds: activeWindowService.windowAppIds" in shell
    assert "property var windowAppIds: []" in bar
    assert "readonly property bool barDock: ShellLayout.barDockActive" in bar
    assert "DockApps {" in bar
    assert "activeAppId: bar.activeWindowAppId" in bar
    assert "windowAppIds: bar.windowAppIds" in bar


def test_the_bar_swaps_its_content_for_the_dock_bar_mode() -> None:
    bar = read(BAR)

    assert "active: !bar.vertical && !bar.barDock" in bar
    assert "active: bar.vertical && !bar.barDock" in bar
    assert "id: barDockHorizontal" in bar
    assert "active: !bar.vertical && bar.barDock" in bar
    assert "id: barDockVertical" in bar
    assert "active: bar.vertical && bar.barDock" in bar
    assert "BarDockHorizontal {" in bar
    assert "BarDockVertical {" in bar
    # La ventana y su geometría siguen siendo las de la barra; solo cambia
    # el contenido. El dock independiente se retira en ShellLayout.
    assert "BarSmartHide.stateFor(bar.anchored, bar.pointerOnBar)" in bar
    assert "BarSmartHide.maskRect(bar.smartState" in bar
    assert "HoverHandler {" in bar


def test_bar_dock_omits_active_window_media_chip_and_resource_rings() -> None:
    for component in COMPONENTS:
        contents = read(component)
        for removed in ("ActiveWindow {", "MediaChip {", "ResourceMonitor {",
                        "ResourceRing {"):
            assert removed not in contents, (component.name, removed)


def test_apps_share_the_dock_persistence_and_actions() -> None:
    contents = read(APPS)

    assert 'configHome + "/caparazon/dock.json"' in contents
    assert "root.defaultPinnedApps" in contents
    assert "root.pinnedApps.concat(root.runningApps)" in contents
    assert "root.windowAppIds" in contents
    assert "function countFor(app)" in contents
    assert "function isFocused(app)" in contents
    assert "function launch(app, newInstance)" in contents
    assert "function activateApp(app)" in contents
    assert '"caparazon-wm", "window-action"' in contents
    assert 'Qt.resolvedUrl("../secondmenu/openapp.sh")' in contents
    assert "function pinApp(app)" in contents
    assert "function unpinApp(app)" in contents
    assert "pinsFile.writeAdapter()" in contents
    # Mismo comportamiento del dock: enfocar si ya tiene ventanas, nueva
    # ventana con clic central y respaldo por openapp.sh.
    assert "app.pinned === false || (!newInstance && countFor(app) > 0)" in contents
    assert "app.newCommand" in contents
    assert "systemd-run" in contents


def test_horizontal_order_and_center_strip() -> None:
    contents = read(HORIZONTAL)

    for name in ("LauncherButton {", "Workspaces {", "BarDockClockSlot {",
                 "MusicWidget {", "BarDockMusicMini {", "Tray {",
                 "BarDockStatusIcons {"):
        assert name in contents, name
    assert contents.index("id: leftCluster") < contents.index("id: centerStrip")
    assert contents.index("id: centerStrip") < contents.index("id: rightCluster")
    assert contents.index("LauncherButton {") < contents.index("Workspaces {")
    assert contents.index("Workspaces {") < contents.index("BarDockClockSlot {")
    assert contents.index("BarDockClockSlot {") < contents.index("MusicWidget {")
    assert contents.index("MusicWidget {") < contents.index("BarDockMusicMini {")
    assert contents.index("Tray {") < contents.index("BarDockStatusIcons {")
    # La tira va en el desplazamiento del plan: centrada, o corrida
    # hacia el lado vacío en pantallas grandes.
    assert "x: Math.round(root.plan.centerOffset - width / 2)" in contents
    assert "BarDockLayout.plan({" in contents
    assert "visibleApps" in contents
    assert 'visible: root.plan.music === "complete" && musicFull.hasPlayer' in contents
    # El recorte de la tarjeta completa también se oculta con mini/oculta:
    # si no, reserva su ancho en la fila y pisa la tira de apps en compacto.
    assert contents.count(
        'visible: root.plan.music === "complete" && musicFull.hasPlayer') >= 2
    assert 'visible: root.plan.music === "mini" && musicMini.hasTrack' in contents
    assert "openContextMenu" in contents
    assert "openMusicMenu()" in contents
    assert "openSecondMenu()" in contents
    assert "openAppMenu()" in contents
    assert "openPowerMenu()" in contents


def test_vertical_order_mirrors_the_horizontal_one() -> None:
    contents = read(VERTICAL)

    for name in ("LauncherButton {", "Workspaces {", "BarDockClockSlot {",
                 "BarDockMusicVertical {", "Tray {", "BarDockStatusIcons {"):
        assert name in contents, name
    assert contents.index("id: topCluster") < contents.index("id: centerStrip")
    assert contents.index("id: centerStrip") < contents.index("id: bottomCluster")
    assert contents.index("LauncherButton {") < contents.index("Workspaces {")
    assert contents.index("Workspaces {") < contents.index("BarDockClockSlot {")
    assert contents.index("BarDockClockSlot {") < contents.index(
        "BarDockMusicVertical {")
    assert contents.index("Tray {") < contents.index("BarDockStatusIcons {")
    assert "y: Math.round(root.plan.centerOffset - height / 2)" in contents
    assert "width: Theme.barHeight" in contents
    assert "x: Math.round(root.centerX - width / 2)" in contents
    # La burbuja de bandeja cuenta como popup: la barra no se esconde con
    # ella abierta y un clic fuera la cierra.
    assert "tray.popupOpened" in contents
    assert "active: overflow.opened || tray.popupOpened" in contents
    assert "tray.closePopup()" in contents
    assert "root.width - Theme.barHeight / 2" in contents
    assert "BarDockLayout.plan({" in contents


def test_status_icons_keep_power_last_and_can_hide_inactive_ones() -> None:
    contents = read(STATUS)

    order = ["Network {", "PowerProfile {", "BluetoothIndicator {",
             "MicVolume {", "Volume {", "QuickSettingsButton {",
             "PowerButton {"]
    positions = [contents.index(name) for name in order]
    assert positions == sorted(positions)
    assert "property bool hideInactive: false" in contents
    assert 'networkIcon.kind !== "off"' in contents
    assert "powerProfileIcon.supported" in contents
    assert "bluetoothIcon.active" in contents
    assert "signal quickSettingsRequested()" in contents
    assert "signal powerRequested()" in contents


def test_clock_slot_gives_its_place_to_the_notification_and_hides_notice_in_dnd() -> None:
    contents = read(CLOCK_SLOT)

    assert "NotificationChip {" in contents
    assert "server: root.notificationServer" in contents
    assert "suppressed: root.suppressed" in contents
    assert "vertical: root.vertical" in contents
    assert "visible: !chip.active" in contents
    assert "chip.active ? chip.width : clock.implicitWidth" in contents
    assert "compact: root.compact" in contents
    assert "notificationActive: chip.active" in contents


def test_notification_chip_keeps_latest_and_restarts_its_timeout() -> None:
    chip = read(REPOSITORY_ROOT / "modules" / "bar" / "NotificationChip.qml")

    assert "values[values.length - 1]" in chip
    assert "onNotificationChanged" in chip
    assert "expireTimer.restart()" in chip
    assert "root.notification.dismiss()" in chip
    assert "root.spawned = false" not in chip


def test_music_mini_and_hover_controls() -> None:
    mini = read(MUSIC_MINI)
    vertical = read(MUSIC_VERTICAL)
    controls = read(MUSIC_CONTROLS)

    assert "sourceWidget: musicFull" in read(HORIZONTAL)
    assert "radius: width / 2" in mini
    assert "cyclePlayer" in mini
    assert "MusicButton {" in mini
    assert "signal activated()" in mini
    assert "implicitWidth: 64" in mini
    assert "compact: true" in vertical
    assert "expanded: false" in vertical
    assert "MusicWidget {" in vertical
    assert 'placement: root.barAtLeft ? "left" : "right"' in vertical
    assert "root.barAtLeft ? \"left\" : \"right\"" in vertical
    # El anillo de progreso se mide contra la caja del cover, no contra
    # `parent`: dentro de PathAngleArc eso es el widget entero y el anillo
    # se ovala a todo lo ancho en vez de abrazar la carátula.
    widget = read(MUSIC_WIDGET)
    assert "id: coverBox" in widget
    assert widget.count("centerX: coverBox.width / 2") == 2
    assert widget.count("radiusX: coverBox.width / 2 - 2") == 2
    assert "centerX: parent.width / 2" not in widget
    assert "widget.hovering || controls.hovered" in vertical
    assert "Edges.Right | Edges.Bottom" in controls
    assert "Edges.Left | Edges.Bottom" in controls
    assert 'property string placement: "left"' in controls


def test_overflow_menu_reaches_hidden_apps() -> None:
    button = read(OVERFLOW_BUTTON)
    popup = read(OVERFLOW_POPUP)

    assert "implicitWidth: root.cellSize" in button
    assert "hiddenCount" in button
    assert "hiddenAlert" in button
    assert "text: \"⋯\"" in button
    assert "PopupWindow {" in popup
    assert "property var apps: []" in popup
    # Sólo las escondidas, separadas en abiertas y ancladas, con buscador
    # cuando son muchas.
    assert "runningApps" in popup
    assert "pinnedApps" in popup
    assert '"Abiertas"' in popup
    assert '"Ancladas"' in popup
    assert "searchVisible: root.apps.length > 15" in popup
    assert "Repeater {" in popup
    assert "root.close();" in popup
    assert "launchRequested" in popup
    assert "menuRequested" in popup
    assert "BarDockClickCatcher {" in read(HORIZONTAL)
    assert "BarDockClickCatcher {" in read(VERTICAL)


def test_config_panel_offers_bar_dock_as_a_third_option() -> None:
    contents = read(PANEL)

    # La Barra dock vive en el selector del encabezado junto a Barra y Dock.
    assert '{ key: "bar", label: "Barra" }' in contents
    assert '{ key: "dock", label: "Dock" }' in contents
    assert '{ key: "barDock", label: "Barra dock" }' in contents
    assert "ShellLayout.setBarDockActive(key === \"barDock\")" in contents
    # El dock independiente se oculta mientras la Barra dock está activa.
    assert "visible: !ShellLayout.barDockActive" in contents
    # La barra se resalta en la vista previa en los dos modos de barra.
    assert 'opacity: root.configuring !== "dock" ? 1 : 0.45' in contents
    # Subtítulo adaptado a los tres modos.
    assert 'root.configuring === "barDock"'
    assert '"Barra dock · "' in contents
    assert '"Dock: "' in contents
    # Los controles de la barra (modo, posición, a todo lo ancho) aplican en
    # Barra y Barra dock, no en Dock.
    assert 'options: root.configuring !== "dock"' in contents
    assert 'value: root.configuring !== "dock"' in contents
    assert "visible: root.configuring !== \"dock\"" in contents


def test_config_panel_controls_the_dock_layout_screen_prefs() -> None:
    contents = read(PANEL)

    assert "ShellLayout.setBarOnPrimary" in contents
    assert "ShellLayout.setBarOnSecondary" in contents
    assert "ShellLayout.setDockOnPrimary" in contents
    assert "ShellLayout.setDockOnSecondary" in contents


def test_tray_can_be_forced_collapsed_without_overwriting_the_user_preference() -> None:
    contents = read(TRAY)

    assert "property bool persistCollapsed: true" in contents
    assert "property bool layoutCollapsed: false" in contents
    assert "property bool userCollapsed: false" in contents
    assert "root.layoutCollapsed || root.userCollapsed" in contents
    assert "onCollapsedChanged: if (!root.syncing && root.persistCollapsed) root.save()" in contents
    assert "root.userCollapsed = adapter.collapsed === true;" in contents


def test_the_bar_dock_breathes_two_pixels_top_and_bottom() -> None:
    """Sólo la Barra dock: 2 px más arriba y abajo. En horizontal es
    grosor (44 frente a 40); en vertical, aire en los extremos. La barra
    normal y el dock conservan sus medidas y los laterales no se tocan.
    """
    bar = (REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml").read_text(
        encoding="utf-8")
    assert "readonly property int thickness: bar.barDock && !bar.vertical" in bar
    assert "? Theme.barHeight + 4 : Theme.barHeight" in bar

    vertical = (REPOSITORY_ROOT / "modules" / "bar"
                / "BarDockVertical.qml").read_text(encoding="utf-8")
    assert "readonly property int endMargin: root.edgeMargin + 2" in vertical
    assert "y: root.endMargin" in vertical
    assert "y: parent.height - root.endMargin - height" in vertical


def test_the_app_strip_scrolls_and_prioritizes_running_apps() -> None:
    """La tira compartida: rueda/arrastre para desplazar, enfocada y
    abiertas primero con desbordamiento, y máximo configurable.
    """
    strip = (REPOSITORY_ROOT / "modules" / "bar"
             / "BarDockAppStrip.qml").read_text(encoding="utf-8")
    assert "WheelHandler" in strip
    assert "scrollOffset" in strip
    assert "isFocused" in strip
    assert "countFor" in strip
    assert "hiddenRunning" in strip
    assert "hiddenPinned" in strip
    for name in ("BarDockHorizontal.qml", "BarDockVertical.qml"):
        host = (REPOSITORY_ROOT / "modules" / "bar" / name).read_text(
            encoding="utf-8")
        assert "BarDockAppStrip {" in host
        assert "maxVisible: ShellLayout.barDockMaxApps" in host
        assert "apps: centerStrip.hiddenApps" in host
    layout = (REPOSITORY_ROOT / "theme" / "ShellLayout.qml").read_text(
        encoding="utf-8")
    assert "barDockMaxApps" in layout
    panel = read(PANEL)
    assert "ShellLayout.setBarDockMaxApps" in panel

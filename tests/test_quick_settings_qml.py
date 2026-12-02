"""Contrato de la categoría "Configs rápidas" del menú secundario.

El panel es QML puro: no se puede levantar en los tests, así que aquí se
comprueba lo que no debe volver por descuido: que la categoría exista y sea la
primera, que el botón de engranaje de la barra la abra, que el panel hable con
`caparazon-wm` (y no con D-Bus de KDE), que el brillo use el CLI, que "no
molestar" suppresses el chip de notificaciones y que "mantener despierto" use
el protocolo Wayland de inactividad.
"""

from __future__ import annotations

import re
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]

SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSettingsPanel.qml"
SLIDER = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSlider.qml"
TILE = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickTile.qml"
MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "AudioDeviceMenu.qml"
EXPANDABLE = REPOSITORY_ROOT / "modules" / "secondmenu" / "ExpandableBlock.qml"
BLUETOOTH_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "BluetoothDeviceMenu.qml"
BLUETOOTH_HELPERS = REPOSITORY_ROOT / "modules" / "secondmenu" / "BluetoothDevice.js"
MINI_TILE = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickMiniTile.qml"
BUTTON = REPOSITORY_ROOT / "modules" / "bar" / "QuickSettingsButton.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
CHIP = REPOSITORY_ROOT / "modules" / "bar" / "NotificationChip.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
BAR_ICONS = REPOSITORY_ROOT / "modules" / "icons" / "BarIcons.js"
NIRI_CONFIG = REPOSITORY_ROOT / "integration" / "niri" / "config.kdl"

BASE_CATEGORIES = re.compile(
    r"baseCategories:\s*\[(.*?)\]",
    re.DOTALL,
)


def base_categories() -> str:
    """Cuerpo de la lista de categorías del menú secundario."""
    contents = SECOND_MENU.read_text(encoding="utf-8")
    match = BASE_CATEGORIES.search(contents)

    assert match is not None, "SecondMenu.qml no declara baseCategories"
    return match.group(1)


def test_the_quick_settings_category_is_the_first_one() -> None:
    """La categoría nueva va primera: es la que se abre desde el engranaje."""
    categories = base_categories()
    first = re.search(r"\{(.*?)\}", categories, re.DOTALL)

    assert first is not None
    assert 'key: "rapidas"' in first.group(1)


def test_the_quick_settings_category_has_its_label_and_icon() -> None:
    categories = base_categories()

    assert 'label: "Configs rápidas"' in categories
    assert 'icon: "preferences-system"' in categories


def test_the_second_menu_loads_the_quick_settings_panel() -> None:
    """El raíl tiene que saber qué panel pintar para esa categoría."""
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert 'root.category === "rapidas"' in contents
    assert "quickComponent" in contents
    assert "QuickSettingsPanel" in contents


def test_the_second_menu_relays_the_power_request() -> None:
    """El tile de sesión pide el menú de energía: lo propaga hacia arriba."""
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert "signal powerRequested()" in contents
    assert "onPowerRequested: root.powerRequested()" in contents


def test_the_quick_settings_panel_uses_the_cli() -> None:
    """Brillo, captura y grabación pasan por `caparazon-wm`."""
    contents = PANEL.read_text(encoding="utf-8")

    assert '"caparazon-wm"' in contents
    assert '"brightness"' in contents
    assert '"screenshot"' in contents
    assert '"record"' in contents


def test_the_quick_settings_panel_does_not_talk_to_kde_directly() -> None:
    """El panel es agnóstico: nada de D-Bus de KDE."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "qdbus6" not in contents
    assert "org.kde" not in contents


def test_the_quick_settings_panel_uses_pipewire_for_the_audio_sliders() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Pipewire.defaultAudioSink" in contents
    assert "Pipewire.defaultAudioSource" in contents


def test_the_quick_settings_panel_uses_quickshell_for_the_radios() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Networking.wifiEnabled" in contents
    assert "Bluetooth.defaultAdapter" in contents


def test_the_quick_settings_panel_marks_the_session_tile() -> None:
    """El tile de sesión es el que abre el menú de energía."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "signal powerRequested()" in contents
    assert "root.powerRequested()" in contents


def test_the_panel_names_every_slider() -> None:
    """Volumen, micrófono y brillo se identifican en el propio control."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'label: "Volumen"' in contents
    assert 'label: "Micrófono"' in contents
    assert 'label: "Brillo"' in contents


def test_the_radio_tiles_are_always_shown() -> None:
    """Red y Bluetooth siempre están: sin radio se muestran apagados."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "visible: root.hasWifi" not in contents
    assert "visible: root.hasBluetooth" not in contents
    assert "No disponible" in contents


def test_the_power_tile_is_filled_on_performance() -> None:
    """El perfil de energía en performance se pinta entero."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'active: root.powerProfile === "performance"' in contents


def test_the_session_tile_shares_the_grid() -> None:
    """Sesión es un cuadrado más de la rejilla, no una fila aparte."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'title: "Sesión"' in contents
    assert "title: \"Sesión\"" in contents


def test_the_clock_uses_a_twelve_hour_format() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "hh:mm AP" in contents


def test_the_slider_marks_the_overdrive_range() -> None:
    """El tramo 100–150 % del volumen va en el color de exceso."""
    contents = SLIDER.read_text(encoding="utf-8")

    assert "Qt.darker(Theme.m3Primary, 1.6)" in contents
    assert "normalMaximum" in contents


def test_the_slider_reports_the_percentage() -> None:
    contents = SLIDER.read_text(encoding="utf-8")

    assert "signal moved(real value)" in contents
    assert "percent" in contents


def test_the_slider_measures_the_percentage_from_the_normal_maximum() -> None:
    """El 100 % del volumen es 1.0, no el tope de 1.5: si no, marca 67 %."""
    contents = SLIDER.read_text(encoding="utf-8")

    assert "readonly property real percent: root.normalMaximum > 0" in contents
    assert "Math.round((root.shownValue / root.normalMaximum) * 100)" in contents


def test_the_slider_carries_a_label() -> None:
    """Cada slider dice qué controla: sin eso no hay identificativo."""
    contents = SLIDER.read_text(encoding="utf-8")

    assert "property string label" in contents
    assert "root.label" in contents


def test_the_tile_paints_its_active_state() -> None:
    contents = TILE.read_text(encoding="utf-8")

    assert "Theme.m3Primary" in contents
    assert "Theme.m3OnPrimary" in contents
    assert "Theme.chip" in contents
    assert "Theme.text" in contents


def test_the_expandable_block_fades_its_content_in() -> None:
    """Al abrir, el alto crece y el contenido se funde: no aparece de golpe.

    Con ``visible`` atado al estado, al cerrar el bloque se corta en seco y
    al abrir el contenido salta dentro de un hueco que ya está abierto.
    """
    contents = EXPANDABLE.read_text(encoding="utf-8")

    assert "property bool expanded: false" in contents
    assert "property real progress:" in contents
    assert "Behavior on progress" in contents
    assert "height: holder.implicitHeight * root.progress" in contents
    assert "opacity: root.progress" in contents
    assert "clip: true" in contents


def test_every_dropdown_of_the_panel_uses_the_animated_block() -> None:
    """Los cinco desplegables (audio, micrófono, Bluetooth, grabación y redes)."""
    contents = PANEL.read_text(encoding="utf-8")

    assert contents.count("ExpandableBlock {") == 5
    assert "expanded: root.showSinks" in contents
    assert "expanded: root.showSources" in contents
    assert "expanded: root.recordOptionsOpen" in contents
    assert "expanded: root.networkMenuOpen" in contents


def test_the_tile_animates_its_icon_and_texts_with_the_background() -> None:
    """El icono saltaba de color mientras el chip se fundía: eso se notaba.

    Sobre todo en la luz nocturna, donde el icono y el subtítulo cambian con
    el nivel y el fondo tarda lo mismo en fundirse.
    """
    contents = TILE.read_text(encoding="utf-8")

    assert "property color iconColor:" in contents
    assert "property color textColor:" in contents
    assert "property color subtitleColor:" in contents
    assert "Behavior on iconColor" in contents
    assert "Behavior on textColor" in contents
    assert "Behavior on subtitleColor" in contents
    assert "colorizationColor: root.iconColor" in contents


def test_the_tile_fades_its_subtitle_when_it_changes() -> None:
    """El subtítulo cambia al cyclar el nivel: se funde en vez de saltar."""
    contents = TILE.read_text(encoding="utf-8")

    assert "onTextChanged:" in contents
    assert "NumberAnimation on opacity" in contents
    assert "subtitleFade.restart()" in contents


def test_the_night_light_applies_the_last_level_and_confirms_at_once() -> None:
    """El nivel no debe volver atrás ni esperar al poll de un segundo.

    Un ``Process`` vivo no reinicia con ``setCommand``: la pulsación se
    perdía y el estado pintado a la espera volvía al anterior.
    """
    contents = PANEL.read_text(encoding="utf-8")

    assert "property string nightLightPending" in contents
    assert "root.nightLightPending = next" in contents
    assert "if (!nightLightSet.running)" in contents
    assert "function applyNightLight(level)" in contents
    assert "root.applyNightLight(root.nightLightPending)" in contents
    assert "nightLightQuery.running = true" in contents
    # El Proceso de Quickshell avisa con onExited, no con onFinished.
    assert "onExited: (exitCode) =>" in contents


def test_the_bluetooth_tile_shows_the_device_and_its_battery() -> None:
    """La tile nombra el dispositivo conectado y lleva su icono."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "subtitle: root.bluetoothSubtitle()" in contents
    assert "subtitleIconSource: root.bluetoothDeviceIcon()" in contents
    assert "expanded: root.bluetoothMenuOpen" in contents
    assert "chevronSource: root.chevronIcon" in contents
    assert "BluetoothDevice.batteryText(" in contents
    assert "BluetoothDevice.iconNames(" in contents


def test_the_bluetooth_menu_scans_connects_and_disconnects() -> None:
    """El menú escanea, conecta y desconecta; el estado del dispositivo manda."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "BluetoothDeviceMenu {" in contents
    assert "onScanRequested: root.scanBluetooth()" in contents
    assert "onActivated: (device) => root.toggleBluetoothDevice(device)" in contents
    assert "device.connect()" in contents
    assert "device.disconnect()" in contents
    assert "root.adapter.discovering = true" in contents
    # Al abrir el menú se escanea: si no, la lista sale vacía.
    assert "if (root.bluetoothMenuOpen)" in contents


def test_the_bluetooth_menu_lists_the_devices_with_their_icon() -> None:
    contents = BLUETOOTH_MENU.read_text(encoding="utf-8")

    assert "BluetoothDevice.batteryText(" in contents
    assert "BluetoothDevice.iconNames(" in contents
    assert "Escanear" in contents
    assert "Escaneando" in contents
    assert "signal activated(var device)" in contents
    assert "signal scanRequested()" in contents


def test_the_tile_accepts_an_icon_next_to_the_subtitle() -> None:
    """El iconito del dispositivo va con el subtítulo, no en su sitio."""
    contents = TILE.read_text(encoding="utf-8")

    assert "property string subtitleIconSource" in contents
    assert "source: root.subtitleIconSource" in contents


def test_the_user_card_carries_the_hour_the_date_and_the_greeting() -> None:
    """El usuario va en una tarjeta con su estilo, no suelto arriba."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "id: userCard" in contents
    assert "Theme.chip" in contents
    # Bordes redondos: la tarjeta ya no usa el radio del tema.
    assert "radius: 28" in contents
    assert "Greeting.greeting(clock.date.getHours())" in contents
    assert "Theme.fontJP" in contents
    assert '"hh:mm AP"' in contents
    assert '"dd/MM/yyyy"' in contents


def test_the_user_card_is_on_the_left_and_the_sliders_on_the_right() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert contents.index("id: userCard") < contents.index("id: slidersColumn")
    assert "width: parent.width - userCard.width - parent.spacing" in contents


def test_the_tiles_stay_below_the_user_and_the_sliders() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert contents.index("id: slidersColumn") < contents.index("id: tileBlock")
    assert contents.index("id: userCard") < contents.index("id: slidersColumn")


def test_the_normal_tiles_are_small_rectangles() -> None:
    """Las tiles sin desplegable son rectángulos de dos cuadrados de ancho."""
    contents = MINI_TILE.read_text(encoding="utf-8")

    assert "implicitWidth: 128" in contents
    assert "implicitHeight: 56" in contents
    assert "radius: Theme.radius" in contents
    assert "Theme.chip" in contents
    assert "property string stateText" in contents
    assert "signal activated()" in contents


def test_the_panel_uses_the_small_tiles_for_the_ones_without_a_dropdown() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert contents.count("QuickMiniTile {") == 8
    # Las que llevan desplegable siguen siendo rectangulares y anchas.
    assert contents.count("QuickTile {") == 3
    assert "id: miniGrid" in contents
    assert "columns: 4" in contents


def test_the_style_tile_replaces_the_wifi_one_in_the_grid() -> None:
    """El cambio rápido de estilo ocupa el hueco que dejó el WiFi."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'title: "Estilo"' in contents
    assert "stateText: StyleCycle.label(ThemeStyle.style)" in contents
    assert "onActivated: root.cycleStyle()" in contents
    # El WiFi ya no está en la rejilla: vive en la fila de las anchas.
    grid = contents[contents.index("id: miniGrid"):]
    assert "title: \"WiFi\"" not in grid


def test_the_wide_tiles_go_above_the_small_grid() -> None:
    """Las tres tiles grandes abren la categoría; las pequeñas van debajo."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "id: wideTilesRow" in contents
    assert contents.index("id: wideTilesRow") < contents.index("id: miniGrid")


def test_the_wide_tiles_keep_their_order() -> None:
    """Bluetooth, red y grabación, en ese orden."""
    contents = PANEL.read_text(encoding="utf-8")

    assert contents.index('title: "Bluetooth"') < contents.index(
        "title: root.networkTitle()")
    assert contents.index("title: root.networkTitle()") < contents.index(
        'title: "Grabación"')


def test_the_tiles_fill_the_width_of_the_category() -> None:
    """El bloque de tiles ocupa lo mismo que la tarjeta y los sliders."""
    contents = PANEL.read_text(encoding="utf-8")

    block = re.search(r"id: tileBlock\s*\n\s*width: ([^\n]+)", contents)
    assert block is not None
    assert block.group(1).strip() == "parent.width"


def test_the_small_tiles_share_the_width_without_a_cap() -> None:
    """Las cuatro columnas reparten el ancho entero: sin tope de 128."""
    contents = PANEL.read_text(encoding="utf-8")

    width = re.search(
        r"readonly property (?:int|real) miniTileWidth: ([^\n]+)", contents)
    assert width is not None
    assert "body.width" in width.group(1)
    assert "Math.min" not in width.group(1)
    # Y cada mini-tile toma el ancho de su columna.
    assert contents.count("width: root.miniTileWidth") == 8


def test_the_small_tiles_grow_to_fill_the_menu() -> None:
    """Las mini-tiles se estiran en alto hasta llenar el submenú."""
    contents = PANEL.read_text(encoding="utf-8")

    height = re.search(
        r"readonly property (?:int|real) miniTileHeight: ([^\n]+)", contents)
    assert height is not None
    # El alto sale del sitio que queda en el submenú, no de una constante.
    assert "scroll.height" in height.group(1)
    # Y hay un mínimo: si el submenú es pequeño, la tile no se aplana.
    assert "Math.max" in height.group(1)
    # Cada mini-tile toma el alto calculado.
    assert contents.count("height: root.miniTileHeight") == 8


def test_the_small_tiles_split_the_free_height_in_two_rows() -> None:
    """El alto libre se reparte entre las dos filas de la rejilla."""
    contents = PANEL.read_text(encoding="utf-8")

    height = re.search(
        r"readonly property (?:int|real) miniTileHeight: ([^\n]+)", contents)
    assert height is not None
    # Dos filas: el alto libre se divide entre las dos.
    assert "/ 2" in height.group(1)


def test_the_fixed_height_reads_the_real_rows() -> None:
    """El alto libre se mide con las filas de verdad.

    Los ids de QML no son propiedades del objeto raíz: `root.headerRow` es
    undefined y el cálculo se quedaba a cero, con tiles enormes.
    """
    contents = PANEL.read_text(encoding="utf-8")

    fixed = re.search(
        r"readonly property (?:int|real) fixedHeight: ([^\n]+)", contents)
    assert fixed is not None
    assert "headerRow.height" in fixed.group(1)
    assert "wideTilesRow.height" in fixed.group(1)
    assert "root.headerRow" not in fixed.group(1)
    assert "root.wideTilesRow" not in fixed.group(1)

    status = re.search(
        r"readonly property (?:int|real) statusReserve: ([^\n]+)", contents)
    assert status is not None
    assert "statusText.visible" in status.group(1)
    assert "root.statusText" not in status.group(1)


def test_the_tile_content_is_centered_vertically() -> None:
    """Con la tile alta, el icono y los textos van en el centro."""
    contents = MINI_TILE.read_text(encoding="utf-8")

    # El contenido no cuelga del borde de arriba: va en un bloque centrado.
    assert "anchors.verticalCenter: parent.verticalCenter" in contents
    # Y ese bloque agrupa icono, título y estado.
    assert "id: content" in contents


def test_the_network_tile_shows_the_wifi_or_the_wired_connection() -> None:
    """El tile de red es el WiFi si lo hay; si no, la conexión por cable."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "readonly property var wiredDevice" in contents
    assert "DeviceType.Wired" in contents
    assert 'return root.hasWifi ? "WiFi" : "Red"' in contents
    assert "return root.wiredConnected ? \"Conectado\" : \"Sin conexión\"" in contents
    # Sin WiFi no hay desplegable: ese tile sólo enciende y apaga.
    assert "expandable: root.hasWifi" in contents


def test_the_network_tile_turns_the_wired_connection_on_and_off() -> None:
    """Con el cable hay que poder apagar y prender la conexión."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "function toggleWired()" in contents
    assert "root.wiredDevice.disconnect()" in contents
    assert "root.wiredNetwork.connect()" in contents


def test_the_wifi_menu_lists_the_networks_and_connects_to_them() -> None:
    """El desplegable del WiFi muestra las redes y se conecta a ellas."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "readonly property var wifiNetworks" in contents
    assert "WifiNetworkMenu {" in contents
    assert "networks: root.wifiNetworks" in contents
    assert "onActivated: (network) => root.toggleNetwork(network)" in contents


def test_the_dropdowns_stay_under_their_own_tile() -> None:
    """Cada menú desplegable va debajo de su propia tile, en su columna."""
    contents = PANEL.read_text(encoding="utf-8")

    row = contents[contents.index("id: wideTilesRow"):contents.index("id: miniGrid")]
    assert row.index('title: "Bluetooth"') < row.index("id: bluetoothMenuBlock")
    assert row.index("title: root.networkTitle()") < row.index("id: networkMenuBlock")
    assert row.index('title: "Grabación"') < row.index("id: recordOptionsBlock")
    # Y las columnas van en el mismo orden que sus tiles.
    assert row.index("id: bluetoothMenuBlock") < row.index("id: networkMenuBlock")
    assert row.index("id: networkMenuBlock") < row.index("id: recordOptionsBlock")


def test_the_profile_card_is_as_tall_as_the_sliders() -> None:
    """La tarjeta del usuario ocupa lo mismo que los tres sliders."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "slidersColumn.height" in contents
    assert "userContent.implicitHeight + 24" in contents


def test_the_tiles_do_not_repeat_what_the_colour_already_says() -> None:
    """Ni "Inactivo" ni "Activo": el color del chip ya lo dice."""
    contents = PANEL.read_text(encoding="utf-8")

    assert '"Inactivo"' not in contents
    assert '"Activo"' not in contents
    assert '"Apagado"' not in contents
    # "No disponible" sólo queda en el mensaje del slider sin backend.
    assert contents.count('"No disponible"') == 1
    assert "unavailableText" in contents


def test_the_profile_card_uses_the_album_cover_blurred() -> None:
    """El fondo de la tarjeta es la carátula del álbum, desenfocada."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'import "../music/ArtUrls.js" as ArtUrls' in contents
    assert "root.cardBackgroundSource" in contents
    assert "blurEnabled: true" in contents
    # Un oscurecimiento ligero para que el texto resalte sin tapar la foto.
    assert '"#3D000000"' in contents


def test_the_clock_comes_before_the_avatar() -> None:
    """La tarjeta se reordena: el reloj arriba, el avatar debajo."""
    contents = PANEL.read_text(encoding="utf-8")

    assert contents.index("id: clockRow") < contents.index("id: userRow")
    # La fecha va debajo del reloj, no al lado.
    assert contents.index("id: clockRow") < contents.index('"dd/MM/yyyy"')
    # Con elementos más grandes.
    assert "font.pixelSize: 34" in contents
    assert "font.weight: Font.Bold" in contents
    assert "width: 64" in contents
    # Bordes bien redondos: ClippingRectangle recorta con el radio (un
    # Rectangle normal sólo recortaría al rectángulo y la carátula del
    # fondo se saldría por las esquinas).
    assert "radius: 28" in contents
    # El recorte va en la tarjeta y en su fondo.
    assert contents.count("ClippingRectangle {") >= 2


def test_the_profile_card_has_the_audio_wave_behind() -> None:
    """La onda del audio va detrás del perfil y la hora, sobre el fondo."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'import "../music"' in contents
    assert "id: cardWaves" in contents
    assert "waveStyle: true" in contents
    # Translúcida: no puede competir con el texto.
    assert "opacity: 0.4" in contents
    # A todo el ancho de la tarjeta y a media altura, y fuera de la máscara
    # del fondo: dentro, el radio la cortaba por las esquinas.
    assert "anchors.left: parent.left" in contents
    assert "anchors.right: parent.right" in contents
    assert "height: parent.height / 2" in contents
    # Va después del fondo y antes del contenido de la tarjeta.
    assert contents.index("id: cardBackground") < contents.index("id: cardWaves")
    assert contents.index("id: cardWaves") < contents.index("id: userContent")
    # Y dentro del recorte con radio, para no salirse por las esquinas.
    assert contents.index("id: cardWaves") < contents.index("id: userContent")
    assert "radius: 28" in contents


def test_the_quick_settings_button_resolves_its_icon_by_theme_name() -> None:
    contents = BUTTON.read_text(encoding="utf-8")

    assert "IconResolver.firstOf(" in contents
    assert "BarIcons.quickSettingsNames()" in contents
    assert "signal activated()" in contents


def test_the_bar_opens_the_quick_settings_from_the_gear_button() -> None:
    """El engranaje de la barra abre la categoría, no el calendario."""
    contents = BAR.read_text(encoding="utf-8")

    assert "QuickSettingsButton" in contents
    assert 'openSecondMenu("rapidas")' in contents


def test_the_gear_button_is_in_both_orientations() -> None:
    """En horizontal y en vertical: el acceso es el mismo."""
    contents = BAR.read_text(encoding="utf-8")

    assert contents.count("QuickSettingsButton {") >= 2


def test_the_shell_keeps_the_quick_state_globally() -> None:
    """No molestar y mantener despierto son de toda la shell."""
    contents = SHELL.read_text(encoding="utf-8")

    assert "property QtObject quickState" in contents
    assert "property bool doNotDisturb" in contents
    assert "property bool keepAwake" in contents


def test_the_shell_inhibits_the_idle_with_the_wayland_protocol() -> None:
    """Mantener despierto usa IdleInhibitor sobre una ventana auxiliar."""
    contents = SHELL.read_text(encoding="utf-8")

    assert "import Quickshell.Wayland" in contents
    assert "IdleInhibitor" in contents
    assert "implicitWidth: 1" in contents
    assert "implicitHeight: 1" in contents


def test_do_not_disturb_suppresses_the_notification_chip() -> None:
    """El chip se esconde, pero el historial sigue guardando."""
    contents = CHIP.read_text(encoding="utf-8")

    assert "property bool suppressed" in contents
    assert "root.suppressed" in contents


def test_the_bar_passes_the_disturbance_state_to_the_chip() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert "suppressed:" in contents


def test_the_bar_icons_know_the_quick_settings_gear() -> None:
    contents = BAR_ICONS.read_text(encoding="utf-8")

    assert "function quickSettingsNames()" in contents
    assert "preferences-system" in contents


def test_niri_saves_the_screenshots_in_the_captures_folder() -> None:
    """En niri la ruta la pone su config, no el CLI."""
    contents = NIRI_CONFIG.read_text(encoding="utf-8")

    assert "screenshot-path" in contents
    assert "Capturas" in contents


@pytest.mark.parametrize(
    "path",
    [PANEL, SLIDER, TILE, BUTTON],
    ids=lambda path: path.name,
)
def test_the_new_components_resolve_their_icons_by_theme_name(path: Path) -> None:
    """Ningún icono nuevo puede depender de un glifo o de un tema concreto."""
    contents = path.read_text(encoding="utf-8")

    assert "\\u{F" not in contents
    assert "Theme.fontIcon" not in contents


def test_only_the_panel_in_the_active_screen_queries_the_system() -> None:
    """Hay un menú por monitor: consultar en los dos duplica procesos."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "property bool active: false" in contents
    assert "onActiveChanged" in contents
    assert "function refresh()" in contents


def test_the_second_menu_marks_the_panel_as_active_only_when_visible() -> None:
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert "active: root.active" in contents


def test_the_slider_follows_the_pointer_while_dragging() -> None:
    """El brillo tarda cientos de ms en confirmar: si el asa espera la
    lectura, se queda atrás y pega saltos al soltar."""
    contents = SLIDER.read_text(encoding="utf-8")

    assert "property bool dragging: false" in contents
    assert "readonly property real shownValue" in contents
    assert "root.dragging ? root.dragValue : root.value" in contents
    assert "root.shownValue" in contents


def test_the_slider_stops_animating_while_the_pointer_is_down() -> None:
    contents = SLIDER.read_text(encoding="utf-8")

    assert "enabled: !root.dragging" in contents


def test_the_panel_does_not_let_a_stale_read_pull_the_brightness_back() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "root.brightnessPercent = value" in contents
    assert "!brightnessSlider.dragging" in contents
    assert "!brightnessSet.running" in contents
    assert "!brightnessDebounce.running" in contents


def test_the_slider_can_expand_a_device_list() -> None:
    """Chevron opcional: sólo los sliders de audio lo llevan."""
    contents = SLIDER.read_text(encoding="utf-8")

    assert "property bool expandable: false" in contents
    assert "property bool expanded: false" in contents
    assert "property string chevronSource" in contents
    assert "signal toggled()" in contents
    assert "root.expanded ? 180 : 0" in contents
    assert "root.toggled()" in contents


def test_the_slider_percentage_makes_room_for_the_chevron() -> None:
    contents = SLIDER.read_text(encoding="utf-8")

    assert "anchors.right: root.expandable ? chevron.left : parent.right" in contents


def test_the_device_menu_lists_devices_with_a_check() -> None:
    assert MENU.exists(), "falta modules/secondmenu/AudioDeviceMenu.qml"
    contents = MENU.read_text(encoding="utf-8")

    assert "property var devices" in contents
    assert "property string defaultName" in contents
    assert "signal selected(var node)" in contents
    assert "root.selected(modelData)" in contents
    assert "No hay dispositivos" in contents


def test_the_audio_sliders_offer_the_device_list() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "AudioDeviceMenu {" in contents
    assert "property bool showSinks" in contents
    assert "property bool showSources" in contents
    assert "Pipewire.preferredDefaultAudioSink = node" in contents
    assert "Pipewire.preferredDefaultAudioSource = node" in contents
    # Los dos sliders de audio y las tiles de grabación y Bluetooth llevan su
    # chevron.
    assert contents.count("expandable: true") == 4


def test_the_device_lists_filter_monitors_and_streams() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert 'endsWith(".monitor")' in contents
    assert "isStream" in contents
    assert "PwNodeType.Audio" in contents
    assert "PwNodeType.Sink" in contents
    assert "PwNodeType.Source" in contents


def test_the_night_light_tile_cycles_levels() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "property string nightLightLevel" in contents
    assert "property var nightLightChoices" in contents
    assert 'command: ["caparazon-wm", "nightlight"]' in contents
    assert '"nightlight", "--level", level' in contents
    assert '"nightlight", "--off"' in contents
    assert "Luz nocturna" in contents
    assert "available: root.nightLightAvailable" in contents
    assert "BarIcons.nightLightNames()" in contents


def test_the_night_light_poll_only_runs_while_open() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "id: nightLightPoll" in contents
    assert "interval: 1000" in contents
    assert "running: root.active" in contents


def test_bar_icons_offer_night_light_names() -> None:
    contents = BAR_ICONS.read_text(encoding="utf-8")

    assert "function nightLightNames()" in contents
    assert '"night-light"' in contents


def test_the_unavailable_cards_look_like_the_wifi_tile() -> None:
    """Las tarjetas sin backend se apagan igual que el tile de WiFi."""
    slider = SLIDER.read_text(encoding="utf-8")
    tile = TILE.read_text(encoding="utf-8")

    assert "opacity: root.available ? 1 : 0.55" not in slider
    assert re.search(r"opacity: root\.available \? 1 : 0\.5\b", slider)
    assert re.search(r"opacity: root\.available \? 1 : 0\.5\b", tile)


def test_the_night_light_cli_errors_are_not_swallowed() -> None:
    """Un CLI obsoleto ("comando desconocido") debe verse, no fallar en silencio."""
    contents = PANEL.read_text(encoding="utf-8")

    query = contents[contents.index("id: nightLightQuery"):contents.index("id: nightLightSet")]
    assert "stderr: StdioCollector" in query
    setter = contents[contents.index("id: nightLightSet"):contents.index("id: nightLightPoll")]
    assert "stderr: StdioCollector" in setter


def test_an_unavailable_tile_is_not_painted_as_active() -> None:
    """Sin backend la cápsula se apaga: el "No disponible" se ve como el WiFi."""
    contents = TILE.read_text(encoding="utf-8")

    assert "readonly property bool accented: root.active && root.available" in contents
    assert "color: root.accented" in contents
    assert "opacity: root.available ? 1 : 0.5" in contents


def test_the_panel_marks_the_unavailable_tiles_with_available() -> None:
    """El panel declara la disponibilidad; el componente la pinta y la bloquea."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "available: root.hasWifi" in contents
    assert "available: root.hasBluetooth" in contents
    assert "available: root.powerChoices.length > 0" in contents
    assert "available: root.hasWifi || root.hasBluetooth" in contents
    assert "available: root.nightLightAvailable" in contents
    assert "enabled: root.hasWifi" not in contents
    assert "enabled: root.nightLightAvailable" not in contents


def test_a_tile_can_have_a_chevron() -> None:
    contents = TILE.read_text(encoding="utf-8")

    assert "property bool expandable: false" in contents
    assert "property bool expanded: false" in contents
    assert "property string chevronSource" in contents
    assert "signal toggled()" in contents
    assert "root.expanded ? 180 : 0" in contents


def test_the_recording_tile_opens_its_options() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert 'command: ["caparazon-wm", "record", "settings"]' in contents
    assert '["caparazon-wm", "record", "set", key, value]' in contents
    assert "recordOptionsOpen" in contents
    assert "Opciones de grabación" in contents


def test_the_recording_options_cover_the_agreed_choices() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    for label in ("Nativa", "1080p", "720p", "H.264", "HEVC", "VP9", "AV1",
                  "Sistema", "Micrófono", "Sin audio"):
        assert label in contents
    assert 'root.setRecordOption("cursor"' in contents

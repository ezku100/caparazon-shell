"""Mejoras de Configs rápidas inspiradas en Ambxst.

Cubre las APIs reales de Quickshell 0.3 usadas por el panel:
- WiFi: contraseña con ``WifiNetwork.connectWithPsk`` y olvidar con
  ``Network.forget``.
- Bluetooth: olvidar con ``BluetoothDevice.forget`` y emparejar con
  ``BluetoothDevice.pair``.
- Mezclador de audio por aplicación con los streams de ``Pipewire.nodes``.
- Protección auditiva («ear-bang») persistida en ``quick-settings.json``.
- Pulsación larga para submenús y objetivos táctiles de al menos 36 px.

Son contratos estáticos de QML, como el resto de tests de este panel.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"
PANEL = SECOND_MENU / "QuickSettingsPanel.qml"
WIFI_MENU = SECOND_MENU / "WifiNetworkMenu.qml"
BLUETOOTH_MENU = SECOND_MENU / "BluetoothDeviceMenu.qml"
AUDIO_MENU = SECOND_MENU / "AudioDeviceMenu.qml"
SLIDER = SECOND_MENU / "QuickSlider.qml"
TILE = SECOND_MENU / "QuickTile.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_wifi_menu_asks_for_password_on_secure_new_networks() -> None:
    menu = contents(WIFI_MENU)

    # La API real de Quickshell.Networking trae la seguridad y connectWithPsk.
    assert "import Quickshell.Networking" in menu
    assert "WifiSecurityType.Open" in menu
    assert "WifiSecurityType.Owe" in menu
    assert "network.known !== true" in menu
    assert "signal pskSubmitted(var network, string password)" in menu
    assert "root.pskSubmitted(network, password)" in menu

    # Campo táctil sin QtQuick.Controls, en modo contraseña.
    assert "TextInput {" in menu
    assert "echoMode: TextInput.Password" in menu
    assert 'passwordCharacter: "•"' in menu
    assert 'text: "Contraseña"' in menu
    assert 'text: "Conectar"' in menu
    assert 'text: "Cancelar"' in menu
    assert "Qt.ImhSensitiveData" in menu
    assert "QtQuick.Controls" not in menu
    # No se registra la contraseña en logs.
    assert "console.log" not in menu


def test_wifi_forget_uses_network_forget_and_panel_wires_it() -> None:
    menu = contents(WIFI_MENU)
    panel = contents(PANEL)

    assert "property bool confirmForget: false" in menu
    assert 'text: entry.confirmForget ? "¿Olvidar?" : "Olvidar"' in menu
    assert "signal forgetRequested(var network)" in menu
    assert "root.forgetRequested(entry.modelData)" in menu

    assert "function connectWifiNetwork(network, password)" in panel
    assert "network.connectWithPsk(psk)" in panel
    assert "function forgetWifiNetwork(network)" in panel
    assert "network.forget();" in panel
    assert "onPskSubmitted: (network, password) => root.connectWifiNetwork(network, password)" in panel
    assert "onForgetRequested: (network) => root.forgetWifiNetwork(network)" in panel
    # Se conserva el comportamiento táctil de conectar/desconectar existente.
    assert "function toggleNetwork(network)" in panel
    assert "network.connect();" in panel
    assert ".disconnect();" in panel


def test_wifi_touch_targets_are_at_least_36px() -> None:
    menu = contents(WIFI_MENU)

    assert re.search(r"id: row\s*\n\s*width: parent\.width\s*\n\s*height: 44", menu)
    assert "height: 40" in menu  # campo de contraseña
    assert "height: 36" in menu  # botón olvidar y TextInput
    assert "height: 38" in menu  # botones Cancelar/Conectar


def test_bluetooth_menu_forgets_pairs_and_shows_pairing_state() -> None:
    menu = contents(BLUETOOTH_MENU)
    panel = contents(PANEL)

    assert "signal forgetRequested(var device)" in menu
    assert "signal pairRequested(var device)" in menu
    assert 'row.confirmForget ? "¿Olvidar?" : "Olvidar"' in menu
    assert "row.confirmForget = true;" in menu
    assert "root.forgetRequested(row.modelData)" in menu
    assert 'return "Emparejar";' in menu
    assert 'return "Emparejado";' in menu
    assert 'return "Sin emparejar";' in menu
    assert "BluetoothDevice.batteryText(" in menu
    assert "BluetoothDevice.iconNames(" in menu
    assert "BluetoothDevice.deviceName(" in menu
    # Usa los métodos reales de Quickshell.Bluetooth, sin bluetoothctl.
    assert "bluetoothctl" not in menu
    assert "bluetoothctl" not in panel

    assert "function forgetBluetoothDevice(device)" in panel
    assert "device.forget();" in panel
    assert "function pairBluetoothDevice(device)" in panel
    assert "device.pair();" in panel
    assert "onForgetRequested: (device) => root.forgetBluetoothDevice(device)" in panel
    assert "onPairRequested: (device) => root.pairBluetoothDevice(device)" in panel
    # Conectar/desconectar y escaneo siguen intactos.
    assert "device.connect();" in panel
    assert "device.disconnect();" in panel
    assert "onScanRequested: root.scanBluetooth()" in panel


def test_bluetooth_touch_targets_are_at_least_36px() -> None:
    menu = contents(BLUETOOTH_MENU)

    assert re.search(r"height: 50\s*\n\s*radius: Theme\.radius", menu)
    assert "height: 36" in menu  # escanear y acción olvidar/emparejar


def test_panel_builds_the_app_mixer_from_pipewire_streams() -> None:
    panel = contents(PANEL)

    assert "function streamNodes(sinks)" in panel
    assert "node.isStream" in panel
    assert "node.audio" in panel
    assert "node.isSink === sinks" in panel
    assert "readonly property var outputAppStreams" in panel
    assert "readonly property var inputAppStreams" in panel
    assert "readonly property var trackedAppStreams" in panel
    assert "objects: root.trackedAppStreams" in panel
    assert "streams: root.outputAppStreams" in panel
    assert "streams: root.inputAppStreams" in panel
    # Los sliders de altavoz y micrófono no se tocan.
    assert "Pipewire.defaultAudioSink" in panel
    assert "Pipewire.defaultAudioSource" in panel
    assert 'label: "Volumen"' in panel
    assert 'label: "Micrófono"' in panel
    assert "Pipewire.preferredDefaultAudioSink = node" in panel
    assert "Pipewire.preferredDefaultAudioSource = node" in panel


def test_audio_menu_mixes_app_streams_with_volume_and_mute() -> None:
    menu = contents(AUDIO_MENU)

    assert "property var streams: []" in menu
    assert 'text: "Aplicaciones"' in menu
    assert 'props["application.name"]' in menu
    assert "function streamLabel(node)" in menu
    assert "function percentLabel(volume, muted)" in menu
    assert "streamRow.modelData.audio.volume" in menu
    assert "streamRow.modelData.audio.muted" in menu
    assert "BarIcons.volumeNames(" in menu
    assert "preventStealing: true" in menu
    # La lista de dispositivos y sus textos siguen presentes.
    assert "property var devices" in menu
    assert "property string defaultName" in menu
    assert "signal selected(var node)" in menu
    assert "root.selected(modelData)" in menu
    assert "No hay dispositivos" in menu
    assert "QtQuick.Controls" not in menu
    # Filas y controles del mezclador con tamaño táctil.
    assert "height: 40" in menu  # dispositivos
    assert "height: 72" in menu  # fila de aplicación
    assert "height: 36" in menu  # mute y pista táctil


def test_ear_bang_protection_limits_volume_jumps_in_increases_only() -> None:
    slider = contents(SLIDER)

    assert "property bool protectionEnabled: false" in slider
    assert "property real maxJump: 0.15" in slider
    assert "property bool protectionLimited: false" in slider
    assert "signal protectionTriggered()" in slider
    assert "function clampProtected(current, target)" in slider
    assert "if (jump <= 0 || jump <= root.maxJump)" in slider
    assert "current + root.maxJump" in slider
    # Arrastre y rueda pasan por el límite; bajar el volumen no se recorta.
    assert "root.clampProtected(" in slider
    assert "onWheel: function(wheel)" in slider
    assert "root.normalMaximum * 0.05" in slider
    assert "root.dragging = true;" in slider
    assert "root.dragValue =" in slider


def test_audio_menu_protects_app_volume_jumps_too() -> None:
    menu = contents(AUDIO_MENU)

    assert "property bool protectionEnabled: true" in menu
    assert "property real maxJump: 0.15" in menu
    assert "function clampVolume(current, target)" in menu
    assert "if (jump <= 0 || jump <= root.maxJump)" in menu
    assert "current + root.maxJump" in menu
    assert "root.clampVolume(" in menu


def test_ear_bang_toggle_is_persisted_in_quick_settings_json() -> None:
    panel = contents(PANEL)

    assert 'ThemeStyle.configDir + "/quick-settings.json"' in panel
    assert "property bool earBangProtection: true" in panel
    assert "property bool quickSettingsLoaded: false" in panel
    assert "function toggleEarBangProtection()" in panel
    assert "function saveQuickSettings()" in panel
    assert "function quickSettingsPayload()" in panel
    assert '\\"earBangProtection\\"' in panel
    assert "FileView {" in panel
    assert "JsonAdapter {" in panel
    assert "property bool earBangProtection: true" in panel.split(
        "JsonAdapter {", 1)[1]
    assert "quickSettingsWriter.running = true;" in panel
    assert "onExited: quickSettingsFile.reload()" in panel
    # Toggle visible en Configs rápidas.
    assert "CompactToggle {" in panel
    assert "height: 36" in panel
    assert 'label: "Protección auditiva"' in panel
    assert "onToggled: root.toggleEarBangProtection()" in panel
    # El slider de volumen y el mezclador reciben el estado.
    assert "protectionEnabled: root.earBangProtection" in panel
    assert "maxJump: root.maxVolumeJump" in panel
    assert "readonly property real maxVolumeJump: 0.15" in panel


def test_long_press_opens_submenus_and_chevrons_are_touch_sized() -> None:
    tile = contents(TILE)
    slider = contents(SLIDER)

    assert "onPressAndHold:" in tile
    assert "tileInput.longPressHandled = true;" in tile
    assert "root.toggled();" in tile
    assert "anchors.margins: -11" in tile

    assert "onPressAndHold:" in slider
    assert "iconButton.longPressHandled = true;" in slider
    assert "root.toggled();" in slider
    assert "anchors.margins: -11" in slider


def test_battery_time_and_power_profile_labels_stay_visible() -> None:
    panel = contents(PANEL)

    assert "function batterySummaryText()" in panel
    assert "root.batteryDevice.timeToEmpty" in panel
    assert "root.batteryDevice.timeToFull" in panel
    assert "restantes" in panel
    assert "para llenar" in panel
    assert "function powerProfileLabel()" in panel
    assert 'return "Ahorro";' in panel
    assert 'return "Equilibrado";' in panel
    assert 'return "Rendimiento";' in panel
    # Los toggles existentes se conservan; su persistencia vive en shell.qml.
    for title in ('title: "Despierto"', 'title: "No molestar"',
                  'title: "Energía"', 'title: "Luz nocturna"'):
        assert title in panel


def test_quick_settings_files_avoid_qtquick_controls() -> None:
    for path in (PANEL, WIFI_MENU, BLUETOOTH_MENU, AUDIO_MENU, SLIDER, TILE):
        text = contents(path)
        assert "import QtQuick.Controls" not in text, path.name

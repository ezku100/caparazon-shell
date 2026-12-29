import Quickshell
import Quickshell.Bluetooth
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

// Indicador de Bluetooth. Sólo ocupa espacio cuando BlueZ reconoce al menos
// un adaptador; si no hay dongle o no se detecta, desaparece por completo.
// Clic: enciende/apaga el adaptador.
Item {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: Bluetooth.adapters.values.length > 0
    readonly property bool active: root.adapter !== null
        && root.adapter.enabled
        && root.adapter.state === BluetoothAdapterState.Enabled

    readonly property string iconSource: root.active
        ? IconResolver.firstOf(["bluetooth-active", "bluetooth", "preferences-system-bluetooth"])
        : IconResolver.firstOf(["bluetooth-disabled", "bluetooth-off", "preferences-system-bluetooth"])

    implicitWidth: 28
    implicitHeight: 26
    visible: root.available

    // Mismo círculo de fondo que el selector de perfil de energía.
    GlassCard {
        anchors.centerIn: parent
        width: 26
        height: 26
        radius: ShellLayout.retroRadius(width / 2)
        fill: Theme.chipHover
        active: root.active
        hovered: hover.hovered
        bevel: 5
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: 16
        source: root.iconSource
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
            colorizationColor: root.active ? Theme.m3OnPrimary : Theme.iconTintMuted
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.adapter)
                root.adapter.enabled = !root.adapter.enabled;
        }
    }
}

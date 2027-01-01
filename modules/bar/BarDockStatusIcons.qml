import Quickshell
import QtQuick
import "../../theme"

// Iconos de estado de la Barra dock. Mismo grupo que la barra normal, pero
// con la posibilidad de ocultar los indicadores inactivos cuando el espacio
// aprieta (red desconectada, Bluetooth apagado, perfil no soportado...).
// El apagado queda siempre al final.
Grid {
    id: root

    property bool vertical: false
    property bool hideInactive: false
    // En Islas la sesión va en su capsulita: aire extra antes del botón.
    property bool separatedPower: false
    property bool showStatus: true
    property bool showSession: true
    readonly property real powerX: powerSlot.x + powerButton.x
    readonly property real powerY: powerSlot.y + powerButton.y
    readonly property real powerWidth: powerButton.width
    readonly property real powerHeight: powerButton.height

    signal quickSettingsRequested()
    signal audioRequested()
    signal powerRequested()
    signal energyRequested()

    // Cuántos indicadores se ven con el grupo completo y cuántos quedan
    // cuando se ocultan los inactivos. El reparto de espacio usa ambos.
    readonly property int allStatusCount: 5
        + (batteryIcon.present ? 1 : 0)
        + (bluetoothIcon.available ? 1 : 0)
        + (micIcon.micActive ? 1 : 0)
    readonly property int activeStatusCount: 3
        + (networkIcon.kind !== "off" ? 1 : 0)
        + (powerProfileIcon.supported ? 1 : 0)
        + (bluetoothIcon.active ? 1 : 0)
        + (micIcon.micActive ? 1 : 0)

    columns: root.vertical ? 1 : 8
    flow: Grid.LeftToRight
    columnSpacing: 4
    rowSpacing: 4

    Network {
        id: networkIcon
        visible: root.showStatus && (!root.hideInactive || networkIcon.kind !== "off")
    }

    PowerProfile {
        id: powerProfileIcon
        onActivated: root.energyRequested()
        visible: root.showStatus && (!root.hideInactive || powerProfileIcon.supported)
    }

    BluetoothIndicator {
        id: bluetoothIcon
        visible: root.showStatus && bluetoothIcon.available
            && (!root.hideInactive || bluetoothIcon.active)
    }

    BatteryRing {
        id: batteryIcon
        onActivated: root.energyRequested()
        shown: root.showStatus
    }

    MicVolume {
        onActivated: root.audioRequested()
        id: micIcon
        visible: root.showStatus && micIcon.micActive
    }

    Volume {
        visible: root.showStatus
        onActivated: root.audioRequested()
    }

    QuickSettingsButton {
        visible: root.showStatus
        onActivated: root.quickSettingsRequested()
    }

    Item {
        id: powerSlot
        width: root.vertical ? 28
            : 28 + (root.separatedPower ? 22 : 0)
        height: root.vertical
            ? 26 + (root.separatedPower ? 22 : 0) : 26

        PowerButton {
            id: powerButton
            visible: root.showSession
            anchors.right: root.vertical ? undefined : parent.right
            anchors.bottom: root.vertical ? parent.bottom : undefined
            anchors.horizontalCenter: root.vertical
                ? parent.horizontalCenter : undefined
            anchors.verticalCenter: root.vertical
                ? undefined : parent.verticalCenter
            onActivated: root.powerRequested()
        }
    }
}

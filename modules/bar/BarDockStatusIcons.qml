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

    signal quickSettingsRequested()
    signal audioRequested()
    signal powerRequested()
    signal energyRequested()

    // Cuántos indicadores se ven con el grupo completo y cuántos quedan
    // cuando se ocultan los inactivos. El reparto de espacio usa ambos.
    readonly property int allStatusCount: 5
        + (batteryIcon.hasBattery ? 1 : 0)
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

    BatteryRing {
        id: batteryIcon
        onActivated: root.energyRequested()
    }

    Network {
        id: networkIcon
        visible: !root.hideInactive || networkIcon.kind !== "off"
    }

    PowerProfile {
        id: powerProfileIcon
        onActivated: root.energyRequested()
        visible: !root.hideInactive || powerProfileIcon.supported
    }

    BluetoothIndicator {
        id: bluetoothIcon
        visible: bluetoothIcon.available
            && (!root.hideInactive || bluetoothIcon.active)
    }

    MicVolume {
        onActivated: root.audioRequested()
        id: micIcon
        visible: micIcon.micActive
    }

    Volume {
        onActivated: root.audioRequested()
    }

    QuickSettingsButton {
        onActivated: root.quickSettingsRequested()
    }

    PowerButton {
        onActivated: root.powerRequested()
    }
}

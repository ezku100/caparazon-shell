import Quickshell
import Quickshell.Services.UPower
import QtQuick
import "../../theme"
import "../icons"

// Anillo de batería para portátiles: sólo aparece si UPower reporta una
// batería de laptop. En escritorio no ocupa sitio ni se pinta.
ResourceRing {
    id: root

    // Un clic abre el panel de energía.
    signal activated()

    TapHandler {
        onTapped: root.activated()
    }

    readonly property var device: UPower.displayDevice
    readonly property bool hasBattery: root.device
        && root.device.isLaptopBattery === true
    readonly property int level: root.hasBattery
        ? Math.round(root.device.percentage * 100) : 0
    readonly property bool charging: root.hasBattery
        && (root.device.state === UPowerDeviceState.Charging
            || root.device.state === UPowerDeviceState.FullyCharged)

    visible: root.hasBattery
    label: root.charging ? "Batería cargando" : "Batería"
    value: root.level
    progressColor: root.level <= 20 && !root.charging
        ? Theme.m3Error : Theme.m3Primary
    iconSource: IconResolver.firstOf(root.charging
        ? ["battery-full-charging", "battery-charging", "battery"]
        : ["battery-full", "battery-good", "battery"])
}

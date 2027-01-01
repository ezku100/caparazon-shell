import Quickshell
import Quickshell.Services.UPower
import QtQuick
import "../../theme"
import "../icons"

// Anillo de batería para portátiles: icono rodeado por el anillo de
// carga, sin tarjeta de fondo ni shader, igual que audio/micrófono.
// Sólo aparece si UPower reporta una batería de laptop; en escritorio
// no ocupa sitio ni se pinta. Para verlo sin batería (entorno de
// pruebas) se puede forzar con CAPARAZON_BATTERY_PREVIEW=1: muestra un
// nivel de ejemplo etiquetado como prueba, nunca en producción.
ResourceRing {
    id: root

    // Interruptor del grupo que lo contiene (módulo de estado). No usar
    // `visible` desde fuera: sobrescribiría la condición de batería y
    // en escritorio se pintaría un anillo vacío al 0 %.
    property bool shown: true

    // Un clic abre el panel de energía.
    signal activated()

    TapHandler {
        onTapped: root.activated()
    }

    readonly property var device: UPower.displayDevice
    readonly property bool hasBattery: root.device
        && root.device.isLaptopBattery === true
    readonly property bool preview: !root.hasBattery
        && Quickshell.env("CAPARAZON_BATTERY_PREVIEW") === "1"
    readonly property bool present: root.hasBattery || root.preview
    readonly property int level: root.hasBattery
        ? Math.round(root.device.percentage * 100)
        : (root.preview ? 72 : 0)
    readonly property bool charging: root.hasBattery
        && (root.device.state === UPowerDeviceState.Charging
            || root.device.state === UPowerDeviceState.FullyCharged)

    visible: root.shown && root.present
    label: root.preview ? "Batería (prueba)"
        : (root.charging ? "Batería cargando" : "Batería")
    value: root.level
    progressColor: root.level <= 20 && !root.charging
        ? Theme.m3Error : Theme.m3Primary
    iconSource: IconResolver.firstOf(root.charging
        ? ["battery-full-charging", "battery-charging", "battery"]
        : ["battery-full", "battery-good", "battery"])
}

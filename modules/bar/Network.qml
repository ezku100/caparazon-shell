import Quickshell
import Quickshell.Networking
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

// Indicador de red (NetworkManager vía Quickshell.Networking).
Item {
    id: root

    implicitWidth: 28
    implicitHeight: 26

    // Networking.devices es un ObjectModel; hay que usar .values.
    readonly property var devs: Networking.devices ? Networking.devices.values : []

    readonly property bool hasWired: {
        for (const dev of root.devs) {
            if (dev.connected && dev.type === DeviceType.Wired)
                return true;
        }
        return false;
    }

    readonly property bool hasWifi: {
        for (const dev of root.devs) {
            if (dev.connected && dev.type === DeviceType.Wifi)
                return true;
        }
        return false;
    }

    // Si ambas están conectadas, Ethernet tiene prioridad.
    readonly property string kind: root.hasWired ? "wired"
        : root.hasWifi ? "wifi"
        : "off"

    readonly property string iconSource: root.kind === "wired"
        ? IconResolver.firstOf(["network-wired", "network-wired-activated", "network-workgroup"])
        : root.kind === "wifi"
        ? IconResolver.firstOf(["network-wireless-connected", "network-wireless", "network-wifi"])
        : IconResolver.firstOf(["network-wireless-disconnected", "network-wireless-offline", "network-wireless"])

    // Mismo círculo de fondo que el selector de perfil de energía.
    GlassCard {
        anchors.centerIn: parent
        width: 26
        height: 26
        radius: ShellLayout.retroRadius(width / 2)
        fill: Theme.chipHover
        active: root.kind !== "off"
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
            colorizationColor: root.kind === "off" ? Theme.iconTintMuted : Theme.m3OnPrimary
        }
    }
}

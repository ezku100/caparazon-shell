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

    // Abre Configs rápidas (donde están el interruptor y las redes WiFi).
    signal activated()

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

    readonly property string lineIconName: root.kind === "wired"
        ? "wired"
        : root.kind === "wifi" ? "wifi" : "wifi-off"

    readonly property string iconSource: root.kind === "wired"
        ? IconResolver.firstOf([
            "network-wired-symbolic", "network-wired",
            "network-wired-activated", "network-workgroup"])
        : root.kind === "wifi"
        ? IconResolver.firstOf([
            Qt.resolvedUrl("../../assets/icons/bar/network-wifi.svg"),
            "network-wireless-symbolic", "network-wireless-signal-excellent-symbolic",
            "network-wireless-connected-symbolic", "network-wireless-connected",
            "network-wireless"])
        : IconResolver.firstOf([
            "network-wireless-offline-symbolic", "network-wireless-disabled-symbolic",
            "network-wireless-disconnected-symbolic", "network-wireless-disconnected",
            "network-wireless-offline", "network-wireless"])

    // Mismo círculo de fondo que el selector de perfil de energía.
    StyledSurface {
        anchors.centerIn: parent
        width: 26
        height: 26
        radius: width / 2
        showBorder: false
        variant: root.kind === "off"
            ? (hover.hovered ? "focus" : "chip")
            : (hover.hovered ? "primaryFocus" : "primary")
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    LineIcon {
        id: lineIcon
        anchors.centerIn: parent
        name: root.lineIconName
        size: 16
        color: root.kind === "off"
            ? Theme.iconTintMuted : Theme.surfaceItemColor("primary")
    }

    // Respaldo temático si algún día falta el SVG lineal.
    IconImage {
        anchors.centerIn: parent
        implicitSize: 16
        source: root.iconSource
        visible: !lineIcon.available
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.kind === "off"
                ? Theme.iconTintMuted : Theme.surfaceItemColor("primary")
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

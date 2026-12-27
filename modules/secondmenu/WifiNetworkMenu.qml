import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "./WifiNetworks.js" as WifiNetworks

// Menú con las redes WiFi que ve el dispositivo.
//
// Cada red es un Network de Quickshell.Networking: trae el nombre, la señal
// y si está conectada. Al tocar una red se conecta; si ya lo estaba, se
// desconecta.
Column {
    id: root

    // Las redes del dispositivo WiFi.
    property var networks: []
    // Icono de la red conectada.
    property string checkSource: ""

    signal activated(var network)

    spacing: 4

    Text {
        width: parent.width
        text: "Redes"
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 11
    }

    Text {
        width: parent.width
        visible: root.networks.length === 0
        text: "No hay redes"
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 12
    }

    Repeater {
        model: root.networks

        delegate: Item {
            id: row
            required property var modelData

            width: parent.width
            height: 38

            GlassCard {
                anchors.fill: parent
                radius: Theme.radius
                fill: Theme.chipHover
                hovered: rowHover.hovered
                opacity: rowHover.hovered ? 1 : 0
                visible: opacity > 0
                bevel: 4
            }

            readonly property bool isConnected: row.modelData.connected === true

            HoverHandler {
                id: rowHover
                cursorShape: Qt.PointingHandCursor
            }

            IconImage {
                id: signalIcon
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 16
                source: IconResolver.firstOf(
                    WifiNetworks.signalIcon(row.modelData.signalStrength))
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: row.isConnected
                        ? Theme.m3Primary : Theme.iconTint
                }
            }

            Text {
                anchors.left: signalIcon.right
                anchors.leftMargin: 10
                anchors.right: check.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: WifiNetworks.label(row.modelData)
                color: row.isConnected ? Theme.m3Primary : Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                font.weight: row.isConnected ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }

            IconImage {
                id: check
                visible: row.isConnected
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 16
                source: root.checkSource
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: Theme.m3Primary
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activated(row.modelData)
            }
        }
    }
}

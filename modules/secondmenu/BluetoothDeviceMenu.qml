import Quickshell.Bluetooth
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "./BluetoothDevice.js" as BluetoothDevice

// Dispositivos Bluetooth que se despliegan bajo la tile de Bluetooth en
// Configs rápidas. Recibe la lista ya ordenada (emparejados primero) y avisa
// con `activated` al pulsar uno; el panel decide si conecta o desconecta.
Item {
    id: root

    property var devices: []
    property bool discovering: false
    property string checkSource: ""

    signal activated(var device)
    signal scanRequested()

    implicitHeight: column.implicitHeight

    Column {
        id: column
        width: parent.width
        spacing: 4

        Item {
            width: parent.width
            height: 26

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "Dispositivos"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
            }

            Item {
                id: scanButton
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: scanText.implicitWidth + 20
                height: 22
                opacity: root.discovering ? 0.5 : 1
                enabled: !root.discovering

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius
                    fill: Theme.chip
                    hovered: scanHover.hovered
                    bevel: 4
                }

                Text {
                    id: scanText
                    anchors.centerIn: parent
                    text: root.discovering ? "Escaneando…" : "Escanear"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                HoverHandler {
                    id: scanHover
                    enabled: scanButton.enabled
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.scanRequested()
                }
            }
        }

        Repeater {
            model: root.devices

            delegate: Item {
                id: row

                required property var modelData

                readonly property bool isConnected: modelData.connected === true
                readonly property bool isBusy: modelData.state === BluetoothDeviceState.Connecting
                    || modelData.state === BluetoothDeviceState.Disconnecting
                    || modelData.pairing === true

                width: column.width
                height: 34

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius
                    fill: Theme.chipHover
                    hovered: rowHover.hovered
                    opacity: rowHover.hovered ? 1 : 0
                    visible: opacity > 0
                    bevel: 4
                }

                HoverHandler {
                    id: rowHover
                    cursorShape: Qt.PointingHandCursor
                }

                IconImage {
                    id: deviceIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 16
                    source: IconResolver.firstOf(
                        BluetoothDevice.iconNames(row.modelData))
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: row.isConnected
                            ? Theme.m3Primary : Theme.iconTint
                    }
                }

                Text {
                    anchors.left: deviceIcon.right
                    anchors.leftMargin: 10
                    anchors.right: check.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const name = BluetoothDevice.deviceName(row.modelData);
                        const battery = BluetoothDevice.batteryText(row.modelData);
                        if (name.length === 0)
                            return "Dispositivo";
                        return battery.length > 0 ? name + " · " + battery : name;
                    }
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
                    implicitSize: 14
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

        Text {
            visible: root.devices.length === 0
            width: parent.width
            topPadding: 6
            bottomPadding: 6
            text: root.discovering
                ? "Buscando dispositivos…" : "No hay dispositivos"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
        }
    }
}

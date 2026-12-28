import Quickshell.Bluetooth
import Quickshell.Services.UPower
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
    signal forgetRequested(var device)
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
                    anchors.right: batteryText.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: BluetoothDevice.deviceName(row.modelData)
                        || "Dispositivo"
                    color: row.isConnected ? Theme.m3Primary : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: row.isConnected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                // Batería del dispositivo, si la publica.
                Text {
                    id: batteryText
                    anchors.right: actionButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: BluetoothDevice.batteryText(row.modelData,
                        UPower.devices
                            ? UPower.devices.values : [])
                    visible: text.length > 0
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                // Acción explícita: conectar, desconectar o el estado
                // mientras BlueZ trabaja.
                Item {
                    id: actionButton
                    anchors.right: forgetButton.visible
                        ? forgetButton.left : parent.right
                    anchors.rightMargin: forgetButton.visible ? 4 : 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: actionText.implicitWidth + 18
                    height: 24
                    opacity: row.isBusy ? 0.55 : 1

                    GlassCard {
                        anchors.fill: parent
                        radius: Theme.radius
                        fill: row.isConnected ? Theme.chipHover : Theme.chip
                        hovered: actionHover.hovered
                        active: row.isConnected
                        bevel: 4
                    }

                    Text {
                        id: actionText
                        anchors.centerIn: parent
                        text: row.isBusy
                            ? (row.modelData.state
                                === BluetoothDeviceState.Disconnecting
                                ? "Desconectando…" : "Conectando…")
                            : (row.isConnected ? "Desconectar" : "Conectar")
                        color: row.isConnected
                            ? Theme.m3OnPrimary : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                    }

                    HoverHandler {
                        id: actionHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !row.isBusy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activated(row.modelData)
                    }
                }

                // Olvidar: sólo emparejados y desconectados.
                Item {
                    id: forgetButton
                    visible: row.modelData.paired === true
                        && !row.isConnected && !row.isBusy
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24

                    GlassCard {
                        anchors.fill: parent
                        radius: Theme.radius
                        fill: Theme.chip
                        hovered: forgetHover.hovered
                        bevel: 4
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 14
                    }

                    HoverHandler {
                        id: forgetHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.forgetRequested(row.modelData)
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.rightMargin: actionButton.width
                        + (forgetButton.visible ? 34 : 12)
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

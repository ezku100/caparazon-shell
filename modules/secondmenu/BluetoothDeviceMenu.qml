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
// También expone olvidar (desemparejar) y emparejar dispositivos nuevos.
Item {
    id: root

    property var devices: []
    property bool discovering: false
    property string checkSource: ""

    signal activated(var device)
    signal scanRequested()
    signal forgetRequested(var device)
    signal pairRequested(var device)

    implicitHeight: column.implicitHeight

    function stateText(device) {
        if (!device)
            return "Sin emparejar";
        if (device.pairing === true)
            return "Emparejando…";
        if (device.connected)
            return "Conectado";
        if (device.state === BluetoothDeviceState.Connecting)
            return "Conectando…";
        if (device.state === BluetoothDeviceState.Disconnecting)
            return "Desconectando…";
        if (device.bonded === true || device.paired === true)
            return "Emparejado";
        return "Sin emparejar";
    }

    Column {
        id: column
        width: parent.width
        spacing: 4

        Item {
            width: parent.width
            height: 36

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "Dispositivos"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
            }

            StyledSurface {
                id: scanButton
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: scanText.implicitWidth + 24
                height: 36
                radius: Theme.radius
                variant: scanHover.hovered ? "focus" : "chip"
                showBorder: false
                opacity: root.discovering ? 0.5 : 1
                enabled: !root.discovering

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
                    enabled: scanButton.enabled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.scanRequested()
                }
            }
        }

        Repeater {
            model: root.devices

            delegate: StyledSurface {
                id: row

                required property var modelData
                property bool confirmForget: false

                readonly property bool isConnected: modelData.connected === true
                readonly property bool isPaired: modelData.bonded === true
                    || modelData.paired === true
                readonly property bool isBusy: modelData.state === BluetoothDeviceState.Connecting
                    || modelData.state === BluetoothDeviceState.Disconnecting
                    || modelData.pairing === true

                width: column.width
                height: 50
                radius: Theme.radius
                variant: rowHover.hovered ? "focus" : "chip"
                showBorder: false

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

                Column {
                    anchors.left: deviceIcon.right
                    anchors.leftMargin: 10
                    anchors.right: rowCheck.visible
                        ? rowCheck.left
                        : (actionButton.visible ? actionButton.left : parent.right)
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: BluetoothDevice.deviceName(row.modelData) || "Dispositivo"
                        color: row.isConnected ? Theme.m3Primary : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                        font.weight: row.isConnected ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: {
                            const state = root.stateText(row.modelData);
                            const battery = BluetoothDevice.batteryText(row.modelData);
                            return battery.length > 0
                                ? state + " · " + battery : state;
                        }
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                IconImage {
                    id: rowCheck
                    visible: row.isConnected
                    anchors.right: actionButton.visible
                        ? actionButton.left : parent.right
                    anchors.rightMargin: 8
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

                // Olvidar (emparejados) o emparejar (nuevos). Dos toques
                // para olvidar: un dispositivo emparejado no se pierde por
                // un roce en la pantalla táctil.
                StyledSurface {
                    id: actionButton
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(64, actionLabel.implicitWidth + 16)
                    height: 36
                    radius: 10
                    opacity: row.isBusy ? 0.45 : 1
                    enabled: !row.isBusy
                    variant: row.confirmForget
                        ? "primary"
                        : (actionHover.hovered ? "focus" : "chip")
                    showBorder: false
                    z: 2

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: {
                            if (row.isPaired)
                                return row.confirmForget ? "¿Olvidar?" : "Olvidar";
                            return "Emparejar";
                        }
                        color: row.confirmForget
                            ? Theme.surfaceItemColor("primary")
                            : (row.isPaired ? Theme.m3Error : Theme.text)
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: actionHover
                        enabled: actionButton.enabled
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: actionButton.enabled
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!row.isPaired) {
                                root.pairRequested(row.modelData);
                                return;
                            }
                            if (!row.confirmForget) {
                                row.confirmForget = true;
                                confirmReset.restart();
                                return;
                            }
                            row.confirmForget = false;
                            root.forgetRequested(row.modelData);
                        }
                    }
                }

                Timer {
                    id: confirmReset
                    interval: 3000
                    onTriggered: row.confirmForget = false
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

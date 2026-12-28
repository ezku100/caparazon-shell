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
// y si está conectada. La conectada lleva botón Desconectar, las conocidas
// se pueden olvidar y abajo se puede agregar una red a mano (SSID y
// contraseña, también oculta) sin salir de la shell.
Column {
    id: root

    property var networks: []
    property string checkSource: ""
    property bool manualOpen: false

    signal activated(var network)
    signal forgetRequested(var network)
    signal manualRequested(string ssid, string password)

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

            readonly property bool isConnected: row.modelData.connected === true
            readonly property bool isKnown: row.modelData.known === true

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
                anchors.right: actionButton.visible
                    ? actionButton.left : forgetButton.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: WifiNetworks.label(row.modelData)
                color: row.isConnected ? Theme.m3Primary : Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                font.weight: row.isConnected ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }

            // Desconectar, explícito en la red conectada.
            Item {
                id: actionButton
                visible: row.isConnected
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: actionText.implicitWidth + 18
                height: 24

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius
                    fill: Theme.chipHover
                    hovered: actionHover.hovered
                    active: true
                    bevel: 4
                }

                Text {
                    id: actionText
                    anchors.centerIn: parent
                    text: "Desconectar"
                    color: Theme.m3OnPrimary
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                HoverHandler {
                    id: actionHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activated(row.modelData)
                }
            }

            // Olvidar una red conocida desconectada.
            Item {
                id: forgetButton
                visible: row.isKnown && !row.isConnected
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
                anchors.rightMargin: actionButton.visible
                    ? actionButton.width + 12
                    : (forgetButton.visible ? 36 : 0)
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activated(row.modelData)
            }
        }
    }

    // Agregar una red a mano.
    Item {
        width: parent.width
        height: 30

        GlassCard {
            anchors.fill: parent
            radius: Theme.radius
            fill: Theme.chip
            hovered: manualHover.hovered
            bevel: 4
        }

        Text {
            anchors.centerIn: parent
            text: root.manualOpen ? "Cancelar" : "Agregar red manualmente"
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 11
        }

        HoverHandler {
            id: manualHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.manualOpen = !root.manualOpen
        }
    }

    Column {
        width: parent.width
        visible: root.manualOpen
        spacing: 6

        Rectangle {
            width: parent.width
            height: 32
            radius: Theme.radius
            color: Theme.chip
            border.width: 1
            border.color: Theme.m3OutlineVariant

            TextInput {
                id: ssidInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                clip: true

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ssidInput.text.length === 0
                    text: "Nombre de la red (SSID)"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 32
            radius: Theme.radius
            color: Theme.chip
            border.width: 1
            border.color: Theme.m3OutlineVariant

            TextInput {
                id: passwordInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                clip: true

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: passwordInput.text.length === 0
                    text: "Contraseña (vacía si es abierta)"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }
            }
        }

        Item {
            width: parent.width
            height: 30
            opacity: ssidInput.text.trim().length > 0 ? 1 : 0.5

            GlassCard {
                anchors.fill: parent
                radius: Theme.radius
                fill: Theme.chipHover
                hovered: connectHover.hovered
                active: true
                bevel: 4
            }

            Text {
                anchors.centerIn: parent
                text: "Conectar"
                color: Theme.m3OnPrimary
                font.family: Theme.fontUI
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }

            HoverHandler {
                id: connectHover
                cursorShape: Qt.PointingHandCursor
            }

            MouseArea {
                anchors.fill: parent
                enabled: ssidInput.text.trim().length > 0
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.manualRequested(ssidInput.text.trim(),
                        passwordInput.text);
                    passwordInput.text = "";
                    root.manualOpen = false;
                }
            }
        }
    }
}

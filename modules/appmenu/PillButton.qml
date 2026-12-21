import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../icons"

// Botón en píldora del panel de detalle del menú de apps. La acción principal
// va en el acento; las secundarias descansan sobre el chip de la tarjeta.
Item {
    id: root

    property string label: ""
    property string icon: ""
    property bool primary: false

    signal activated()

    implicitWidth: contentRow.implicitWidth + 28
    implicitHeight: 34
    opacity: root.enabled ? 1 : 0.45

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.primary ? Theme.m3Primary : Theme.chip
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.chipHover
        opacity: !root.primary && root.enabled && hover.hovered ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        IconImage {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 15
            source: IconResolver.source(root.icon, "application-x-executable")
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: root.primary
                    ? Theme.m3OnPrimary
                    : Theme.iconTintMuted
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.primary ? Theme.m3OnPrimary : Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }

    HoverHandler {
        id: hover
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

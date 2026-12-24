import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

// Botón en píldora del panel de detalle del menú de apps. La acción principal
// va en el acento; las secundarias descansan sobre el chip de la tarjeta.
Item {
    id: root

    property string label: ""
    property string icon: ""
    property bool primary: false

    signal activated()

    // Tinta resuelta por el perfil para las superficies de acento (sustituye
    // al token fijo Theme.m3OnPrimary: cada perfil decide su contraste).
    readonly property color primaryInk: Theme.surfaceItemColor("primary")

    implicitWidth: contentRow.implicitWidth + 28
    implicitHeight: 34
    opacity: root.enabled ? 1 : 0.45

    StyledSurface {
        anchors.fill: parent
        variant: root.primary ? "primary" : "chip"
        radius: height / 2
        showBorder: false
    }

    StyledSurface {
        anchors.fill: parent
        variant: "focus"
        radius: height / 2
        showBorder: false
        opacity: !root.primary && root.enabled && hover.hovered ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutQuart }
        }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Item {
            id: iconSlot
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15

            LineIcon {
                id: lineIcon
                anchors.centerIn: parent
                name: root.icon
                size: 15
                color: root.primary
                    ? root.primaryInk
                    : Theme.iconTintMuted
            }

            IconImage {
                anchors.centerIn: parent
                visible: !lineIcon.available
                implicitSize: 15
                source: IconResolver.source(root.icon, "application-x-executable")
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: root.primary
                        ? root.primaryInk
                        : Theme.iconTintMuted
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.primary ? root.primaryInk : Theme.text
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

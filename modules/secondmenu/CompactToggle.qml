import QtQuick
import "../../theme"
import "../../components"

/*
  Interruptor compacto para las acciones de Configs.

  ToggleRow sigue siendo el control de listas largas. Esta versión compacta
  reproduce las cápsulas de la propuesta para agrupar los ajustes de barra y
  dock sin llenar la tarjeta de texto auxiliar.
*/

Rectangle {
    id: root

    property string label: ""
    property string description: ""
    property bool value: false
    property bool available: true
    // Sin cápsula propia: fila limpia dentro de una tarjeta (Shell).
    property bool plain: false

    signal toggled()

    implicitHeight: root.plain ? 30 : 28
    height: implicitHeight
    radius: ShellLayout.retroRadius(12)
    color: "transparent"
    opacity: root.available ? 1 : 0.55

    GlassCard {
        anchors.fill: parent
        visible: !root.plain
        radius: root.radius
        fill: Theme.chip
        bevel: 4
    }

    Column {
        anchors {
            left: parent.left
            right: track.left
            verticalCenter: parent.verticalCenter
            leftMargin: 8
            rightMargin: 6
        }
        spacing: 0

        Text {
            width: parent.width
            text: root.label
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: root.plain ? 13 : 10
            font.weight: root.plain ? Font.Normal : Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: root.description !== ""
            text: root.description
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 8
            elide: Text.ElideRight
        }
    }

    Rectangle {
        id: track

        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
            rightMargin: root.plain ? 2 : 6
        }
        width: root.plain ? 32 : 30
        height: 18
        radius: ShellLayout.retroRadius(10)
        color: root.value ? Theme.m3Primary : Theme.chipHover

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            width: 12
            height: 12
            radius: ShellLayout.retroRadius(6)
            y: (parent.height - height) / 2
            x: root.value ? parent.width - width - 3 : 3
            color: root.value ? Theme.m3OnPrimary : Theme.textDim

            Behavior on x {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.available
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}

import QtQuick
import "../../theme"
import "../../components"

/*
  Fila con etiqueta, nota y interruptor para las tarjetas de niri.

  Sustituye a ToggleRow en tarjetas que ya traen su propio fondo: la fila
  usa una superficie interior (`Theme.chipHover`, nunca negro puro) y deja
  sitio a una muestra de color opcional junto al interruptor.
*/
Rectangle {
    id: root

    property string label: ""
    property string note: ""
    property bool value: false
    property bool available: true
    // Si no está vacío, pinta una muestra de color a la izquierda del asa.
    property string swatch: ""
    // Versión compacta para tarjetas que comparten poco alto.
    property bool compact: false

    signal toggled()

    // En compacto, la nota ocupa una segunda línea y pide algo más de alto.
    implicitHeight: root.compact ? (root.note.length > 0 ? 30 : 24) : 46
    height: implicitHeight
    radius: ShellLayout.retroRadius(root.compact ? 8 : 11)
    color: "transparent"

    GlassCard {
        anchors.fill: parent
        radius: root.radius
        fill: Theme.chipHover
        bevel: 4
    }
    opacity: root.available ? 1 : 0.55

    Column {
        anchors {
            left: parent.left
            right: swatchBox.visible ? swatchBox.left : track.left
            verticalCenter: parent.verticalCenter
            leftMargin: root.compact ? 8 : 12
            rightMargin: root.compact ? 5 : 8
        }
        spacing: root.compact ? 0 : 1

        Text {
            width: parent.width
            text: root.label
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: root.compact ? 11 : 13
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: root.note !== ""
            text: root.note
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: root.compact ? 9 : 10
            elide: Text.ElideRight
        }
    }

    Rectangle {
        id: swatchBox

        visible: root.swatch.length > 0
        anchors {
            right: track.left
            rightMargin: root.compact ? 7 : 9
            verticalCenter: parent.verticalCenter
        }
        width: visible ? (root.compact ? 18 : 24) : 0
        height: root.compact ? 18 : 24
        radius: ShellLayout.retroRadius(root.compact ? 5 : 7)
        color: root.swatch.length > 0 ? root.swatch : "transparent"
    }

    Rectangle {
        id: track

        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
            rightMargin: root.compact ? 7 : 11
        }
        width: root.compact ? 34 : 38
        height: root.compact ? 20 : 22
        radius: ShellLayout.retroRadius(height / 2)
        color: root.value ? Theme.m3Primary : Theme.chip

        Behavior on color {
            ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }

        Rectangle {
            width: 14
            height: width
            radius: ShellLayout.retroRadius(width / 2)
            y: (parent.height - height) / 2
            x: root.value
                ? parent.width - width - (root.compact ? 3 : 4)
                : (root.compact ? 3 : 4)
            color: root.value ? Theme.m3OnPrimary : Theme.textDim

            Behavior on x {
                NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
            }
            Behavior on color {
                ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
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

import QtQuick
import "../../theme"
import "../../components"

/*
  Fila con etiqueta, nota e interruptor para las tarjetas de ajustes.

  Sustituye a ToggleRow en tarjetas que ya traen su propio fondo: la fila
  usa la superficie interior del perfil y deja sitio a una muestra de color
  opcional junto al interruptor.
*/
StyledSurface {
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
    radius: root.compact ? 8 : 11
    variant: "internalbg"
    showBorder: false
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
        radius: root.compact ? 5 : 7
        color: root.swatch.length > 0 ? root.swatch : "transparent"
    }

    StyledSurface {
        id: track

        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
            rightMargin: root.compact ? 7 : 11
        }
        width: root.compact ? 34 : 38
        height: root.compact ? 20 : 22
        radius: height / 2
        variant: root.value ? "primary" : "chip"
        showBorder: false

        Rectangle {
            width: 14
            height: width
            radius: width / 2
            y: (parent.height - height) / 2
            x: root.value
                ? parent.width - width - (root.compact ? 3 : 4)
                : (root.compact ? 3 : 4)
            color: root.value
                ? Theme.surfaceItemColor("primary")
                : Theme.textDim

            Behavior on x {
                NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutQuart }
            }
            Behavior on color {
                ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutQuart }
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

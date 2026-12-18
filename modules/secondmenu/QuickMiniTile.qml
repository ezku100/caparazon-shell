import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"

// Tile compacto de Configs rápidas: un rectángulo pequeño con el icono, el
// nombre y el estado. Las que llevan desplegable o slider no caben así y
// siguen siendo rectangulares y anchas.
Rectangle {
    id: root

    property string iconSource: ""
    property string title: ""
    property string stateText: ""
    property bool active: false
    property bool available: true
    // Una cápsula apagada no se pinta de acento, aunque su estado sea activo.
    readonly property bool accented: root.active && root.available

    // Los colores siguen al fondo con animación: sin esto el icono saltaba
    // de golpe mientras el chip se fundía. No son de sólo lectura porque un
    // Behavior asigna el valor que anima.
    property color iconColor: root.accented ? Theme.m3OnPrimary : Theme.iconTint
    property color textColor: root.accented ? Theme.m3OnPrimary : Theme.text
    property color stateColor: root.accented
        ? Qt.alpha(Theme.m3OnPrimary, 0.75)
        : Theme.textDim

    Behavior on iconColor {
        ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
    }

    Behavior on textColor {
        ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
    }

    Behavior on stateColor {
        ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
    }

    signal activated()

    // El ancho y el alto los fija la rejilla del panel: esta última estira
    // las tiles en vertical para llenar la categoría.
    implicitWidth: 128
    implicitHeight: 56
    radius: Theme.radius
    enabled: root.available
    color: root.accented
        ? Theme.m3Primary
        : (hover.hovered ? Theme.chipHover : Theme.chip)
    opacity: root.available ? 1 : 0.5

    Behavior on color {
        ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
    }

    HoverHandler {
        id: hover
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
    }

    // El contenido va en un bloque centrado: la rejilla estira las tiles en
    // alto para llenar la categoría y el icono con sus textos no puede
    // quedar pegado al borde de arriba.
    Column {
        id: content
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: 2

        Item {
            width: parent.width
            height: 18

            IconImage {
                id: icon
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 18
                source: root.iconSource
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: root.iconColor
                }
            }
        }

        Text {
            id: titleText
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 8
            text: root.title
            color: root.textColor
            font.family: Theme.fontUI
            font.pixelSize: 11
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Text {
            visible: root.stateText.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 6
            text: root.stateText
            color: root.stateColor
            font.family: Theme.fontUI
            font.pixelSize: 9
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

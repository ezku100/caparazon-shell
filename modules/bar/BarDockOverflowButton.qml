import QtQuick
import "../../theme"
import "../../components"

// Botón «⋯» de la tira de apps de la Barra dock. Misma celda que un icono
// de app (36×36) para que la tira no cambie de ritmo al plegarse.
Item {
    id: root

    property bool opened: false

    signal activated()

    implicitWidth: 36
    implicitHeight: 36

    GlassCard {
        anchors.centerIn: parent
        width: 32
        height: 32
        radius: ShellLayout.retroRadius(width / 2)
        fill: Theme.chipHover
        active: root.opened
        hovered: hover.hovered
        bevel: 5
    }

    Text {
        anchors.centerIn: parent
        text: "⋯"
        color: hover.hovered || root.opened
            ? Theme.m3OnPrimary
            : Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 18
        font.weight: Font.DemiBold
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton)
                root.activated();
        }
    }
}

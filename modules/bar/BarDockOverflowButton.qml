import QtQuick
import "../../theme"
import "../../components"

// Botón «⋯» de la tira de apps de la Barra dock. Misma celda que un icono
// de app para que la tira no cambie de ritmo al plegarse, con contador de
// apps escondidas y punto si alguna está abierta o enfocada.
Item {
    id: root

    property bool opened: false
    property int cellSize: 36
    property int hiddenCount: 0
    property bool hiddenAlert: false

    signal activated()

    implicitWidth: root.cellSize
    implicitHeight: root.cellSize

    GlassCard {
        anchors.centerIn: parent
        width: root.cellSize - 4
        height: root.cellSize - 4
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

    // Contador de escondidas, en la esquina como el de instancias.
    Rectangle {
        visible: root.hiddenCount > 0
        anchors {
            right: parent.right
            top: parent.top
            rightMargin: -3
            topMargin: 1
        }
        width: Math.max(15, hiddenLabel.implicitWidth + 6)
        height: 15
        radius: ShellLayout.retroRadius(height / 2)
        color: Theme.m3Primary
        border.width: 2
        border.color: Theme.surface

        Text {
            id: hiddenLabel
            anchors.centerIn: parent
            text: root.hiddenCount > 99 ? "99+" : String(root.hiddenCount)
            color: Theme.m3Surface
            font.family: Theme.fontUI
            font.pixelSize: 8
            font.weight: Font.Bold
        }
    }

    // Punto de aviso: hay una app abierta (o la enfocada) entre las
    // escondidas, para que el «⋯» no parezca un cajón muerto.
    Rectangle {
        visible: root.hiddenAlert
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 0
        }
        width: 4
        height: 4
        radius: ShellLayout.retroRadius(width / 2)
        color: Theme.m3Primary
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

import QtQuick
import "../../theme"

// Botón del menú de aplicaciones en el dock (opción de Configs): el mismo
// kanji de la barra, en el sitio de una app.
Item {
    id: root

    signal activated()

    implicitWidth: 44
    implicitHeight: 44

    // Neko (猫) en el color de énfasis. No depende del tema de iconos: uno que
    // no traiga el del lanzador dejaría el genérico.
    Text {
        anchors.centerIn: parent
        text: "猫"
        color: Theme.m3Primary
        font.family: Theme.fontJP
        font.pixelSize: 22
        font.weight: Font.DemiBold
        scale: hover.hovered ? 1.07 : 1.0

        Behavior on scale {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

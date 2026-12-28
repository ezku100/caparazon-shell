import QtQuick
import "../../theme"
import "../../components"

// Panel flotante pegado a su disparador (el Item que lo contiene). Con
// `above` se abre hacia arriba, para los disparadores del borde de abajo.
Rectangle {
    id: menu

    property bool open: false
    property bool above: false
    // Mismo tono que las tiles; el borde lo separa al flotar encima.
    property color fill: Theme.chip
    default property alias content: holder.data

    z: 30
    visible: opacity > 0
    opacity: menu.open ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
    }

    // Asoma desde el borde de su disparador con un leve escalado, para
    // que no aparezca de golpe sobre las tiles.
    scale: menu.open ? 1.0 : 0.96
    transformOrigin: menu.above ? Item.Bottom : Item.Top
    Behavior on scale {
        NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
    }
    transform: Translate {
        y: menu.open ? 0 : (menu.above ? 5 : -5)
        Behavior on y {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }
    }

    y: menu.above ? -menu.height - 6 : parent.height + 6
    height: holder.childrenRect.height + 16
    radius: ShellLayout.retroRadius(Theme.radius + 4)
    color: "transparent"

    GlassCard {
        anchors.fill: parent
        radius: menu.radius
        fill: menu.fill
    }

    Rectangle {
        anchors.fill: parent
        radius: menu.radius
        color: "transparent"
        border.width: 1
        border.color: Theme.m3Outline
    }

    // Se traga los clics para que no lleguen a lo que hay debajo.
    MouseArea {
        anchors.fill: parent
    }

    Item {
        id: holder
        x: 8
        y: 8
        width: menu.width - 16
    }
}

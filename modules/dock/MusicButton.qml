import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

// Botón compacto para los controles del widget de música.
// No usa fondo permanente: solo ilumina el chip al pasar el cursor.
Item {
    id: root

    property string icon: ""
    property bool available: true

    signal activated()

    implicitWidth: 22
    implicitHeight: 24

    GlassCard {
        anchors.fill: parent
        radius: ShellLayout.retroRadius(7)
        fill: Theme.chipHover
        hovered: hover.hovered && root.available
        opacity: hover.hovered && root.available ? 1 : 0
        visible: opacity > 0
        bevel: 4

        Behavior on opacity {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: 14
        source: IconResolver.source(root.icon, "media-playback-start-symbolic")

        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: ShellLayout.dockIconTint ? 1.0 : 0.0
            colorizationColor: root.available
                ? (hover.hovered ? Theme.iconTintHover : Theme.iconTintMuted)
                : Theme.iconTintMuted
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.available
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.activated()
    }

    HoverHandler {
        id: hover
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    opacity: root.available ? 1.0 : 0.4
}

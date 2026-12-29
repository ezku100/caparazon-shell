import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../theme"
import "../../components"
import "../icons"

// Botón compacto para los controles del widget de música.
// No usa fondo permanente: solo ilumina el chip al pasar el cursor.
Item {
    id: root

    property string icon: ""
    property bool available: true
    // Anterior/Siguiente se dibujan a mano: un triangulito con su rayita.
    // El tema de iconos dibuja el salto con doble triangulito y eso es
    // avance rápido, no cambio de pista.
    readonly property bool isSkip: root.icon.indexOf("media-skip-") === 0
    readonly property bool skipForward:
        root.icon.indexOf("media-skip-forward") === 0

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

    Shape {
        anchors.centerIn: parent
        width: 14
        height: 14
        visible: root.isSkip
        antialiasing: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: hover.hovered && root.available
                ? Theme.iconTintHover : Theme.iconTintMuted
            strokeColor: "transparent"

            // Triangulito.
            PathMove {
                x: root.skipForward ? 1.5 : 12.5
                y: 2
            }
            PathLine {
                x: root.skipForward ? 8.5 : 5.5
                y: 7
            }
            PathLine {
                x: root.skipForward ? 1.5 : 12.5
                y: 12
            }
            PathLine {
                x: root.skipForward ? 1.5 : 12.5
                y: 2
            }
            // Rayita.
            PathMove {
                x: root.skipForward ? 10.5 : 1
                y: 2
            }
            PathLine {
                x: root.skipForward ? 13 : 3.5
                y: 2
            }
            PathLine {
                x: root.skipForward ? 13 : 3.5
                y: 12
            }
            PathLine {
                x: root.skipForward ? 10.5 : 1
                y: 12
            }
            PathLine {
                x: root.skipForward ? 10.5 : 1
                y: 2
            }
        }
    }

    IconImage {
        anchors.centerIn: parent
        visible: !root.isSkip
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

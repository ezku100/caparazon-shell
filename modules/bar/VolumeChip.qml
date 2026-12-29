import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../icons"
import "../icons/BarIcons.js" as BarIcons
import "../../components"
import "../../theme"

// Chip de audio reutilizable para altavoz y micrófono.
// Clic = mute, rueda = volumen. El medidor rodea el icono sin moverlo.
HoverChip {
    id: root

    property var audioNode: null
    property bool microphone: false

    property real level: audioNode && audioNode.audio ? audioNode.audio.volume : 0
    signal activated()

    property bool muted: audioNode && audioNode.audio ? audioNode.audio.muted : false

    readonly property bool overdriven: !root.muted && root.level > 1.0001
    readonly property real meterValue: root.muted
        ? 0
        : Math.max(0, Math.min(1, root.level))
    // La segunda vuelta cubre el rango 100–150 %.
    readonly property real overdriveValue: root.overdriven
        ? Math.max(0, Math.min(1, (root.level - 1) / 0.5))
        : 0
    readonly property color overdriveColor: Qt.darker(Theme.m3Primary, 1.6)

    // El icono sale del tema activo; los umbrales viven en BarIcons.js.
    readonly property string iconSource: IconResolver.firstOf(
        BarIcons.volumeNames(root.muted, root.level, root.microphone))

    // El chip conserva su tamaño (28×26) para no desplazar nada.
    radius: ShellLayout.retroRadius(13)
    color: "transparent"

    // El hover del chip base se sustituye por una pieza de cristal.
    GlassCard {
        anchors.fill: parent
        radius: root.radius
        fill: Theme.chipHover
        hovered: root.hovered
        opacity: root.hovered ? 1 : 0
        visible: opacity > 0
        bevel: 5

        Behavior on opacity {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    PwObjectTracker {
        objects: root.audioNode ? [root.audioNode] : []
    }

    Item {
        anchors.centerIn: parent
        width: 26
        height: 26

        Shape {
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 2
                strokeColor: Theme.hairline
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: 13
                    centerY: 13
                    radiusX: 12
                    radiusY: 12
                    startAngle: -90
                    sweepAngle: 360
                }
            }

            ShapePath {
                strokeWidth: 2
                strokeColor: Theme.m3Primary
                fillColor: "transparent"
                capStyle: root.meterValue > 0
                    ? ShapePath.RoundCap
                    : ShapePath.FlatCap

                PathAngleArc {
                    centerX: 13
                    centerY: 13
                    radiusX: 12
                    radiusY: 12
                    startAngle: -90
                    sweepAngle: 360 * root.meterValue
                }
            }

            // Segunda vuelta, más oscura, para el exceso sobre 100 %.
            ShapePath {
                strokeWidth: 2
                strokeColor: root.overdriveColor
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: 13
                    centerY: 13
                    radiusX: 12
                    radiusY: 12
                    startAngle: -90
                    sweepAngle: 360 * root.overdriveValue
                }
            }
        }
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: 15
        source: root.iconSource
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
            colorizationColor: root.muted ? Theme.iconTintMuted : Theme.iconTint
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        // Clic: categoría Audio. Clic derecho: silencio.
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                if (root.audioNode && root.audioNode.audio)
                    root.audioNode.audio.muted = !root.audioNode.audio.muted;
            } else {
                root.activated();
            }
        }

        onWheel: function (wheel) {
            if (!root.audioNode || !root.audioNode.audio)
                return;
            const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            root.audioNode.audio.volume =
                Math.max(0, Math.min(1.5, root.audioNode.audio.volume + step));
        }
    }
}

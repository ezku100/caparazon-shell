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

    // Pulsación larga (táctil): abre Configs rápidas para mover el volumen
    // con el deslizador, ya que en táctil no hay rueda del ratón.
    signal settingsRequested()

    property real level: audioNode && audioNode.audio ? audioNode.audio.volume : 0
    property bool muted: audioNode && audioNode.audio ? audioNode.audio.muted : false

    readonly property bool overdriven: !root.muted && root.level > 1.0001
    readonly property real meterValue: root.muted
        ? 0
        : Math.max(0, Math.min(1, root.level))
    // La segunda vuelta cubre el rango 100–150 %.
    readonly property real overdriveValue: root.overdriven
        ? Math.max(0, Math.min(1, (root.level - 1) / 0.5))
        : 0
    // Derivado del acento del tema activo: no es un color fijo y reacciona
    // al cambiar de paleta o perfil.
    readonly property color overdriveColor: Qt.darker(Theme.m3Primary, 1.6)

    // El icono lineal es el preferido; la cadena de tema de BarIcons.js queda
    // como respaldo. Los umbrales viven en BarIcons.js.
    readonly property string lineIconName: BarIcons.volumeLineName(
        root.muted, root.level, root.microphone)
    readonly property string iconSource: IconResolver.firstOf(
        BarIcons.volumeNames(root.muted, root.level, root.microphone))

    // El chip conserva su tamaño (28×26) para no desplazar nada. El fondo
    // activo/hover sale de las superficies de control del perfil.
    radius: 13
    color: "transparent"

    PwObjectTracker {
        objects: root.audioNode ? [root.audioNode] : []
    }

    StyledSurface {
        anchors.fill: parent
        variant: input.containsMouse ? "focus" : "chip"
        radius: root.radius
        showBorder: false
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

    LineIcon {
        id: lineIcon
        anchors.centerIn: parent
        name: root.lineIconName
        size: 15
        color: root.muted ? Theme.iconTintMuted : Theme.iconTint
    }

    // Respaldo temático si algún día falta el SVG lineal.
    IconImage {
        anchors.centerIn: parent
        implicitSize: 15
        source: root.iconSource
        visible: !lineIcon.available
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.muted ? Theme.iconTintMuted : Theme.iconTint
        }
    }

    MouseArea {
        id: input
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property bool longPressHandled: false

        onPressed: input.longPressHandled = false

        onPressAndHold: {
            input.longPressHandled = true;
            root.settingsRequested();
        }

        onClicked: {
            if (input.longPressHandled) {
                input.longPressHandled = false;
                return;
            }
            if (root.audioNode && root.audioNode.audio)
                root.audioNode.audio.muted = !root.audioNode.audio.muted;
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

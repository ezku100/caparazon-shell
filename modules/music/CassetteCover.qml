import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "../../theme"

// Cassette para el modo compacto del panel de música.
//
// La geometría vive en un lienzo de diseño de 320x202: todas las medidas
// están escritas en esa escala y `u` las lleva al tamaño real. Así el
// componente se escala sin deformar el dibujo.
//
// - La carátula va en la etiqueta superior.
// - Todo se colorea con el color dominante de la carátula.
// - Los carretes giran mientras `playing` es true y la cinta pasa según
//   `progress`. Es la única animación: el cuerpo es estático.
// - Click: pausa/reproduce. Wheel: cambia de reproductor.
//
// Uso:
//   CassetteCover {
//       width: 510
//       artUrl: player.trackArtUrl
//       playing: player.isPlaying
//       progress: player.length > 0 ? player.position / player.length : 0
//       title: player.trackTitle
//       artist: player.trackArtist
//       fallbackColor: Theme.m3Primary
//       onTogglePlayback: root.player.togglePlaying()
//       onCyclePlayer: root.cyclePlayer(delta)
//   }
Item {
    id: root

    property url artUrl: ""
    property bool playing: false
    property real progress: 0          // 0..1
    property string title: ""
    property string artist: ""
    property color fallbackColor: Theme.m3Primary

    // Señales: el panel padre es quien conoce el reproductor.
    signal togglePlayback()
    signal cyclePlayer(int delta)

    // Lienzo de diseño: 320x202. `u` lleva esas medidas al ancho real.
    readonly property real u: width / 320

    implicitWidth: 320
    implicitHeight: width * 202 / 320

    // Color de la carátula (con transición suave al cambiar de canción)
    property color _target: fallbackColor
    property color accent: _target
    Behavior on accent { ColorAnimation { duration: 600 } }

    readonly property real _h: Math.max(0, accent.hslHue)
    readonly property color cLight: Qt.hsla(_h, 0.60, 0.84, 1)
    readonly property color cDark: Qt.hsla(_h, 0.55, 0.30, 1)
    readonly property color cDeep: Qt.hsla(_h, 0.50, 0.16, 1)
    // Cinta y borde salen del tema activo para no quedar fijos al cambiar
    // de paleta o perfil.
    readonly property color tapeColor: Theme.m3SurfaceContainerLowest
    readonly property color edgeColor: Qt.alpha(Theme.m3OnSurface, 0.18)

    // Ángulo compartido por los dos carretes; se detiene donde está al pausar
    property real spin: 0
    NumberAnimation on spin {
        from: 0
        to: 360
        duration: 2600
        loops: Animation.Infinite
        running: true
        paused: !root.playing
    }

    // Saca el color dominante de la carátula (promedio ponderado por saturación)
    Canvas {
        id: sampler
        width: 16
        height: 16
        visible: false

        // URL de la que se sacó el último color.
        property url sampledSrc: ""
        // Intentos de carga de la imagen actual.
        property int attempts: 0

        property url src: root.artUrl

        // Si no hay carátula (o falló), el color de reserva sigue al tema
        // aunque cambie la paleta o el perfil en caliente.
        Connections {
            target: root
            function onFallbackColorChanged() {
                if (root.artUrl.toString() === ""
                        || !sampler.isImageLoaded(root.artUrl))
                    root._target = root.fallbackColor;
            }
        }

        onSrcChanged: {
            sampledSrc = "";
            attempts = 0;
            if (src.toString() !== "") {
                loadImage(src);
                poll.start();
            } else {
                root._target = root.fallbackColor;
            }
        }

        Component.onCompleted: {
            if (src.toString() !== "") {
                loadImage(src);
                poll.start();
            } else {
                root._target = root.fallbackColor;
            }
        }

        onImageLoaded: requestPaint()

        onPaint: {
            if (src.toString() === "" || !isImageLoaded(src))
                return;
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.drawImage(src, 0, 0, width, height)
            var d
            try {
                d = ctx.getImageData(0, 0, width, height).data
            } catch (e) {
                // Carátulas remotas (YouTube) pueden contaminar el canvas y
                // hacer que getImageData lance SecurityError.
                root._target = root.fallbackColor
                return
            }
            var r = 0, g = 0, b = 0, wt = 0
            for (var i = 0; i < d.length; i += 4) {
                var mx = Math.max(d[i], d[i + 1], d[i + 2])
                var mn = Math.min(d[i], d[i + 1], d[i + 2])
                var w = 0.05 + (mx - mn) / 255
                r += d[i] * w
                g += d[i + 1] * w
                b += d[i + 2] * w
                wt += w
            }
            if (wt <= 0) {
                root._target = root.fallbackColor
                return
            }
            var c = Qt.rgba(r / wt / 255, g / wt / 255, b / wt / 255, 1)
            sampler.sampledSrc = sampler.src
            root._target = Qt.hsla(Math.max(0, c.hslHue),
                                   Math.min(0.75, Math.max(0.35, c.hslSaturation)),
                                   0.46, 1)
        }

        // La carga de una imagen es asíncrona: el pintado puede llegar antes
        // que la imagen y quedarse sin hacer nada. Este vigilante insiste
        // hasta que el color en pantalla sea el de la carátula actual.
        Timer {
            id: poll
            interval: 200
            repeat: true
            onTriggered: {
                if (sampler.src.toString() === "")
                    return;
                if (sampler.sampledSrc.toString() === sampler.src.toString())
                    return;
                if (sampler.isImageLoaded(sampler.src)) {
                    sampler.requestPaint();
                } else {
                    sampler.attempts += 1;
                    if (sampler.attempts > 50) {
                        root._target = root.fallbackColor;
                        return;
                    }
                    sampler.loadImage(sampler.src);
                }
            }
        }
    }

    // Carrete: cinta enrollada (no gira) + buje con dientes (gira)
    component Reel: Item {
        id: reel
        property real tapeRadius: 14

        Rectangle {
            anchors.centerIn: parent
            width: reel.tapeRadius * 2 * root.u
            height: width
            radius: width / 2
            color: root.tapeColor
        }

        Item {
            id: hub
            anchors.centerIn: parent
            width: 22 * root.u
            height: width
            rotation: root.spin

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: root.cLight
            }

            Repeater {
                model: 6
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 60

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 1.5 * root.u
                        width: 2.4 * root.u
                        height: 5 * root.u
                        color: root.cDeep
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 7 * root.u
                height: width
                radius: width / 2
                color: root.cDeep
            }
        }
    }

    // Cuerpo del cassette: estático (sólo giran los carretes).
    Rectangle {
        id: body
        anchors.fill: parent
        radius: 14 * root.u
        color: root.accent
        border.width: 1
        border.color: root.edgeColor

        // Click en cualquier parte del cuerpo: pausa o reanuda.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: root.togglePlayback()
        }

        // Wheel sobre el cassette: cambia de reproductor. Se acumula el
        // desplazamiento como en el vinilo, para no saltar varios de golpe.
        property real wheelAccum: 0

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
                if (body.wheelAccum * event.angleDelta.y < 0)
                    body.wheelAccum = 0;
                body.wheelAccum += event.angleDelta.y;
                if (Math.abs(body.wheelAccum) >= 120) {
                    root.cyclePlayer(body.wheelAccum > 0 ? -1 : 1);
                    body.wheelAccum = 0;
                }
            }
        }

        // Etiqueta con la carátula
        ClippingRectangle {
            x: 19 * root.u
            y: 14 * root.u
            width: 282 * root.u
            height: 105 * root.u
            radius: 9 * root.u
            color: root.cLight

            Rectangle {
                width: parent.width
                height: 81 * root.u
                color: root.cDeep
                visible: art.status !== Image.Ready
            }

            Image {
                id: art
                width: parent.width
                height: 81 * root.u
                source: root.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                sourceSize.width: width * 2
                sourceSize.height: height * 2
            }

            Text {
                x: 10 * root.u
                y: 81 * root.u
                width: parent.width - 20 * root.u
                height: 24 * root.u
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: root.artist !== "" ? root.title + "  ·  " + root.artist : root.title
                color: root.cDeep
                font.pixelSize: Math.max(9, 11 * root.u)
                font.weight: Font.DemiBold
                visible: text !== ""
            }
        }

        // Ventana de la cinta
        ClippingRectangle {
            id: win
            x: 64 * root.u
            y: 126 * root.u
            width: 192 * root.u
            height: 44 * root.u
            radius: height / 2
            color: root.cDeep

            Reel {
                x: 40 * root.u
                y: 22 * root.u
                tapeRadius: 12 + 8 * (1 - Math.min(1, Math.max(0, root.progress)))
            }
            Reel {
                x: 152 * root.u
                y: 22 * root.u
                tapeRadius: 12 + 8 * Math.min(1, Math.max(0, root.progress))
            }
        }

        // Base trapezoidal con la cinta pasando por el cabezal
        Shape {
            anchors.fill: parent
            layer.enabled: true
            layer.samples: 4

            ShapePath {
                fillColor: root.cDark
                strokeColor: "transparent"
                startX: 58 * root.u
                startY: 176 * root.u
                PathLine { x: 262 * root.u; y: 176 * root.u }
                PathLine { x: 244 * root.u; y: 202 * root.u }
                PathLine { x: 76 * root.u; y: 202 * root.u }
                PathLine { x: 58 * root.u; y: 176 * root.u }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: root.tapeColor
                strokeWidth: 2 * root.u
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: 95 * root.u
                startY: 168 * root.u
                PathLine { x: 120 * root.u; y: 190 * root.u }
                PathLine { x: 200 * root.u; y: 190 * root.u }
                PathLine { x: 225 * root.u; y: 168 * root.u }
            }
        }

        // Agujeros de la base
        Repeater {
            model: [118, 202]
            delegate: Rectangle {
                required property int modelData
                x: (modelData - 4) * root.u
                y: 190 * root.u
                width: 8 * root.u
                height: width
                radius: width / 2
                color: root.cDeep
            }
        }

        // Tornillos de las esquinas
        Repeater {
            model: [[11, 11], [309, 11], [11, 191], [309, 191]]
            delegate: Rectangle {
                required property var modelData
                x: (modelData[0] - 4) * root.u
                y: (modelData[1] - 4) * root.u
                width: 8 * root.u
                height: width
                radius: width / 2
                color: root.cDark
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../theme"

/*
  Vinilo del panel de música.

  El disco se dibuja una sola vez en un lienzo y luego gira como textura.
  La etiqueta es la carátula recortada en círculo.

  El disco acompaña al álbum: se estira con él al cambiar de modo (con
  letra o sin ella).

  Uso:
    VinylDisc {
        coverSize: 300
        out: root.playing ? 1 : 0
        artUrl: player.trackArtUrl
        playing: root.playing
    }
*/

Item {
    id: disc

    // Lado del álbum al que pertenece este disco.
    property real coverSize: 100
    // 0 = escondido detrás del álbum, 1 = salido por la derecha.
    property real out: 0
    property string artUrl: ""
    property bool playing: false

    signal failed(string url)

    // Colores del disco: salen del tema activo y se repintan en caliente.
    readonly property color discColor: Theme.m3SurfaceContainerLowest
    readonly property color rimColor: Theme.m3OutlineVariant
    readonly property color sheenColor: Theme.m3OnSurface

    Behavior on out {
        NumberAnimation { duration: 480; easing.type: Easing.OutQuart }
    }

    width: coverSize * 0.92
    height: width

    // El disco se coloca respecto al álbum: detrás y centrado al pausar,
    // asomando por la derecha al reproducir.
    readonly property real restingX: (coverSize - width) / 2
    readonly property real playingX: coverSize * 0.98 - width / 2
    x: restingX + out * (playingX - restingX)
    y: (coverSize - height) / 2

    // Cuerpo del disco: se pinta una sola vez y gira como textura.
    // El brillo cónico (dos destellos) es asimétrico a propósito:
    // así el giro se nota aunque el centro quede tapado por el álbum.
    Canvas {
        id: vinylBody
        anchors.fill: parent
        onWidthChanged: requestPaint()

        // El Canvas no reacciona solo a los bindings: se repinta cuando
        // cambia cualquier token de color del disco.
        Connections {
            target: disc
            function onDiscColorChanged() { vinylBody.requestPaint() }
            function onRimColorChanged() { vinylBody.requestPaint() }
            function onSheenColorChanged() { vinylBody.requestPaint() }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, c = w / 2, r = c - 1;
            const full = 2 * Math.PI;

            ctx.fillStyle = disc.discColor;
            ctx.beginPath();
            ctx.arc(c, c, r, 0, full);
            ctx.fill();

            const g = ctx.createConicalGradient(c, c, 0);
            g.addColorStop(0.00, Qt.alpha(disc.sheenColor, 0));
            g.addColorStop(0.05, Qt.alpha(disc.sheenColor, 0.22));
            g.addColorStop(0.13, Qt.alpha(disc.sheenColor, 0));
            g.addColorStop(0.50, Qt.alpha(disc.sheenColor, 0));
            g.addColorStop(0.55, Qt.alpha(disc.sheenColor, 0.15));
            g.addColorStop(0.63, Qt.alpha(disc.sheenColor, 0));
            g.addColorStop(1.00, Qt.alpha(disc.sheenColor, 0));
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(c, c, r, 0, full);
            ctx.fill();

            // Surcos
            ctx.lineWidth = 1;
            ctx.strokeStyle = Qt.alpha(disc.sheenColor, 0.08);
            for (let k = 0; k < 6; ++k) {
                ctx.beginPath();
                ctx.arc(c, c, r * (0.94 - k * 0.075), 0, full);
                ctx.stroke();
            }

            ctx.strokeStyle = disc.rimColor;
            ctx.beginPath();
            ctx.arc(c, c, r, 0, full);
            ctx.stroke();
        }
    }

    // Etiqueta: la carátula recortada en círculo (gira con el disco)
    ClippingRectangle {
        id: vinylLabel
        anchors.centerIn: parent
        width: disc.width * 0.46
        height: width
        radius: width / 2
        color: Theme.m3Primary

        CrossfadeImage {
            anchors.fill: parent
            source: disc.artUrl
            // Tamaño fijo: el decode no puede depender de un tamaño que se
            // anima, o la imagen se vuelve a decodificar y parpadea.
            decodeSize: 128
            onFailed: url => disc.failed(url)
        }
    }

    // Anillo oscuro alrededor de la etiqueta y agujero central
    Rectangle {
        anchors.centerIn: parent
        width: vinylLabel.width + 4
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: disc.discColor
    }

    Rectangle {
        anchors.centerIn: parent
        width: 8
        height: 8
        radius: 4
        color: Theme.surface
        border.width: 1
        border.color: disc.discColor
    }

    // Giro continuo; se detiene sin saltos al pausar
    FrameAnimation {
        running: disc.playing
        onTriggered: disc.rotation = (disc.rotation + frameTime * 36) % 360
    }
}

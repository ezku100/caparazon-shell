import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Segmentos — Núcleo troceado en segmentos horizontales.

  Toma la base de Núcleo: columnas que nacen del borde inferior, crecen
  con `sideHeight` a partir de los niveles ya suavizados por LevelsSource
  (mismo ataque/caída que Núcleo), color de primario a terciario a lo
  ancho, grosor y redondeo configurables. Cada columna sigue siendo una
  barra continua que sólo sube y baja; unos huecos horizontales la parten
  en ocho segmentos y el segmento superior se recorta a la altura real.
  Sin peak hold, sin segmentos fantasma, sin degradado por fila ni glow.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Grosor de cada columna (fracción del paso), redondeo (0 = recto,
    // 1 = cápsula) y número de columnas (8..128).
    property real thickness: 0.70
    property real rounding: 1.0
    property int columns: 64

    readonly property int columnCount: Math.max(8,
        Math.min(128, Math.round(root.columns)))

    LevelsSource {
        id: feed
        active: root.active
        playing: root.playing
        bars: root.columnCount
    }

    Canvas {
        id: canvas

        anchors.fill: parent
        renderStrategy: Canvas.Threaded
        renderTarget: Canvas.FramebufferObject

        function rgba(color) {
            return "rgba(" + Math.round(color.r * 255) + ","
                + Math.round(color.g * 255) + "," + Math.round(color.b * 255)
                + ",1)";
        }

        function clamp01(v) {
            return Math.max(0, Math.min(1, v || 0));
        }

        function fillSegment(ctx, x, y, w, h, radius) {
            const r = Math.max(0, Math.min(radius, w / 2, h / 2));
            if (r <= 0.01) {
                ctx.fillRect(x, y, w, h);
                return;
            }
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.lineTo(x + w - r, y);
            ctx.quadraticCurveTo(x + w, y, x + w, y + r);
            ctx.lineTo(x + w, y + h - r);
            ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
            ctx.lineTo(x + r, y + h);
            ctx.quadraticCurveTo(x, y + h, x, y + h - r);
            ctx.lineTo(x, y + r);
            ctx.quadraticCurveTo(x, y, x + r, y);
            ctx.closePath();
            ctx.fill();
        }

        Connections {
            target: feed
            function onLevelsChanged() {
                canvas.requestPaint();
            }
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0)
                return;

            const columns = root.columnCount;
            const rows = 8;
            const levels = feed.levels;

            // Mismo margen superior que Núcleo (14 %) para que las columnas
            // más altas no se corten contra el borde de la franja.
            const maxH = h * 0.86;
            // Cortes finos entre segmentos: la columna debe leerse como una
            // barra partida, no como una rejilla de bloques sueltos.
            const gap = Math.max(1.5, maxH / rows * 0.14);
            const segH = (maxH - gap * (rows - 1)) / rows;
            const colW = w / columns;
            const segW = Math.max(2, Math.min(colW,
                colW * Math.max(0.1, Math.min(1, root.thickness))));
            const xPad = (colW - segW) / 2;
            const round = Math.max(0, Math.min(1, root.rounding));

            for (let i = 0; i < columns; ++i) {
                const level = canvas.clamp01(levels[i]);
                if (level <= 0.01)
                    continue;

                // Altura continua igual que Núcleo: la barra sube y baja
                // sin cuantizarse a filas. Los huecos sólo la cortan.
                const barH = Math.max(segW * 0.5,
                    SpectrumMath.sideHeight(level) * maxH);
                const barTop = h - barH;
                const x = i * colW + xPad;
                // Un solo color por columna, como el degradado horizontal
                // de Núcleo; los segmentos no cambian de tono por fila.
                ctx.fillStyle = canvas.rgba(SpectrumMath.mixColor(
                    Theme.m3Primary, Theme.m3Tertiary, i, columns));

                for (let s = 0; s < rows; ++s) {
                    // Fila s desde abajo: la primera nace pegada al borde
                    // inferior (como Núcleo) y los cortes van entre filas.
                    const rowBottom = h - s * (segH + gap);
                    const rowTop = rowBottom - segH;
                    if (rowBottom <= barTop)
                        break;
                    const y = Math.max(rowTop, barTop);
                    const segmentHeight = rowBottom - y;
                    if (segmentHeight <= 0.05)
                        continue;
                    const radius = round * Math.min(segW, segH) * 0.5;
                    canvas.fillSegment(ctx, x, y, segW, segmentHeight,
                        radius);
                }
            }
        }
    }
}

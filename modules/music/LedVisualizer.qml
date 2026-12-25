import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  LED — ecualizador de segmentos retro, como un Hi-Fi de los 80.

  Columnas de segmentos que se encienden de abajo arriba según el nivel
  de cada banda; el color sube de primario a terciario hacia arriba y
  queda un segmento de pico (peak hold) que decae despacio. Los segmentos
  apagados se pintan al 6 % para que la rejilla se intuya en silencio.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false

    LevelsSource {
        id: feed
        active: root.active
        playing: root.playing
        bars: 64
    }

    Canvas {
        id: canvas

        anchors.fill: parent
        renderStrategy: Canvas.Threaded
        renderTarget: Canvas.FramebufferObject

        // Pico por columna (peak hold con caída lenta) y nivel suavizado
        // por columna para que no salte a trompicones.
        property var peaks: []
        property var smoothLevels: []
        property real lastTick: 0

        function mix(a, b, t) {
            return {
                r: a.r + (b.r - a.r) * t,
                g: a.g + (b.g - a.g) * t,
                b: a.b + (b.b - a.b) * t
            };
        }

        function rgba(color, alpha) {
            return "rgba(" + Math.round(color.r * 255) + ","
                + Math.round(color.g * 255) + "," + Math.round(color.b * 255)
                + "," + Math.max(0, Math.min(1, alpha)).toFixed(3) + ")";
        }

        function clamp01(v) {
            return Math.max(0, Math.min(1, v || 0));
        }

        Connections {
            target: feed
            function onLevelsChanged() {
                canvas.tick();
            }
        }

        function tick() {
            const now = Date.now() / 1000;
            const dt = canvas.lastTick > 0
                ? Math.min(0.1, Math.max(0.008, now - canvas.lastTick))
                : 0.033;
            canvas.lastTick = now;

            const columns = canvas.columnCount();
            const levels = SpectrumMath.resampleLevels(feed.levels, columns);
            const peaks = canvas.peaks.length === columns
                ? canvas.peaks.slice()
                : new Array(columns).fill(0);
            const smooth = canvas.smoothLevels.length === columns
                ? canvas.smoothLevels.slice()
                : new Array(columns).fill(0);
            for (let i = 0; i < columns; ++i) {
                const level = canvas.clamp01(levels[i]);
                smooth[i] += (level - smooth[i]) * 0.42;
                peaks[i] = Math.max(smooth[i], peaks[i] - dt * 0.42);
            }
            canvas.peaks = peaks;
            canvas.smoothLevels = smooth;
            canvas.requestPaint();
        }

        function columnCount() {
            const w = Math.max(1, width);
            return Math.max(24, Math.min(56, Math.round(w / 14)));
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0)
                return;

            const columns = canvas.columnCount();
            const rows = 8;
            const levels = canvas.smoothLevels.length === columns
                ? canvas.smoothLevels
                : SpectrumMath.resampleLevels(feed.levels, columns);
            const peaks = canvas.peaks.length === columns
                ? canvas.peaks
                : new Array(columns).fill(0);

            const usableH = h * 0.92;
            const segH = usableH / rows;
            const gap = Math.max(2, segH * 0.24);
            const colW = w / columns;
            const segW = Math.max(3, colW * 0.72);
            const xPad = (colW - segW) / 2;

            for (let i = 0; i < columns; ++i) {
                const level = canvas.clamp01(levels[i]);
                const lit = level * rows;
                const x = i * colW + xPad;

                for (let s = 0; s < rows; ++s) {
                    const y = h - (s + 1) * segH + gap / 2;
                    const segHReal = segH - gap;
                    const on = lit - s;

                    if (on >= 1) {
                        const color = canvas.mix(Theme.m3Primary, Theme.m3Tertiary,
                            rows <= 1 ? 0 : s / (rows - 1));
                        ctx.fillStyle = canvas.rgba(color, 1);
                        ctx.fillRect(x, y, segW, segHReal);
                    } else if (on > 0.25) {
                        const color = canvas.mix(Theme.m3Primary, Theme.m3Tertiary,
                            rows <= 1 ? 0 : s / (rows - 1));
                        ctx.fillStyle = canvas.rgba(color, 0.3 + 0.7 * on);
                        ctx.fillRect(x, y, segW, segHReal);
                    }
                    // Los segmentos apagados no se pintan: la rejilla
                    // fantasma rompía la integración con el wallpaper.
                }

                // Segmento de pico (peak hold), un escalón por encima.
                const peakRow = Math.floor(canvas.clamp01(peaks[i]) * rows - 0.001);
                if (peaks[i] > 0.06 && peakRow >= 0 && peakRow < rows) {
                    const py = h - (peakRow + 1) * segH + gap / 2;
                    ctx.fillStyle = canvas.rgba(canvas.mix(Theme.m3Tertiary,
                        { r: 1, g: 1, b: 1 }, 0.45), 0.95);
                    ctx.fillRect(x, py, segW, Math.max(1.5, segH * 0.18));
                }
            }
        }
    }
}

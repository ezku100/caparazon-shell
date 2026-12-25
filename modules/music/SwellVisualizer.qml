import QtQuick
import "../../theme"

/*
  Oleaje — una ola opaca con degradado, al estilo de la Marea del modo
  superior, pero para el borde inferior del escritorio.

  La cresta es una curva suave (senos desfasados, con tanh para que no
  salgan picos planos) cuya amplitud sigue a los graves y cuya velocidad
  sigue a los agudos, igual que la Marea; el color es el degradado
  horizontal primario → terciario del resto de estilos del fondo. El
  punto más bajo de la ola toca el borde inferior del monitor, de modo
  que la cresta siempre "nace" desde el borde.

  Sin shadowBlur ni gradientes recreados por frame: halo de dos trazos
  y gradientes cacheados por tamaño, porque cada frame cuenta.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Grosor de la ola: fracción máxima del alto que puede alcanzar la
    // cresta con los graves a tope (0.72 = la altura de siempre).
    property real thickness: 0.72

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

        property real phase: 0
        property real bass: 0
        property real treble: 0
        property real lastTick: 0
        // Gradientes cacheados: sólo se rehacen si cambia el tamaño o la
        // paleta activa (si el usuario cambia de estilo de color, Oleaje
        // debe cambiar de colores al momento, no quedarse con los viejos).
        property var fillGradient: null
        property var edgeGradient: null
        property real gradientWidth: -1
        property real gradientHeight: -1
        property string gradientPalette: ""
        readonly property string paletteKey:
            "" + Theme.m3Primary + "|" + Theme.m3Tertiary

        onPaletteKeyChanged: {
            canvas.fillGradient = null;
            canvas.edgeGradient = null;
            canvas.gradientWidth = -1;
            canvas.gradientHeight = -1;
            canvas.requestPaint();
        }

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

        function mixWhite(color, t) {
            return canvas.mix(color, { r: 1, g: 1, b: 1 }, t);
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

            const lv = feed.levels;
            const n = lv.length;

            let bassSum = 0;
            const bassN = Math.max(1, Math.floor(n * 0.22));
            for (let i = 0; i < bassN; ++i)
                bassSum += Number(lv[i]) || 0;
            const bassTarget = Math.min(1, (bassSum / bassN) * 3.2);

            let trebleSum = 0;
            const trebleStart = Math.max(bassN, Math.floor(n * 0.62));
            for (let i = trebleStart; i < n; ++i)
                trebleSum += Number(lv[i]) || 0;
            const trebleTarget = n - trebleStart > 0
                ? Math.min(1, (trebleSum / (n - trebleStart)) * 4.0)
                : 0;

            canvas.bass += (bassTarget - canvas.bass)
                * (bassTarget > canvas.bass ? 0.34 : 0.06);
            canvas.treble += (trebleTarget - canvas.treble)
                * (trebleTarget > canvas.treble ? 0.32 : 0.05);
            canvas.phase += dt * (1.0 + canvas.treble * 2.4);
            canvas.requestPaint();
        }

        // Altura de la cresta en t (0..1 a lo ancho). Los armónicos altos
        // se atenúan mucho para que la curva nunca tenga picos secos; el
        // suavizado final se aplica al muestrear (ver onPaint).
        function crestY(t, span, h) {
            const p = canvas.phase;
            const wave =
                0.36 * Math.sin(2 * Math.PI * 3 * t + p)
                + 0.26 * Math.sin(2 * Math.PI * 5 * t - p * 1.31 + 0.9)
                + 0.14 * Math.sin(2 * Math.PI * 8 * t + p * 0.73 + 1.7)
                + 0.07 * Math.sin(2 * Math.PI * 13 * t - p * 1.9 + 3.4);
            const norm = Math.tanh(wave * 1.15);
            // El punto más bajo de la ola queda justo en el borde inferior.
            return h + 1 - span * (0.5 + 0.5 * norm);
        }

        function gradientFor(ctx, w, h) {
            if (canvas.fillGradient && canvas.gradientWidth === w
                    && canvas.gradientHeight === h
                    && canvas.gradientPalette === canvas.paletteKey)
                return canvas.fillGradient;

            const mid = canvas.mix(Theme.m3Primary, Theme.m3Tertiary, 0.5);
            const fill = ctx.createLinearGradient(0, 0, w, 0);
            fill.addColorStop(0, canvas.rgba(Theme.m3Primary, 1));
            fill.addColorStop(0.55, canvas.rgba(mid, 1));
            fill.addColorStop(1, canvas.rgba(Theme.m3Tertiary, 1));

            const edge = ctx.createLinearGradient(0, 0, w, 0);
            edge.addColorStop(0, canvas.rgba(canvas.mixWhite(Theme.m3Primary, 0.45), 1));
            edge.addColorStop(0.55, canvas.rgba(canvas.mixWhite(mid, 0.35), 1));
            edge.addColorStop(1, canvas.rgba(canvas.mixWhite(Theme.m3Tertiary, 0.45), 1));

            canvas.fillGradient = fill;
            canvas.edgeGradient = edge;
            canvas.gradientWidth = w;
            canvas.gradientHeight = h;
            canvas.gradientPalette = canvas.paletteKey;
            return fill;
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0)
                return;

            const e = canvas.bass;
            // Amplitud total de cresta: 10% del alto en reposo, hasta el
            // grosor elegido con los graves a tope.
            // Tope en 90 % del alto: la cresta nunca toca el borde.
            const maxSpan = Math.max(0.10,
                Math.min(0.90, root.thickness));
            const span = h * (0.10
                + (maxSpan - 0.10) * Math.pow(e, 0.85));

            // Muestreo de la cresta con x en coma flotante y suavizado
            // binomial (0.25 / 0.5 / 0.25, dos pasadas) para que el borde
            // superior quede siempre redondeado y sin picos secos.
            const step = Math.max(6, Math.floor(w / 160));
            const pts = [];
            for (let x = -step; x <= w + step; x += step)
                pts.push({ x: x, y: canvas.crestY(x / w, span, h) });
            for (let pass = 0; pass < 2; ++pass) {
                const src = pts.map(p => p.y);
                for (let i = 1; i < pts.length - 1; ++i)
                    pts[i].y = src[i - 1] * 0.25
                        + src[i] * 0.5
                        + src[i + 1] * 0.25;
            }

            canvas.gradientFor(ctx, w, h);

            // Relleno opaco hasta abajo (mismo degradado que las barras).
            ctx.beginPath();
            ctx.moveTo(-step, h + 2);
            ctx.lineTo(pts[0].x, pts[0].y);
            for (let i = 1; i < pts.length; ++i)
                ctx.lineTo(pts[i].x, pts[i].y);
            ctx.lineTo(w + step, h + 2);
            ctx.closePath();
            ctx.fillStyle = canvas.fillGradient;
            ctx.fill();

            // Halo de la cresta: primero un trazo ancho y tenue…
            ctx.beginPath();
            ctx.moveTo(pts[0].x, pts[0].y);
            for (let i = 1; i < pts.length; ++i)
                ctx.lineTo(pts[i].x, pts[i].y);
            ctx.strokeStyle = canvas.rgba(Theme.m3Primary, 0.28);
            ctx.lineWidth = 7;
            ctx.lineJoin = "round";
            ctx.lineCap = "round";
            ctx.stroke();

            // …y encima el filete nítido (sin shadowBlur alguno).
            ctx.beginPath();
            ctx.moveTo(pts[0].x, pts[0].y);
            for (let i = 1; i < pts.length; ++i)
                ctx.lineTo(pts[i].x, pts[i].y);
            ctx.strokeStyle = canvas.edgeGradient;
            ctx.lineWidth = 2.2;
            ctx.stroke();
        }
    }
}

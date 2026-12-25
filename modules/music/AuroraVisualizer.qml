import QtQuick
import "../../theme"

/*
  Aurora — cintas de luz que ondean sobre el borde inferior.

  Tres "cortinas" de color (primario, terciario y secundario) cuya
  amplitud y velocidad siguen la energía de los graves y los agudos.
  Cada cinta es un polígono suave (senos desfasados) relleno con un
  degradado vertical que se apaga en los bordes; se componen con
  'lighter' para que el solape brille. En silencio se atenúan solas.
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

        property real phase: 0
        property real energy: 0
        property real lastTick: 0

        readonly property var ribbons: [
            { base: 0.30, amp: 1.00, thick: 0.30, offset: 0.0, color: "primary" },
            { base: 0.55, amp: 0.78, thick: 0.24, offset: 2.1, color: "tertiary" },
            { base: 0.76, amp: 1.18, thick: 0.36, offset: 4.2, color: "secondary" }
        ]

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

        function ribbonColor(name) {
            if (name === "tertiary")
                return Theme.m3Tertiary;
            if (name === "secondary")
                return Theme.m3Secondary;
            return Theme.m3Primary;
        }

        function smooth(current, target, up, down) {
            return current + (target - current) * (target > current ? up : down);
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
            let bass = 0;
            let bassN = Math.min(10, n);
            for (let i = 0; i < bassN; ++i)
                bass += Number(lv[i]) || 0;
            bass = bassN > 0 ? bass / bassN : 0;

            let treble = 0;
            let trebleN = 0;
            const from = Math.floor(n * 0.6);
            for (let i = from; i < n; ++i) {
                treble += Number(lv[i]) || 0;
                trebleN += 1;
            }
            treble = trebleN > 0 ? treble / trebleN : 0;

            canvas.energy = canvas.smooth(canvas.energy,
                Math.min(1, Math.pow(bass * 1.6, 0.9)), 0.16, 0.05);
            canvas.phase += dt * (0.45 + treble * 1.7);
            canvas.requestPaint();
        }

        // Altura de la cinta en x ∈ [0, 1] (normalizado).
        function ribbonY(t, ribbon, ampPx) {
            const p = canvas.phase + ribbon.offset;
            const wave = Math.sin(t * Math.PI * 2.6 + p) * 0.62
                + Math.sin(t * Math.PI * 5.4 - p * 0.72 + 1.3) * 0.27
                + Math.sin(t * Math.PI * 9.1 + p * 1.4 + 2.1) * 0.11;
            return ribbon.base * height + wave * ampPx;
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0)
                return;

            const e = canvas.energy;
            // Piso de brillo para que se vea también con música suave.
            const glow = 0.22 + 0.78 * Math.min(1, e * 1.5);

            ctx.globalCompositeOperation = "lighter";

            for (let r = 0; r < canvas.ribbons.length; ++r) {
                const ribbon = canvas.ribbons[r];
                const color = ribbonColor(ribbon.color);
                const rawAmp = h * (0.22 + 0.44 * e) * ribbon.amp;
                const rawHalf = h * ribbon.thick * (0.45 + 0.75 * e);
                const centerY = ribbon.base * h;
                const pad = h * 0.05;
                const reach = rawAmp + rawHalf;
                // Encaja la cinta dentro de la franja con margen arriba y
                // abajo: con energía máxima antes se salía y se cortaba.
                const fit = reach > 0
                    ? Math.min(1, (centerY - pad) / reach,
                        (h - pad - centerY) / reach)
                    : 1;
                const scale = Math.max(0.12, fit);
                const amp = rawAmp * scale;
                const half = rawHalf * scale;
                const top = Math.max(0, centerY - amp - half);
                const bottom = Math.min(h, centerY + amp + half);

                // Polígono superior (hacia delante) e inferior (de vuelta).
                const step = Math.max(4, Math.floor(w / 140));
                ctx.beginPath();
                for (let x = -step; x <= w + step; x += step) {
                    const y = canvas.ribbonY(x / w, ribbon, amp) - half;
                    if (x === -step)
                        ctx.moveTo(x, y);
                    else
                        ctx.lineTo(x, y);
                }
                for (let x = w + step; x >= -step; x -= step)
                    ctx.lineTo(x, canvas.ribbonY(x / w, ribbon, amp) + half);
                ctx.closePath();

                const grad = ctx.createLinearGradient(0, top, 0, bottom);
                const mid = Math.max(0.28, Math.min(0.78, 0.42 + 0.34 * e));
                grad.addColorStop(0, canvas.rgba(color, 0));
                grad.addColorStop(0.32, canvas.rgba(color, mid * 0.55 * glow));
                grad.addColorStop(0.5, canvas.rgba(color, mid * glow));
                grad.addColorStop(0.68, canvas.rgba(color, mid * 0.55 * glow));
                grad.addColorStop(1, canvas.rgba(color, 0));
                ctx.fillStyle = grad;
                ctx.fill();
            }

            ctx.globalCompositeOperation = "source-over";
        }
    }
}

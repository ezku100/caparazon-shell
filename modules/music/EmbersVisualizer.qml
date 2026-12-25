import QtQuick
import "../../theme"

/*
  Brasas — partículas cálidas que ascienden desde el borde inferior.

  La densidad y la velocidad crecen con la energía del espectro: en
  silencio casi no nacen brasas y en los picos salen disparadas. Cada
  brasa oscila lateralmente, parpadea y se apaga antes de salir por
  arriba. Sin imágenes; un máximo de 90 partículas en pantalla.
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

        property var embers: []
        property real energy: 0
        property real spawnAcc: 0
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
            let sum = 0;
            for (let i = 0; i < lv.length; ++i)
                sum += Number(lv[i]) || 0;
            const mean = lv.length > 0 ? sum / lv.length : 0;
            const target = Math.min(1, Math.pow(mean * 2.1, 1.15));
            canvas.energy += (target - canvas.energy)
                * (target > canvas.energy ? 0.35 : 0.07);

            const e = canvas.energy;
            const w = Math.max(1, width);
            const h = Math.max(1, height);

            // Emisión: en silencio ~1 brasa/s; en pico, un chorro.
            canvas.spawnAcc += dt * (7 + 60 * Math.pow(e, 1.25));
            const embers = canvas.embers.slice();
            while (canvas.spawnAcc >= 1 && embers.length < 90) {
                canvas.spawnAcc -= 1;
                embers.push({
                    x: Math.random() * w,
                    y: h + 4 + Math.random() * 10,
                    vy: -(26 + Math.random() * 40 + 68 * e),
                    vx: (Math.random() - 0.5) * 16,
                    size: 1.0 + Math.pow(Math.random(), 1.6) * 3.2,
                    tint: Math.random(),
                    seed: Math.random() * 1000,
                    age: 0,
                    maxAge: 2.4 + Math.random() * 2.6
                });
            }
            if (canvas.spawnAcc > 4)
                canvas.spawnAcc = 4;

            const next = [];
            for (let i = 0; i < embers.length; ++i) {
                const p = embers[i];
                p.age += dt;
                p.vy *= 1 - 0.1 * dt;
                p.x += (p.vx + Math.sin(p.age * 2.3 + p.seed) * 10) * dt;
                p.y += p.vy * dt;
                if (p.y > -12 && p.age < p.maxAge)
                    next.push(p);
            }
            canvas.embers = next;
            canvas.requestPaint();
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);

            const embers = canvas.embers;
            if (embers.length === 0)
                return;

            const hot = { r: 1, g: 0.92, b: 0.78 };
            for (let i = 0; i < embers.length; ++i) {
                const p = embers[i];
                const fadeIn = Math.min(1, p.age / 0.22);
                const fadeOut = Math.min(1, (p.maxAge - p.age) / 0.9);
                const flicker = 0.72 + 0.28 * Math.sin(p.age * 13 + p.seed * 7);
                const a = Math.max(0, Math.min(1, fadeIn * fadeOut)) * flicker;
                if (a <= 0.02)
                    continue;

                // Color: siempre cálido, del terciario (alto índice) al
                // primario, con el corazón casi blanco en los picos.
                const body = canvas.mix(Theme.m3Primary, Theme.m3Tertiary, p.tint);
                const core = canvas.mix(body, hot, 0.45 + 0.4 * (1 - p.tint));

                // Halo.
                ctx.beginPath();
                ctx.fillStyle = canvas.rgba(body, 0.16 * a);
                ctx.arc(p.x, p.y, p.size * 3.4, 0, Math.PI * 2);
                ctx.fill();

                // Cuerpo.
                ctx.beginPath();
                ctx.fillStyle = canvas.rgba(body, 0.85 * a);
                ctx.arc(p.x, p.y, p.size, 0, Math.PI * 2);
                ctx.fill();

                // Corazón caliente.
                ctx.beginPath();
                ctx.fillStyle = canvas.rgba(core, 0.9 * a);
                ctx.arc(p.x, p.y, p.size * 0.5, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }
}

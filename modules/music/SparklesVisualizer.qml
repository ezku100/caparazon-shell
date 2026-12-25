import QtQuick
import "../../theme"

/*
  Destellos — un campo de estrellas que titila sobre el borde inferior.

  Un número fijo de puntos con fase propia; su brillo sube y baja en
  picos agudos (tipo ✦) y el volumen decide cuánto se notan: en
  silencio casi no se ven, en los pasajes fuertes chisporrotean. Deriven
  lentamente hacia arriba y reaparecen por abajo, como motas en el aire.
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

        property var stars: []
        property real energy: 0
        property real lastTick: 0
        property real time: 0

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

        function seedStars() {
            const stars = [];
            for (let i = 0; i < 84; ++i) {
                stars.push({
                    x: Math.random(),
                    y: Math.random(),
                    size: 0.8 + Math.pow(Math.random(), 1.7) * 2.5,
                    phase: Math.random() * Math.PI * 2,
                    speed: 0.5 + Math.random() * 1.5,
                    tint: Math.random(),
                    drift: Math.random() * Math.PI * 2
                });
            }
            canvas.stars = stars;
        }

        function tick() {
            const now = Date.now() / 1000;
            const dt = canvas.lastTick > 0
                ? Math.min(0.1, Math.max(0.008, now - canvas.lastTick))
                : 0.033;
            canvas.lastTick = now;
            canvas.time += dt;

            if (canvas.stars.length === 0)
                canvas.seedStars();

            const lv = feed.levels;
            let sum = 0;
            for (let i = 0; i < lv.length; ++i)
                sum += Number(lv[i]) || 0;
            const mean = lv.length > 0 ? sum / lv.length : 0;
            const target = Math.min(1, Math.pow(mean * 2.6, 1.15));
            canvas.energy += (target - canvas.energy)
                * (target > canvas.energy ? 0.35 : 0.07);

            // Derivan hacia arriba; al salir por arriba reaparecen abajo.
            const rise = (0.010 + 0.030 * canvas.energy) * dt;
            const stars = canvas.stars;
            for (let i = 0; i < stars.length; ++i) {
                stars[i].y -= rise;
                if (stars[i].y < -0.03) {
                    stars[i].y = 1.03;
                    stars[i].x = Math.random();
                }
            }
            canvas.stars = stars;

            canvas.requestPaint();
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0)
                return;

            // Piso de visibilidad para que se vean incluso con música suave.
            const master = 0.3 + 0.7 * canvas.energy;

            const t = canvas.time;
            const white = { r: 1, g: 1, b: 1 };
            for (let i = 0; i < canvas.stars.length; ++i) {
                const s = canvas.stars[i];
                // Pico agudo: la potencia alta concentra el brillo en instantes.
                const tw = Math.pow(0.5 + 0.5 * Math.sin(t * s.speed * 2 + s.phase), 5);
                const a = tw * master;
                if (a <= 0.03)
                    continue;

                const x = (s.x + Math.sin(t * 0.6 + s.drift) * 0.012) * w;
                const y = s.y * h;
                const r = s.size * (0.7 + 0.6 * tw);

                const color = canvas.mix(white,
                    s.tint < 0.5 ? Theme.m3Primary : Theme.m3Tertiary,
                    0.25 + 0.35 * s.tint);

                // Halo.
                ctx.beginPath();
                ctx.fillStyle = canvas.rgba(color, a * 0.32);
                ctx.arc(x, y, r * 3.1, 0, Math.PI * 2);
                ctx.fill();

                // Destello vertical y horizontal (cruz de 4 puntas).
                ctx.strokeStyle = canvas.rgba(color, a * 0.85);
                ctx.lineWidth = Math.max(0.7, r * 0.4);
                const len = r * (2.2 + 3.2 * tw);
                ctx.beginPath();
                ctx.moveTo(x - len, y);
                ctx.lineTo(x + len, y);
                ctx.moveTo(x, y - len);
                ctx.lineTo(x, y + len);
                ctx.stroke();

                // Núcleo.
                ctx.beginPath();
                ctx.fillStyle = canvas.rgba(white, a);
                ctx.arc(x, y, r * 0.75, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }
}

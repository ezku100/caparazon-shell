import QtQuick
import "../../theme"

/*
  Destellos — un campo de estrellas que baila con la música sobre el borde.

  Cada estrella escucha una banda del espectro: su brillo y tamaño suben
  con el nivel de esa banda (ataque rápido, caída suave). Además hay un
  pulso global en los golpes de graves/energía que acelera la subida,
  agranda las estrellas y hace destellar todo el campo a la vez. En
  silencio el campo queda casi apagado; con música se nota el ritmo.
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
        property real bass: 0
        property real beat: 0
        property real beatCooldown: 0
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

        function clamp01(value) {
            return Math.max(0, Math.min(1, value || 0));
        }

        Connections {
            target: feed
            function onLevelsChanged() {
                canvas.tick();
            }
        }

        function seedStars() {
            const stars = [];
            for (let i = 0; i < 96; ++i) {
                stars.push({
                    x: Math.random(),
                    y: Math.random(),
                    size: 0.8 + Math.pow(Math.random(), 1.7) * 2.6,
                    phase: Math.random() * Math.PI * 2,
                    speed: 0.6 + Math.random() * 1.8,
                    band: Math.random(),
                    tint: Math.random(),
                    drift: Math.random() * Math.PI * 2,
                    glow: 0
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
            const n = Math.max(1, lv.length);
            const bassEnd = Math.max(1, Math.floor(n * 0.22));
            let sum = 0;
            let bassSum = 0;
            for (let i = 0; i < n; ++i) {
                const value = Number(lv[i]) || 0;
                sum += value;
                if (i < bassEnd)
                    bassSum += value;
            }
            const mean = sum / n;
            const bassMean = bassSum / bassEnd;

            // Los niveles del sampler suelen ser bajos: se realzan para que
            // los pasajes suaves ya muevan el campo y los fuertes lo llenen.
            const energyTarget = Math.min(1,
                Math.pow(mean * 3.6, 0.85));
            const bassTarget = Math.min(1, bassMean * 4.2);

            const previousEnergy = canvas.energy;
            const previousBass = canvas.bass;
            canvas.energy += (energyTarget - canvas.energy)
                * (energyTarget > canvas.energy ? 0.45 : 0.08);
            canvas.bass += (bassTarget - canvas.bass)
                * (bassTarget > canvas.bass ? 0.60 : 0.12);

            // Golpe: subida brusca de graves o de energía general.
            canvas.beatCooldown = Math.max(0, canvas.beatCooldown - dt);
            const jump = Math.max(bassTarget - previousBass,
                energyTarget - previousEnergy);
            if (jump > 0.12 && canvas.beatCooldown <= 0) {
                canvas.beat = 1;
                canvas.beatCooldown = 0.11;
            } else {
                canvas.beat = Math.max(0, canvas.beat - dt * 3.8);
                if (canvas.beat < 0.02)
                    canvas.beat = 0;
            }

            const stars = canvas.stars;
            for (let i = 0; i < stars.length; ++i) {
                const s = stars[i];
                // Cada estrella sigue su banda: ataque rápido y cola suave.
                const bandIndex = Math.min(n - 1,
                    Math.floor(s.band * n));
                const raw = Number(lv[bandIndex]) || 0;
                const target = Math.min(1, raw * 3.4);
                s.glow += (target - s.glow)
                    * (target > s.glow ? 0.65 : 0.14);

                // Derivan hacia arriba: la música acelera el ascenso y el
                // golpe les da un empujón extra.
                const rise = (0.012 + 0.11 * canvas.energy
                    + 0.20 * canvas.beat) * s.speed * dt;
                s.y -= rise;
                if (s.y < -0.04) {
                    s.y = 1.04;
                    s.x = Math.random();
                    s.band = Math.random();
                    s.glow = 0;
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

            const t = canvas.time;
            // En silencio el campo casi desaparece; con música y golpes
            // recupera toda su intensidad.
            const master = 0.05 + 0.95 * Math.max(
                canvas.energy, canvas.beat * 0.85);
            const white = { r: 1, g: 1, b: 1 };
            for (let i = 0; i < canvas.stars.length; ++i) {
                const s = canvas.stars[i];
                const tw = 0.35 + 0.65 * Math.pow(
                    0.5 + 0.5 * Math.sin(t * (1.2 + s.speed) * 2 + s.phase),
                    2);
                const live = Math.max(s.glow,
                    canvas.beat * (0.35 + 0.65 * s.glow));
                // Se desvanece antes de tocar los bordes de la franja: al
                // llegar al límite de altura ya no queda cortada.
                const fadePx = Math.max(14, h * 0.18);
                const edgeDist = Math.min(s.y * h, (1.04 - s.y) * h);
                const edge = Math.max(0, Math.min(1, edgeDist / fadePx));
                const fade = edge * edge * (3 - 2 * edge);
                const a = Math.min(1, tw * master * (0.10 + 0.90 * live)
                    * (1.0 + 1.1 * canvas.beat)) * fade;
                if (a <= 0.025)
                    continue;

                const wobble = 0.004 + 0.020 * canvas.energy
                    + 0.012 * canvas.beat;
                const x = (s.x + Math.sin(t * (0.7 + 1.8 * canvas.energy)
                    + s.drift) * wobble) * w;
                const y = s.y * h;
                const r = s.size * (0.55 + 0.80 * s.glow
                    + 0.75 * canvas.beat);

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
                const len = r * (2.0 + 2.6 * (0.35 * tw
                    + 0.65 * s.glow) + 1.6 * canvas.beat);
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

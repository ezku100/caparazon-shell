import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  LightningSpectrum — espectro de audio con rayos.

  Una versión estilizada del espectro que dibuja barras como rayos
  con resplandor, ramificaciones y partículas. Se basa en la maqueta
  de JavaScript con <canvas> incluida en las instrucciones.

  Usa la misma fuente de datos que Spectrum (waves.json vía
  spectrumfeed.py).
*/
Item {
    id: root

    // Visible y con sampler en marcha.
    property bool active: false

    // Hay reproducción: si no, las barras decaen a cero.
    property bool playing: false

    // Número de barras (32, 48 o 72).
    property int barCount: 48

    // Intensidad del temblor y ramificaciones (0 a 1).
    property real intensity: 0.7

    // Altura máxima de las barras (fracción del alto).
    property real maxHeightRatio: 0.72

    // Niveles suavizados del último frame, de 0 a 1.
    property list<real> levels: []

    implicitHeight: 64

    // El sampler (spectrumfeed.py; se detiene con spectrumfeed.py) vive en
    // el singleton SpectrumFeed: varios espectros pueden estar activos a la
    // vez y sólo se para cuando se va el último cliente.
    property bool holdingFeed: false

    function syncFeed() {
        if (root.active && !root.holdingFeed) {
            root.holdingFeed = true;
            SpectrumFeed.acquire();
        } else if (!root.active && root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    onActiveChanged: {
        root.syncFeed();
        if (!root.active)
            root.levels = [];
    }

    Component.onCompleted: root.syncFeed()

    Component.onDestruction: {
        if (root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    // Los bytes que publica el sampler.
    FileView {
        id: waves
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.cache/caparazon/waves.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: wavesAdapter
            property list<int> spec: []
        }
    }

    // Temporizador a 30 fps.
    Timer {
        running: root.active
        interval: 33
        repeat: true
        onTriggered: {
            root.levels = SpectrumMath.nextLevels(
                wavesAdapter.spec, root.levels, root.playing,
                root.barCount, SpectrumMath.ATTACK, SpectrumMath.RELEASE)
        }
    }

    // Altura máxima de las barras.
    readonly property real maxBarHeight: height * maxHeightRatio
    readonly property real baseY: height - 22

    // Estado de actividad.
    readonly property bool hasActivity: {
        for (let i = 0; i < root.levels.length; ++i) {
            if (root.levels[i] > 0.01) return true;
        }
        return false;
    }

    // Estado de cada barra para picos y partículas.
    property var barStates: []
    function initBarStates() {
        if (root.barStates.length !== root.barCount) {
            root.barStates = [];
            for (let i = 0; i < root.barCount; ++i) {
                root.barStates.push({
                    h: 0, pk: 0, hold: 0, last: -9,
                    particles: []
                });
            }
        }
    }

    // Contador de partículas vivas.
    function countLiveParticles() {
        let count = 0;
        for (let i = 0; i < root.barStates.length; ++i) {
            count += root.barStates[i].particles.length;
        }
        return count;
    }

    // Hash reproducible para ruido.
    function hashNoise(n) {
        const s = Math.sin(n * 127.1) * 43758.5453;
        return s - Math.floor(s);
    }

    // Temporizador de actualización (30 fps).
    Timer {
        id: updateTimer
        running: root.active && root.playing && root.hasActivity
        interval: 33
        repeat: true
        onTriggered: {
            root.initBarStates();
            const dt = 1.0 / 30.0;
            const slice = Math.floor(Date.now() / 1000 * 16);

            for (let i = 0; i < root.barCount; ++i) {
                const state = root.barStates[i];
                const tg = root.levels[i] || 0;
                const h = state.h;

                // Suavizado de altura: ataque rápido, caída lenta.
                if (tg > h) {
                    state.h += (tg - h) * Math.min(1, dt * 18);
                } else {
                    state.h = Math.max(tg, h - dt * 1.5);
                }

                // Detección de picos.
                if (state.h > state.pk + 0.012 && state.h > 0.15) {
                    state.pk = state.h;
                    state.hold = 0.42;
                    if (Date.now() - state.last > 350 &&
                        root.countLiveParticles() < 140) {
                        const x = (26 + (i + 0.5) * (width - 52) / root.barCount);
                        const y = root.baseY - state.h * maxBarHeight;
                        state.particles.push({
                            x: x, y: y, age: 0,
                            life: 1.1 + Math.random() * 0.7,
                            dx: (Math.random() - 0.5) * 12
                        });
                        state.last = Date.now();
                    }
                } else if (state.hold > 0) {
                    state.hold -= dt;
                } else {
                    state.pk = Math.max(0, state.pk - dt * 0.28);
                }
            }

            // Actualizar partículas.
            for (let i = root.barStates.length - 1; i >= 0; --i) {
                const state = root.barStates[i];
                for (let j = state.particles.length - 1; j >= 0; --j) {
                    state.particles[j].age += dt;
                    state.particles[j].y -= 26 * dt;
                    state.particles[j].x += state.particles[j].dx * dt;
                    if (state.particles[j].age > state.particles[j].life) {
                        state.particles.splice(j, 1);
                    }
                }
            }
        }
    }

    // Color del bajo (promedio de las 8 primeras bandas, suavizado).
    readonly property real bassSmooth: {
        let sum = 0;
        for (let i = 0; i < Math.min(8, levels.length); ++i) {
            sum += levels[i] || 0;
        }
        return sum / 8;
    }

    // Canvas para dibujar los rayos.
    Canvas {
        id: lightningCanvas
        anchors.fill: parent
        visible: root.active && root.playing && root.hasActivity
        renderStrategy: Canvas.FramebufferObject

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            const baseY = root.baseY;
            const maxH = root.maxBarHeight;
            const slice = Math.floor(Date.now() / 1000 * 16);
            const inten = root.intensity;

            // Color bajo derivado del acento.
            const baseColor = root.colorLow || Theme.m3Primary;
            const c0 = deriveLow(baseColor);
            const c1 = root.colorMid || Theme.m3Primary;
            const c2 = root.colorHigh || Theme.m3Primary;

            // Resplandor inferior.
            const grad = ctx.createLinearGradient(0, h - 150, 0, h);
            grad.addColorStop(0, `rgba(${hexToRgb(c0)}, 0)`);
            grad.addColorStop(1, `rgba(${hexToRgb(c1)}, ${0.28 + root.bassSmooth * 0.5})`);
            ctx.fillStyle = grad;
            ctx.fillRect(0, h - 150, w, 150);

            const radial = ctx.createRadialGradient(w/2, h + 10, 10, w/2, h + 10, w * 0.55);
            radial.addColorStop(0, `rgba(${hexToRgb(c1)}, ${0.35 + root.bassSmooth * 0.45})`);
            radial.addColorStop(1, `rgba(${hexToRgb(c0)}, 0)`);
            ctx.fillStyle = radial;
            ctx.fillRect(0, h - 200, w, 200);

            // Línea base.
            const lineGrad = ctx.createLinearGradient(0, 0, w, 0);
            lineGrad.addColorStop(0, `rgba(${hexToRgb(c1)}, 0)`);
            lineGrad.addColorStop(0.2, `rgba(${hexToRgb(c1)}, 0.9)`);
            lineGrad.addColorStop(0.5, `rgba(${hexToRgb(c2)}, 1)`);
            lineGrad.addColorStop(0.8, `rgba(${hexToRgb(c1)}, 0.9)`);
            lineGrad.addColorStop(1, `rgba(${hexToRgb(c1)}, 0)`);

            ctx.shadowColor = c1;
            ctx.shadowBlur = 16;
            ctx.strokeStyle = lineGrad;
            ctx.lineWidth = 2;
            ctx.beginPath();
            ctx.moveTo(10, baseY + 5);
            ctx.lineTo(w - 10, baseY + 5);
            ctx.stroke();
            ctx.shadowBlur = 0;

            // Rayos.
            ctx.globalCompositeOperation = 'lighter';
            ctx.lineJoin = 'round';
            ctx.lineCap = 'round';

            const rayGrad = ctx.createLinearGradient(0, baseY, 0, baseY - maxH);
            rayGrad.addColorStop(0, c0);
            rayGrad.addColorStop(0.55, c1);
            rayGrad.addColorStop(1, c2);

            for (let i = 0; i < root.barStates.length; ++i) {
                const state = root.barStates[i];
                if (state.h < 0.02) continue;

                const x = (26 + (i + 0.5) * (w - 52) / root.barCount);
                const tgHeight = state.h;
                const pkHeight = state.pk;
                const top = baseY - tgHeight * maxH;
                const segs = Math.max(2, Math.round((baseY - top) / 10));

                const pts = [];
                for (let k = 0; k <= segs; ++k) {
                    const f = k / segs;
                    const amp = 5.5 * inten * Math.sin(Math.PI * f) * (0.4 + 0.6 * tgHeight);
                    const dx = (root.hashNoise(i * 31 + k * 7 + slice * 13) - 0.5) * 2 * amp;
                    pts.push([x + dx, baseY - (baseY - top) * f]);
                }

                const s = Math.max(0, Math.min(1, (tgHeight / (pkHeight + 0.001) - 0.9) / 0.1));

                // Dibujar rayo.
                function drawPath(pts) {
                    ctx.beginPath();
                    ctx.moveTo(pts[0][0], pts[0][1]);
                    for (let q = 1; q < pts.length; ++q) {
                        ctx.lineTo(pts[q][0], pts[q][1]);
                    }
                }

                // Halo.
                ctx.shadowColor = c1;
                ctx.shadowBlur = 12;
                ctx.strokeStyle = rayGrad;
                ctx.globalAlpha = 0.85;
                ctx.lineWidth = 2.8;
                drawPath(pts);
                ctx.stroke();

                // Núcleo.
                ctx.globalAlpha = 0.95;
                ctx.strokeStyle = c2;
                ctx.lineWidth = 1;
                drawPath(pts);
                ctx.stroke();
                ctx.globalAlpha = 1;

                // Ramificaciones.
                if (inten > 0.15) {
                    for (let k = 2; k < segs - 1; ++k) {
                        if (root.hashNoise(i * 13 + k * 5 + slice * 3) > 0.94 - 0.07 * inten) {
                            const side = root.hashNoise(i + k + slice) > 0.5 ? 1 : -1;
                            const bx = pts[k][0];
                            const by = pts[k][1];
                            ctx.beginPath();
                            ctx.moveTo(bx, by);
                            ctx.lineTo(bx + side * 8, by - 4);
                            ctx.lineTo(bx + side * 14, by - 11);
                            ctx.strokeStyle = `rgba(${hexToRgb(c1)}, 0.7)`;
                            ctx.lineWidth = 0.9;
                            ctx.stroke();
                        }
                    }
                }

                // Circulito en el máximo.
                if (s > 0) {
                    const ringX = pts[segs][0];
                    const ringY = top;
                    const ringR = 2 + 3.2 * s;
                    ctx.beginPath();
                    ctx.arc(ringX, ringY, ringR, 0, 2 * Math.PI);
                    ctx.fillStyle = `rgba(${hexToRgb(c1)}, ${0.35 * s})`;
                    ctx.fill();
                    ctx.strokeStyle = `rgba(${hexToRgb(c2)}, ${0.35 + 0.65 * s})`;
                    ctx.lineWidth = 1.4;
                    ctx.stroke();
                }

                // Marca del pico que cae.
                if (pkHeight > tgHeight + 0.04) {
                    const x = (26 + (i + 0.5) * (w - 52) / root.barCount);
                    const y = baseY - pkHeight * maxH;
                    ctx.beginPath();
                    ctx.arc(x, y, 1.8, 0, 2 * Math.PI);
                    ctx.fillStyle = `rgba(${hexToRgb(c2)}, 0.85)`;
                    ctx.fill();
                }
            }

            // Partículas.
            for (let i = 0; i < root.barStates.length; ++i) {
                for (let j = 0; j < root.barStates[i].particles.length; ++j) {
                    const p = root.barStates[i].particles[j];
                    const a = Math.max(0, 1 - p.age / p.life);
                    const ringX = p.x;
                    const ringY = p.y;
                    const ringR = 1.2 + 3 * a;
                    ctx.beginPath();
                    ctx.arc(ringX, ringY, ringR, 0, 2 * Math.PI);
                    ctx.fillStyle = `rgba(${hexToRgb(c1)}, ${0.35 * a})`;
                    ctx.fill();
                    ctx.strokeStyle = `rgba(${hexToRgb(c2)}, ${a})`;
                    ctx.lineWidth = 1.4;
                    ctx.stroke();
                }
            }

            ctx.globalCompositeOperation = 'source-over';
        }

        function hexToRgb(hex) {
            const r = parseInt(hex.slice(1, 3), 16);
            const g = parseInt(hex.slice(3, 5), 16);
            const b = parseInt(hex.slice(5, 7), 16);
            return `${r}, ${g}, ${b}`;
        }

        function deriveLow(hex) {
            // Derivar color más oscuro (L ≈ 0.30) a partir del color base.
            const r = parseInt(hex.slice(1, 3), 16);
            const g = parseInt(hex.slice(3, 5), 16);
            const b = parseInt(hex.slice(5, 7), 16);
            // Factor para bajar luminosidad aproximadamente a 0.30
            const factor = 0.45;
            const nr = Math.round(r * factor);
            const ng = Math.round(g * factor);
            const nb = Math.round(b * factor);
            return `#${nr.toString(16).padStart(2, '0')}${ng.toString(16).padStart(2, '0')}${nb.toString(16).padStart(2, '0')}`;
        }
    }
}
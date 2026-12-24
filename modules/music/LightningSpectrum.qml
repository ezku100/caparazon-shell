import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  LightningSpectrum — espectro de audio con rayos.

  Estética:
    - Resplandor inferior que sube con los graves.
    - Línea base brillante.
    - Cada barra es un rayo (línea quebrada y temblorosa), núcleo fino y halo.
    - Púntito en la punta del pico, circulito que se desprende al picar.
  Datos: recibe `values` (lista 0..1), no conoce la fuente de audio.
*/
Item {
    id: root

    // Valor por barra, 0..1. Se recibe del exterior (SpectrumMath o spectrumfeed).
    property var values: []

    // Si es false, no se repinta nada y los temporizadores se detienen.
    property bool active: true

    // Si es false, las barras caen a cero y se detiene el repintado.
    property bool playing: true

    // Número de barras: 32, 48 o 72.
    property int barCount: 48

    // Intensidad del temblor y ramificaciones (0 a 1).
    property real intensity: 0.7

    // Colores del rayo (derivados del acento / color de la carátula).
    property color colorLow: Theme.m3Primary
    property color colorMid: Theme.m3Primary
    property color colorHigh: Theme.m3Primary

    // Altura máxima de las barras (fracción del alto).
    property real maxHeightRatio: 0.72

    // Altura máxima de las barras en píxeles.
    readonly property real maxBarHeight: height * maxHeightRatio

    // Línea base, a 22 px del borde inferior.
    readonly property real baseY: height - 22

    // Margen lateral.
    readonly property real sidePad: 26

    // Niveles suavizados (0..1) y estado de cada barra.
    property var levels: []
    property var barStates: []

    // Grave suavizado para el resplandor inferior.
    property real bass: 0

    // Último instante de actualización (segundos).
    property real lastTick: 0

    // Detecta cuándo parar de repintar (pausa sin sonido: CPU a cero).
    property bool needsRepaint: false

    // Timer de actualización de datos (30 fps).
    Timer {
        running: root.active && root.playing
        interval: 33
        repeat: true
        onTriggered: root.update()
    }

    // Timer de repintado del canvas (30 fps).
    Timer {
        running: root.needsRepaint
        interval: 33
        repeat: true
        onTriggered: lightningCanvas.requestPaint()
    }

    function update() {
        const now = Date.now() / 1000;
        const dt = root.lastTick > 0
            ? Math.min(0.1, Math.max(0.008, now - root.lastTick))
            : 0.033;
        root.lastTick = now;

        const levels = root.levels;
        const barCount = root.barCount;

        // Rellena valores si no hay datos.
        while (levels.length < barCount) levels.push(0);
        while (levels.length > barCount) levels.pop();

        // Grave: promedio de las 8 primeras barras, suavizado (dt*8).
        let bassSum = 0;
        for (let i = 0; i < Math.min(8, barCount); ++i) {
            bassSum += levels[i] || 0;
        }
        const bassAvg = barCount > 0 ? bassSum / Math.min(8, barCount) : 0;
        root.bass += (bassAvg - root.bass) * Math.min(1, dt * 8);

        // Si no hay actividad y no está jugando, todo cae a cero y se para el repintado.
        let anyActivity = false;
        const barCountUse = barCount > 0 ? barCount : levels.length;

        if (root.barStates.length !== barCountUse) {
            root.barStates = [];
            for (let i = 0; i < barCountUse; ++i) {
                root.barStates.push({ h: 0, pk: 0, hold: 0, last: -9, particles: [] });
            }
        }

        let countLiveParticles = 0;
        for (let i = 0; i < barCountUse; ++i) {
            const state = root.barStates[i];
            const tg = root.playing ? (levels[i] || 0) : 0;
            const h = state.h;

            // Suavizado: ataque rápido, caída lenta.
            if (tg > h) {
                state.h += (tg - h) * Math.min(1, dt * 18);
            } else {
                state.h = Math.max(tg, h - dt * 1.5);
            }

            if (state.h > 0.02) anyActivity = true;

            // Picos.
            if (state.h > state.pk + 0.012 && state.h > 0.15) {
                state.pk = state.h;
                state.hold = 0.42;
                if (now - state.last > 0.35 && countLiveParticles < 140) {
                    const x = root.sidePad + (i + 0.5) * (width - 2 * root.sidePad) / barCountUse;
                    const y = root.baseY - state.h * root.maxBarHeight;
                    state.particles.push({
                        x: x, y: y, age: 0,
                        life: 1.1 + Math.random() * 0.7,
                        dx: (Math.random() - 0.5) * 12
                    });
                    state.last = now;
                }
            } else if (state.hold > 0) {
                state.hold -= dt;
            } else {
                state.pk = Math.max(0, state.pk - dt * 0.28);
            }

            // Actualizar partículas.
            countLiveParticles += state.particles.length;
            for (let j = state.particles.length - 1; j >= 0; --j) {
                state.particles[j].age += dt;
                state.particles[j].y -= 26 * dt;
                state.particles[j].x += state.particles[j].dx * dt;
                if (state.particles[j].age > state.particles[j].life) {
                    state.particles.splice(j, 1);
                }
            }
        }

        root.levels = levels;

        // Si hay algo que pintar, activar el repintado del canvas.
        const needsPaint = root.active && (root.playing || anyActivity || countLiveParticles > 0);
        root.needsRepaint = needsPaint;
    }

    // Hash reproducible para ruido.
    function hashNoise(n) {
        const s = Math.sin(n * 127.1) * 43758.5453;
        return s - Math.floor(s);
    }

    // Convertir hex a "r, g, b".
    function rgbToDec(hex) {
        if (typeof hex !== "string" || hex.length !== 7 || hex.charAt(0) !== "#") {
            return "0, 0, 0";
        }
        const r = parseInt(hex.slice(1, 3), 16);
        const g = parseInt(hex.slice(3, 5), 16);
        const b = parseInt(hex.slice(5, 7), 16);
        return `${r}, ${g}, ${b}`;
    }

    // Derivar color más oscuro (L ≈ 0.30) a partir del color base.
    function deriveLow(hex) {
        if (typeof hex !== "string" || hex.length !== 7 || hex.charAt(0) !== "#") {
            return Theme.m3Surface;
        }
        const r = parseInt(hex.slice(1, 3), 16);
        const g = parseInt(hex.slice(3, 5), 16);
        const b = parseInt(hex.slice(5, 7), 16);
        const factor = 0.45;
        const nr = Math.round(r * factor);
        const ng = Math.round(g * factor);
        const nb = Math.round(b * factor);
        return `#${nr.toString(16).padStart(2, '0')}${ng.toString(16).padStart(2, '0')}${nb.toString(16).padStart(2, '0')}`;
    }

    // Canvas para dibujar los rayos.
    Canvas {
        id: lightningCanvas
        anchors.fill: parent
        visible: root.active && root.playing
        renderStrategy: Canvas.Threaded
        renderTarget: Canvas.FramebufferObject

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            const baseY = root.baseY;
            const maxH = root.maxBarHeight;
            const pad = root.sidePad;
            const barCountUse = root.barCount > 0 ? root.barCount : 48;
            const inten = root.intensity;
            const now = Date.now() / 1000;
            const slice = Math.floor(now * 16);

            const c0 = root.colorLow || Theme.m3Primary;
            const c1 = root.colorMid || Theme.m3Primary;
            const c2 = root.colorHigh || Theme.m3Primary;
            const baseLow = root.deriveLow(c0);

            // ── Resplandor inferior ──
            const grad = ctx.createLinearGradient(0, h - 150, 0, h);
            grad.addColorStop(0, `rgba(${root.rgbToDec(baseLow)}, 0)`);
            grad.addColorStop(1, `rgba(${root.rgbToDec(c1)}, ${0.28 + root.bass * 0.5})`);
            ctx.fillStyle = grad;
            ctx.fillRect(0, h - 150, w, 150);

            const radial = ctx.createRadialGradient(w / 2, h + 10, 10, w / 2, h + 10, w * 0.55);
            radial.addColorStop(0, `rgba(${root.rgbToDec(c1)}, ${0.35 + root.bass * 0.45})`);
            radial.addColorStop(1, `rgba(${root.rgbToDec(baseLow)}, 0)`);
            ctx.fillStyle = radial;
            ctx.fillRect(0, h - 200, w, 200);

            // ── Línea base ──
            const lineGrad = ctx.createLinearGradient(0, 0, w, 0);
            lineGrad.addColorStop(0, `rgba(${root.rgbToDec(c1)}, 0)`);
            lineGrad.addColorStop(0.2, `rgba(${root.rgbToDec(c1)}, 0.9)`);
            lineGrad.addColorStop(0.5, `rgba(${root.rgbToDec(c2)}, 1)`);
            lineGrad.addColorStop(0.8, `rgba(${root.rgbToDec(c1)}, 0.9)`);
            lineGrad.addColorStop(1, `rgba(${root.rgbToDec(c1)}, 0)`);

            ctx.shadowColor = c1;
            ctx.shadowBlur = 16;
            ctx.strokeStyle = lineGrad;
            ctx.lineWidth = 2;
            ctx.beginPath();
            ctx.moveTo(10, baseY + 5);
            ctx.lineTo(w - 10, baseY + 5);
            ctx.stroke();
            ctx.shadowBlur = 0;

            // ── Rayos ──
            ctx.globalCompositeOperation = 'lighter';
            ctx.lineJoin = 'round';
            ctx.lineCap = 'round';

            const rayGrad = ctx.createLinearGradient(0, baseY, 0, baseY - maxH);
            rayGrad.addColorStop(0, baseLow);
            rayGrad.addColorStop(0.55, c1);
            rayGrad.addColorStop(1, c2);

            function drawPath(pts) {
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (let q = 1; q < pts.length; ++q) {
                    ctx.lineTo(pts[q][0], pts[q][1]);
                }
            }

            const ampBase = barCountUse > 60 ? 3.5 : 5.5;

            for (let i = 0; i < root.barStates.length; ++i) {
                const state = root.barStates[i];
                if (state.h < 0.02) continue;

                const x = pad + (i + 0.5) * (w - 2 * pad) / barCountUse;
                const tgHeight = state.h;
                const pkHeight = state.pk;
                const top = baseY - tgHeight * maxH;
                const segs = Math.max(2, Math.round((baseY - top) / 10));

                const pts = [];
                for (let k = 0; k <= segs; ++k) {
                    const f = k / segs;
                    const amp = ampBase * inten * Math.sin(Math.PI * f) * (0.4 + 0.6 * tgHeight);
                    const dx = (root.hashNoise(i * 31 + k * 7 + slice * 13) - 0.5) * 2 * amp;
                    pts.push([x + dx, baseY - (baseY - top) * f]);
                }

                const s = pkHeight > 0.05
                    ? Math.max(0, Math.min(1, (tgHeight / (pkHeight + 0.001) - 0.9) / 0.1))
                    : 0;

                // Halo.
                ctx.shadowColor = c1;
                ctx.shadowBlur = 12;
                ctx.strokeStyle = rayGrad;
                ctx.globalAlpha = 0.85;
                ctx.lineWidth = barCountUse > 60 ? 2 : 2.8;
                drawPath(pts);
                ctx.stroke();

                // Núcleo.
                ctx.shadowBlur = 0;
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
                            ctx.strokeStyle = `rgba(${root.rgbToDec(c1)}, 0.7)`;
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
                    const a = 0.35 + 0.65 * s;
                    ctx.beginPath();
                    ctx.arc(ringX, ringY, ringR, 0, 2 * Math.PI);
                    ctx.fillStyle = `rgba(${root.rgbToDec(c1)}, ${0.35 * s})`;
                    ctx.fill();
                    ctx.strokeStyle = `rgba(${root.rgbToDec(c2)}, ${a})`;
                    ctx.lineWidth = 1.4;
                    ctx.stroke();
                }

                // Marca del pico que cae.
                if (pkHeight > tgHeight + 0.04) {
                    const x = pad + (i + 0.5) * (w - 2 * pad) / barCountUse;
                    const y = baseY - pkHeight * maxH;
                    ctx.beginPath();
                    ctx.arc(x, y, 1.8, 0, 2 * Math.PI);
                    ctx.fillStyle = `rgba(${root.rgbToDec(c2)}, 0.85)`;
                    ctx.fill();
                }
            }

            // ── Partículas ──
            for (let i = 0; i < root.barStates.length; ++i) {
                for (let j = 0; j < root.barStates[i].particles.length; ++j) {
                    const p = root.barStates[i].particles[j];
                    const a = Math.max(0, 1 - p.age / p.life);
                    const ringX = p.x;
                    const ringY = p.y;
                    const ringR = 1.2 + 3 * a;
                    ctx.beginPath();
                    ctx.arc(ringX, ringY, ringR, 0, 2 * Math.PI);
                    ctx.fillStyle = `rgba(${root.rgbToDec(c1)}, ${0.35 * a})`;
                    ctx.fill();
                    ctx.strokeStyle = `rgba(${root.rgbToDec(c2)}, ${a})`;
                    ctx.lineWidth = 1.4;
                    ctx.stroke();
                }
            }

            ctx.globalCompositeOperation = 'source-over';
        }
    }
}
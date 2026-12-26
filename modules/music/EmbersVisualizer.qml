import QtQuick
import "../../theme"

/*
  Brasas en GPU — partículas cálidas que ascienden desde el borde inferior.

  La densidad y la velocidad crecen con la energía del espectro: en
  silencio casi no nacen brasas y en los picos salen disparadas. Cada
  brasa oscila lateralmente, parpadea y se apaga antes de salir por
  arriba. Un máximo de 90 partículas en pantalla.

  La CPU simula las partículas (misma física de siempre) y la GPU pinta
  cada una con un sprite ShaderEffect de halo + cuerpo + corazón; sólo
  se paga el área de cada brasa, no una pasada de Canvas por toda la
  franja.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    clip: true

    // Mejoras comunes: sensibilidad, envolventes y color propio/tema.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    VisualizerPalette {
        id: palette
        useCustom: root.useCustomColor
        customColor: root.customColor
    }

    LevelsSource {
        id: feed
        active: root.active
        playing: root.playing
        bars: 64
        gain: root.gain
        attack: root.attack
        release: root.release
    }

    // Simulación mutable y lista de sprites (array nuevo por tick para
    // refrescar las bindings del Repeater). Las paletas de color de
    // cuerpo y corazón se cachean por tinte y se recalculan con el tema.
    property var simEmbers: []
    property var embers: []
    property var bodyLut: []
    property var coreLut: []
    property real energy: 0
    property real spawnAcc: 0
    property real lastTick: 0

    readonly property string paletteKey:
        "" + palette.primary + "|" + palette.tertiary
    onPaletteKeyChanged: root.buildPalette()
    onActiveChanged: {
        if (!root.active)
            root.embers = [];
    }
    Component.onCompleted: root.buildPalette()

    function mix(a, b, t) {
        return {
            r: a.r + (b.r - a.r) * t,
            g: a.g + (b.g - a.g) * t,
            b: a.b + (b.b - a.b) * t
        };
    }

    function buildPalette() {
        const hot = { r: 1, g: 0.92, b: 0.78 };
        const bodyLut = [];
        const coreLut = [];
        for (let i = 0; i < 64; ++i) {
            const tint = i / 63;
            // Color: siempre cálido, del terciario (alto índice) al
            // primario, con el corazón casi blanco en los picos.
            const body = root.mix(palette.primary, palette.tertiary, tint);
            const core = root.mix(body, hot, 0.45 + 0.4 * (1 - tint));
            bodyLut.push(Qt.rgba(body.r, body.g, body.b, 1));
            coreLut.push(Qt.rgba(core.r, core.g, core.b, 1));
        }
        root.bodyLut = bodyLut;
        root.coreLut = coreLut;
    }

    Connections {
        target: feed
        function onLevelsChanged() {
            root.tick();
        }
    }

    // Bucle propio a 30 fps: las brasas se mueven fluidas aunque el
    // sampler publique a 20 Hz.
    Timer {
        interval: 33
        repeat: true
        running: root.active && root.visible
        onTriggered: root.tick()
    }

    function tick() {
        const now = Date.now() / 1000;
        const dt = root.lastTick > 0
            ? Math.min(0.1, Math.max(0.001, now - root.lastTick))
            : 0.033;
        root.lastTick = now;

        const lv = feed.levels;
        let sum = 0;
        for (let i = 0; i < lv.length; ++i)
            sum += Number(lv[i]) || 0;
        const mean = lv.length > 0 ? sum / lv.length : 0;
        const target = Math.min(1, Math.pow(mean * 2.1, 1.15));
        root.energy += (target - root.energy)
            * (target > root.energy ? 0.35 : 0.07);

        const e = root.energy;
        const w = Math.max(1, root.width);
        const h = Math.max(1, root.height);

        // Emisión: en silencio ~7 brasas/s; en pico, un chorro.
        let spawnAcc = root.spawnAcc + dt * (7 + 60 * Math.pow(e, 1.25));
        const embers = root.simEmbers.slice();
        while (spawnAcc >= 1 && embers.length < 90) {
            spawnAcc -= 1;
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
        if (spawnAcc > 4)
            spawnAcc = 4;
        root.spawnAcc = spawnAcc;

        const next = [];
        const sprites = new Array(90).fill(null);
        let j = 0;
        for (let i = 0; i < embers.length; ++i) {
            const p = embers[i];
            p.age += dt;
            p.vy *= 1 - 0.1 * dt;
            p.x += (p.vx + Math.sin(p.age * 2.3 + p.seed) * 10) * dt;
            p.y += p.vy * dt;
            if (p.y > -12 && p.age < p.maxAge) {
                next.push(p);

                const fadeIn = Math.min(1, p.age / 0.22);
                const fadeOut = Math.min(1, (p.maxAge - p.age) / 0.9);
                const flicker = 0.72
                    + 0.28 * Math.sin(p.age * 13 + p.seed * 7);
                const a = Math.max(0, Math.min(1, fadeIn * fadeOut))
                    * flicker;
                if (a <= 0.02 || j >= 90)
                    continue;

                const lutIndex = Math.min(63,
                    Math.max(0, Math.floor(p.tint * 63)));
                sprites[j] = {
                    drawX: p.x,
                    drawY: p.y,
                    r: p.size,
                    alpha: a,
                    extent: p.size * 3.4 + 1.5,
                    body: root.bodyLut.length > lutIndex
                        ? root.bodyLut[lutIndex] : "white",
                    core: root.coreLut.length > lutIndex
                        ? root.coreLut[lutIndex] : "white"
                };
                ++j;
            }
        }
        root.simEmbers = next;
        root.embers = sprites;
    }

    Repeater {
        model: root.active ? 90 : 0
        delegate: ShaderEffect {
            id: sprite
            required property int index
            readonly property var particle: index < root.embers.length
                ? root.embers[index] : null
            readonly property bool shown: particle !== null

            visible: shown
            width: shown ? particle.extent * 2 : 0
            height: width
            x: shown ? particle.drawX - particle.extent : 0
            y: shown ? particle.drawY - particle.extent : 0

            property real uExtent: shown ? particle.extent : 1
            property real uR: shown ? particle.r : 1
            property real uAlpha: shown ? particle.alpha : 0
            property color uBody: shown ? particle.body : "white"
            property color uCore: shown ? particle.core : "white"

            vertexShader: "ember.vert.qsb"
            fragmentShader: "ember.frag.qsb"
        }
    }
}

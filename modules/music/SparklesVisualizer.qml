import QtQuick
import "../../theme"

/*
  Destellos en GPU — un campo de estrellas que baila con la música sobre
  el borde.

  Cada estrella escucha una banda del espectro: su brillo y tamaño suben
  con el nivel de esa banda (ataque rápido, caída suave). Además hay un
  pulso global en los golpes de graves/energía que acelera la subida,
  agranda las estrellas y hace destellar todo el campo a la vez. En
  silencio el campo queda casi apagado; con música se nota el ritmo.

  La CPU sigue simulando la física (96 estrellas: ascenso, vaivén
  integrado, envolventes y golpes) pero ya no pinta nada: cada estrella
  es un sprite ShaderEffect diminuto que la GPU rellena con halo, cruz y
  núcleo. Así se paga sólo el área de cada estrella, no una pasada de
  Canvas por todo el ancho de la franja.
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

    // Simulación (objetos mutables que no tocan la escena) y los datos
    // de dibujo que consumen los sprites (array nuevo por tick para que
    // las bindings del Repeater se refresquen).
    property var simStars: []
    property var stars: []
    property var colorLut: []
    property real energy: 0
    property real bass: 0
    property real beat: 0
    property real beatCooldown: 0
    property real lastTick: 0
    property real time: 0
    // Velocidad de subida y frecuencia del vaivén ya suavizadas: el
    // golpe se siente en el ritmo, no como un empujón seco.
    property real glide: 0
    property real wobSpeed: 0

    readonly property var white: ({ r: 1, g: 1, b: 1 })
    // La paleta de colores de las estrellas se cachea en una tabla de 64
    // tintes y se recalcula si cambia el tema: los sprites reciben un
    // color ya listo, sin mezclar por estrella y por frame.
    readonly property string paletteKey:
        "" + palette.primary + "|" + palette.tertiary
    onPaletteKeyChanged: root.buildPalette()
    onActiveChanged: {
        if (!root.active)
            root.stars = [];
    }
    Component.onCompleted: {
        root.buildPalette();
        root.seedStars();
    }

    function clamp01(value) {
        return Math.max(0, Math.min(1, value || 0));
    }

    function buildPalette() {
        const lut = [];
        for (let i = 0; i < 64; ++i) {
            const tint = i / 63;
            const base = tint < 0.5 ? palette.primary : palette.tertiary;
            const t = 0.25 + 0.35 * tint;
            lut.push(Qt.rgba(
                root.white.r + (base.r - root.white.r) * t,
                root.white.g + (base.g - root.white.g) * t,
                root.white.b + (base.b - root.white.b) * t,
                1));
        }
        root.colorLut = lut;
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
                // Fase del vaivén integrada frame a frame: cambiar la
                // frecuencia no salta el argumento del seno.
                wob: Math.random() * Math.PI * 2,
                glow: 0
            });
        }
        root.simStars = stars;
    }

    Connections {
        target: feed
        function onLevelsChanged() {
            root.tick();
        }
    }

    // Bucle de fotogramas propio: el movimiento corre a ~30 fps aunque
    // el sampler publique a 20 o se atasque un instante.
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
        root.time += dt;

        if (root.simStars.length === 0)
            root.seedStars();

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
        const energyTarget = Math.min(1, Math.pow(mean * 3.6, 0.85));
        const bassTarget = Math.min(1, bassMean * 4.2);

        const previousEnergy = root.energy;
        const previousBass = root.bass;
        root.energy += (energyTarget - root.energy)
            * (energyTarget > root.energy ? 0.45 : 0.08);
        root.bass += (bassTarget - root.bass)
            * (bassTarget > root.bass ? 0.60 : 0.12);

        // Golpe: subida brusca de graves o de energía general.
        root.beatCooldown = Math.max(0, root.beatCooldown - dt);
        const jump = Math.max(bassTarget - previousBass,
            energyTarget - previousEnergy);
        if (jump > 0.12 && root.beatCooldown <= 0) {
            root.beat = 1;
            root.beatCooldown = 0.11;
        } else {
            root.beat = Math.max(0, root.beat - dt * 3.8);
            if (root.beat < 0.02)
                root.beat = 0;
        }

        // El golpe empuja hacia un objetivo de velocidad que se sigue
        // con suavizado: la subida acelera y frena sin sacudidas.
        const riseTarget = 0.012 + 0.11 * root.energy + 0.20 * root.beat;
        root.glide += (riseTarget - root.glide)
            * (riseTarget > root.glide ? 0.22 : 0.10);
        // Igual con la frecuencia del vaivén: se persigue, no se salta.
        root.wobSpeed += ((0.7 + 1.8 * root.energy) - root.wobSpeed)
            * Math.min(1, dt * 2.5);

        const w = Math.max(1, root.width);
        const h = Math.max(1, root.height);
        const wobble = 0.004 + 0.020 * root.energy + 0.012 * root.glide;
        const master = 0.05 + 0.95 * Math.max(root.energy, root.beat * 0.85);
        const beatBoost = 1.0 + 1.1 * root.beat;
        const fadePx = Math.max(14, h * 0.18);
        const lut = root.colorLut;

        const sim = root.simStars;
        const next = new Array(sim.length).fill(null);

        for (let i = 0; i < sim.length; ++i) {
            const s = sim[i];
            // Cada estrella sigue su banda: ataque rápido y cola suave.
            const bandIndex = Math.min(lv.length > 0 ? lv.length - 1 : 0,
                Math.floor(s.band * n));
            const raw = lv.length > 0 ? (Number(lv[bandIndex]) || 0) : 0;
            const target = Math.min(1, raw * 3.4);
            s.glow += (target - s.glow)
                * (target > s.glow ? 0.65 : 0.14);

            // El vaivén integra su fase con la velocidad suavizada.
            s.wob += dt * root.wobSpeed;

            // Derivan hacia arriba con la velocidad ya suavizada.
            const rise = root.glide * s.speed * dt;
            s.y -= rise;
            if (s.y < -0.04) {
                s.y = 1.04;
                s.x = Math.random();
                s.band = Math.random();
                s.wob = Math.random() * Math.PI * 2;
                s.glow = 0;
            }

            const tw = 0.35 + 0.65 * Math.pow(
                0.5 + 0.5 * Math.sin(root.time * (1.2 + s.speed) * 2
                    + s.phase),
                2);
            const live = Math.max(s.glow,
                root.beat * (0.35 + 0.65 * s.glow));
            // Se desvanece antes de tocar los bordes de la franja: al
            // llegar al límite de altura ya no queda cortada.
            const edgeDist = Math.min(s.y * h, (1.04 - s.y) * h);
            const edge = Math.max(0, Math.min(1, edgeDist / fadePx));
            const fade = edge * edge * (3 - 2 * edge);
            const a = Math.min(1, tw * master * (0.10 + 0.90 * live)
                * beatBoost) * fade;
            if (a <= 0.025)
                continue;

            const x = (s.x + Math.sin(s.wob + s.drift) * wobble) * w;
            const y = s.y * h;
            const r = s.size * (0.55 + 0.80 * s.glow + 0.75 * root.beat);
            const len = r * (2.0 + 2.6 * (0.35 * tw
                + 0.65 * s.glow) + 1.6 * root.beat);
            const extent = Math.max(r * 3.1, len) + 1.5;
            const lutIndex = Math.min(63,
                Math.max(0, Math.floor(s.tint * 63)));
            next[i] = {
                drawX: x,
                drawY: y,
                r: r,
                len: len,
                alpha: a,
                extent: extent,
                color: lut.length > lutIndex ? lut[lutIndex] : "white"
            };
        }
        root.stars = next;
    }

    // Un sprite por estrella: el shader dibuja halo + cruz + núcleo en
    // un quad ajustado a su tamaño; las invisibles no se renderizan.
    Repeater {
        // Los sprites sólo existen mientras el estilo está encendido:
        // así los visualizadores inactivos no dejan 96 items colgados.
        model: root.active ? 96 : 0
        delegate: ShaderEffect {
            id: sprite
            required property int index
            readonly property var star: index < root.stars.length
                ? root.stars[index] : null
            readonly property bool shown: star !== null && star.alpha > 0.025

            visible: shown
            width: shown ? star.extent * 2 : 0
            height: width
            x: shown ? star.drawX - star.extent : 0
            y: shown ? star.drawY - star.extent : 0

            property real uExtent: shown ? star.extent : 1
            property real uR: shown ? star.r : 1
            property real uLen: shown ? star.len : 0
            property real uAlpha: shown ? star.alpha : 0
            property color uColor: shown ? star.color : "white"

            vertexShader: "sparkle.vert.qsb"
            fragmentShader: "sparkle.frag.qsb"
        }
    }
}

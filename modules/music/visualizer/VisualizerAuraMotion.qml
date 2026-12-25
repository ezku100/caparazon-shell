pragma ComponentBehavior: Bound
import QtQuick
import "lib/aura.js" as AuraMath

/*
  Movimiento del estilo `aura`: pliega las bandas de cava en doce sectores y
  los sigue con el ataque/caída asimétrico del campo orgánico, además de los
  picos, el pulso de golpe, el transitorio y la fase que gira la corriente.
  AuraField pinta lo que esto le entrega y no sabe de audio.

  Adaptado de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
  shell/quickshell/shell/modules/visualizer/AuraMotion.qml. Caparazón Shell es
  GPL-3.0; ver docs/visualizer-ryoku.md.

  El gemelo de `aura` de VisualizerMotion: un Timer en vez de vsync, ritmo
  reducido mientras se asienta el campo de reposo y parada cuando ya está
  quieto. Se le aplica el mismo nivel adaptativo bajo carga.
*/
Item {
    id: motion

    // Si cfg falta o llega nulo se usa una instancia neutra para no leer
    // propiedades de null en bindings ni en tick().
    property VizItem cfg: fallbackCfg
    onCfgChanged: if (!motion.cfg) motion.cfg = fallbackCfg
    property bool active: true
    // En silencio, el preview toca un ritmo inventado.
    property bool demo: false

    // Fuente de audio compartida y presupuesto global de fps.
    property var sourceLevels: []
    property bool sourceSounding: false
    property int fps: 60
    property bool adaptive: true

    readonly property int sectors: 12

    // --- salidas, directas a AuraField -----------------------------------
    property var bands: []
    property var peaks: []
    property real energy: 0
    property real pulse: 0
    property real onset: 0
    property real phase: 0

    // Sectores suavizados del frame anterior para que el filtro de seguimiento
    // tenga desde dónde moverse.
    property var held: []
    property real prevEnergy: 0
    property real activity: 0
    property real dt: 1 / 30

    // --- presupuesto -------------------------------------------------------
    property real govOverrun: 1
    property int govTier: 0
    property real govSince: 0
    readonly property bool govOn: motion.adaptive
    readonly property int fpsCap: {
        if (!motion.govOn || motion.govTier === 0)
            return motion.fps;
        return motion.govTier === 1 ? Math.min(motion.fps, 30) : Math.min(motion.fps, 24);
    }

    // Tasas del campo orgánico, escaladas por smoothing y por el ataque y la
    // caída del usuario: un transitorio salta y el resto se hunde suave.
    readonly property real smooth08: motion.cfg.smoothing * 8
    readonly property real attackRate: 24 * motion.cfg.auraAttack
        / (1 + motion.smooth08 * 0.22)
    readonly property real releaseRate: 8 * motion.cfg.auraRelease
        / (1 + motion.smooth08 * 0.20)
    readonly property real energyAttack: 12 * motion.cfg.auraAttack
        / (1 + motion.smooth08 * 0.18)
    readonly property real energyRelease: 3.2 * motion.cfg.auraRelease
        / (1 + motion.smooth08 * 0.16)

    readonly property bool sounding: motion.sourceSounding || motion.activity > 0.02
    readonly property bool demoing: motion.demo && !motion.sourceSounding
    property real demoTime: 0
    readonly property bool ambient: motion.cfg.idleWave
    readonly property real fade: motion.ambient ? 1
        : Math.max(0, Math.min(1, (motion.activity - 0.02) / 0.25))
    property bool idleSettled: false
    readonly property bool animating: motion.sourceSounding || motion.demoing
        || motion.activity > 0.02 || motion.energy > 0.004
        || (motion.ambient && !motion.idleSettled)

    // El latido de preview como espectro de 32 bandas: un oleaje, un golpe en
    // graves cada 0.6 s y un destello en agudos.
    function demoLevels() {
        var t = motion.demoTime;
        var kick = Math.pow(Math.max(0, Math.cos(t * Math.PI / 0.6)), 6);
        var out = new Array(32);
        for (var i = 0; i < 32; i++) {
            var x = i / 31;
            out[i] = Math.max(0.03, Math.min(1,
                0.3 + 0.28 * Math.sin(t * 1.3 + x * 5.2) * Math.sin(t * 0.7 + x * 2.1)
                + kick * Math.max(0, 1 - x * 2.2) * 0.45
                + 0.1 * Math.abs(Math.sin(t * 6.1 + i * 1.7))));
        }
        return out;
    }

    VizItem { id: fallbackCfg }

    Timer {
        id: ticker
        interval: Math.max(1, Math.round(1000 / Math.max(1,
            motion.sourceSounding || motion.demoing
                ? motion.fpsCap : Math.max(20, motion.fpsCap / 2))))
        running: motion.active && motion.animating
        repeat: true
        property real last: 0
        onRunningChanged: if (!ticker.running) ticker.last = 0;
        onTriggered: {
            var now = Date.now();
            var asked = ticker.interval / 1000;
            var raw = ticker.last > 0 ? (now - ticker.last) / 1000 : asked;
            ticker.last = now;
            if (!isFinite(raw) || raw <= 0)
                raw = asked;
            if (motion.govOn)
                motion.governor(raw, asked);
            motion.tick(Math.max(0, Math.min(0.05, raw)));
        }
    }

    function governor(raw, asked) {
        if (raw > asked * 4)
            return;
        var ratio = Math.min(3, asked > 0 ? raw / asked : 1);
        motion.govOverrun += (ratio - motion.govOverrun) * 0.1;
        var now = Date.now();
        if (now - motion.govSince < 2500)
            return;
        if (motion.govOverrun > 1.6 && motion.govTier < 2) {
            motion.govTier += 1;
            motion.govSince = now;
        } else if (motion.govOverrun < 1.15 && motion.govTier > 0) {
            motion.govTier -= 1;
            motion.govSince = now;
        }
    }

    function tick(dt) {
        motion.dt = dt;
        var goal = motion.sourceSounding || motion.demoing ? 1 : 0;
        if (goal > 0)
            motion.idleSettled = false;
        if (motion.demoing)
            motion.demoTime += dt;
        motion.activity += (goal - motion.activity)
            * (1 - Math.exp(-dt / (goal > motion.activity ? 0.05 : 1.1)));

        var source = motion.demoing ? motion.demoLevels() : motion.sourceLevels;
        if (!source)
            source = [];
        var driven = new Array(source.length);
        for (var s = 0; s < source.length; s++) {
            driven[s] = Math.min(1, Math.pow(Math.max(0, Number(source[s]) || 0), 0.72)
                * motion.cfg.gain);
        }
        var shaped = AuraMath.applyProfile(driven,
                                           motion.cfg.auraProfile,
                                           motion.cfg.auraAccent);
        var raw = AuraMath.sectors(shaped);
        var eased = new Array(motion.sectors);
        for (var i = 0; i < motion.sectors; i++) {
            var from = (motion.held && i < motion.held.length) ? motion.held[i] : 0;
            eased[i] = AuraMath.follow(from, raw[i], dt,
                                       motion.attackRate, motion.releaseRate);
        }
        motion.held = eased;

        // Un pase de contraste sobre el reparto del frame y la energía
        // ponderada.
        var f = AuraMath.frame(eased);
        motion.bands = f.levels;

        // Los picos siguen a los sectores vivos y sólo caen: un golpe se queda
        // dibujado mientras la cresta pasa de largo.
        var pk = motion.peaks;
        var np = new Array(motion.sectors);
        var peakRate = 2.1 * motion.cfg.auraRelease / (1 + motion.smooth08 * 0.14);
        for (var p = 0; p < motion.sectors; p++) {
            var pc = (pk && p < pk.length) ? pk[p] - dt * peakRate : 0;
            np[p] = f.levels[p] > pc ? f.levels[p] : Math.max(0, pc);
        }
        motion.peaks = np;

        motion.energy = AuraMath.follow(motion.energy, f.energy, dt,
                                        motion.energyAttack, motion.energyRelease);
        var rise = Math.max(0, motion.energy - motion.prevEnergy);
        motion.prevEnergy = motion.energy;
        motion.onset = AuraMath.follow(motion.onset, Math.min(1, rise * 7.5), dt, 28, 4.8);

        // El pulso sigue a los graves sostenidos y a los transitorios,
        // deliberadamente más rápido que la envolvente del campo, para que la
        // corriente se lea musical y no sólo oscile.
        var bass = Math.max(f.levels[0] || 0, f.levels[1] || 0);
        motion.pulse = AuraMath.follow(motion.pulse,
            Math.min(1, bass * 0.72 + motion.energy * 0.42 + motion.onset * 0.88),
            dt, 18, 5.2);

        if (motion.sourceSounding || motion.demoing || (motion.ambient && !motion.idleSettled)) {
            motion.phase = (motion.phase + dt * motion.cfg.auraMotionSpeed
                * (0.055 + (motion.ambient ? motion.cfg.auraIdleMotion : 0) * 0.035
                   + motion.energy * 0.075 + motion.onset * 0.12)) % 1;
        }

        var maxBand = 0;
        for (var b = 0; b < f.levels.length; b++)
            maxBand = Math.max(maxBand, f.levels[b]);
        if (!motion.sourceSounding && !motion.demoing && motion.activity < 0.003
                && motion.energy < 0.002 && motion.pulse < 0.002
                && motion.onset < 0.002 && maxBand < 0.002) {
            motion.idleSettled = true;
        }
    }

    // Un Timer parado debe dejar un campo de reposo, no el último frame de la
    // música.
    onAnimatingChanged: if (!motion.animating) {
        motion.energy = 0;
        motion.pulse = 0;
        motion.onset = 0;
        motion.prevEnergy = 0;
        motion.peaks = [];
        motion.held = [];
        // Con idleWave apagado el Timer puede parar por energía antes de que
        // la actividad llegue a 0.02: se fuerza el fundido a cero para no
        // dejar un último frame translúcido congelado.
        if (!motion.ambient)
            motion.activity = 0;
    }

    onAmbientChanged: motion.idleSettled = false
    onFpsChanged: motion.idleSettled = false

    onGovOnChanged: if (!motion.govOn) {
        motion.govTier = 0;
        motion.govOverrun = 1;
    }
}

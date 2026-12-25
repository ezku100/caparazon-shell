pragma ComponentBehavior: Bound
import QtQuick
import "lib/spectrum.js" as SpectrumMath

/*
  Movimiento del espectro: las bandas de cava que llegan de VisualizerFeed se
  convierten en niveles suavizados, picos que caen, una señal de "hay música"
  y un giro. Aquí no se sabe qué aspecto tiene cada estilo.

  Adaptado de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
  shell/quickshell/shell/modules/visualizer/Motion.qml. Caparazón Shell es
  GPL-3.0; ver docs/visualizer-ryoku.md.

  Un único Timer lo mueve a los fps configurados (30/45/60) en vez de vsync.
  En silencio pasa brevemente a la onda de reposo si idleWave está activado y
  después se para dejándola quieta; si idleWave está apagado, se desvanece.
  El governor adaptativo baja el ritmo vivo si hay sobrecarga sostenida sin
  quitar efectos.
*/
Item {
    id: motion

    // El aspecto que se dibuja; sólo el estilo `line` lee una onda en vez de
    // barras, pero comparte la misma fuente de bandas de Caparazón.
    property string style: "bars"
    property bool active: true
    // En silencio, el preview toca un ritmo inventado (para probar/colocar).
    property bool demo: false

    // Ajustes de la instancia normalizados. Si no llega o es nulo se usa una
    // instancia neutra para que los bindings y el Timer no lean de null.
    property VizItem cfg: fallbackCfg
    onCfgChanged: if (!motion.cfg) motion.cfg = fallbackCfg

    // Fuente de audio (0..1) y si el frame trae señal. Los aporta
    // VisualizerFeed desde waves.json. Para `line`, sourceWaveform trae las
    // muestras -1..1 de la onda real capturada; si aún no está lista se
    // conserva la traza sintética de respaldo.
    property var sourceLevels: []
    property bool sourceSounding: false
    property var sourceWaveform: []
    property bool sourceWaveSounding: false
    property bool sourceWaveReady: false
    property int fps: 60
    property bool adaptive: true

    readonly property bool scope: motion.style === "line"
    readonly property int bands: motion.scope
        ? Math.max(16, Math.min(128, motion.cfg.bars * 2))
        : Math.max(4, Math.min(128, motion.cfg.bars))

    // --- salidas -----------------------------------------------------------
    property var levels: []
    property var peaks: []
    readonly property real energy: motion.maxLevel
    // Fundido maestro. Con la onda de reposo apagada, la imagen se apaga con
    // la actividad para que un aspecto de línea base fija (el anillo, el orbe)
    // desaparezca en silencio en vez de congelarse al parar el Timer.
    readonly property real fade: motion.wantIdleWave ? 1
        : Math.max(0, Math.min(1, (motion.activity - 0.02) / 0.25))
    property real spinDeg: 0
    property real phase: 0

    property real activity: 0
    property real idlePhase: 0
    property real maxLevel: 0
    property var scopeHeld: []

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

    readonly property bool sounding: motion.sourceSounding || motion.activity > 0.02
    readonly property bool demoing: motion.demo && !motion.sourceSounding
    property real demoTime: 0
    readonly property bool wantIdleWave: motion.cfg.idleWave
    readonly property bool wantSpin: motion.cfg.spin !== 0
    readonly property bool wantPeaks: motion.style === "sparks"
        || (motion.cfg.peaks && motion.cfg.peaksApply)
    property bool idleSettled: false
    readonly property bool animating: motion.sourceSounding || motion.demoing
        || motion.activity > 0.02
        || (motion.wantIdleWave ? !motion.idleSettled : motion.maxLevel > 0.004)
    readonly property bool foldBands: motion.cfg.mirror && motion.cfg.mirrorApplies

    function rawLevel(i, levels) {
        if (motion.demoing)
            return motion.demoLevel(i);
        var l = levels !== undefined ? levels : motion.sourceLevels;
        var s = SpectrumMath.srcIndex(i, motion.bands, motion.foldBands);
        var v = (l && s < l.length) ? l[s] : 0;
        return Math.min(1, Math.pow(Math.max(0, Number(v) || 0), 0.72) * motion.cfg.gain);
    }
    function idleLevel(i) {
        return 0.012 + 0.02 * (0.5 + 0.5 * Math.sin(
            SpectrumMath.srcIndex(i, motion.bands, motion.foldBands) * 0.4 + motion.idlePhase));
    }
    // Latido de preview: un oleaje lento, un golpe cada 0.6 s que cae en los
    // graves y un destello en agudos.
    function demoKick() {
        return Math.pow(Math.max(0, Math.cos(motion.demoTime * Math.PI / 0.6)), 6);
    }
    function demoLevel(i) {
        var x = SpectrumMath.srcIndex(i, motion.bands, motion.foldBands)
            / Math.max(1, motion.bands - 1);
        var t = motion.demoTime;
        var body = 0.3 + 0.28 * Math.sin(t * 1.3 + x * 5.2) * Math.sin(t * 0.7 + x * 2.1);
        var bass = motion.demoKick() * Math.max(0, 1 - x * 2.2) * 0.45;
        var shimmer = 0.1 * Math.abs(Math.sin(t * 6.1 + i * 1.7));
        return Math.max(0.03, Math.min(1, body + bass + shimmer));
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
        // Una parada deja `last` obsoleto: el primer tick tras reanudar
        // contaría todo el hueco congelado como un frame y dispararía el
        // governor. Esa primera muesca se resiembra.
        onRunningChanged: if (!ticker.running) ticker.last = 0;
        onTriggered: {
            var now = Date.now();
            var asked = ticker.interval / 1000;
            var raw = ticker.last > 0 ? (now - ticker.last) / 1000 : asked;
            ticker.last = now;
            // Un reloj que retrocede o un tick duplicado no puede producir un
            // dt negativo (que invertiría el suavizado); un hueco enorme se
            // filtra en governor y se limita en tick.
            if (!isFinite(raw) || raw <= 0)
                raw = asked;
            if (motion.govOn)
                motion.governor(raw, asked);
            motion.tick(Math.max(0, Math.min(0.05, raw)));
        }
    }

    // Sube y baja escalones sobre una media lenta de la sobrecarga, con una
    // permanencia mínima para que un tirón suelto no cambie de nivel y el
    // nivel no pueda oscilar.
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
        var goal = motion.sourceSounding || motion.demoing ? 1 : 0;
        if (goal > 0)
            motion.idleSettled = false;
        if (motion.demoing)
            motion.demoTime += dt;
        motion.activity += (goal - motion.activity)
            * (1 - Math.exp(-dt / (goal > motion.activity ? 0.05 : 1.1)));
        if (motion.wantIdleWave && motion.sourceSounding)
            motion.idlePhase += dt * (Math.PI * 2 / 6);
        if (motion.sourceSounding || motion.demoing || motion.activity > 0.02)
            motion.phase += dt;
        if (motion.wantSpin && (motion.sourceSounding || motion.demoing))
            motion.spinDeg = (motion.spinDeg + dt * motion.cfg.spin) % 360;

        if (motion.scope) {
            motion.stepScope(dt);
            return;
        }

        var n = motion.bands;
        var prev = motion.levels;
        var idleAmt = motion.wantIdleWave ? (1 - motion.activity) : 0;
        // smoothing alarga la caída y un poco el ataque.
        var decay = 0.06 + 0.20 * motion.cfg.smoothing;
        var attack = 0.035 + 0.02 * motion.cfg.smoothing;
        var levels = motion.demoing ? null : motion.sourceLevels;
        var out = new Array(n);
        var mx = 0;
        var maxDelta = 0;
        for (var i = 0; i < n; i++) {
            var target = motion.activity * motion.rawLevel(i, levels)
                + idleAmt * motion.idleLevel(i);
            var cur = (prev && i < prev.length) ? prev[i] : 0;
            out[i] = SpectrumMath.ease(cur, target, dt, attack, decay);
            maxDelta = Math.max(maxDelta, Math.abs(out[i] - target));
            if (out[i] > mx)
                mx = out[i];
        }
        motion.levels = out;
        motion.maxLevel = mx;

        if (motion.wantPeaks) {
            var pk = motion.peaks;
            var np = new Array(n);
            for (var p = 0; p < n; p++) {
                var pc = (pk && p < pk.length) ? pk[p] - dt * 0.5 : 0;
                np[p] = out[p] > pc ? out[p] : Math.max(0, pc);
            }
            motion.peaks = np;
        } else if (motion.peaks && motion.peaks.length) {
            motion.peaks = [];
        }

        if (!motion.sourceSounding && !motion.demoing && motion.activity < 0.003
                && motion.wantIdleWave && maxDelta < 0.0005) {
            var rest = new Array(n);
            for (var r = 0; r < n; r++)
                rest[r] = motion.idleLevel(r);
            motion.levels = rest;
            motion.peaks = [];
            motion.idleSettled = true;
        }
    }

    // La captura de onda del backend (caparazon-spectrumfeed --wave) entrega
    // muestras -1..1; se pliegan al número de bandas, se normalizan contra un
    // pico que decae (como cava) y se centran en 0.5, la ranura que lee el
    // shader. Si la captura no está disponible se usa una traza sintética con
    // las bandas de cava para que `line` nunca quede vacío.
    property real scopePeak: 0.15

    function restScope() {
        var flat = new Array(motion.bands);
        for (var f = 0; f < motion.bands; f++)
            flat[f] = 0.5;
        motion.levels = flat;
        motion.scopeHeld = new Array(motion.bands);
        for (var s = 0; s < motion.bands; s++)
            motion.scopeHeld[s] = 0;
        motion.maxLevel = 0;
        motion.peaks = [];
    }

    function stepScope(dt) {
        var n = motion.bands;
        if (motion.demoing) {
            var t = motion.demoTime;
            var amp = 0.35 + 0.45 * motion.demoKick();
            var trace = new Array(n);
            for (var d = 0; d < n; d++) {
                var x = d / Math.max(1, n - 1);
                var window = Math.sin(Math.PI * x);
                trace[d] = SpectrumMath.scopeMap(window * amp
                    * (0.7 * Math.sin(t * 5 + x * 13) + 0.3 * Math.sin(t * 9.4 + x * 31)));
            }
            motion.levels = trace;
            motion.maxLevel = amp;
            return;
        }

        // Onda real del monitor cuando el backend ya publicó un frame vivo.
        if (motion.sourceWaveReady) {
            var wav = motion.sourceWaveform;
            if (!motion.sourceWaveSounding || !wav || wav.length < 2) {
                motion.restScope();
                if (!motion.sourceSounding && motion.activity < 0.003)
                    motion.idleSettled = true;
                return;
            }
            var folded = SpectrumMath.resample(wav, n);
            var framePeak = 0;
            for (var j = 0; j < n; j++) {
                var m = Math.abs(Number(folded[j]) || 0);
                if (m > framePeak)
                    framePeak = m;
            }
            motion.scopePeak = Math.max(framePeak, motion.scopePeak - dt * 0.25);
            var norm = motion.cfg.gain / Math.max(0.02, motion.scopePeak);
            var traceOut = new Array(n);
            var traceMax = 0;
            for (var k = 0; k < n; k++) {
                var v = Math.tanh((Number(folded[k]) || 0) * norm * 0.9);
                traceOut[k] = SpectrumMath.scopeMap(v);
                var absValue = Math.abs(v);
                if (absValue > traceMax)
                    traceMax = absValue;
            }
            motion.scopeHeld = [];
            motion.levels = traceOut;
            motion.maxLevel = traceMax;
            if (motion.wantPeaks) {
                var tracePk = motion.peaks;
                var traceNp = new Array(n);
                for (var tp = 0; tp < n; tp++) {
                    var tracePc = (tracePk && tp < tracePk.length)
                        ? tracePk[tp] - dt * 0.5 : 0;
                    traceNp[tp] = traceOut[tp] > tracePc
                        ? traceOut[tp] : Math.max(0, tracePc);
                }
                motion.peaks = traceNp;
            } else if (motion.peaks && motion.peaks.length) {
                motion.peaks = [];
            }
            return;
        }

        // Respaldo: traza sintética a partir de las bandas de cava.
        var src = SpectrumMath.resample(motion.sourceLevels, n);
        var prev = motion.scopeHeld;
        var idleAmt = motion.wantIdleWave ? (1 - motion.activity) : 0;
        var decay = 0.06 + 0.20 * motion.cfg.smoothing;
        var attack = 0.035 + 0.02 * motion.cfg.smoothing;
        var held = new Array(n);
        var out = new Array(n);
        var mx = 0;
        var maxDelta = 0;
        for (var i = 0; i < n; i++) {
            var raw = Math.min(1, Math.pow(Math.max(0, Number(src[i]) || 0), 0.72)
                * motion.cfg.gain);
            var target = motion.activity * raw + idleAmt * motion.idleLevel(i) * 1.6;
            var cur = (prev && i < prev.length) ? prev[i] : 0;
            held[i] = SpectrumMath.ease(cur, target, dt, attack, decay);
            maxDelta = Math.max(maxDelta, Math.abs(held[i] - target));
            var wobble = Math.sin(i * 0.62 + motion.phase * 3.0) * 0.65
                + Math.sin(i * 1.37 - motion.phase * 2.1) * 0.35;
            out[i] = SpectrumMath.scopeMap(wobble * held[i] * 0.95);
            if (held[i] > mx)
                mx = held[i];
        }
        motion.scopeHeld = held;
        motion.levels = out;
        motion.maxLevel = mx;
        if (!motion.sourceSounding && !motion.demoing && motion.activity < 0.003
                && motion.wantIdleWave && maxDelta < 0.0005)
            motion.idleSettled = true;
        if (motion.wantPeaks) {
            var pk = motion.peaks;
            var np = new Array(n);
            for (var p = 0; p < n; p++) {
                var pc = (pk && p < pk.length) ? pk[p] - dt * 0.5 : 0;
                np[p] = held[p] > pc ? held[p] : Math.max(0, pc);
            }
            motion.peaks = np;
        } else if (motion.peaks && motion.peaks.length) {
            motion.peaks = [];
        }
    }

    // Un Timer parado debe dejar una imagen de reposo, no el último frame de la
    // música.
    onAnimatingChanged: if (!motion.animating) {
        motion.maxLevel = 0;
        if (motion.peaks && motion.peaks.length)
            motion.peaks = [];
        if (motion.scope)
            motion.restScope();
    }
    onBandsChanged: {
        if (motion.scope)
            motion.restScope();
        else
            motion.levels = [];
        motion.peaks = [];
        motion.scopeHeld = [];
        // Cambiar de estilo o de número de bandas con el Timer ya asentado
        // debe regenerar la onda de reposo en vez de dejar el lienzo vacío.
        motion.idleSettled = false;
    }
    onScopeChanged: if (motion.scope && !motion.animating) motion.restScope()
    onSourceWaveSoundingChanged: motion.idleSettled = false
    onFoldBandsChanged: motion.idleSettled = false
    Component.onCompleted: if (motion.scope) motion.restScope()
    onWantIdleWaveChanged: motion.idleSettled = false
    onFpsChanged: motion.idleSettled = false

    // Apagar el governor no debe dejar latente un tope viejo: volver a
    // encender la calidad adaptativa empieza limpio a los fps completos.
    onGovOnChanged: if (!motion.govOn) {
        motion.govTier = 0;
        motion.govOverrun = 1;
    }
}

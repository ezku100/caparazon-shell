// Matemática de bandas del estilo `aura`: pliega el espectro en doce
// sectores, los pondera por perfil de frecuencias, deriva su energía y suaviza
// con ataque/caída asimétricos.
//
// Adaptada de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
// ui/lib/aura.js (a su vez portado del visualizador orgánico de bordes de
// iNiR, también GPL-3.0). Ver docs/visualizer-ryoku.md. Sin imports de QML:
// se prueba con node y la comparten AuraMotion y los tests.

// Una de las seis ponderaciones fijas del eje de frecuencias (0..1, graves a
// agudos): cuánto cuenta una banda en esa posición para el campo.
function clamp01(value, fallback) {
    var n = Number(value);
    if (!isFinite(n))
        n = (fallback === undefined) ? 0 : fallback;
    return Math.max(0, Math.min(1, n));
}

function profileWeight(name, x) {
    var p = clamp01(x, 0);
    if (name === "bass")
        return 0.44 + 1.86 * Math.exp(-4.2 * p);
    if (name === "warm")
        return 1.82 - 1.08 * p;
    if (name === "vocal") {
        var d = (p - 0.46) / 0.17;
        return 0.48 + 1.72 * Math.exp(-d * d);
    }
    if (name === "treble")
        return 0.44 + 1.86 * Math.pow(p, 1.75);
    if (name === "smile")
        return 0.52 + 1.56 * Math.pow(Math.abs(p - 0.5) * 2, 1.45);
    return 1;
}

// Mezcla una parte (`strength`, 0..1) de la inclinación del perfil en los
// niveles: 0 deja el espectro intacto y 1 aplica el perfil puro.
function applyProfile(levels, name, strength) {
    if (!levels || !levels.length)
        return levels;
    var s = Number(strength);
    var apply = name !== "flat" && s > 0;
    if (!apply) {
        // Sin perfil, si los niveles ya son finitos se devuelve la misma
        // referencia (camino caliente); si no, se sanea en una copia.
        var clean = true;
        for (var c = 0; c < levels.length; c++) {
            if (!isFinite(Number(levels[c]))) {
                clean = false;
                break;
            }
        }
        if (clean)
            return levels;
    }
    if (apply)
        s = Math.max(0, Math.min(1, s));
    var out = new Array(levels.length);
    for (var i = 0; i < levels.length; i++) {
        var w = apply
            ? profileWeight(name, levels.length > 1 ? i / (levels.length - 1) : 0.5)
            : 1;
        var v = Number(levels[i]);
        if (!isFinite(v))
            v = 0;
        out[i] = Math.max(0, v * (1 + (w - 1) * (apply ? s : 0)));
    }
    return out;
}

// Pliega `levels` en doce sectores iguales. Cada sector toma la media y el
// máximo de su tramo, los mezcla hacia el máximo y eleva el resultado con una
// potencia suave para que la música baja también mueva el campo.
function sectors(levels) {
    var n = 12;
    var out = new Array(n);
    var m = (levels && typeof levels.length === "number")
        ? Math.max(0, Math.floor(Number(levels.length) || 0)) : 0;
    if (m === 0) {
        for (var z = 0; z < n; z++)
            out[z] = 0;
        return out;
    }
    for (var i = 0; i < n; i++) {
        var from = Math.max(0, Math.min(m - 1, Math.floor(m * i / n)));
        var to = Math.max(from + 1, Math.min(m, Math.ceil(m * (i + 1) / n)));
        var total = 0, peak = 0, count = 0;
        for (var j = from; j < to; j++) {
            var level = clamp01(levels[j], 0);
            total += level;
            count += 1;
            if (level > peak)
                peak = level;
        }
        var avg = count > 0 ? total / count : 0;
        out[i] = Math.pow(Math.min(1, avg * 0.66 + peak * 0.54), 0.68);
    }
    return out;
}

// Pase de contraste sobre los sectores crudos: reparte cada sector frente al
// mínimo y máximo del frame y mezcla parte de ese contraste según lo fuerte
// que suene el frame. Sin él una pista suave mueve todos los sectores igual y
// el campo se ve como una sola mancha. La energía pondera los sectores graves,
// que el shader lee como motores del campo.
function frame(raw) {
    var n = (raw && typeof raw.length === "number")
        ? Math.max(0, Math.floor(Number(raw.length) || 0)) : 0;
    var values = new Array(n);
    var min = 1, max = 0, sum = 0;
    for (var k = 0; k < n; k++)
        values[k] = clamp01(raw[k], 0);
    if (n === 0)
        return { levels: [], energy: 0, max: 0 };
    for (var i = 0; i < n; i++) {
        if (values[i] < min) min = values[i];
        if (values[i] > max) max = values[i];
        sum += values[i] * (1.35 - (i / (n - 1 || 1)) * 0.55);
    }
    var energy = Math.max(0, Math.min(1, sum / 9.6));
    var spread = Math.max(0.10, max - min);
    var activity = Math.max(0, Math.min(1, Math.pow(max, 0.72) * 1.16));
    var levels = new Array(n);
    for (var j = 0; j < n; j++) {
        var contrast = Math.max(0, Math.min(1, (values[j] - min) / spread));
        levels[j] = Math.max(0, Math.min(1,
            values[j] * 0.34 + contrast * activity * 0.76));
    }
    return { levels: levels, energy: energy, max: max };
}

// Seguimiento de un polo con tasas de ataque y caída distintas, el paso
// independiente de los fps que usa el movimiento orgánico de iNiR: los
// transitorios suben de golpe y el resto se hunde suave.
function follow(cur, target, dt, attack, release) {
    function finite(value, fallback) {
        var n = Number(value);
        return isFinite(n) ? n : fallback;
    }
    cur = finite(cur, 0);
    target = finite(target, 0);
    dt = Math.max(0, finite(dt, 0));
    var up = Math.max(0, finite(attack, 0));
    var down = Math.max(0, finite(release, 0));
    var rate = target > cur ? up : down;
    if (!(rate > 0))
        return cur;
    return cur + (target - cur) * (1 - Math.exp(-dt * rate));
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = { profileWeight, applyProfile, sectors, frame, follow };
}

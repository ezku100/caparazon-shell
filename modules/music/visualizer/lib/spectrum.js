// Lógica pura de las bandas del visualizador de audio de fondo.
//
// Adaptada de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
// ui/lib/spectrum.js. Caparazón Shell es también GPL-3.0; el crédito y el
// alcance del port están en docs/visualizer-ryoku.md.
//
// Sin imports de QML ni estado: se prueba con node desde
// tests/test_visualizer_ryoku_math.py y la usan tanto el motor portado como
// los tests de geometría. El guard de module.exports deja que node la cargue
// igual que QML.

// Espeja el orden de las bandas alrededor del centro: los graves salen por
// los dos extremos (efecto de espectro centrado clásico).
function srcIndex(i, bands, mirror) {
    if (!mirror)
        return i;
    var c = Math.floor(bands / 2);
    return Math.max(0, Math.min(bands - 1, Math.abs(i - c)));
}

// Suavizado de un polo hacia `target` durante `dt` segundos. Un ataque corto
// deja que la banda salte en un golpe y una caída más larga la deja bajar
// suave. k = 1 - e^(-dt/tau) hace el paso independiente de los fps.
function ease(cur, target, dt, attack, decay) {
    var tau = target > cur ? attack : decay;
    var k = 1 - Math.exp(-dt / tau);
    return cur + (target - cur) * k;
}

// Límites [lo, hi] normalizados de un tramo que se apoya en un borde.
function spanBounds(align, span) {
    var s = Math.max(0, Math.min(1, span));
    var lo;
    if (align === "start")
        lo = 0;
    else if (align === "end")
        lo = 1 - s;
    else
        lo = (1 - s) / 2;
    lo = Math.max(0, Math.min(1, lo));
    return { lo: lo, hi: Math.max(0, Math.min(1, lo + s)) };
}

// Reparte `src` en exactamente `n` tramos. Al reducir promedia cada tramo
// contiguo para no perder muestras; al ampliar interpola linealmente entre
// vecinos para que una fuente corta llene los `n` huecos con suavidad.
function resample(src, n) {
    var out = new Array(n);
    var m = (src && typeof src.length === "number") ? src.length : 0;
    if (m === 0) {
        for (var z = 0; z < n; z++)
            out[z] = 0;
        return out;
    }
    if (m >= n) {
        for (var i = 0; i < n; i++) {
            var a = Math.floor(i * m / n);
            var b = Math.max(a + 1, Math.floor((i + 1) * m / n));
            var sum = 0;
            for (var j = a; j < b; j++)
                sum += Number(src[j]) || 0;
            out[i] = sum / (b - a);
        }
    } else {
        for (var k = 0; k < n; k++) {
            var t = (n === 1) ? 0 : k * (m - 1) / (n - 1);
            var loI = Math.floor(t);
            var hiI = Math.min(m - 1, loI + 1);
            var f = t - loI;
            var left = Number(src[loI]) || 0;
            var right = Number(src[hiI]) || 0;
            out[k] = left * (1 - f) + right * f;
        }
    }
    return out;
}

// De -1..1 a la ranura 0..1 que dibuja el shader: el silencio (0) cae en la
// línea central 0.5 y el trazo oscila a ambos lados.
function scopeMap(v) {
    return Math.max(0, Math.min(1, 0.5 + 0.5 * v));
}

// Convierte los bytes 0..255 que publica caparazon-spectrumfeed en niveles 0..1.
// Acepta cualquier colección con length (Array o QVariantList de Quickshell).
function levelsFromBytes(source) {
    var length = (source && typeof source.length === "number")
        ? Math.floor(source.length) : 0;
    var out = new Array(length);
    var peak = 0;
    for (var i = 0; i < length; i++) {
        var value = Number(source[i]);
        if (!isFinite(value))
            value = 0;
        value = Math.max(0, Math.min(255, value)) / 255;
        out[i] = value;
        if (value > peak)
            peak = value;
    }
    return { levels: out, peak: peak };
}

// Compatibilidad con el módulo original: `drop` no se usa en el motor nuevo,
// pero se conserva una función pura para tests de integración si hace falta.
function clamp01(value) {
    var n = Number(value);
    if (!isFinite(n))
        return 0;
    return Math.max(0, Math.min(1, n));
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = { srcIndex, ease, spanBounds, resample, scopeMap,
                       levelsFromBytes, clamp01 };
}

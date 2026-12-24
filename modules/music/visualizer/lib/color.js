// Utilidades puras de color para el visualizador: hex de configuración,
// mezcla de rampas y aclarado/oscurecido sin depender de constantes de QML.
//
// Los colores personalizados se guardan como cadenas #rrggbb (como en Ryoku),
// pero la paleta por defecto sale de Theme.m3Primary/m3Tertiary/m3Secondary
// en QML; aquí no hay ningún color fijo de paleta. Se prueba con node.

function normalizeHex(hex) {
    var t = ("" + (hex === undefined || hex === null ? "" : hex)).trim();
    if (t.length > 0 && t[0] !== "#")
        t = "#" + t;
    if (/^#[0-9a-fA-F]{3}$/.test(t))
        t = "#" + t[1] + t[1] + t[2] + t[2] + t[3] + t[3];
    return /^#[0-9a-fA-F]{6}$/.test(t) ? t.toLowerCase() : "";
}

function isValidHex(hex) {
    return /^#[0-9a-fA-F]{6}$/.test("" + (hex || ""));
}

function parseHex(hex) {
    var t = normalizeHex(hex);
    if (t === "")
        return null;
    return {
        r: parseInt(t.slice(1, 3), 16) / 255,
        g: parseInt(t.slice(3, 5), 16) / 255,
        b: parseInt(t.slice(5, 7), 16) / 255,
        a: 1
    };
}

function clampChannel(v) {
    var n = Number(v);
    if (!isFinite(n))
        return 0;
    return Math.max(0, Math.min(1, n));
}

function channel(c, key) {
    var n = Number(c && c[key]);
    return isFinite(n) ? n : 0;
}

function mix(a, b, t) {
    var f = Number(t);
    if (!isFinite(f))
        f = 0;
    f = Math.max(0, Math.min(1, f));
    return {
        r: clampChannel(channel(a, "r") * (1 - f) + channel(b, "r") * f),
        g: clampChannel(channel(a, "g") * (1 - f) + channel(b, "g") * f),
        b: clampChannel(channel(a, "b") * (1 - f) + channel(b, "b") * f),
        a: 1
    };
}

// Equivalente aproximado de Qt.lighter(color, factor): multiplica los canales
// y recorta a 1. Se evita Qt.lighter en QML para respetar la regla de que
// esas llamadas sólo toquen tokens Theme.*.
function lighter(c, factor) {
    var f = Number(factor);
    if (!isFinite(f) || f <= 0)
        f = 1;
    return {
        r: clampChannel(channel(c, "r") * f),
        g: clampChannel(channel(c, "g") * f),
        b: clampChannel(channel(c, "b") * f),
        a: 1
    };
}

// Equivalente aproximado de Qt.darker(color, factor): divide los canales
// entre factor y recorta a 1.
function darker(c, factor) {
    var f = Number(factor);
    if (!isFinite(f) || f <= 0)
        f = 1;
    return {
        r: clampChannel(channel(c, "r") / f),
        g: clampChannel(channel(c, "g") / f),
        b: clampChannel(channel(c, "b") / f),
        a: 1
    };
}

// Rampa de n paradas entre dos colores.
function rampFromTwo(c0, c1, n) {
    var count = Number(n);
    if (!isFinite(count))
        count = 8;
    count = Math.max(1, Math.min(64, Math.round(count)));
    var out = new Array(count);
    for (var i = 0; i < count; i++) {
        var t = count > 1 ? i / (count - 1) : 0;
        out[i] = mix(c0, c1, t);
    }
    return out;
}

// Un solo color fijado: camina de algo más oscuro en graves a más claro en
// agudos sin salirse del tono, igual que la rampa de color fijo de Ryoku.
function walk(base, n, amount) {
    var count = Number(n);
    if (!isFinite(count))
        count = 8;
    count = Math.max(1, Math.min(64, Math.round(count)));
    var span = (amount === undefined) ? 0.36 : Number(amount);
    if (!isFinite(span))
        span = 0.36;
    var out = new Array(count);
    for (var i = 0; i < count; i++) {
        var t = count > 1 ? i / (count - 1) : 0.5;
        var f = 1 + (t - 0.5) * span;
        if (!(f > 0))
            f = 0.001;
        out[i] = f >= 1 ? lighter(base, f) : darker(base, 1 / f);
    }
    return out;
}

function triadFromBase(base) {
    return [darker(base, 1.25), base, lighter(base, 1.25)];
}

function hexOf(color) {
    if (!color)
        return "";
    function part(v) {
        var s = Math.max(0, Math.min(255, Math.round(clampChannel(v) * 255)))
            .toString(16);
        return s.length === 1 ? "0" + s : s;
    }
    return "#" + part(color.r) + part(color.g) + part(color.b);
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = { normalizeHex, isValidHex, parseHex, mix, lighter, darker,
                       rampFromTwo, walk, triadFromBase, hexOf };
}

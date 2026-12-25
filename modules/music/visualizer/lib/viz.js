// Catálogo y reglas puras del visualizador de audio de fondo de Caparazón.
//
// Los 16 estilos y qué controles aplican a cada uno vienen del catálogo de
// Ryoku (ui/Singletons/VizStyles.qml, VisualizerOptions.qml y VizItem.qml,
// GPL-3.0; ver docs/visualizer-ryoku.md). Aquí se traducen al español y se
// centralizan para que la UI, la persistencia y los tests lean la misma
// verdad. Sin colores fijos ni imports de QML: se prueba con node.

var styles = [
    { key: "bars", label: "Barras", kind: "edge",
      note: "Columnas redondeadas con degradado a lo largo, brillo y topes de pico opcionales." },
    { key: "split", label: "Espejo", kind: "edge",
      note: "Barras reflejadas arriba y abajo del eje, el clásico espectro centrado." },
    { key: "dots", label: "Puntos", kind: "edge",
      note: "Discos del tamaño del nivel, cada uno con un rastro tenue hasta la base." },
    { key: "segments", label: "Segmentos", kind: "edge",
      note: "Celdas cuantizadas apiladas por banda, más brillantes hacia arriba." },
    { key: "wave", label: "Onda", kind: "edge",
      note: "Área rellena suave con un borde superior iluminado." },
    { key: "ribbon", label: "Cinta", kind: "edge",
      note: "Tres ondas translúcidas desfasadas, una aurora." },
    { key: "curtain", label: "Cortina", kind: "edge",
      note: "Onda corta colgando del borde de la caja, iluminada donde lo toca." },
    { key: "line", label: "Línea", kind: "edge",
      note: "Trazo de osciloscopio con núcleo brillante y bordes desvanecidos." },
    { key: "helix", label: "Hélice", kind: "edge",
      note: "Dos hebras sinusoidales entrelazadas unidas por travesaños que siguen el golpe." },
    { key: "sparks", label: "Chispas", kind: "edge",
      note: "Brasas a la deriva que suben hacia chispas de pico brillantes por banda." },
    { key: "frame", label: "Marco", kind: "frame",
      note: "Barras alrededor de todo el borde de la pantalla, creciendo hacia dentro como un cuerpo." },
    { key: "radial", label: "Radial", kind: "polar",
      note: "Barras redondeadas alrededor de un anillo colocable con un centro que pulsa con los graves." },
    { key: "orb", label: "Orbe", kind: "polar",
      note: "Esfera rellena con un borde nítido iluminado y un anillo pupila que pulsa." },
    { key: "spiral", label: "Espiral", kind: "polar",
      note: "Bandas colocadas sobre una espiral de Arquímedes de vuelta y media." },
    { key: "petals", label: "Pétalos", kind: "polar",
      note: "Pétalos en estrella en capas brotando alrededor de un núcleo que pulsa." },
    { key: "aura", label: "Aura", kind: "field",
      note: "Corriente orgánica de luz fluyendo por los bordes de la pantalla." }
];

var knownStyles = styles.map(function (s) { return s.key; });

// Estilos ambientales que añadió Caparazón al visualizador anterior. Se
// conservan para no perder las preferencias guardadas con esas claves, pero
// fuera del catálogo de 16: los dibujan sus propios componentes con el
// sampler compartido.
var ambientStyles = [
    {key: "swell", label: "Oleaje",
      note: "Ola opaca con degradado, como la Marea del modo superior." },
    {key: "led", label: "LED",
      note: "Ecualizador de segmentos retro, como un Hi-Fi de los 80." },
    {key: "aurora", label: "Aurora",
      note: "Cintas de luz que ondean al ritmo de la música." },
    {key: "embers", label: "Brasas",
      note: "Brasas que ascienden, más densas cuanto más suena." },
    {key: "sparkles", label: "Destellos",
      note: "Un campo de estrellas que titila al ritmo." }
];
var ambientKeys = ambientStyles.map(function (s) { return s.key; });

// Alias de valores antiguos de Caparazón y de Ryoku:
// waves -> wave, solid -> bars, circle -> orb.
var styleAliases = { waves: "wave", solid: "bars", circle: "orb" };

function isAmbient(key) {
    return ambientKeys.indexOf("" + (key || "")) >= 0;
}

function ambientEntry(key) {
    var id = "" + (key || "");
    for (var i = 0; i < ambientStyles.length; i++) {
        if (ambientStyles[i].key === id)
            return ambientStyles[i];
    }
    return null;
}

function normalizeStyle(raw) {
    var key = "" + (raw || "bars");
    if (knownStyles.indexOf(key) >= 0)
        return key;
    if (styleAliases[key])
        return styleAliases[key];
    return "bars";
}

function styleEntry(key) {
    var id = normalizeStyle(key);
    for (var i = 0; i < styles.length; i++) {
        if (styles[i].key === id)
            return styles[i];
    }
    return styles[0];
}

function labelOf(key) {
    var ambient = ambientEntry(key);
    return ambient ? ambient.label : styleEntry(key).label;
}
function noteOf(key) {
    var ambient = ambientEntry(key);
    return ambient ? ambient.note : styleEntry(key).note;
}
function kindOf(key) {
    if (isAmbient(key))
        return "ambient";
    return styleEntry(key).kind;
}
function isPolar(key) { return kindOf(key) === "polar"; }
function isAura(key) { return normalizeStyle(key) === "aura"; }

// Qué controles aplican a cada estilo, con las mismas familias que Ryoku:
// las filas que no aplican se ocultan en la UI, no se quedan apagadas.
// `shape` (esquinas redondeadas/planas) sólo la leen los estilos que dibujan
// cápsulas o pétalos con radio de esquina; discos, orbe y espiral tienen su
// propia silueta y no deben mostrar un control que no cambia nada.
function shapeApplies(key) {
    return ["bars", "split", "segments", "helix", "sparks",
            "frame", "radial", "petals"].indexOf(normalizeStyle(key)) >= 0;
}

// El grosor sí lo leen además los puntos y el anillo del orbe.
function thicknessApplies(key) {
    var id = normalizeStyle(key);
    return shapeApplies(id) || id === "dots" || id === "orb";
}

function growApplies(key) {
    return ["bars", "split", "dots", "segments", "wave", "ribbon",
            "curtain", "line", "helix", "sparks"].indexOf(normalizeStyle(key)) >= 0;
}

function polarApplies(key) { return isPolar(key); }

function bloomApplies(key) {
    return normalizeStyle(key) !== "aura";
}

function segmentsApply(key) { return normalizeStyle(key) === "segments"; }

function reflectionApplies(key, grow) {
    // `split` ya es simétrico respecto al eje: no gasta una banda de reflejo.
    return growApplies(key) && grow === "up" && normalizeStyle(key) !== "split";
}

function peaksApply(key) {
    return ["bars", "split", "segments", "frame"].indexOf(normalizeStyle(key)) >= 0;
}

function mirrorApplies(key) {
    var id = normalizeStyle(key);
    return !isPolar(id) && id !== "aura" && id !== "frame";
}

function spinApplies(key) { return isPolar(key); }

// Límites de los ajustes (los mismos de Ryoku; auraDepth se expone en px
// reales de 24 a 600 en vez de un deslizador 0..1 sin sentido).
function clampNumber(value, low, high, fallback) {
    var n = Number(value);
    if (!isFinite(n))
        n = (fallback === undefined) ? low : Number(fallback);
    return Math.max(low, Math.min(high, n));
}

function clampInt(value, low, high, fallback) {
    return Math.round(clampNumber(value, low, high, fallback));
}

function clampBars(style, value) {
    var low = normalizeStyle(style) === "petals" ? 4 : 16;
    return clampInt(value, low, 128, 64);
}

function clampSegments(value) { return clampInt(value, 3, 24, 10); }
function clampGain(value) { return clampNumber(value, 0.5, 2, 1); }
function clampSmoothing(value) { return clampNumber(value, 0, 1, 0.5); }
function clampSpin(value) { return clampNumber(value, -30, 30, 0); }
function clampTilt(value) { return clampNumber(value, -35, 35, 0); }
function clampAngle(value) {
    var d = Number(value);
    if (!isFinite(d))
        return 0;
    d = d % 360;
    return d < 0 ? d + 360 : d;
}
function clampThickness(value) { return clampNumber(value, 0.05, 1, 0.58); }
function clampBloom(value) { return clampNumber(value, 0, 1, 0.6); }
function clampReflection(value) { return clampNumber(value, 0, 0.3, 0.1); }
function clampDepth(value) { return clampInt(value, 24, 600, 180); }

// En caja de fracciones, con `overhang` (0..0.5 de su propia huella) para
// dejar que una caja girada asome a propósito sin salirse más allá de eso.
// Portado de Ryoku Config.fitBox (GPL-3.0).
function fitBox(nx, ny, nw, nh, angleDeg, aspect, overhang) {
    // Un 0 explícito es una caja diminuta (se recorta al mínimo), no un
    // valor ausente: sólo undefined/null/NaN caen al tamaño por defecto.
    function size(value, fallback, low) {
        if (value === undefined || value === null || value === "")
            return fallback;
        var n = Number(value);
        if (!isFinite(n))
            return fallback;
        return Math.max(low, Math.min(1, n));
    }
    var w = size(nw, 1, 0.04);
    var h = size(nh, 0.42, 0.03);
    var angle = Number(angleDeg);
    if (!isFinite(angle))
        angle = 0;
    var a = (angle % 180) * Math.PI / 180;
    var ar = Number(aspect);
    if (!isFinite(ar) || ar <= 0)
        ar = 1;
    var c = Math.abs(Math.cos(a)), s = Math.abs(Math.sin(a));
    var bw = Math.min(1, w * c + h * s / ar);
    var bh = Math.min(1, w * s * ar + h * c);
    var ohValue = (overhang === undefined) ? 0.5 : Number(overhang);
    if (!isFinite(ohValue))
        ohValue = 0.5;
    var oh = Math.max(0, Math.min(0.5, ohValue));
    var minCx = bw * (0.5 - oh), maxCx = 1 - minCx;
    var minCy = bh * (0.5 - oh), maxCy = 1 - minCy;
    var x = Number(nx);
    var y = Number(ny);
    if (!isFinite(x))
        x = 0;
    if (!isFinite(y))
        y = 0.58;
    var cx = Math.max(minCx, Math.min(maxCx, x + w / 2));
    var cy = Math.max(minCy, Math.min(maxCy, y + h / 2));
    return { x: cx - w / 2, y: cy - h / 2, w: w, h: h };
}

var EDGE_ORDER = ["top", "right", "bottom", "left"];

function edgesFromString(text) {
    var raw = "" + (text || "");
    var parts = raw.split(/[,\s]+/);
    var out = [];
    for (var i = 0; i < EDGE_ORDER.length; i++) {
        if (parts.indexOf(EDGE_ORDER[i]) >= 0)
            out.push(EDGE_ORDER[i]);
    }
    return out.length > 0 ? out : ["left", "right"];
}

function edgesToString(list) {
    var parts = [];
    for (var i = 0; i < EDGE_ORDER.length; i++) {
        if (list && list.indexOf(EDGE_ORDER[i]) >= 0)
            parts.push(EDGE_ORDER[i]);
    }
    return parts.length > 0 ? parts.join(",") : "left,right";
}

function hasEdge(text, name) {
    return edgesFromString(text).indexOf(name) >= 0;
}

// Un campo sin bordes no es un estilo válido: al apagar el último borde se
// vuelven a encender los dos raíles verticales, como en Ryoku.
function toggleEdge(text, name) {
    if (EDGE_ORDER.indexOf(name) < 0)
        return edgesToString(edgesFromString(text));
    var list = edgesFromString(text).slice();
    var at = list.indexOf(name);
    if (at >= 0)
        list.splice(at, 1);
    else
        list.push(name);
    if (list.length === 0)
        list = ["left", "right"];
    return edgesToString(list);
}

var growValues = ["up", "down", "center", "left", "right"];
var shapeValues = ["rounded", "flat"];
var auraMaterials = ["silk", "aurora", "contour", "liquid"];
var auraShapes = ["flow", "ribbon", "cells", "filament"];
var auraEffects = ["clean", "shimmer", "echo", "prism", "bloom", "caustic", "afterglow"];
var auraColorModes = ["flow", "spectrum", "pulse", "static"];
var auraJoins = ["auto", "separate"];
var auraFlows = ["clockwise", "counterclockwise"];
var auraProfiles = ["flat", "bass", "warm", "vocal", "treble", "smile"];
var fpsValues = [30, 45, 60];

function oneOf(value, list, fallback) {
    return list.indexOf(value) >= 0 ? value : fallback;
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        styles, knownStyles, styleAliases,
        normalizeStyle, styleEntry, labelOf, noteOf, kindOf, isPolar, isAura,
        shapeApplies, thicknessApplies, growApplies, polarApplies, bloomApplies, segmentsApply,
        reflectionApplies, peaksApply, mirrorApplies, spinApplies,
        clampNumber, clampInt, clampBars, clampSegments, clampGain,
        clampSmoothing, clampSpin, clampTilt, clampAngle, clampThickness,
        clampBloom, clampReflection, clampDepth,
        fitBox, edgesFromString, edgesToString, hasEdge, toggleEdge,
        growValues, shapeValues, auraMaterials, auraShapes, auraEffects,
        auraColorModes, auraJoins, auraFlows, auraProfiles, fpsValues, oneOf,
        EDGE_ORDER
    };
}

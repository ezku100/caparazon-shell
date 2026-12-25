// Lógica pura del plugin de fondos de Caparazón Shell para Plasma 6.
//
// Clasifica archivos y convierte rutas locales a URL file:// seguras para la
// imagen fija de respaldo. Conserva además el spec de transición solapada
// (asentamiento de 120 ms, entrada OutQuart con zoom OutBack y sin hueco
// oscuro) como contrato puro compartido con las pruebas de node; el plugin de
// Plasma ya no anima ni transiciona: eso lo hace WallpaperLayer en Quickshell.
// No usa QML ni archivos, así que puede probarse con node.

"use strict";

var DEFAULT_TRANSITION = "fade";
var DEFAULT_DURATION = 300;
var MIN_DURATION = 200;
var MAX_DURATION = 1500;
var SETTLE_MS = 120;
var READY_TIMEOUT_MS = 3000;
var PHASE_RATIO = 4 / 3;

var TRANSITIONS = ["fade", "zoom", "slide"];

var IMAGE_EXTENSIONS = {
    jpg: true, jpeg: true, png: true, webp: true, bmp: true,
    tif: true, tiff: true, svg: true, avif: true
};
var ANIMATED_EXTENSIONS = { gif: true };
var VIDEO_EXTENSIONS = {
    mp4: true, webm: true, mov: true, avi: true, mkv: true, m4v: true
};

var HAS_OWN = Object.prototype.hasOwnProperty;

function own(map, key) {
    return HAS_OWN.call(map, key);
}

function baseName(path) {
    var value = String(path || "").trim();
    while (value.length > 1 && (value.endsWith("/") || value.endsWith("\\")))
        value = value.slice(0, -1);
    var slash = Math.max(value.lastIndexOf("/"), value.lastIndexOf("\\"));
    return slash >= 0 ? value.slice(slash + 1) : value;
}

function extensionOf(path) {
    var name = baseName(path);
    var dot = name.lastIndexOf(".");
    if (dot <= 0 || dot === name.length - 1)
        return "";
    return name.slice(dot + 1).toLowerCase();
}

function fileUrl(path) {
    var value = String(path || "").trim();
    if (value.length === 0)
        return "";
    if (value.indexOf("file://") === 0)
        return value;
    var parts = value.split("/");
    for (var i = 0; i < parts.length; ++i)
        parts[i] = encodeURIComponent(parts[i]);
    return "file://" + parts.join("/");
}

function kindFor(path) {
    var ext = extensionOf(path);
    if (own(VIDEO_EXTENSIONS, ext))
        return "video";
    if (own(ANIMATED_EXTENSIONS, ext))
        return "animated";
    return "image";
}

function normalizeTransition(value) {
    var raw = String(value || "").trim().toLowerCase();
    return TRANSITIONS.indexOf(raw) !== -1 ? raw : DEFAULT_TRANSITION;
}

function clampDuration(value, fallback) {
    var base = typeof fallback === "number" && isFinite(fallback)
        ? fallback : DEFAULT_DURATION;
    base = Math.round(Math.max(MIN_DURATION, Math.min(MAX_DURATION, base)));
    var number = typeof value === "number" ? value : Number(value);
    if (value === null || value === undefined || value === ""
            || !isFinite(number))
        number = base;
    number = Math.round(number);
    if (number < MIN_DURATION)
        return MIN_DURATION;
    if (number > MAX_DURATION)
        return MAX_DURATION;
    return number;
}

function transitionPhaseDuration(durationMs, fallback) {
    var base = clampDuration(durationMs, fallback);
    return Math.max(MIN_DURATION, Math.round(base * PHASE_RATIO));
}

function transitionSpec(mode, fromScale, toScale) {
    var normalized = normalizeTransition(mode);
    var from = typeof fromScale === "number" && isFinite(fromScale)
        ? Math.max(0.5, Math.min(1.5, fromScale)) : 0.97;
    var to = typeof toScale === "number" && isFinite(toScale)
        ? Math.max(0.5, Math.min(1.5, toScale)) : 1.0;
    var incoming = {
        opacityFrom: 0,
        opacityTo: 1,
        scaleFrom: 1,
        scaleTo: 1,
        offsetFrom: 0,
        offsetTo: 0
    };
    var outgoing = {
        opacityFrom: 1,
        opacityTo: 0,
        scaleFrom: 1,
        scaleTo: 1,
        offsetFrom: 0,
        offsetTo: 0
    };
    if (normalized === "fade") {
        // Crossfade de Ax-Less: la capa nueva entra encima con zoom
        // 0.97 -> 1.0 (OutBack) mientras la vieja sigue opaca debajo.
        incoming.scaleFrom = from;
        incoming.scaleTo = to;
    } else if (normalized === "zoom") {
        incoming.scaleFrom = from;
        incoming.scaleTo = to;
        outgoing.scaleFrom = to;
        outgoing.scaleTo = Math.min(1.5, to + 0.04);
    } else if (normalized === "slide") {
        incoming.offsetFrom = 0.08;
        incoming.offsetTo = 0;
        outgoing.offsetFrom = 0;
        outgoing.offsetTo = -0.04;
    }
    return {
        mode: normalized,
        incoming: incoming,
        outgoing: outgoing,
        slideFraction: 0.08,
        settleMs: SETTLE_MS,
        safetyTimeoutMs: READY_TIMEOUT_MS,
        durationFactor: PHASE_RATIO,
        curves: {
            outgoing: {
                opacity: "OutQuart",
                scale: "OutQuart",
                offset: "OutQuart"
            },
            incoming: {
                opacity: "OutQuart",
                scale: normalized === "slide" ? "OutQuart" : "OutBack",
                offset: "OutQuart"
            }
        }
    };
}

function transitionPlan(mode, durationMs, fromScale, toScale) {
    var spec = transitionSpec(mode, fromScale, toScale);
    var duration = clampDuration(durationMs, DEFAULT_DURATION);
    return {
        mode: spec.mode,
        durationMs: duration,
        phaseDurationMs: transitionPhaseDuration(duration, DEFAULT_DURATION),
        settleMs: spec.settleMs,
        safetyTimeoutMs: spec.safetyTimeoutMs,
        curves: spec.curves,
        outgoing: spec.outgoing,
        incoming: spec.incoming
    };
}

if (typeof module !== "undefined" && module && module.exports) {
    module.exports = {
        TRANSITIONS: TRANSITIONS,
        DEFAULT_TRANSITION: DEFAULT_TRANSITION,
        DEFAULT_DURATION: DEFAULT_DURATION,
        MIN_DURATION: MIN_DURATION,
        MAX_DURATION: MAX_DURATION,
        SETTLE_MS: SETTLE_MS,
        READY_TIMEOUT_MS: READY_TIMEOUT_MS,
        PHASE_RATIO: PHASE_RATIO,
        baseName: baseName,
        extensionOf: extensionOf,
        fileUrl: fileUrl,
        kindFor: kindFor,
        normalizeTransition: normalizeTransition,
        clampDuration: clampDuration,
        transitionPhaseDuration: transitionPhaseDuration,
        transitionSpec: transitionSpec,
        transitionPlan: transitionPlan
    };
}

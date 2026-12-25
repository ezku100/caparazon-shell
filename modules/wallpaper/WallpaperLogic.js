// Lógica pura del motor de fondos de Caparazón Shell.
//
// Clasifica rutas por tipo, valida las opciones del panel, construye los
// argumentos del backend caparazon-wallpaper, interpreta su salida JSON y
// calcula las transiciones entre la capa vieja y la nueva. No toca QML ni
// archivos: recibe y devuelve datos planos, y puede probarse con node.

"use strict";

var SCHEMES = [
    "scheme-tonal-spot",
    "scheme-vibrant",
    "scheme-expressive",
    "scheme-content",
    "scheme-fidelity",
    "scheme-neutral",
    "scheme-monochrome",
    "scheme-rainbow",
    "scheme-fruit-salad"
];

var TRANSITIONS = ["fade", "zoom", "slide"];

var DEFAULT_SCHEME = "scheme-tonal-spot";
var DEFAULT_TRANSITION = "fade";
var DEFAULT_DURATION = 300;
var MIN_DURATION = 200;
var MAX_DURATION = 1500;
// La nueva capa espera un instante a que el renderer pinte su primer
// fotograma antes de arrancar la transición; si nunca avisa (formatos que no
// emiten Ready), el temporizador de seguridad fuerza el cambio.
var SETTLE_MS = 120;
var READY_TIMEOUT_MS = 3000;
var PHASE_RATIO = 4 / 3;

var IMAGE_EXTENSIONS = {
    jpg: true,
    jpeg: true,
    png: true,
    webp: true,
    bmp: true,
    tif: true,
    tiff: true,
    svg: true,
    avif: true
};

var ANIMATED_EXTENSIONS = {
    gif: true
};

var VIDEO_EXTENSIONS = {
    mp4: true,
    webm: true,
    mov: true,
    avi: true,
    mkv: true,
    m4v: true
};

var HAS_OWN = Object.prototype.hasOwnProperty;

function own(map, key) {
    return HAS_OWN.call(map, key);
}

function toList(value) {
    if (Array.isArray(value))
        return value.slice();
    if (!value || typeof value !== "object"
            || typeof value.length !== "number")
        return null;
    var out = [];
    for (var i = 0; i < value.length; ++i)
        out.push(value[i]);
    return out;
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

// Convierte una ruta local en URL file:// válida para Image, AnimatedImage y
// MediaPlayer (con espacios, # o acentos codificados por segmento).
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

// "image", "animated" (GIF) o "video" (mp4/webm/mov/avi/mkv). Una extensión
// desconocida cae a "image": el renderer de imagen fallará sin romper la capa
// y el usuario podrá cambiar de fondo.
function kindFor(path) {
    var ext = extensionOf(path);
    if (own(VIDEO_EXTENSIONS, ext))
        return "video";
    if (own(ANIMATED_EXTENSIONS, ext))
        return "animated";
    return "image";
}

function normalizeKind(kind, path) {
    var value = String(kind || "").trim().toLowerCase();
    if (value === "image" || value === "animated" || value === "video")
        return value;
    return kindFor(path);
}

function isAnimatedKind(kind) {
    var value = normalizeKind(kind, "");
    return value === "animated" || value === "video";
}

function isVideoKind(kind) {
    return normalizeKind(kind, "") === "video";
}

function isStillKind(kind) {
    return normalizeKind(kind, "") === "image";
}

// Decide si una capa animada debe reproducirse. Todas las pantallas activas
// animan igual: no hay privilegio por pantalla principal ni congelación de
// secundarias. Sólo se pausa al ocultar la superficie, en capas inactivas o
// mientras la frontal se congela para cargar otro medio animado en la misma
// pantalla.
function shouldPlayLayer(options) {
    if (!options || typeof options !== "object")
        return false;
    if (options.playbackEnabled !== true)
        return false;
    var source = typeof options.source === "string"
        ? options.source.trim() : "";
    if (source.length === 0)
        return false;
    var kind = normalizeKind(options.kind, source);
    if (!isAnimatedKind(kind))
        return false;
    if (!(options.layerActive === true || options.preloading === true))
        return false;
    if (options.frontHeldForLoad === true && options.isFront === true)
        return false;
    return true;
}

// La capa frontal animada se congela sólo mientras la trasera animada carga
// en la misma pantalla, para no decodificar dos vídeos/GIF a la vez.
function shouldHoldFront(phase, frontKind, backKind) {
    if (phase !== "loading" && phase !== "settling")
        return false;
    return isAnimatedKind(frontKind) && isAnimatedKind(backKind);
}

function kindLabel(kind) {
    var value = normalizeKind(kind, "");
    if (value === "video")
        return "Vídeo";
    if (value === "animated")
        return "GIF";
    return "Imagen";
}

function schemes() {
    return SCHEMES.slice();
}

function transitions() {
    return TRANSITIONS.slice();
}

function isValidScheme(value) {
    return SCHEMES.indexOf(String(value || "")) !== -1;
}

function normalizeScheme(value) {
    return isValidScheme(value) ? String(value) : DEFAULT_SCHEME;
}

function isValidTransition(value) {
    return TRANSITIONS.indexOf(String(value || "")) !== -1;
}

function normalizeTransition(value) {
    var raw = String(value || "").trim().toLowerCase();
    return TRANSITIONS.indexOf(raw) !== -1 ? raw : DEFAULT_TRANSITION;
}

function finiteNumber(value, fallback) {
    var number = typeof value === "number" ? value : Number(value);
    if (!isFinite(number))
        return fallback;
    return number;
}

function clampDuration(value, fallback) {
    var base = finiteNumber(fallback, DEFAULT_DURATION);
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

function clampScale(value, fallback) {
    var number = finiteNumber(value, fallback);
    if (number < 0.5)
        return 0.5;
    if (number > 1.5)
        return 1.5;
    return number;
}

function shouldCrossfade(previous, next) {
    var from = String(previous || "").trim();
    var to = String(next || "").trim();
    return from.length > 0 && to.length > 0 && from !== to;
}

// Copia del spec de transición. `incoming` es la capa nueva y `outgoing` la
// vieja; los offsets son fracciones del ancho de pantalla. La transición es
// solapada: la capa nueva entra encima (OutQuart) con zoom 0.97→1.0 OutBack
// mientras la vieja sigue opaca debajo, para no dejar ver un fondo negro.
// `curves`
// nombra las curvas para que cada renderer (shell o plugin de Plasma) las
// aplique con su propio easing nativo.
function transitionSpec(mode, fromScale, toScale) {
    var normalized = normalizeTransition(mode);
    var from = clampScale(fromScale, 0.97);
    var to = clampScale(toScale, 1.0);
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
        outgoing.scaleTo = clampScale(to + 0.04, 1.04);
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

// Duración de cada fase de la transición secuencial: en Ax-Less cada tramo
// dura 4/3 de la duración base. Caparazón toma transitionMs como base y aplica
// el mismo factor, siempre dentro del rango válido del panel.
function transitionPhaseDuration(durationMs, fallback) {
    var base = clampDuration(durationMs, fallback);
    return Math.max(MIN_DURATION, Math.round(base * PHASE_RATIO));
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

function cleanFolderList(value) {
    var list = toList(value);
    if (list === null)
        return [];
    var out = [];
    var seen = {};
    for (var i = 0; i < list.length; ++i) {
        var item = list[i];
        if (typeof item !== "string")
            continue;
        var trimmed = item.trim();
        if (trimmed.length === 0)
            continue;
        if (own(seen, trimmed))
            continue;
        seen[trimmed] = true;
        out.push(trimmed);
    }
    return out;
}

function normalizeFolders(value, fallback) {
    var out = cleanFolderList(value);
    if (out.length === 0) {
        var base = cleanFolderList(fallback);
        if (base.length > 0)
            return base;
    }
    return out;
}

function expandFolder(folder, home) {
    var value = String(folder || "").trim();
    var base = typeof home === "string" ? home.replace(/\/+$/, "") : "";
    if (value.length === 0)
        return "";
    if (base.length > 0) {
        if (value === "~")
            return base;
        if (value.indexOf("~/") === 0)
            return base + value.slice(1);
        if (value === "$HOME")
            return base;
        if (value.indexOf("$HOME/") === 0)
            return base + value.slice(5);
    }
    return value;
}

function scanArgs(folders, cacheDir, home) {
    var args = ["scan"];
    var list = toList(folders) || [];
    for (var i = 0; i < list.length; ++i) {
        var expanded = expandFolder(list[i], home);
        if (expanded.length === 0)
            continue;
        args.push("--dir");
        args.push(expanded);
    }
    if (typeof cacheDir === "string" && cacheDir.length > 0) {
        args.push("--cache");
        args.push(cacheDir);
    }
    return args;
}

function extractArgs(path, cacheDir, scheme) {
    var args = ["extract", String(path || "").trim()];
    if (typeof cacheDir === "string" && cacheDir.length > 0) {
        args.push("--cache");
        args.push(cacheDir);
    }
    args.push("--scheme");
    args.push(normalizeScheme(scheme));
    return args;
}

function parseJson(text) {
    var raw = String(text || "").trim();
    if (raw.length === 0)
        return null;
    try {
        return JSON.parse(raw);
    } catch (error) {
        return null;
    }
}

function normalizeWallpaper(raw) {
    if (!raw || typeof raw !== "object")
        return null;
    var path = typeof raw.path === "string" ? raw.path.trim() : "";
    if (path.length === 0)
        return null;
    var kind = normalizeKind(raw.kind, path);
    var name = typeof raw.name === "string" ? raw.name.trim() : "";
    if (name.length === 0) {
        var file = baseName(path);
        var dot = file.lastIndexOf(".");
        name = dot > 0 ? file.slice(0, dot) : file;
    }
    return {
        path: path,
        name: name,
        kind: kind,
        thumb: typeof raw.thumb === "string" ? raw.thumb : "",
        folder: typeof raw.folder === "string" ? raw.folder : ""
    };
}

function parseScan(text) {
    var parsed = parseJson(text);
    if (!parsed || typeof parsed !== "object"
            || !Array.isArray(parsed.wallpapers))
        return null;
    var wallpapers = [];
    for (var i = 0; i < parsed.wallpapers.length; ++i) {
        var item = normalizeWallpaper(parsed.wallpapers[i]);
        if (item)
            wallpapers.push(item);
    }
    var folders = [];
    if (Array.isArray(parsed.folders)) {
        for (var j = 0; j < parsed.folders.length; ++j) {
            var folder = parsed.folders[j];
            if (typeof folder === "string" && folder.trim().length > 0)
                folders.push(folder.trim());
        }
    }
    return {
        wallpapers: wallpapers,
        folders: folders
    };
}

function parseExtract(text) {
    var parsed = parseJson(text);
    if (!parsed || typeof parsed !== "object" || parsed.ok !== true)
        return null;
    return {
        ok: true,
        palette: parsed.palette && typeof parsed.palette === "object"
            ? parsed.palette : {},
        source: typeof parsed.source === "string" ? parsed.source : "",
        scheme: typeof parsed.scheme === "string" ? parsed.scheme : "",
        files: Array.isArray(parsed.files) ? parsed.files.slice() : []
    };
}

function parseError(text, fallback) {
    var raw = String(text || "").trim();
    if (raw.length === 0)
        return String(fallback || "Error desconocido");
    var parsed = parseJson(raw);
    if (parsed && typeof parsed === "object"
            && typeof parsed.error === "string"
            && parsed.error.trim().length > 0)
        return parsed.error.trim();
    return raw;
}

// «Animados» agrupa GIF y vídeo; «Vídeos» sigue siendo sólo vídeo y «Fijos»
// sólo imágenes. Se usa desde el panel y desde las pruebas con node.
function matchesFilter(kind, filter) {
    var wanted = String(filter || "all");
    var normalized = normalizeKind(kind, "");
    if (wanted === "all")
        return true;
    if (wanted === "animated")
        return normalized === "animated" || normalized === "video";
    return normalized === wanted;
}

function filterWallpapers(wallpapers, filter) {
    var list = toList(wallpapers) || [];
    var wanted = String(filter || "all");
    var out = [];
    for (var i = 0; i < list.length; ++i) {
        var item = list[i];
        if (!item || typeof item !== "object")
            continue;
        var kind = normalizeKind(item.kind, item.path);
        if (matchesFilter(kind, wanted))
            out.push(item);
    }
    return out;
}

if (typeof module !== "undefined" && module && module.exports) {
    module.exports = {
        SCHEMES: SCHEMES,
        TRANSITIONS: TRANSITIONS,
        DEFAULT_SCHEME: DEFAULT_SCHEME,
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
        normalizeKind: normalizeKind,
        isAnimatedKind: isAnimatedKind,
        isVideoKind: isVideoKind,
        isStillKind: isStillKind,
        shouldPlayLayer: shouldPlayLayer,
        shouldHoldFront: shouldHoldFront,
        kindLabel: kindLabel,
        schemes: schemes,
        transitions: transitions,
        isValidScheme: isValidScheme,
        normalizeScheme: normalizeScheme,
        isValidTransition: isValidTransition,
        normalizeTransition: normalizeTransition,
        clampDuration: clampDuration,
        shouldCrossfade: shouldCrossfade,
        transitionSpec: transitionSpec,
        transitionPhaseDuration: transitionPhaseDuration,
        transitionPlan: transitionPlan,
        cleanFolderList: cleanFolderList,
        normalizeFolders: normalizeFolders,
        expandFolder: expandFolder,
        scanArgs: scanArgs,
        extractArgs: extractArgs,
        normalizeWallpaper: normalizeWallpaper,
        parseScan: parseScan,
        parseExtract: parseExtract,
        parseError: parseError,
        matchesFilter: matchesFilter,
        filterWallpapers: filterWallpapers
    };
}

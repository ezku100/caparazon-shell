// Catálogo y operaciones puras de los módulos de la barra.
//
// Desde la versión 2 la barra tiene tres carriles libres: izquierda, centro y
// derecha. Cualquier módulo puede vivir en cualquiera de ellos y en cualquier
// orden; los que no están en ningún carril quedan ocultos. El centro se ancla
// al centro de la barra (donde vive el reloj por defecto).
//
// El formato anterior tenía un cuarto carril "status"; normalize() lo migra
// automáticamente añadiendo esos iconos al carril derecho para no perder la
// disposición existente. La configuración se guarda en
// ~/.config/caparazon/bar.json.
//
// Este archivo no toca QML ni archivos: recibe y devuelve objetos planos, así
// que se puede probar con node como el resto de ayudas de la shell.

"use strict";

var SCHEMA_VERSION = 2;
var LANES = ["left", "center", "right"];

var LANE_LABELS = {
    left: "Izquierda",
    center: "Centro",
    right: "Derecha"
};

var MODULES = [
    { id: "launcher", home: "left", label: "Lanzador" },
    { id: "workspaces", home: "left", label: "Escritorios" },
    { id: "activeWindow", home: "left", label: "Ventana activa" },
    { id: "updates", home: "center", label: "Actualización" },
    { id: "clock", home: "center", label: "Reloj" },
    { id: "media", home: "center", label: "Música" },
    { id: "resources", home: "right", label: "Anillos de recursos" },
    { id: "tray", home: "right", label: "Bandeja del sistema" },
    { id: "network", home: "right", label: "Red" },
    { id: "battery", home: "right", label: "Batería" },
    { id: "powerProfile", home: "right", label: "Perfil energético" },
    { id: "bluetooth", home: "right", label: "Bluetooth" },
    { id: "mic", home: "right", label: "Micrófono" },
    { id: "volume", home: "right", label: "Volumen" },
    { id: "quickSettings", home: "right", label: "Configs rápidas" },
    { id: "power", home: "right", label: "Apagado" }
];

var STATUS_IDS = [
    "network", "battery", "powerProfile", "bluetooth",
    "mic", "volume", "quickSettings", "power"
];

var DEFAULTS = {
    left: ["launcher", "workspaces", "activeWindow"],
    center: ["updates", "clock", "media"],
    right: [
        "resources", "tray",
        "network", "battery", "powerProfile", "bluetooth",
        "mic", "volume", "quickSettings", "power"
    ]
};

// Compatibilidad con el formato anterior (cuatro carriles, incluido status).
var LEGACY_DEFAULTS = {
    left: ["launcher", "workspaces", "activeWindow"],
    center: ["updates", "clock", "media"],
    right: ["resources", "tray"],
    status: [
        "network", "battery", "powerProfile", "bluetooth",
        "mic", "volume", "quickSettings", "power"
    ]
};

function copyList(list) {
    if (Array.isArray(list))
        return list.slice();
    if (!list || typeof list !== "object"
            || typeof list.length !== "number")
        return [];
    var out = [];
    for (var i = 0; i < list.length; ++i)
        out.push(list[i]);
    return out;
}

// JsonAdapter entrega las listas JSON como objetos tipo lista (QVariantList):
// pueden no pasar Array.isArray pero sí tienen length e índice.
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

function findModule(id) {
    var key = String(id || "");
    for (var i = 0; i < MODULES.length; ++i) {
        if (MODULES[i].id === key)
            return MODULES[i];
    }
    return null;
}

function moduleIds() {
    var out = [];
    for (var i = 0; i < MODULES.length; ++i)
        out.push(MODULES[i].id);
    return out;
}

function moduleLabel(id) {
    var entry = findModule(id);
    return entry ? entry.label : String(id || "");
}

function defaultLane(id) {
    var entry = findModule(id);
    return entry ? entry.home : "";
}

function laneLabel(lane) {
    return LANE_LABELS[String(lane || "")] || "";
}

function isReorderable(lane) {
    return LANES.indexOf(String(lane || "")) >= 0;
}

function defaults() {
    return {
        left: copyList(DEFAULTS.left),
        center: copyList(DEFAULTS.center),
        right: copyList(DEFAULTS.right)
    };
}

// Normaliza lo leído de disco. Acepta el formato v2 de tres carriles y el
// formato antiguo con "status" (que se fusiona al final de la derecha).
function normalize(raw) {
    var source = raw && typeof raw === "object" ? raw : {};
    var version = Number(source.schemaVersion || source.version || 0);
    var lanes = {};
    if (version >= SCHEMA_VERSION || source.status === undefined
            || source.status === null) {
        for (var v = 0; v < LANES.length; ++v) {
            var laneName = LANES[v];
            var parsedV2 = toList(source[laneName]);
            lanes[laneName] = parsedV2 !== null
                ? parsedV2 : DEFAULTS[laneName];
        }
    } else {
        var legacyLeft = toList(source.left);
        var legacyCenter = toList(source.center);
        var legacyRight = toList(source.right);
        var legacyStatus = toList(source.status);
        lanes.left = legacyLeft !== null
            ? legacyLeft : LEGACY_DEFAULTS.left;
        lanes.center = legacyCenter !== null
            ? legacyCenter : LEGACY_DEFAULTS.center;
        var rightBase = legacyRight !== null
            ? legacyRight : LEGACY_DEFAULTS.right;
        var statusBase = legacyStatus !== null
            ? legacyStatus : LEGACY_DEFAULTS.status;
        // Si el archivo ya trae los iconos de estado dentro de right (v2 sin
        // número de versión), no se duplican al añadir status.
        lanes.right = rightBase.concat(statusBase);
    }

    var out = { left: [], center: [], right: [] };
    var seen = {};
    for (var l = 0; l < LANES.length; ++l) {
        var lane = LANES[l];
        var input = lanes[lane] || [];
        for (var i = 0; i < input.length; ++i) {
            var id = String(input[i] || "");
            var entry = findModule(id);
            if (!entry || seen[id])
                continue;
            seen[id] = true;
            out[lane].push(id);
        }
    }
    return out;
}

function copy(layout) {
    if (!layout || typeof layout !== "object")
        return defaults();
    return normalize({
        schemaVersion: SCHEMA_VERSION,
        left: layout.left,
        center: layout.center,
        right: layout.right
    });
}

function laneOf(layout, id) {
    var key = String(id || "");
    for (var l = 0; l < LANES.length; ++l) {
        var lane = LANES[l];
        if (Array.isArray(layout && layout[lane])
                && layout[lane].indexOf(key) >= 0)
            return lane;
    }
    return "";
}

function isVisible(layout, id) {
    return laneOf(layout, id) !== "";
}

function modules(layout, lane) {
    var key = String(lane || "");
    if (Array.isArray(layout && layout[key]))
        return layout[key].slice();
    return [];
}

function hidden(layout) {
    var out = [];
    for (var i = 0; i < MODULES.length; ++i) {
        if (!isVisible(layout, MODULES[i].id))
            out.push(MODULES[i].id);
    }
    return out;
}

function move(layout, lane, id, delta) {
    var next = copy(layout);
    var key = String(lane || "");
    if (LANES.indexOf(key) < 0 || !Array.isArray(next[key]))
        return next;
    var list = next[key];
    var index = list.indexOf(String(id || ""));
    if (index < 0)
        return next;
    var destination = Math.max(0, Math.min(list.length - 1, index + delta));
    if (destination === index)
        return next;
    list.splice(index, 1);
    list.splice(destination, 0, String(id || ""));
    return next;
}

function remove(layout, lane, id) {
    var next = copy(layout);
    var key = String(lane || "");
    if (!Array.isArray(next[key]))
        return next;
    var target = String(id || "");
    var index = next[key].indexOf(target);
    if (index >= 0)
        next[key].splice(index, 1);
    return next;
}

function add(layout, lane, id) {
    var next = copy(layout);
    var key = String(lane || "");
    var entry = findModule(id);
    if (!entry)
        return next;
    if (LANES.indexOf(key) < 0)
        key = entry.home;
    for (var l = 0; l < LANES.length; ++l) {
        var other = LANES[l];
        var at = next[other].indexOf(entry.id);
        if (at >= 0)
            next[other].splice(at, 1);
    }
    next[key].push(entry.id);
    return next;
}

// Coloca un módulo en un carril e índice concretos: lo quita de donde esté
// (incluido el mismo carril) y lo inserta en la posición pedida. Es la
// operación que usa el drag & drop de la barra.
function place(layout, id, lane, index) {
    var next = copy(layout);
    var entry = findModule(id);
    var key = String(lane || "");
    if (!entry)
        return next;
    if (LANES.indexOf(key) < 0)
        key = entry.home;
    for (var l = 0; l < LANES.length; ++l) {
        var other = LANES[l];
        var at = next[other].indexOf(entry.id);
        if (at >= 0)
            next[other].splice(at, 1);
    }
    var destination = Number(index);
    if (!isFinite(destination))
        destination = next[key].length;
    destination = Math.max(0, Math.min(next[key].length,
        Math.round(destination)));
    next[key].splice(destination, 0, entry.id);
    return next;
}

function toggle(layout, id) {
    var lane = laneOf(layout, id);
    if (lane.length > 0)
        return remove(layout, lane, id);
    return add(layout, defaultLane(id), id);
}

function reset() {
    return defaults();
}

function serialize(layout) {
    var normalized = copy(layout);
    return JSON.stringify({
        schemaVersion: SCHEMA_VERSION,
        left: normalized.left,
        center: normalized.center,
        right: normalized.right
    });
}

// Centro horizontal del carril central. Si el reloj está en ese carril, se
// centra su propia caja en la barra y los demás módulos del carril quedan a
// izquierda y derecha; si no hay reloj, se centra el grupo completo. Se
// devuelve un entero para evitar desplazamientos de medio píxel.
function centerLaneX(barWidth, clusterWidth, clockOffset, clockWidth, hasClock) {
    var total = Number(barWidth);
    if (!isFinite(total) || total < 0)
        total = 0;
    var width = Number(clusterWidth);
    if (!isFinite(width) || width < 0)
        width = 0;
    var offset = Number(clockOffset);
    if (!isFinite(offset))
        offset = 0;
    var clock = Number(clockWidth);
    if (!isFinite(clock) || clock < 0)
        clock = 0;
    if (hasClock && clock > 0)
        return Math.round(total / 2 - offset - clock / 2);
    return Math.round(total / 2 - width / 2);
}

if (typeof module !== "undefined" && module && module.exports) {
    module.exports = {
        SCHEMA_VERSION: SCHEMA_VERSION,
        LANES: LANES,
        LANE_LABELS: LANE_LABELS,
        MODULES: MODULES,
        STATUS_IDS: STATUS_IDS,
        DEFAULTS: DEFAULTS,
        LEGACY_DEFAULTS: LEGACY_DEFAULTS,
        copyList: copyList,
        toList: toList,
        findModule: findModule,
        moduleIds: moduleIds,
        moduleLabel: moduleLabel,
        defaultLane: defaultLane,
        laneLabel: laneLabel,
        isReorderable: isReorderable,
        defaults: defaults,
        normalize: normalize,
        copy: copy,
        laneOf: laneOf,
        isVisible: isVisible,
        modules: modules,
        hidden: hidden,
        move: move,
        remove: remove,
        add: add,
        place: place,
        toggle: toggle,
        reset: reset,
        serialize: serialize,
        centerLaneX: centerLaneX
    };
}

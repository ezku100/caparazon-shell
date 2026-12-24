// Puente escritorios -> org.ezku.Desktops (widgets pacman y faro de Noctalia).
// Empuja {current, desktops:[{pos,id,name}], occupied:[ids],
// active:{caption, class, uuid}} en cada cambio.
var pendingDesktopByScreen = {};

// El signal currentDesktopChanged ya trae el escritorio nuevo. KWin a veces
// actualiza currentDesktopForScreen un instante después; guardamos ese valor
// como override temporal para que la barra no se quede en el anterior.
var settleTimer = null;
try {
    settleTimer = new QTimer();
    settleTimer.interval = 70;
    settleTimer.singleShot = true;
    settleTimer.timeout.connect(function () { push(); });
} catch (e) {}

// Las ventanas en movimiento cambian de geometría muchas veces por segundo:
// se agrupan los avisos y se empuja como mucho una vez cada 70 ms mientras
// haya cambios (para que barra y dock se aparten a tiempo).
var geometryPushTimer = null;
var geometryPushRunning = false;
var geometryPushPending = false;

function scheduleGeometryPush() {
    geometryPushPending = true;
    if (!geometryPushTimer) {
        try {
            geometryPushTimer = new QTimer();
            geometryPushTimer.interval = 70;
            geometryPushTimer.timeout.connect(function () {
                if (geometryPushPending) {
                    geometryPushPending = false;
                    push();
                } else if (geometryPushTimer) {
                    try { geometryPushTimer.stop(); } catch (e) {}
                    geometryPushRunning = false;
                }
            });
        } catch (e0) {
            geometryPushTimer = null;
        }
    }
    if (!geometryPushTimer) {
        geometryPushPending = false;
        push();
        return;
    }
    if (!geometryPushRunning) {
        try {
            geometryPushTimer.start();
            geometryPushRunning = true;
        } catch (e1) {
            geometryPushPending = false;
            push();
        }
    }
}

function schedulePush() {
    push();
    try { if (settleTimer) { settleTimer.start(); } } catch (e) {}
}

function onDesktopChanged(previous, current, screen) {
    try {
        var screenName = screen ? String(screen.name || "") : "";
        var desktopId = deskId(current);
        if (screenName && desktopId) {
            pendingDesktopByScreen[screenName] = desktopId;
        }
    } catch (e) {}
    schedulePush();
}

function deskId(d) {
    try { return d ? String(d.id) : ""; } catch (e) { return ""; }
}

function currentDesktopFor(window) {
    try {
        if (window && window.output) {
            var perScreen = workspace.currentDesktopForScreen(window.output);
            if (perScreen) {
                return deskId(perScreen);
            }
        }
    } catch (e) {}
    try {
        return deskId(workspace.currentDesktop);
    } catch (e2) {
        return "";
    }
}

function windowVisibleOnCurrentDesktop(c) {
    try {
        if (c.onAllDesktops) {
            return true;
        }
        var current = currentDesktopFor(c);
        if (!current) {
            return true;
        }
        var ids = deskIds(c);
        if (!ids.length) {
            return true;
        }
        return ids.indexOf(current) !== -1;
    } catch (e) {
        return true;
    }
}

// Rectángulo de la ventana en coordenadas locales de su pantalla. KWin da
// frameGeometry en coordenadas globales del escritorio virtual; se le resta
// el origen del output para que QML lo compare con el tamaño de su monitor.
function windowGeometry(c) {
    var geom = null;
    try { geom = c.frameGeometry; } catch (e) {}
    if (!geom) {
        try { geom = c.geometry; } catch (e2) {}
    }
    if (!geom) {
        return null;
    }
    var ox = 0;
    var oy = 0;
    try {
        var out = c.output;
        if (out && out.geometry) {
            ox = Number(out.geometry.x) || 0;
            oy = Number(out.geometry.y) || 0;
        }
    } catch (e3) {}
    var x = Number(geom.x);
    var y = Number(geom.y);
    var width = Number(geom.width);
    var height = Number(geom.height);
    if (!isFinite(x) || !isFinite(y) || !isFinite(width) || !isFinite(height)) {
        return null;
    }
    return {
        x: Math.round(x - ox),
        y: Math.round(y - oy),
        width: Math.round(width),
        height: Math.round(height)
    };
}

function windowAppIds() {
    var ids = [];
    var list = windowList();
    for (var j = 0; j < list.length; j++) {
        var c = list[j];
        try {
            if (!c || c.deleted || !c.normalWindow || c.skipTaskbar) { continue; }
        } catch (e) { continue; }
        var appId = String(c.desktopFileName || c.resourceClass || c.resourceName || "");
        if (appId) { ids.push(appId); }
    }
    return ids;
}

// Filas que consume caparazon-wm windows: appId, título, rectángulo local,
// salida, estado minimizado y si está en el escritorio actual de su pantalla.
function windowRecords() {
    var records = [];
    var list = windowList();
    var active = null;
    try { active = workspace.activeWindow; } catch (e0) {}
    for (var j = 0; j < list.length; j++) {
        var c = list[j];
        try {
            if (!c || c.deleted || !c.normalWindow || c.skipTaskbar
                    || c.desktopWindow || c.dock) { continue; }
        } catch (e) { continue; }
        var appId = "";
        try {
            appId = String(c.desktopFileName || c.resourceClass || c.resourceName || "");
        } catch (e2) {}
        if (!appId) { continue; }
        var geom = windowGeometry(c);
        if (!geom) {
            geom = { x: 0, y: 0, width: 0, height: 0 };
        }
        var outputName = "";
        try { outputName = c.output ? String(c.output.name || "") : ""; } catch (e3) {}
        var minimized = false;
        try { minimized = c.minimized === true; } catch (e4) {}
        var title = "";
        try { title = String(c.caption || ""); } catch (e5) {}
        records.push({
            class: appId,
            appId: appId,
            title: title,
            x: geom.x,
            y: geom.y,
            width: geom.width,
            height: geom.height,
            output: outputName,
            minimized: minimized,
            visible: windowVisibleOnCurrentDesktop(c),
            active: active === c
        });
    }
    return records;
}

function push() {
    try {
        var list = [];
        var ds = workspace.desktops || [];
        for (var i = 0; i < ds.length; i++) {
            list.push({ pos: i, id: deskId(ds[i]), name: String(ds[i].name || ("Escritorio " + (i + 1))) });
        }
        var occ = [];
        var occByOutput = {};
        var screens = [];
        try {
            screens = workspace.screens || [];
            for (var s = 0; s < screens.length; s++) {
                var screenName0 = String(screens[s].name || "");
                if (screenName0) { occByOutput[screenName0] = []; }
            }
        } catch (e0) {}
        var clients = windowList();
        for (var j = 0; j < clients.length; j++) {
            var c = clients[j];
            try {
                if (!c || c.skipTaskbar || c.skipPager || c.desktopWindow || c.dock) { continue; }
            } catch (e) { continue; }
            var ids = deskIds(c);
            try {
                if (c.onAllDesktops) {
                    ids = [];
                    for (var d = 0; d < ds.length; d++) { ids.push(deskId(ds[d])); }
                }
            } catch (eAll) {}
            var outName = "";
            try { outName = c.output ? String(c.output.name || "") : ""; } catch (eOut) {}
            if (outName && !occByOutput[outName]) { occByOutput[outName] = []; }
            for (var m = 0; m < ids.length; m++) {
                if (occ.indexOf(ids[m]) === -1) { occ.push(ids[m]); }
                if (outName && occByOutput[outName].indexOf(ids[m]) === -1) {
                    occByOutput[outName].push(ids[m]);
                }
            }
        }
        var cur = "";
        try { cur = deskId(workspace.currentDesktop); } catch (e) {}
        var perOutput = {};
        try {
            var screens = workspace.screens || [];
            for (var s = 0; s < screens.length; s++) {
                var screen = screens[s];
                var screenName = String(screen.name || "");
                if (screenName) {
                    perOutput[screenName] = deskId(workspace.currentDesktopForScreen(screen));
                }
            }
        } catch (e3) {}
        try {
            for (var pendingScreen in pendingDesktopByScreen) {
                if (Object.prototype.hasOwnProperty.call(pendingDesktopByScreen, pendingScreen)) {
                    var pendingId = pendingDesktopByScreen[pendingScreen];
                    if (perOutput[pendingScreen] === pendingId) {
                        // KWin ya confirmó el cambio; dejamos de forzarlo.
                        delete pendingDesktopByScreen[pendingScreen];
                    } else {
                        // KWin todavía reporta el anterior: mantenemos el nuevo.
                        perOutput[pendingScreen] = pendingId;
                    }
                }
            }
        } catch (ePending) {}
        var focusedScreen = "";
        try {
            var awScreen = workspace.activeWindow && workspace.activeWindow.output;
            if (awScreen) { focusedScreen = String(awScreen.name || ""); }
        } catch (e4) {}
        if (!focusedScreen) {
            try { focusedScreen = String(workspace.activeScreen.name || ""); } catch (e5) {}
        }
        var act = { caption: "", class: "", uuid: "" };
        try {
            var aw = workspace.activeWindow;
            if (aw) {
                act.caption = String(aw.caption || "");
                act.class = String(aw.resourceClass || aw.resourceName || "");
                try { act.uuid = String(aw.internalId || ""); } catch (e2) {}
            }
        } catch (e) {}
        callDBus("org.ezku.Desktops", "/Desktops", "org.ezku.Desktops",
            "PushState", JSON.stringify({ current: cur, desktops: list, occupied: occ, active: act,
                                          windows: windowRecords(),
                                          perOutput: perOutput, focusedScreen: focusedScreen,
                                          occupiedPerOutput: occByOutput }));
    } catch (e) { /* demonio aún no corre; reintentará en el próximo cambio */ }
}

function windowList() {
    try {
        if (workspace.stackingOrder && workspace.stackingOrder.length) { return workspace.stackingOrder; }
    } catch (e) {}
    try {
        if (workspace.clientList) { return workspace.clientList(); }
    } catch (e) {}
    return [];
}

function deskIds(c) {
    var out = [];
    try {
        var arr = c.desktops;
        if (arr && arr.length) {
            for (var i = 0; i < arr.length; i++) {
                var id = deskId(arr[i]);
                if (id && out.indexOf(id) === -1) { out.push(id); }
            }
            if (out.length) { return out; }
        }
    } catch (e) {}
    try {
        var single = deskId(c.desktop);
        if (single) { out.push(single); }
    } catch (e) {}
    return out;
}

function watchClient(c) {
    try {
        if (c.desktopChanged && c.desktopChanged.connect) { c.desktopChanged.connect(push); }
    } catch (e) {}
    try {
        if (c.skipTaskbarChanged && c.skipTaskbarChanged.connect) { c.skipTaskbarChanged.connect(push); }
    } catch (e) {}
    try {
        if (c.outputChanged && c.outputChanged.connect) { c.outputChanged.connect(push); }
    } catch (e) {}
    try {
        if (c.onAllDesktopsChanged && c.onAllDesktopsChanged.connect) { c.onAllDesktopsChanged.connect(push); }
    } catch (e) {}
    try {
        if (c.captionChanged && c.captionChanged.connect) {
            c.captionChanged.connect(function () {
                try { if (workspace.activeWindow === c) { push(); } } catch (e) {}
            });
        }
    } catch (e) {}
    // Movimiento/redimensionado: la barra y el dock leen la geometría para
    // apartarse cuando una ventana se acerca a su borde.
    onConnect(c, "frameGeometryChanged", scheduleGeometryPush);
    onConnect(c, "geometryChanged", scheduleGeometryPush);
    onConnect(c, "moveResizedChanged", scheduleGeometryPush);
    onConnect(c, "minimizedChanged", push);
}

function onConnect(obj, name, fn) {
    try {
        if (obj && obj[name] && obj[name].connect) { obj[name].connect(fn); return true; }
    } catch (e) {}
    return false;
}

try {
    var initial = windowList();
    for (var k = 0; k < initial.length; k++) { watchClient(initial[k]); }
    onConnect(workspace, "clientAdded", function (c) { watchClient(c); push(); });
    onConnect(workspace, "windowAdded", function (c) { watchClient(c); push(); });
    onConnect(workspace, "clientRemoved", push);
    onConnect(workspace, "windowRemoved", push);
    onConnect(workspace, "currentDesktopChanged", onDesktopChanged);
    onConnect(workspace, "desktopsChanged", push);
    onConnect(workspace, "windowActivated", push);
    onConnect(workspace, "clientActivated", push);
    onConnect(workspace, "activeWindowChanged", push);
    onConnect(workspace, "activeOutputChanged", push);
} catch (e) {}

push();

// Al inicio de la sesión KWin puede cargar este script antes de que el
// demonio esté escuchando: el push inicial se pierde y el caché se queda con
// las ventanas del arranque anterior. Se reintenta durante un rato; en cuanto
// el demonio responde el estado queda fresco sin esperar a abrir una app.
var bootPushTimer = null;
var bootPushAttempts = 0;
try {
    bootPushTimer = new QTimer();
    bootPushTimer.interval = 2000;
    bootPushTimer.singleShot = false;
    bootPushTimer.timeout.connect(function () {
        bootPushAttempts += 1;
        if (bootPushAttempts > 20) { bootPushTimer.stop(); return; }
        push();
    });
    bootPushTimer.start();
} catch (e) {}

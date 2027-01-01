// Textos y opciones del panel de energía.
//
// Funciones puras, sin QML, para poder probarlas con node. `state` usa los
// valores de UPower, que son los mismos que da UPowerDeviceState.

var STATE_CHARGING = 1;
var STATE_DISCHARGING = 2;
var STATE_EMPTY = 3;
var STATE_FULL = 4;
var STATE_PENDING_CHARGE = 5;
var STATE_PENDING_DISCHARGE = 6;

var PROFILE_LABELS = {
    "power-saver": "Ahorro",
    "balanced": "Equilibrado",
    "performance": "Rendimiento"
};

var LOCK_MINUTES = [1, 5, 10, 15, 30];

// "2 h 5 min", "45 min"; vacío si UPower aún no tiene estimación.
function duration(seconds) {
    var total = Math.round(Number(seconds) / 60);
    if (!isFinite(total) || total <= 0)
        return "";
    var hours = Math.floor(total / 60);
    var minutes = total % 60;
    if (hours === 0)
        return minutes + " min";
    return minutes === 0 ? hours + " h" : hours + " h " + minutes + " min";
}

function stateText(state, timeToEmpty, timeToFull) {
    var left;
    if (state === STATE_CHARGING) {
        left = duration(timeToFull);
        return left ? "Cargando · " + left + " para completarse" : "Cargando";
    }
    if (state === STATE_DISCHARGING) {
        left = duration(timeToEmpty);
        return left ? "En uso · quedan " + left : "En uso";
    }
    if (state === STATE_FULL)
        return "Carga completa";
    // Con límite de carga, el portátil se queda aquí aunque siga enchufado.
    if (state === STATE_PENDING_CHARGE)
        return "Conectada, sin cargar";
    if (state === STATE_PENDING_DISCHARGE)
        return "En espera";
    if (state === STATE_EMPTY)
        return "Agotada";
    return "Estado desconocido";
}

function profileOptions(choices) {
    return (choices || []).map(function (key) {
        return { key: key, label: PROFILE_LABELS[key] || key };
    });
}

// Los minutos de siempre más el valor actual, si se puso otro desde KDE.
function lockOptions(current) {
    var values = LOCK_MINUTES.slice();
    if (current > 0 && values.indexOf(current) === -1)
        values.push(current);
    values.sort(function (a, b) { return a - b; });
    return values.map(function (minutes) {
        return { key: String(minutes), label: minutes + " min" };
    });
}

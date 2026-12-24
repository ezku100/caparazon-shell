// Nombres de icono de tema para los indicadores de la barra.
//
// Cuatro sitios de la barra dibujaban glifos de Nerd Font: el menu de sesion,
// el chip de audio, el selector de perfil de energia y el boton de encendido.
// Aqui viven las cadenas de nombres de tema que los sustituyen, y los umbrales
// del chip de audio, para poder probarlos con node igual que IconNames.js.
//
// Cada cadena va del nombre mas especifico al mas general y esta ordenada para
// que al menos uno resuelva en cada tema instalado (Tela-dark, Colloid-Dark,
// Reversal-dark, breeze, breeze-dark, Adwaita y Papirus). IconResolver prueba
// por su cuenta las variantes -symbolic, asi que basta el nombre base.
//
// Las funciones devuelven copias: el QML nunca recibe la tabla compartida.

var SESSION = {
    "lock": ["system-lock-screen"],
    "logout": ["system-log-out", "application-exit"],
    "suspend": ["system-suspend", "system-suspend-hibernate", "system-shutdown"],
    "shutdown": ["system-shutdown"],
    "reboot": ["system-reboot"]
};

var POWER_BUTTON = ["system-shutdown", "preferences-system-power"];

// Engranaje de los ajustes rápidos: "preferences-system" resuelve en todos
// los temas (no hay "settings-gear" en ninguno de ellos).
var QUICK_SETTINGS = ["preferences-system", "preferences-system-symbolic"];

var SPEAKER = {
    "muted": ["audio-volume-muted"],
    "low": ["audio-volume-low"],
    "medium": ["audio-volume-medium"],
    "high": ["audio-volume-high"]
};

var MICROPHONE = {
    "on": ["audio-input-microphone", "microphone-sensitivity-medium", "microphone"],
    "muted": ["microphone-sensitivity-muted", "mic-off", "audio-input-microphone"]
};

var POWER_PROFILE = {
    "power-saver": ["power-profile-power-saver-symbolic",
                    "battery-profile-powersave", "battery-low"],
    // SteamOS llama "low-power" al perfil de ahorro.
    "low-power": ["power-profile-power-saver-symbolic",
                  "battery-profile-powersave", "battery-low"],
    "balanced": ["power-profile-balanced-symbolic",
                 "battery-profile-balanced", "battery-low"],
    "performance": ["power-profile-performance-symbolic",
                    "battery-profile-performance", "battery-low"]
};

// Estados de la batería. Tela-circle-black-dark (el tema activo en SteamOS)
// sólo trae las variantes -symbolic de los estados de carga; se nombran de
// forma explícita para que la cadena no dependa de la herencia con Papirus y
// para cubrir también los temas que no tienen battery-medium (breeze cae a
// battery-good). Los umbrales son los mismos del anillo y de los avisos.
var BATTERY = {
    "charging-full": ["battery-full-charging",
                      "battery-full-charging-symbolic",
                      "battery-good-charging",
                      "battery-good-charging-symbolic",
                      "battery", "battery-symbolic"],
    "charging-good": ["battery-good-charging",
                      "battery-good-charging-symbolic",
                      "battery-full-charging",
                      "battery-full-charging-symbolic",
                      "battery", "battery-symbolic"],
    "charging-medium": ["battery-medium-charging",
                        "battery-medium-charging-symbolic",
                        "battery-good-charging",
                        "battery-good-charging-symbolic",
                        "battery-full-charging",
                        "battery-full-charging-symbolic",
                        "battery", "battery-symbolic"],
    "charging-low": ["battery-low-charging",
                     "battery-low-charging-symbolic",
                     "battery-caution-charging",
                     "battery-caution-charging-symbolic",
                     "battery-good-charging",
                     "battery-good-charging-symbolic",
                     "battery", "battery-symbolic"],
    "charging-empty": ["battery-empty-charging",
                       "battery-empty-charging-symbolic",
                       "battery-caution-charging",
                       "battery-caution-charging-symbolic",
                       "battery-low-charging",
                       "battery-low-charging-symbolic",
                       "battery", "battery-symbolic"],
    "plugged": ["battery-full-charged",
                "battery-full-charged-symbolic",
                "battery-full", "battery-full-symbolic",
                "battery-good", "battery-good-symbolic",
                "battery", "battery-symbolic"],
    "full": ["battery-full", "battery-full-symbolic",
             "battery-good", "battery-good-symbolic",
             "battery", "battery-symbolic"],
    "good": ["battery-good", "battery-good-symbolic",
             "battery-full", "battery-full-symbolic",
             "battery", "battery-symbolic"],
    "medium": ["battery-medium", "battery-medium-symbolic",
               "battery-good", "battery-good-symbolic",
               "battery-low", "battery-low-symbolic",
               "battery", "battery-symbolic"],
    "low": ["battery-low", "battery-low-symbolic",
            "battery-caution", "battery-caution-symbolic",
            "battery-empty", "battery-empty-symbolic",
            "battery", "battery-symbolic"],
    "empty": ["battery-empty", "battery-empty-symbolic",
              "battery-caution", "battery-caution-symbolic",
              "battery-low", "battery-low-symbolic",
              "battery", "battery-symbolic"]
};

// Tile de luz nocturna: el icono no cambia con el nivel.
var NIGHT_LIGHT = ["night-light", "redshift", "weather-clear-night", "contrast"];

// Nombres de los iconos lineales de la barra. Las cadenas de arriba quedan
// como respaldo tematico (IconResolver.firstOf); estos nombres son los que
// pinta LineIcon por defecto.
var SESSION_LINE = {
    "lock": "lock",
    "logout": "logout",
    "suspend": "suspend",
    "shutdown": "shutdown",
    "reboot": "reboot"
};

var POWER_BUTTON_LINE = "power";
var QUICK_SETTINGS_LINE = "settings";
var UPDATE_LINE = "update";
var NIGHT_LIGHT_LINE = "nightlight";

var POWER_PROFILE_LINE = {
    "power-saver": "saver",
    "low-power": "saver",
    "balanced": "balanced",
    "performance": "performance"
};

// Umbrales del chip de audio: los mismos que tenia la version con glifos.
var SILENCE_LEVEL = 0.001;
var LOW_LEVEL = 0.40;
var HIGH_LEVEL = 0.75;

// Umbral de bateria baja para el icono lineal: el mismo del indicador.
var BATTERY_LOW_LEVEL = 20;

// Copia de la lista, para que nadie modifique la tabla por accidente.
function copy(names) {
    return names ? names.slice() : [];
}

// Nombres para una accion del menu de sesion; vacio si la accion no existe.
function sessionNames(action) {
    return copy(SESSION[String(action || "")]);
}

// Nombres del boton de la barra que abre el menu de sesion.
function powerButtonNames() {
    return copy(POWER_BUTTON);
}

// Nombres del engranaje de configs rapidas.
function quickSettingsNames() {
    return copy(QUICK_SETTINGS);
}

// Nombres del indicador de batería. Cargando manda sobre el estado de
// conexión; enchufada y llena usa el icono de carga completa. El porcentaje
// se recorta a 0..100 por si UPower entrega un valor fuera de rango.
function batteryNames(percentage, charging, pluggedIn) {
    var value = typeof percentage === "number" && isFinite(percentage)
        ? Math.max(0, Math.min(100, percentage))
        : 0;
    var state;
    if (charging === true) {
        state = value >= 80 ? "charging-full"
            : value >= 55 ? "charging-good"
            : value >= 35 ? "charging-medium"
            : value >= 15 ? "charging-low"
            : "charging-empty";
    } else if (pluggedIn === true) {
        state = "plugged";
    } else {
        state = value >= 80 ? "full"
            : value >= 55 ? "good"
            : value >= 35 ? "medium"
            : value >= 15 ? "low"
            : "empty";
    }
    return copy(BATTERY[state]);
}

// Icono del tile de luz nocturna.
function nightLightNames() {
    return copy(NIGHT_LIGHT);
}

// Nombres del perfil de energia; un perfil desconocido se dibuja como
// equilibrado, que es lo que hacia el glifo vacio de antes.
function powerProfileNames(profile) {
    return copy(POWER_PROFILE[String(profile || "")] || POWER_PROFILE["balanced"]);
}

// Nombres del chip de audio. Silenciado manda sobre el nivel; en el altavoz el
// nivel reparte bajo, medio y alto; el microfono solo tiene dos estados.
function volumeNames(muted, level, microphone) {
    var value = typeof level === "number" && isFinite(level) ? level : 0;
    var silenced = muted === true || value <= SILENCE_LEVEL;

    if (microphone === true)
        return copy(silenced ? MICROPHONE["muted"] : MICROPHONE["on"]);

    if (silenced)
        return copy(SPEAKER["muted"]);
    if (value < LOW_LEVEL)
        return copy(SPEAKER["low"]);
    if (value < HIGH_LEVEL)
        return copy(SPEAKER["medium"]);
    return copy(SPEAKER["high"]);
}

// Icono lineal de una accion del menu de sesion; "" si la accion no existe.
function sessionLineName(action) {
    return SESSION_LINE[String(action || "")] || "";
}

function powerButtonLineName() {
    return POWER_BUTTON_LINE;
}

function quickSettingsLineName() {
    return QUICK_SETTINGS_LINE;
}

function updateLineName() {
    return UPDATE_LINE;
}

// Icono lineal del perfil de energia; un perfil desconocido se dibuja como
// equilibrado, igual que su cadena de tema.
function powerProfileLineName(profile) {
    return POWER_PROFILE_LINE[String(profile || "")]
        || POWER_PROFILE_LINE["balanced"];
}

// Cargando manda sobre conectada; sin enchufe, por debajo del umbral de la
// bateria baja se usa battery-low. El porcentaje se recorta a 0..100.
function batteryLineName(percentage, charging, pluggedIn) {
    var value = typeof percentage === "number" && isFinite(percentage)
        ? Math.max(0, Math.min(100, percentage))
        : 0;
    if (charging === true)
        return "battery-charging";
    if (pluggedIn === true)
        return "battery";
    if (value <= BATTERY_LOW_LEVEL)
        return "battery-low";
    return "battery";
}

function nightLightLineName() {
    return NIGHT_LIGHT_LINE;
}

// Icono lineal del chip de audio, con los mismos umbrales que volumeNames.
function volumeLineName(muted, level, microphone) {
    var value = typeof level === "number" && isFinite(level) ? level : 0;
    var silenced = muted === true || value <= SILENCE_LEVEL;

    if (microphone === true)
        return silenced ? "mic-muted" : "mic";

    if (silenced)
        return "volume-muted";
    if (value < LOW_LEVEL)
        return "volume-low";
    if (value < HIGH_LEVEL)
        return "volume-medium";
    return "volume-high";
}

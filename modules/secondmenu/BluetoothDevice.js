// Ayudas del Bluetooth de Configs rápidas.
//
// BlueZ da el icono de cada dispositivo con su propio nombre ("audio-headset")
// y el tema de iconos usa los suyos ("audio-headphones"). Aquí se traducen
// los nombres y se formatea la batería, para que la tile y el menú de
// dispositivos digan lo mismo.

function iconNames(device) {
    var hint = String((device && device.icon) || "");
    var names = [];
    if (hint.length === 0)
        return names;
    names.push(hint);
    if (hint.indexOf("headset") >= 0 || hint.indexOf("headphone") >= 0)
        names.push("audio-headphones", "audio-headset");
    else if (hint.indexOf("phone") >= 0 || hint.indexOf("mobile") >= 0)
        names.push("phone");
    else if (hint.indexOf("keyboard") >= 0)
        names.push("input-keyboard");
    else if (hint.indexOf("mouse") >= 0)
        names.push("input-mouse");
    else if (hint.indexOf("camera") >= 0 || hint.indexOf("webcam") >= 0)
        names.push("camera-web");
    else if (hint.indexOf("printer") >= 0)
        names.push("printer");
    else if (hint.indexOf("speaker") >= 0)
        names.push("audio-headphones");
    return names;
}

// La batería sólo aparece si el dispositivo la publica (los navegadores y los
// altavoces de escritorio no la tienen).
function batteryText(device, upowerDevices) {
    if (!device)
        return "";
    if (device.batteryAvailable === true) {
        var level = Math.round(Number(device.battery));
        if (isFinite(level) && level >= 0 && level <= 100)
            return level + " %";
    }
    // Respaldo UPower: el mando y otros dispositivos publican ahí su
    // batería. La ruta nativa lleva la MAC con "o" por separador.
    var address = String(device.address || "").toLowerCase()
        .replace(/:/g, "o");
    var name = deviceName(device).toLowerCase();
    if (!upowerDevices)
        return "";
    for (var i = 0; i < upowerDevices.length; ++i) {
        var item = upowerDevices[i];
        var path = String((item && item.nativePath) || "").toLowerCase();
        var model = String((item && item.model) || "").toLowerCase();
        if ((address.length > 0 && path.indexOf(address) >= 0)
                || (name.length > 0 && model === name)) {
            var pct = Math.round(Number(item.percentage) * 100);
            if (isFinite(pct) && pct >= 0 && pct <= 100)
                return pct + " %";
        }
    }
    return "";
}

function deviceName(device) {
    if (!device)
        return "";
    return String(device.name || device.deviceName || "");
}

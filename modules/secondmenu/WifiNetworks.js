.pragma library

// Datos de una red WiFi para el menú de redes.
//
// Quickshell.Networking entrega las redes como objetos Network: el nombre
// viene en `name` y la señal en `signalStrength` (de 0 a 1). NetworkManager
// marca las redes ocultas dejando el nombre vacío.
//
// La lógica vive aquí y no dentro del QML para poder comprobarla con node.

// Los iconos de señal, de más a menos.
function signalIcon(strength) {
    const value = Number(strength);
    if (!isFinite(value) || value <= 0)
        return ["network-wireless-signal-excellent", "network-wireless"];
    if (value >= 0.75)
        return ["network-wireless-signal-excellent", "network-wireless"];
    if (value >= 0.5)
        return ["network-wireless-signal-good", "network-wireless"];
    if (value >= 0.25)
        return ["network-wireless-signal-weak", "network-wireless"];
    return ["network-wireless-signal-low", "network-wireless"];
}

// El nombre de la red; las ocultas no lo tienen.
function label(network) {
    if (!network)
        return "Red";
    const name = String(network.name || "").trim();
    return name.length > 0 ? name : "Red oculta";
}

// La red conectada, si la hay.
function connectedName(network) {
    if (!network || !network.connected)
        return "";
    return label(network);
}

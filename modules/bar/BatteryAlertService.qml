import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import "../../theme"

// Avisos de batería baja inspirados en Ambxst: una sola instancia en toda la
// shell (no uno por pantalla). Avisa al cruzar el umbral de batería baja y el
// crítico sin cargador y se rearma al enchufar el cargador o recuperar nivel.
// Los umbrales y el interruptor viven en BatterySettings (battery.json) y se
// aplican en caliente sin reiniciar la shell.
Item {
    id: root

    readonly property var device: UPower.displayDevice
    // No alertar con el valor por defecto del proxy UPower: al arrancar el
    // servicio, displayDevice existe con type Battery pero aún no ha llegado
    // su primera lectura (ready=false, percentage=0, state Unknown). Ese 0 %
    // transitorio disparaba una notificación crítica falsa en cada arranque.
    readonly property bool available: root.device !== null
        && root.device !== undefined
        && root.device.ready === true
        && root.device.isPresent !== false
        && root.device.type === UPowerDeviceType.Battery
        && root.device.state !== UPowerDeviceState.Unknown
    readonly property int percentage: root.available
        ? Math.max(0, Math.min(100, Math.round(root.device.percentage * 100)))
        : 0
    readonly property bool pluggedIn: root.available
        && (root.device.state === UPowerDeviceState.Charging
            || root.device.state === UPowerDeviceState.FullyCharged
            || root.device.state === UPowerDeviceState.PendingCharge
            || UPower.onBattery === false)

    // Fallback a los umbrales históricos mientras BatterySettings aún no ha
    // terminado de leer battery.json.
    readonly property bool alertsEnabled: BatterySettings.loaded
        ? BatterySettings.enabled : true
    readonly property int warningThreshold: BatterySettings.loaded
        ? BatterySettings.warningThreshold : 20
    readonly property int criticalThreshold: BatterySettings.loaded
        ? BatterySettings.criticalThreshold : 10

    property int lastAlertThreshold: 0
    // Nivel del último aviso activo: 0 ninguno, 1 baja, 2 crítica. Evita
    // repetir el mismo aviso si cambia el umbral estando ya por debajo.
    property int lastAlertLevel: 0

    function thresholdFor(pct) {
        if (!BatterySettings.loaded)
            return pct <= 10 ? 10 : (pct <= 20 ? 20 : 0);
        if (pct <= root.criticalThreshold)
            return root.criticalThreshold;
        if (pct <= root.warningThreshold)
            return root.warningThreshold;
        return 0;
    }

    function levelFor(threshold) {
        if (threshold === 0)
            return 0;
        if (threshold === root.criticalThreshold)
            return 2;
        return 1;
    }

    function evaluate() {
        if (!root.available || root.pluggedIn || !root.alertsEnabled) {
            root.lastAlertThreshold = 0;
            root.lastAlertLevel = 0;
            return;
        }
        const pct = root.percentage;
        // Un 0 % real es imposible en un sistema operativo en marcha; si
        // llega, es una lectura incompleta y no debe convertirse en aviso.
        if (!(pct > 0)) {
            root.lastAlertThreshold = 0;
            root.lastAlertLevel = 0;
            return;
        }
        const threshold = root.thresholdFor(pct);
        const level = root.levelFor(threshold);
        if (level === 0) {
            root.lastAlertThreshold = 0;
            root.lastAlertLevel = 0;
            return;
        }
        // Mismo nivel que el último aviso: el umbral pudo cambiar estando ya
        // por debajo; se actualiza el umbral activo sin duplicar el aviso.
        if (level === root.lastAlertLevel) {
            root.lastAlertThreshold = threshold;
            return;
        }
        // La batería se recuperó dentro de la zona de aviso: no se avisa de
        // nuevo, pero se rearma el nivel para un futuro descenso.
        if (level < root.lastAlertLevel) {
            root.lastAlertThreshold = threshold;
            root.lastAlertLevel = level;
            return;
        }
        root.lastAlertThreshold = threshold;
        root.lastAlertLevel = level;
        root.sendAlert(threshold, pct);
    }

    function sendAlert(threshold, pct) {
        const critical = threshold === root.criticalThreshold;
        const title = critical ? "Batería crítica" : "Batería baja";
        const body = critical
            ? "Queda " + pct + " % de batería. Conecta el cargador o activa Ahorro."
            : "Queda " + pct + " % de batería. Activa Ahorro para estirar la carga.";
        const icon = "battery-caution";
        const timeout = "10000";
        // notify-send habla con nuestro propio NotificationServer, así el
        // aviso sale como chip, suena y queda en el historial. Si no está
        // instalado o falla, se llama a la misma API por gdbus (D-Bus).
        const script = [
            "if command -v notify-send >/dev/null 2>&1; then",
            "  notify-send -a \"$1\" -u \"$2\" -i \"$3\" -t \"$4\" \"$5\" \"$6\" && exit 0",
            "fi",
            "if command -v gdbus >/dev/null 2>&1; then",
            "  if [ \"$2\" = critical ]; then",
            "    hints=\"{'urgency': <byte 2>}\"",
            "  else",
            "    hints=\"{'urgency': <byte 1>}\"",
            "  fi",
            "  exec gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify \"$1\" 0 \"$3\" \"$5\" \"$6\" \"@as []\" \"$hints\" \"$4\"",
            "fi",
            "exit 1"
        ].join("\n");
        Quickshell.execDetached([
            "sh", "-c", script, "caparazon-battery-alert",
            "Caparazón",
            critical ? "critical" : "normal",
            icon,
            timeout,
            title,
            body
        ]);
    }

    onPercentageChanged: root.evaluate()
    onPluggedInChanged: root.evaluate()
    onAvailableChanged: root.evaluate()
    onAlertsEnabledChanged: root.evaluate()
    onWarningThresholdChanged: root.evaluate()
    onCriticalThresholdChanged: root.evaluate()
    Component.onCompleted: Qt.callLater(root.evaluate)
}

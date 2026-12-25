import Quickshell
import Quickshell.Io
import QtQuick

// Una sola instancia para toda la shell: evita un proceso de muestreo por
// monitor. El script entrega los valores una vez por segundo.
Item {
    id: root
    visible: false

    property int cpu: 0
    property int ram: 0
    property int gpu: 0
    property int swap: 0
    property int network: 0
    property real networkRxBytes: 0
    property real networkTxBytes: 0
    property int temperature: 0
    property int diskUsage: 0
    property real diskTotalSize: 0
    property real diskTotalUsed: 0
    property real diskTotalAvail: 0
    property var disks: []
    property string powerProfile: "balanced"
    // Modelo de CPU una sola vez al arrancar, para la cabecera del panel.
    property string cpuModel: ""

    // Historial para los gráficos del panel: una muestra por segundo con los
    // últimos dos minutos.
    readonly property int historySize: 120
    property var samples: []

    // Medidores apagados desde la barra (por clave: cpu, ram, gpu, ...). Se
    // guardan en disco para que sigan apagados tras reiniciar la shell.
    readonly property string metersPath: Quickshell.env("HOME")
        + "/.config/caparazon-shell/meters.json"
    property var hiddenMeters: []

    function clamp(value) {
        return Math.max(0, Math.min(100, Math.round(Number(value) || 0)));
    }

    function formatRate(bytesPerSec) {
        const b = Math.max(0, Number(bytesPerSec) || 0);
        if (b < 1024)
            return Math.round(b) + " B/s";
        if (b < 1024 * 1024) {
            const kb = b / 1024;
            return (kb < 100 ? kb.toFixed(1) : Math.round(kb)) + " KB/s";
        }
        if (b < 1024 * 1024 * 1024)
            return (b / (1024 * 1024)).toFixed(1) + " MB/s";
        return (b / (1024 * 1024 * 1024)).toFixed(2) + " GB/s";
    }

    function formatBytes(bytes) {
        const b = Math.max(0, Number(bytes) || 0);
        if (b < 1024)
            return Math.round(b) + " B";
        if (b < 1024 * 1024)
            return Math.round(b / 1024) + " KB";
        if (b < 1024 * 1024 * 1024)
            return Math.round(b / (1024 * 1024)) + " MB";
        if (b < 1024 * 1024 * 1024 * 1024) {
            const gb = b / (1024 * 1024 * 1024);
            return (gb < 10 ? gb.toFixed(1) : Math.round(gb)) + " GB";
        }
        return (b / (1024 * 1024 * 1024 * 1024)).toFixed(2) + " TB";
    }

    function disksSummaryTip() {
        const list = root.disks || [];
        if (list.length === 0)
            return "Discos " + root.diskUsage + "%";
        const lines = [];
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            if (!d)
                continue;
            lines.push(d.label + "  " + d.percent + "% · "
                + root.formatBytes(d.used) + " usados · "
                + root.formatBytes(d.avail) + " libres");
        }
        return lines.join("\n");
    }

    // "AMD Ryzen 5 5600G with Radeon Graphics" -> "Ryzen 5 5600G".
    function cleanCpuModel(raw) {
        let name = String(raw || "").replace(/\s+/g, " ").trim();
        if (name.length === 0)
            return "";
        name = name.replace(/^(AMD|Intel|ARM|Qualcomm)\s+/i, "");
        name = name.replace(/\s+with\s+.*$/i, "");
        name = name.replace(/\s+Processor$/i, "");
        return name;
    }

    function pushSample(sample) {
        const next = root.samples.concat([sample]);
        root.samples = next.length > root.historySize
            ? next.slice(next.length - root.historySize)
            : next;
    }

    function isHidden(key) {
        return root.hiddenMeters.indexOf(key) >= 0;
    }

    function toggleMeter(key) {
        const next = root.hiddenMeters.slice();
        const index = next.indexOf(key);
        if (index >= 0)
            next.splice(index, 1);
        else
            next.push(key);
        root.saveMeters(next);
    }

    function restoreMeters() {
        root.saveMeters([]);
    }

    // El estado en memoria se actualiza al instante: la interfaz no debe
    // esperar a que el archivo se relea. El archivo solo lo recuerda.
    function saveMeters(meters) {
        root.hiddenMeters = meters;
        metersAdapter.hidden = meters;
        metersFile.writeAdapter();
    }

    // El adaptador carga de forma asíncrona: al terminar se copia lo guardado
    // en memoria, que es lo que consultan los anillos de la barra.
    function adoptStoredMeters() {
        const stored = metersAdapter.hidden;
        const meters = [];
        if (stored) {
            for (let index = 0; index < stored.length; index++)
                meters.push(String(stored[index]));
        }
        root.hiddenMeters = meters;
    }

    FileView {
        id: metersFile
        path: root.metersPath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.adoptStoredMeters()

        JsonAdapter {
            id: metersAdapter
            property var hidden: []
        }
    }

    // Nombre comercial del procesador, leído una sola vez de /proc/cpuinfo.
    Process {
        id: cpuModelProc
        running: true
        command: [
            "bash", "-c",
            "awk -F': ' '/^model name/{print $2; exit}' /proc/cpuinfo"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.cpuModel = root.cleanCpuModel(String(text || ""));
            }
        }
    }

    // Crea la carpeta y el archivo con la forma esperada antes de leerlo.
    Process {
        id: metersInit
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"hidden\":[]}' > \"$2\"",
            "bash",
            Quickshell.env("HOME") + "/.config/caparazon-shell",
            root.metersPath
        ]
        onExited: metersFile.reload()
    }

    Process {
        id: sampler
        running: true
        command: ["bash", Quickshell.shellPath("modules/bar/resource-monitor.sh")]
        stdout: SplitParser {
            onRead: function(line) {
                const fields = line.trim().split(/\s+/);
                if (fields.length < 6)
                    return;

                root.cpu = clamp(fields[0]);
                root.ram = clamp(fields[1]);
                root.gpu = clamp(fields[2]);
                root.swap = clamp(fields[3]);
                root.network = clamp(fields[4]);
                root.powerProfile = fields[5] || "balanced";
                root.temperature = Math.max(0, Math.round(Number(fields[6]) || 0));
                root.networkRxBytes = Math.max(0, Number(fields[7]) || 0);
                root.networkTxBytes = Math.max(0, Number(fields[8]) || 0);
                root.pushSample([
                    root.cpu, root.ram, root.gpu,
                    root.swap, root.network, root.temperature,
                    root.diskUsage, root.networkRxBytes, root.networkTxBytes]);
            }
        }
    }

    // Muestreo de discos montados cada 15 s (espacio ocupado y libre).
    Process {
        id: disksProbe
        running: true
        command: ["python3", Quickshell.shellPath("modules/bar/disks-info.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(String(text || "{}"));
                    root.diskUsage = clamp(data.overallPercent);
                    root.diskTotalSize = Math.max(0, Number(data.totalSize) || 0);
                    root.diskTotalUsed = Math.max(0, Number(data.totalUsed) || 0);
                    root.diskTotalAvail = Math.max(0, Number(data.totalAvail) || 0);
                    root.disks = Array.isArray(data.disks) ? data.disks : [];
                } catch (e) {
                    // Si el parseo falla se conservan las últimas lecturas.
                }
            }
        }
    }

    Timer {
        id: disksTimer
        interval: 15000
        repeat: true
        running: true
        onTriggered: {
            if (!disksProbe.running)
                disksProbe.running = true;
        }
    }
}

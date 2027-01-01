pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

/*
  Estado de actualización de la shell.

  Un proceso pregunta cada diez minutos (y veinte segundos después de
  arrancar) si el clon tiene commits nuevos en la rama de origen. La barra
  enseña el aviso y Configs el botón para actualizar. El archivo
  ~/.config/caparazon/update.conf lo escribe install.sh con la ruta del
  clon, la rama y la copia activa de la shell.
*/
Item {
    id: root
    visible: false

    readonly property string configPath:
        Quickshell.env("HOME") + "/.config/caparazon/update.conf"
    readonly property string binDir: Quickshell.env("HOME") + "/.local/bin"
    readonly property string checkScript: binDir + "/caparazon-update-check.sh"
    readonly property string updateScript: binDir + "/caparazon-update.sh"

    property string repo: ""
    property string branch: "main"
    property string shellDir: ""
    property bool loaded: false

    // Versión visible y preferencias de actualización. Las preferencias
    // viven en update-prefs.json para no mezclarlas con update.conf, que
    // escribe install.sh (ahí están el repo, la rama y la copia activa).
    readonly property string shellVersion: "3.4.2"
    property bool autoCheck: true
    property string channel: "stable"
    property bool backgroundDownload: false
    property real lastCheckedAt: 0
    property bool prefsLoaded: false
    readonly property string channelLabel: root.channel === "beta"
        ? "Beta" : (root.channel === "dev" ? "Desarrollo" : "Estable")
    readonly property string channelRelease: root.channel === "stable"
        ? "Release" : root.channelLabel
    readonly property string prefsPath:
        Quickshell.env("HOME") + "/.config/caparazon/update-prefs.json"

    // idle | checking | uptodate | available | offline | norepo | error | updating
    property string state: "idle"
    property int behind: 0
    property bool dirty: false
    // Rutas (relativas al repo) de los cambios locales que bloquean la
    // actualización; el panel los señala para identificar el parche.
    property var dirtyFiles: []

    readonly property bool pending: root.behind > 0
    readonly property bool available: root.state === "available"
    readonly property bool busy: root.state === "checking" || root.state === "updating"

    readonly property string pendingText: root.behind === 1
        ? "1 commit nuevo en " + root.branch + "."
        : root.behind + " commits nuevos en " + root.branch + "."

    function validChannel(value) {
        return value === "stable" || value === "beta" || value === "dev";
    }

    function setAutoCheck(value) {
        const wanted = value === true;
        if (root.autoCheck === wanted)
            return;
        root.autoCheck = wanted;
        if (!wanted)
            startup.stop();
        root.savePrefs();
    }

    function setChannel(value) {
        if (!root.validChannel(value))
            return;
        if (root.channel === value)
            return;
        root.channel = value;
        root.savePrefs();
    }

    function setBackgroundDownload(value) {
        const wanted = value === true;
        if (root.backgroundDownload === wanted)
            return;
        root.backgroundDownload = wanted;
        root.savePrefs();
    }

    function startIfReady() {
        if (root.loaded && root.prefsLoaded && root.autoCheck
                && root.state === "idle")
            startup.start();
    }

    function refresh() {
        if (!root.loaded || root.repo === "" || root.state === "updating"
                || checkProcess.running)
            return;
        root.state = "checking";
        checkProcess.running = true;
    }

    function applyCheck(text) {
        // Primera línea: el estado. Siguientes: los archivos con cambios
        // locales (cuando el chequeo los reporta).
        const lines = text.trim().split("\n");
        const parts = (lines[0] || "").trim().split(/\s+/);
        const head = parts[0] || "";
        const files = [];
        for (let i = 1; i < lines.length; ++i) {
            const file = lines[i].trim();
            if (file.length > 0)
                files.push(file);
        }
        if (head === "available") {
            root.behind = parseInt(parts[1], 10) || 0;
            root.dirty = parts[2] === "dirty";
            root.dirtyFiles = files;
            root.state = "available";
        } else if (head === "uptodate") {
            root.behind = 0;
            root.dirty = false;
            root.dirtyFiles = [];
            root.state = "uptodate";
        } else if (head === "offline") {
            root.dirtyFiles = [];
            root.state = "offline";
        } else if (head === "norepo") {
            root.dirtyFiles = [];
            root.state = "norepo";
        } else {
            root.dirtyFiles = [];
            root.state = "error";
        }
        if (head !== "norepo") {
            root.lastCheckedAt = Date.now();
            root.savePrefs();
        }
    }

    function startUpdate() {
        if (root.state !== "available" || root.dirty)
            return;
        root.state = "updating";
        updateProcess.command = [
            "systemd-run", "--user", "--collect", "--unit=caparazon-update",
            "bash", root.updateScript, root.repo, root.shellDir, root.branch
        ];
        updateProcess.running = true;
    }

    function startFallback() {
        fallbackProcess.command = [
            "setsid", "--fork", "bash", root.updateScript,
            root.repo, root.shellDir, root.branch
        ];
        fallbackProcess.running = true;
    }

    Timer {
        id: periodic
        interval: 3600000
        repeat: true
        running: root.loaded && root.state !== "updating" && root.autoCheck
        onTriggered: if (root.autoCheck) root.refresh()
    }

    Timer {
        id: startup
        interval: 20000
        repeat: false
        onTriggered: if (root.autoCheck) root.refresh()
    }

    Timer {
        id: updatingTimeout
        interval: 45000
        repeat: false
        running: root.state === "updating"
        onTriggered: {
            if (root.state === "updating")
                root.state = "error";
        }
    }

    Process {
        id: checkProcess
        command: ["bash", root.checkScript, root.repo, root.branch]
        stdout: StdioCollector {
            onStreamFinished: root.applyCheck(text)
        }
        onExited: (exitCode) => {
            if (root.state === "checking")
                root.state = "error";
        }
    }

    Process {
        id: updateProcess
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.state === "updating")
                root.startFallback();
        }
    }

    Process {
        id: fallbackProcess
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.state === "updating")
                root.state = "error";
        }
    }

    FileView {
        id: confFile
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.state = "norepo"

        JsonAdapter {
            id: conf
            property string repo: ""
            property string branch: "main"
            property string shell: ""
        }
    }

    Connections {
        target: confFile
        function onLoaded() {
            if (root.loaded)
                return;

            root.repo = conf.repo;
            root.branch = conf.branch && conf.branch.length > 0
                ? conf.branch
                : "main";
            root.shellDir = conf.shell;
            root.loaded = true;
            root.startIfReady();
        }
    }

    // Preferencias de actualización (auto, canal y descarga en segundo
    // plano). Se escriben atómicamente con python3 para conservar el resto
    // de claves del archivo.
    readonly property string prefsPatch: [
        "import json, os, sys",
        "path = sys.argv[1]",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "data = {}",
        "try:",
        "    with open(path, encoding='utf-8') as handle:",
        "        loaded = json.load(handle)",
        "    if isinstance(loaded, dict):",
        "        data = loaded",
        "except (OSError, ValueError):",
        "    data = {}",
        "data['autoCheck'] = sys.argv[2] == '1'",
        "data['channel'] = sys.argv[3]",
        "data['backgroundDownload'] = sys.argv[4] == '1'",
        "data['lastCheckedAt'] = float(sys.argv[5])",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    json.dump(data, handle)",
        "os.replace(tmp, path)"
    ].join("\n")

    function savePrefs() {
        if (!root.prefsLoaded)
            return;
        prefsWriter.command = [
            "python3", "-c", root.prefsPatch,
            root.prefsPath,
            root.autoCheck ? "1" : "0",
            root.channel,
            root.backgroundDownload ? "1" : "0",
            String(root.lastCheckedAt)
        ];
        prefsWriter.running = true;
    }

    Process {
        id: prefsWriter
        onExited: prefsFile.reload()
    }

    FileView {
        id: prefsFile
        path: root.prefsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: prefsAdapter
            property bool autoCheck: true
            property string channel: "stable"
            property bool backgroundDownload: false
            property real lastCheckedAt: 0
        }
    }

    Connections {
        target: prefsFile
        function onLoaded() {
            if (root.prefsLoaded)
                return;
            root.autoCheck = prefsAdapter.autoCheck !== false;
            root.channel = root.validChannel(prefsAdapter.channel)
                ? prefsAdapter.channel : "stable";
            root.backgroundDownload = prefsAdapter.backgroundDownload === true;
            root.lastCheckedAt = Number(prefsAdapter.lastCheckedAt) || 0;
            root.prefsLoaded = true;
            root.startIfReady();
        }
        function onLoadFailed() {
            if (root.prefsLoaded)
                return;
            root.prefsLoaded = true;
            root.startIfReady();
        }
    }
}

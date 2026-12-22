import Quickshell
import Quickshell.Io
import QtQuick
import "../../theme"

/*
  Volumen de los sonidos de notificación.

  Vive en ~/.config/caparazon/sound.json junto al interruptor de sonidos
  de la tarjeta Shell de Configs. El fichero se parchea con python3 para
  no perder `enabled` ni claves futuras; así el volumen sobrevive a los
  reinicios de la shell y de la PC.

  shell.qml lee el mismo fichero con watchChanges y lo aplica en cada
  notificación, sin reiniciar nada.
*/
Item {
    id: root
    visible: false

    readonly property string settingsPath: ThemeStyle.configDir + "/sound.json"

    property int volume: 100
    property bool loaded: false

    // La escritura atómica reutiliza el patrón de ShellConfigPanel: leer el
    // JSON, cambiar sólo esta clave y renombrar el temporal.
    readonly property string patchScript: [
        "import json, os, sys",
        "path = sys.argv[1]",
        "volume = max(0, min(100, int(sys.argv[2])))",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "data = {}",
        "try:",
        "    with open(path, encoding='utf-8') as handle:",
        "        loaded = json.load(handle)",
        "    if isinstance(loaded, dict):",
        "        data = loaded",
        "except (OSError, ValueError):",
        "    data = {}",
        "data['notificationVolume'] = volume",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    json.dump(data, handle)",
        "os.replace(tmp, path)"
    ].join("\n")

    onVolumeChanged: save()

    function clamp(value) {
        const number = Math.round(Number(value));
        if (!isFinite(number))
            return 100;
        return Math.max(0, Math.min(100, number));
    }

    function setVolume(value) {
        const next = root.clamp(value);
        if (root.volume === next)
            return;
        root.volume = next;
    }

    function save() {
        if (!root.loaded)
            return;

        writer.command = [
            "python3", "-c", root.patchScript,
            root.settingsPath,
            String(root.volume)
        ];
        writer.running = true;
    }

    // Crea el fichero con las dos claves si todavía no existe.
    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"enabled\":true,\"notificationVolume\":100}' > \"$2\"",
            "bash",
            ThemeStyle.configDir,
            root.settingsPath
        ]
        onExited: file.reload()
    }

    Process {
        id: writer
        onExited: file.reload()
    }

    FileView {
        id: file
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.settingsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property bool enabled: true
            property int notificationVolume: 100
        }
    }

    Connections {
        target: file
        function onLoaded() {
            if (root.loaded)
                return;

            root.volume = root.clamp(adapter.notificationVolume);
            root.loaded = true;
        }
    }
}

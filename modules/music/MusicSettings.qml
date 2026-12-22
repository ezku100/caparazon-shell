import Quickshell
import Quickshell.Io
import QtQuick

/*
  Recuerda el modo compacto de la categoría Música.

  El fichero es un JSON mínimo: {"compact": true, "visualizer": "vinyl"}.
  Vive en la caché de Caparazón y se escribe de forma atómica (a un .tmp y
  renombrando), como el resto de estado del repo.
*/
Item {
    id: root
    visible: false

    readonly property string settingsDir: Quickshell.env("HOME") + "/.cache/caparazon"
    readonly property string settingsPath: settingsDir + "/music-panel.json"

    // Modo compacto actual. Cambiarlo guarda la elección.
    property bool compact: false

    // Visualizador del modo compacto: "vinyl" (disco) o "retro" (cassette).
    property string visualizer: "vinyl"

    // true cuando ya se leyó el fichero: antes de eso no se guarda nada,
    // para no pisar la preferencia con el valor por defecto.
    property bool loaded: false

    onCompactChanged: save()
    onVisualizerChanged: save()

    // Cambia el modo compacto desde el panel. Si el valor no cambia no hace
    // nada, así la carga inicial no reescribe el fichero.
    function setCompact(value) {
        if (root.compact === value)
            return;

        root.compact = value;
    }

    // Cambia el visualizador compacto: "vinyl" o "retro".
    function setVisualizer(value) {
        if (value !== "vinyl" && value !== "retro")
            return;
        if (root.visualizer === value)
            return;

        root.visualizer = value;
    }

    function save() {
        if (!loaded)
            return;

        adapter.compact = root.compact;
        adapter.visualizer = root.visualizer;
        file.writeAdapter();
    }

    // Crea el fichero si no existe, para que el FileView no falle al leer.
    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"compact\":false,\"visualizer\":\"vinyl\"}' > \"$2\"",
            "bash",
            root.settingsDir,
            root.settingsPath
        ]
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
            property bool compact: false
            property string visualizer: "vinyl"
        }
    }

    // `loaded` es una señal que se emite cuando el fichero ya está leído y el
    // adapter relleno. La propiedad homónima se pone a true al *empezar* la
    // carga asíncrona, así que leer el adapter con ella devolvía el valor por
    // defecto.
    Connections {
        target: file
        function onLoaded() {
            if (root.loaded)
                return;

            root.compact = adapter.compact;
            root.visualizer = adapter.visualizer === "retro" ? "retro" : "vinyl";
            root.loaded = true;
        }
    }
}

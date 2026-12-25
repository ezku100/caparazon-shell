import Quickshell
import Quickshell.Io
import QtQuick

/*
  Recuerda el modo compacto de la categoría Música.

  El fichero es un JSON mínimo:
  {"compact": true, "visualizer": "vinyl", "desktopVisualizer": false,
   "desktopVisualizerStyle": "bars", "desktopVisualizerSecondary": true,
   "desktopVisualizerPosition": "bottom", "desktopVisualizerSize": "medium"}.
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

    // Visualizador de fondo a pantalla completa en todos los monitores
    // (principal y secundarios). Se apaga o se enciende desde Configs > Diseño.
    property bool desktopVisualizer: false

    // Forma del visualizador de fondo: "bars", "waves", "solid",
    // "swell", "led", "aurora", "embers" o "sparkles".
    property string desktopVisualizerStyle: "bars"

    // Mostrar el visualizador también en los monitores secundarios; si se
    // apaga, sólo aparece en el monitor principal. Se elige en Diseño.
    property bool desktopVisualizerSecondary: true

    // Dónde se pinta el visualizador de fondo: "bottom" (por defecto),
    // "top", "left" o "right".
    property string desktopVisualizerPosition: "bottom"

    // Grosor del visualizador: "small" (15 %), "medium" (20 %) o
    // "large" (25 %, el tamaño clásico).
    property string desktopVisualizerSize: "medium"

    // Estado para el selector de Configs: "off", "bars", "waves", "solid",
    // "swell", "led", "aurora", "embers" o "sparkles".
    readonly property string desktopVisualizerMode:
        root.desktopVisualizer ? root.desktopVisualizerStyle : "off"

    // true cuando ya se leyó el fichero: antes de eso no se guarda nada,
    // para no pisar la preferencia con el valor por defecto.
    property bool loaded: false

    onCompactChanged: save()
    onVisualizerChanged: save()
    onDesktopVisualizerChanged: save()
    onDesktopVisualizerStyleChanged: save()
    onDesktopVisualizerSecondaryChanged: save()
    onDesktopVisualizerPositionChanged: save()
    onDesktopVisualizerSizeChanged: save()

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

    // Enciende o apaga el visualizador de fondo.
    function setDesktopVisualizer(value) {
        if (root.desktopVisualizer === value)
            return;

        root.desktopVisualizer = value;
    }

    // Decide si el visualizador de fondo también sale en los monitores
    // secundarios (true) o sólo en el principal (false).
    function setDesktopVisualizerSecondary(value) {
        if (root.desktopVisualizerSecondary === value)
            return;

        root.desktopVisualizerSecondary = value;
    }

    // Dónde se pinta el visualizador: "bottom", "top", "left" o "right".
    function setDesktopVisualizerPosition(value) {
        if (value !== "bottom" && value !== "top"
            && value !== "left" && value !== "right")
            return;
        if (root.desktopVisualizerPosition === value)
            return;

        root.desktopVisualizerPosition = value;
    }

    // Grosor del visualizador: "small", "medium" o "large".
    function setDesktopVisualizerSize(value) {
        if (value !== "small" && value !== "medium" && value !== "large")
            return;
        if (root.desktopVisualizerSize === value)
            return;

        root.desktopVisualizerSize = value;
    }

    // Cambia la forma del visualizador de fondo: "bars", "waves",
    // "solid", "swell", "led", "aurora", "embers" o "sparkles".
    function setDesktopVisualizerStyle(value) {
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles")
            return;
        if (root.desktopVisualizerStyle === value)
            return;

        root.desktopVisualizerStyle = value;
    }

    // Selector de Configs: "off", "bars", "waves", "solid", "swell",
    // "led", "aurora", "embers" o "sparkles".
    function setDesktopVisualizerMode(value) {
        if (value === "off") {
            root.setDesktopVisualizer(false);
            return;
        }
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles")
            return;
        root.desktopVisualizerStyle = value;
        root.setDesktopVisualizer(true);
    }

    function save() {
        if (!loaded)
            return;

        adapter.compact = root.compact;
        adapter.visualizer = root.visualizer;
        adapter.desktopVisualizer = root.desktopVisualizer;
        adapter.desktopVisualizerStyle = root.desktopVisualizerStyle;
        adapter.desktopVisualizerSecondary = root.desktopVisualizerSecondary;
        adapter.desktopVisualizerPosition = root.desktopVisualizerPosition;
        adapter.desktopVisualizerSize = root.desktopVisualizerSize;
        file.writeAdapter();
    }

    // Crea el fichero si no existe, para que el FileView no falle al leer.
    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"compact\":false,\"visualizer\":\"vinyl\",\"desktopVisualizer\":false,\"desktopVisualizerStyle\":\"bars\",\"desktopVisualizerSecondary\":true}' > \"$2\"",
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
            property bool desktopVisualizer: false
            property string desktopVisualizerStyle: "bars"
            property bool desktopVisualizerSecondary: true
            property string desktopVisualizerPosition: "bottom"
            property string desktopVisualizerSize: "medium"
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
            root.desktopVisualizer = adapter.desktopVisualizer === true;
            root.desktopVisualizerStyle =
                adapter.desktopVisualizerStyle === "waves" ? "waves"
                : adapter.desktopVisualizerStyle === "solid" ? "solid"
                : adapter.desktopVisualizerStyle === "swell" ? "swell"
                : adapter.desktopVisualizerStyle === "led" ? "led"
                : adapter.desktopVisualizerStyle === "aurora" ? "aurora"
                : adapter.desktopVisualizerStyle === "embers" ? "embers"
                : adapter.desktopVisualizerStyle === "sparkles" ? "sparkles"
                : "bars";
            // Ficheros antiguos sin la clave conservan el valor por defecto:
            // el visualizador sale también en los secundarios.
            root.desktopVisualizerSecondary =
                adapter.desktopVisualizerSecondary !== false;
            root.desktopVisualizerPosition =
                adapter.desktopVisualizerPosition === "top" ? "top"
                : adapter.desktopVisualizerPosition === "left" ? "left"
                : adapter.desktopVisualizerPosition === "right" ? "right"
                : "bottom";
            root.desktopVisualizerSize =
                adapter.desktopVisualizerSize === "small" ? "small"
                : adapter.desktopVisualizerSize === "large" ? "large"
                : "medium";
            root.loaded = true;
        }
    }
}

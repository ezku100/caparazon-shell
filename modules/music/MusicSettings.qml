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
    // "segments", "swell", "led", "aurora", "embers" o "sparkles".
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

    // Altura (grosor de la franja) como fracción del alto de pantalla:
    // 5 %..40 %, 20 % por defecto. Sustituye a los antiguos tamaños fijos.
    property real desktopVisualizerHeight: 0.20

    // Cantidad de barras/columnas por estilo de barras (8..128).
    property int desktopVisualizerBarsCount: 96
    property int desktopVisualizerSolidCount: 128
    property int desktopVisualizerLedCount: 56
    property int desktopVisualizerSegmentsCount: 64

    // Apariencia configurable por estilo (0..1). Grosor: fracción de la
    // columna/amplitud; redondeo: 0 cuadrado, 1 cápsula; transparencia:
    // opacidad final del visualizador (1 = opaco).
    property real desktopVisualizerBarsThickness: 0.78
    property real desktopVisualizerBarsRounding: 0.28
    property real desktopVisualizerBarsOpacity: 0.58

    property real desktopVisualizerWavesThickness: 0.90
    property real desktopVisualizerWavesOpacity: 0.86

    property real desktopVisualizerSwellThickness: 0.72
    property real desktopVisualizerSwellOpacity: 1.0

    property real desktopVisualizerSolidThickness: 0.70
    property real desktopVisualizerSolidRounding: 1.0
    property real desktopVisualizerSolidOpacity: 1.0

    property real desktopVisualizerSegmentsThickness: 0.70
    property real desktopVisualizerSegmentsRounding: 1.0
    property real desktopVisualizerSegmentsOpacity: 1.0

    property real desktopVisualizerLedThickness: 0.72
    property real desktopVisualizerLedRounding: 0.0
    property real desktopVisualizerLedOpacity: 1.0

    property real desktopVisualizerAuroraOpacity: 1.0
    property real desktopVisualizerEmbersOpacity: 1.0
    property real desktopVisualizerSparklesOpacity: 1.0


    // Estado para el selector de Configs: "off", "bars", "waves", "solid",
    // "segments", "swell", "led", "aurora", "embers" o "sparkles".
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
    onDesktopVisualizerHeightChanged: save()
    onDesktopVisualizerBarsCountChanged: save()
    onDesktopVisualizerSolidCountChanged: save()
    onDesktopVisualizerLedCountChanged: save()
    onDesktopVisualizerSegmentsCountChanged: save()
    onDesktopVisualizerBarsThicknessChanged: save()
    onDesktopVisualizerBarsRoundingChanged: save()
    onDesktopVisualizerBarsOpacityChanged: save()
    onDesktopVisualizerWavesThicknessChanged: save()
    onDesktopVisualizerWavesOpacityChanged: save()
    onDesktopVisualizerSwellThicknessChanged: save()
    onDesktopVisualizerSwellOpacityChanged: save()
    onDesktopVisualizerSolidThicknessChanged: save()
    onDesktopVisualizerSolidRoundingChanged: save()
    onDesktopVisualizerSolidOpacityChanged: save()
    onDesktopVisualizerSegmentsThicknessChanged: save()
    onDesktopVisualizerSegmentsRoundingChanged: save()
    onDesktopVisualizerSegmentsOpacityChanged: save()
    onDesktopVisualizerLedThicknessChanged: save()
    onDesktopVisualizerLedRoundingChanged: save()
    onDesktopVisualizerLedOpacityChanged: save()
    onDesktopVisualizerAuroraOpacityChanged: save()
    onDesktopVisualizerEmbersOpacityChanged: save()
    onDesktopVisualizerSparklesOpacityChanged: save()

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
        root.setDesktopVisualizerHeight(
            value === "small" ? 0.15 : value === "large" ? 0.25 : 0.20);
    }

    // Altura de la franja del visualizador (5 %..40 % del alto).
    function setDesktopVisualizerHeight(value) {
        const v = Number(value);
        if (!isFinite(v))
            return;
        const clamped = Math.max(0.05, Math.min(0.40, v));
        if (root.desktopVisualizerHeight === clamped)
            return;
        root.desktopVisualizerHeight = clamped;
    }

    // Cantidad de barras/columnas de los estilos de barras.
    function setDesktopVisualizerBarCount(knob, value) {
        const n = Math.round(Number(value));
        if (!isFinite(n))
            return;
        const clamped = Math.max(8, Math.min(128, n));
        if (knob === "barsCount") {
            if (root.desktopVisualizerBarsCount !== clamped)
                root.desktopVisualizerBarsCount = clamped;
        } else if (knob === "solidCount") {
            if (root.desktopVisualizerSolidCount !== clamped)
                root.desktopVisualizerSolidCount = clamped;
        } else if (knob === "ledCount") {
            if (root.desktopVisualizerLedCount !== clamped)
                root.desktopVisualizerLedCount = clamped;
        } else if (knob === "segmentsCount") {
            if (root.desktopVisualizerSegmentsCount !== clamped)
                root.desktopVisualizerSegmentsCount = clamped;
        }
    }

    // Ajusta la apariencia de un estilo concreto. `knob` usa los nombres
    // de las propiedades sin el prefijo `desktopVisualizer` (p. ej.
    // "barsThickness", "wavesOpacity"). El valor llega en 0..1.
    function setDesktopVisualizerAppearance(knob, value) {
        let v = Number(value);
        if (!isFinite(v))
            return;
        v = Math.max(0, Math.min(1, v));

        if (knob === "barsThickness") {
            root.desktopVisualizerBarsThickness = Math.max(0.15, v);
        } else if (knob === "barsRounding") {
            root.desktopVisualizerBarsRounding = v;
        } else if (knob === "barsOpacity") {
            root.desktopVisualizerBarsOpacity = Math.max(0.05, v);
        } else if (knob === "wavesThickness") {
            root.desktopVisualizerWavesThickness = Math.max(0.20,
                Math.min(0.90, v));
        } else if (knob === "wavesOpacity") {
            root.desktopVisualizerWavesOpacity = Math.max(0.05, v);
        } else if (knob === "swellThickness") {
            root.desktopVisualizerSwellThickness = Math.max(0.15,
                Math.min(0.90, v));
        } else if (knob === "swellOpacity") {
            root.desktopVisualizerSwellOpacity = Math.max(0.05, v);
        } else if (knob === "solidThickness") {
            root.desktopVisualizerSolidThickness = Math.max(0.15, v);
        } else if (knob === "solidRounding") {
            root.desktopVisualizerSolidRounding = v;
        } else if (knob === "solidOpacity") {
            root.desktopVisualizerSolidOpacity = Math.max(0.05, v);
        } else if (knob === "segmentsThickness") {
            root.desktopVisualizerSegmentsThickness = Math.max(0.15, v);
        } else if (knob === "segmentsRounding") {
            root.desktopVisualizerSegmentsRounding = v;
        } else if (knob === "segmentsOpacity") {
            root.desktopVisualizerSegmentsOpacity = Math.max(0.05, v);
        } else if (knob === "ledThickness") {
            root.desktopVisualizerLedThickness = Math.max(0.15, v);
        } else if (knob === "ledRounding") {
            root.desktopVisualizerLedRounding = v;
        } else if (knob === "ledOpacity") {
            root.desktopVisualizerLedOpacity = Math.max(0.05, v);
        } else if (knob === "auroraOpacity") {
            root.desktopVisualizerAuroraOpacity = Math.max(0.05, v);
        } else if (knob === "embersOpacity") {
            root.desktopVisualizerEmbersOpacity = Math.max(0.05, v);
        } else if (knob === "sparklesOpacity") {
            root.desktopVisualizerSparklesOpacity = Math.max(0.05, v);
        }
    }

    // Normaliza un valor leído del disco; si falta o no es un número,
    // conserva el valor por defecto del estilo.
    function savedUnit(value, fallback, minimum) {
        const n = Number(value);
        if (!isFinite(n))
            return fallback;
        return Math.max(minimum, Math.min(1, n));
    }

    function savedCount(value, fallback, minimum, maximum) {
        const n = Math.round(Number(value));
        if (!isFinite(n) || n <= 0)
            return fallback;
        return Math.max(minimum, Math.min(maximum, n));
    }

    // Cambia la forma del visualizador de fondo: "bars", "waves",
    // "solid", "segments", "swell", "led", "aurora", "embers" o "sparkles".
    function setDesktopVisualizerStyle(value) {
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "segments" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles")
            return;
        if (root.desktopVisualizerStyle === value)
            return;

        root.desktopVisualizerStyle = value;
    }

    // Selector de Configs: "off", "bars", "waves", "solid", "segments",
    // "swell", "led", "aurora", "embers" o "sparkles".
    function setDesktopVisualizerMode(value) {
        if (value === "off") {
            root.setDesktopVisualizer(false);
            return;
        }
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "segments" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles")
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
        adapter.desktopVisualizerHeight = root.desktopVisualizerHeight;
        adapter.desktopVisualizerBarsCount = root.desktopVisualizerBarsCount;
        adapter.desktopVisualizerSolidCount = root.desktopVisualizerSolidCount;
        adapter.desktopVisualizerLedCount = root.desktopVisualizerLedCount;
        adapter.desktopVisualizerSegmentsCount = root.desktopVisualizerSegmentsCount;
        adapter.desktopVisualizerBarsThickness = root.desktopVisualizerBarsThickness;
        adapter.desktopVisualizerBarsRounding = root.desktopVisualizerBarsRounding;
        adapter.desktopVisualizerBarsOpacity = root.desktopVisualizerBarsOpacity;
        adapter.desktopVisualizerWavesThickness = root.desktopVisualizerWavesThickness;
        adapter.desktopVisualizerWavesOpacity = root.desktopVisualizerWavesOpacity;
        adapter.desktopVisualizerSwellThickness = root.desktopVisualizerSwellThickness;
        adapter.desktopVisualizerSwellOpacity = root.desktopVisualizerSwellOpacity;
        adapter.desktopVisualizerSolidThickness = root.desktopVisualizerSolidThickness;
        adapter.desktopVisualizerSolidRounding = root.desktopVisualizerSolidRounding;
        adapter.desktopVisualizerSolidOpacity = root.desktopVisualizerSolidOpacity;
        adapter.desktopVisualizerSegmentsThickness = root.desktopVisualizerSegmentsThickness;
        adapter.desktopVisualizerSegmentsRounding = root.desktopVisualizerSegmentsRounding;
        adapter.desktopVisualizerSegmentsOpacity = root.desktopVisualizerSegmentsOpacity;
        adapter.desktopVisualizerLedThickness = root.desktopVisualizerLedThickness;
        adapter.desktopVisualizerLedRounding = root.desktopVisualizerLedRounding;
        adapter.desktopVisualizerLedOpacity = root.desktopVisualizerLedOpacity;
        adapter.desktopVisualizerAuroraOpacity = root.desktopVisualizerAuroraOpacity;
        adapter.desktopVisualizerEmbersOpacity = root.desktopVisualizerEmbersOpacity;
        adapter.desktopVisualizerSparklesOpacity = root.desktopVisualizerSparklesOpacity;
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
            property real desktopVisualizerHeight: 0.0
            property int desktopVisualizerBarsCount: 96
            property int desktopVisualizerSolidCount: 128
            property int desktopVisualizerLedCount: 56
            property int desktopVisualizerSegmentsCount: 64
            property real desktopVisualizerBarsThickness: 0.78
            property real desktopVisualizerBarsRounding: 0.28
            property real desktopVisualizerBarsOpacity: 0.58
            property real desktopVisualizerWavesThickness: 0.90
            property real desktopVisualizerWavesOpacity: 0.86
            property real desktopVisualizerSwellThickness: 0.72
            property real desktopVisualizerSwellOpacity: 1.0
            property real desktopVisualizerSolidThickness: 0.70
            property real desktopVisualizerSolidRounding: 1.0
            property real desktopVisualizerSolidOpacity: 1.0
            property real desktopVisualizerSegmentsThickness: 0.70
            property real desktopVisualizerSegmentsRounding: 1.0
            property real desktopVisualizerSegmentsOpacity: 1.0
            property real desktopVisualizerLedThickness: 0.72
            property real desktopVisualizerLedRounding: 0.0
            property real desktopVisualizerLedOpacity: 1.0
            property real desktopVisualizerAuroraOpacity: 1.0
            property real desktopVisualizerEmbersOpacity: 1.0
            property real desktopVisualizerSparklesOpacity: 1.0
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
                : adapter.desktopVisualizerStyle === "segments" ? "segments"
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
            // Ficheros anteriores sin `desktopVisualizerHeight`: se deduce
            // de su tamaño fijo (15/20/25 %); los nuevos guardan el valor.
            root.desktopVisualizerHeight =
                adapter.desktopVisualizerHeight > 0
                ? Math.min(0.40, root.savedUnit(
                    adapter.desktopVisualizerHeight, 0.20, 0.05))
                : adapter.desktopVisualizerSize === "small" ? 0.15
                : adapter.desktopVisualizerSize === "large" ? 0.25
                : 0.20;
            root.desktopVisualizerBarsCount = root.savedCount(
                adapter.desktopVisualizerBarsCount, 96, 8, 128);
            root.desktopVisualizerSolidCount = root.savedCount(
                adapter.desktopVisualizerSolidCount, 128, 8, 128);
            root.desktopVisualizerLedCount = root.savedCount(
                adapter.desktopVisualizerLedCount, 56, 8, 128);
            root.desktopVisualizerSegmentsCount = root.savedCount(
                adapter.desktopVisualizerSegmentsCount, 64, 8, 128);
            root.desktopVisualizerBarsThickness = root.savedUnit(
                adapter.desktopVisualizerBarsThickness, 0.78, 0.15);
            root.desktopVisualizerBarsRounding = root.savedUnit(
                adapter.desktopVisualizerBarsRounding, 0.28, 0.0);
            root.desktopVisualizerBarsOpacity = root.savedUnit(
                adapter.desktopVisualizerBarsOpacity, 0.58, 0.05);
            root.desktopVisualizerWavesThickness = root.savedUnit(
                adapter.desktopVisualizerWavesThickness, 0.90, 0.2);
            root.desktopVisualizerWavesOpacity = root.savedUnit(
                adapter.desktopVisualizerWavesOpacity, 0.86, 0.05);
            root.desktopVisualizerSwellThickness = root.savedUnit(
                adapter.desktopVisualizerSwellThickness, 0.72, 0.2);
            root.desktopVisualizerSwellOpacity = root.savedUnit(
                adapter.desktopVisualizerSwellOpacity, 1.0, 0.05);
            root.desktopVisualizerSolidThickness = root.savedUnit(
                adapter.desktopVisualizerSolidThickness, 0.70, 0.15);
            root.desktopVisualizerSolidRounding = root.savedUnit(
                adapter.desktopVisualizerSolidRounding, 1.0, 0.0);
            root.desktopVisualizerSolidOpacity = root.savedUnit(
                adapter.desktopVisualizerSolidOpacity, 1.0, 0.05);
            root.desktopVisualizerSegmentsThickness = root.savedUnit(
                adapter.desktopVisualizerSegmentsThickness, 0.70, 0.15);
            root.desktopVisualizerSegmentsRounding = root.savedUnit(
                adapter.desktopVisualizerSegmentsRounding, 1.0, 0.0);
            root.desktopVisualizerSegmentsOpacity = root.savedUnit(
                adapter.desktopVisualizerSegmentsOpacity, 1.0, 0.05);
            root.desktopVisualizerLedThickness = root.savedUnit(
                adapter.desktopVisualizerLedThickness, 0.72, 0.15);
            root.desktopVisualizerLedRounding = root.savedUnit(
                adapter.desktopVisualizerLedRounding, 0.0, 0.0);
            root.desktopVisualizerLedOpacity = root.savedUnit(
                adapter.desktopVisualizerLedOpacity, 1.0, 0.05);
            root.desktopVisualizerAuroraOpacity = root.savedUnit(
                adapter.desktopVisualizerAuroraOpacity, 1.0, 0.05);
            root.desktopVisualizerEmbersOpacity = root.savedUnit(
                adapter.desktopVisualizerEmbersOpacity, 1.0, 0.05);
            root.desktopVisualizerSparklesOpacity = root.savedUnit(
                adapter.desktopVisualizerSparklesOpacity, 1.0, 0.05);
            root.loaded = true;
        }
    }
}

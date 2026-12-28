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
    // Mejoras comunes de los dos slots: sensibilidad, envolventes y color propio.
    property real desktopVisualizerGain: 1.0
    property real desktopVisualizerAttack: 0.45
    property real desktopVisualizerRelease: 0.35
    property bool desktopVisualizerUseCustomColor: false
    property string desktopVisualizerCustomColor: "#ff7a5c"
    // Mejoras propias de LED, Segmentos, Aurora y los cuatro estilos nuevos.
    property int desktopVisualizerLedRows: 8
    property bool desktopVisualizerLedPeaks: true
    property bool desktopVisualizerLedMirror: false
    property int desktopVisualizerSegmentsRows: 8
    property bool desktopVisualizerSegmentsPeaks: false
    property bool desktopVisualizerSegmentsMirror: false
    property real desktopVisualizerAuroraThickness: 1.0
    property int desktopVisualizerAuroraRibbons: 3
    property real desktopVisualizerAuroraSpeed: 1.0
    property real desktopVisualizerRainDensity: 0.6
    property real desktopVisualizerRainSpeed: 1.0
    property real desktopVisualizerRainOpacity: 1.0
    property real desktopVisualizerScopeThickness: 0.5
    property real desktopVisualizerScopeOpacity: 1.0
    property real desktopVisualizerLavaScale: 1.0
    property real desktopVisualizerLavaSpeed: 1.0
    property real desktopVisualizerLavaOpacity: 1.0
    property real desktopVisualizerRetrowaveSpeed: 1.0
    property real desktopVisualizerRetrowaveOpacity: 1.0
    property int desktopVisualizerGlassSolidCount: 128
    property int desktopVisualizerGlassSegmentsCount: 64
    property real desktopVisualizerGlassSwellThickness: 0.72
    property real desktopVisualizerGlassSwellOpacity: 1.0
    property real desktopVisualizerGlassSolidThickness: 0.70
    property real desktopVisualizerGlassSolidRounding: 1.0
    property real desktopVisualizerGlassSolidOpacity: 1.0
    property real desktopVisualizerGlassSegmentsThickness: 0.70
    property real desktopVisualizerGlassSegmentsRounding: 1.0
    property real desktopVisualizerGlassSegmentsOpacity: 1.0
    property int desktopVisualizerGlassSegmentsRows: 8
    property bool desktopVisualizerGlassSegmentsPeaks: false
    property bool desktopVisualizerGlassSegmentsMirror: false

    // ── Segundo visualizador de fondo ────────────────────────────────
    // Puede sonar a la vez que el primero con estilo, posición, altura y
    // apariencia propios. Los knobs replican los del primero con el "2"
    // tras `desktopVisualizer`.
    property bool desktopVisualizer2: false
    // Si es true, el segundo visualizador copia en vivo toda la
    // configuración del primero (estilo, pantallas, altura y apariencia)
    // salvo su propia posición. Encenderlo y apagarlo sigue siendo
    // independiente para cada uno.
    property bool desktopVisualizer2UseFirst: false
    // Evita que las escrituras de la copia disparen guardados en cascada.
    property bool syncingMirror: false
    property string desktopVisualizer2Style: "bars"
    property bool desktopVisualizer2Secondary: true
    property string desktopVisualizer2Position: "bottom"
    property real desktopVisualizer2Height: 0.20
    property int desktopVisualizer2BarsCount: 96
    property int desktopVisualizer2SolidCount: 128
    property int desktopVisualizer2LedCount: 56
    property int desktopVisualizer2SegmentsCount: 64
    property real desktopVisualizer2BarsThickness: 0.78
    property real desktopVisualizer2BarsRounding: 0.28
    property real desktopVisualizer2BarsOpacity: 0.58
    property real desktopVisualizer2WavesThickness: 0.90
    property real desktopVisualizer2WavesOpacity: 0.86
    property real desktopVisualizer2SwellThickness: 0.72
    property real desktopVisualizer2SwellOpacity: 1.0
    property real desktopVisualizer2SolidThickness: 0.70
    property real desktopVisualizer2SolidRounding: 1.0
    property real desktopVisualizer2SolidOpacity: 1.0
    property real desktopVisualizer2SegmentsThickness: 0.70
    property real desktopVisualizer2SegmentsRounding: 1.0
    property real desktopVisualizer2SegmentsOpacity: 1.0
    property real desktopVisualizer2LedThickness: 0.72
    property real desktopVisualizer2LedRounding: 0.0
    property real desktopVisualizer2LedOpacity: 1.0
    property real desktopVisualizer2AuroraOpacity: 1.0
    property real desktopVisualizer2EmbersOpacity: 1.0
    property real desktopVisualizer2SparklesOpacity: 1.0
    property real desktopVisualizer2Gain: 1.0
    property real desktopVisualizer2Attack: 0.45
    property real desktopVisualizer2Release: 0.35
    property bool desktopVisualizer2UseCustomColor: false
    property string desktopVisualizer2CustomColor: "#ff7a5c"
    // Mejoras propias del segundo: LED, Segmentos, Aurora y estilos nuevos.
    property int desktopVisualizer2LedRows: 8
    property bool desktopVisualizer2LedPeaks: true
    property bool desktopVisualizer2LedMirror: false
    property int desktopVisualizer2SegmentsRows: 8
    property bool desktopVisualizer2SegmentsPeaks: false
    property bool desktopVisualizer2SegmentsMirror: false
    property real desktopVisualizer2AuroraThickness: 1.0
    property int desktopVisualizer2AuroraRibbons: 3
    property real desktopVisualizer2AuroraSpeed: 1.0
    property real desktopVisualizer2RainDensity: 0.6
    property real desktopVisualizer2RainSpeed: 1.0
    property real desktopVisualizer2RainOpacity: 1.0
    property real desktopVisualizer2ScopeThickness: 0.5
    property real desktopVisualizer2ScopeOpacity: 1.0
    property real desktopVisualizer2LavaScale: 1.0
    property real desktopVisualizer2LavaSpeed: 1.0
    property real desktopVisualizer2LavaOpacity: 1.0
    property real desktopVisualizer2RetrowaveSpeed: 1.0
    property real desktopVisualizer2RetrowaveOpacity: 1.0
    property int desktopVisualizer2GlassSolidCount: 128
    property int desktopVisualizer2GlassSegmentsCount: 64
    property real desktopVisualizer2GlassSwellThickness: 0.72
    property real desktopVisualizer2GlassSwellOpacity: 1.0
    property real desktopVisualizer2GlassSolidThickness: 0.70
    property real desktopVisualizer2GlassSolidRounding: 1.0
    property real desktopVisualizer2GlassSolidOpacity: 1.0
    property real desktopVisualizer2GlassSegmentsThickness: 0.70
    property real desktopVisualizer2GlassSegmentsRounding: 1.0
    property real desktopVisualizer2GlassSegmentsOpacity: 1.0
    property int desktopVisualizer2GlassSegmentsRows: 8
    property bool desktopVisualizer2GlassSegmentsPeaks: false
    property bool desktopVisualizer2GlassSegmentsMirror: false

    // Estado para el selector de Configs: "off", "bars", "waves", "solid",
    // "segments", "swell", "led", "aurora", "embers" o "sparkles".
    readonly property string desktopVisualizerMode:
        root.desktopVisualizer ? root.desktopVisualizerStyle : "off"

    // Lo mismo para el segundo visualizador.
    readonly property string desktopVisualizer2Mode:
        root.desktopVisualizer2 ? root.desktopVisualizer2Style : "off"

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
    onDesktopVisualizerGainChanged: save()
    onDesktopVisualizerAttackChanged: save()
    onDesktopVisualizerReleaseChanged: save()
    onDesktopVisualizerUseCustomColorChanged: save()
    onDesktopVisualizerCustomColorChanged: save()
    onDesktopVisualizerLedRowsChanged: save()
    onDesktopVisualizerLedPeaksChanged: save()
    onDesktopVisualizerLedMirrorChanged: save()
    onDesktopVisualizerSegmentsRowsChanged: save()
    onDesktopVisualizerSegmentsPeaksChanged: save()
    onDesktopVisualizerSegmentsMirrorChanged: save()
    onDesktopVisualizerAuroraThicknessChanged: save()
    onDesktopVisualizerAuroraRibbonsChanged: save()
    onDesktopVisualizerAuroraSpeedChanged: save()
    onDesktopVisualizerRainDensityChanged: save()
    onDesktopVisualizerRainSpeedChanged: save()
    onDesktopVisualizerRainOpacityChanged: save()
    onDesktopVisualizerScopeThicknessChanged: save()
    onDesktopVisualizerScopeOpacityChanged: save()
    onDesktopVisualizerLavaScaleChanged: save()
    onDesktopVisualizerLavaSpeedChanged: save()
    onDesktopVisualizerLavaOpacityChanged: save()
    onDesktopVisualizerRetrowaveSpeedChanged: save()
    onDesktopVisualizerRetrowaveOpacityChanged: save()
    onDesktopVisualizerGlassSolidCountChanged: save()
    onDesktopVisualizerGlassSegmentsCountChanged: save()
    onDesktopVisualizerGlassSwellThicknessChanged: save()
    onDesktopVisualizerGlassSwellOpacityChanged: save()
    onDesktopVisualizerGlassSolidThicknessChanged: save()
    onDesktopVisualizerGlassSolidRoundingChanged: save()
    onDesktopVisualizerGlassSolidOpacityChanged: save()
    onDesktopVisualizerGlassSegmentsThicknessChanged: save()
    onDesktopVisualizerGlassSegmentsRoundingChanged: save()
    onDesktopVisualizerGlassSegmentsOpacityChanged: save()
    onDesktopVisualizerGlassSegmentsRowsChanged: save()
    onDesktopVisualizerGlassSegmentsPeaksChanged: save()
    onDesktopVisualizerGlassSegmentsMirrorChanged: save()
    onDesktopVisualizer2Changed: save()
    onDesktopVisualizer2UseFirstChanged: save()
    onDesktopVisualizer2StyleChanged: save()
    onDesktopVisualizer2SecondaryChanged: save()
    onDesktopVisualizer2PositionChanged: save()
    onDesktopVisualizer2HeightChanged: save()
    onDesktopVisualizer2BarsCountChanged: save()
    onDesktopVisualizer2SolidCountChanged: save()
    onDesktopVisualizer2LedCountChanged: save()
    onDesktopVisualizer2SegmentsCountChanged: save()
    onDesktopVisualizer2BarsThicknessChanged: save()
    onDesktopVisualizer2BarsRoundingChanged: save()
    onDesktopVisualizer2BarsOpacityChanged: save()
    onDesktopVisualizer2WavesThicknessChanged: save()
    onDesktopVisualizer2WavesOpacityChanged: save()
    onDesktopVisualizer2SwellThicknessChanged: save()
    onDesktopVisualizer2SwellOpacityChanged: save()
    onDesktopVisualizer2SolidThicknessChanged: save()
    onDesktopVisualizer2SolidRoundingChanged: save()
    onDesktopVisualizer2SolidOpacityChanged: save()
    onDesktopVisualizer2SegmentsThicknessChanged: save()
    onDesktopVisualizer2SegmentsRoundingChanged: save()
    onDesktopVisualizer2SegmentsOpacityChanged: save()
    onDesktopVisualizer2LedThicknessChanged: save()
    onDesktopVisualizer2LedRoundingChanged: save()
    onDesktopVisualizer2LedOpacityChanged: save()
    onDesktopVisualizer2AuroraOpacityChanged: save()
    onDesktopVisualizer2EmbersOpacityChanged: save()
    onDesktopVisualizer2SparklesOpacityChanged: save()
    onDesktopVisualizer2GainChanged: save()
    onDesktopVisualizer2AttackChanged: save()
    onDesktopVisualizer2ReleaseChanged: save()
    onDesktopVisualizer2UseCustomColorChanged: save()
    onDesktopVisualizer2CustomColorChanged: save()
    onDesktopVisualizer2LedRowsChanged: save()
    onDesktopVisualizer2LedPeaksChanged: save()
    onDesktopVisualizer2LedMirrorChanged: save()
    onDesktopVisualizer2SegmentsRowsChanged: save()
    onDesktopVisualizer2SegmentsPeaksChanged: save()
    onDesktopVisualizer2SegmentsMirrorChanged: save()
    onDesktopVisualizer2AuroraThicknessChanged: save()
    onDesktopVisualizer2AuroraRibbonsChanged: save()
    onDesktopVisualizer2AuroraSpeedChanged: save()
    onDesktopVisualizer2RainDensityChanged: save()
    onDesktopVisualizer2RainSpeedChanged: save()
    onDesktopVisualizer2RainOpacityChanged: save()
    onDesktopVisualizer2ScopeThicknessChanged: save()
    onDesktopVisualizer2ScopeOpacityChanged: save()
    onDesktopVisualizer2LavaScaleChanged: save()
    onDesktopVisualizer2LavaSpeedChanged: save()
    onDesktopVisualizer2LavaOpacityChanged: save()
    onDesktopVisualizer2RetrowaveSpeedChanged: save()
    onDesktopVisualizer2RetrowaveOpacityChanged: save()
    onDesktopVisualizer2GlassSolidCountChanged: save()
    onDesktopVisualizer2GlassSegmentsCountChanged: save()
    onDesktopVisualizer2GlassSwellThicknessChanged: save()
    onDesktopVisualizer2GlassSwellOpacityChanged: save()
    onDesktopVisualizer2GlassSolidThicknessChanged: save()
    onDesktopVisualizer2GlassSolidRoundingChanged: save()
    onDesktopVisualizer2GlassSolidOpacityChanged: save()
    onDesktopVisualizer2GlassSegmentsThicknessChanged: save()
    onDesktopVisualizer2GlassSegmentsRoundingChanged: save()
    onDesktopVisualizer2GlassSegmentsOpacityChanged: save()
    onDesktopVisualizer2GlassSegmentsRowsChanged: save()
    onDesktopVisualizer2GlassSegmentsPeaksChanged: save()
    onDesktopVisualizer2GlassSegmentsMirrorChanged: save()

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
        } else if (knob === "glassSolidCount") {
            if (root.desktopVisualizerGlassSolidCount !== clamped)
                root.desktopVisualizerGlassSolidCount = clamped;
        } else if (knob === "glassSegmentsCount") {
            if (root.desktopVisualizerGlassSegmentsCount !== clamped)
                root.desktopVisualizerGlassSegmentsCount = clamped;
        }
    }

    // Ajusta la apariencia de un estilo o una mejora común (sensibilidad,
    // envolventes, color) del primer visualizador. `knob` usa los nombres
    // sin prefijo; los mandos 0..1 llegan normalizados y los propios de
    // LED/Segmentos/Aurora/nuevos estilos llegan con su unidad real.
    function setDesktopVisualizerAppearance(knob, value) {
        root.applyVisualizerKnob("desktopVisualizer", knob, value);
    }

    // Escritura explícita: asigna la propiedad real del slot (sin acceso
    // dinámico por cadena) para que QML emita su señal y save() se entere.
    function writeVisualizerValue(prefix, suffix, v) {
        if (prefix === "desktopVisualizer2") {
            if (suffix === "GlassSolidCount") {
                if (root.desktopVisualizer2GlassSolidCount !== v)
                    root.desktopVisualizer2GlassSolidCount = v;
                return;
            }
            if (suffix === "GlassSegmentsCount") {
                if (root.desktopVisualizer2GlassSegmentsCount !== v)
                    root.desktopVisualizer2GlassSegmentsCount = v;
                return;
            }
            if (suffix === "GlassSwellThickness") {
                if (root.desktopVisualizer2GlassSwellThickness !== v)
                    root.desktopVisualizer2GlassSwellThickness = v;
                return;
            }
            if (suffix === "GlassSwellOpacity") {
                if (root.desktopVisualizer2GlassSwellOpacity !== v)
                    root.desktopVisualizer2GlassSwellOpacity = v;
                return;
            }
            if (suffix === "GlassSolidThickness") {
                if (root.desktopVisualizer2GlassSolidThickness !== v)
                    root.desktopVisualizer2GlassSolidThickness = v;
                return;
            }
            if (suffix === "GlassSolidRounding") {
                if (root.desktopVisualizer2GlassSolidRounding !== v)
                    root.desktopVisualizer2GlassSolidRounding = v;
                return;
            }
            if (suffix === "GlassSolidOpacity") {
                if (root.desktopVisualizer2GlassSolidOpacity !== v)
                    root.desktopVisualizer2GlassSolidOpacity = v;
                return;
            }
            if (suffix === "GlassSegmentsThickness") {
                if (root.desktopVisualizer2GlassSegmentsThickness !== v)
                    root.desktopVisualizer2GlassSegmentsThickness = v;
                return;
            }
            if (suffix === "GlassSegmentsRounding") {
                if (root.desktopVisualizer2GlassSegmentsRounding !== v)
                    root.desktopVisualizer2GlassSegmentsRounding = v;
                return;
            }
            if (suffix === "GlassSegmentsOpacity") {
                if (root.desktopVisualizer2GlassSegmentsOpacity !== v)
                    root.desktopVisualizer2GlassSegmentsOpacity = v;
                return;
            }
            if (suffix === "GlassSegmentsRows") {
                if (root.desktopVisualizer2GlassSegmentsRows !== v)
                    root.desktopVisualizer2GlassSegmentsRows = v;
                return;
            }
            if (suffix === "GlassSegmentsPeaks") {
                if (root.desktopVisualizer2GlassSegmentsPeaks !== v)
                    root.desktopVisualizer2GlassSegmentsPeaks = v;
                return;
            }
            if (suffix === "GlassSegmentsMirror") {
                if (root.desktopVisualizer2GlassSegmentsMirror !== v)
                    root.desktopVisualizer2GlassSegmentsMirror = v;
                return;
            }
            if (suffix === "Attack") {
                if (root.desktopVisualizer2Attack !== v)
                    root.desktopVisualizer2Attack = v;
                return;
            }
            if (suffix === "AuroraOpacity") {
                if (root.desktopVisualizer2AuroraOpacity !== v)
                    root.desktopVisualizer2AuroraOpacity = v;
                return;
            }
            if (suffix === "AuroraRibbons") {
                if (root.desktopVisualizer2AuroraRibbons !== v)
                    root.desktopVisualizer2AuroraRibbons = v;
                return;
            }
            if (suffix === "AuroraSpeed") {
                if (root.desktopVisualizer2AuroraSpeed !== v)
                    root.desktopVisualizer2AuroraSpeed = v;
                return;
            }
            if (suffix === "AuroraThickness") {
                if (root.desktopVisualizer2AuroraThickness !== v)
                    root.desktopVisualizer2AuroraThickness = v;
                return;
            }
            if (suffix === "BarsOpacity") {
                if (root.desktopVisualizer2BarsOpacity !== v)
                    root.desktopVisualizer2BarsOpacity = v;
                return;
            }
            if (suffix === "BarsRounding") {
                if (root.desktopVisualizer2BarsRounding !== v)
                    root.desktopVisualizer2BarsRounding = v;
                return;
            }
            if (suffix === "BarsThickness") {
                if (root.desktopVisualizer2BarsThickness !== v)
                    root.desktopVisualizer2BarsThickness = v;
                return;
            }
            if (suffix === "CustomColor") {
                if (root.desktopVisualizer2CustomColor !== v)
                    root.desktopVisualizer2CustomColor = v;
                return;
            }
            if (suffix === "EmbersOpacity") {
                if (root.desktopVisualizer2EmbersOpacity !== v)
                    root.desktopVisualizer2EmbersOpacity = v;
                return;
            }
            if (suffix === "Gain") {
                if (root.desktopVisualizer2Gain !== v)
                    root.desktopVisualizer2Gain = v;
                return;
            }
            if (suffix === "LavaOpacity") {
                if (root.desktopVisualizer2LavaOpacity !== v)
                    root.desktopVisualizer2LavaOpacity = v;
                return;
            }
            if (suffix === "LavaScale") {
                if (root.desktopVisualizer2LavaScale !== v)
                    root.desktopVisualizer2LavaScale = v;
                return;
            }
            if (suffix === "LavaSpeed") {
                if (root.desktopVisualizer2LavaSpeed !== v)
                    root.desktopVisualizer2LavaSpeed = v;
                return;
            }
            if (suffix === "LedMirror") {
                if (root.desktopVisualizer2LedMirror !== v)
                    root.desktopVisualizer2LedMirror = v;
                return;
            }
            if (suffix === "LedOpacity") {
                if (root.desktopVisualizer2LedOpacity !== v)
                    root.desktopVisualizer2LedOpacity = v;
                return;
            }
            if (suffix === "LedPeaks") {
                if (root.desktopVisualizer2LedPeaks !== v)
                    root.desktopVisualizer2LedPeaks = v;
                return;
            }
            if (suffix === "LedRounding") {
                if (root.desktopVisualizer2LedRounding !== v)
                    root.desktopVisualizer2LedRounding = v;
                return;
            }
            if (suffix === "LedRows") {
                if (root.desktopVisualizer2LedRows !== v)
                    root.desktopVisualizer2LedRows = v;
                return;
            }
            if (suffix === "LedThickness") {
                if (root.desktopVisualizer2LedThickness !== v)
                    root.desktopVisualizer2LedThickness = v;
                return;
            }
            if (suffix === "RainDensity") {
                if (root.desktopVisualizer2RainDensity !== v)
                    root.desktopVisualizer2RainDensity = v;
                return;
            }
            if (suffix === "RainOpacity") {
                if (root.desktopVisualizer2RainOpacity !== v)
                    root.desktopVisualizer2RainOpacity = v;
                return;
            }
            if (suffix === "RainSpeed") {
                if (root.desktopVisualizer2RainSpeed !== v)
                    root.desktopVisualizer2RainSpeed = v;
                return;
            }
            if (suffix === "Release") {
                if (root.desktopVisualizer2Release !== v)
                    root.desktopVisualizer2Release = v;
                return;
            }
            if (suffix === "RetrowaveOpacity") {
                if (root.desktopVisualizer2RetrowaveOpacity !== v)
                    root.desktopVisualizer2RetrowaveOpacity = v;
                return;
            }
            if (suffix === "RetrowaveSpeed") {
                if (root.desktopVisualizer2RetrowaveSpeed !== v)
                    root.desktopVisualizer2RetrowaveSpeed = v;
                return;
            }
            if (suffix === "ScopeOpacity") {
                if (root.desktopVisualizer2ScopeOpacity !== v)
                    root.desktopVisualizer2ScopeOpacity = v;
                return;
            }
            if (suffix === "ScopeThickness") {
                if (root.desktopVisualizer2ScopeThickness !== v)
                    root.desktopVisualizer2ScopeThickness = v;
                return;
            }
            if (suffix === "SegmentsMirror") {
                if (root.desktopVisualizer2SegmentsMirror !== v)
                    root.desktopVisualizer2SegmentsMirror = v;
                return;
            }
            if (suffix === "SegmentsOpacity") {
                if (root.desktopVisualizer2SegmentsOpacity !== v)
                    root.desktopVisualizer2SegmentsOpacity = v;
                return;
            }
            if (suffix === "SegmentsPeaks") {
                if (root.desktopVisualizer2SegmentsPeaks !== v)
                    root.desktopVisualizer2SegmentsPeaks = v;
                return;
            }
            if (suffix === "SegmentsRounding") {
                if (root.desktopVisualizer2SegmentsRounding !== v)
                    root.desktopVisualizer2SegmentsRounding = v;
                return;
            }
            if (suffix === "SegmentsRows") {
                if (root.desktopVisualizer2SegmentsRows !== v)
                    root.desktopVisualizer2SegmentsRows = v;
                return;
            }
            if (suffix === "SegmentsThickness") {
                if (root.desktopVisualizer2SegmentsThickness !== v)
                    root.desktopVisualizer2SegmentsThickness = v;
                return;
            }
            if (suffix === "SolidOpacity") {
                if (root.desktopVisualizer2SolidOpacity !== v)
                    root.desktopVisualizer2SolidOpacity = v;
                return;
            }
            if (suffix === "SolidRounding") {
                if (root.desktopVisualizer2SolidRounding !== v)
                    root.desktopVisualizer2SolidRounding = v;
                return;
            }
            if (suffix === "SolidThickness") {
                if (root.desktopVisualizer2SolidThickness !== v)
                    root.desktopVisualizer2SolidThickness = v;
                return;
            }
            if (suffix === "SparklesOpacity") {
                if (root.desktopVisualizer2SparklesOpacity !== v)
                    root.desktopVisualizer2SparklesOpacity = v;
                return;
            }
            if (suffix === "SwellOpacity") {
                if (root.desktopVisualizer2SwellOpacity !== v)
                    root.desktopVisualizer2SwellOpacity = v;
                return;
            }
            if (suffix === "SwellThickness") {
                if (root.desktopVisualizer2SwellThickness !== v)
                    root.desktopVisualizer2SwellThickness = v;
                return;
            }
            if (suffix === "UseCustomColor") {
                if (root.desktopVisualizer2UseCustomColor !== v)
                    root.desktopVisualizer2UseCustomColor = v;
                return;
            }
            if (suffix === "WavesOpacity") {
                if (root.desktopVisualizer2WavesOpacity !== v)
                    root.desktopVisualizer2WavesOpacity = v;
                return;
            }
            if (suffix === "WavesThickness") {
                if (root.desktopVisualizer2WavesThickness !== v)
                    root.desktopVisualizer2WavesThickness = v;
                return;
            }
        }
        if (prefix === "desktopVisualizer") {
            if (suffix === "GlassSolidCount") {
                if (root.desktopVisualizerGlassSolidCount !== v)
                    root.desktopVisualizerGlassSolidCount = v;
                return;
            }
            if (suffix === "GlassSegmentsCount") {
                if (root.desktopVisualizerGlassSegmentsCount !== v)
                    root.desktopVisualizerGlassSegmentsCount = v;
                return;
            }
            if (suffix === "GlassSwellThickness") {
                if (root.desktopVisualizerGlassSwellThickness !== v)
                    root.desktopVisualizerGlassSwellThickness = v;
                return;
            }
            if (suffix === "GlassSwellOpacity") {
                if (root.desktopVisualizerGlassSwellOpacity !== v)
                    root.desktopVisualizerGlassSwellOpacity = v;
                return;
            }
            if (suffix === "GlassSolidThickness") {
                if (root.desktopVisualizerGlassSolidThickness !== v)
                    root.desktopVisualizerGlassSolidThickness = v;
                return;
            }
            if (suffix === "GlassSolidRounding") {
                if (root.desktopVisualizerGlassSolidRounding !== v)
                    root.desktopVisualizerGlassSolidRounding = v;
                return;
            }
            if (suffix === "GlassSolidOpacity") {
                if (root.desktopVisualizerGlassSolidOpacity !== v)
                    root.desktopVisualizerGlassSolidOpacity = v;
                return;
            }
            if (suffix === "GlassSegmentsThickness") {
                if (root.desktopVisualizerGlassSegmentsThickness !== v)
                    root.desktopVisualizerGlassSegmentsThickness = v;
                return;
            }
            if (suffix === "GlassSegmentsRounding") {
                if (root.desktopVisualizerGlassSegmentsRounding !== v)
                    root.desktopVisualizerGlassSegmentsRounding = v;
                return;
            }
            if (suffix === "GlassSegmentsOpacity") {
                if (root.desktopVisualizerGlassSegmentsOpacity !== v)
                    root.desktopVisualizerGlassSegmentsOpacity = v;
                return;
            }
            if (suffix === "GlassSegmentsRows") {
                if (root.desktopVisualizerGlassSegmentsRows !== v)
                    root.desktopVisualizerGlassSegmentsRows = v;
                return;
            }
            if (suffix === "GlassSegmentsPeaks") {
                if (root.desktopVisualizerGlassSegmentsPeaks !== v)
                    root.desktopVisualizerGlassSegmentsPeaks = v;
                return;
            }
            if (suffix === "GlassSegmentsMirror") {
                if (root.desktopVisualizerGlassSegmentsMirror !== v)
                    root.desktopVisualizerGlassSegmentsMirror = v;
                return;
            }
            if (suffix === "Attack") {
                if (root.desktopVisualizerAttack !== v)
                    root.desktopVisualizerAttack = v;
                return;
            }
            if (suffix === "AuroraOpacity") {
                if (root.desktopVisualizerAuroraOpacity !== v)
                    root.desktopVisualizerAuroraOpacity = v;
                return;
            }
            if (suffix === "AuroraRibbons") {
                if (root.desktopVisualizerAuroraRibbons !== v)
                    root.desktopVisualizerAuroraRibbons = v;
                return;
            }
            if (suffix === "AuroraSpeed") {
                if (root.desktopVisualizerAuroraSpeed !== v)
                    root.desktopVisualizerAuroraSpeed = v;
                return;
            }
            if (suffix === "AuroraThickness") {
                if (root.desktopVisualizerAuroraThickness !== v)
                    root.desktopVisualizerAuroraThickness = v;
                return;
            }
            if (suffix === "BarsOpacity") {
                if (root.desktopVisualizerBarsOpacity !== v)
                    root.desktopVisualizerBarsOpacity = v;
                return;
            }
            if (suffix === "BarsRounding") {
                if (root.desktopVisualizerBarsRounding !== v)
                    root.desktopVisualizerBarsRounding = v;
                return;
            }
            if (suffix === "BarsThickness") {
                if (root.desktopVisualizerBarsThickness !== v)
                    root.desktopVisualizerBarsThickness = v;
                return;
            }
            if (suffix === "CustomColor") {
                if (root.desktopVisualizerCustomColor !== v)
                    root.desktopVisualizerCustomColor = v;
                return;
            }
            if (suffix === "EmbersOpacity") {
                if (root.desktopVisualizerEmbersOpacity !== v)
                    root.desktopVisualizerEmbersOpacity = v;
                return;
            }
            if (suffix === "Gain") {
                if (root.desktopVisualizerGain !== v)
                    root.desktopVisualizerGain = v;
                return;
            }
            if (suffix === "LavaOpacity") {
                if (root.desktopVisualizerLavaOpacity !== v)
                    root.desktopVisualizerLavaOpacity = v;
                return;
            }
            if (suffix === "LavaScale") {
                if (root.desktopVisualizerLavaScale !== v)
                    root.desktopVisualizerLavaScale = v;
                return;
            }
            if (suffix === "LavaSpeed") {
                if (root.desktopVisualizerLavaSpeed !== v)
                    root.desktopVisualizerLavaSpeed = v;
                return;
            }
            if (suffix === "LedMirror") {
                if (root.desktopVisualizerLedMirror !== v)
                    root.desktopVisualizerLedMirror = v;
                return;
            }
            if (suffix === "LedOpacity") {
                if (root.desktopVisualizerLedOpacity !== v)
                    root.desktopVisualizerLedOpacity = v;
                return;
            }
            if (suffix === "LedPeaks") {
                if (root.desktopVisualizerLedPeaks !== v)
                    root.desktopVisualizerLedPeaks = v;
                return;
            }
            if (suffix === "LedRounding") {
                if (root.desktopVisualizerLedRounding !== v)
                    root.desktopVisualizerLedRounding = v;
                return;
            }
            if (suffix === "LedRows") {
                if (root.desktopVisualizerLedRows !== v)
                    root.desktopVisualizerLedRows = v;
                return;
            }
            if (suffix === "LedThickness") {
                if (root.desktopVisualizerLedThickness !== v)
                    root.desktopVisualizerLedThickness = v;
                return;
            }
            if (suffix === "RainDensity") {
                if (root.desktopVisualizerRainDensity !== v)
                    root.desktopVisualizerRainDensity = v;
                return;
            }
            if (suffix === "RainOpacity") {
                if (root.desktopVisualizerRainOpacity !== v)
                    root.desktopVisualizerRainOpacity = v;
                return;
            }
            if (suffix === "RainSpeed") {
                if (root.desktopVisualizerRainSpeed !== v)
                    root.desktopVisualizerRainSpeed = v;
                return;
            }
            if (suffix === "Release") {
                if (root.desktopVisualizerRelease !== v)
                    root.desktopVisualizerRelease = v;
                return;
            }
            if (suffix === "RetrowaveOpacity") {
                if (root.desktopVisualizerRetrowaveOpacity !== v)
                    root.desktopVisualizerRetrowaveOpacity = v;
                return;
            }
            if (suffix === "RetrowaveSpeed") {
                if (root.desktopVisualizerRetrowaveSpeed !== v)
                    root.desktopVisualizerRetrowaveSpeed = v;
                return;
            }
            if (suffix === "ScopeOpacity") {
                if (root.desktopVisualizerScopeOpacity !== v)
                    root.desktopVisualizerScopeOpacity = v;
                return;
            }
            if (suffix === "ScopeThickness") {
                if (root.desktopVisualizerScopeThickness !== v)
                    root.desktopVisualizerScopeThickness = v;
                return;
            }
            if (suffix === "SegmentsMirror") {
                if (root.desktopVisualizerSegmentsMirror !== v)
                    root.desktopVisualizerSegmentsMirror = v;
                return;
            }
            if (suffix === "SegmentsOpacity") {
                if (root.desktopVisualizerSegmentsOpacity !== v)
                    root.desktopVisualizerSegmentsOpacity = v;
                return;
            }
            if (suffix === "SegmentsPeaks") {
                if (root.desktopVisualizerSegmentsPeaks !== v)
                    root.desktopVisualizerSegmentsPeaks = v;
                return;
            }
            if (suffix === "SegmentsRounding") {
                if (root.desktopVisualizerSegmentsRounding !== v)
                    root.desktopVisualizerSegmentsRounding = v;
                return;
            }
            if (suffix === "SegmentsRows") {
                if (root.desktopVisualizerSegmentsRows !== v)
                    root.desktopVisualizerSegmentsRows = v;
                return;
            }
            if (suffix === "SegmentsThickness") {
                if (root.desktopVisualizerSegmentsThickness !== v)
                    root.desktopVisualizerSegmentsThickness = v;
                return;
            }
            if (suffix === "SolidOpacity") {
                if (root.desktopVisualizerSolidOpacity !== v)
                    root.desktopVisualizerSolidOpacity = v;
                return;
            }
            if (suffix === "SolidRounding") {
                if (root.desktopVisualizerSolidRounding !== v)
                    root.desktopVisualizerSolidRounding = v;
                return;
            }
            if (suffix === "SolidThickness") {
                if (root.desktopVisualizerSolidThickness !== v)
                    root.desktopVisualizerSolidThickness = v;
                return;
            }
            if (suffix === "SparklesOpacity") {
                if (root.desktopVisualizerSparklesOpacity !== v)
                    root.desktopVisualizerSparklesOpacity = v;
                return;
            }
            if (suffix === "SwellOpacity") {
                if (root.desktopVisualizerSwellOpacity !== v)
                    root.desktopVisualizerSwellOpacity = v;
                return;
            }
            if (suffix === "SwellThickness") {
                if (root.desktopVisualizerSwellThickness !== v)
                    root.desktopVisualizerSwellThickness = v;
                return;
            }
            if (suffix === "UseCustomColor") {
                if (root.desktopVisualizerUseCustomColor !== v)
                    root.desktopVisualizerUseCustomColor = v;
                return;
            }
            if (suffix === "WavesOpacity") {
                if (root.desktopVisualizerWavesOpacity !== v)
                    root.desktopVisualizerWavesOpacity = v;
                return;
            }
            if (suffix === "WavesThickness") {
                if (root.desktopVisualizerWavesThickness !== v)
                    root.desktopVisualizerWavesThickness = v;
                return;
            }
        }
    }

    // Aplica un ajuste sobre el slot indicado ("desktopVisualizer" o
    // "desktopVisualizer2"), con el recorte propio de cada mando.
    function applyVisualizerKnob(prefix, knob, value) {
        const setValue = (suffix, v) =>
            root.writeVisualizerValue(prefix, suffix, v);
        const numeric = () => {
            const n = Number(value);
            return isFinite(n) ? n : NaN;
        };
        const unit = (min, max) => {
            const n = numeric();
            if (!isFinite(n))
                return NaN;
            return Math.max(min, Math.min(max === undefined ? 1 : max, n));
        };
        const toggle = () => value === true || value === 1 || value === "1"
            || value === "true";

        if (knob === "useCustomColor") {
            setValue("UseCustomColor", toggle());
            return;
        }
        if (knob === "customColor") {
            const v = String(value || "");
            if (v.length > 0)
                setValue("CustomColor", v);
            return;
        }
        if (knob === "ledPeaks") {
            setValue("LedPeaks", toggle());
            return;
        }
        if (knob === "ledMirror") {
            setValue("LedMirror", toggle());
            return;
        }
        if (knob === "segmentsPeaks") {
            setValue("SegmentsPeaks", toggle());
            return;
        }
        if (knob === "segmentsMirror") {
            setValue("SegmentsMirror", toggle());
            return;
        }
        if (knob === "glassSegmentsPeaks") {
            setValue("GlassSegmentsPeaks", toggle());
            return;
        }
        if (knob === "glassSegmentsMirror") {
            setValue("GlassSegmentsMirror", toggle());
            return;
        }

        if (knob === "barsThickness") {
            const v = unit(0);
            if (isFinite(v)) setValue("BarsThickness", Math.max(0.15, v));
        } else if (knob === "barsRounding") {
            const v = unit(0);
            if (isFinite(v)) setValue("BarsRounding", v);
        } else if (knob === "barsOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("BarsOpacity", Math.max(0.05, v));
        } else if (knob === "wavesThickness") {
            const v = unit(0);
            if (isFinite(v)) setValue("WavesThickness", Math.max(0.20, Math.min(0.90, v)));
        } else if (knob === "wavesOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("WavesOpacity", Math.max(0.05, v));
        } else if (knob === "swellThickness") {
            const v = unit(0);
            if (isFinite(v)) setValue("SwellThickness", Math.max(0.15, Math.min(0.90, v)));
        } else if (knob === "swellOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("SwellOpacity", Math.max(0.05, v));
        } else if (knob === "solidThickness") {
            const v = unit(0);
            if (isFinite(v)) setValue("SolidThickness", Math.max(0.15, v));
        } else if (knob === "solidRounding") {
            const v = unit(0);
            if (isFinite(v)) setValue("SolidRounding", v);
        } else if (knob === "solidOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("SolidOpacity", Math.max(0.05, v));
        } else if (knob === "segmentsThickness") {
            const v = unit(0);
            if (isFinite(v)) setValue("SegmentsThickness", Math.max(0.15, v));
        } else if (knob === "segmentsRounding") {
            const v = unit(0);
            if (isFinite(v)) setValue("SegmentsRounding", v);
        } else if (knob === "segmentsOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("SegmentsOpacity", Math.max(0.05, v));
        } else if (knob === "ledThickness") {
            const v = unit(0);
            if (isFinite(v)) setValue("LedThickness", Math.max(0.15, v));
        } else if (knob === "ledRounding") {
            const v = unit(0);
            if (isFinite(v)) setValue("LedRounding", v);
        } else if (knob === "ledOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("LedOpacity", Math.max(0.05, v));
        } else if (knob === "ledRows") {
            const n = numeric();
            if (isFinite(n)) setValue("LedRows", Math.max(4, Math.min(12, Math.round(n))));
        } else if (knob === "segmentsRows") {
            const n = numeric();
            if (isFinite(n)) setValue("SegmentsRows", Math.max(4, Math.min(12, Math.round(n))));
        } else if (knob === "auroraOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("AuroraOpacity", Math.max(0.05, v));
        } else if (knob === "auroraThickness") {
            const v = unit(0.5, 1.5);
            if (isFinite(v)) setValue("AuroraThickness", v);
        } else if (knob === "auroraRibbons") {
            const n = numeric();
            if (isFinite(n)) setValue("AuroraRibbons", Math.max(1, Math.min(6, Math.round(n))));
        } else if (knob === "auroraSpeed") {
            const v = unit(0.5, 2.0);
            if (isFinite(v)) setValue("AuroraSpeed", v);
        } else if (knob === "embersOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("EmbersOpacity", Math.max(0.05, v));
        } else if (knob === "sparklesOpacity") {
            const v = unit(0);
            if (isFinite(v)) setValue("SparklesOpacity", Math.max(0.05, v));
        } else if (knob === "rainDensity") {
            const v = unit(0.15, 1.0);
            if (isFinite(v)) setValue("RainDensity", v);
        } else if (knob === "rainSpeed") {
            const v = unit(0.25, 2.0);
            if (isFinite(v)) setValue("RainSpeed", v);
        } else if (knob === "rainOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("RainOpacity", v);
        } else if (knob === "scopeThickness") {
            const v = unit(0.10, 1.0);
            if (isFinite(v)) setValue("ScopeThickness", v);
        } else if (knob === "scopeOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("ScopeOpacity", v);
        } else if (knob === "lavaScale") {
            const v = unit(0.50, 1.5);
            if (isFinite(v)) setValue("LavaScale", v);
        } else if (knob === "lavaSpeed") {
            const v = unit(0.25, 2.0);
            if (isFinite(v)) setValue("LavaSpeed", v);
        } else if (knob === "lavaOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("LavaOpacity", v);
        } else if (knob === "retrowaveSpeed") {
            const v = unit(0.25, 2.0);
            if (isFinite(v)) setValue("RetrowaveSpeed", v);
        } else if (knob === "retrowaveOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("RetrowaveOpacity", v);
        } else if (knob === "glassSwellThickness") {
            const v = unit(0.15, 0.90);
            if (isFinite(v)) setValue("GlassSwellThickness", v);
        } else if (knob === "glassSwellOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("GlassSwellOpacity", v);
        } else if (knob === "glassSolidThickness") {
            const v = unit(0.15, 1.0);
            if (isFinite(v)) setValue("GlassSolidThickness", v);
        } else if (knob === "glassSolidRounding") {
            const v = unit(0);
            if (isFinite(v)) setValue("GlassSolidRounding", v);
        } else if (knob === "glassSolidOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("GlassSolidOpacity", v);
        } else if (knob === "glassSegmentsThickness") {
            const v = unit(0.15, 1.0);
            if (isFinite(v)) setValue("GlassSegmentsThickness", v);
        } else if (knob === "glassSegmentsRounding") {
            const v = unit(0);
            if (isFinite(v)) setValue("GlassSegmentsRounding", v);
        } else if (knob === "glassSegmentsOpacity") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("GlassSegmentsOpacity", v);
        } else if (knob === "glassSegmentsRows") {
            const n = numeric();
            if (isFinite(n)) setValue("GlassSegmentsRows", Math.max(4, Math.min(12, Math.round(n))));
        } else if (knob === "gain") {
            const v = unit(0.5, 2.0);
            if (isFinite(v)) setValue("Gain", v);
        } else if (knob === "attack") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("Attack", v);
        } else if (knob === "release") {
            const v = unit(0.05, 1.0);
            if (isFinite(v)) setValue("Release", v);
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

    // Como savedUnit pero con rango propio (ganancia, velocidad, etc.).
    function savedRange(value, fallback, minimum, maximum) {
        const n = Number(value);
        if (!isFinite(n))
            return fallback;
        return Math.max(minimum, Math.min(maximum, n));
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
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "segments" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles" && value !== "rain" && value !== "scope" && value !== "lava" && value !== "retrowave" && value !== "glassSwell" && value !== "glassSolid" && value !== "glassSegments")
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
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "segments" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles" && value !== "rain" && value !== "scope" && value !== "lava" && value !== "retrowave" && value !== "glassSwell" && value !== "glassSolid" && value !== "glassSegments")
            return;
        root.desktopVisualizerStyle = value;
        root.setDesktopVisualizer(true);
    }

    // ── Segundo visualizador: mismos guardas, propiedades propias ────

    function setDesktopVisualizer2(value) {
        if (root.desktopVisualizer2 === value)
            return;

        root.desktopVisualizer2 = value;
    }

    // Comparte toda la configuración del primer visualizador en el
    // segundo; la posición y el encendido permanecen propios.
    function setDesktopVisualizer2UseFirst(value) {
        const enabled = value === true;
        if (root.desktopVisualizer2UseFirst === enabled)
            return;

        root.desktopVisualizer2UseFirst = enabled;
    }

    function setDesktopVisualizer2Secondary(value) {
        if (root.desktopVisualizer2UseFirst) {
            root.setDesktopVisualizerSecondary(value);
            return;
        }
        if (root.desktopVisualizer2Secondary === value)
            return;

        root.desktopVisualizer2Secondary = value;
    }

    function setDesktopVisualizer2Position(value) {
        if (value !== "bottom" && value !== "top"
            && value !== "left" && value !== "right")
            return;
        if (root.desktopVisualizer2Position === value)
            return;

        root.desktopVisualizer2Position = value;
    }

    function setDesktopVisualizer2Height(value) {
        if (root.desktopVisualizer2UseFirst) {
            root.setDesktopVisualizerHeight(value);
            return;
        }
        const v = Number(value);
        if (!isFinite(v))
            return;
        const clamped = Math.max(0.05, Math.min(0.40, v));
        if (root.desktopVisualizer2Height === clamped)
            return;
        root.desktopVisualizer2Height = clamped;
    }

    function setDesktopVisualizer2BarCount(knob, value) {
        if (root.desktopVisualizer2UseFirst) {
            root.setDesktopVisualizerBarCount(knob, value);
            return;
        }
        const n = Math.round(Number(value));
        if (!isFinite(n))
            return;
        const clamped = Math.max(8, Math.min(128, n));
        if (knob === "barsCount") {
            if (root.desktopVisualizer2BarsCount !== clamped)
                root.desktopVisualizer2BarsCount = clamped;
        } else if (knob === "solidCount") {
            if (root.desktopVisualizer2SolidCount !== clamped)
                root.desktopVisualizer2SolidCount = clamped;
        } else if (knob === "ledCount") {
            if (root.desktopVisualizer2LedCount !== clamped)
                root.desktopVisualizer2LedCount = clamped;
        } else if (knob === "segmentsCount") {
            if (root.desktopVisualizer2SegmentsCount !== clamped)
                root.desktopVisualizer2SegmentsCount = clamped;
        } else if (knob === "glassSolidCount") {
            if (root.desktopVisualizer2GlassSolidCount !== clamped)
                root.desktopVisualizer2GlassSolidCount = clamped;
        } else if (knob === "glassSegmentsCount") {
            if (root.desktopVisualizer2GlassSegmentsCount !== clamped)
                root.desktopVisualizer2GlassSegmentsCount = clamped;
        }
    }

    function setDesktopVisualizer2Appearance(knob, value) {
        if (root.desktopVisualizer2UseFirst) {
            root.setDesktopVisualizerAppearance(knob, value);
            return;
        }
        root.applyVisualizerKnob("desktopVisualizer2", knob, value);
    }

    function setDesktopVisualizer2Style(value) {
        if (root.desktopVisualizer2UseFirst) {
            root.setDesktopVisualizerStyle(value);
            return;
        }
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "segments" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles" && value !== "rain" && value !== "scope" && value !== "lava" && value !== "retrowave" && value !== "glassSwell" && value !== "glassSolid" && value !== "glassSegments")
            return;
        if (root.desktopVisualizer2Style === value)
            return;

        root.desktopVisualizer2Style = value;
    }

    // Selector de Diseño para el segundo visualizador.
    function setDesktopVisualizer2Mode(value) {
        if (value === "off") {
            root.setDesktopVisualizer2(false);
            return;
        }
        if (value !== "bars" && value !== "waves" && value !== "solid" && value !== "segments" && value !== "swell" && value !== "led" && value !== "aurora" && value !== "embers" && value !== "sparkles" && value !== "rain" && value !== "scope" && value !== "lava" && value !== "retrowave" && value !== "glassSwell" && value !== "glassSolid" && value !== "glassSegments")
            return;
        if (root.desktopVisualizer2UseFirst)
            root.setDesktopVisualizerStyle(value);
        else
            root.desktopVisualizer2Style = value;
        root.setDesktopVisualizer2(true);
    }

    // Copia en vivo la configuración del primer visualizador al segundo.
    // No toca `desktopVisualizer2` (encendido) ni `desktopVisualizer2Position`:
    // ambos siguen siendo independientes.
    // Copia en vivo la configuración del primer visualizador al segundo.
    // No toca `desktopVisualizer2` (encendido) ni `desktopVisualizer2Position`:
    // ambos siguen siendo independientes.
    function syncVisualizer2FromFirst() {
        root.syncingMirror = true;
        if (root.desktopVisualizer2Style !== root.desktopVisualizerStyle)
            root.desktopVisualizer2Style = root.desktopVisualizerStyle;
        if (root.desktopVisualizer2Secondary !== root.desktopVisualizerSecondary)
            root.desktopVisualizer2Secondary = root.desktopVisualizerSecondary;
        if (root.desktopVisualizer2Height !== root.desktopVisualizerHeight)
            root.desktopVisualizer2Height = root.desktopVisualizerHeight;
        if (root.desktopVisualizer2BarsCount !== root.desktopVisualizerBarsCount)
            root.desktopVisualizer2BarsCount = root.desktopVisualizerBarsCount;
        if (root.desktopVisualizer2SolidCount !== root.desktopVisualizerSolidCount)
            root.desktopVisualizer2SolidCount = root.desktopVisualizerSolidCount;
        if (root.desktopVisualizer2LedCount !== root.desktopVisualizerLedCount)
            root.desktopVisualizer2LedCount = root.desktopVisualizerLedCount;
        if (root.desktopVisualizer2SegmentsCount !== root.desktopVisualizerSegmentsCount)
            root.desktopVisualizer2SegmentsCount = root.desktopVisualizerSegmentsCount;
        if (root.desktopVisualizer2GlassSolidCount !== root.desktopVisualizerGlassSolidCount)
            root.desktopVisualizer2GlassSolidCount = root.desktopVisualizerGlassSolidCount;
        if (root.desktopVisualizer2GlassSegmentsCount !== root.desktopVisualizerGlassSegmentsCount)
            root.desktopVisualizer2GlassSegmentsCount = root.desktopVisualizerGlassSegmentsCount;
        if (root.desktopVisualizer2BarsThickness !== root.desktopVisualizerBarsThickness)
            root.desktopVisualizer2BarsThickness = root.desktopVisualizerBarsThickness;
        if (root.desktopVisualizer2BarsRounding !== root.desktopVisualizerBarsRounding)
            root.desktopVisualizer2BarsRounding = root.desktopVisualizerBarsRounding;
        if (root.desktopVisualizer2BarsOpacity !== root.desktopVisualizerBarsOpacity)
            root.desktopVisualizer2BarsOpacity = root.desktopVisualizerBarsOpacity;
        if (root.desktopVisualizer2WavesThickness !== root.desktopVisualizerWavesThickness)
            root.desktopVisualizer2WavesThickness = root.desktopVisualizerWavesThickness;
        if (root.desktopVisualizer2WavesOpacity !== root.desktopVisualizerWavesOpacity)
            root.desktopVisualizer2WavesOpacity = root.desktopVisualizerWavesOpacity;
        if (root.desktopVisualizer2SwellThickness !== root.desktopVisualizerSwellThickness)
            root.desktopVisualizer2SwellThickness = root.desktopVisualizerSwellThickness;
        if (root.desktopVisualizer2SwellOpacity !== root.desktopVisualizerSwellOpacity)
            root.desktopVisualizer2SwellOpacity = root.desktopVisualizerSwellOpacity;
        if (root.desktopVisualizer2SolidThickness !== root.desktopVisualizerSolidThickness)
            root.desktopVisualizer2SolidThickness = root.desktopVisualizerSolidThickness;
        if (root.desktopVisualizer2SolidRounding !== root.desktopVisualizerSolidRounding)
            root.desktopVisualizer2SolidRounding = root.desktopVisualizerSolidRounding;
        if (root.desktopVisualizer2SolidOpacity !== root.desktopVisualizerSolidOpacity)
            root.desktopVisualizer2SolidOpacity = root.desktopVisualizerSolidOpacity;
        if (root.desktopVisualizer2SegmentsThickness !== root.desktopVisualizerSegmentsThickness)
            root.desktopVisualizer2SegmentsThickness = root.desktopVisualizerSegmentsThickness;
        if (root.desktopVisualizer2SegmentsRounding !== root.desktopVisualizerSegmentsRounding)
            root.desktopVisualizer2SegmentsRounding = root.desktopVisualizerSegmentsRounding;
        if (root.desktopVisualizer2SegmentsOpacity !== root.desktopVisualizerSegmentsOpacity)
            root.desktopVisualizer2SegmentsOpacity = root.desktopVisualizerSegmentsOpacity;
        if (root.desktopVisualizer2LedThickness !== root.desktopVisualizerLedThickness)
            root.desktopVisualizer2LedThickness = root.desktopVisualizerLedThickness;
        if (root.desktopVisualizer2LedRounding !== root.desktopVisualizerLedRounding)
            root.desktopVisualizer2LedRounding = root.desktopVisualizerLedRounding;
        if (root.desktopVisualizer2LedOpacity !== root.desktopVisualizerLedOpacity)
            root.desktopVisualizer2LedOpacity = root.desktopVisualizerLedOpacity;
        if (root.desktopVisualizer2AuroraOpacity !== root.desktopVisualizerAuroraOpacity)
            root.desktopVisualizer2AuroraOpacity = root.desktopVisualizerAuroraOpacity;
        if (root.desktopVisualizer2EmbersOpacity !== root.desktopVisualizerEmbersOpacity)
            root.desktopVisualizer2EmbersOpacity = root.desktopVisualizerEmbersOpacity;
        if (root.desktopVisualizer2SparklesOpacity !== root.desktopVisualizerSparklesOpacity)
            root.desktopVisualizer2SparklesOpacity = root.desktopVisualizerSparklesOpacity;
        if (root.desktopVisualizer2Gain !== root.desktopVisualizerGain)
            root.desktopVisualizer2Gain = root.desktopVisualizerGain;
        if (root.desktopVisualizer2Attack !== root.desktopVisualizerAttack)
            root.desktopVisualizer2Attack = root.desktopVisualizerAttack;
        if (root.desktopVisualizer2Release !== root.desktopVisualizerRelease)
            root.desktopVisualizer2Release = root.desktopVisualizerRelease;
        if (root.desktopVisualizer2UseCustomColor !== root.desktopVisualizerUseCustomColor)
            root.desktopVisualizer2UseCustomColor = root.desktopVisualizerUseCustomColor;
        if (root.desktopVisualizer2CustomColor !== root.desktopVisualizerCustomColor)
            root.desktopVisualizer2CustomColor = root.desktopVisualizerCustomColor;
        if (root.desktopVisualizer2LedRows !== root.desktopVisualizerLedRows)
            root.desktopVisualizer2LedRows = root.desktopVisualizerLedRows;
        if (root.desktopVisualizer2LedPeaks !== root.desktopVisualizerLedPeaks)
            root.desktopVisualizer2LedPeaks = root.desktopVisualizerLedPeaks;
        if (root.desktopVisualizer2LedMirror !== root.desktopVisualizerLedMirror)
            root.desktopVisualizer2LedMirror = root.desktopVisualizerLedMirror;
        if (root.desktopVisualizer2SegmentsRows !== root.desktopVisualizerSegmentsRows)
            root.desktopVisualizer2SegmentsRows = root.desktopVisualizerSegmentsRows;
        if (root.desktopVisualizer2SegmentsPeaks !== root.desktopVisualizerSegmentsPeaks)
            root.desktopVisualizer2SegmentsPeaks = root.desktopVisualizerSegmentsPeaks;
        if (root.desktopVisualizer2SegmentsMirror !== root.desktopVisualizerSegmentsMirror)
            root.desktopVisualizer2SegmentsMirror = root.desktopVisualizerSegmentsMirror;
        if (root.desktopVisualizer2AuroraThickness !== root.desktopVisualizerAuroraThickness)
            root.desktopVisualizer2AuroraThickness = root.desktopVisualizerAuroraThickness;
        if (root.desktopVisualizer2AuroraRibbons !== root.desktopVisualizerAuroraRibbons)
            root.desktopVisualizer2AuroraRibbons = root.desktopVisualizerAuroraRibbons;
        if (root.desktopVisualizer2AuroraSpeed !== root.desktopVisualizerAuroraSpeed)
            root.desktopVisualizer2AuroraSpeed = root.desktopVisualizerAuroraSpeed;
        if (root.desktopVisualizer2RainDensity !== root.desktopVisualizerRainDensity)
            root.desktopVisualizer2RainDensity = root.desktopVisualizerRainDensity;
        if (root.desktopVisualizer2RainSpeed !== root.desktopVisualizerRainSpeed)
            root.desktopVisualizer2RainSpeed = root.desktopVisualizerRainSpeed;
        if (root.desktopVisualizer2RainOpacity !== root.desktopVisualizerRainOpacity)
            root.desktopVisualizer2RainOpacity = root.desktopVisualizerRainOpacity;
        if (root.desktopVisualizer2ScopeThickness !== root.desktopVisualizerScopeThickness)
            root.desktopVisualizer2ScopeThickness = root.desktopVisualizerScopeThickness;
        if (root.desktopVisualizer2ScopeOpacity !== root.desktopVisualizerScopeOpacity)
            root.desktopVisualizer2ScopeOpacity = root.desktopVisualizerScopeOpacity;
        if (root.desktopVisualizer2LavaScale !== root.desktopVisualizerLavaScale)
            root.desktopVisualizer2LavaScale = root.desktopVisualizerLavaScale;
        if (root.desktopVisualizer2LavaSpeed !== root.desktopVisualizerLavaSpeed)
            root.desktopVisualizer2LavaSpeed = root.desktopVisualizerLavaSpeed;
        if (root.desktopVisualizer2LavaOpacity !== root.desktopVisualizerLavaOpacity)
            root.desktopVisualizer2LavaOpacity = root.desktopVisualizerLavaOpacity;
        if (root.desktopVisualizer2RetrowaveSpeed !== root.desktopVisualizerRetrowaveSpeed)
            root.desktopVisualizer2RetrowaveSpeed = root.desktopVisualizerRetrowaveSpeed;
        if (root.desktopVisualizer2RetrowaveOpacity !== root.desktopVisualizerRetrowaveOpacity)
            root.desktopVisualizer2RetrowaveOpacity = root.desktopVisualizerRetrowaveOpacity;
        if (root.desktopVisualizer2GlassSwellThickness !== root.desktopVisualizerGlassSwellThickness)
            root.desktopVisualizer2GlassSwellThickness = root.desktopVisualizerGlassSwellThickness;
        if (root.desktopVisualizer2GlassSwellOpacity !== root.desktopVisualizerGlassSwellOpacity)
            root.desktopVisualizer2GlassSwellOpacity = root.desktopVisualizerGlassSwellOpacity;
        if (root.desktopVisualizer2GlassSolidThickness !== root.desktopVisualizerGlassSolidThickness)
            root.desktopVisualizer2GlassSolidThickness = root.desktopVisualizerGlassSolidThickness;
        if (root.desktopVisualizer2GlassSolidRounding !== root.desktopVisualizerGlassSolidRounding)
            root.desktopVisualizer2GlassSolidRounding = root.desktopVisualizerGlassSolidRounding;
        if (root.desktopVisualizer2GlassSolidOpacity !== root.desktopVisualizerGlassSolidOpacity)
            root.desktopVisualizer2GlassSolidOpacity = root.desktopVisualizerGlassSolidOpacity;
        if (root.desktopVisualizer2GlassSegmentsThickness !== root.desktopVisualizerGlassSegmentsThickness)
            root.desktopVisualizer2GlassSegmentsThickness = root.desktopVisualizerGlassSegmentsThickness;
        if (root.desktopVisualizer2GlassSegmentsRounding !== root.desktopVisualizerGlassSegmentsRounding)
            root.desktopVisualizer2GlassSegmentsRounding = root.desktopVisualizerGlassSegmentsRounding;
        if (root.desktopVisualizer2GlassSegmentsOpacity !== root.desktopVisualizerGlassSegmentsOpacity)
            root.desktopVisualizer2GlassSegmentsOpacity = root.desktopVisualizerGlassSegmentsOpacity;
        if (root.desktopVisualizer2GlassSegmentsRows !== root.desktopVisualizerGlassSegmentsRows)
            root.desktopVisualizer2GlassSegmentsRows = root.desktopVisualizerGlassSegmentsRows;
        if (root.desktopVisualizer2GlassSegmentsPeaks !== root.desktopVisualizerGlassSegmentsPeaks)
            root.desktopVisualizer2GlassSegmentsPeaks = root.desktopVisualizerGlassSegmentsPeaks;
        if (root.desktopVisualizer2GlassSegmentsMirror !== root.desktopVisualizerGlassSegmentsMirror)
            root.desktopVisualizer2GlassSegmentsMirror = root.desktopVisualizerGlassSegmentsMirror;
        root.syncingMirror = false;
    }

    function save() {
        if (!loaded || root.syncingMirror)
            return;
        if (root.desktopVisualizer2UseFirst)
            root.syncVisualizer2FromFirst();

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
        adapter.desktopVisualizerGain = root.desktopVisualizerGain;
        adapter.desktopVisualizerAttack = root.desktopVisualizerAttack;
        adapter.desktopVisualizerRelease = root.desktopVisualizerRelease;
        adapter.desktopVisualizerUseCustomColor = root.desktopVisualizerUseCustomColor;
        adapter.desktopVisualizerCustomColor = root.desktopVisualizerCustomColor;
        adapter.desktopVisualizerLedRows = root.desktopVisualizerLedRows;
        adapter.desktopVisualizerLedPeaks = root.desktopVisualizerLedPeaks;
        adapter.desktopVisualizerLedMirror = root.desktopVisualizerLedMirror;
        adapter.desktopVisualizerSegmentsRows = root.desktopVisualizerSegmentsRows;
        adapter.desktopVisualizerSegmentsPeaks = root.desktopVisualizerSegmentsPeaks;
        adapter.desktopVisualizerSegmentsMirror = root.desktopVisualizerSegmentsMirror;
        adapter.desktopVisualizerAuroraThickness = root.desktopVisualizerAuroraThickness;
        adapter.desktopVisualizerAuroraRibbons = root.desktopVisualizerAuroraRibbons;
        adapter.desktopVisualizerAuroraSpeed = root.desktopVisualizerAuroraSpeed;
        adapter.desktopVisualizerRainDensity = root.desktopVisualizerRainDensity;
        adapter.desktopVisualizerRainSpeed = root.desktopVisualizerRainSpeed;
        adapter.desktopVisualizerRainOpacity = root.desktopVisualizerRainOpacity;
        adapter.desktopVisualizerScopeThickness = root.desktopVisualizerScopeThickness;
        adapter.desktopVisualizerScopeOpacity = root.desktopVisualizerScopeOpacity;
        adapter.desktopVisualizerLavaScale = root.desktopVisualizerLavaScale;
        adapter.desktopVisualizerLavaSpeed = root.desktopVisualizerLavaSpeed;
        adapter.desktopVisualizerLavaOpacity = root.desktopVisualizerLavaOpacity;
        adapter.desktopVisualizerRetrowaveSpeed = root.desktopVisualizerRetrowaveSpeed;
        adapter.desktopVisualizerRetrowaveOpacity = root.desktopVisualizerRetrowaveOpacity;
        adapter.desktopVisualizerGlassSolidCount = root.desktopVisualizerGlassSolidCount;
        adapter.desktopVisualizerGlassSegmentsCount = root.desktopVisualizerGlassSegmentsCount;
        adapter.desktopVisualizerGlassSwellThickness = root.desktopVisualizerGlassSwellThickness;
        adapter.desktopVisualizerGlassSwellOpacity = root.desktopVisualizerGlassSwellOpacity;
        adapter.desktopVisualizerGlassSolidThickness = root.desktopVisualizerGlassSolidThickness;
        adapter.desktopVisualizerGlassSolidRounding = root.desktopVisualizerGlassSolidRounding;
        adapter.desktopVisualizerGlassSolidOpacity = root.desktopVisualizerGlassSolidOpacity;
        adapter.desktopVisualizerGlassSegmentsThickness = root.desktopVisualizerGlassSegmentsThickness;
        adapter.desktopVisualizerGlassSegmentsRounding = root.desktopVisualizerGlassSegmentsRounding;
        adapter.desktopVisualizerGlassSegmentsOpacity = root.desktopVisualizerGlassSegmentsOpacity;
        adapter.desktopVisualizerGlassSegmentsRows = root.desktopVisualizerGlassSegmentsRows;
        adapter.desktopVisualizerGlassSegmentsPeaks = root.desktopVisualizerGlassSegmentsPeaks;
        adapter.desktopVisualizerGlassSegmentsMirror = root.desktopVisualizerGlassSegmentsMirror;
        adapter.desktopVisualizer2 = root.desktopVisualizer2;
        adapter.desktopVisualizer2UseFirst = root.desktopVisualizer2UseFirst;
        adapter.desktopVisualizer2Style = root.desktopVisualizer2Style;
        adapter.desktopVisualizer2Secondary = root.desktopVisualizer2Secondary;
        adapter.desktopVisualizer2Position = root.desktopVisualizer2Position;
        adapter.desktopVisualizer2Height = root.desktopVisualizer2Height;
        adapter.desktopVisualizer2BarsCount = root.desktopVisualizer2BarsCount;
        adapter.desktopVisualizer2SolidCount = root.desktopVisualizer2SolidCount;
        adapter.desktopVisualizer2LedCount = root.desktopVisualizer2LedCount;
        adapter.desktopVisualizer2SegmentsCount = root.desktopVisualizer2SegmentsCount;
        adapter.desktopVisualizer2BarsThickness = root.desktopVisualizer2BarsThickness;
        adapter.desktopVisualizer2BarsRounding = root.desktopVisualizer2BarsRounding;
        adapter.desktopVisualizer2BarsOpacity = root.desktopVisualizer2BarsOpacity;
        adapter.desktopVisualizer2WavesThickness = root.desktopVisualizer2WavesThickness;
        adapter.desktopVisualizer2WavesOpacity = root.desktopVisualizer2WavesOpacity;
        adapter.desktopVisualizer2SwellThickness = root.desktopVisualizer2SwellThickness;
        adapter.desktopVisualizer2SwellOpacity = root.desktopVisualizer2SwellOpacity;
        adapter.desktopVisualizer2SolidThickness = root.desktopVisualizer2SolidThickness;
        adapter.desktopVisualizer2SolidRounding = root.desktopVisualizer2SolidRounding;
        adapter.desktopVisualizer2SolidOpacity = root.desktopVisualizer2SolidOpacity;
        adapter.desktopVisualizer2SegmentsThickness = root.desktopVisualizer2SegmentsThickness;
        adapter.desktopVisualizer2SegmentsRounding = root.desktopVisualizer2SegmentsRounding;
        adapter.desktopVisualizer2SegmentsOpacity = root.desktopVisualizer2SegmentsOpacity;
        adapter.desktopVisualizer2LedThickness = root.desktopVisualizer2LedThickness;
        adapter.desktopVisualizer2LedRounding = root.desktopVisualizer2LedRounding;
        adapter.desktopVisualizer2LedOpacity = root.desktopVisualizer2LedOpacity;
        adapter.desktopVisualizer2AuroraOpacity = root.desktopVisualizer2AuroraOpacity;
        adapter.desktopVisualizer2EmbersOpacity = root.desktopVisualizer2EmbersOpacity;
        adapter.desktopVisualizer2SparklesOpacity = root.desktopVisualizer2SparklesOpacity;
        adapter.desktopVisualizer2Gain = root.desktopVisualizer2Gain;
        adapter.desktopVisualizer2Attack = root.desktopVisualizer2Attack;
        adapter.desktopVisualizer2Release = root.desktopVisualizer2Release;
        adapter.desktopVisualizer2UseCustomColor = root.desktopVisualizer2UseCustomColor;
        adapter.desktopVisualizer2CustomColor = root.desktopVisualizer2CustomColor;
        adapter.desktopVisualizer2LedRows = root.desktopVisualizer2LedRows;
        adapter.desktopVisualizer2LedPeaks = root.desktopVisualizer2LedPeaks;
        adapter.desktopVisualizer2LedMirror = root.desktopVisualizer2LedMirror;
        adapter.desktopVisualizer2SegmentsRows = root.desktopVisualizer2SegmentsRows;
        adapter.desktopVisualizer2SegmentsPeaks = root.desktopVisualizer2SegmentsPeaks;
        adapter.desktopVisualizer2SegmentsMirror = root.desktopVisualizer2SegmentsMirror;
        adapter.desktopVisualizer2AuroraThickness = root.desktopVisualizer2AuroraThickness;
        adapter.desktopVisualizer2AuroraRibbons = root.desktopVisualizer2AuroraRibbons;
        adapter.desktopVisualizer2AuroraSpeed = root.desktopVisualizer2AuroraSpeed;
        adapter.desktopVisualizer2RainDensity = root.desktopVisualizer2RainDensity;
        adapter.desktopVisualizer2RainSpeed = root.desktopVisualizer2RainSpeed;
        adapter.desktopVisualizer2RainOpacity = root.desktopVisualizer2RainOpacity;
        adapter.desktopVisualizer2ScopeThickness = root.desktopVisualizer2ScopeThickness;
        adapter.desktopVisualizer2ScopeOpacity = root.desktopVisualizer2ScopeOpacity;
        adapter.desktopVisualizer2LavaScale = root.desktopVisualizer2LavaScale;
        adapter.desktopVisualizer2LavaSpeed = root.desktopVisualizer2LavaSpeed;
        adapter.desktopVisualizer2LavaOpacity = root.desktopVisualizer2LavaOpacity;
        adapter.desktopVisualizer2RetrowaveSpeed = root.desktopVisualizer2RetrowaveSpeed;
        adapter.desktopVisualizer2RetrowaveOpacity = root.desktopVisualizer2RetrowaveOpacity;
        adapter.desktopVisualizer2GlassSolidCount = root.desktopVisualizer2GlassSolidCount;
        adapter.desktopVisualizer2GlassSegmentsCount = root.desktopVisualizer2GlassSegmentsCount;
        adapter.desktopVisualizer2GlassSwellThickness = root.desktopVisualizer2GlassSwellThickness;
        adapter.desktopVisualizer2GlassSwellOpacity = root.desktopVisualizer2GlassSwellOpacity;
        adapter.desktopVisualizer2GlassSolidThickness = root.desktopVisualizer2GlassSolidThickness;
        adapter.desktopVisualizer2GlassSolidRounding = root.desktopVisualizer2GlassSolidRounding;
        adapter.desktopVisualizer2GlassSolidOpacity = root.desktopVisualizer2GlassSolidOpacity;
        adapter.desktopVisualizer2GlassSegmentsThickness = root.desktopVisualizer2GlassSegmentsThickness;
        adapter.desktopVisualizer2GlassSegmentsRounding = root.desktopVisualizer2GlassSegmentsRounding;
        adapter.desktopVisualizer2GlassSegmentsOpacity = root.desktopVisualizer2GlassSegmentsOpacity;
        adapter.desktopVisualizer2GlassSegmentsRows = root.desktopVisualizer2GlassSegmentsRows;
        adapter.desktopVisualizer2GlassSegmentsPeaks = root.desktopVisualizer2GlassSegmentsPeaks;
        adapter.desktopVisualizer2GlassSegmentsMirror = root.desktopVisualizer2GlassSegmentsMirror;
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
            property real desktopVisualizerGain: 1.0
            property real desktopVisualizerAttack: 0.45
            property real desktopVisualizerRelease: 0.35
            property bool desktopVisualizerUseCustomColor: false
            property string desktopVisualizerCustomColor: "#ff7a5c"
            property int desktopVisualizerLedRows: 8
            property bool desktopVisualizerLedPeaks: true
            property bool desktopVisualizerLedMirror: false
            property int desktopVisualizerSegmentsRows: 8
            property bool desktopVisualizerSegmentsPeaks: false
            property bool desktopVisualizerSegmentsMirror: false
            property real desktopVisualizerAuroraThickness: 1.0
            property int desktopVisualizerAuroraRibbons: 3
            property real desktopVisualizerAuroraSpeed: 1.0
            property real desktopVisualizerRainDensity: 0.6
            property real desktopVisualizerRainSpeed: 1.0
            property real desktopVisualizerRainOpacity: 1.0
            property real desktopVisualizerScopeThickness: 0.5
            property real desktopVisualizerScopeOpacity: 1.0
            property real desktopVisualizerLavaScale: 1.0
            property real desktopVisualizerLavaSpeed: 1.0
            property real desktopVisualizerLavaOpacity: 1.0
            property real desktopVisualizerRetrowaveSpeed: 1.0
            property real desktopVisualizerRetrowaveOpacity: 1.0
            property int desktopVisualizerGlassSolidCount: 128
            property int desktopVisualizerGlassSegmentsCount: 64
            property real desktopVisualizerGlassSwellThickness: 0.72
            property real desktopVisualizerGlassSwellOpacity: 1.0
            property real desktopVisualizerGlassSolidThickness: 0.70
            property real desktopVisualizerGlassSolidRounding: 1.0
            property real desktopVisualizerGlassSolidOpacity: 1.0
            property real desktopVisualizerGlassSegmentsThickness: 0.70
            property real desktopVisualizerGlassSegmentsRounding: 1.0
            property real desktopVisualizerGlassSegmentsOpacity: 1.0
            property int desktopVisualizerGlassSegmentsRows: 8
            property bool desktopVisualizerGlassSegmentsPeaks: false
            property bool desktopVisualizerGlassSegmentsMirror: false
            property bool desktopVisualizer2: false
            property bool desktopVisualizer2UseFirst: false
            property string desktopVisualizer2Style: "bars"
            property bool desktopVisualizer2Secondary: true
            property string desktopVisualizer2Position: "bottom"
            property real desktopVisualizer2Height: 0.20
            property int desktopVisualizer2BarsCount: 96
            property int desktopVisualizer2SolidCount: 128
            property int desktopVisualizer2LedCount: 56
            property int desktopVisualizer2SegmentsCount: 64
            property real desktopVisualizer2BarsThickness: 0.78
            property real desktopVisualizer2BarsRounding: 0.28
            property real desktopVisualizer2BarsOpacity: 0.58
            property real desktopVisualizer2WavesThickness: 0.90
            property real desktopVisualizer2WavesOpacity: 0.86
            property real desktopVisualizer2SwellThickness: 0.72
            property real desktopVisualizer2SwellOpacity: 1.0
            property real desktopVisualizer2SolidThickness: 0.70
            property real desktopVisualizer2SolidRounding: 1.0
            property real desktopVisualizer2SolidOpacity: 1.0
            property real desktopVisualizer2SegmentsThickness: 0.70
            property real desktopVisualizer2SegmentsRounding: 1.0
            property real desktopVisualizer2SegmentsOpacity: 1.0
            property real desktopVisualizer2LedThickness: 0.72
            property real desktopVisualizer2LedRounding: 0.0
            property real desktopVisualizer2LedOpacity: 1.0
            property real desktopVisualizer2AuroraOpacity: 1.0
            property real desktopVisualizer2EmbersOpacity: 1.0
            property real desktopVisualizer2SparklesOpacity: 1.0
            property real desktopVisualizer2Gain: 1.0
            property real desktopVisualizer2Attack: 0.45
            property real desktopVisualizer2Release: 0.35
            property bool desktopVisualizer2UseCustomColor: false
            property string desktopVisualizer2CustomColor: "#ff7a5c"
            property int desktopVisualizer2LedRows: 8
            property bool desktopVisualizer2LedPeaks: true
            property bool desktopVisualizer2LedMirror: false
            property int desktopVisualizer2SegmentsRows: 8
            property bool desktopVisualizer2SegmentsPeaks: false
            property bool desktopVisualizer2SegmentsMirror: false
            property real desktopVisualizer2AuroraThickness: 1.0
            property int desktopVisualizer2AuroraRibbons: 3
            property real desktopVisualizer2AuroraSpeed: 1.0
            property real desktopVisualizer2RainDensity: 0.6
            property real desktopVisualizer2RainSpeed: 1.0
            property real desktopVisualizer2RainOpacity: 1.0
            property real desktopVisualizer2ScopeThickness: 0.5
            property real desktopVisualizer2ScopeOpacity: 1.0
            property real desktopVisualizer2LavaScale: 1.0
            property real desktopVisualizer2LavaSpeed: 1.0
            property real desktopVisualizer2LavaOpacity: 1.0
            property real desktopVisualizer2RetrowaveSpeed: 1.0
            property real desktopVisualizer2RetrowaveOpacity: 1.0
            property int desktopVisualizer2GlassSolidCount: 128
            property int desktopVisualizer2GlassSegmentsCount: 64
            property real desktopVisualizer2GlassSwellThickness: 0.72
            property real desktopVisualizer2GlassSwellOpacity: 1.0
            property real desktopVisualizer2GlassSolidThickness: 0.70
            property real desktopVisualizer2GlassSolidRounding: 1.0
            property real desktopVisualizer2GlassSolidOpacity: 1.0
            property real desktopVisualizer2GlassSegmentsThickness: 0.70
            property real desktopVisualizer2GlassSegmentsRounding: 1.0
            property real desktopVisualizer2GlassSegmentsOpacity: 1.0
            property int desktopVisualizer2GlassSegmentsRows: 8
            property bool desktopVisualizer2GlassSegmentsPeaks: false
            property bool desktopVisualizer2GlassSegmentsMirror: false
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
                : adapter.desktopVisualizerStyle === "rain" ? "rain"
                : adapter.desktopVisualizerStyle === "scope" ? "scope"
                : adapter.desktopVisualizerStyle === "lava" ? "lava"
                : adapter.desktopVisualizerStyle === "retrowave" ? "retrowave"
                : adapter.desktopVisualizerStyle === "glassSwell" ? "glassSwell"
                : adapter.desktopVisualizerStyle === "glassSolid" ? "glassSolid"
                : adapter.desktopVisualizerStyle === "glassSegments" ? "glassSegments"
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
            // Mejoras comunes y propias de los estilos nuevos.
            root.desktopVisualizerGain = root.savedRange(
                adapter.desktopVisualizerGain, 1.0, 0.5, 2.0);
            root.desktopVisualizerAttack = root.savedRange(
                adapter.desktopVisualizerAttack, 0.45, 0.05, 1.0);
            root.desktopVisualizerRelease = root.savedRange(
                adapter.desktopVisualizerRelease, 0.35, 0.05, 1.0);
            root.desktopVisualizerUseCustomColor =
                adapter.desktopVisualizerUseCustomColor === true;
            root.desktopVisualizerCustomColor =
                typeof adapter.desktopVisualizerCustomColor === "string"
                && adapter.desktopVisualizerCustomColor.length > 0
                ? adapter.desktopVisualizerCustomColor : "#ff7a5c";
            root.desktopVisualizerLedRows = root.savedCount(
                adapter.desktopVisualizerLedRows, 8, 4, 12);
            root.desktopVisualizerLedPeaks =
                adapter.desktopVisualizerLedPeaks !== false;
            root.desktopVisualizerLedMirror =
                adapter.desktopVisualizerLedMirror === true;
            root.desktopVisualizerSegmentsRows = root.savedCount(
                adapter.desktopVisualizerSegmentsRows, 8, 4, 12);
            root.desktopVisualizerSegmentsPeaks =
                adapter.desktopVisualizerSegmentsPeaks === true;
            root.desktopVisualizerSegmentsMirror =
                adapter.desktopVisualizerSegmentsMirror === true;
            root.desktopVisualizerAuroraThickness = root.savedRange(
                adapter.desktopVisualizerAuroraThickness, 1.0, 0.5, 1.5);
            root.desktopVisualizerAuroraRibbons = root.savedCount(
                adapter.desktopVisualizerAuroraRibbons, 3, 1, 6);
            root.desktopVisualizerAuroraSpeed = root.savedRange(
                adapter.desktopVisualizerAuroraSpeed, 1.0, 0.5, 2.0);
            root.desktopVisualizerRainDensity = root.savedRange(
                adapter.desktopVisualizerRainDensity, 0.6, 0.15, 1.0);
            root.desktopVisualizerRainSpeed = root.savedRange(
                adapter.desktopVisualizerRainSpeed, 1.0, 0.25, 2.0);
            root.desktopVisualizerRainOpacity = root.savedRange(
                adapter.desktopVisualizerRainOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizerScopeThickness = root.savedRange(
                adapter.desktopVisualizerScopeThickness, 0.5, 0.10, 1.0);
            root.desktopVisualizerScopeOpacity = root.savedRange(
                adapter.desktopVisualizerScopeOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizerLavaScale = root.savedRange(
                adapter.desktopVisualizerLavaScale, 1.0, 0.5, 1.5);
            root.desktopVisualizerLavaSpeed = root.savedRange(
                adapter.desktopVisualizerLavaSpeed, 1.0, 0.25, 2.0);
            root.desktopVisualizerLavaOpacity = root.savedRange(
                adapter.desktopVisualizerLavaOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizerRetrowaveSpeed = root.savedRange(
                adapter.desktopVisualizerRetrowaveSpeed, 1.0, 0.25, 2.0);
            root.desktopVisualizerRetrowaveOpacity = root.savedRange(
                adapter.desktopVisualizerRetrowaveOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizerGlassSolidCount = root.savedCount(
                adapter.desktopVisualizerGlassSolidCount, 128, 8, 128);
            root.desktopVisualizerGlassSegmentsCount = root.savedCount(
                adapter.desktopVisualizerGlassSegmentsCount, 64, 8, 128);
            root.desktopVisualizerGlassSwellThickness = root.savedUnit(
                adapter.desktopVisualizerGlassSwellThickness, 0.72, 0.15);
            root.desktopVisualizerGlassSwellOpacity = root.savedUnit(
                adapter.desktopVisualizerGlassSwellOpacity, 1.0, 0.05);
            root.desktopVisualizerGlassSolidThickness = root.savedUnit(
                adapter.desktopVisualizerGlassSolidThickness, 0.70, 0.15);
            root.desktopVisualizerGlassSolidRounding = root.savedUnit(
                adapter.desktopVisualizerGlassSolidRounding, 1.0, 0.0);
            root.desktopVisualizerGlassSolidOpacity = root.savedUnit(
                adapter.desktopVisualizerGlassSolidOpacity, 1.0, 0.05);
            root.desktopVisualizerGlassSegmentsThickness = root.savedUnit(
                adapter.desktopVisualizerGlassSegmentsThickness, 0.70, 0.15);
            root.desktopVisualizerGlassSegmentsRounding = root.savedUnit(
                adapter.desktopVisualizerGlassSegmentsRounding, 1.0, 0.0);
            root.desktopVisualizerGlassSegmentsOpacity = root.savedUnit(
                adapter.desktopVisualizerGlassSegmentsOpacity, 1.0, 0.05);
            root.desktopVisualizerGlassSegmentsRows = root.savedCount(
                adapter.desktopVisualizerGlassSegmentsRows, 8, 4, 12);
            root.desktopVisualizerGlassSegmentsPeaks =
                adapter.desktopVisualizerGlassSegmentsPeaks === true;
            root.desktopVisualizerGlassSegmentsMirror =
                adapter.desktopVisualizerGlassSegmentsMirror === true;
            root.desktopVisualizer2 = adapter.desktopVisualizer2 === true;
            root.desktopVisualizer2UseFirst =
                adapter.desktopVisualizer2UseFirst === true;
            root.desktopVisualizer2Style =
                adapter.desktopVisualizer2Style === "waves" ? "waves"
                : adapter.desktopVisualizer2Style === "solid" ? "solid"
                : adapter.desktopVisualizer2Style === "segments" ? "segments"
                : adapter.desktopVisualizer2Style === "swell" ? "swell"
                : adapter.desktopVisualizer2Style === "led" ? "led"
                : adapter.desktopVisualizer2Style === "aurora" ? "aurora"
                : adapter.desktopVisualizer2Style === "embers" ? "embers"
                : adapter.desktopVisualizer2Style === "sparkles" ? "sparkles"
                : adapter.desktopVisualizer2Style === "rain" ? "rain"
                : adapter.desktopVisualizer2Style === "scope" ? "scope"
                : adapter.desktopVisualizer2Style === "lava" ? "lava"
                : adapter.desktopVisualizer2Style === "retrowave" ? "retrowave"
                : adapter.desktopVisualizer2Style === "glassSwell" ? "glassSwell"
                : adapter.desktopVisualizer2Style === "glassSolid" ? "glassSolid"
                : adapter.desktopVisualizer2Style === "glassSegments" ? "glassSegments"
                : "bars";
            root.desktopVisualizer2Secondary =
                adapter.desktopVisualizer2Secondary !== false;
            root.desktopVisualizer2Position =
                adapter.desktopVisualizer2Position === "top" ? "top"
                : adapter.desktopVisualizer2Position === "left" ? "left"
                : adapter.desktopVisualizer2Position === "right" ? "right"
                : "bottom";
            root.desktopVisualizer2Height = root.savedUnit(
                adapter.desktopVisualizer2Height, 0.20, 0.05);
            root.desktopVisualizer2BarsCount = root.savedCount(
                adapter.desktopVisualizer2BarsCount, 96, 8, 128);
            root.desktopVisualizer2SolidCount = root.savedCount(
                adapter.desktopVisualizer2SolidCount, 128, 8, 128);
            root.desktopVisualizer2LedCount = root.savedCount(
                adapter.desktopVisualizer2LedCount, 56, 8, 128);
            root.desktopVisualizer2SegmentsCount = root.savedCount(
                adapter.desktopVisualizer2SegmentsCount, 64, 8, 128);
            root.desktopVisualizer2BarsThickness = root.savedUnit(
                adapter.desktopVisualizer2BarsThickness, 0.78, 0.15);
            root.desktopVisualizer2BarsRounding = root.savedUnit(
                adapter.desktopVisualizer2BarsRounding, 0.28, 0.0);
            root.desktopVisualizer2BarsOpacity = root.savedUnit(
                adapter.desktopVisualizer2BarsOpacity, 0.58, 0.05);
            root.desktopVisualizer2WavesThickness = root.savedUnit(
                adapter.desktopVisualizer2WavesThickness, 0.90, 0.2);
            root.desktopVisualizer2WavesOpacity = root.savedUnit(
                adapter.desktopVisualizer2WavesOpacity, 0.86, 0.05);
            root.desktopVisualizer2SwellThickness = root.savedUnit(
                adapter.desktopVisualizer2SwellThickness, 0.72, 0.2);
            root.desktopVisualizer2SwellOpacity = root.savedUnit(
                adapter.desktopVisualizer2SwellOpacity, 1.0, 0.05);
            root.desktopVisualizer2SolidThickness = root.savedUnit(
                adapter.desktopVisualizer2SolidThickness, 0.70, 0.15);
            root.desktopVisualizer2SolidRounding = root.savedUnit(
                adapter.desktopVisualizer2SolidRounding, 1.0, 0.0);
            root.desktopVisualizer2SolidOpacity = root.savedUnit(
                adapter.desktopVisualizer2SolidOpacity, 1.0, 0.05);
            root.desktopVisualizer2SegmentsThickness = root.savedUnit(
                adapter.desktopVisualizer2SegmentsThickness, 0.70, 0.15);
            root.desktopVisualizer2SegmentsRounding = root.savedUnit(
                adapter.desktopVisualizer2SegmentsRounding, 1.0, 0.0);
            root.desktopVisualizer2SegmentsOpacity = root.savedUnit(
                adapter.desktopVisualizer2SegmentsOpacity, 1.0, 0.05);
            root.desktopVisualizer2LedThickness = root.savedUnit(
                adapter.desktopVisualizer2LedThickness, 0.72, 0.15);
            root.desktopVisualizer2LedRounding = root.savedUnit(
                adapter.desktopVisualizer2LedRounding, 0.0, 0.0);
            root.desktopVisualizer2LedOpacity = root.savedUnit(
                adapter.desktopVisualizer2LedOpacity, 1.0, 0.05);
            root.desktopVisualizer2AuroraOpacity = root.savedUnit(
                adapter.desktopVisualizer2AuroraOpacity, 1.0, 0.05);
            root.desktopVisualizer2EmbersOpacity = root.savedUnit(
                adapter.desktopVisualizer2EmbersOpacity, 1.0, 0.05);
            root.desktopVisualizer2SparklesOpacity = root.savedUnit(
                adapter.desktopVisualizer2SparklesOpacity, 1.0, 0.05);
            // Mejoras comunes y propias de los estilos nuevos.
            root.desktopVisualizer2Gain = root.savedRange(
                adapter.desktopVisualizer2Gain, 1.0, 0.5, 2.0);
            root.desktopVisualizer2Attack = root.savedRange(
                adapter.desktopVisualizer2Attack, 0.45, 0.05, 1.0);
            root.desktopVisualizer2Release = root.savedRange(
                adapter.desktopVisualizer2Release, 0.35, 0.05, 1.0);
            root.desktopVisualizer2UseCustomColor =
                adapter.desktopVisualizer2UseCustomColor === true;
            root.desktopVisualizer2CustomColor =
                typeof adapter.desktopVisualizer2CustomColor === "string"
                && adapter.desktopVisualizer2CustomColor.length > 0
                ? adapter.desktopVisualizer2CustomColor : "#ff7a5c";
            root.desktopVisualizer2LedRows = root.savedCount(
                adapter.desktopVisualizer2LedRows, 8, 4, 12);
            root.desktopVisualizer2LedPeaks =
                adapter.desktopVisualizer2LedPeaks !== false;
            root.desktopVisualizer2LedMirror =
                adapter.desktopVisualizer2LedMirror === true;
            root.desktopVisualizer2SegmentsRows = root.savedCount(
                adapter.desktopVisualizer2SegmentsRows, 8, 4, 12);
            root.desktopVisualizer2SegmentsPeaks =
                adapter.desktopVisualizer2SegmentsPeaks === true;
            root.desktopVisualizer2SegmentsMirror =
                adapter.desktopVisualizer2SegmentsMirror === true;
            root.desktopVisualizer2AuroraThickness = root.savedRange(
                adapter.desktopVisualizer2AuroraThickness, 1.0, 0.5, 1.5);
            root.desktopVisualizer2AuroraRibbons = root.savedCount(
                adapter.desktopVisualizer2AuroraRibbons, 3, 1, 6);
            root.desktopVisualizer2AuroraSpeed = root.savedRange(
                adapter.desktopVisualizer2AuroraSpeed, 1.0, 0.5, 2.0);
            root.desktopVisualizer2RainDensity = root.savedRange(
                adapter.desktopVisualizer2RainDensity, 0.6, 0.15, 1.0);
            root.desktopVisualizer2RainSpeed = root.savedRange(
                adapter.desktopVisualizer2RainSpeed, 1.0, 0.25, 2.0);
            root.desktopVisualizer2RainOpacity = root.savedRange(
                adapter.desktopVisualizer2RainOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizer2ScopeThickness = root.savedRange(
                adapter.desktopVisualizer2ScopeThickness, 0.5, 0.10, 1.0);
            root.desktopVisualizer2ScopeOpacity = root.savedRange(
                adapter.desktopVisualizer2ScopeOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizer2LavaScale = root.savedRange(
                adapter.desktopVisualizer2LavaScale, 1.0, 0.5, 1.5);
            root.desktopVisualizer2LavaSpeed = root.savedRange(
                adapter.desktopVisualizer2LavaSpeed, 1.0, 0.25, 2.0);
            root.desktopVisualizer2LavaOpacity = root.savedRange(
                adapter.desktopVisualizer2LavaOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizer2RetrowaveSpeed = root.savedRange(
                adapter.desktopVisualizer2RetrowaveSpeed, 1.0, 0.25, 2.0);
            root.desktopVisualizer2RetrowaveOpacity = root.savedRange(
                adapter.desktopVisualizer2RetrowaveOpacity, 1.0, 0.05, 1.0);
            root.desktopVisualizer2GlassSolidCount = root.savedCount(
                adapter.desktopVisualizer2GlassSolidCount, 128, 8, 128);
            root.desktopVisualizer2GlassSegmentsCount = root.savedCount(
                adapter.desktopVisualizer2GlassSegmentsCount, 64, 8, 128);
            root.desktopVisualizer2GlassSwellThickness = root.savedUnit(
                adapter.desktopVisualizer2GlassSwellThickness, 0.72, 0.15);
            root.desktopVisualizer2GlassSwellOpacity = root.savedUnit(
                adapter.desktopVisualizer2GlassSwellOpacity, 1.0, 0.05);
            root.desktopVisualizer2GlassSolidThickness = root.savedUnit(
                adapter.desktopVisualizer2GlassSolidThickness, 0.70, 0.15);
            root.desktopVisualizer2GlassSolidRounding = root.savedUnit(
                adapter.desktopVisualizer2GlassSolidRounding, 1.0, 0.0);
            root.desktopVisualizer2GlassSolidOpacity = root.savedUnit(
                adapter.desktopVisualizer2GlassSolidOpacity, 1.0, 0.05);
            root.desktopVisualizer2GlassSegmentsThickness = root.savedUnit(
                adapter.desktopVisualizer2GlassSegmentsThickness, 0.70, 0.15);
            root.desktopVisualizer2GlassSegmentsRounding = root.savedUnit(
                adapter.desktopVisualizer2GlassSegmentsRounding, 1.0, 0.0);
            root.desktopVisualizer2GlassSegmentsOpacity = root.savedUnit(
                adapter.desktopVisualizer2GlassSegmentsOpacity, 1.0, 0.05);
            root.desktopVisualizer2GlassSegmentsRows = root.savedCount(
                adapter.desktopVisualizer2GlassSegmentsRows, 8, 4, 12);
            root.desktopVisualizer2GlassSegmentsPeaks =
                adapter.desktopVisualizer2GlassSegmentsPeaks === true;
            root.desktopVisualizer2GlassSegmentsMirror =
                adapter.desktopVisualizer2GlassSegmentsMirror === true;
            root.loaded = true;
            if (root.desktopVisualizer2UseFirst)
                root.syncVisualizer2FromFirst();
        }
    }
}

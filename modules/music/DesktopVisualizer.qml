import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Visualizador de audio de fondo.

  Vive en la capa inferior de layer-shell (Bottom): por encima del wallpaper
  y por debajo de ventanas, barra y dock. Se crea una instancia en el monitor
  principal y, si está activado, también en los secundarios. Puede ir abajo
  (por defecto), arriba o a un lado, con un grosor elegible en Diseño.
  Las barras y la onda nacen
  del borde elegido y se dibujan a todo lo largo mientras hay sonido; en
  pausa o silencio no se muestran. La forma, el grosor y el lado se eligen
  en Diseño del menú secundario y se apaga desde el mismo selector. Estilos: "bars" (escamas),
  "waves" (mareas), "swell" (oleaje), "solid" (núcleo), "segments"
  (segmentos), "glassSwell" (oleaje cristal), "glassSolid" (núcleo
  cristal), "glassSegments" (segmentos cristal), "led" (LED), "aurora"
  (aurora), "embers" (brasas), "sparkles" (destellos), "rain" (lluvia
  digital), "scope" (osciloscopio), "lava" (lava/metaballs) y "retrowave"
  (retrowave).
*/
PanelWindow {
    id: root

    // La instancia la crea un Variants de shell.qml, una por monitor.
    required property var modelData
    screen: modelData
    // El Variants de shell.qml sólo lo crea mientras está activado.
    property bool enabled: false
    // "bars", "waves", "swell", "solid", "segments", "glassSwell",
    // "glassSolid", "glassSegments", "led", "aurora", "embers",
    // "sparkles", "rain", "scope", "lava" o "retrowave".
    property string visualizerStyle: "bars"
    // "bottom" (abajo, como siempre), "top" (arriba, espejado), "left" o
    // "right" (a los lados, girado 90°).
    property string visualizerPosition: "bottom"
    // Altura de la franja como fracción del alto de pantalla (5 %..40 %),
    // elegida con el deslizador Altura de Diseño > Ajustes.
    property real visualizerHeight: 0.20
    // Cantidad de barras/columnas de los estilos de barras.
    property int barsCount: 96
    property int solidCount: 128
    property int ledCount: 56
    property int segmentsCount: 64
    property int glassSolidCount: 128
    property int glassSegmentsCount: 64

    // Apariencia por estilo (0..1), elegida en Diseño > Ajustes.
    property real barsThickness: 0.78
    property real barsRounding: 0.28
    property real barsOpacity: 0.58
    property real wavesThickness: 0.90
    property real wavesOpacity: 0.86
    property real swellThickness: 0.72
    property real swellOpacity: 1.0
    property real solidThickness: 0.70
    property real solidRounding: 1.0
    property real solidOpacity: 1.0
    property real segmentsThickness: 0.70
    property real segmentsRounding: 1.0
    property real segmentsOpacity: 1.0
    property real glassSwellThickness: 0.72
    property real glassSwellOpacity: 1.0
    property real glassSolidThickness: 0.70
    property real glassSolidRounding: 1.0
    property real glassSolidOpacity: 1.0
    property real glassSegmentsThickness: 0.70
    property real glassSegmentsRounding: 1.0
    property real glassSegmentsOpacity: 1.0
    property real ledThickness: 0.72
    property real ledRounding: 0.0
    property real ledOpacity: 1.0
    property real auroraOpacity: 1.0
    property real embersOpacity: 1.0
    property real sparklesOpacity: 1.0

    // Mejoras comunes: sensibilidad/ganancia, ataque y caída de las
    // envolventes, y color propio o seguir el tema.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    // LED y Segmentos: filas configurables (4, 8 o 12), picos opcionales
    // y modo espejo/simétrico.
    property int ledRows: 8
    property bool ledPeaks: true
    property bool ledMirror: false
    property int segmentsRows: 8
    property bool segmentsPeaks: false
    property bool segmentsMirror: false
    property int glassSegmentsRows: 8
    property bool glassSegmentsPeaks: false
    property bool glassSegmentsMirror: false

    // Aurora: grosor/altura de las cintas, nº de cintas y velocidad.
    property real auroraThickness: 1.0
    property int auroraRibbons: 3
    property real auroraSpeed: 1.0

    // Estilos nuevos: sus mandos propios.
    property real rainDensity: 0.6
    property real rainSpeed: 1.0
    property real rainOpacity: 1.0
    property real scopeThickness: 0.5
    property real scopeOpacity: 1.0
    property real lavaScale: 1.0
    property real lavaSpeed: 1.0
    property real lavaOpacity: 1.0
    property real retrowaveSpeed: 1.0
    property real retrowaveOpacity: 1.0

    // Transparencia del estilo activo.
    readonly property real styleOpacity:
        root.visualizerStyle === "bars" ? root.barsOpacity
        : root.visualizerStyle === "waves" ? root.wavesOpacity
        : root.visualizerStyle === "swell" ? root.swellOpacity
        : root.visualizerStyle === "solid" ? root.solidOpacity
        : root.visualizerStyle === "segments" ? root.segmentsOpacity
        : root.visualizerStyle === "glassSwell" ? root.glassSwellOpacity
        : root.visualizerStyle === "glassSolid" ? root.glassSolidOpacity
        : root.visualizerStyle === "glassSegments" ? root.glassSegmentsOpacity
        : root.visualizerStyle === "led" ? root.ledOpacity
        : root.visualizerStyle === "aurora" ? root.auroraOpacity
        : root.visualizerStyle === "embers" ? root.embersOpacity
        : root.visualizerStyle === "sparkles" ? root.sparklesOpacity
        : root.visualizerStyle === "rain" ? root.rainOpacity
        : root.visualizerStyle === "scope" ? root.scopeOpacity
        : root.visualizerStyle === "lava" ? root.lavaOpacity
        : root.visualizerStyle === "retrowave" ? root.retrowaveOpacity
        : 1.0
    // Los tres estilos clásicos los pinta Spectrum; los demás, su propio
    // componente. Spectrum se oculta en esos casos.
    readonly property bool spectrumStyle:
        root.visualizerStyle === "bars" || root.visualizerStyle === "waves"
        || root.visualizerStyle === "solid"
    readonly property bool vertical:
        root.visualizerPosition === "left" || root.visualizerPosition === "right"
    // Grosor de la franja, como fracción del alto de pantalla.
    readonly property real sizeFraction: Math.max(0.05,
        Math.min(0.40, root.visualizerHeight))
    readonly property int thickness: Math.max(48,
        Math.round((root.screen ? root.screen.height : 1080) * root.sizeFraction))

    readonly property list<MprisPlayer> players: Mpris.players
        && Mpris.players.values ? Mpris.players.values : []

    readonly property bool playing: {
        for (let i = 0; i < root.players.length; ++i) {
            if (root.players[i] && root.players[i].isPlaying)
                return true;
        }
        return false;
    }

    // En horizontal ocupa todo el ancho a lo alto elegido; en vertical,
    // todo el alto a lo ancho elegido del lado elegido. Queda anclado al
    // borde para quedar detrás de barras y docks sin taparlos.
    // Sin musica la ventana se desmapea por completo: una superficie
    // transparente mapeada puede disparar el blur de KWin sobre toda la
    // franja en Plasma nuevo (reportado en CachyOS como blur intenso sin
    // musica). shown se apaga tras el fundido de salida.
    property bool shown: root.playing
    onPlayingChanged: {
        if (root.playing) {
            hideTimer.stop();
            root.shown = true;
        } else {
            hideTimer.restart();
        }
    }
    Timer {
        id: hideTimer
        interval: 320
        onTriggered: root.shown = false
    }
    visible: root.enabled && root.shown
    anchors {
        left: root.visualizerPosition !== "right"
        right: root.visualizerPosition !== "left"
        top: root.visualizerPosition !== "bottom"
        bottom: root.visualizerPosition !== "top"
    }
    implicitWidth: root.vertical ? root.thickness : 0
    implicitHeight: root.vertical ? 0 : root.thickness
    // Ignora la zona exclusiva de la barra/dock de abajo: si no, la
    // superficie se recorta a la altura del área de trabajo y el
    // visualizador flota encima en vez de nacer del borde físico.
    // ExclusionMode.Ignore usa -1 como centinela, pero Quickshell 0.3.2 lo
    // escala con QT_SCALE_FACTOR; -2 conserva el signo en todas las escalas.
    exclusiveZone: -2
    focusable: false
    color: "transparent"
    // Bottom queda sobre el fondo del escritorio (Background) y debajo de
    // las ventanas y de las capas Top/Overlay donde viven barra y dock.
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // No recibe clics: toda la superficie es transparente al puntero.
    mask: Region {
        x: 0
        y: 0
        width: 0
        height: 0
    }

    // Orientación: abajo va tal cual; arriba se voltea en vertical
    // (crece hacia abajo, como la Marea del modo superior); a los lados
    // se gira 90° para que los visualizadores crezcan desde el borde.
    Item {
        id: orientation
        anchors.fill: parent

        Item {
            id: content
            width: root.vertical ? parent.height : parent.width
            height: root.vertical ? parent.width : parent.height
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            // Arriba: se invierte en vertical (como la Marea). A los lados:
            // giro de 90°/270° para que crezca desde el borde.
            transform: [
                Rotation {
                    angle: root.visualizerPosition === "left" ? 90
                        : root.visualizerPosition === "right" ? 270
                        : 0
                    origin.x: content.width / 2
                    origin.y: content.height / 2
                },
                Scale {
                    yScale: root.visualizerPosition === "top" ? -1 : 1
                    origin.x: content.width / 2
                    origin.y: content.height / 2
                }
            ]

        Item {
            id: stage

        anchors.fill: parent
        opacity: root.playing ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        Spectrum {
            id: spectrum

            anchors.fill: parent
            visible: root.spectrumStyle
            active: root.enabled && root.playing && root.spectrumStyle
            playing: root.playing
            waveStyle: root.visualizerStyle === "waves"
            solidStyle: root.visualizerStyle === "solid"
            // Las sólidas usan una barra por banda real del sampler (sin
            // interpolar) para que cada una se mueva por separado, como en
            // el modo compacto; las translúcidas se interpolan para llenar
            // pantallas anchas sin bloques enormes.
            barCount: root.visualizerStyle === "solid"
                ? root.solidCount
                : SpectrumMath.BARS
            detailBars: root.visualizerStyle === "solid"
                ? 0
                : root.visualizerStyle === "bars"
                    ? root.barsCount
                    : Math.max(32, Math.min(128,
                        Math.round(root.width / 18)))
            // Deja aire arriba para que los picos no se corten contra el
            // borde de la franja.
            barHeightRatio: 0.90
            barInset: 0
            barSpacing: 4
            barRadius: 2
            barWidthRatio: root.visualizerStyle === "bars"
                ? root.barsThickness : 0
            barRounding: root.visualizerStyle === "bars"
                ? root.barsRounding : -1
            solidWidthRatio: root.solidThickness
            solidRounding: root.solidRounding
            waveAmplitude: Math.min(0.90, root.wavesThickness)
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.styleOpacity
        }

        // ── Estilos ambientales ─────────────────────────────────────
        // Cada uno gestiona su propio feed (LevelsSource) y sólo corre
        // mientras está seleccionado.
        SwellVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "swell"
            active: root.enabled && root.playing && root.visualizerStyle === "swell"
            playing: root.playing
            thickness: root.swellThickness
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.swellOpacity
        }

        SegmentsVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "segments"
            active: root.enabled && root.playing && root.visualizerStyle === "segments"
            playing: root.playing
            thickness: root.segmentsThickness
            rounding: root.segmentsRounding
            columns: root.segmentsCount
            rows: root.segmentsRows
            peaks: root.segmentsPeaks
            mirror: root.segmentsMirror
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.segmentsOpacity
        }

        GlassSwellVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "glassSwell"
            active: root.enabled && root.playing && root.visualizerStyle === "glassSwell"
            playing: root.playing
            thickness: root.glassSwellThickness
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.glassSwellOpacity
        }

        GlassSolidVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "glassSolid"
            active: root.enabled && root.playing && root.visualizerStyle === "glassSolid"
            playing: root.playing
            thickness: root.glassSolidThickness
            rounding: root.glassSolidRounding
            columns: root.glassSolidCount
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.glassSolidOpacity
        }

        GlassSegmentsVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "glassSegments"
            active: root.enabled && root.playing && root.visualizerStyle === "glassSegments"
            playing: root.playing
            thickness: root.glassSegmentsThickness
            rounding: root.glassSegmentsRounding
            columns: root.glassSegmentsCount
            rows: root.glassSegmentsRows
            peaks: root.glassSegmentsPeaks
            mirror: root.glassSegmentsMirror
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.glassSegmentsOpacity
        }

        LedVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "led"
            active: root.enabled && root.playing && root.visualizerStyle === "led"
            playing: root.playing
            thickness: root.ledThickness
            rounding: root.ledRounding
            columns: root.ledCount
            rows: root.ledRows
            peaks: root.ledPeaks
            mirror: root.ledMirror
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.ledOpacity
        }

        SparklesVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "sparkles"
            active: root.enabled && root.playing && root.visualizerStyle === "sparkles"
            playing: root.playing
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.sparklesOpacity
        }

        AuroraVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "aurora"
            active: root.enabled && root.playing && root.visualizerStyle === "aurora"
            playing: root.playing
            thickness: root.auroraThickness
            ribbons: root.auroraRibbons
            speed: root.auroraSpeed
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.auroraOpacity
        }

        EmbersVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "embers"
            active: root.enabled && root.playing && root.visualizerStyle === "embers"
            playing: root.playing
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.embersOpacity
        }

        RainVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "rain"
            active: root.enabled && root.playing && root.visualizerStyle === "rain"
            playing: root.playing
            density: root.rainDensity
            speed: root.rainSpeed
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.rainOpacity
        }

        ScopeVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "scope"
            active: root.enabled && root.playing && root.visualizerStyle === "scope"
            playing: root.playing
            thickness: root.scopeThickness
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.scopeOpacity
        }

        LavaVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "lava"
            active: root.enabled && root.playing && root.visualizerStyle === "lava"
            playing: root.playing
            scale: root.lavaScale
            speed: root.lavaSpeed
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.lavaOpacity
        }

        RetrowaveVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "retrowave"
            active: root.enabled && root.playing && root.visualizerStyle === "retrowave"
            playing: root.playing
            speed: root.retrowaveSpeed
            gain: root.gain
            attack: root.attack
            release: root.release
            useCustomColor: root.useCustomColor
            customColor: root.customColor
            opacity: root.retrowaveOpacity
        }
        }
        }
    }
}

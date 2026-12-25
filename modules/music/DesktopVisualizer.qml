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
  "waves" (mareas), "swell" (oleaje), "solid" (núcleo), "led" (LED),
  "aurora" (aurora), "embers" (brasas) y "sparkles" (destellos).
*/
PanelWindow {
    id: root

    // La instancia la crea un Variants de shell.qml, una por monitor.
    required property var modelData
    screen: modelData
    // El Variants de shell.qml sólo lo crea mientras está activado.
    property bool enabled: false
    // "bars", "waves", "swell", "solid", "led", "aurora",
    // "embers" o "sparkles".
    property string visualizerStyle: "bars"
    // "bottom" (abajo, como siempre), "top" (arriba, espejado), "left" o
    // "right" (a los lados, girado 90°).
    property string visualizerPosition: "bottom"
    // "small" (15 %), "medium" (20 %) o "large" (25 %, el tamaño clásico).
    property string visualizerSize: "medium"
    // Los tres estilos clásicos los pinta Spectrum; los demás, su propio
    // componente. Spectrum se oculta en esos casos.
    readonly property bool spectrumStyle:
        root.visualizerStyle === "bars" || root.visualizerStyle === "waves"
        || root.visualizerStyle === "solid"
    readonly property bool vertical:
        root.visualizerPosition === "left" || root.visualizerPosition === "right"
    // Grosor de la franja, como fracción del alto de pantalla.
    readonly property real sizeFraction:
        root.visualizerSize === "small" ? 0.15
        : root.visualizerSize === "large" ? 0.25
        : 0.20
    readonly property int thickness: Math.max(80,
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
    visible: root.enabled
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
                ? SpectrumMath.SOURCE_BARS
                : SpectrumMath.BARS
            detailBars: root.visualizerStyle === "solid"
                ? 0
                : Math.max(32, Math.min(128,
                    Math.round(root.width / 18)))
            barInset: 0
            barSpacing: 4
            barRadius: 2
            opacity: root.visualizerStyle === "waves" ? 0.86
                : root.visualizerStyle === "solid" ? 1.0 : 0.58
        }

        // ── Estilos ambientales ─────────────────────────────────────
        // Cada uno gestiona su propio feed (LevelsSource) y sólo corre
        // mientras está seleccionado.
        SwellVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "swell"
            active: root.enabled && root.visualizerStyle === "swell"
            playing: root.playing
        }

        LedVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "led"
            active: root.enabled && root.visualizerStyle === "led"
            playing: root.playing
        }

        SparklesVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "sparkles"
            active: root.enabled && root.visualizerStyle === "sparkles"
            playing: root.playing
        }

        AuroraVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "aurora"
            active: root.enabled && root.visualizerStyle === "aurora"
            playing: root.playing
        }

        EmbersVisualizer {
            anchors.fill: parent
            visible: root.visualizerStyle === "embers"
            active: root.enabled && root.visualizerStyle === "embers"
            playing: root.playing
        }
        }
        }
    }
}

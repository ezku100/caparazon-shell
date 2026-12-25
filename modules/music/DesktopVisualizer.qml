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
  principal y, si está activado, también en los secundarios; cada una ocupa
  la franja inferior de su pantalla: un cuarto de su alto y todo el ancho.
  Las barras y la onda nacen
  del borde inferior y se dibujan a todo el ancho mientras hay sonido; en
  pausa o silencio no se muestran. La forma se elige en Diseño del menú
  secundario y se apaga desde el mismo selector. Estilos: "bars" (escamas),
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
    // Los tres estilos clásicos los pinta Spectrum; los demás, su propio
    // componente. Spectrum se oculta en esos casos.
    readonly property bool spectrumStyle:
        root.visualizerStyle === "bars" || root.visualizerStyle === "waves"
        || root.visualizerStyle === "solid"
    // Alto del visualizador como fracción de la pantalla: un cuarto.
    readonly property real heightFraction: 0.25

    readonly property list<MprisPlayer> players: Mpris.players
        && Mpris.players.values ? Mpris.players.values : []

    readonly property bool playing: {
        for (let i = 0; i < root.players.length; ++i) {
            if (root.players[i] && root.players[i].isPlaying)
                return true;
        }
        return false;
    }

    // Sólo la franja inferior: un cuarto del alto, a todo el ancho. Queda
    // anclada abajo para quedar detrás de la barra o el dock que estén
    // abajo, sin taparlos.
    visible: root.enabled
    anchors {
        left: true
        right: true
        bottom: true
    }
    implicitHeight: Math.round(
        (root.screen ? root.screen.height : 1080) * root.heightFraction)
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

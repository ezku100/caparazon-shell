import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath
import "LightningSpectrum.qml"

/*
  Visualizador de audio de fondo.

  Vive en la capa inferior de layer-shell (Bottom): por encima del wallpaper
  y por debajo de ventanas, barra y dock. Se crea una instancia en el monitor
  principal y, si está activado, también en los secundarios; cada una ocupa
  la franja inferior de su pantalla: un cuarto de su alto y todo el ancho.
  Las barras y la onda nacen del borde inferior y se dibujan a todo el ancho
  mientras hay sonido; en pausa o silencio no se muestran. La forma se elige
  en Configs de Caparazón Shell > Música y se apaga desde el mismo selector.
  Los estilos disponibles son: "bars" (escamas), "waves" (mareas), "solid"
  (núcleo) y "lightning" (rayos).
*/
PanelWindow {
    id: root

    // La instancia la crea un Variants de shell.qml, una por monitor.
    required property var modelData
    screen: modelData
    // El Variants de shell.qml sólo lo crea mientras está activado.
    property bool enabled: false
    // "bars", "waves", "solid" o "lightning".
    property string visualizerStyle: "bars"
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

    // Los niveles del espectro (0..1) que alimentan tanto a Spectrum como
    // a LightningSpectrum. Se comparten para no leer waves.json dos veces.
    property var spectrumLevels: []

    // Los bytes que publica el sampler (spectrumfeed.py).
    FileView {
        id: waves
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.cache/caparazon/waves.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: wavesAdapter
            property list<int> spec: []
        }
    }

    // A 30 fps, como publica el sampler: a 12 el espectro se veía a saltos y
    // no parecía seguir el ritmo.
    Timer {
        running: root.enabled && root.playing
        interval: 33
        repeat: true
        onTriggered: {
            root.spectrumLevels = SpectrumMath.nextLevels(
                wavesAdapter.spec, root.spectrumLevels, root.playing,
                root.visualizerStyle === "solid"
                    ? SpectrumMath.SOURCE_BARS
                    : SpectrumMath.BARS,
                SpectrumMath.ATTACK, SpectrumMath.RELEASE)
        }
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

        // LightningSpectrum va antes que Spectrum para que, en modo "rayos",
        // sólo se pinte él y no quede Spectrum dibujando detrás.
        LightningSpectrum {
            id: lightning

            anchors.fill: parent
            visible: root.visualizerStyle === "lightning"
            active: root.enabled && root.playing
            playing: root.playing
            values: root.visualizerStyle === "lightning"
                ? SpectrumMath.resampleLevels(root.spectrumLevels, 48)
                : []
            barCount: 48
            intensity: 0.7
            maxHeightRatio: 0.72
            colorLow: Theme.m3Primary
            colorMid: Theme.m3Primary
            colorHigh: Theme.m3Primary
        }

        Spectrum {
            id: spectrum

            anchors.fill: parent
            visible: root.visualizerStyle !== "lightning"
            active: root.enabled && root.playing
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
    }
}
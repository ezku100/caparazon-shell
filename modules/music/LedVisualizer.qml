import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  LED en GPU — ecualizador de segmentos retro, como un Hi-Fi de los 80.

  La CPU sólo actualiza los niveles suavizados y los picos (peak hold)
  de cada columna; el dibujo entero (filas configurables de 4, 8 o 12,
  huecos, redondeo, color por fila, picos opcionales y modo espejo) lo
  hace el shader por píxel. Los datos viajan en una textura 128×2
  (niveles y picos) compartida como formato con Segmentos.

  Mejoras comunes: sensibilidad/ganancia, ataque/caída, color propio o
  del tema y Timer pausado cuando el visualizador no se ve.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Grosor de cada columna (fracción del paso), redondeo de los
    // segmentos (0 = rectos, 1 = cápsula) y nº de columnas (8..128).
    property real thickness: 0.72
    property real rounding: 0.0
    property int columns: 56
    // Filas del ecualizador: 4, 8 o 12.
    property int rows: 8
    // Marcador de pico encima de la columna.
    property bool peaks: true
    // Espejo: mismas bandas a ambos lados del centro.
    property bool mirror: false

    // Mejoras comunes.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    readonly property int columnCount: Math.max(8, Math.min(128,
        Math.round(root.columns)))
    readonly property int rowCount: Math.max(4, Math.min(12,
        Math.round(root.rows)))

    VisualizerPalette {
        id: palette
        useCustom: root.useCustomColor
        customColor: root.customColor
    }

    LevelsSource {
        id: feed
        active: root.active
        playing: root.playing
        bars: 64
        gain: root.gain
        attack: root.attack
        release: root.release
    }

    // Pico por columna (peak hold con caída lenta) y nivel suavizado
    // por columna para que no salte a trompicones.
    property var peaksData: []
    property var smoothLevels: []
    property real lastTick: 0

    readonly property var texLevels: {
        const src = root.smoothLevels;
        const packed = new Array(128);
        for (let i = 0; i < 128; ++i)
            packed[i] = i < src.length ? root.clamp01(src[i]) : 0;
        return packed;
    }
    readonly property var texPeaks: {
        const src = root.peaksData;
        const packed = new Array(128);
        for (let i = 0; i < 128; ++i)
            packed[i] = i < src.length ? root.clamp01(src[i]) : 0;
        return packed;
    }

    function clamp01(v) {
        return Math.max(0, Math.min(1, v || 0));
    }

    onActiveChanged: {
        if (!root.active) {
            root.peaksData = [];
            root.smoothLevels = [];
        }
    }
    onColumnCountChanged: {
        root.peaksData = [];
        root.smoothLevels = [];
    }

    Connections {
        target: feed
        function onLevelsChanged() {
            // Sólo repinta mientras hay música: evita que un cambio de
            // niveles (aunque sea a cero) despierte al visualizador en
            // silencio y dispare un repintado de la escena.
            if (root.playing)
                root.tick();
        }
    }

    // Bucle propio a 24 fps: pausado si el visualizador no se ve o no hay
    // música reproducándose. Así no gasta CPU en silencio ni con la
    // reproducción en pausa (antes el timer corría sólo con active && visible).
    Timer {
        interval: 42
        repeat: true
        running: root.active && root.visible && root.playing
        onTriggered: root.tick()
    }

    function tick() {
        const now = Date.now() / 1000;
        const dt = root.lastTick > 0
            ? Math.min(0.1, Math.max(0.004, now - root.lastTick))
            : 0.033;
        root.lastTick = now;

        const columns = root.columnCount;
        const levels = SpectrumMath.resampleLevels(feed.levels, columns);
        const peaks = root.peaksData.length === columns
            ? root.peaksData.slice()
            : new Array(columns).fill(0);
        const smooth = root.smoothLevels.length === columns
            ? root.smoothLevels.slice()
            : new Array(columns).fill(0);
        for (let i = 0; i < columns; ++i) {
            const level = root.clamp01(levels[i]);
            smooth[i] += (level - smooth[i]) * 0.42;
            peaks[i] = Math.max(smooth[i], peaks[i] - dt * 0.42);
        }
        root.peaksData = peaks;
        root.smoothLevels = smooth;
    }

    // Textura de datos 128×2: fila 0 niveles, fila 1 picos. Componente
    // compartido con Segmentos y el resto de visualizadores GPU.
    LevelsTexture {
        id: dataTexture
        active: root.active
        levels: root.texLevels
        peaks: root.texPeaks
        rows: 2
    }

    ShaderEffect {
        anchors.fill: parent

        property var uData: dataTexture.texture
        property int uColumns: root.columnCount
        property real uThickness: root.thickness
        property real uRounding: root.rounding
        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property int uRows: root.rowCount
        property int uPeaks: root.peaks ? 1 : 0
        property int uMirror: root.mirror ? 1 : 0
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary

        vertexShader: "led.vert.qsb"
        fragmentShader: "led.frag.qsb"
    }
}

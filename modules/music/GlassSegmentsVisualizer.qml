import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Segmentos Cristal en GPU — el ecualizador troceado de Segmentos, con cada
  bloque tallado en vidrio.

  Conserva columnas, filas configurables (4, 8 o 12), grosor, redondeo,
  picos opcionales, modo espejo y la textura 128×2 de niveles y picos. El
  shader convierte cada bloque en una pieza independiente: cuerpo
  translúcido teñido por la columna, bisel iluminado desde arriba-izquierda,
  filo perla, cáustica interior, especular, dispersión sutil y grano
  estático, con el mismo lenguaje de luz del vidrio líquido de la shell.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Grosor de cada columna (fracción del paso), redondeo (0 = recto,
    // 1 = cápsula), número de columnas (8..128) y filas (4, 8 o 12).
    property real thickness: 0.70
    property real rounding: 1.0
    property int columns: 64
    property int rows: 8
    // Pico opcional y modo espejo/simétrico.
    property bool peaks: false
    property bool mirror: false

    // Mejoras comunes.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    readonly property int columnCount: Math.max(8,
        Math.min(128, Math.round(root.columns)))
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
        bars: root.columnCount
        gain: root.gain
        attack: root.attack
        release: root.release
    }

    // Picos (peak hold) sólo se calculan cuando el estilo los enciende.
    property var peakLevels: []
    property real lastPeakTick: 0

    function clamp01(v) {
        return Math.max(0, Math.min(1, v || 0));
    }

    onPeaksChanged: {
        root.peakLevels = [];
        root.lastPeakTick = 0;
    }
    onActiveChanged: {
        if (!root.active) {
            root.peakLevels = [];
            root.lastPeakTick = 0;
        }
    }
    onColumnCountChanged: {
        root.peakLevels = [];
        root.lastPeakTick = 0;
    }

    Timer {
        interval: 33
        repeat: true
        running: root.active && root.visible && root.peaks
        onTriggered: root.tickPeaks()
    }

    Connections {
        target: feed
        function onLevelsChanged() {
            if (root.peaks)
                root.tickPeaks();
        }
    }

    function tickPeaks() {
        const now = Date.now() / 1000;
        const dt = root.lastPeakTick > 0
            ? Math.min(0.1, Math.max(0.004, now - root.lastPeakTick))
            : 0.033;
        root.lastPeakTick = now;
        const columns = root.columnCount;
        const lv = feed.levels;
        const peaks = root.peakLevels.length === columns
            ? root.peakLevels.slice()
            : new Array(columns).fill(0);
        for (let i = 0; i < columns; ++i) {
            const level = i < lv.length ? root.clamp01(lv[i]) : 0;
            peaks[i] = Math.max(level, peaks[i] - dt * 0.42);
        }
        root.peakLevels = peaks;
    }

    readonly property var texLevels: {
        const packed = new Array(128);
        const lv = feed.levels;
        for (let i = 0; i < 128; ++i)
            packed[i] = i < lv.length ? root.clamp01(lv[i]) : 0;
        return packed;
    }
    readonly property var texPeaks: {
        const packed = new Array(128);
        const pk = root.peakLevels;
        for (let i = 0; i < 128; ++i)
            packed[i] = i < pk.length ? root.clamp01(pk[i]) : 0;
        return packed;
    }

    LevelsTexture {
        id: dataTexture
        active: root.active
        levels: root.texLevels
        peaks: root.texPeaks
        rows: root.peaks ? 2 : 1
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
        property color uSecondary: palette.secondary
        property color uTertiary: palette.tertiary
        property color uSurface: palette.surface

        vertexShader: "glasssegments.vert.qsb"
        fragmentShader: "glasssegments.frag.qsb"
    }
}

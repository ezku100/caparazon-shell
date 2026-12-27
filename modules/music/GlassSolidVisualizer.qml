import QtQuick
import "../../theme"

/*
  Núcleo Cristal en GPU — las barras sólidas de Núcleo, pero talladas en
  vidrio.

  La CPU sólo pasa los niveles suavizados por LevelsSource en una textura
  minúscula de 128×1; el shader dibuja por píxel cada pieza de cristal:
  cuerpo translúcido teñido con la paleta, bisel inclinado con luz desde
  arriba-izquierda, filo perla, banda cáustica interior, sombra de oclusión,
  eco de refracción, dispersión sutil y grano estático. Conserva cantidad,
  grosor y redondeo de Núcleo, más las mejoras comunes de ganancia,
  envolventes y color propio, y el Timer pausado cuando no se ve.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Grosor de cada barra (fracción del paso), redondeo (0 = recto,
    // 1 = cápsula) y número de columnas (8..128).
    property real thickness: 0.70
    property real rounding: 1.0
    property int columns: 128

    // Mejoras comunes.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    readonly property int columnCount: Math.max(8,
        Math.min(128, Math.round(root.columns)))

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

    function clamp01(v) {
        return Math.max(0, Math.min(1, v || 0));
    }

    readonly property var texLevels: {
        const packed = new Array(128);
        const lv = feed.levels;
        for (let i = 0; i < 128; ++i)
            packed[i] = i < lv.length ? root.clamp01(lv[i]) : 0;
        return packed;
    }

    LevelsTexture {
        id: dataTexture
        active: root.active
        levels: root.texLevels
        rows: 1
    }

    ShaderEffect {
        anchors.fill: parent

        property var uData: dataTexture.texture
        property int uColumns: root.columnCount
        property real uThickness: root.thickness
        property real uRounding: root.rounding
        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property color uPrimary: palette.primary
        property color uSecondary: palette.secondary
        property color uTertiary: palette.tertiary
        property color uSurface: palette.surface

        vertexShader: "glasssolid.vert.qsb"
        fragmentShader: "glasssolid.frag.qsb"
    }
}

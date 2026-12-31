import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Miniatura de un estilo de Apariencia para la rejilla de Colores.

  Cada tarjeta enseña SU estilo con el efecto real: el mismo
  ShaderEffect que viste a GlassCard (puntos de cómic, escalones
  pixel, scanlines CRT, estrellas de nebulosa, nieve, tejido,
  acuarela y cristal líquido) pintado con los colores de la propia
  paleta del estilo, no con los de la paleta activa. Los colores se
  inyectan asignando las propiedades del efecto en la instancia, así
  que los componentes vivos no cambian. Las cinco paletas sin shader
  (Material, OLED, Perla, Ghost, Mamba Negra) enseñan bloques de sus
  colores: fondo, contenedor y los tres acentos.
*/
Item {
    id: root

    // Clave del estilo (styleRows) y el adaptador de su paleta
    // (ShellConfigPanel.previewFor).
    property string styleKey: ""
    property var palette: null

    readonly property color container: root.palette
        ? root.palette.surfaceContainer : "#211f26"
    readonly property color surface: root.palette
        ? root.palette.surface : "#141218"
    readonly property color primary: root.palette
        ? root.palette.primary : "#d0bcff"
    readonly property color secondary: root.palette
        ? root.palette.secondary : "#ccc2dc"
    readonly property color tertiary: root.palette
        ? root.palette.tertiary : "#efb8c8"
    readonly property color outline: root.palette
        ? root.palette.outline : "#938f99"

    readonly property bool isPixel: root.styleKey === "pixel"
        || root.styleKey === "pixel-mamba"
    readonly property bool isComic: root.styleKey === "comic"
        || root.styleKey === "tinta-mamba"
    readonly property bool isNebula: root.styleKey === "nebula"
        || root.styleKey === "nebula-mamba"
    readonly property bool isNevada: root.styleKey === "nevada"
        || root.styleKey === "nevada-mamba"
    readonly property bool isAcuarela: root.styleKey === "acuarela"
        || root.styleKey === "acuarela-mamba"
    readonly property bool isTela: root.styleKey === "tela"
        || root.styleKey === "tela-mamba"
    readonly property bool isAnime: root.styleKey === "cristal-anime"
        || root.styleKey === "mamba-anime"
    readonly property bool isLiquid: root.styleKey === "liquid-glass"
        || root.styleKey === "vidrio-mamba" || root.isAnime
        || root.styleKey === "neon"
    readonly property bool hasShader: root.isComic || root.isPixel
        || root.styleKey === "crt" || root.isNebula
        || root.isNevada || root.isAcuarela || root.isTela
        || root.isLiquid

    // Silueta: máscara alfa que el shader de la familia viste. Sin
    // shader (o en modo juego) queda el color plano de la paleta.
    Rectangle {
        id: silhouette

        anchors.fill: parent
        radius: root.isPixel ? 3 : 8
        color: root.container
        layer.enabled: root.hasShader && !GameMode.active
        layer.effect: root.isComic ? root.comicEffect
            : (root.isPixel ? root.pixelEffect
                : (root.styleKey === "crt" ? root.crtEffect
                    : (root.isNebula ? root.nebulaEffect
                        : (root.isNevada ? root.nevadaEffect
                            : (root.isAcuarela ? root.acuarelaEffect
                                : (root.isTela ? root.telaEffect
                                    : root.liquidEffect))))))
    }

    // Parámetros a escala de miniatura: trazos y tramas más finos que
    // en la superficie viva, que visten piezas grandes.
    property Component comicEffect: Component {
        ComicSurface {
            uW: silhouette.width
            uH: silhouette.height
            fill: root.container
            uPrimary: root.primary
            dotSize: 3
            dotAmount: 0.7
            outline: 2
            shine: 0.25
            tint: 0.12
        }
    }

    property Component pixelEffect: Component {
        PixelSurface {
            uW: silhouette.width
            uH: silhouette.height
            fill: root.container
            uPrimary: root.primary
            pixelSize: 2.5
            dither: 0.7
            outline: 2
            tint: 0.1
        }
    }

    property Component crtEffect: Component {
        CrtSurface {
            uW: silhouette.width
            uH: silhouette.height
            uPrimary: root.primary
            ink: root.primary
            uLight: Qt.darker(root.primary, 4.2)
            scan: 0.8
            grille: 0.6
            glow: 0.7
            tint: 0.3
        }
    }

    property Component nebulaEffect: Component {
        NebulaSurface {
            uW: silhouette.width
            uH: silhouette.height
            fill: root.surface
            uPrimary: root.primary
            uGlow: root.secondary
            gas: 0.8
            stars: 0.85
            tint: 0.15
        }
    }

    property Component nevadaEffect: Component {
        NevadaSurface {
            uW: silhouette.width
            uH: silhouette.height
            fill: root.surface
            uPrimary: root.primary
            snow: 0.85
            tint: 0.15
            // Miniatura estática: la nieve no debe repintar el
            // shader 25 veces por segundo con la pestaña abierta.
            animate: false
        }
    }

    property Component acuarelaEffect: Component {
        AcuarelaSurface {
            uW: silhouette.width
            uH: silhouette.height
            fill: root.surface
            uPrimary: root.primary
            uTertiary: root.tertiary
            wash: 0.75
            grain: 0.4
            tint: 0.15
        }
    }

    property Component telaEffect: Component {
        TelaSurface {
            uW: silhouette.width
            uH: silhouette.height
            fill: root.surface
            uPrimary: root.primary
            weave: 0.65
            quilt: 0.55
            stitch: 0.3
            tint: 0.12
        }
    }

    property Component liquidEffect: Component {
        LiquidGlass {
            uW: silhouette.width
            uH: silhouette.height
            uSurface: root.surface
            uPrimary: root.primary
            uSecondary: root.secondary
            uTertiary: root.tertiary
            uAnime: root.isAnime ? 1.0 : 0.0
            uNeon: root.styleKey === "neon" ? 1.0 : 0.0
            glassAlpha: 0.72
            bevel: 3
            rim: root.isAnime ? 0.55 : 0.34
            gloss: root.isAnime ? 1.5 : 1.0
            corner: root.isAnime ? 1.0 : 0.6
            grain: root.isAnime ? 0.0 : 0.028
            veil: 0.85
            borderStrength: 0.0
        }
    }

    // Neón: filo luminoso del acento sobre el cristal. Hermano de la
    // silueta (fuera del layer) para que el shader no se lo coma.
    Rectangle {
        visible: root.styleKey === "neon"
        anchors.fill: parent
        radius: 8
        color: "transparent"
        border.width: 2
        border.color: root.primary
    }

    // Paletas sin shader: bloques de sus colores — fondo con filo,
    // contenedor y los tres acentos.
    Column {
        visible: !root.hasShader
        anchors.centerIn: parent
        width: parent.width - 16
        spacing: 6

        Rectangle {
            width: parent.width
            height: 14
            radius: 7
            color: root.surface
            border.width: 1
            border.color: root.outline
        }

        Rectangle {
            width: parent.width * 0.72
            height: 14
            radius: 7
            color: root.palette
                ? root.palette.surfaceContainerHigh : "#2b2930"
        }

        Row {
            spacing: 5

            Repeater {
                model: [root.primary, root.secondary, root.tertiary]

                delegate: Rectangle {
                    required property var modelData

                    width: 11
                    height: 11
                    radius: 5.5
                    color: modelData
                }
            }
        }
    }
}

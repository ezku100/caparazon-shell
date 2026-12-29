import QtQuick
import "../theme"

/*
  Cristal líquido para barra, dock, menú y submenú.

  Se usa como `layer.effect` de la silueta que se quiera vestir: la forma
  original (Shape o Rectangle) hace de máscara alfa y este ShaderEffect
  sustituye su relleno por una superficie de vidrio: velo translúcido,
  bisel iluminado con luz arriba a la izquierda, sombra interior en el lado
  opuesto, filo fino, dispersión de color y un reflejo que cruza la pieza.
  Los colores salen de la paleta activa, así que el estilo Liquid Glass
  sigue el wallpaper igual que el resto de estilos.

  No hay blur real del escritorio (Wayland no expone los píxeles de detrás)
  ni ruido grande animado que lea como neblina: es toda luz sobre
  transparencia, con un grano fino como única textura.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    // Controlado por quien lo instancia.
    property bool active: true
    property real speed: 1.0
    // Opacidad del velo de vidrio (el filo y los brillos suman un poco).
    property real glassAlpha: 0.62
    // Ancho del chaflán (bisel) en px.
    property real bevel: 6
    // Brillo de los bordes (0..1).
    property real rim: Theme.animeGlass ? 0.55 : 0.34
    // Opacidad del velo del cuerpo: 0 deja el interior transparente y el
    // cristal es sólo luz de borde. 0.80 mantiene el texto legible incluso
    // sobre fondos claros.
    property real veil: 0.80
    // Brillo suave de la parte de arriba (0..1).
    property real gloss: Theme.animeGlass ? 1.5 : 1.0
    // Intensidad del reflejo que cruza la pieza: 0 deja el shader estático.
    // Estático a propósito: el reflejo animado encendía un Timer de 40 ms en
    // cada superficie (barra, dock, menús y cada GlassCard) que repintaba el
    // shader continuamente, y con varios monitores el consumo de CPU y RAM se
    // disparaba. El resto del look anime (cel-shading, filos, destellos,
    // luces blancas) no depende del tiempo y se conserva intacto.
    // Para reactivar el shimmer animado, devuelve el valor condicional:
    //     property real shimmer: Theme.animeGlass ? 0.35 : 0
    property real shimmer: 0
    // Volumen 3D: inclinación del chaflán (normal), oclusión ambiental
    // interior, luz acumulada (cáustica falsa), relleno frío, grosor
    // direccional y brillo en esquinas. Todos se pueden afinar aquí.
    property real slope: 0.7
    property real ao: 0.55
    property real caustic: 0.4
    property real fill: 0.25
    property real thickness: 0.35
    property real corner: Theme.animeGlass ? 1.0 : 0.6
    // Tinte de énfasis del vidrio (0 = neutro, 1 = color de acento pleno).
    property real tint: 0.18
    // Amplitud del grano fino del vidrio.
    property real grain: Theme.animeGlass ? 0.0 : 0.028
    // Pieza activa: velo de acento claro (para texto/icono onPrimary).
    property real accentFill: 0.0
    property real borderStrength: ShellLayout.shellAccentBorder ? 1.0 : 0.0

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property real uTime: 0
    property real uBorder: borderStrength
    property real uAlpha: glassAlpha
    property color uSurface: Theme.m3Surface
    property color uPrimary: Theme.m3Primary
    property color uSecondary: Theme.m3Secondary
    property color uTertiary: Theme.m3Tertiary
    property real uBevel: bevel
    property real uRim: rim
    property real uGloss: gloss
    property real uShimmer: shimmer
    property real uVeil: veil
    property real uThickness: thickness
    property real uSlope: slope
    property real uAo: ao
    property real uCaustic: caustic
    property real uFill: fill
    property real uCorner: corner
    property real uTint: tint
    property real uGrain: grain
    property real uAccentFill: accentFill
    property real uAnime: Theme.animeGlass ? 1.0 : 0.0
    property real uNeon: Theme.neonGlass ? 1.0 : 0.0
    property real uTime: 0
    NumberAnimation on uTime {
        from: 0; to: 600; duration: 600000
        loops: Animation.Infinite
        running: Theme.neonGlass && !GameMode.active
    }

    vertexShader: Qt.resolvedUrl("liquidglass.vert.qsb")
    fragmentShader: Qt.resolvedUrl("liquidglass.frag.qsb")

    Timer {
        interval: 40
        repeat: true
        // Sólo corre si hay reflejo animado (shimmer > 0); con el shader
        // estático no hay reloj ni repintado.
        running: root.active && Theme.liquidGlass && shimmer > 0
        onTriggered: root.uTime += 0.04 * root.speed
    }
}

import QtQuick
import "../theme"

/*
  Superficie estilo cómic para barra, dock, menú, submenú y tarjetas,
  a partir del shader de Ezku (comic.zip).

  Como LiquidGlass, se usa como `layer.effect` de la silueta que se
  quiera vestir: la forma original hace de máscara alfa y este shader
  pinta contorno de tinta tembloroso, relleno plano teñido con el
  acento de la paleta, trama de puntos Ben-Day y rayas de brillo. Así
  el estilo se acopla a Caparazón, Cápsula y Retro sin romper sus
  contornos. La sombra dura la pone la superficie exterior.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    property color fill: Theme.surface
    property color ink: "#0a0710"
    property real outline: 3
    property real dotSize: 5.5
    property real dotAmount: 0.9
    property real shine: 0.35
    property real wobble: 0.35
    property real tint: 0.15

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: Qt.darker(root.fill, 2.3)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property real uOutline: root.outline
    property real uDotSize: root.dotSize
    property real uDotAmount: root.dotAmount
    property real uShine: root.shine
    property real uWobble: root.wobble
    property real uTint: root.tint

    vertexShader: Qt.resolvedUrl("comic.vert.qsb")
    fragmentShader: Qt.resolvedUrl("comic.frag.qsb")
}

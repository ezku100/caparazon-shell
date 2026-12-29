import QtQuick
import "../theme"

/*
  Superficie Pixel 8 Bits para barra, dock, menú, submenú y tarjetas,
  a partir del shader de Ezku (multiplesestilos.zip) recompilado como
  máscara: el original era un panel suelto con margen y esquinas
  propias, y rompía las formas de la shell. Como ComicSurface se usa
  como `layer.effect` de la silueta: contorno escalonado, bisel de un
  pixel, relleno posterizado y tramado, acoplado a Caparazón, Cápsula
  y Retro sin romper sus contornos. La sombra dura la pone la
  superficie exterior, igual que en Comic. Estático, sin animacion.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    property color fill: Theme.surface
    property color ink: "#0a0710"
    property real outline: 3
    property real pixelSize: 4
    property real dither: 0.85
    property real bevel: 2
    property real tint: 0.12

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: Qt.darker(root.fill, 1.9)
    property color uLight: Qt.lighter(root.fill, 1.55)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property real uOutline: root.outline
    property real uPixel: root.pixelSize
    property real uDither: root.dither
    property real uBevel: root.bevel
    property real uTint: root.tint

    vertexShader: Qt.resolvedUrl("pixel.vert.qsb")
    fragmentShader: Qt.resolvedUrl("pixel.frag.qsb")
}

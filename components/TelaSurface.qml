import QtQuick
import "../theme"

/*
  Superficie Tela para barra, dock, menú, submenú y tarjetas, a
  partir del shader de Ezku (masestilos.zip) recompilado como
  máscara: el original era un panel suelto con margen y esquinas
  propias, y rompía las formas de la shell. Como ComicSurface,
  PixelSurface y AcuarelaSurface se usa como `layer.effect` de la
  silueta: tela teñida con el acento, tejido de urdimbre y trama,
  acolchado suave y costura punteada de hilo crema, acoplado a
  Caparazón, Cápsula y Retro. La sombra dura la pone la superficie
  exterior. Estático, sin animación.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    property color fill: Theme.surface
    property color ink: "#140f0a"
    property color thread: "#f3e5c3"
    property real outline: 2.5
    property real weave: 0.8
    property real quilt: 0.7
    property real tint: 0.18
    property real stitch: 1.0

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: Qt.darker(root.fill, 1.7)
    property color uLight: Qt.lighter(root.fill, 1.5)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property color uThread: root.thread
    property real uOutline: root.outline
    property real uWeave: root.weave
    property real uQuilt: root.quilt
    property real uTint: root.tint
    property real uStitch: root.stitch

    vertexShader: Qt.resolvedUrl("tela.vert.qsb")
    fragmentShader: Qt.resolvedUrl("tela.frag.qsb")
}

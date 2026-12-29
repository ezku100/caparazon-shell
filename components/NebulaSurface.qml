import QtQuick
import "../theme"

/*
  Superficie Nebulosa para barra, dock, menú, submenú y tarjetas, a
  partir del shader de Ezku (masestilos.zip) recompilado como
  máscara: el original era un panel suelto animado con margen y
  esquinas propias, y rompía las formas de la shell. Como
  ComicSurface, PixelSurface, AcuarelaSurface y TelaSurface se usa
  como `layer.effect` de la silueta: gas con el acento y el
  secundario de la paleta, polvo oscuro y estrellas, acoplado a
  Caparazón, Cápsula y Retro. La sombra dura la pone la superficie
  exterior. Estático, sin animación, para no repintar toda la shell.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    property color fill: Theme.surface
    property color ink: "#0a0812"
    property real outline: 2.5
    property real gas: 0.9
    property real stars: 0.9
    property real tint: 0.18

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: Qt.darker(root.fill, 1.7)
    property color uLight: Qt.lighter(root.fill, 1.5)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property color uGlow: Theme.m3Secondary
    property real uOutline: root.outline
    property real uGas: root.gas
    property real uStars: root.stars
    property real uTint: root.tint

    vertexShader: Qt.resolvedUrl("nebula.vert.qsb")
    fragmentShader: Qt.resolvedUrl("nebula.frag.qsb")
}

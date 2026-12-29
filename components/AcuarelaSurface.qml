import QtQuick
import "../theme"

/*
  Superficie Tinta Acuarela para barra, dock, menú, submenú y
  tarjetas, a partir del shader de Ezku (multiplesestilos.zip)
  recompilado como máscara: el original era un panel suelto con
  margen y esquinas propias, y rompía las formas de la shell. Como
  ComicSurface y PixelSurface se usa como `layer.effect` de la
  silueta: lavado con manchas, pigmento acumulado en el borde,
  sangrado del terciario, grano de papel y tinta irregular, acoplado
  a Caparazón, Cápsula y Retro. La sombra dura la pone la superficie
  exterior. Estático, sin animación.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    property color fill: Theme.surface
    property color ink: "#0a0710"
    property real outline: 2.5
    property real wash: 0.85
    property real grain: 0.5
    property real tint: 0.18

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: Qt.darker(root.fill, 1.8)
    property color uLight: Qt.lighter(root.fill, 1.45)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property color uTertiary: Theme.m3Tertiary
    property real uOutline: root.outline
    property real uWash: root.wash
    property real uGrain: root.grain
    property real uTint: root.tint

    vertexShader: Qt.resolvedUrl("acuarela.vert.qsb")
    fragmentShader: Qt.resolvedUrl("acuarela.frag.qsb")
}

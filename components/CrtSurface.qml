import QtQuick
import "../theme"

/*
  Superficie Terminal CRT para barra, dock, menú, submenú y tarjetas,
  a partir del shader de Ezku (multiplesestilos.zip) recompilado como
  máscara: el original era un panel suelto con margen y esquinas
  propias, y rompía las formas de la shell. Como ComicSurface,
  PixelSurface y AcuarelaSurface se usa como `layer.effect` de la
  silueta: fondo oscuro de fósforo con el énfasis, scanlines,
  rejilla RGB, viñeta de tubo y borde encendido, acoplado a
  Caparazón, Cápsula y Retro. La sombra dura la pone la superficie
  exterior. Estático, sin parpadeo ni barrido.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    // Fondo negro de terminal; el color lo pone el fósforo.
    property color fill: "#000000"
    // El borde es fósforo encendido: sigue el énfasis de la paleta.
    property color ink: Theme.m3Primary
    property real outline: 2
    property real scan: 0.85
    property real grille: 0.7
    property real glow: 0.85
    property real tint: 0.35

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: "#000000"
    property color uLight: Qt.darker(Theme.m3Primary, 4.2)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property color uTertiary: Theme.m3Tertiary
    property real uOutline: root.outline
    property real uScan: root.scan
    property real uGrille: root.grille
    property real uGlow: root.glow
    property real uTint: root.tint

    vertexShader: Qt.resolvedUrl("crt.vert.qsb")
    fragmentShader: Qt.resolvedUrl("crt.frag.qsb")
}

import QtQuick
import "../theme"

/*
  Superficie Nevada para barra, dock, menú, submenú y tarjetas, a
  partir del shader de Ezku (snow.zip) recompilado como máscara: el
  panel suelto original rompía las formas de la shell. Como las
  demás superficies con shader se usa como `layer.effect` de la
  silueta: velo de invierno teñido con el acento, copos cayendo en
  tres capas, nieve acumulada arriba, escarcha y carámbanos,
  acoplado a Caparazón, Cápsula y Retro. Es el estilo animado: el
  reloj corre solo con la superficie visible y se pausa en Modo
  Gaming. La sombra dura la pone la superficie exterior.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    property color fill: Theme.surface
    property color ink: "#dfeaf5"
    property real outline: 2.5
    property real snow: 0.95
        property real tint: 0.18
    // Congela la nieve: las miniaturas estáticas (StylePreview) la
    // apagan para no repintar el shader 25 veces por segundo.
    property bool animate: true

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property color uFill: root.fill
    property color uShade: Qt.darker(root.fill, 1.7)
    property color uLight: Qt.lighter(root.fill, 1.5)
    property color uInk: root.ink
    property color uPrimary: Theme.m3Primary
    property color uSnow: "#f4f8ff"
    property real uOutline: root.outline
    property real uSnowAmt: root.snow
    property real uTime: 0
    property real uTint: root.tint

    vertexShader: Qt.resolvedUrl("nevada.vert.qsb")
    fragmentShader: Qt.resolvedUrl("nevada.frag.qsb")

    Timer {
        interval: 40
        repeat: true
        // Animado solo a la vista, fuera de Modo Gaming y con
        // animate encendido (las miniaturas lo apagan).
        running: root.animate && root.visible && !GameMode.active
        onTriggered: root.uTime += 0.04
    }
}

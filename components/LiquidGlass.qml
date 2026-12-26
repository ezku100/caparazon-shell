import QtQuick
import "../theme"

/*
  Cristal líquido para barra, dock, menú y submenú.

  Se usa como `layer.effect` de la silueta que se quiera vestir: la forma
  original (Shape o Rectangle) hace de máscara alfa y este ShaderEffect
  sustituye su relleno por vidrio translúcido con brillos, cáusticas suaves
  y filo interior. Los colores salen de la paleta activa, así que el estilo
  Liquid Glass sigue el wallpaper igual que el resto de estilos.

  No hay blur real del escritorio (Wayland no expone los píxeles de detrás):
  el efecto se construye con tinte, luz y ruido animado a 25 fps.
*/
ShaderEffect {
    id: root

    // Textura de la silueta; Qt la conecta al layer que usa este efecto.
    property var source

    // Controlado por quien lo instancia.
    property bool active: true
    property real speed: 1.0
    // Opacidad del cuerpo de vidrio (el filo y las cáusticas suman un poco).
    property real glassAlpha: 0.62
    property real borderStrength: ShellLayout.shellAccentBorder ? 1.0 : 0.0

    property real uW: Math.max(1, width)
    property real uH: Math.max(1, height)
    property real uTime: 0
    property real uBorder: borderStrength
    property real uAlpha: glassAlpha
    property color uSurface: Theme.m3SurfaceContainerHigh
    property color uPrimary: Theme.m3Primary
    property color uSecondary: Theme.m3Secondary
    property color uTertiary: Theme.m3Tertiary

    vertexShader: Qt.resolvedUrl("liquidglass.vert.qsb")
    fragmentShader: Qt.resolvedUrl("liquidglass.frag.qsb")

    Timer {
        interval: 40
        repeat: true
        running: root.active && Theme.liquidGlass
        onTriggered: root.uTime += 0.04 * root.speed
    }
}

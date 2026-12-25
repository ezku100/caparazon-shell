import QtQuick
import "../../theme"

/*
  Tinte de los iconos del dock por proyección a la paleta activa.

  Adaptado de AmBXST (https://github.com/Axenide/Ambxst, AGPL-3.0,
  compatible con la GPL-3.0 de Caparazón Shell):
  modules/components/TintedWallpaper.qml y
  modules/widgets/dashboard/wallpapers/palette.vert/.frag. La paleta se
  dibuja en una textura 1×N con un Item oculto y una Row de Rectangles, y el
  fragment shader proyecta cada píxel del icono a la misma lista optimizada
  de colores que AmBXST usa para teñir sus fondos de pantalla, conservando
  el alfa. Después mezcla el resultado con el icono original según
  `intensity` para que el slider del dock module el tinte sin volverlo una
  silueta plana.
*/
Item {
    id: root

    // Image del icono que se va a teñir.
    property Item sourceItem: null
    // Con false no se instancia el ShaderEffect y el icono original queda
    // visible e intacto (interruptor «Recolorear iconos»).
    property bool active: true
    // Fuerza de la mezcla con el original: 0.2..1.0.
    property real intensity: 1.0
    // Nitidez de la proyección (20 es el punto dulce de AmBXST: conserva la
    // identidad del icono y suaviza los degradados).
    property real sharpness: 20.0

    // Misma lista optimizada de Ambxst (`optimizedPalette` de
    // TintedWallpaper.qml), resuelta desde los tokens de Theme para no fijar
    // colores hexadecimales y seguir la paleta activa.
    property var palette: [
        Theme.m3Background, Theme.m3OverBackground, Theme.m3Shadow,
        Theme.m3Surface, Theme.m3SurfaceBright, Theme.m3SurfaceDim,
        Theme.m3SurfaceContainer, Theme.m3SurfaceContainerHigh,
        Theme.m3SurfaceContainerHighest, Theme.m3SurfaceContainerLow,
        Theme.m3SurfaceContainerLowest, Theme.m3Primary, Theme.m3Secondary,
        Theme.m3Tertiary, Theme.m3Red, Theme.m3LightRed, Theme.m3Green,
        Theme.m3LightGreen, Theme.m3Blue, Theme.m3LightBlue, Theme.m3Yellow,
        Theme.m3LightYellow, Theme.m3Cyan, Theme.m3LightCyan,
        Theme.m3Magenta, Theme.m3LightMagenta
    ]

    readonly property int paletteSize: root.palette ? root.palette.length : 0
    readonly property real boundedIntensity: {
        const value = Number(root.intensity);
        if (!isFinite(value))
            return 1.0;
        return Math.max(0.2, Math.min(1.0, value));
    }
    readonly property real boundedSharpness: {
        const value = Number(root.sharpness);
        if (!isFinite(value) || value <= 0)
            return 20.0;
        return Math.min(64.0, value);
    }
    readonly property bool drawing: root.active && root.visible && root.sourceItem !== null && root.paletteSize > 0

    Behavior on intensity {
        NumberAnimation {
            duration: Theme.durFast
            easing.type: Easing.OutQuart
        }
    }

    // Textura 1×N con la paleta: mismo patrón que Tinted.qml de AmBXST.
    Item {
        id: paletteSourceItem
        visible: true
        width: Math.max(1, root.paletteSize)
        height: 1
        opacity: 0

        Row {
            anchors.fill: parent

            Repeater {
                model: root.palette

                delegate: Rectangle {
                    required property color modelData

                    width: 1
                    height: 1
                    color: modelData
                }
            }
        }
    }

    ShaderEffectSource {
        id: paletteTextureSource
        sourceItem: paletteSourceItem
        hideSource: true
        visible: false
        smooth: false
        recursive: false
        // La textura es 1×N (un puñado de píxeles): live la mantiene al día
        // cuando cambia la paleta o el perfil visual sin coste apreciable.
        live: true
    }

    Component {
        id: shaderComponent

        Item {
            anchors.fill: parent

            ShaderEffectSource {
                id: iconTextureSource
                sourceItem: root.sourceItem
                hideSource: true
                recursive: false
                smooth: true
                // El icono es estático: se actualiza a mano cuando cambia su
                // fuente o el estado de carga, sin re-renderizar cada cuadro.
                live: false
            }

            Connections {
                target: root.sourceItem

                function onSourceChanged() {
                    iconTextureSource.scheduleUpdate();
                }

                function onStatusChanged() {
                    iconTextureSource.scheduleUpdate();
                }
            }

            Connections {
                target: root

                function onSourceItemChanged() {
                    iconTextureSource.scheduleUpdate();
                }

                function onVisibleChanged() {
                    if (root.visible)
                        iconTextureSource.scheduleUpdate();
                }
            }

            Component.onCompleted: iconTextureSource.scheduleUpdate()

            ShaderEffect {
                anchors.fill: parent
                property var source: iconTextureSource
                property var paletteTexture: paletteTextureSource
                property real paletteSize: root.paletteSize
                property real intensity: root.boundedIntensity
                property real sharpness: root.boundedSharpness

                vertexShader: Qt.resolvedUrl("shaders/docktint.vert.qsb")
                fragmentShader: Qt.resolvedUrl("shaders/docktint.frag.qsb")
            }
        }
    }

    Loader {
        id: shaderLoader
        anchors.fill: parent
        active: root.drawing
        sourceComponent: shaderComponent
    }
}

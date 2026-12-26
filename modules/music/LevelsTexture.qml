import QtQuick

/*
  Textura de datos diminuta para los visualizadores GPU.

  Cada celda es un píxel de 1×1: la fila 0 lleva los niveles suavizados y la
  fila 1, si `rows` es 2, los picos (peak hold). Se expone como
  ShaderEffectSource para que el shader la muestree con `texture()` y no
  haga falta un array uniforme (Quickshell 0.3.2 no lo admite desde QML).
*/
Item {
    id: root

    property bool active: false
    property var levels: []
    property var peaks: []
    property int rows: 1

    visible: false

    readonly property alias texture: dataTexture

    Item {
        id: dataItem
        width: 128
        height: Math.max(1, root.rows)

        Repeater {
            model: root.active ? 128 : 0
            Item {
                x: index
                width: 1
                height: Math.max(1, root.rows)
                Rectangle {
                    width: 1
                    height: 1
                    y: 0
                    color: {
                        const v = index < root.levels.length
                            ? Number(root.levels[index]) || 0 : 0;
                        const c = Math.max(0, Math.min(1, v));
                        return Qt.rgba(c, c, c, 1);
                    }
                }
                Rectangle {
                    visible: root.rows > 1
                    width: 1
                    height: 1
                    y: 1
                    color: {
                        const v = index < root.peaks.length
                            ? Number(root.peaks[index]) || 0 : 0;
                        const c = Math.max(0, Math.min(1, v));
                        return Qt.rgba(c, c, c, 1);
                    }
                }
            }
        }
    }

    ShaderEffectSource {
        id: dataTexture
        sourceItem: dataItem
        hideSource: true
        live: root.active
        recursive: true
        textureSize: Qt.size(128, Math.max(1, root.rows))
        smooth: false
    }
}

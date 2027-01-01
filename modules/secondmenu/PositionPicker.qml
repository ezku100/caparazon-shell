pragma ComponentBehavior: Bound

import QtQuick
import "../../theme"
import "../../components"

/*
  Selector compacto de borde para barra y dock.

  Cada opción es una ficha de cristal con su flecha y el nombre del borde
  (arriba, abajo, izquierda o derecha): la dirección real del ajuste queda
  clara sin ocupar más alto que una fila de controles.
*/

Rectangle {
    id: root

    required property var options
    required property string value

    signal picked(string key)

    implicitHeight: 36
    height: implicitHeight
    color: "transparent"

    function symbolFor(key) {
        if (key === "top")
            return "↑";
        if (key === "bottom")
            return "↓";
        if (key === "left")
            return "←";
        if (key === "right")
            return "→";
        return "•";
    }

    Row {
        anchors.fill: parent
        spacing: 5

        Repeater {
            model: root.options

            delegate: Rectangle {
                id: positionButton

                required property var modelData

                // Una opción puede venir inhabilitada (disabled: true): se
                // ve apagada y no responde al clic. El índice del modelo
                // respeta el estado del Modo Marea.
                readonly property bool optionDisabled: modelData.disabled === true
                readonly property bool current: modelData.key === root.value

                width: (root.width - (root.options.length - 1) * 5)
                    / root.options.length
                height: root.height
                radius: ShellLayout.retroRadius(10)
                opacity: positionButton.optionDisabled ? 0.35 : 1
                color: "transparent"

                GlassCard {
                    anchors.fill: parent
                    radius: positionButton.radius
                    fill: Theme.chipHover
                    active: positionButton.current
                    bevel: 4
                }

                Column {
                    anchors.centerIn: parent
                    spacing: -1

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.symbolFor(positionButton.modelData.key)
                        color: positionButton.current
                            ? Theme.m3OnPrimary : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: positionButton.width - 8
                        horizontalAlignment: Text.AlignHCenter
                        text: positionButton.modelData.label
                        color: positionButton.current
                            ? Theme.m3OnPrimary : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 9
                        font.weight: positionButton.current
                            ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !positionButton.optionDisabled
                    cursorShape: positionButton.optionDisabled
                        ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: root.picked(positionButton.modelData.key)
                }
            }
        }
    }
}

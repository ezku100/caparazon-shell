import QtQuick
import "../../theme"

/*
  Selector compacto de borde para barra y dock.

  Las cuatro flechas sustituyen a las etiquetas largas de la propuesta y
  mantienen la dirección real del ajuste: arriba, abajo, izquierda o
  derecha.
*/

Rectangle {
    id: root

    required property var options
    required property string value

    signal picked(string key)

    implicitHeight: 30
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
        spacing: 4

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

                // Las flechas reparten el ancho disponible en partes iguales.
                width: (root.width - (root.options.length - 1) * 4)
                    / root.options.length
                height: 30
                radius: ShellLayout.retroRadius(10)
                opacity: positionButton.optionDisabled ? 0.35 : 1
                color: positionButton.current ? Theme.m3Primary : Theme.chip

                Behavior on color {
                    ColorAnimation { duration: Theme.durFast }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.symbolFor(positionButton.modelData.key)
                    color: positionButton.current ? Theme.m3OnPrimary : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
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

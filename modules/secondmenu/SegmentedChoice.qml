pragma ComponentBehavior: Bound

import QtQuick
import "../../theme"

/*
  Control segmentado: elige una opción entre dos o más en una sola fila.
  La usan el modo día/noche y el modo del dock.
*/
Row {
    id: control

    required property var options
    required property string value
    // Variante compacta para tarjetas densas; conserva la semántica.
    property bool compact: false

    signal picked(string key)

    spacing: control.compact ? 5 : 4
    height: control.compact ? 24 : 44

    Repeater {
        model: control.options

        delegate: Rectangle {
            id: segment

            required property var modelData

            // Una opción puede venir inhabilitada (disabled: true): se ve
            // apagada y no responde al clic. El índice del modelo respeta
            // aria-disabled como el resto de los controles.
            readonly property bool optionDisabled: segment.modelData.disabled === true
            readonly property bool current: modelData.key === control.value
            readonly property real slot:
                (control.width - (control.options.length - 1) * control.spacing)
                    / control.options.length

            width: slot
            height: control.height
            radius: control.compact ? 9 : 12
            opacity: segment.optionDisabled ? 0.35 : 1
            // Superficie interior chipHover, como las filas de las tarjetas
            // de niri: sobre una tarjeta chip, un segmento chip sería
            // invisible y la palabra quedaría flotando sin fondo.
            color: segment.current
                ? Theme.m3Primary
                : Theme.chipHover

            Behavior on color {
                ColorAnimation { duration: Theme.durFast }
            }

            Text {
                anchors.centerIn: parent
                width: parent.width - (control.compact ? 2 : 4)
                horizontalAlignment: Text.AlignHCenter
                text: segment.modelData.label
                color: segment.current ? Theme.m3OnPrimary : Theme.text
                font.family: Theme.fontUI
                font.pixelSize: control.compact ? 10 : 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            MouseArea {
                anchors.fill: parent
                enabled: !segment.optionDisabled
                cursorShape: segment.optionDisabled
                    ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: control.picked(segment.modelData.key)
            }
        }
    }
}

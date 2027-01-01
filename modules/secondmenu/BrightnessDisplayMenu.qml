import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"

// Lista de monitores con brillo controlable que se despliega bajo el slider
// de Brillo de Configs rápidas, igual que el menú de dispositivos de audio.
// Recibe las pantallas del CLI ({id, label, percent}) y avisa con `selected`.
Item {
    id: root

    property var displays: []
    property string selectedId: ""
    property string checkSource: ""

    signal selected(var display)

    implicitHeight: list.implicitHeight

    Column {
        id: list
        width: parent.width
        spacing: 2

        Repeater {
            model: root.displays

            delegate: Item {
                id: row

                required property var modelData

                readonly property bool isSelected: modelData.id === root.selectedId

                width: list.width
                height: 38

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius
                    fill: Theme.chipHover
                    hovered: hover.hovered || row.isSelected
                    opacity: hover.hovered ? 1 : (row.isSelected ? 0.45 : 0)
                    visible: opacity > 0
                    bevel: 4
                }

                HoverHandler {
                    id: hover
                    cursorShape: Qt.PointingHandCursor
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.right: percentText.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label || row.modelData.id
                    color: row.isSelected ? Theme.m3Primary : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                    font.weight: row.isSelected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                Text {
                    id: percentText
                    anchors.right: check.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: (row.modelData.percent ?? 0) + " %"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }

                IconImage {
                    id: check
                    visible: row.isSelected
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 14
                    source: root.checkSource
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.m3Primary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(modelData)
                }
            }
        }

        Text {
            visible: root.displays.length === 0
            width: parent.width
            topPadding: 6
            bottomPadding: 6
            text: "No hay monitores con brillo controlable"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
        }
    }
}

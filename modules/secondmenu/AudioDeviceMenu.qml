import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"

// Lista de dispositivos de audio que se despliega bajo un slider de Configs
// rápidas. Recibe los nodos ya filtrados (sin monitores ni streams) y avisa
// con `selected` al elegir uno; el panel decide qué hacer con el nodo.
Item {
    id: root

    property var devices: []
    property string defaultName: ""
    property string checkSource: ""

    signal selected(var node)

    implicitHeight: list.implicitHeight

    Column {
        id: list
        width: parent.width
        spacing: 2

        Repeater {
            model: root.devices

            delegate: Item {
                id: row

                required property var modelData

                readonly property bool isDefault: modelData.name === root.defaultName

                width: list.width
                height: 38

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius
                    fill: Theme.chipHover
                    hovered: hover.hovered || row.isDefault
                    opacity: hover.hovered ? 1 : (row.isDefault ? 0.45 : 0)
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
                    anchors.right: check.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.description || row.modelData.name
                    color: row.isDefault ? Theme.m3Primary : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                    font.weight: row.isDefault ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                IconImage {
                    id: check
                    visible: row.isDefault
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
            visible: root.devices.length === 0
            width: parent.width
            topPadding: 6
            bottomPadding: 6
            text: "No hay dispositivos"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
        }
    }
}

import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../bar/BarConfig.js" as BarConfig

// Lista de módulos de un carril de la barra, con botones táctiles para
// reordenar (si el carril lo permite) y ocultar/mostrar. La usa el panel
// «Barra y dock»; toda la lógica de estado vive en BarConfig.js y BarLayout.
ColumnLayout {
    id: root

    property string lane: ""
    property string title: ""
    property var moduleIds: []
    property bool reorderable: false
    property bool hiddenLane: false

    signal moveRequested(string id, int delta)
    signal hideRequested(string id)
    signal showRequested(string id)

    Layout.fillWidth: true
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: root.title
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            text: String(root.moduleIds ? root.moduleIds.length : 0)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
        }
    }

    Repeater {
        model: root.moduleIds || []

        delegate: StyledSurface {
            id: row

            required property string modelData
            required property int index

            readonly property bool canMoveUp:
                root.reorderable && row.index > 0
            readonly property bool canMoveDown:
                root.reorderable
                && row.index < (root.moduleIds.length - 1)

            Layout.fillWidth: true
            implicitHeight: 38
            radius: 12
            variant: "internalbg"
            showBorder: false

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 5
                spacing: 4

                Text {
                    Layout.fillWidth: true
                    text: BarConfig.moduleLabel(row.modelData)
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                // Subir / bajar dentro del carril.
                StyledSurface {
                    visible: root.reorderable
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 30
                    radius: 9
                    variant: upHover.hovered && row.canMoveUp
                        ? "primary" : "chip"
                    showBorder: false
                    opacity: row.canMoveUp ? 1 : 0.35

                    Text {
                        anchors.centerIn: parent
                        text: "↑"
                        color: upHover.hovered && row.canMoveUp
                            ? Theme.surfaceItemColor("primary")
                            : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: upHover
                        enabled: row.canMoveUp
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: row.canMoveUp
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.moveRequested(row.modelData, -1)
                    }
                }

                StyledSurface {
                    visible: root.reorderable
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 30
                    radius: 9
                    variant: downHover.hovered && row.canMoveDown
                        ? "primary" : "chip"
                    showBorder: false
                    opacity: row.canMoveDown ? 1 : 0.35

                    Text {
                        anchors.centerIn: parent
                        text: "↓"
                        color: downHover.hovered && row.canMoveDown
                            ? Theme.surfaceItemColor("primary")
                            : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: downHover
                        enabled: row.canMoveDown
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: row.canMoveDown
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.moveRequested(row.modelData, 1)
                    }
                }

                // Ocultar o volver a mostrar el módulo.
                StyledSurface {
                    Layout.preferredWidth: root.hiddenLane ? 66 : 58
                    Layout.preferredHeight: 30
                    radius: 9
                    variant: actionHover.hovered
                        ? (root.hiddenLane ? "primary" : "focus")
                        : "chip"
                    showBorder: false

                    Text {
                        anchors.centerIn: parent
                        text: root.hiddenLane ? "Mostrar" : "Ocultar"
                        color: actionHover.hovered && root.hiddenLane
                            ? Theme.surfaceItemColor("primary")
                            : (root.hiddenLane ? Theme.text : Theme.m3Error)
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: actionHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.hiddenLane)
                                root.showRequested(row.modelData);
                            else
                                root.hideRequested(row.modelData);
                        }
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: !root.moduleIds || root.moduleIds.length === 0
        text: root.hiddenLane ? "No hay módulos ocultos." : "No hay módulos en este carril."
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
}

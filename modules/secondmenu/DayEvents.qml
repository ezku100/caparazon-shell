import Quickshell
import QtQuick
import "../../theme"
import "../../components"

// Lista de eventos del día seleccionado: punto del color del calendario, hora
// a la izquierda, nombre del calendario a la derecha y título debajo.
Item {
    id: root

    property var events: []
    // Dentro de otra tarjeta (la vista de Eventos del calendario) se oculta
    // el fondo propio para no duplicar el marco.
    property bool showCard: true

    signal deleteRequested(string id)

    readonly property string emptyLabel: "Sin eventos este día"
    readonly property int count: root.events ? root.events.length : 0

    GlassCard {
        anchors.fill: parent
        radius: ShellLayout.retroRadius(16)
        fill: Theme.chip
        visible: root.showCard
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: root.showCard ? 12 : 0
        anchors.rightMargin: root.showCard ? 12 : 0
        anchors.topMargin: root.showCard ? 12 : 0
        anchors.bottomMargin: root.showCard ? 12 : 0
        model: root.events
        clip: true
        spacing: 10
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: entry
            required property var model

            readonly property bool allDay: entry.model.all_day === true
            readonly property string timeLabel: entry.allDay
                ? "Todo el día"
                : String(entry.model.start).substr(11, 5)

            width: list.width
            height: 40

            Rectangle {
                id: dot
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.topMargin: 4
                width: 8
                height: 8
                radius: ShellLayout.retroRadius(4)
                color: entry.model.color || Theme.textDim
            }

            Text {
                anchors.left: dot.right
                anchors.leftMargin: 8
                anchors.top: parent.top
                width: 52
                text: entry.timeLabel
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            Text {
                anchors.right: parent.right
                anchors.top: parent.top
                width: Math.min(parent.width * 0.45, implicitWidth)
                text: entry.model.calendar_name
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            // Borrar un evento local.
            Text {
                visible: !!entry.model.local_id
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                text: "×"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 14

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.deleteRequested(entry.model.local_id)
                }
            }

            Text {
                anchors.left: dot.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.rightMargin: entry.model.local_id ? 18 : 0
                anchors.top: parent.top
                anchors.topMargin: 16
                text: entry.model.name
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 11
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.count === 0
        text: root.emptyLabel
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 11
    }
}

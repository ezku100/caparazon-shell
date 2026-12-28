import Quickshell
import QtQuick

// Capa modal de la Barra dock para popups que no pasan por trayMenuState
// (menú de desbordamiento «⋯»). Un clic fuera del popup lo cierra.
PanelWindow {
    id: root

    property var host: null
    property bool opened: false

    signal dismissed()

    screen: root.host ? root.host.screen : null
    visible: root.opened
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusiveZone: 0
    focusable: false
    color: "transparent"

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: root.dismissed()
    }
}

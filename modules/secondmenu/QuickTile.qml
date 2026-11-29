import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"

// Tile de los ajustes rápidos: icono, título y subtítulo. Activo = relleno
// de acento con texto inverso; inactivo = chip del tema.
Rectangle {
    id: root

    property string iconSource: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false

    signal activated()

    implicitHeight: 56
    radius: Theme.radius
    color: root.active
        ? Theme.m3Primary
        : (hover.hovered ? Theme.chipHover : Theme.chip)
    opacity: root.enabled ? 1 : 0.5

    Behavior on color {
        ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
    }

    HoverHandler {
        id: hover
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
    }

    IconImage {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 18
        source: root.iconSource
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.active ? Theme.m3OnPrimary : Theme.iconTint
        }
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            text: root.title
            color: root.active ? Theme.m3OnPrimary : Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: root.subtitle.length > 0
            text: root.subtitle
            color: root.active ? Theme.m3OnPrimary : Theme.textDim
            opacity: root.active ? 0.75 : 1
            font.family: Theme.fontUI
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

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
    // Chevron opcional (sólo grabación): despliega las opciones de la tile.
    property bool expandable: false
    property bool expanded: false
    property string chevronSource: ""
    // Sin backend la cápsula no hace nada: se apaga y no responde.
    property bool available: true
    // Una cápsula apagada no se pinta de acento, aunque su estado sea
    // activo (el modo avión con la radio apagada, por ejemplo): el
    // "No disponible" se ve igual en todas, como en la de WiFi.
    readonly property bool accented: root.active && root.available

    signal activated()
    signal toggled()

    implicitHeight: 56
    radius: Theme.radius
    enabled: root.available
    color: root.accented
        ? Theme.m3Primary
        : (hover.hovered ? Theme.chipHover : Theme.chip)
    opacity: root.available ? 1 : 0.5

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
            colorizationColor: root.accented ? Theme.m3OnPrimary : Theme.iconTint
        }
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: root.expandable ? 34 : 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            text: root.title
            color: root.accented ? Theme.m3OnPrimary : Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: root.subtitle.length > 0
            text: root.subtitle
            color: root.accented ? Theme.m3OnPrimary : Theme.textDim
            opacity: root.accented ? 0.75 : 1
            font.family: Theme.fontUI
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }

    IconImage {
        id: chevron
        visible: root.expandable
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 14
        source: root.chevronSource
        rotation: root.expanded ? 180 : 0
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: Theme.iconTint
        }

        Behavior on rotation {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    // Va después del MouseArea del cuerpo para quedar encima: el clic en el
    // chevron despliega las opciones y no dispara la acción de la tile.
    MouseArea {
        anchors.fill: chevron
        anchors.margins: -6
        visible: root.expandable
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}

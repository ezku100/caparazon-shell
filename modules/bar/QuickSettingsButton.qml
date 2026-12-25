import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../icons"
import "../icons/BarIcons.js" as BarIcons
import "../../components"
import "../../theme"

// Botón de engranaje de la barra: abre la categoría "Configs rápidas" del
// menú secundario. Mismo círculo y hover que el botón de apagado.
HoverChip {
    id: root

    signal activated()

    implicitWidth: 28
    implicitHeight: 26

    // El fondo permanente es el círculo; el hover del HoverChip queda apagado.
    color: "transparent"

    Rectangle {
        anchors.centerIn: parent
        width: 26
        height: 26
        radius: width / 2
        color: gearHover.hovered
            ? Qt.lighter(Theme.chipHover, 1.45)
            : Qt.lighter(Theme.chipHover, 1.3)

        Behavior on color {
            ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    HoverHandler {
        id: gearHover
        cursorShape: Qt.PointingHandCursor
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: 15
        source: IconResolver.firstOf(BarIcons.quickSettingsNames())
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: Theme.iconTint
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    IconTooltip {
        targetItem: root
        text: "Ajustes rápidos"
        hovered: gearHover.hovered
        placement: ShellLayout.effectiveBarPosition
    }
}

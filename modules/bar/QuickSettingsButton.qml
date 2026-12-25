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

    // Círculo de 26x26 centrado en el chip (28x26); el icono lineal se centra
    // dentro del propio círculo para que no haya desplazamiento óptico.
    Item {
        id: iconCircle
        anchors.centerIn: parent
        width: 26
        height: 26

        StyledSurface {
            anchors.fill: parent
            variant: gearHover.hovered ? "focus" : "chip"
            radius: width / 2
            showBorder: false
        }

        LineIcon {
            id: lineIcon
            anchors.centerIn: parent
            name: BarIcons.quickSettingsLineName()
            size: 15
            color: Theme.iconTint
        }

        // Respaldo temático si algún día falta el SVG lineal.
        IconImage {
            anchors.centerIn: parent
            implicitSize: 15
            source: IconResolver.firstOf(BarIcons.quickSettingsNames())
            visible: !lineIcon.available
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: Theme.iconTint
            }
        }
    }

    HoverHandler {
        id: gearHover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

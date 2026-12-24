import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "../icons/BarIcons.js" as BarIcons

// Aviso de actualización. Vive en el grupo central, a la izquierda del
// reloj: al aparecer, el reloj se corre igual que cuando entra una
// notificación o un medio. Al pulsarlo abre Configs, donde está el botón.
Item {
    id: root

    signal activated()

    // Vertical: ocupa el ancho de la barra para quedar centrado en la columna.
    property bool vertical: false
    // El editor de barra puede ocultar este módulo; la barra también lo
    // desactiva si no hay sitio para él.
    property bool allowed: true
    property bool roomAvailable: true

    readonly property bool shown: root.allowed && root.roomAvailable
        && UpdateStatus.pending && UpdateStatus.state !== "updating"

    width: shown ? (root.vertical ? Theme.barHeight : 26) : 0
    height: Theme.barHeight
    visible: shown || width > 0.5
    opacity: shown ? 1 : 0

    Behavior on width {
        NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutQuart }
    }

    Behavior on opacity {
        NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutQuart }
    }

    Item {
        id: visual
        anchors.centerIn: parent
        width: 26
        height: 26

        StyledSurface {
            anchors.fill: parent
            variant: hover.hovered ? "primaryFocus" : "primary"
            radius: width / 2
            showBorder: false
        }

        LineIcon {
            id: lineIcon
            anchors.centerIn: parent
            name: BarIcons.updateLineName()
            size: 16
            color: Theme.surfaceItemColor("primary")
        }

        // Respaldo temático si algún día falta el SVG lineal.
        IconImage {
            anchors.centerIn: parent
            implicitSize: 16
            source: IconResolver.firstOf([
                "software-update-available",
                "system-software-update",
                "system-update"
            ])
            visible: !lineIcon.available
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: Theme.surfaceItemColor("primary")
            }
        }

        Rectangle {
            width: 7
            height: 7
            radius: width / 2
            color: Theme.m3Error
            anchors {
                right: parent.right
                top: parent.top
                rightMargin: 1
                topMargin: 1
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}

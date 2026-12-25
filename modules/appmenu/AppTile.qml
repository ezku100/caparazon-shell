import Quickshell
import Quickshell.Widgets
import QtQuick
import "../../theme"
import "../icons"

// Icono de aplicación del menú central. Conserva el icono original para que
// sea reconocible y reutiliza el tambaleo en bucle del dock al pasar el ratón.
Item {
    id: root

    required property var entry
    // Seleccionada por el cursor del menú: el dispositivo que esté mandando
    // (flechas o ratón) decide cuál es.
    property bool selected: false
    // App oculta visible con Ctrl+H: se dibuja atenuada al final de la
    // cuadrícula, pero sigue siendo interactiva para poder recuperar.
    property bool dimmed: false
    property bool pinned: false
    opacity: root.dimmed ? 0.45 : 1.0

    // El puntero está sobre la tarjeta. El menú lo necesita para mover el
    // cursor cuando el ratón es el que manda.
    readonly property bool hovered: hover.hovered
    signal hoverEntered()
    signal hoverExited()

    // Fondo, texto y tambaleo siguen al cursor, así que nunca hay dos
    // tarjetas iluminadas a la vez.
    readonly property bool active: root.selected

    onHoveredChanged: {
        if (root.hovered)
            root.hoverEntered();
        else
            root.hoverExited();
    }

    onActiveChanged: {
        if (root.active) {
            resetTilt.stop();
            hoverWobble.restart();
        } else {
            hoverWobble.stop();
            resetTilt.start();
        }
    }

    // Una tarjeta que nace ya seleccionada también debe tambalear.
    Component.onCompleted: {
        if (root.active)
            hoverWobble.restart();
    }

    signal activated()
    // Clic derecho sobre la tarjeta: el menú pide el menú flotante de la app.
    signal contextRequested()
    // Clic en el botón rápido de la esquina: ancla o desancla en el dock.
    signal pinToggled()

    // IconResolver.resolved() ya prueba los candidatos de un nombre (exacto,
    // sin -symbolic, minúsculas, dominios invertidos) y resuelve también rutas
    // absolutas, como las de las AppImage (Icon=/home/.../.icons/limusic).
    // Es un binding para que se reevalúe cuando userIcons se llene.
    readonly property string iconSource: iconSourceFromEntry()

    function iconSourceFromEntry() {
        const raw = root.entry && root.entry.icon ? String(root.entry.icon) : "";
        const found = IconResolver.resolved(raw);
        if (found && found.length > 0)
            return found;
        return IconResolver.source("application-x-executable", "application-x-executable");
    }

    implicitWidth: 106
    implicitHeight: 108

    Rectangle {
        id: hoverPill
        anchors.fill: parent
        anchors.margins: 4
        radius: 16
        // El tono no se anima: en Qt "transparent" es negro con alfa 0, así que
        // interpolar el color hacia él pasa por tonos oscuros y el chip se ve
        // negro a mitad de fundido. Se anima la opacidad, que sí es lineal.
        color: Theme.chipHover
        opacity: root.active ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: root.active ? Theme.durFast : 0
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        id: iconBox
        anchors {
            top: parent.top
            topMargin: 12
            horizontalCenter: parent.horizontalCenter
        }
        width: 54
        height: 54
        // Sólo posiciona el icono: el fondo de hover lo pone hoverPill.
        color: "transparent"

        IconImage {
            id: appIcon
            anchors.centerIn: parent
            implicitSize: 42
            source: root.iconSource
            transformOrigin: Item.Center
        }
    }

    Text {
        id: label
        anchors {
            top: iconBox.bottom
            topMargin: 7
            left: parent.left
            right: parent.right
            leftMargin: 7
            rightMargin: 7
        }
        text: root.entry && root.entry.name ? root.entry.name : ""
        color: root.active ? Theme.text : Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 12
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        maximumLineCount: 1

        Behavior on color {
            ColorAnimation {
                duration: root.active ? Theme.durFast : 0
                easing.type: Easing.OutCubic
            }
        }
    }

    SequentialAnimation {
        id: hoverWobble
        loops: Animation.Infinite

        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: 12
            duration: 90
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: -9
            duration: 95
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: 6
            duration: 85
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: -3
            duration: 75
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: 0
            duration: 85
            easing.type: Easing.OutCubic
        }
        PauseAnimation { duration: 240 }
    }

    NumberAnimation {
        id: resetTilt
        target: appIcon
        property: "rotation"
        to: 0
        duration: 0
        easing.type: Easing.OutCubic
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                root.contextRequested();
                return;
            }
            root.activated();
        }
    }

    // Botón rápido en la esquina superior derecha para añadir o quitar del
    // dock con un solo clic, sin abrir el menú contextual.
    Rectangle {
        id: pinBadge
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.rightMargin: 8
        width: 22
        height: 22
        radius: 11
        color: root.pinned
            ? Theme.m3Primary
            : (pinHover.hovered ? Theme.m3Primary : Theme.chip)
        opacity: (root.hovered || root.active || pinHover.hovered)
            ? 1.0 : (root.pinned ? 0.65 : 0.0)
        visible: opacity > 0

        Text {
            anchors.centerIn: parent
            text: root.pinned ? "★" : "+"
            color: (root.pinned || pinHover.hovered)
                ? Theme.m3OnPrimary : Theme.text
            font.family: Theme.fontUI
            font.pixelSize: root.pinned ? 11 : 13
            font.weight: Font.Bold
        }

        HoverHandler {
            id: pinHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                mouse.accepted = true;
                root.pinToggled();
            }
        }
    }
}

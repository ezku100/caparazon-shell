import Quickshell
import QtQuick
import "../../theme"

// Hora discreta en el filo mientras la barra dinámica está oculta: una muesca
// pequeña y translúcida. Sólo informa; quien la crea la deja fuera de la zona
// clicable, así que los clics llegan a la ventana de debajo.
Item {
    id: root

    // Borde al que se pega. En los laterales la hora y los minutos se apilan.
    property bool atBottom: false
    property bool atLeft: false
    property bool atRight: false
    readonly property bool vertical: root.atLeft || root.atRight

    readonly property int corner: 10

    // Misma hora de 12 h que el reloj de la barra, sin AM/PM.
    readonly property int hour12: {
        const h = clock.date.getHours() % 12;
        return h === 0 ? 12 : h;
    }

    implicitWidth: root.vertical ? 20 : time.implicitWidth + 20
    implicitHeight: root.vertical ? time.implicitHeight + 14 : 18
    clip: true

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Las esquinas del lado del filo quedan fuera del recorte: ahí es recta.
    Rectangle {
        x: root.atLeft ? -root.corner : 0
        y: root.vertical || root.atBottom ? 0 : -root.corner
        width: parent.width + (root.vertical ? root.corner : 0)
        height: parent.height + (root.vertical ? 0 : root.corner)
        radius: root.corner
        color: Theme.surface
        opacity: 0.8
    }

    Text {
        id: time
        anchors.centerIn: parent
        horizontalAlignment: Text.AlignHCenter
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 11
        font.weight: Font.Medium
        lineHeight: 0.9
        text: root.hour12 + (root.vertical ? "\n" : ":")
            + String(clock.date.getMinutes()).padStart(2, "0")
    }
}

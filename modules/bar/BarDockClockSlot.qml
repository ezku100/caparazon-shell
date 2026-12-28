import Quickshell
import QtQuick
import "../../theme"
import "../../components"
import "../icons"

// Ranura compartida de reloj/aviso para la Barra dock.
// El reloj y la notificación nunca se muestran a la vez: el aviso ocupa el
// mismo hueco que la fecha/hora y, al caducar o cerrarse, el reloj vuelve.
// NotificationChip se encarga del tiempo de vida, la sustitución por el
// aviso más reciente y la supresión con No molestar.
Item {
    id: root

    property var notificationServer: null
    property bool suppressed: false
    property bool vertical: false
    property bool compact: false
    property bool tipAbove: false
    property bool barAtLeft: false
    property int barThickness: Theme.barHeight

    signal activated()

    readonly property bool notificationActive: chip.active
    readonly property bool captureOpen: clock.captureMode
        && clock.capturePopupMode

    // Medidas para el reparto de espacio: el reloj completo y el reducido
    // (sólo hora) se miden con copias ocultas para que el planificador sepa
    // cuánto gana al compactar la fecha.
    readonly property real fullWidth: fullMeasure.implicitWidth
    readonly property real compactWidth: compactMeasure.implicitWidth
    readonly property real plannerFullWidth:
        chip.active ? Math.max(fullWidth, chip.width) : fullWidth
    readonly property real plannerCompactWidth:
        chip.active ? Math.max(compactWidth, chip.width) : compactWidth
    readonly property real verticalHeight: verticalClock.implicitHeight

    implicitWidth: root.vertical
        ? Theme.barHeight
        : (chip.active ? chip.width : clock.implicitWidth)
    implicitHeight: root.vertical
        ? Math.max(root.verticalHeight, chip.active ? chip.slot : 0)
        : Theme.barHeight

    Clock {
        id: clock
        anchors.centerIn: parent
        visible: !chip.active
        compact: root.compact
        vertical: root.vertical
        tipAbove: root.tipAbove
        barAtLeft: root.barAtLeft
        barThickness: root.barThickness
        barDock: true
        onActivated: root.activated()
    }

    NotificationChip {
        id: chip
        anchors.centerIn: parent
        server: root.notificationServer
        suppressed: root.suppressed
        vertical: root.vertical
    }

    // Copias de medición, nunca visibles ni interactivas.
    Clock {
        id: fullMeasure
        visible: false
        compact: false
        vertical: false
    }

    Clock {
        id: compactMeasure
        visible: false
        compact: true
        vertical: false
    }

    Clock {
        id: verticalClock
        visible: false
        vertical: true
    }
}

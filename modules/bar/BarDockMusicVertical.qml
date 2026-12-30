import Quickshell
import QtQuick
import "../dock"

// Música de la Barra dock vertical: carátula circular compacta y, al pasar
// el puntero, una burbuja con los controles que crece hacia el interior de
// la pantalla (derecha si la barra está a la izquierda y viceversa).
Item {
    id: root

    property bool barAtLeft: true

    signal activated()

    readonly property bool hasTrack: widget.hasPlayer
    readonly property var player: widget.player
    readonly property bool controlsOpen: controls.visible

    implicitWidth: 40
    implicitHeight: 38

    MusicWidget {
        id: widget
        anchors.centerIn: parent
        scale: 0.86
        compact: true
        expanded: false
        orientationActive: root.visible
        onActivated: root.activated()
    }

    BarDockMusicControls {
        id: controls
        anchorItem: widget
        placement: root.barAtLeft ? "left" : "right"
        player: widget.player
        coverSource: widget.coverSource
        trackTitle: widget.trackTitle
        trackArtist: widget.trackArtist
        opened: widget.hovering || controls.hovered || closeGrace.running
    }

    Timer {
        id: closeGrace
        interval: 160
        repeat: false
    }

    Connections {
        target: widget
        function onHoveringChanged() {
            if (widget.hovering || controls.hovered) {
                closeGrace.stop();
            } else if (root.visible) {
                closeGrace.restart();
            }
        }
    }

    Connections {
        target: controls
        function onHoveredChanged() {
            if (widget.hovering || controls.hovered) {
                closeGrace.stop();
            } else if (root.visible) {
                closeGrace.restart();
            }
        }
    }
}

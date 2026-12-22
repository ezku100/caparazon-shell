import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import "../../theme"

/*
  Visualizador de audio de fondo.

  Vive en la capa inferior de layer-shell (Bottom): por encima del wallpaper
  y por debajo de ventanas, barra y dock. Ocupa todo el monitor principal.
  Las barras y la onda nacen del borde inferior y se dibujan a todo el ancho.
  La forma se elige en Configs de Caparazón Shell > Música y se apaga desde
  el mismo selector.
*/
PanelWindow {
    id: root

    // El Loader de shell.qml sólo lo crea cuando está activado.
    property bool enabled: false
    // "bars" o "waves".
    property string visualizerStyle: "bars"

    readonly property list<MprisPlayer> players: Mpris.players
        && Mpris.players.values ? Mpris.players.values : []

    readonly property bool playing: {
        for (let i = 0; i < root.players.length; ++i) {
            if (root.players[i] && root.players[i].isPlaying)
                return true;
        }
        return false;
    }

    // A pantalla completa, pegada a todos los bordes desde la capa más baja.
    visible: root.enabled
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    focusable: false
    color: "transparent"
    // Bottom queda sobre el fondo del escritorio (Background) y debajo de
    // las ventanas y de las capas Top/Overlay donde viven barra y dock.
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // No recibe clics: toda la superficie es transparente al puntero.
    mask: Region {
        x: 0
        y: 0
        width: 0
        height: 0
    }

    Item {
        id: stage

        anchors.fill: parent
        opacity: root.playing ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        Spectrum {
            id: spectrum

            anchors.fill: parent
            active: root.enabled && root.playing
            playing: root.playing
            waveStyle: root.visualizerStyle === "waves"
            detailBars: Math.max(32, Math.min(128,
                Math.round(root.width / 18)))
            barInset: 0
            barSpacing: 4
            barRadius: 2
            opacity: root.visualizerStyle === "waves" ? 0.86 : 0.58
        }
    }
}

import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import "../../theme"

/*
  Visualizador del Modo Marea: la silueta de la onda rellena, anclada al
  borde superior del monitor y creciendo hacia abajo, a todo el ancho.

  Su altura mínima es la de la barra (también en silencio) y la máxima 1.5
  veces la barra. El color es el fondo del estilo activo (Theme.m3Surface):
  Mamba Negra es negro puro y Ghost blanco puro. Lo instancia Bar.qml en un
  Loader sólo mientras el Modo Marea está activo, y reutiliza el mismo
  sampler y la misma curva que el resto de visualizadores.
*/
Item {
    id: root

    readonly property real minHeight: Theme.barHeight
    readonly property real maxHeight: Math.round(Theme.barHeight * 1.5)
    // Bandas del espectro que alimentan la energía de graves/agudos de la
    // ola (el dibujo de Marea muestrea su propia curva según el ancho).
    readonly property int waveBars: 96
    // Efecto visual de la ola (lo fija Bar.qml con ShellLayout.mareaEffect):
    // "ola", "bajamar", "orilla", "halo", "bicolor", "pulso" o
    // "rompeolas".
    property string effect: "ola"

    readonly property list<MprisPlayer> players: Mpris.players
        && Mpris.players.values ? Mpris.players.values : []

    readonly property bool playing: {
        for (let i = 0; i < root.players.length; ++i) {
            if (root.players[i] && root.players[i].isPlaying)
                return true;
        }
        return false;
    }

    implicitHeight: root.maxHeight

    Spectrum {
        anchors.fill: parent
        active: true
        playing: root.playing
        barCount: root.waveBars
        mareaStyle: true
        mareaEffect: root.effect
        mareaMinHeight: root.minHeight
        mareaMaxHeight: root.maxHeight
        mareaColor: Theme.m3Surface
        mareaEdgeColor: Theme.m3Primary
        mareaTertiaryColor: Theme.m3Tertiary
        mareaEdgeWidth: 2
        mareaGlowWidth: 4
        mareaGlowOpacity: 0.12
    }
}

import QtQuick
import Quickshell.Widgets
import "../../theme"

/*
  Carátula del álbum.

  El tamaño de decodificación va aparte del tamaño que se dibuja: si
  dependiera de un tamaño que se anima, la imagen se volvería a decodificar
  en cada fotograma y la portada parpadearía durante el cambio de tamaño.

  Uso:
    AlbumCover {
        coverSize: 300
        decodeSize: 512
        artSource: root.coverSource
        onFailed: url => root.artFailed(url)
    }
*/

ClippingRectangle {
    id: box

    property string artSource: ""
    // Lado que se dibuja.
    property real coverSize: 120
    // Lado con el que se decodifica la imagen. No cambia con la animación.
    property int decodeSize: 256
    // 0 = invisible, 1 = opaca.
    property real mix: 1

    signal failed(string url)

    radius: ShellLayout.retroRadius(14)
    color: Theme.m3SurfaceContainerLow
    border.width: 1
    border.color: Theme.m3OutlineVariant

    width: coverSize
    height: coverSize
    opacity: mix
    visible: opacity > 0.001

    CrossfadeImage {
        id: art
        anchors.fill: parent
        source: box.artSource
        decodeSize: box.decodeSize
        onFailed: url => box.failed(url)
    }

    Text {
        anchors.centerIn: parent
        visible: !art.hasImage
        text: "♪"
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 40
    }
}

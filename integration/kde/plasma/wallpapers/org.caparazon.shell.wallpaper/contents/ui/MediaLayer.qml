import QtQuick
import "WallpaperCore.js" as Core

/*
  Imagen fija de respaldo del fondo de Caparazón Shell para Plasma 6.

  Sólo decodifica una imagen estática (PNG/JPG/WebP/SVG o el primer fotograma
  cacheado de un GIF/vídeo). No reproduce GIF ni vídeo ni hace transiciones:
  el único motor animado es WallpaperLayer en Quickshell. Así el plugin nunca
  compite por un segundo decodificador y siempre pinta algo válido bajo la
  capa de la shell.
*/
Item {
    id: layer

    property string sourcePath: ""
    property int fillMode: 2

    function imageFillMode() {
        if (layer.fillMode === 0)
            return Image.Stretch;
        if (layer.fillMode === 1)
            return Image.PreserveAspectFit;
        if (layer.fillMode === 3)
            return Image.Tile;
        if (layer.fillMode === 4)
            return Image.Pad;
        return Image.PreserveAspectCrop;
    }

    Image {
        id: stillImage

        anchors.fill: parent
        visible: layer.sourcePath !== ""
        source: layer.sourcePath !== ""
            ? Core.fileUrl(layer.sourcePath) : ""
        fillMode: layer.imageFillMode()
        asynchronous: true
        mipmap: true
        cache: false
        smooth: true
        onStatusChanged: {
            if (status === Image.Error && layer.sourcePath !== "") {
                console.warn("wallpaper KDE: no se pudo cargar la imagen fija:",
                    layer.sourcePath);
            }
        }
    }
}

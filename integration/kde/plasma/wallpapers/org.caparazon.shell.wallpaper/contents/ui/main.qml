import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "WallpaperCore.js" as Core

/*
  Fondo de respaldo de Caparazón Shell para KDE Plasma 6.

  El motor animado y las transiciones viven en WallpaperLayer (Quickshell).
  Este plugin de Plasma sólo pinta una imagen fija de respaldo —el fondo fijo
  original o el primer fotograma cacheado de un GIF/vídeo— para que el
  escritorio nunca quede negro mientras la capa de la shell carga, se oculta o
  todavía no ha recibido la sincronización.

  La antigua clave Transparent de versiones previas se ignora por completo:
  aunque una configuración guardada tenga Transparent=true, aquí siempre se
  pinta la imagen fija (y un color de superficie de Plasma como respaldo
  mientras carga o si aún no hay ruta).
*/
WallpaperItem {
    id: root

    readonly property string targetPath: {
        const value = root.configuration.Path;
        return value === undefined || value === null
            ? "" : String(value).trim();
    }
    readonly property int fillMode: {
        const value = Number(root.configuration.FillMode);
        return isFinite(value) ? value : 2;
    }
    // La ruta activa se relee de la configuración en cada reloadConfig para no
    // quedarse con un valor viejo; nunca se vacía por la clave Transparent.
    property string activePath: ""

    function syncSource() {
        const raw = root.configuration.Path;
        const target = raw === undefined || raw === null
            ? "" : String(raw).trim();
        root.activePath = target;
    }

    onTargetPathChanged: Qt.callLater(root.syncSource)
    onConfigurationChanged: Qt.callLater(root.syncSource)

    Component.onCompleted: root.syncSource()

    // Color de superficie de Plasma mientras carga o si falta la ruta: nunca
    // transparente (dejaría ver el negro del compositor) ni negro fijo.
    Rectangle {
        anchors.fill: parent
        color: Kirigami.Theme.backgroundColor
    }

    MediaLayer {
        id: fallbackLayer

        anchors.fill: parent
        visible: root.activePath !== ""
        sourcePath: root.activePath
        fillMode: root.fillMode
    }
}

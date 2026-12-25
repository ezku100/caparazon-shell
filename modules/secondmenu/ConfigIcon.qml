import QtQuick
import "../../theme"
import "../icons"
import "../icons/LineIcons.js" as LineIcons

/*
  Icono lineal de las tarjetas de Configs.

  Envuelve LineIcon para que todas las tarjetas compartan la familia SVG
  lineal-kanji de Caparazón Shell (rejilla de 24 px) y el tinte del tema. Si el
  kind no existe en el catálogo se cae a "layout".
*/
Item {
    id: root

    property string kind: ""
    // Tinte normal del cromo de la shell; quien lo use puede pasar el color
    // inverso (m3OnPrimary) si va sobre un relleno de acento.
    property color color: Theme.iconTint

    readonly property string iconName: {
        const resolved = LineIcons.lineName(root.kind);
        return resolved.length > 0 ? resolved : "layout";
    }

    implicitWidth: 18
    implicitHeight: 18

    LineIcon {
        anchors.centerIn: parent
        name: root.iconName
        size: 18
        color: root.color
        width: root.width > 0 ? root.width : 18
        height: root.height > 0 ? root.height : 18
    }
}

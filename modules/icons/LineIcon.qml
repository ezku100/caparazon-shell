import QtQuick
import QtQuick.Effects
import "../../theme"
import "LineIcons.js" as LineIcons

// Icono lineal propio de Caparazón Shell.
//
// Los SVG de assets/icons/line/ son blancos y sin relleno para que MultiEffect
// los tiña con el token del tema; el nombre puede ser canónico ("wifi") o un
// alias semántico ("network-wifi"). Si el nombre no está en el manifiesto,
// available queda en false y el widget puede enseñar su respaldo temático.
Item {
    id: root

    property string name: ""
    property color color: Theme.iconTint
    property int size: 18

    readonly property string iconName: LineIcons.lineName(root.name)
    readonly property string fileName: LineIcons.fileName(root.iconName)
    readonly property bool available: root.fileName.length > 0
    readonly property url source: root.fileName.length > 0
        ? Qt.resolvedUrl("../../assets/icons/line/" + root.fileName)
        : ""

    implicitWidth: root.size
    implicitHeight: root.size
    width: root.size
    height: root.size
    visible: root.available

    Image {
        anchors.fill: parent
        source: root.source
        sourceSize.width: root.size
        sourceSize.height: root.size
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.color
        }
    }
}

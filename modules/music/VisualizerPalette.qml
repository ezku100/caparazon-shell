import QtQuick
import "../../theme"

/*
  Paleta efectiva de un visualizador: sigue al tema o usa un color propio
  elegido en Diseño. El color propio genera el primario, un terciario y un
  secundario derivados por tono para conservar los degradados de cada estilo.
*/
QtObject {
    id: root

    property bool useCustom: false
    property color customColor: "#ff7a5c"

    readonly property color primary: root.useCustom
        ? root.customColor : Theme.m3Primary
    readonly property color tertiary: root.useCustom
        ? Qt.hsla((root.customColor.hslHue + 0.09) % 1.0,
            Math.min(1.0, Math.max(0.55, root.customColor.hslSaturation)),
            Math.min(0.92, root.customColor.hslLightness + 0.18), 1.0)
        : Theme.m3Tertiary
    readonly property color secondary: root.useCustom
        ? Qt.hsla((root.customColor.hslHue + 0.83) % 1.0,
            Math.min(1.0, Math.max(0.55, root.customColor.hslSaturation)),
            Math.min(0.88, root.customColor.hslLightness + 0.10), 1.0)
        : Theme.m3Secondary
    // Tono base del entorno: lo usa el vidrio para derivar luces perla sin
    // caer en blanco puro y se adapta al tema igual que el resto.
    readonly property color surface: Theme.m3SurfaceContainer
}

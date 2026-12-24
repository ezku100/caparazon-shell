import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"

/*
  Esquinas redondeadas de pantalla (equivalente a enableCorners/ScreenCorners
  de Ambxst): cuatro cuñas overlay por monitor, sin entrada ni reserva, que
  simulan el redondeo físico del panel. Se activan desde Apariencia → Forma
  (ThemeStyle.screenCorners), exigen un perfil con radio > 0 y permanecen
  siempre visibles, también sobre ventanas a pantalla completa.
*/
PanelWindow {
    id: root

    required property var modelData
    // Se conserva la propiedad por compatibilidad con shell.qml, pero las
    // cuñas ya no se ocultan cuando hay una ventana a pantalla completa.
    property var windows: []
    property int cornerSize: Theme.roundness > 0 && !Theme.cutCorners
        ? Theme.roundness + 4 : 0

    visible: ThemeStyle.screenCorners && ThemeStyle.loaded
        && root.cornerSize > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Scope conocido por KWin (scopeToType): "utility" mantiene la capa
    // Overlay y excluye la superficie del WindowHeap del efecto Overview
    // (máscara 0), sin ser Notification y sin el deslizamiento de
    // slidingnotifications al mapear. En niri el namespace no altera la capa.
    WlrLayershell.namespace: "utility"
    mask: Region {
        x: 0
        y: 0
        width: 0
        height: 0
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    ScreenCorner {
        anchors { top: parent.top; left: parent.left }
        corner: "topLeft"
        size: root.cornerSize
    }

    ScreenCorner {
        anchors { top: parent.top; right: parent.right }
        corner: "topRight"
        size: root.cornerSize
    }

    ScreenCorner {
        anchors { bottom: parent.bottom; left: parent.left }
        corner: "bottomLeft"
        size: root.cornerSize
    }

    ScreenCorner {
        anchors { bottom: parent.bottom; right: parent.right }
        corner: "bottomRight"
        size: root.cornerSize
    }
}

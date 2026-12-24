import Quickshell
import Quickshell.Wayland
import QtQuick
import "visualizer"

/*
  Visualizador de audio de fondo (GPL-3.0, port de Ryoku; ver
  docs/visualizer-ryoku.md). Ocupa el monitor completo en la capa inferior,
  sin foco ni clic, y consume el sampler compartido de Caparazón.
*/
PanelWindow {
    id: root

    // Variants inyecta modelData como propiedad inicial al delegado; sin
    // declararla, el binding de shell.qml lanza ReferenceError al crearlo.
    required property var modelData
    // El Loader de shell.qml sólo lo crea cuando está activado.
    property bool enabled: false
    // Compatibilidad con el contrato anterior: si no se pasa `settings`,
    // `visualizerStyle` decide el estilo (acepta alias antiguos).
    property string visualizerStyle: "bars"
    // MusicSettings de shell.qml; su desktopVisualizerConfig trae todos los
    // ajustes de la instancia.
    property var settings: null

    // Configuración de respaldo para instancias sueltas sin MusicSettings.
    readonly property var fallbackConfig: ({
        "style": root.visualizerStyle
    })

    readonly property var configData: root.settings
        && root.settings.desktopVisualizerConfig
        ? root.settings.desktopVisualizerConfig
        : root.fallbackConfig

    VizItem {
        id: vizConfig
        data: root.configData
    }

    // Pantalla completa: la superficie cubre todo el monitor para que los
    // estilos de pantalla completa, las barras con reflexión, las polares y
    // el campo aura no tengan una franja artificial que los corte.
    visible: root.enabled
    color: "transparent"
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    implicitWidth: root.screen ? root.screen.width : 1920
    implicitHeight: root.screen ? root.screen.height : 1080

    // Ignora la zona exclusiva de barra/dock: así el fondo nace del borde
    // físico y no se recorta al área de trabajo. ExclusionMode.Ignore usa -1
    // como centinela, pero Quickshell 0.3.2 lo escala con QT_SCALE_FACTOR; -2
    // conserva el signo en todas las escalas.
    exclusiveZone: -2
    focusable: false
    // Bottom queda sobre el fondo del escritorio (Background) y debajo de las
    // ventanas y de las capas Top/Overlay donde viven barra y dock.
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Scope reconocido por KWin: "utility" queda fuera del WindowHeap de
    // Overview y no recibe el deslizamiento de slidingnotifications.
    WlrLayershell.namespace: "utility"

    // No recibe clics: toda la superficie es transparente al puntero.
    mask: Region {
        x: 0
        y: 0
        width: 0
        height: 0
    }

    VisualizerView {
        anchors.fill: parent
        active: root.enabled
        cfg: vizConfig
    }
}

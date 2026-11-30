import QtQuick
import "../../theme"

// Bloque desplegable del panel de Configs rápidas.
//
// El alto y el fundido van de la mano: al abrir, el hueco crece mientras el
// contenido aparece suave; al cerrar, se desvanece y se recoge. La altura
// sale de un único progreso para que las dos cosas no se desincronicen.
Item {
    id: root

    property bool expanded: false
    default property alias content: holder.data

    // 0 = cerrado, 1 = abierto.
    property real progress: root.expanded ? 1 : 0

    // El alto va en los dos: el Column que lo contiene coloca a sus hijos
    // por su tamaño implícito, así que el hueco se recoge sólo si ambos
    // siguen al progreso.
    implicitHeight: holder.implicitHeight * root.progress
    height: holder.implicitHeight * root.progress
    // Invisible sólo cuando ya está recogido: mientras se cierra sigue
    // ocupando su sitio, así el fundido se ve entero.
    visible: root.expanded || root.progress > 0.01
    clip: true
    opacity: root.progress

    Behavior on progress {
        NumberAnimation {
            duration: Theme.durFast
            easing.type: Easing.OutCubic
        }
    }

    Column {
        id: holder
        width: parent.width
        spacing: 8
        opacity: root.progress
        transform: Translate {
            y: (1 - root.progress) * 6
        }
    }
}

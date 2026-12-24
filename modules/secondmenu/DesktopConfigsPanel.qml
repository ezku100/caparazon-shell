import QtQuick
import "../../theme"

/*
  Escritorio KDE — tablero de Pantallas, Teclado y Comportamiento de ventanas.

  Cada tarjeta lee y aplica los ajustes reales de Plasma mediante los
  comandos de integración de KDE: KScreen para los monitores,
  kxkbrc/org.kde.keyboard para la distribución del teclado y kwinrc para el
  enfoque y el centrado de ventanas.
  La categoría vive en el menú secundario con su rail global: aquí no hay
  barra lateral ni otro scroll que el Flickable del panel. Tampoco lleva
  cabecera ni pie propios: las tarjetas miden su contenido y el tablero se
  desplaza con el resto del menú.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Monitores ocupa todo el ancho porque lleva vista previa y controles;
    // debajo, Teclado necesita más sitio que Comportamiento.
    readonly property real columnGap: 10
    readonly property real keyboardWidth: Math.max(260,
        Math.round((width - columnGap) * 0.58))
    readonly property real behaviorWidth: Math.max(180,
        width - columnGap - keyboardWidth)

    Column {
        id: body

        width: root.width
        spacing: 10

        MonitorsPanel {
            width: parent.width
        }

        Row {
            id: lowerRow

            width: parent.width
            height: Math.max(keyboardCard.height, behaviorCard.height)
            spacing: root.columnGap

            KeyboardLayoutPanel {
                id: keyboardCard

                width: root.keyboardWidth
            }

            WindowBehaviorPanel {
                id: behaviorCard

                width: root.behaviorWidth
            }
        }
    }
}

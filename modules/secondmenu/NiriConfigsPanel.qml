import QtQuick
import "../../theme"

/*
  Niri configs — tablero 2×2 de Monitores, Teclado, Ventanas y
  Comportamiento.

  La categoría vive en el menú secundario con su rail global: aquí no hay
  barra lateral ni otro scroll que el Flickable de siempre. Tampoco lleva
  cabecera ni pie propios: el tablero aprovecha todo el alto visible del
  submenú y las alturas de las tarjetas se derivan de él. Monitores y
  Teclado guardan con su botón Aplicar; Ventanas y Comportamiento aplican
  sus ajustes al instante mediante el CLI del sistema.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Columna izquierda (Monitores y Ventanas) más ancha, como en la
    // referencia: acoge las vistas previas y los deslizadores; la derecha
    // (Teclado y Comportamiento) se queda con el resto.
    readonly property real columnGap: 10
    readonly property real leftColumnWidth: Math.max(260,
        Math.round((width - columnGap) * 0.66))
    readonly property real rightColumnWidth: Math.max(180,
        width - columnGap - leftColumnWidth)
    readonly property real rowGap: 8

    // El alto de la tarjeta lo manda el submenú; si la ventana es muy baja
    // se conserva un mínimo legible y el Flickable de la categoría aparece.
    readonly property real boardHeight: Math.max(455, root.height)
    readonly property real topRowHeight: Math.round(
        (root.boardHeight - root.rowGap) * 0.56)
    readonly property real bottomRowHeight:
        root.boardHeight - root.rowGap - root.topRowHeight

    Column {
        id: body

        width: root.width
        spacing: 0

        Row {
            id: board

            width: parent.width
            height: root.boardHeight
            spacing: root.columnGap

            Column {
                id: leftColumn

                width: root.leftColumnWidth
                spacing: root.rowGap

                MonitorsPanel {
                    width: parent.width
                    height: root.topRowHeight
                }

                WindowStylePanel {
                    width: parent.width
                    height: root.bottomRowHeight
                }
            }

            Column {
                id: rightColumn

                width: root.rightColumnWidth
                spacing: root.rowGap

                KeyboardLayoutPanel {
                    width: parent.width
                    height: root.topRowHeight
                }

                WindowBehaviorPanel {
                    width: parent.width
                    height: root.bottomRowHeight
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Tarjeta base del rediseño de Configs.

  La cabecera conserva la propuesta (badge, título y resumen) y el contenido
  se inyecta en una ColumnLayout para que cada tarjeta pueda usar anchors y
  propiedades Layout sin inventar un contenedor distinto en cada bloque.
*/

Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconKind: ""
    // Si no está vacío, pinta un glifo de texto en el badge en lugar del
    // icono vectorial (mismo patrón que RailButton: kanji 猫).
    property string glyph: ""
    // Cabecera opcional: al quitarla el contenido nace del borde superior
    // de la tarjeta. La pestaña Shell la omite porque su propio hero
    // (emblema, versión y estado) hace de cabecera.
    property bool showHeader: true
    property var headerAction: null
    // Ancho de la zona de acción; las tarjetas con selector compacto la
    // estrechan para que el título no pierda sitio.
    property int headerActionWidth: 200
    // Aire vertical entre controles; las tarjetas 2×2 lo estrechan.
    property int contentSpacing: 8

    default property alias content: contentLayout.data

    // La tarjeta puede dejar que el contenido decida su alto: así los
    // desplegables y la retroalimentación no recortan el bloque.
    implicitHeight: (root.showHeader ? 14 + header.height + 8 : 14)
        + contentLayout.implicitHeight + 14

    radius: Theme.radius
    color: "transparent"

    GlassCard {
        anchors.fill: parent
        radius: root.radius
        fill: Theme.chip
    }

    Item {
        id: header

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: 16
            rightMargin: 16
            topMargin: root.showHeader ? 14 : 0
        }
        visible: root.showHeader
        height: root.showHeader ? (headerAction ? 44 : 40) : 0

        Rectangle {
            id: badge

            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            width: 34
            height: 34
            radius: ShellLayout.retroRadius(11)
            color: Theme.m3Primary

            ConfigIcon {
                anchors.centerIn: parent
                visible: root.glyph === ""
                width: 18
                height: 18
                kind: root.iconKind
                color: Theme.m3OnPrimary
            }

            Text {
                anchors.centerIn: parent
                visible: root.glyph !== ""
                text: root.glyph
                color: Theme.m3OnPrimary
                font.family: Theme.fontJP
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
        }

        // El título llega hasta la zona de acción: con ancla derecha el ancho
        // queda definido y el texto elidido se muestra en vez de colapsar.
        Column {
            anchors {
                left: badge.right
                right: actionSlot.left
                rightMargin: 10
                verticalCenter: parent.verticalCenter
                leftMargin: 10
            }
            spacing: 1

            Text {
                width: parent.width
                text: root.title
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 14
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                visible: root.subtitle !== ""
                text: root.subtitle
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        // Acción opcional alineada con el encabezado (selector segmentado,
        // botón, etc.). Se sitúa a la derecha del título y el subtítulo.
        Item {
            id: actionSlot

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
                rightMargin: 4
            }
            width: headerAction ? root.headerActionWidth : 0
            height: headerAction ? 44 : 0
            visible: headerAction !== null

            Loader {
                sourceComponent: headerAction
                anchors.fill: parent
            }
        }
    }

    ColumnLayout {
        id: contentLayout

        anchors {
            left: parent.left
            right: parent.right
            top: header.bottom
            bottom: parent.bottom
            leftMargin: 16
            rightMargin: 16
            // Sin cabecera el contenido respira igual arriba y abajo.
            topMargin: root.showHeader ? 8 : 14
            bottomMargin: 14
        }
        spacing: root.contentSpacing
    }
}

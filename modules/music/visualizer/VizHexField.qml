import QtQuick
import "../../../theme"
import "../../../components"
import "lib/color.js" as VisualizerColor

/*
  Campo de texto para un color #rrggbb del visualizador.

  Los colores personalizados se guardan como cadenas hex en la configuración
  (igual que en Ryoku), pero la UI no lleva ningún color fijo: la muestra
  pinta el valor válido y el resto de la fila sale de Theme/StyledSurface.
  Vacío significa "seguir el color del tema". Acepta #rgb y lo expande.
*/
Item {
    id: root

    property string label: ""
    property string value: ""
    property string placeholderText: "#rrggbb"
    property bool showSwatch: true
    property real labelWidth: 78

    signal committed(string value)

    readonly property bool validValue: VisualizerColor.normalizeHex(root.value) !== ""

    implicitHeight: 30
    height: implicitHeight

    function syncText() {
        if (input && !input.activeFocus)
            input.text = root.value;
    }

    function commitText() {
        if (!input)
            return;
        var raw = input.text.trim();
        if (raw === "") {
            if (root.value !== "")
                root.committed("");
            root.syncText();
            return;
        }
        var normalized = VisualizerColor.normalizeHex(raw);
        if (normalized === "") {
            root.syncText();
            return;
        }
        if (normalized !== root.value)
            root.committed(normalized);
        input.text = normalized;
    }

    onValueChanged: root.syncText()
    Component.onCompleted: input.text = root.value

    Text {
        id: labelText

        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }
        width: root.labelWidth
        text: root.label
        color: Theme.text
        font.family: Theme.fontUI
        font.pixelSize: 11
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    StyledSurface {
        id: surface

        anchors {
            left: labelText.right
            right: parent.right
            leftMargin: 6
            verticalCenter: parent.verticalCenter
        }
        height: 26
        radius: 8
        variant: "internalbg"
        showBorder: true
        borderWidth: 1
        borderColor: input.activeFocus ? Theme.m3Primary : Theme.m3OutlineVariant

        Rectangle {
            id: swatch

            visible: root.showSwatch && root.validValue
            anchors {
                left: parent.left
                leftMargin: 6
                verticalCenter: parent.verticalCenter
            }
            width: 16
            height: 16
            radius: 4
            color: root.validValue ? VisualizerColor.normalizeHex(root.value) : "transparent"
            border.width: 1
            border.color: Theme.m3OutlineVariant
        }

        Text {
            anchors {
                left: swatch.visible ? swatch.right : parent.left
                right: parent.right
                leftMargin: 6
                rightMargin: 6
                verticalCenter: parent.verticalCenter
            }
            visible: input.text.length === 0 && !input.activeFocus
            text: root.placeholderText
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        TextInput {
            id: input

            anchors {
                left: swatch.visible ? swatch.right : parent.left
                right: parent.right
                leftMargin: 6
                rightMargin: 6
                verticalCenter: parent.verticalCenter
            }
            color: Theme.text
            selectionColor: Theme.m3Primary
            selectedTextColor: Theme.surfaceItemColor("primary")
            font.family: Theme.fontUI
            font.pixelSize: 11
            selectByMouse: true
            clip: true
            onEditingFinished: root.commitText()
            // Al perder el foco se confirma lo escrito; nunca se sincroniza
            // antes porque el valor viejo pisaría la edición del usuario.
            onActiveFocusChanged: if (!activeFocus) root.commitText()
        }
    }
}

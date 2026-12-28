import QtQuick
import "../../theme"
import "../../components"

/*
  Entrada numérica compacta con flechas arriba/abajo.

  Se usa para la posición x/y de los monitores. El texto se confirma al
  perder el foco o pulsar Intro; las flechas avanzan de uno en uno y avisan
  con `valueEdited` sin escribir nada por su cuenta.
*/
Rectangle {
    id: root

    property string label: ""
    property int value: 0
    property int minimum: -10000
    property int maximum: 10000
    property bool available: true
    property bool compact: false

    signal valueEdited(int value)

    implicitHeight: root.compact ? 24 : 30
    implicitWidth: root.compact ? 48 : 108
    radius: ShellLayout.retroRadius(root.compact ? 8 : 10)
    color: "transparent"

    GlassCard {
        anchors.fill: parent
        radius: root.radius
        fill: Theme.chipHover
        bevel: 4
    }
    opacity: root.available ? 1 : 0.55

    function updateText() {
        if (field)
            field.text = String(root.value);
    }

    function commitText() {
        if (!field)
            return;
        const parsed = parseInt(String(field.text).trim(), 10);
        if (isNaN(parsed) || parsed < root.minimum || parsed > root.maximum) {
            field.text = String(root.value);
            return;
        }
        field.text = String(parsed);
        if (parsed !== root.value)
            root.valueEdited(parsed);
    }

    function stepBy(delta) {
        const next = Math.max(root.minimum, Math.min(root.maximum, root.value + delta));
        if (next === root.value)
            return;
        // El valor lo actualiza quien escucha (el borrador del panel): no
        // se asigna aquí para no romper el binding de la propiedad.
        field.text = String(next);
        root.valueEdited(next);
    }

    onValueChanged: root.updateText()
    Component.onCompleted: root.updateText()

    Text {
        // En compacto los steppers de posición no llevan etiqueta visible,
        // igual que la referencia; la propiedad se conserva para quien lee.
        visible: !root.compact
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
            leftMargin: 9
        }
        text: root.label
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 11
    }

    TextInput {
        id: field

        anchors {
            left: parent.left
            right: steppers.left
            verticalCenter: parent.verticalCenter
            leftMargin: root.compact ? 4 : 22
            rightMargin: root.compact ? 1 : 2
        }
        horizontalAlignment: root.compact
            ? TextInput.AlignHCenter
            : TextInput.AlignLeft
        text: String(root.value)
        color: Theme.text
        font.family: Theme.fontUI
        font.pixelSize: root.compact ? 10 : 11
        selectByMouse: true
        enabled: root.available
        validator: IntValidator { bottom: root.minimum; top: root.maximum }
        onEditingFinished: root.commitText()
        Keys.onUpPressed: root.stepBy(1)
        Keys.onDownPressed: root.stepBy(-1)
    }

    Item {
        id: steppers

        anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            rightMargin: root.compact ? 2 : 3
        }
        width: root.compact ? 13 : 16

        GlassCard {
            visible: root.compact
            anchors.fill: parent
            anchors.topMargin: 3
            anchors.bottomMargin: 3
            radius: ShellLayout.retroRadius(4)
            fill: Theme.chip
            bevel: 3
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1
            text: "▴"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: root.compact ? 7 : 8
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            text: "▾"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: root.compact ? 7 : 8
        }

        MouseArea {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: parent.height / 2
            enabled: root.available
            cursorShape: Qt.PointingHandCursor
            onClicked: root.stepBy(1)
        }

        MouseArea {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: parent.height / 2
            enabled: root.available
            cursorShape: Qt.PointingHandCursor
            onClicked: root.stepBy(-1)
        }
    }
}

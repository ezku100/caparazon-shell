import QtQuick
import "../../theme"

/*
  Deslizador de ajustes de niri: etiqueta, valor actual y pista arrastrable.

  Mientras se arrastra sólo avisa con `moved` para que la vista previa siga
  el dedo/ratón; al soltar emite `committed` una sola vez, que es cuando el
  panel llama al CLI. Sin controles de Qt: la pista y el asa son rectángulos.
  En compacto todo cabe en una sola línea horizontal, como en la referencia
  de Niri configs: etiqueta a la izquierda, pista en medio y valor a la
  derecha, sobre el fondo de la tarjeta (sin cajas negras).
*/
Item {
    id: root

    property string label: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property string suffix: " px"
    property bool available: true
    // Variante de una línea para tarjetas con poco alto.
    property bool compact: false

    property bool dragging: false
    property real dragValue: 0
    property real pressValue: 0

    readonly property real shownValue: root.dragging ? root.dragValue : root.value
    readonly property real ratio: root.to > root.from
        ? Math.max(0, Math.min(1, (root.shownValue - root.from) / (root.to - root.from)))
        : 0
    readonly property real labelWidth: root.compact ? 60 : 72

    signal moved(real value)
    signal committed(real value)

    implicitHeight: root.compact ? 23 : 34
    height: implicitHeight
    opacity: root.available ? 1 : 0.55

    function snap(value) {
        const clamped = Math.max(root.from, Math.min(root.to, value));
        if (root.step <= 0)
            return clamped;
        return root.from + Math.round((clamped - root.from) / root.step) * root.step;
    }

    function valueAt(x) {
        const xInTrack = track.mapFromItem(root, x, 0).x;
        const usable = track.width;
        if (usable <= 0)
            return root.from;
        const ratio = Math.max(0, Math.min(1, xInTrack / usable));
        return root.snap(root.from + ratio * (root.to - root.from));
    }

    // La fila no compacta conserva la superficie interior; la compacta va
    // directamente sobre la tarjeta, como los deslizadores de la referencia.
    Rectangle {
        visible: !root.compact
        anchors.fill: parent
        radius: ShellLayout.retroRadius(10)
        color: Theme.chipHover
    }

    Text {
        id: labelText

        anchors {
            left: parent.left
            leftMargin: root.compact ? 0 : 10
            verticalCenter: parent.verticalCenter
        }
        width: root.labelWidth
        text: root.label
        color: Theme.text
        font.family: Theme.fontUI
        font.pixelSize: root.compact ? 11 : 12
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    Text {
        id: valueText

        anchors {
            right: parent.right
            rightMargin: root.compact ? 0 : 10
            verticalCenter: parent.verticalCenter
        }
        text: Math.round(root.shownValue) + root.suffix
        color: Theme.text
        font.family: Theme.fontUI
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: track

        anchors {
            left: labelText.right
            right: valueText.left
            leftMargin: root.compact ? 8 : 8
            rightMargin: root.compact ? 8 : 8
            verticalCenter: parent.verticalCenter
        }
        height: root.compact ? 4 : 6
        radius: ShellLayout.retroRadius(height / 2)
        color: Theme.m3OutlineVariant

        // Pista activa y asa en el tono de énfasis del tema, también en
        // compacto; sin borde neutro.
        Rectangle {
            width: Math.max(0, Math.min(parent.width, root.ratio * parent.width))
            height: parent.height
            radius: parent.radius
            color: Theme.m3Primary
        }

        Rectangle {
            width: root.compact ? 12 : 14
            height: width
            radius: ShellLayout.retroRadius(width / 2)
            y: (parent.height - height) / 2
            x: Math.max(0, Math.min(parent.width - width,
                root.ratio * parent.width - width / 2))
            color: Theme.m3Primary
            border.width: 2
            border.color: Theme.chip
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.available
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        onPressed: function(mouse) {
            root.pressValue = root.value;
            root.dragging = true;
            root.dragValue = root.valueAt(mouse.x);
            root.moved(root.dragValue);
        }

        onPositionChanged: function(mouse) {
            if (!root.dragging)
                return;
            root.dragValue = root.valueAt(mouse.x);
            root.moved(root.dragValue);
        }

        onReleased: {
            if (!root.dragging)
                return;
            const finalValue = root.dragValue;
            root.dragging = false;
            if (finalValue !== root.pressValue)
                root.committed(finalValue);
        }

        onCanceled: root.dragging = false
    }
}

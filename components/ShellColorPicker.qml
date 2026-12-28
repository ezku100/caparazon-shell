import QtQuick
import QtQuick.Layouts
import "../theme"

/*
  Selector de color propio dentro de la propia ventana del panel.

  Sustituye al ColorDialog nativo de QtQuick.Dialogs, que en la shell nacía
  como una ventana aparte sin tema y podía quedar detrás del panel. Este
  selector se pinta sobre el panel con los tokens de Theme y respeta la
  forma de la shell (Caparazón, Cápsula y Retro).

  Uso:
    ShellColorPicker {
        id: picker
        anchors.fill: parent
        title: "Color del filo"
        onAccepted: (hex) => ...
    }
    picker.open("#d0bcff");

  Se elige el color con el cuadrado saturación/valor y la barra de tono, o
  escribiendo un hexadecimal (#rrggbb). Al aceptar emite `accepted(hex)` y
  al cancelar (botón, fondo o Escape) emite `cancelled()`.
*/
Item {
    id: root

    property string title: "Color"
    property bool opened: false
    property color initialColor: "#ffffff"

    // Estado HSV interno del selector (tono en grados 0..360).
    property real hue: 0
    property real sat: 0
    property real val: 0

    readonly property color chosen:
        Qt.hsva(root.hue / 360, root.sat, root.val, 1)
    readonly property string hexCode: root.hexOf(root.chosen)

    signal accepted(string hex)
    signal cancelled()

    visible: opacity > 0
    opacity: root.opened ? 1 : 0
    focus: root.opened
    z: 1000

    Behavior on opacity {
        NumberAnimation { duration: Theme.durFast }
    }

    function hexOf(color) {
        function part(value) {
            const n = Math.round(Math.max(0, Math.min(1, value)) * 255);
            const s = n.toString(16);
            return s.length < 2 ? "0" + s : s;
        }
        return "#" + part(color.r) + part(color.g) + part(color.b);
    }

    function open(value) {
        root.initialColor = (value === undefined || value === null
            || String(value) === "") ? "#ffffff" : value;
        const color = root.initialColor;
        const h = color.hsvHue;
        root.hue = h < 0 ? 0 : h * 360;
        root.sat = color.hsvSaturation;
        root.val = color.hsvValue;
        hexField.text = root.hexCode;
        root.opened = true;
        root.forceActiveFocus();
    }

    function accept() {
        const hex = root.hexCode;
        root.opened = false;
        root.accepted(hex);
    }

    function cancel() {
        root.opened = false;
        root.cancelled();
    }

    function setSV(x, y) {
        const w = Math.max(1, svArea.width);
        const h = Math.max(1, svArea.height);
        root.sat = Math.max(0, Math.min(1, x / w));
        root.val = 1 - Math.max(0, Math.min(1, y / h));
    }

    function setHue(x) {
        const w = Math.max(1, hueArea.width);
        const ratio = Math.max(0, Math.min(1, x / w));
        root.hue = Math.min(359.99, ratio * 360);
    }

    function applyHex(value) {
        let raw = String(value).trim().replace(/^#/, "");
        if (raw.length === 3) {
            raw = raw.charAt(0) + raw.charAt(0)
                + raw.charAt(1) + raw.charAt(1)
                + raw.charAt(2) + raw.charAt(2);
        }
        if (!/^[0-9a-fA-F]{6}$/.test(raw)) {
            hexField.text = root.hexCode;
            return;
        }
        const r = parseInt(raw.slice(0, 2), 16) / 255;
        const g = parseInt(raw.slice(2, 4), 16) / 255;
        const b = parseInt(raw.slice(4, 6), 16) / 255;
        const high = Math.max(r, g, b);
        const low = Math.min(r, g, b);
        const delta = high - low;
        root.val = high;
        root.sat = high === 0 ? 0 : delta / high;
        if (delta > 0) {
            let h;
            if (high === r)
                h = 60 * (((g - b) / delta) % 6);
            else if (high === g)
                h = 60 * ((b - r) / delta + 2);
            else
                h = 60 * ((r - g) / delta + 4);
            if (h < 0)
                h += 360;
            root.hue = h;
        }
        hexField.text = root.hexCode;
    }

    Keys.onEscapePressed: root.cancel()

    // Fondo atenuado: un clic fuera de la tarjeta cancela.
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.45

        MouseArea {
            anchors.fill: parent
            onClicked: root.cancel()
            onWheel: (wheel) => wheel.accepted = true
        }
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 280)
        height: cardColumn.implicitHeight + 28
        radius: Theme.radius
        color: "transparent"

        // Evita que un clic o la rueda en una zona vacía de la tarjeta
        // atraviesen hasta el fondo atenuado o al Flickable del panel.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: (mouse) => { mouse.accepted = true }
            onWheel: (wheel) => wheel.accepted = true
        }

        GlassCard {
            anchors.fill: parent
            radius: parent.radius
            fill: Theme.chip
        }

        ColumnLayout {
            id: cardColumn

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 16
                rightMargin: 16
                topMargin: 14
            }
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: root.title
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            // Cuadrado saturación (eje X) / valor (eje Y).
            Rectangle {
                id: svArea

                Layout.fillWidth: true
                Layout.preferredHeight: 136
                radius: ShellLayout.retroRadius(10)
                clip: true
                color: Qt.hsva(root.hue / 360, 1, 1, 1)

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ffffffff" }
                        GradientStop { position: 1.0; color: "#00ffffff" }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#00000000" }
                        GradientStop { position: 1.0; color: "#ff000000" }
                    }
                }

                Rectangle {
                    width: 14
                    height: 14
                    radius: ShellLayout.retroRadius(7)
                    x: Math.max(1, Math.min(svArea.width - width - 1,
                        root.sat * svArea.width - width / 2))
                    y: Math.max(1, Math.min(svArea.height - height - 1,
                        (1 - root.val) * svArea.height - height / 2))
                    color: "transparent"
                    border.width: 2
                    border.color: "#ffffff"

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -1
                        radius: ShellLayout.retroRadius(8)
                        color: "transparent"
                        border.width: 1
                        border.color: "#88000000"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.CrossCursor
                    onPressed: (mouse) => root.setSV(mouse.x, mouse.y)
                    onPositionChanged: (mouse) => {
                        if (pressed)
                            root.setSV(mouse.x, mouse.y);
                    }
                }
            }

            // Barra de tono (0–360°).
            Item {
                id: hueArea

                Layout.fillWidth: true
                Layout.preferredHeight: 16

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 10
                    radius: ShellLayout.retroRadius(5)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ff0000" }
                        GradientStop { position: 0.1667; color: "#ffff00" }
                        GradientStop { position: 0.3333; color: "#00ff00" }
                        GradientStop { position: 0.5; color: "#00ffff" }
                        GradientStop { position: 0.6667; color: "#0000ff" }
                        GradientStop { position: 0.8333; color: "#ff00ff" }
                        GradientStop { position: 1.0; color: "#ff0000" }
                    }
                }

                Rectangle {
                    width: 16
                    height: 16
                    radius: ShellLayout.retroRadius(8)
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(hueArea.width - width,
                        root.hue / 360 * hueArea.width - width / 2))
                    color: Qt.hsva(root.hue / 360, 1, 1, 1)
                    border.width: 2
                    border.color: Theme.text
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: (mouse) => root.setHue(mouse.x)
                    onPositionChanged: (mouse) => {
                        if (pressed)
                            root.setHue(mouse.x);
                    }
                }
            }

            // Muestra del color elegido y su hexadecimal editable.
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 28
                    radius: ShellLayout.retroRadius(8)
                    color: root.chosen
                    border.width: 1
                    border.color: Theme.m3OutlineVariant
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: ShellLayout.retroRadius(8)
                    color: Theme.chipHover
                    border.width: 1
                    border.color: Theme.m3OutlineVariant

                    TextInput {
                        id: hexField

                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        horizontalAlignment: TextInput.AlignHCenter
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        selectByMouse: true
                        maximumLength: 7
                        onEditingFinished: root.applyHex(hexField.text)
                        Keys.onEscapePressed: root.cancel()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: ShellLayout.retroRadius(10)
                    color: Theme.chipHover

                    Text {
                        anchors.centerIn: parent
                        text: "Cancelar"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cancel()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: ShellLayout.retroRadius(10)
                    color: Theme.m3Primary

                    Text {
                        anchors.centerIn: parent
                        text: "Aceptar"
                        color: Theme.m3OnPrimary
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.accept()
                    }
                }
            }
        }
    }
}

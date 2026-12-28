import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

/*
  Tarjeta de Ventanas de Niri configs.

  Redondeo, separación y borde se aplican al instante con
  `caparazon-wm window-style --set`; la vista previa usa esos mismos
  valores. El borde automático sigue el acento que publica accent-theme:
  el CLI sólo escribe un snippet posterior con anchura y, si se apaga el
  automático, un color fijo para no pisar el acento.
*/
Item {
    id: root

    property int cornerRadius: 12
    property int gaps: 16
    property int borderWidth: 2
    property bool borderAuto: true
    property string borderColor: ""
    property string pendingAssignment: ""
    property string errorMessage: ""
    property bool applying: false
    property bool keepErrorOnLoad: false

    readonly property string previewBorderColor: root.borderAuto
        ? root.hexColor(Theme.m3Primary)
        : (root.borderColor.length > 0
            ? root.borderColor
            : root.hexColor(Theme.m3Primary))

    implicitWidth: 300
    implicitHeight: card.implicitHeight
    height: implicitHeight
    // La lista de color se abre hacia arriba sobre la tarjeta vecina.
    z: borderColorDropdown.open ? 30 : 0

    Component.onCompleted: load.running = true

    function applyState(payload) {
        let data = null;
        try {
            data = JSON.parse(String(payload || ""));
        } catch (error) {
            root.errorMessage = "No se pudo leer el estilo de ventanas";
            return;
        }
        if (!data)
            return;
        const keptError = root.keepErrorOnLoad ? root.errorMessage : "";
        root.keepErrorOnLoad = false;
        if (data.error && String(data.error).length > 0) {
            root.errorMessage = String(data.error);
            return;
        }
        root.cornerRadius = Number(data.cornerRadius) || 0;
        root.gaps = Number(data.gaps) || 0;
        root.borderWidth = Number(data.borderWidth) || 0;
        root.borderAuto = data.borderAuto !== false;
        root.borderColor = String(data.borderColor || "");
        root.errorMessage = keptError;
    }

    function sendStyle(assignment) {
        if (root.applying)
            return;
        root.pendingAssignment = assignment;
        root.errorMessage = "";
        root.applying = true;
        apply.command = ["caparazon-wm", "window-style", "--set", assignment];
        apply.running = true;
    }

    function setCornerRadiusPreview(value) {
        root.cornerRadius = Math.round(value);
    }

    function setGapsPreview(value) {
        root.gaps = Math.round(value);
    }

    function setBorderWidthPreview(value) {
        root.borderWidth = Math.round(value);
    }

    function hexColor(value) {
        function channel(part) {
            const hex = Math.round(
                Math.max(0, Math.min(1, part)) * 255
            ).toString(16);
            return hex.length < 2 ? "0" + hex : hex;
        }
        return "#" + channel(value.r) + channel(value.g) + channel(value.b);
    }

    function borderColorChoices() {
        const primary = root.hexColor(Theme.m3Primary);
        const secondary = root.hexColor(Theme.m3Secondary);
        const tertiary = root.hexColor(Theme.m3Tertiary);
        const error = root.hexColor(Theme.m3Error);
        const light = root.hexColor(Theme.text);
        const choices = [
            { key: "auto", label: "Automático", swatch: primary },
            { key: primary, label: "Acento", swatch: primary },
            { key: secondary, label: "Secundario", swatch: secondary },
            { key: tertiary, label: "Terciario", swatch: tertiary },
            { key: error, label: "Error", swatch: error },
            { key: light, label: "Claro", swatch: light }
        ];
        if (!root.borderAuto && root.borderColor.length > 0) {
            const current = root.borderColor.toLowerCase();
            let listed = false;
            for (let i = 0; i < choices.length; i++) {
                if (choices[i].key === current)
                    listed = true;
            }
            if (!listed) {
                choices.push({
                    key: current,
                    label: "Personalizado",
                    swatch: root.borderColor
                });
            }
        }
        return choices;
    }

    function borderColorValue() {
        if (root.borderAuto)
            return "auto";
        return root.borderColor.length > 0
            ? root.borderColor.toLowerCase()
            : root.hexColor(Theme.m3Primary);
    }

    function chooseBorderColor(key) {
        if (root.applying)
            return;
        if (key === "auto") {
            if (root.borderAuto)
                return;
            root.borderAuto = true;
            root.borderColor = "";
            root.sendStyle("borderAuto=true");
            return;
        }
        if (!root.borderAuto
                && root.borderColor.toLowerCase() === String(key).toLowerCase())
            return;
        root.borderAuto = false;
        root.borderColor = String(key);
        root.sendStyle("borderColor=" + String(key));
    }

    ConfigCard {
        id: card

        width: parent.width
        height: parent.height
        title: "Ventanas"
        iconKind: "window"
        contentSpacing: 0

        // Vista previa a la izquierda con degradado de acentos del tema y
        // controles en una columna a la derecha, con los deslizadores en una
        // sola línea como la imagen.
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Rectangle {
                id: preview

                Layout.preferredWidth: 132
                Layout.fillHeight: true
                radius: ShellLayout.retroRadius(10)
                clip: true
                // Fondo degradado con acentos del tema, como la referencia;
                // las ventanas descansan encima con relleno no negro.
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop {
                        position: 0.0
                        color: Theme.m3Primary
                    }
                    GradientStop {
                        position: 1.0
                        color: Theme.m3Secondary
                    }
                }

                Row {
                    id: mockRow

                    anchors.centerIn: parent
                    spacing: Math.max(2, Math.min(6, Math.round(root.gaps / 4)))

                    Repeater {
                        model: [true, false]

                        delegate: Rectangle {
                            id: mockWindow

                            required property var modelData
                            readonly property bool activeWindow: modelData === true
                            readonly property real mockRadius: Math.max(0,
                                Math.min(12, Math.round(root.cornerRadius * 0.7)))

                            width: Math.max(24, (preview.width - 26
                                - mockRow.spacing) / 2)
                            height: Math.max(40, preview.height - 26)
                            radius: mockRadius
                            color: Theme.chip
                            border.width: mockWindow.activeWindow
                                ? Math.max(1, Math.min(4, root.borderWidth))
                                : 0
                            border.color: mockWindow.activeWindow
                                ? root.previewBorderColor
                                : "transparent"

                            Rectangle {
                                anchors {
                                    left: parent.left
                                    top: parent.top
                                    leftMargin: 5
                                    topMargin: 4
                                }
                                width: parent.width * 0.42
                                height: 4
                                radius: ShellLayout.retroRadius(2)
                                color: mockWindow.activeWindow
                                    ? root.previewBorderColor
                                    : Theme.textDim
                                opacity: 0.75
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                // La columna de controles ocupa el mismo alto que la vista
                // previa y reparte el aire entre sus cuatro filas.
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                SettingSlider {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    compact: true
                    label: "Redondeo"
                    value: root.cornerRadius
                    from: 0
                    to: 32
                    step: 1
                    suffix: " px"
                    available: !root.applying
                    onMoved: (value) => root.setCornerRadiusPreview(value)
                    onCommitted: (value) => root.sendStyle("cornerRadius=" + Math.round(value))
                }

                SettingSlider {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    compact: true
                    label: "Separación"
                    value: root.gaps
                    from: 0
                    to: 64
                    step: 1
                    suffix: " px"
                    available: !root.applying
                    onMoved: (value) => root.setGapsPreview(value)
                    onCommitted: (value) => root.sendStyle("gaps=" + Math.round(value))
                }

                SettingSlider {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    compact: true
                    label: "Borde"
                    value: root.borderWidth
                    from: 0
                    to: 12
                    step: 1
                    suffix: " px"
                    available: !root.applying
                    onMoved: (value) => root.setBorderWidthPreview(value)
                    onCommitted: (value) => root.sendStyle("borderWidth=" + Math.round(value))
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 96
                        text: "Color del borde"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    DropdownChoice {
                        id: borderColorDropdown

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        compact: true
                        opensUpward: true
                        options: root.borderColorChoices()
                        value: root.borderColorValue()
                        placeholder: "Automático"
                        available: !root.applying
                        onPicked: (key) => root.chooseBorderColor(key)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.errorMessage.length > 0
                    text: root.errorMessage
                    color: Theme.m3Error
                    font.family: Theme.fontUI
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
            }
        }
    }

    Process {
        id: load

        command: ["caparazon-wm", "window-style"]

        stdout: StdioCollector {
            onStreamFinished: root.applyState(text)
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.errorMessage = message;
            }
        }
    }

    Process {
        id: apply

        command: ["caparazon-wm", "window-style", "--set"]

        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.errorMessage = message;
            }
        }

        onExited: (exitCode) => {
            root.applying = false;
            if (exitCode === 0) {
                root.errorMessage = "";
                if (root.pendingAssignment.indexOf("borderAuto=") === 0
                        || root.pendingAssignment.indexOf("borderColor=") === 0) {
                    root.keepErrorOnLoad = false;
                    load.running = true;
                }
            } else {
                if (root.errorMessage.length === 0)
                    root.errorMessage = "No se pudo aplicar el ajuste de ventanas";
                root.keepErrorOnLoad = true;
                load.running = true;
            }
        }
    }
}

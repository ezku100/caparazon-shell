import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

/*
  Tarjeta de Monitores de Niri configs.

  La cabecera resume cuántas salidas hay y cuál es la principal; el
  selector numerado de la derecha y las miniaturas de la vista previa
  eligen qué monitor se edita. Todo se aplica de una vez con el botón
  Aplicar mediante `caparazon-wm monitors --apply`.
*/
Item {
    id: root

    property var outputs: []
    property var draft: ({})
    property string selectedName: ""
    property string primaryName: ""
    property string pendingJson: ""
    property string errorMessage: ""
    property string noticeMessage: ""
    property bool applying: false

    implicitWidth: 300
    implicitHeight: card.implicitHeight
    height: implicitHeight
    // El menú flotante sale de la tarjeta; el panel entero sube de capa
    // para que no lo tape la tarjeta vecina de abajo.
    z: resolutionDropdown.open ? 30 : 0

    Component.onCompleted: load.running = true

    function applyState(payload) {
        let data = null;
        try {
            data = JSON.parse(String(payload || ""));
        } catch (error) {
            root.errorMessage = "No se pudo leer el estado de monitores";
            return;
        }
        if (!data)
            return;
        if (data.error && String(data.error).length > 0) {
            root.errorMessage = String(data.error);
            root.outputs = [];
            root.draft = ({});
            root.selectedName = "";
            root.primaryName = "";
            return;
        }
        root.outputs = Array.isArray(data.outputs) ? data.outputs : [];
        const previousSelection = root.selectedName;
        const next = ({});
        let primary = "";
        for (let index = 0; index < root.outputs.length; index++) {
            const output = root.outputs[index];
            next[output.name] = {
                mode: output.mode || "",
                transform: output.transform || "normal",
                x: output.x || 0,
                y: output.y || 0
            };
            if (output.primary && !primary)
                primary = output.name;
        }
        root.draft = next;
        root.primaryName = primary || (root.outputs.length > 0 ? root.outputs[0].name : "");
        root.selectedName = next[previousSelection] ? previousSelection : root.primaryName;
        root.errorMessage = "";
        root.noticeMessage = data.configured
            ? root.noticeMessage
            : "La configuración de monitores aún no existe.";
    }

    function selectedOutput() {
        for (let index = 0; index < root.outputs.length; index++) {
            if (root.outputs[index].name === root.selectedName)
                return root.outputs[index];
        }
        return null;
    }

    function selectedDraft() {
        if (!root.selectedName || !root.draft)
            return null;
        return root.draft[root.selectedName] || null;
    }

    function selectedModeLabel() {
        const draft = root.selectedDraft();
        if (draft && draft.mode)
            return draft.mode;
        const output = root.selectedOutput();
        if (output && output.mode)
            return output.mode;
        return "";
    }

    function selectedModeOptions() {
        const output = root.selectedOutput();
        if (!output || !Array.isArray(output.modes))
            return [];
        return output.modes.map((mode) => ({
            key: mode.label,
            label: mode.label
        }));
    }

    function transformKey(value) {
        if (value === "90" || value === "flipped-90")
            return "90";
        if (value === "180" || value === "flipped-180")
            return "180";
        if (value === "270" || value === "flipped-270")
            return "270";
        return "normal";
    }

    function transformFor(name) {
        const draft = root.draft ? root.draft[name] : null;
        if (draft && draft.transform)
            return root.transformKey(draft.transform);
        for (let index = 0; index < root.outputs.length; index++) {
            if (root.outputs[index].name === name)
                return root.transformKey(root.outputs[index].transform);
        }
        return "normal";
    }

    function selectOutput(name) {
        if (root.applying || !name || !root.draft[name])
            return;
        root.selectedName = name;
        root.errorMessage = "";
    }

    function patchSelected(changes) {
        const name = root.selectedName;
        if (!name || !root.draft[name])
            return;
        const next = JSON.parse(JSON.stringify(root.draft));
        for (const key in changes) {
            if (Object.prototype.hasOwnProperty.call(changes, key))
                next[name][key] = changes[key];
        }
        root.draft = next;
        root.errorMessage = "";
        root.noticeMessage = "";
    }

    function choosePrimary() {
        if (!root.selectedName || root.applying
                || root.primaryName === root.selectedName)
            return;
        root.primaryName = root.selectedName;
        root.errorMessage = "";
        root.noticeMessage = "Principal marcado; aplica para guardarlo.";
    }

    function prepareApply() {
        if (!root.primaryName || root.applying)
            return;
        const items = [];
        for (let index = 0; index < root.outputs.length; index++) {
            const name = root.outputs[index].name;
            const value = root.draft[name];
            if (!value)
                continue;
            items.push({
                name: name,
                mode: value.mode,
                transform: value.transform,
                x: value.x,
                y: value.y
            });
        }
        root.pendingJson = JSON.stringify({
            primary: root.primaryName,
            outputs: items
        });
        root.errorMessage = "";
        root.noticeMessage = "";
        root.applying = true;
        apply.running = true;
    }

    ConfigCard {
        id: card

        width: parent.width
        height: parent.height
        title: "Monitores"
        iconKind: "monitor"
        headerAction: root.outputs.length > 0 ? monitorPill : null
        headerActionWidth: 118
        contentSpacing: 3

        // Vista previa a la izquierda y controles a la derecha, como en la
        // referencia. Ambos ocupan el alto disponible de la tarjeta; la vista
        // previa usa tonos de superficie del tema (nunca negro puro).
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Rectangle {
                id: previewBox

                Layout.preferredWidth: 132
                Layout.minimumWidth: 96
                Layout.fillHeight: true
                radius: ShellLayout.retroRadius(10)
                // Algo más oscuro que la tarjeta (nunca negro puro).
                color: Qt.darker(Theme.chip, 1.45)
                clip: true

                Text {
                    anchors.centerIn: parent
                    visible: root.outputs.length === 0
                    text: root.errorMessage.length > 0
                        ? "—"
                        : "Buscando monitores…"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: root.outputs

                        delegate: Rectangle {
                            id: thumbnail

                            required property var modelData
                            required property int index

                            readonly property bool selected:
                                modelData.name === root.selectedName
                            readonly property bool primary:
                                modelData.name === root.primaryName
                            readonly property int total:
                                Math.max(1, root.outputs.length)
                            readonly property real slotWidth:
                                (previewBox.width - 16 - (total - 1) * 6)
                                    / total
                            // La miniatura refleja la rotación del borrador:
                            // 90°/270° la dibujan en vertical.
                            readonly property string rotation:
                                root.transformFor(modelData.name)
                            readonly property bool portrait:
                                rotation === "90" || rotation === "270"
                            readonly property real landscapeWidth:
                                Math.max(24, Math.min(64, slotWidth))
                            readonly property real landscapeHeight:
                                Math.max(22, Math.min(32,
                                    previewBox.height * 0.2))

                            Layout.preferredWidth: portrait
                                ? landscapeHeight
                                : landscapeWidth
                            Layout.preferredHeight: portrait
                                ? landscapeWidth
                                : landscapeHeight
                            Layout.alignment: Qt.AlignVCenter
                            radius: ShellLayout.retroRadius(6)
                            color: Theme.chipHover
                            border.width: selected ? 2 : 0
                            border.color: selected
                                ? Theme.m3Primary
                                : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: thumbnail.border.width
                                radius: Math.max(0,
                                    parent.radius - thumbnail.border.width)
                                visible: thumbnail.selected
                                color: Theme.m3Primary
                                opacity: 0.32
                            }

                            Text {
                                anchors.centerIn: parent
                                text: String(thumbnail.index + 1)
                                color: thumbnail.selected
                                    ? Theme.text
                                    : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            Text {
                                anchors {
                                    right: parent.right
                                    top: parent.top
                                    margins: 3
                                }
                                visible: thumbnail.primary
                                text: "★"
                                color: thumbnail.selected
                                    ? Theme.m3Primary
                                    : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 8
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectOutput(thumbnail.modelData.name)
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 5

                SettingSwitch {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 26
                    compact: true
                    label: "Monitor principal"
                    value: root.primaryName.length > 0
                        && root.primaryName === root.selectedName
                    available: root.outputs.length > 0 && !root.applying
                    onToggled: root.choosePrimary()
                }

                DropdownChoice {
                    id: resolutionDropdown

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 26
                    compact: true
                    options: root.selectedModeOptions()
                    value: root.selectedModeLabel()
                    placeholder: "Sin modos"
                    available: root.outputs.length > 0 && !root.applying
                    onPicked: (key) => root.patchSelected({ mode: key })
                }

                SegmentedChoice {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 26
                    compact: true
                    enabled: root.outputs.length > 0 && !root.applying
                    options: [
                        { key: "normal", label: "Normal" },
                        { key: "90", label: "90°" },
                        { key: "180", label: "180°" },
                        { key: "270", label: "270°" }
                    ]
                    value: root.selectedDraft()
                        ? root.transformKey(root.selectedDraft().transform)
                        : "normal"
                    onPicked: (key) => root.patchSelected({ transform: key })
                }

                RowLayout {
                    id: positionRow

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 26
                    spacing: 5

                    StepperInput {
                        id: xInput

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 44
                        compact: true
                        label: "x"
                        value: root.selectedDraft() ? root.selectedDraft().x : 0
                        available: root.outputs.length > 0 && !root.applying
                        onValueEdited: (value) => root.patchSelected({ x: value })
                    }

                    StepperInput {
                        id: yInput

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 44
                        compact: true
                        label: "y"
                        value: root.selectedDraft() ? root.selectedDraft().y : 0
                        available: root.outputs.length > 0 && !root.applying
                        onValueEdited: (value) => root.patchSelected({ y: value })
                    }

                    Rectangle {
                        id: applyButton

                        readonly property bool canApply:
                            root.outputs.length > 0 && !root.applying

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 92
                        radius: ShellLayout.retroRadius(8)
                        color: applyButton.canApply
                            ? Theme.m3Primary
                            : Theme.chipHover

                        Text {
                            anchors.centerIn: parent
                            text: root.applying ? "Aplicando…" : "Aplicar"
                            color: applyButton.canApply
                                ? Theme.m3OnPrimary
                                : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: applyButton.canApply
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.prepareApply()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.errorMessage.length > 0
                        || root.noticeMessage.length > 0
                    text: root.errorMessage.length > 0
                        ? root.errorMessage
                        : root.noticeMessage
                    color: root.errorMessage.length > 0
                        ? Theme.m3Error
                        : Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
            }
        }
    }

    Component {
        id: monitorPill

        Row {
            anchors.fill: parent
            anchors.topMargin: 11
            anchors.bottomMargin: 11
            spacing: 4

            Repeater {
                model: root.outputs

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool selected:
                        modelData.name === root.selectedName
                    readonly property bool primary:
                        modelData.name === root.primaryName
                    readonly property int total: Math.max(1, root.outputs.length)

                    width: (parent.width - (total - 1) * 4) / total
                    height: parent.height
                    radius: ShellLayout.retroRadius(9)
                    color: selected ? Theme.m3Primary : Theme.chipHover

                    Text {
                        anchors.centerIn: parent
                        text: String(index + 1) + (primary ? " ★" : "")
                        color: selected ? Theme.m3OnPrimary : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectOutput(modelData.name)
                    }
                }
            }
        }
    }

    Process {
        id: load

        command: ["caparazon-wm", "monitors"]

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

        command: ["caparazon-wm", "monitors", "--apply", root.pendingJson]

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
                root.noticeMessage = "Configuración aplicada.";
                load.running = true;
                ShellLayout.refreshPrimary();
            } else if (root.errorMessage.length === 0) {
                root.errorMessage = "No se pudo aplicar la configuración";
            }
        }
    }
}

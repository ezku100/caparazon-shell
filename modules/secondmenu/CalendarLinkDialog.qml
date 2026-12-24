import Quickshell
import Quickshell.Io
import QtQuick
import "../../theme"
import "../../components"

// Diálogo para vincular, renombrar, recolorear y quitar calendarios de Google.
// Vive dentro de la categoría Calendario (no es una ventana aparte) y habla con
// caparazon-gcal, que es el único dueño de la URL secreta.
Item {
    id: root

    property var calendars: []
    property bool opened: false
    property string statusText: ""
    property bool busy: false

    signal closed()
    signal changed()

    // Paleta de identidad de Google: son datos de color de calendario que
    // viajan a caparazon-gcal (no chrome de la shell); el resto del diálogo usa
    // los tokens de Theme.
    readonly property var palette: [
        "#4285F4", "#EA4335", "#FBBC05", "#34A853",
        "#A142F4", "#24C1E0", "#FF6D01", "#E91E63"
    ]

    property string pendingColor: root.palette[0]
    property string pendingId: ""
    property string pendingMessage: ""

    readonly property string activeColor: root.colorOfPending()

    function colorOfPending() {
        for (let i = 0; i < root.calendars.length; i++) {
            if (root.calendars[i].id === root.pendingId)
                return String(root.calendars[i].color);
        }
        return root.pendingColor;
    }

    function close() {
        root.opened = false;
        root.statusText = "";
        root.pendingId = "";
        root.closed();
    }

    function runScript(args, message) {
        root.busy = true;
        root.statusText = "";
        root.pendingMessage = message;
        runner.command = ["caparazon-gcal"].concat(args);
        runner.running = true;
    }

    function saveNew() {
        if (urlField.text.length === 0) {
            root.statusText = "Pega la dirección iCal de tu calendario";
            return;
        }
        const args = ["set-url", urlField.text];
        if (nameField.text.length > 0)
            args.push("--name", nameField.text);
        args.push("--color", root.pendingColor);
        root.runScript(args, "Calendario vinculado");
    }

    function toggleEnabled(calendar) {
        root.runScript(
            ["set-enabled", calendar.id, calendar.enabled ? "false" : "true"],
            calendar.enabled ? "Calendario desactivado" : "Calendario activado"
        );
    }

    function removeCalendar(calendar) {
        root.runScript(["remove", calendar.id], "Calendario quitado");
    }

    function pickColor(color) {
        root.pendingColor = color;
        if (root.pendingId.length > 0) {
            root.runScript(
                ["set-color", root.pendingId, color], "Color actualizado");
            root.pendingId = "";
        }
    }

    Rectangle {
        anchors.fill: parent
        // Velo del modal: el color de sombra del perfil activo con la misma
        // opacidad que el scrim anterior, sin negro fijo.
        color: Qt.alpha(Theme.shadowColor, 0.66)
        opacity: root.opened ? 1 : 0
        visible: root.opened || opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutQuart }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    StyledSurface {
        id: card
        anchors.centerIn: parent
        width: 380
        height: Math.min(520, Math.max(320, contentColumn.implicitHeight + 32))
        radius: 20
        variant: "popup"
        showBorder: true
        opacity: root.opened ? 1 : 0
        visible: root.opened || opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutQuart }
        }

        // Absorbe los clics dentro de la tarjeta: sin esto caen al overlay y la
        // cierran al pulsar cualquier espacio vacío.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
        }

        Column {
            id: contentColumn
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            Item {
                id: header
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Vincular calendarios"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                StyledSurface {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    radius: 10
                    variant: closeHover.hovered ? "focus" : "chip"
                    showBorder: false

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                    }

                    HoverHandler {
                        id: closeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            ListView {
                id: calendarList
                width: parent.width
                height: Math.min(contentHeight, 130)
                clip: true
                model: root.calendars
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    required property var modelData
                    width: calendarList.width
                    height: 26

                    Rectangle {
                        id: swatch
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: modelData.color
                        border.width: root.pendingId === modelData.id ? 2 : 0
                        border.color: Theme.text

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onClicked: root.pendingId = modelData.id
                        }
                    }

                    TextInput {
                        id: nameInput
                        anchors.left: swatch.right
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 130
                        clip: true
                        text: modelData.name
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        selectByMouse: true
                        onEditingFinished: {
                            if (text !== modelData.name)
                                root.runScript(
                                    ["set-name", modelData.id, text],
                                    "Nombre actualizado");
                        }
                    }

                    Text {
                        anchors.left: nameInput.right
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.ical_tail
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 9
                    }

                    Text {
                        anchors.right: removeLabel.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.enabled ? "activo" : "inactivo"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 9

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.toggleEnabled(modelData)
                        }
                    }

                    Text {
                        id: removeLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Quitar"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 9

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.removeCalendar(modelData)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hairline
            }

            Text {
                text: "Nuevo calendario"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: nameField.text.length === 0
                    text: "Nombre (opcional)"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                }

                TextInput {
                    id: nameField
                    anchors.fill: parent
                    clip: true
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    selectByMouse: true
                }
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: urlField.text.length === 0
                    text: "Dirección iCal"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                }

                TextInput {
                    id: urlField
                    anchors.fill: parent
                    clip: true
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    selectByMouse: true
                }
            }

            Row {
                spacing: 8

                StyledSurface {
                    radius: 8
                    variant: pasteHover.hovered ? "focus" : "chip"
                    showBorder: false
                    width: pasteLabel.implicitWidth + 16
                    height: 26

                    Text {
                        id: pasteLabel
                        anchors.centerIn: parent
                        text: "Pegar"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                    }

                    HoverHandler {
                        id: pasteHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: paste.running = true
                    }
                }

                StyledSurface {
                    radius: 8
                    variant: saveHover.hovered ? "primaryFocus" : "primary"
                    showBorder: false
                    width: saveLabel.implicitWidth + 18
                    height: 26

                    Text {
                        id: saveLabel
                        anchors.centerIn: parent
                        text: "Guardar"
                        color: Theme.surfaceItemColor("primary")
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: saveHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.saveNew()
                    }
                }

                StyledSurface {
                    radius: 8
                    variant: settingsHover.hovered ? "focus" : "chip"
                    showBorder: false
                    width: settingsLabel.implicitWidth + 16
                    height: 26

                    Text {
                        id: settingsLabel
                        anchors.centerIn: parent
                        text: "Abrir ajustes de Google"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                    }

                    HoverHandler {
                        id: settingsHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: openSettings.running = true
                    }
                }
            }

            Row {
                spacing: 6

                Text {
                    text: root.pendingId.length > 0 ? "Color del calendario" : "Color"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 9
                }

                Repeater {
                    model: root.palette

                    delegate: Item {
                        id: paletteSwatch
                        required property var modelData
                        readonly property bool selected: root.activeColor === String(modelData)
                        width: 18
                        height: 18

                        Rectangle {
                            anchors.centerIn: parent
                            width: 12
                            height: 12
                            radius: 6
                            color: paletteSwatch.modelData
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            radius: 9
                            color: "transparent"
                            border.width: paletteSwatch.selected ? 2 : 1
                            border.color: paletteSwatch.selected
                                ? Theme.text
                                : (swatchHover.hovered ? Theme.textDim : "transparent")
                        }

                        HoverHandler {
                            id: swatchHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onClicked: root.pickColor(paletteSwatch.modelData)
                        }
                    }
                }
            }

            Text {
                width: parent.width
                text: root.statusText
                color: root.statusText.length > 0 ? Theme.m3Error : Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }
        }
    }

    Process {
        id: paste
        command: ["wl-paste", "--no-newline"]

        stdout: StdioCollector {
            onStreamFinished: {
                urlField.text = String(text || "").trim();
                // Deja a la vista el final de la URL, que es lo que identifica
                // el calendario al revisarla.
                urlField.cursorPosition = urlField.text.length;
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.opened
        onActivated: root.close()
    }

    Process {
        id: openSettings
        command: ["xdg-open", "https://calendar.google.com/calendar/settings"]
    }

    Process {
        id: runner

        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                const raw = String(text || "").trim();
                if (!raw)
                    return;
                try {
                    const data = JSON.parse(raw);
                    if (data && data.ok) {
                        root.statusText = root.pendingMessage;
                        urlField.text = "";
                        nameField.text = "";
                        root.changed();
                    } else {
                        root.statusText = data && data.error
                            ? data.error
                            : "No se pudo completar la operación";
                    }
                } catch (error) {
                    root.statusText = "No se pudo leer la respuesta del script";
                }
            }
        }
    }
}

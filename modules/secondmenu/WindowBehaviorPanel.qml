import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

/*
  Tarjeta de Comportamiento de ventanas de KWin.

  Los dos interruptores se aplican al instante con
  `caparazon-wm window-behavior --set`: enfoque al pasar el ratón y
  centrado de ventanas en kwinrc.
*/
Item {
    id: root

    property bool focusFollowsMouse: false
    property bool centerWindows: true
    property string pendingAssignment: ""
    property string errorMessage: ""
    property bool applying: false
    property bool keepErrorOnLoad: false

    implicitWidth: 300
    implicitHeight: card.implicitHeight
    height: implicitHeight

    Component.onCompleted: load.running = true

    function applyState(payload) {
        let data = null;
        try {
            data = JSON.parse(String(payload || ""));
        } catch (error) {
            root.errorMessage = "No se pudo leer el comportamiento de ventanas";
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
        root.focusFollowsMouse = data.focusFollowsMouse === true;
        root.centerWindows = data.centerWindows === true;
        root.errorMessage = keptError;
    }

    function sendBehavior(assignment) {
        if (root.applying)
            return;
        root.pendingAssignment = assignment;
        root.errorMessage = "";
        root.applying = true;
        apply.command = [
            "caparazon-wm", "window-behavior", "--set", assignment
        ];
        apply.running = true;
    }

    function toggleFocusFollowsMouse() {
        if (root.applying)
            return;
        const next = !root.focusFollowsMouse;
        root.focusFollowsMouse = next;
        root.sendBehavior("focusFollowsMouse=" + (next ? "true" : "false"));
    }

    function toggleCenterWindows() {
        if (root.applying)
            return;
        const next = !root.centerWindows;
        root.centerWindows = next;
        root.sendBehavior("centerWindows=" + (next ? "true" : "false"));
    }

    ConfigCard {
        id: card

        width: parent.width
        height: parent.height
        title: "Comportamiento"
        iconKind: "behavior"
        contentSpacing: 6

        SettingSwitch {
            Layout.fillWidth: true
            label: "Enfoque automático"
            value: root.focusFollowsMouse
            available: !root.applying
            onToggled: root.toggleFocusFollowsMouse()
        }

        SettingSwitch {
            Layout.fillWidth: true
            label: "Centrar ventanas"
            value: root.centerWindows
            available: !root.applying
            onToggled: root.toggleCenterWindows()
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

    Process {
        id: load

        command: ["caparazon-wm", "window-behavior"]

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

        command: ["caparazon-wm", "window-behavior", "--set"]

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
            } else {
                if (root.errorMessage.length === 0)
                    root.errorMessage = "No se pudo aplicar el comportamiento";
                root.keepErrorOnLoad = true;
                load.running = true;
            }
        }
    }
}

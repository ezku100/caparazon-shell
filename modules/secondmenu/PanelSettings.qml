import Quickshell
import Quickshell.Io
import QtQuick

/*
  Recuerda las preferencias del menú secundario:
  - `view`: si la columna izquierda muestra notificaciones o eventos.
  - `heroCard`: si la tarjeta del héroe muestra el calendario o los anillos.
  - `phraseCard`: si la tarjeta inferior muestra la frase o la música.

  El fichero es un JSON mínimo y vive en la caché de Caparazón. Se escribe de
  forma atómica (a un .tmp y renombrando), como el resto de estado del repo.
*/
Item {
    id: root
    visible: false

    readonly property string settingsDir: Quickshell.env("HOME") + "/.cache/caparazon"
    readonly property string settingsPath: settingsDir + "/secondmenu.json"

    property string view: "notifications"
    property string heroCard: "calendar"
    property string phraseCard: "phrase"
    property bool loaded: false

    onViewChanged: save()
    onHeroCardChanged: save()
    onPhraseCardChanged: save()

    function setView(value) {
        if (value !== "events" && value !== "notifications")
            return;
        if (root.view === value)
            return;

        root.view = value;
    }

    function setHeroCard(value) {
        if (value !== "calendar" && value !== "rings")
            return;
        if (root.heroCard === value)
            return;

        root.heroCard = value;
    }

    function setPhraseCard(value) {
        if (value !== "phrase" && value !== "music")
            return;
        if (root.phraseCard === value)
            return;

        root.phraseCard = value;
    }

    function payload() {
        return JSON.stringify({
            view: root.view === "events" ? "events" : "notifications",
            heroCard: root.heroCard === "rings" ? "rings" : "calendar",
            phraseCard: root.phraseCard === "music" ? "music" : "phrase"
        });
    }

    function save() {
        if (!root.loaded)
            return;

        writer.command = [
            "bash", "-c",
            "printf '%s\\n' \"$1\" > \"$2.tmp\" && mv \"$2.tmp\" \"$2\"",
            "bash",
            root.payload(),
            root.settingsPath
        ];
        writer.running = true;
    }

    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"view\":\"notifications\",\"heroCard\":\"calendar\",\"phraseCard\":\"phrase\"}' > \"$2\"",
            "bash",
            root.settingsDir,
            root.settingsPath
        ]
        onExited: file.reload()
    }

    Process {
        id: writer
    }

    FileView {
        id: file
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.settingsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property string view: "notifications"
            property string heroCard: "calendar"
            property string phraseCard: "phrase"
        }
    }

    Connections {
        target: file
        function onLoaded() {
            if (root.loaded)
                return;

            root.view = adapter.view === "events" ? "events" : "notifications";
            root.heroCard = adapter.heroCard === "rings" ? "rings" : "calendar";
            root.phraseCard = adapter.phraseCard === "music" ? "music" : "phrase";
            root.loaded = true;
        }
    }
}

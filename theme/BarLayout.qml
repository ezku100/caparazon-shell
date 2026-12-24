pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "../modules/bar/BarConfig.js" as BarConfig

// Disposición configurable de los módulos de la barra. Se guarda en
// ~/.config/caparazon/bar.json (esquema v2: carriles left/center/right) y se
// comparte entre todas las pantallas y el editor Barra y dock. Si el archivo
// no existe o está incompleto, se usan los valores por defecto de
// BarConfig.js; los archivos antiguos con carril "status" se migran al vuelo.
Item {
    id: root
    visible: false

    property var leftModules: BarConfig.defaults().left
    property var centerModules: BarConfig.defaults().center
    property var rightModules: BarConfig.defaults().right
    property bool loaded: false
    property bool syncing: false
    // Mientras el panel Barra y dock está abierto, la barra permite arrastrar
    // sus módulos para reordenarlos o cambiarlos de carril. El botón «Listo»
    // de la barra puede apagarlo antes de cerrar el panel; el panel sólo lo
    // enciende al montarse, no en cada cambio de módulos.
    property bool editMode: false

    readonly property string configDir: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0)
            ? xdg : Quickshell.env("HOME") + "/.config";
        return base + "/caparazon";
    }
    readonly property string configPath: root.configDir + "/bar.json"

    // Compatibilidad para la barra vertical: iconos de estado presentes en
    // cualquier carril, en el orden en que aparecen.
    readonly property var statusModules: {
        const ids = BarConfig.STATUS_IDS;
        const all = (root.leftModules || [])
            .concat(root.centerModules || [])
            .concat(root.rightModules || []);
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            if (ids.indexOf(all[i]) >= 0)
                out.push(all[i]);
        }
        return out;
    }

    function layout() {
        return {
            left: root.leftModules || [],
            center: root.centerModules || [],
            right: root.rightModules || []
        };
    }

    function apply(next) {
        const normalized = BarConfig.normalize({
            schemaVersion: BarConfig.SCHEMA_VERSION,
            left: next.left,
            center: next.center,
            right: next.right
        });
        root.syncing = true;
        root.leftModules = normalized.left;
        root.centerModules = normalized.center;
        root.rightModules = normalized.right;
        root.syncing = false;
        root.save();
    }

    function isVisible(id) {
        return BarConfig.isVisible(root.layout(), id);
    }

    function moveModule(lane, id, delta) {
        root.apply(BarConfig.move(root.layout(), lane, id, delta));
    }

    function placeModule(id, lane, index) {
        root.apply(BarConfig.place(root.layout(), id, lane, index));
    }

    function hideModule(lane, id) {
        root.apply(BarConfig.remove(root.layout(), lane, id));
    }

    function showModule(id) {
        root.apply(BarConfig.add(root.layout(), BarConfig.defaultLane(id), id));
    }

    function toggleModule(id) {
        root.apply(BarConfig.toggle(root.layout(), id));
    }

    function reset() {
        root.apply(BarConfig.reset());
    }

    function beginEdit() {
        root.editMode = true;
    }

    function endEdit() {
        root.editMode = false;
    }

    function save() {
        if (!root.loaded)
            return;
        writer.command = [
            "bash", "-c",
            "mkdir -p \"$1\"; printf '%s\\n' \"$2\" > \"$3.tmp\" && mv \"$3.tmp\" \"$3\"",
            "bash",
            root.configDir,
            BarConfig.serialize(root.layout()),
            root.configPath
        ];
        writer.running = true;
    }

    onLeftModulesChanged: if (!root.syncing) root.save()
    onCenterModulesChanged: if (!root.syncing) root.save()
    onRightModulesChanged: if (!root.syncing) root.save()

    Process {
        id: writer
    }

    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' \"$3\" > \"$2\"",
            "bash",
            root.configDir,
            root.configPath,
            BarConfig.serialize(BarConfig.defaults())
        ]
        onExited: file.reload()
    }

    FileView {
        id: file
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property int schemaVersion: 0
            property var left: null
            property var center: null
            property var right: null
            property var status: null
        }
    }

    Connections {
        target: file

        function onLoaded() {
            const normalized = BarConfig.normalize({
                schemaVersion: adapter.schemaVersion,
                left: adapter.left,
                center: adapter.center,
                right: adapter.right,
                status: adapter.status
            });
            root.syncing = true;
            root.leftModules = normalized.left;
            root.centerModules = normalized.center;
            root.rightModules = normalized.right;
            root.syncing = false;
            root.loaded = true;
        }
    }
}

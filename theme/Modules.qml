pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Registro de módulos de la shell: qué módulos viven en barra, dock y
// barra dock, en qué orden y cuáles están apagados. Se guarda en
// ~/.config/caparazon/modules.json; sin archivo, todo encendido y en el
// orden de fábrica (el de siempre, para no moverle nada a nadie).
//
// El orden manda en los grupos que la superficie puede reordenar sin
// romper su geometría (extras del dock/barra dock y orden visual del
// panel); la visibilidad manda en todas partes. Las islas siguen a sus
// grupos: un módulo apagado no deja isla vacía.
Item {
    id: root
    visible: false

    readonly property var catalog: ({
        bar: [
            { id: "menu", label: "Menú de apps" },
            { id: "workspaces", label: "Escritorios" },
            { id: "active", label: "Ventana activa" },
            { id: "clock", label: "Reloj y avisos" },
            { id: "resources", label: "Recursos" },
            { id: "tray", label: "Bandeja en segundo plano" },
            { id: "status", label: "Bandeja de sistema" },
            { id: "session", label: "Sesión" }
        ],
        dock: [
            { id: "music", label: "Música" },
            { id: "apps", label: "Aplicaciones" },
            { id: "disks", label: "Discos montados" },
            { id: "downloads", label: "Pila de descargas" },
            { id: "trash", label: "Papelera" }
        ],
        bardock: [
            { id: "menu", label: "Menú de apps" },
            { id: "workspaces", label: "Escritorios" },
            { id: "clock", label: "Hora" },
            { id: "music", label: "Música" },
            { id: "apps", label: "Aplicaciones" },
            { id: "disks", label: "Discos montados" },
            { id: "downloads", label: "Pila de descargas" },
            { id: "trash", label: "Papelera" },
            { id: "tray", label: "Bandeja en segundo plano" },
            { id: "status", label: "Bandeja de sistema" },
            { id: "session", label: "Sesión" }
        ]
    })

    // Estado vivo: { bar: {order:[ids], off:[ids]}, dock: {...}, ... }
    property var state: ({})
    property bool loaded: false
    // Sube en cada cambio para que los bindings que leen funciones
    // (enabled/order) se reevalúen.
    property int revision: 0

    readonly property string configDir: Quickshell.env("HOME") + "/.config/caparazon"
    readonly property string configPath: root.configDir + "/modules.json"
    readonly property string downloadsDir: Quickshell.env("HOME") + "/Descargas"

    function defaults(surface) {
        const items = root.catalog[surface];
        return items ? items.map(m => m.id) : [];
    }

    function order(surface) {
        const saved = root.state[surface] && root.state[surface].order;
        const known = root.defaults(surface);
        const result = [];
        if (Array.isArray(saved)) {
            for (const id of saved) {
                if (known.indexOf(id) >= 0 && result.indexOf(id) < 0)
                    result.push(id);
            }
        }
        // Módulo nuevo (p. ej. discos): entra en su sitio de fábrica,
        // no al final, aunque el orden guardado sea de antes.
        known.forEach((id, index) => {
            if (result.indexOf(id) < 0)
                result.splice(Math.min(index, result.length), 0, id);
        });
        return result;
    }

    function enabled(surface, id) {
        const off = root.state[surface] && root.state[surface].off;
        return !(Array.isArray(off) && off.indexOf(id) >= 0);
    }

    function label(surface, id) {
        // Superficie desconocida (p. ej. un parpadeo de los bindings
        // del fantasma al soltar): sin catálogo no hay etiqueta.
        const items = root.catalog[surface];
        if (!items)
            return id;
        for (const m of items) {
            if (m.id === id)
                return m.label;
        }
        return id;
    }

    function setEnabled(surface, id, value) {
        const next = JSON.parse(JSON.stringify(root.state));
        if (!next[surface])
            next[surface] = { order: root.order(surface), off: [] };
        const off = Array.isArray(next[surface].off) ? next[surface].off : [];
        const at = off.indexOf(id);
        if (value && at >= 0)
            off.splice(at, 1);
        if (!value && at < 0)
            off.push(id);
        next[surface].off = off;
        root.state = next;
        root.revision++;
        root.save();
    }

    // Mueve un módulo a una posición exacta del orden (arrastrar y
    // soltar del panel). Fuera de rango o ya en su sitio: no hace nada.
    // Con persist=false (durante el arrastre) muta sólo en memoria:
    // escribir en cada paso hacía que el FileView vigilante recargara
    // el archivo a media maniobra y la lista chillara bajo el puntero.
    function moveTo(surface, id, index, persist = true) {
        const list = root.order(surface);
        const at = list.indexOf(id);
        if (at < 0 || index < 0 || index >= list.length || at === index)
            return;
        list.splice(at, 1);
        list.splice(index, 0, id);
        const next = JSON.parse(JSON.stringify(root.state));
        if (!next[surface])
            next[surface] = { order: list, off: [] };
        else
            next[surface].order = list;
        root.state = next;
        root.revision++;
        if (persist)
            root.save();
    }

    // Posición de un módulo en el orden elegido (para reordenar grupos).
    function rank(surface, id) {
        return root.order(surface).indexOf(id);
    }

    function save() {
        if (!root.loaded)
            return;
        const payload = JSON.stringify({
            state: root.state
        });
        // Escritura atómica (tmp y renombrar): el vigilante nunca lee
        // un archivo a medias, como en el resto de ajustes.
        writer.command = ["bash", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$3.tmp\""
            + " && mv \"$3.tmp\" \"$3\"",
            "bash", root.configDir, payload, root.configPath];
        writer.running = true;
    }

    Process { id: writer }

    FileView {
        id: file
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (data && typeof data === "object") {
                    if (data.state && typeof data.state === "object")
                        root.state = data.state;
                }
            } catch (e) {
                // Archivo roto o vacío: fábrica, sin tocar nada.
            }
            root.loaded = true;
            root.revision++;
        }
        onLoadFailed: {
            root.loaded = true;
            root.revision++;
        }
    }
}

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "EmojiData.js" as EmojiData
import "InputMode.js" as InputMode
import "Calculator.js" as Calculator
    import "Conversions.js" as Conversions
import "AppMenuLogic.js" as AppMenuLogic

// Menú central de aplicaciones. La tarjeta vive en una capa overlay para que
// la búsqueda reciba el teclado sin pelearse con la barra ni con el dock.
PanelWindow {
    id: root

    required property var menuState
    property var clipboardHistory: null
    // Pantalla que instancia este menú (la de su barra). Se pasa como valor
    // plano: la propiedad `screen` de la ventana se re-resuelve al
    // mapearse y, si `visible` depende de ella, Qt avisa de un ciclo.
    required property var menuScreen

    readonly property bool opened: menuState ? menuState.opened : false
    // El Loader de la barra monta esta ventana al abrir. Sin `armed` nacería
    // ya con `active` en true y los Behavior de entrada no tendrían ninguna
    // transición que animar; se enciende un turno después del montaje.
    property bool armed: false
    readonly property bool active: armed && opened
        && menuState.activeScreen === screen
    property bool closing: false

    readonly property int animDuration: 220
    // Lenguaje unificado de apertura/cierre (ver tests/test_menus_animacion.py):
    // abrir con OutQuint y elevar; cerrar con despedida rapida sin cascada.
    readonly property int animOpen: 260
    readonly property int animClose: 170
    readonly property int cardWidth: Math.min(860,
        Math.max(640, Math.round((screen ? screen.width : 1920) * 0.60)))
    readonly property int cardHeight: Math.min(620,
        Math.max(460, Math.round((screen ? screen.height : 1080) * 0.62)))
    // Columna reservada para el rail (margen + barra). La barra mide
    // railWidth - 2 * railInset de ancho; baja railInset para pegarla más al
    // borde del menú o sube railWidth para hacerla más ancha.
    readonly property int railWidth: 60
    readonly property int railInset: 8
    // Icono de la distro. Se usa el primer nombre que exista en el tema de
    // iconos; si ninguno existe, el rail pinta el kanji 猫 como respaldo.
    readonly property string distroIcon: root.findIcon([
        "soplos", "distributor-logo-soplos", "emblem-soplos",
        "distributor-logo-pikaos", "distributor-logo-pika-os",
        "pikaos", "pika-os", "pikaos-logo", "emblem-pika",
        "distributor-logo-debian", "emblem-debian",
        "distributor-logo-archlinux", "distributor-logo-arch",
        "distributor-logo-fedora", "distributor-logo-opensuse",
        "distributor-logo-kubuntu", "distributor-logo-ubuntu",
        "distributor-logo-cachyos", "distributor-logo-bazzite"
    ])
    readonly property int contentWidth: root.cardWidth - root.railWidth - 40
    // Script que resuelve el .desktop y lo lanza. Vive en el módulo de la
    // segunda barra, pero sirve a todos: el menú de apps lo usa para abrir
    // la entrada elegida.
    // URL -> ruta real: execDetached no sabe ejecutar "file:///...".
    readonly property string openAppScript: decodeURIComponent(
        String(Qt.resolvedUrl("../secondmenu/openapp.sh")).replace(/^file:\/\//, ""))
    readonly property string mode: menuState ? menuState.mode : "apps"
    readonly property string category: menuState ? menuState.category : "all"

    readonly property string configHome: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const home = Quickshell.env("HOME") || "";
        return (xdg && xdg.length > 0) ? xdg : home + "/.config";
    }
    readonly property string pinsPath: configHome + "/caparazon/dock.json"
    readonly property string usagePath: configHome + "/caparazon/appmenu.json"

    property int appRevision: 0
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            // El escaneo de .desktop termina después de abrir el menú.
            root.appRevision += 1;
        }
    }

    readonly property var allApps: {
        root.appRevision;
        const entries = DesktopEntries.applications
            ? DesktopEntries.applications.values
            : [];
        return root.filterApps(entries, "all", "");
    }
    readonly property var filteredApps: {
        // DesktopEntries se llena de forma asíncrona al arrancar; la
        // revisión fuerza una lectura nueva cada vez que se abre el menú.
        root.appRevision;
        const entries = DesktopEntries.applications
            ? DesktopEntries.applications.values
            : [];
        return root.applyHidden(root.filterApps(entries, root.category, searchInput.text));
    }
    readonly property var filteredEmojis: EmojiData.search(searchInput.text)
    readonly property var clipboardItems: root.clipboardHistory
        ? root.clipboardHistory.items
        : []
    readonly property var filteredClipboard: root.filterClipboard(
        root.clipboardItems, searchInput.text)

    readonly property int appsAreaWidth: root.contentWidth - 22
    readonly property int appColumns: Math.max(3,
        Math.floor(root.appsAreaWidth / 142))
    readonly property int appCellWidth: Math.floor(
        root.appsAreaWidth / root.appColumns)
    readonly property int appCellHeight: 108
    readonly property int emojiColumns: Math.max(4,
        Math.floor(root.contentWidth / 54))
    readonly property int emojiCellWidth: Math.floor(root.contentWidth / root.emojiColumns)
    readonly property int emojiCellHeight: 52

    readonly property var categories: [
        { key: "all",         icon: root.distroIcon,
          glyph: root.distroIcon === "" ? "猫" : "",
          tint: root.distroIcon === "", label: "Todas" },
        { key: "development", icon: "applications-development", label: "Desarrollo" },
        { key: "graphics",    icon: "applications-graphics",    label: "Gráficos" },
        { key: "internet",    icon: "applications-internet",    label: "Internet" },
        { key: "multimedia",  icon: "applications-multimedia",  label: "Multimedia" },
        { key: "office",      icon: "applications-office",      label: "Oficina" },
        { key: "games",       icon: "applications-games",       label: "Juegos" },
        { key: "system",      icon: "applications-system",      label: "Sistema" },
        { key: "utilities",   icon: "applications-utilities",   label: "Utilidades" },
        { key: "other",       icon: "applications-other",       label: "Otras" }
    ]
    readonly property var modeTabs: [
        { key: "apps",      icon: "applications-all",                 label: "Apps" },
        { key: "emoji",     icon: "preferences-desktop-emoticons",    label: "Emojis" },
        { key: "clipboard", icon: "xclipboard",                       label: "Portapapeles" }
    ]
    readonly property var searchScopes: [
        { key: "all",       label: "Todo" },
        { key: "apps",      label: "Apps" },
        { key: "emoji",     label: "Emojis" },
        { key: "clipboard", label: "Portapapeles" },
        { key: "files",     label: "Archivos" }
    ]
    readonly property var searchHints: [
        { key: "<", label: "emojis" },
        { key: "=", label: "calcular" },
        { key: ">", label: "portapapeles" },
        { key: "/", label: "archivos" }
    ]

    // Vista de la pestaña Apps: la cuadrícula de la imagen de diseño o la
    // lista con panel de detalle. Se recuerda mientras la shell sigue viva.
    property string appsView: "grid"
    // Buscador tipo spotlight (se activa al escribir en Apps).
    property string spotlightScope: "all"
    property int spotlightIndex: 0
    property var fileResults: []
    property string fileQuery: ""
    property string fileSearchPending: ""
    property int usageStamp: 0

    // Menú flotante de un tile de la cuadrícula (clic derecho). Guarda la
    // entrada y el rectángulo del tile llevado a coordenadas de la tarjeta,
    // igual que los FloatingMenu de Configs rápidas flotan sobre su
    // disparador. Nulo = cerrado.
    property var tileMenuEntry: null
    property rect tileMenuAnchor: Qt.rect(0, 0, 0, 0)
    readonly property var tileMenuActions: root.quickActionsFor(root.tileMenuEntry)

    // Apps ocultas de la cuadrícula: sus ids viven en
    // ~/.config/caparazon/hidden-apps.json. Ctrl+H con el menú abierto las
    // enseña otra vez, al final y atenuadas, para poder recuperarlas.
    readonly property string hiddenPath: root.configHome + "/caparazon/hidden-apps.json"
    property bool showHidden: false
    readonly property var hiddenApps: {
        const list = hiddenAdapter.hidden;
        return list && typeof list.length === "number" ? list : [];
    }

    // Cualquier cambio de contexto cierra el menú flotante del tile.
    onModeChanged: root.closeTileMenu()
    onCategoryChanged: root.closeTileMenu()
    onAppsViewChanged: root.closeTileMenu()
    onSpotlightActiveChanged: root.closeTileMenu()
    onActiveChanged: {
        if (!root.active) {
            root.closeTileMenu();
            root.showHidden = false;
        }
    }

    readonly property var queryInfo: AppMenuLogic.parseQuery(searchInput.text)
    readonly property string effectiveScope: root.queryInfo.scope !== ""
        ? root.queryInfo.scope : root.spotlightScope
    readonly property bool spotlightActive: root.mode === "apps"
        && root.queryInfo.text.length > 0
    readonly property var spotlightItems: root.buildSpotlight()
    readonly property int spotlightCount: root.spotlightItems.length
    readonly property int safeSpotlightIndex: Math.max(0,
        Math.min(root.spotlightIndex, root.spotlightCount - 1))
    readonly property var selectedApp: root.filteredApps[root.safeIndex] || null
    readonly property var letterIndexes: AppMenuLogic.letterIndexes(root.filteredApps)
    readonly property string currentLetter: root.letterForName(
        root.filteredApps[root.safeIndex]
            ? root.filteredApps[root.safeIndex].name : "")

    readonly property var pinnedApps: {
        const list = pinsAdapter.pinned;
        return list && typeof list.length === "number" ? list : [];
    }
    readonly property var launches: {
        const list = usageAdapter.launches;
        return list && typeof list.length === "number" ? list : [];
    }
    readonly property var recentApps: {
        const ids = AppMenuLogic.recentIds(root.launches, 5);
        const result = [];
        for (let i = 0; i < ids.length; ++i) {
            const entry = root.findAppById(ids[i]);
            if (entry && !root.isHidden(entry))
                result.push(entry);
        }
        return result;
    }

    FileView {
        id: pinsFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.pinsPath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: pinsAdapter
            property var pinned: []
            // La misma bandera que lee y escribe el dock: si no se declara
            // aquí, writeAdapter() la borraría de dock.json al anclar.
            property bool dockPinned: false
        }
    }

    FileView {
        id: usageFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.usagePath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: usageAdapter
            property var launches: []
        }
    }

    // Ids de las apps que el usuario escondió de la cuadrícula. Mismo
    // trato que los anclados: archivo propio, vigilado y con escritura
    // atómica para que la shell viva en otra sesión no lo corrompa.
    FileView {
        id: hiddenFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.hiddenPath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: hiddenAdapter
            property var hidden: []
        }
    }

    // Crea la carpeta y el archivo de uso antes de que FileView lo lea.
    Process {
        id: ensureUsageFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"launches\":[]}' > \"$2\"",
            "bash",
            root.configHome + "/caparazon",
            root.usagePath
        ]
        onExited: {
            usageFile.reload();
            root.usageStamp += 1;
        }
    }

    function findIcon(names) {
        for (let i = 0; i < names.length; ++i) {
            const path = IconResolver.resolved(names[i]);
            if (path && path.length > 0)
                return path;
        }
        return "";
    }

    function normalizeId(id) {
        return AppMenuLogic.normalizeId(id);
    }

    function cleanCommand(command) {
        const result = [];
        const list = command && typeof command.length === "number" ? command : [];
        for (let i = 0; i < list.length; ++i) {
            const arg = String(list[i]);
            if (arg.indexOf("@@") !== 0)
                result.push(arg);
        }
        return result;
    }

    function entryIcon(entry) {
        const raw = entry && entry.icon ? String(entry.icon) : "";
        const found = IconResolver.resolved(raw);
        if (found && found.length > 0)
            return found;
        return IconResolver.source("application-x-executable", "application-x-executable");
    }

    function entryName(entry) {
        return entry && entry.name ? String(entry.name) : "";
    }

    function findAppById(id) {
        const key = root.normalizeId(id);
        if (!key)
            return null;
        for (let i = 0; i < root.allApps.length; ++i) {
            const entry = root.allApps[i];
            if (entry && AppMenuLogic.idsMatch(entry.id, id))
                return entry;
        }
        return null;
    }

    function categoryLabel(entry) {
        if (!entry)
            return "";
        for (let i = 0; i < root.categories.length; ++i) {
            const item = root.categories[i];
            if (item.key === "all")
                continue;
            if (root.categoryMatches(entry, item.key))
                return item.label;
        }
        return "Otras";
    }

    function entrySubtitle(entry) {
        if (!entry)
            return "";
        const parts = [];
        const generic = entry.genericName ? String(entry.genericName).trim() : "";
        const category = root.categoryLabel(entry);
        if (generic.length > 0)
            parts.push(generic);
        if (category.length > 0)
            parts.push(category);
        return parts.join(" · ");
    }

    function letterForName(value) {
        let name = String(value || "").trim().toUpperCase();
        let letter = name.charAt(0);
        if (!/[A-ZÁÉÍÓÚÜÑ]/.test(letter))
            return "#";
        if ("ÁÀÄÂ".indexOf(letter) !== -1) return "A";
        if ("ÉÈËÊ".indexOf(letter) !== -1) return "E";
        if ("ÍÌÏÎ".indexOf(letter) !== -1) return "I";
        if ("ÓÒÖÔ".indexOf(letter) !== -1) return "O";
        if ("ÚÙÜÛ".indexOf(letter) !== -1) return "U";
        return letter;
    }

    function statsFor(entry) {
        root.usageStamp;
        return AppMenuLogic.usageStats(root.launches,
            entry && entry.id ? entry.id : "", Date.now() / 1000);
    }

    function usageSummary(entry) {
        if (!entry)
            return "";
        const stats = root.statsFor(entry);
        const base = AppMenuLogic.lastUsedLabel(stats.lastUsed, Date.now() / 1000);
        if (stats.week > 0) {
            return base + " · " + stats.week
                + (stats.week === 1 ? " vez esta semana" : " veces esta semana");
        }
        return base;
    }

    function recordLaunch(entry) {
        if (!entry || !entry.id)
            return;
        const list = (root.launches && root.launches.length
            ? root.launches : []).slice();
        list.push({ id: String(entry.id), ts: Date.now() / 1000 });
        while (list.length > 400)
            list.shift();
        usageAdapter.launches = list;
        usageFile.writeAdapter();
        root.usageStamp += 1;
    }

    function isPinned(entry) {
        if (!entry || !entry.id)
            return false;
        for (let i = 0; i < root.pinnedApps.length; ++i) {
            const app = root.pinnedApps[i];
            if (!app)
                continue;
            const candidates = [app.entryId, app.key]
                .concat(app.matches || []);
            for (let j = 0; j < candidates.length; ++j) {
                let candidate = String(candidates[j] || "");
                if (candidate.indexOf("pinned:") === 0)
                    candidate = candidate.slice(7);
                if (AppMenuLogic.idsMatch(candidate, entry.id))
                    return true;
            }
        }
        return false;
    }

    function matchesForEntry(entry, id) {
        const result = [];
        const candidates = [id, entry ? entry.id : ""];
        for (let i = 0; i < candidates.length; ++i) {
            const value = root.normalizeId(candidates[i]);
            if (value && result.indexOf(value) === -1)
                result.push(value);
        }
        return result;
    }

    function savePinned(list) {
        pinsAdapter.pinned = list;
        pinsFile.writeAdapter();
    }

    function pinEntry(entry) {
        if (!entry || !entry.id || root.isPinned(entry))
            return;
        const id = String(entry.id);
        const key = root.normalizeId(id);
        const command = root.cleanCommand(entry.command || []);
        const pinnedApp = {
            key: "pinned:" + key,
            name: entry.name ? String(entry.name) : key,
            entryId: /\.desktop$/.test(id) ? id : id + ".desktop",
            icon: entry.icon ? String(entry.icon) : key,
            matches: root.matchesForEntry(entry, key),
            command: command,
            newCommand: command,
            pinned: true
        };
        root.savePinned(root.pinnedApps.concat([pinnedApp]));
    }

    function unpinEntry(entry) {
        if (!entry || !entry.id)
            return;
        const next = [];
        for (let i = 0; i < root.pinnedApps.length; ++i) {
            const app = root.pinnedApps[i];
            let match = false;
            if (app) {
                const candidates = [app.entryId, app.key]
                    .concat(app.matches || []);
                for (let j = 0; j < candidates.length; ++j) {
                    let candidate = String(candidates[j] || "");
                    if (candidate.indexOf("pinned:") === 0)
                        candidate = candidate.slice(7);
                    if (AppMenuLogic.idsMatch(candidate, entry.id)) {
                        match = true;
                        break;
                    }
                }
            }
            if (!match)
                next.push(app);
        }
        if (next.length !== root.pinnedApps.length)
            root.savePinned(next);
    }

    function togglePin(entry) {
        if (root.isPinned(entry))
            root.unpinEntry(entry);
        else
            root.pinEntry(entry);
    }

    // Abre el menú flotante anclado al tile pulsado: guarda el rectángulo
    // del tile llevado a coordenadas de la tarjeta para posicionar la
    // burbuja aunque la cuadrícula esté desplazada o el tile esté en la
    // fila de recientes.
    function openTileMenu(entry, tile) {
        if (!entry || !tile)
            return;
        const topLeft = card.mapFromItem(tile, 0, 0);
        const bottomRight = card.mapFromItem(tile, tile.width, tile.height);
        root.tileMenuAnchor = Qt.rect(
            topLeft.x, topLeft.y,
            bottomRight.x - topLeft.x, bottomRight.y - topLeft.y);
        root.tileMenuEntry = entry;
    }

    function closeTileMenu() {
        root.tileMenuEntry = null;
    }

    // ── Apps ocultas ─────────────────────────────────────────────────
    // La lista guarda los ids tal cual llegaron; la comparación pasa por
    // AppMenuLogic.idsMatch, que tolera el ".desktop" con o sin extensión.
    function isHidden(entry) {
        if (!entry || !entry.id)
            return false;
        for (let i = 0; i < root.hiddenApps.length; ++i) {
            if (AppMenuLogic.idsMatch(root.hiddenApps[i], entry.id))
                return true;
        }
        return false;
    }

    function saveHidden(list) {
        hiddenAdapter.hidden = list;
        hiddenFile.writeAdapter();
    }

    function hideEntry(entry) {
        if (!entry || !entry.id || root.isHidden(entry))
            return;
        root.saveHidden(root.hiddenApps.concat([String(entry.id)]));
    }

    function unhideEntry(entry) {
        if (!entry || !entry.id)
            return;
        const next = [];
        for (let i = 0; i < root.hiddenApps.length; ++i) {
            const id = root.hiddenApps[i];
            if (!AppMenuLogic.idsMatch(id, entry.id))
                next.push(id);
        }
        if (next.length !== root.hiddenApps.length)
            root.saveHidden(next);
    }

    function toggleHide(entry) {
        if (root.isHidden(entry))
            root.unhideEntry(entry);
        else
            root.hideEntry(entry);
    }

    // Por defecto las ocultas no salen; con Ctrl+H vuelven al final de la
    // cuadrícula, atenuadas, para poder recuperarlas desde su menú.
    function applyHidden(list) {
        const visible = [];
        const hidden = [];
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i];
            if (entry && root.isHidden(entry))
                hidden.push(entry);
            else
                visible.push(entry);
        }
        return root.showHidden ? visible.concat(hidden) : visible;
    }

    function toggleHidden() {
        root.showHidden = !root.showHidden;
        root.closeTileMenu();
        root.resetSelection();
    }

    function quickActionsFor(entry) {
        const result = [];
        if (!entry)
            return result;
        const actions = entry.actions && typeof entry.actions.length === "number"
            ? entry.actions : [];
        for (let i = 0; i < actions.length; ++i) {
            const action = actions[i];
            if (!action || !action.name)
                continue;
            const command = root.cleanCommand(action.command || []);
            if (command.length === 0)
                continue;
            result.push({
                key: "action:" + (action.id || i),
                name: String(action.name),
                icon: action.icon || "window-new",
                action: action,
                command: []
            });
        }
        if (result.length === 0 && entry.command
                && root.cleanCommand(entry.command).length > 0) {
            result.push({
                key: "new-window",
                name: "Abrir nueva ventana",
                icon: "window-new",
                action: null,
                command: root.cleanCommand(entry.command)
            });
        }
        return result;
    }

    function launchAction(action, entry) {
        const command = root.cleanCommand(action && action.command
            ? action.command : []);
        if (command.length === 0)
            return;
        if (entry)
            root.recordLaunch(entry);
        root.close();
        Quickshell.execDetached(
            ["systemd-run", "--user", "--scope", "--collect"].concat(command));
    }

    function launchDetachedCommand(command, entry) {
        const args = root.cleanCommand(command || []);
        if (args.length === 0)
            return;
        if (entry)
            root.recordLaunch(entry);
        root.close();
        Quickshell.execDetached(
            ["systemd-run", "--user", "--scope", "--collect"].concat(args));
    }

    function saveImageClipboard(text) {
        if (text === undefined || text === null)
            return;
        Quickshell.clipboardText = String(text);
    }

    function openPath(path) {
        if (!path)
            return;
        root.close();
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect",
            "xdg-open", String(path)]);
    }

    function openUrl(url) {
        if (!url)
            return;
        root.close();
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect",
            "xdg-open", String(url)]);
    }

    function openEntryLocation(entry) {
        if (!entry || !entry.id)
            return;
        const id = String(entry.id).replace(/^application:/, "");
        if (!/^[A-Za-z0-9._-]+$/.test(id))
            return;
        root.close();
        // Conserva la extensión doble ("org.telegram.desktop.desktop"): se
        // prueba el id tal cual y también sin el último ".desktop", igual
        // que openapp.sh. Se abre fuera del cgroup para sobrevivir a un
        // reinicio de la shell.
        const script = [
            "id=\"$1\"",
            "[ -n \"$id\" ] || exit 1",
            "data_home=\"${XDG_DATA_HOME:-$HOME/.local/share}\"",
            "found=\"\"",
            "for candidate in \"$id\" \"${id%.desktop}\"; do",
            "  [ -n \"$candidate\" ] || continue",
            "  for dir in \"$data_home/applications\" /usr/local/share/applications /usr/share/applications \"$data_home/flatpak/exports/share/applications\" /var/lib/flatpak/exports/share/applications; do",
            "    if [ -f \"$dir/$candidate.desktop\" ]; then",
            "      found=\"$dir\"",
            "      break 2",
            "    fi",
            "  done",
            "done",
            "[ -n \"$found\" ] || exit 1",
            "if command -v systemd-run >/dev/null 2>&1 && [ -n \"${XDG_RUNTIME_DIR:-}\" ] && [ -d \"$XDG_RUNTIME_DIR/systemd\" ]; then",
            "  setsid systemd-run --user --scope --collect xdg-open \"$found\" >/dev/null 2>&1 </dev/null &",
            "else",
            "  setsid xdg-open \"$found\" >/dev/null 2>&1 </dev/null &",
            "fi"
        ].join("\n");
        if (locationProcess.running)
            locationProcess.running = false;
        locationProcess.command = ["bash", "-c", script, "bash", id];
        locationProcess.running = true;
    }

    function fileName(path) {
        const value = String(path || "");
        const parts = value.split("/");
        return parts.length > 0 ? parts[parts.length - 1] : value;
    }

    function fileDir(path) {
        const value = String(path || "");
        const cut = value.lastIndexOf("/");
        return cut > 0 ? value.slice(0, cut) : "/";
    }

    function entryNameMatches(entry, query) {
        if (!entry)
            return false;
        const q = String(query || "").trim().toLowerCase();
        if (!q)
            return true;
        const haystack = (String(entry.name || "") + " "
            + String(entry.genericName || "") + " "
            + String(entry.comment || "") + " "
            + String(entry.id || "") + " "
            + String(entry.keywords || "")).toLowerCase();
        return haystack.indexOf(q) !== -1;
    }

    function rankSpotlightApps(query) {
        const list = root.filterApps(root.allApps, "all", query)
            .filter(function(entry) {
                return !root.isHidden(entry) && root.entryNameMatches(entry, query);
            });
        const q = String(query || "").trim().toLowerCase();
        function score(entry) {
            const name = String(entry && entry.name ? entry.name : "").toLowerCase();
            if (name === q)
                return 0;
            if (name.indexOf(q) === 0)
                return 1;
            if (name.indexOf(q) !== -1)
                return 2;
            const generic = String(entry && entry.genericName ? entry.genericName : "").toLowerCase();
            if (generic.indexOf(q) === 0)
                return 3;
            return 4;
        }
        list.sort(function(a, b) {
            const diff = score(a) - score(b);
            if (diff !== 0)
                return diff;
            const left = String(a && a.name ? a.name : "").toLowerCase();
            const right = String(b && b.name ? b.name : "").toLowerCase();
            return left < right ? -1 : (left > right ? 1 : 0);
        });
        return list;
    }

    function spotlightActionLabel(item) {
        if (!item)
            return "Abrir";
        if (item.kind === "calc")
            return "Copiar";
        if (item.kind === "command")
            return "Ejecutar";
        if (item.kind === "emoji")
            return "Insertar";
        if (item.kind === "clipboard")
            return "Copiar";
        return "Abrir";
    }

    function spotlightIconSource(item) {
        if (!item)
            return IconResolver.source("application-x-executable",
                "application-x-executable");
        if (item.kind === "app")
            return root.entryIcon(item.entry);
        if (item.kind === "calc")
            return IconResolver.source("accessories-calculator", "application-x-executable");
        if (item.kind === "clipboard")
            return IconResolver.source("xclipboard", "application-x-executable");
        if (item.kind === "file")
            return IconResolver.source("text-x-generic", "application-x-executable");
        if (item.icon)
            return IconResolver.source(item.icon, "application-x-executable");
        return IconResolver.source("application-x-executable",
            "application-x-executable");
    }

    function buildSpotlight() {
        if (!root.spotlightActive)
            return [];
        const info = root.queryInfo;
        const q = info.query;
        const scope = info.scope !== "" ? info.scope : root.spotlightScope;
        if (!q)
            return [];

        if (scope === "command") {
            return [{
                kind: "command",
                section: "COMANDO",
                title: q,
                subtitle: "Ejecutar en terminal",
                command: q,
                icon: "utilities-terminal",
                best: true
            }];
        }

        if (scope === "calculator") {
            const calc = Calculator.compute(q);
            if (!calc.ok) {
                return [{
                    kind: "calc-error",
                    section: "CALCULADORA",
                    title: "Operación no válida",
                    subtitle: calc.error,
                    result: "",
                    icon: "accessories-calculator",
                    best: false
                }];
            }
            return [{
                kind: "calc",
                section: "CALCULADORA",
                title: calc.text,
                subtitle: info.text + " = " + calc.text,
                result: calc.text,
                icon: "accessories-calculator",
                best: true
            }];
        }

        const appItems = [];
        if (scope === "all" || scope === "apps") {
            const apps = root.rankSpotlightApps(q);
            const limit = scope === "apps" ? 18 : 7;
            for (let i = 0; i < apps.length && i < limit; ++i) {
                const entry = apps[i];
                appItems.push({
                    kind: "app",
                    section: "APLICACIONES",
                    title: root.entryName(entry),
                    subtitle: root.entrySubtitle(entry),
                    entry: entry,
                    best: false
                });
            }
        }

        const emojiItems = [];
        if (scope === "all" || scope === "emoji") {
            const emojis = EmojiData.search(q);
            const limit = scope === "emoji" ? 24 : 6;
            for (let i = 0; i < emojis.length && i < limit; ++i) {
                const emoji = emojis[i];
                emojiItems.push({
                    kind: "emoji",
                    section: "EMOJIS",
                    title: emoji.char + "   " + emoji.name,
                    subtitle: "Emoji · " + emoji.group,
                    char: emoji.char,
                    best: false
                });
            }
        }

        const clipItems = [];
        if (scope === "all" || scope === "clipboard") {
            const clips = root.filterClipboard(root.clipboardItems, q);
            const limit = scope === "clipboard" ? 12 : 3;
            for (let i = 0; i < clips.length && i < limit; ++i) {
                const item = clips[i];
                clipItems.push({
                    kind: "clipboard",
                    section: "PORTAPAPELES",
                    title: root.preview(item.text),
                    subtitle: "Portapapeles · " + root.formatTime(item.ts),
                    text: item.text,
                    best: false
                });
            }
        }

        const smartItems = [];
        if (scope === "all") {
            const conv = Conversions.convert(q);
            if (conv.ok) {
                smartItems.push({
                    kind: "calc",
                    section: "CONVERSIÓN",
                    title: conv.text,
                    subtitle: conv.detail + " · Enter para copiar",
                    result: conv.text,
                    icon: "accessories-calculator",
                    best: false
                });
            } else if (/^[\d(\-+][\d\s+\-*\/^%().,×÷−]*$/.test(q)
                    && /[+\-*\/^%×÷]/.test(q)) {
                const calc = Calculator.compute(q);
                if (calc.ok) {
                    smartItems.push({
                        kind: "calc",
                        section: "CALCULADORA",
                        title: calc.text,
                        subtitle: q + " = " + calc.text + " · Enter para copiar",
                        result: calc.text,
                        icon: "accessories-calculator",
                        best: false
                    });
                }
            }
        }

        const fileItems = [];
        if ((scope === "files" || scope === "all") && root.fileQuery === q) {
            const fileLimit = scope === "files" ? 20 : 5;
            for (let i = 0; i < root.fileResults.length && i < fileLimit; ++i) {
                const path = String(root.fileResults[i] || "");
                if (!path)
                    continue;
                fileItems.push({
                    kind: "file",
                    section: "ARCHIVOS",
                    title: root.fileName(path),
                    subtitle: root.fileDir(path),
                    path: path,
                    icon: "text-x-generic",
                    best: false
                });
            }
        }

        const actionItems = [];
        if (scope === "all" || scope === "apps") {
            actionItems.push({
                kind: "action",
                section: "ACCIONES",
                title: "Buscar “" + q + "” en la web",
                subtitle: "Abrir en el navegador · Google",
                icon: "web-browser",
                url: "https://www.google.com/search?q=" + encodeURIComponent(q),
                best: false
            });
        }

        let best = null;
        if (smartItems.length > 0)
            best = smartItems[0];
        else if (appItems.length > 0)
            best = appItems[0];
        else if (emojiItems.length > 0)
            best = emojiItems[0];
        else if (clipItems.length > 0)
            best = clipItems[0];
        else if (fileItems.length > 0)
            best = fileItems[0];

        const result = [];
        if (best) {
            best.best = true;
            best.section = "MEJOR RESULTADO";
            result.push(best);
        }

        function appendSection(section, items) {
            for (let i = 0; i < items.length; ++i) {
                const item = items[i];
                if (item === best)
                    continue;
                item.best = false;
                item.section = section;
                result.push(item);
            }
        }

        appendSection(smartItems.length > 0 ? smartItems[0].section : "CALCULADORA", smartItems);
        appendSection("APLICACIONES", appItems);
        appendSection("EMOJIS", emojiItems);
        appendSection("PORTAPAPELES", clipItems);
        appendSection("ARCHIVOS", fileItems);
        appendSection("ACCIONES", actionItems);
        return result;
    }

    function spotlightEmptyText() {
        const info = root.queryInfo;
        if (info.scope === "calculator")
            return "Escribe una operación para calcularla";
        if (info.scope === "files") {
            if (fileSearchDebounce.running || fileSearchProcess.running)
                return "Buscando archivos…";
            return "No hay archivos que coincidan";
        }
        return "Sin resultados";
    }

    function activateSpotlight(index) {
        const items = root.spotlightItems;
        if (!items || items.length === 0)
            return;
        const item = items[Math.max(0, Math.min(index, items.length - 1))];
        if (!item)
            return;
        if (item.kind === "app")
            root.launchEntry(item.entry);
        else if (item.kind === "emoji")
            root.insertEmoji(item.char);
        else if (item.kind === "clipboard")
            root.copyClipboard(item.text);
        else if (item.kind === "file")
            root.openPath(item.path);
        else if (item.kind === "calc") {
            Quickshell.clipboardText = String(item.result);
            root.close();
        } else if (item.kind === "action")
            root.openUrl(item.url);
    }

    function selectSpotlightScope(scope) {
        const info = root.queryInfo;
        if (info.prefix !== "") {
            searchInput.text = info.query;
            root.spotlightScope = scope;
        } else {
            root.spotlightScope = scope;
        }
        root.spotlightIndex = 0;
        root.scheduleFileSearch();
        Qt.callLater(function() {
            if (root.active)
                searchInput.forceActiveFocus();
        });
    }

    function scheduleFileSearch() {
        const info = AppMenuLogic.parseQuery(searchInput.text);
        const scope = info.scope !== "" ? info.scope : root.spotlightScope;
        if (root.mode !== "apps" || info.text.length === 0
                || (scope !== "files" && scope !== "all") || !info.query
                || info.query.length < 3) {
            fileSearchDebounce.stop();
            root.fileResults = [];
            root.fileQuery = "";
            return;
        }
        fileSearchDebounce.restart();
    }

    function runFileSearch() {
        const info = AppMenuLogic.parseQuery(searchInput.text);
        const scope = info.scope !== "" ? info.scope : root.spotlightScope;
        if (root.mode !== "apps" || info.text.length === 0
                || (scope !== "files" && scope !== "all") || !info.query
                || info.query.length < 3) {
            root.fileResults = [];
            root.fileQuery = "";
            return;
        }
        root.fileSearchPending = info.query;
        if (fileSearchProcess.running)
            fileSearchProcess.running = false;
        fileSearchProcess.command = [
            "bash", "-c", root.fileSearchScript, "bash", info.query
        ];
        fileSearchProcess.running = true;
    }

    readonly property string fileSearchScript:
        "q=\"$1\"\n"
        + "[ -n \"$q\" ] || exit 0\n"
        + "timeout 2 find \"$HOME/Documentos\" \"$HOME/Descargas\" \"$HOME/Imágenes\" \"$HOME/Escritorio\" \"$HOME/Documents\" \"$HOME/Downloads\" \"$HOME/Pictures\" \"$HOME/Desktop\" -maxdepth 3 \\( -name '.*' -o -name node_modules \\) -prune -o -type f -iname \"*$q*\" -print 2>/dev/null | head -20\n"

    function selectCategory(key) {
        if (!root.menuState)
            return;
        root.menuState.mode = "apps";
        root.menuState.category = key;
        searchInput.text = "";
        root.spotlightIndex = 0;
        root.spotlightScope = "all";
        root.resetSelection();
        root.scheduleFileSearch();
        Qt.callLater(function() { searchInput.forceActiveFocus(); });
    }

    // Cursor único de la cuadrícula de apps. El teclado y el ratón ya no
    // llevan cada uno su propia posición: el estado (InputMode.js) recuerda
    // cuál de los dos lo manda, así que el último dispositivo usado toma el
    // control y el otro deja de robar la selección.
    property var selector: InputMode.initial()
    // El puntero está sobre una tarjeta de Recientes: ella lleva la
    // tarjetita de hover y la cuadrícula apaga la suya, para que nunca
    // haya dos iluminadas a la vez.
    property bool recentHovered: false
    // Fila de resultados bajo el puntero, aunque el teclado mande: al
    // volver el ratón a mandar, la selección pasa a ella.
    property int hoveredSpotlightIndex: -1
    readonly property int selectedIndex: root.selector.cursor
    readonly property int appCount: root.filteredApps.length
    readonly property int safeIndex: Math.max(0,
        Math.min(root.selectedIndex, root.appCount - 1))

    function resetSelection() {
        root.selector = InputMode.transition(root.selector, { type: "reset" });
        root.syncGridCursor();
        if (appGrid.visible)
            appGrid.positionViewAtBeginning();
        if (appList.visible)
            appList.positionViewAtBeginning();
    }

    function chooseApp(index) {
        root.selector = InputMode.transition(root.selector,
            { type: "select", index: index });
        root.syncGridCursor();
    }

    // El puntero se ha movido por el menú. El recorrido se acumula y sólo al
    // superar el umbral el ratón vuelve a mandar: el temblor del puntero no
    // roba la selección del teclado.
    function notePointerPosition(x, y) {
        root.selector = InputMode.transition(root.selector,
            { type: "pointer", x: x, y: y });
        root.syncGridCursor();
        // Si el ratón volvió a mandar sobre los resultados de búsqueda,
        // la selección pasa a la fila que el puntero señala.
        if (root.selector.mode === "mouse" && root.spotlightActive
                && root.hoveredSpotlightIndex >= 0)
            root.spotlightIndex = root.hoveredSpotlightIndex;
    }

    // El puntero ha entrado en una tarjeta: con el ratón mandando el cursor
    // pasa a ella, con el teclado mandando sólo se anota.
    function noteHover(index) {
        root.selector = InputMode.transition(root.selector,
            { type: "hover", index: index });
        root.syncGridCursor();
    }

    function noteHoverExit(index) {
        root.selector = InputMode.transition(root.selector,
            { type: "hoverExit", index: index });
    }

    // Escribir en el buscador devuelve el control al teclado.
    function noteTyping() {
        root.selector = InputMode.transition(root.selector, { type: "text" });
    }

    // Mantiene el currentIndex de la cuadrícula al día con el cursor.
    function syncGridCursor() {
        const index = root.safeIndex;
        if (appGrid.currentIndex !== index)
            appGrid.currentIndex = index;
        if (appList.currentIndex !== index)
            appList.currentIndex = index;
    }

    // Mueve la selección con las flechas. El foco se queda en el buscador
    // para poder seguir escribiendo.
    function moveAppSelection(direction) {
        const count = root.appCount;
        if (count === 0)
            return;
        const columns = root.appsView === "list"
            ? 1
            : Math.max(1, Math.floor(appGrid.width
                / Math.max(1, appGrid.cellWidth)));
        root.selector = InputMode.transition(root.selector, {
            type: "move",
            direction: direction,
            columns: columns,
            count: count
        });
        const index = root.safeIndex;
        root.syncGridCursor();
        if (appGrid.visible)
            appGrid.positionViewAtIndex(index, GridView.Contain);
        if (appList.visible)
            appList.positionViewAtIndex(index, ListView.Contain);
    }

    function moveSpotlight(direction) {
        if (root.spotlightCount === 0)
            return;
        root.selector = InputMode.transition(root.selector, { type: "key" });
        const step = direction === "up" ? -1 : 1;
        root.spotlightIndex = Math.max(0,
            Math.min(root.spotlightIndex + step, root.spotlightCount - 1));
        spotlightList.positionViewAtIndex(root.spotlightIndex, ListView.Contain);
    }

    function jumpToLetter(index) {
        if (index < 0 || index >= root.appCount)
            return;
        root.chooseApp(index);
        appGrid.positionViewAtIndex(index, GridView.Beginning);
    }

    // Enter en el buscador: lanza la app seleccionada (o la emoji/entrada
    // de portapapeles que corresponda al modo).
    function activateSelection() {
        if (root.spotlightActive) {
            root.activateSpotlight(root.safeSpotlightIndex);
        } else if (root.mode === "apps") {
            const entry = root.filteredApps[root.safeIndex];
            if (entry)
                root.launchEntry(entry);
        } else if (root.mode === "emoji" && root.filteredEmojis.length > 0) {
            root.insertEmoji(root.filteredEmojis[0].char);
        } else if (root.mode === "clipboard" && root.filteredClipboard.length > 0) {
            root.copyClipboard(root.filteredClipboard[0].text);
        }
    }

    function selectMode(nextMode) {
        if (!root.menuState)
            return;
        root.menuState.mode = nextMode;
        if (nextMode === "apps")
            root.menuState.category = "all";
        searchInput.text = "";
        root.spotlightIndex = 0;
        root.spotlightScope = "all";
        root.fileResults = [];
        root.fileQuery = "";
        root.resetSelection();
        root.scheduleFileSearch();
        Qt.callLater(function() { searchInput.forceActiveFocus(); });
    }

    function close() {
        if (root.menuState)
            root.menuState.close();
    }

    function launchEntry(entry) {
        if (!entry)
            return;
        root.recordLaunch(entry);
        root.close();
        // Siempre por openapp.sh, aunque la entrada traiga execute():
        // execute() lanza el proceso dentro del cgroup del servicio y
        // systemd se lo lleva al reiniciar la shell. openapp.sh lo abre en
        // su propio scope para que la app sobreviva al reinicio.
        if (entry.id) {
            // "gio launch" trata su argumento como una RUTA, no como un id de
            // .desktop: con "gio launch nuvio.desktop" busca ./nuvio.desktop
            // en el directorio actual y falla. openapp.sh resuelve el archivo
            // en las rutas de aplicaciones (incluidas las de Flatpak) y le
            // pasa la ruta completa.
            const desktopId = String(entry.id);
            const withExtension = desktopId.endsWith(".desktop")
                ? desktopId
                : desktopId + ".desktop";
            Quickshell.execDetached([root.openAppScript, withExtension]);
        } else if (typeof entry.execute === "function") {
            // Sin id no hay .desktop que resolver: queda el método directo.
            entry.execute();
        }
    }

    function insertEmoji(emoji) {
        if (!emoji)
            return;
        // wtype no puede mapear emojis a un keysym, así que se deja el emoji
        // en el portapapeles y se pega en la ventana que recupera el foco.
        Quickshell.clipboardText = emoji;
        root.close();
        pasteTimer.restart();
    }

    function copyClipboard(text) {
        if (text === undefined || text === null)
            return;
        Quickshell.clipboardText = String(text);
        root.close();
    }

    function clearClipboard() {
        if (root.clipboardHistory
                && typeof root.clipboardHistory.clear === "function")
            root.clipboardHistory.clear();
    }

    function filterApps(entries, filter, query) {
        const list = entries && typeof entries.length === "number" ? entries : [];
        const q = String(query || "").trim().toLowerCase();
        const result = [];

        for (let i = 0; i < list.length; ++i) {
            const entry = list[i];
            if (!entry || entry.noDisplay)
                continue;
            if (!root.categoryMatches(entry, filter))
                continue;
            if (q) {
                const haystack = (String(entry.name || "") + " "
                    + String(entry.genericName || "") + " "
                    + String(entry.comment || "") + " "
                    + String(entry.id || "") + " "
                    + String(entry.keywords || "")).toLowerCase();
                if (haystack.indexOf(q) === -1)
                    continue;
            }
            result.push(entry);
        }

        // Varias fuentes exponen el mismo .desktop (Flatpak del sistema y del
        // usuario, AppImage con dos IDs, restos de KDE4) con distinto id o
        // comando, así que la identidad real es el nombre visible. Se
        // conserva la primera entrada de cada nombre.
        const unique = [];
        const seen = Object.create(null);
        for (let i = 0; i < result.length; ++i) {
            const entry = result[i];
            const key = String(entry.name || "").trim().toLowerCase();
            if (!key || seen[key])
                continue;
            seen[key] = true;
            unique.push(entry);
        }

        unique.sort(function(a, b) {
            const left = String(a.name || "").toLowerCase();
            const right = String(b.name || "").toLowerCase();
            return left < right ? -1 : (left > right ? 1 : 0);
        });
        return unique;
    }

    // Categorías de freedesktop (en minúsculas) que cuentan para cada pestaña.
    // Los .desktop reales usan muchas subcategorías sin la principal (p. ej.
    // "Audio;Player", "Settings", "Emulator"), así que no basta con la principal.
    readonly property var categoryAliases: ({
        development: ["development", "ide", "debugger", "webdevelopment",
            "building", "guidesigner", "revisioncontrol", "profiling",
            "translation", "database"],
        graphics: ["graphics", "2dgraphics", "3dgraphics", "rastergraphics",
            "vectorgraphics", "photography", "scanning", "ocr"],
        internet: ["network", "webbrowser", "email", "instantmessaging", "chat",
            "ircclient", "filetransfer", "p2p", "remoteaccess", "telephony",
            "videoconference", "news", "feed"],
        multimedia: ["audiovideo", "audio", "video", "music", "player",
            "recorder", "midi", "mixer", "sequencer", "tuner", "tv",
            "audiovideoediting", "discburning"],
        office: ["office", "wordprocessor", "spreadsheet", "presentation",
            "calendar", "contactmanagement", "projectmanagement", "finance",
            "publishing", "dictionary"],
        games: ["game", "emulator", "roleplaying", "shooter"],
        system: ["system", "settings", "desktopsettings", "hardwaresettings",
            "packagemanager", "monitor", "terminalemulator", "filemanager",
            "filesystem", "security", "printing"],
        utilities: ["utility", "texteditor", "archiving", "compression",
            "calculator", "clock", "accessibility", "texttools", "filetools"]
    })

    // Categorías del .desktop como lista de minúsculas, sea cual sea la forma
    // en que Quickshell las entregue (lista, secuencia de Qt o texto "A;B;").
    function categoryValues(entry) {
        const raw = entry ? entry.categories : null;
        const values = [];
        if (raw === null || raw === undefined)
            return values;
        if (typeof raw === "string") {
            const parts = raw.split(/[;,]/);
            for (let i = 0; i < parts.length; ++i) {
                const value = parts[i].trim().toLowerCase();
                if (value !== "")
                    values.push(value);
            }
        } else if (typeof raw.length === "number") {
            for (let i = 0; i < raw.length; ++i) {
                const value = String(raw[i]).trim().toLowerCase();
                if (value !== "")
                    values.push(value);
            }
        }
        return values;
    }

    function matchesKey(values, key) {
        const aliases = root.categoryAliases[key];
        if (!aliases)
            return false;
        for (let i = 0; i < values.length; ++i) {
            const value = values[i];
            if (aliases.indexOf(value) !== -1)
                return true;
            // ActionGame, BoardGame, StrategyGame...
            if (key === "games" && value.length > 4
                    && value.slice(-4) === "game")
                return true;
        }
        return false;
    }

    function categoryMatches(entry, filter) {
        if (filter === "all")
            return true;

        const values = root.categoryValues(entry);
        // "Otras": lo que no cae en ninguna de las demás pestañas (incluye
        // educación, ciencia y apps sin categoría reconocible).
        if (filter === "other") {
            const keys = Object.keys(root.categoryAliases);
            for (let i = 0; i < keys.length; ++i) {
                if (root.matchesKey(values, keys[i]))
                    return false;
            }
            return true;
        }
        return root.matchesKey(values, filter);
    }

    function filterClipboard(items, query) {
        const list = items && typeof items.length === "number" ? items : [];
        const q = String(query || "").trim().toLowerCase();
        if (!q)
            return list;
        const result = [];
        for (let i = 0; i < list.length; ++i) {
            const item = list[i];
            if (item && String(item.text || "").toLowerCase().indexOf(q) !== -1)
                result.push(item);
        }
        return result;
    }

    // El portapapeles puede traer HTML (copiar desde un navegador). Un Text
    // en formato automático renderizaba las etiquetas <img> a tamaño natural
    // encima de todo el historial: se pinta plano y de las imágenes queda su
    // texto alt como descripción.
    function preview(value) {
        let text = String(value || "");
        if (/<[a-z][^>]*>/i.test(text)) {
            const described = /alt="([^"]*)"/i.exec(text);
            text = (described ? described[1] : "") + " "
                + text.replace(/<style[\s\S]*?<\/style>/gi, " ")
                    .replace(/<[^>]*>/g, " ");
        }
        text = text.replace(/\s+/g, " ").trim();
        return text.length > 0 ? text : "…";
    }

    function formatTime(value) {
        const date = new Date(Number(value || 0) * 1000);
        if (isNaN(date.getTime()))
            return "";
        return Qt.formatTime(date, "hh:mm");
    }

    // La ventana vive solo mientras el menu esta abierto o cerrando (ver
    // Bar.qml): se mapea solo en la pantalla que lo abrio.
    visible: (root.opened || root.closing)
        && root.menuState
        && root.menuState.activeScreen === root.menuScreen
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: root.active
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    onOpenedChanged: {
        if (root.opened) {
            root.closing = false;
            closeTimer.stop();
            searchInput.text = "";
            root.spotlightScope = "all";
            root.spotlightIndex = 0;
            root.fileResults = [];
            root.fileQuery = "";
            root.usageStamp += 1;
            root.resetSelection();
            root.selector = InputMode.transition(root.selector, { type: "open" });
            emojiGrid.currentIndex = 0;
            root.appRevision += 1;
            Qt.callLater(function() {
                if (root.active)
                    searchInput.forceActiveFocus();
            });
        } else {
            root.closing = true;
            root.selector = InputMode.initial();
            closeTimer.restart();
        }
    }

    Component.onCompleted: {
        // El Loader monta la ventana al abrir: `armed` se enciende un turno
        // después para que los Behavior de entrada tengan transición, y va
        // antes del callLater de foco para que éste ya vea `active` en true.
        Qt.callLater(function() {
            root.armed = true;
        });
        if (root.opened) {
            searchInput.text = "";
            root.appRevision += 1;
            root.usageStamp += 1;
            Qt.callLater(function() {
                if (root.active)
                    searchInput.forceActiveFocus();
            });
        }
    }

    Timer {
        id: closeTimer
        interval: root.animClose + 20
        onTriggered: {
            root.closing = false;
            if (root.menuState
                    && typeof root.menuState.finishClose === "function")
                root.menuState.finishClose();
        }
    }

    Timer {
        id: pasteTimer
        interval: 280
        onTriggered: {
            // KWin no expone el protocolo de teclado virtual que usa wtype.
            // ydotool inyecta la tecla por uinput; si tampoco está disponible,
            // el emoji queda en el portapapeles para pegarlo a mano.
            Quickshell.execDetached([
                "bash", "-lc",
                "wtype -M ctrl -k v -m ctrl 2>/dev/null"
                    + " || ydotool key 29:1 47:1 47:0 29:0"
            ]);
        }
    }

    Timer {
        id: fileSearchDebounce
        interval: 180
        onTriggered: root.runFileSearch()
    }

    Process {
        id: fileSearchProcess

        stdout: StdioCollector {
            id: fileSearchOutput

            onStreamFinished: {
                const q = root.fileSearchPending;
                const info = AppMenuLogic.parseQuery(searchInput.text);
                const scope = info.scope !== "" ? info.scope : root.spotlightScope;
                if (root.mode !== "apps" || info.text.length === 0
                        || scope !== "files" || info.query !== q)
                    return;
                const lines = String(fileSearchOutput.text || "")
                    .split("\n")
                    .map(function(line) { return line.trim(); })
                    .filter(function(line) { return line.length > 0; });
                root.fileResults = lines;
                root.fileQuery = q;
            }
        }
    }

    Process {
        id: locationProcess
    }

    // Fila del menú flotante del tile: 32 px, icono y etiqueta, con el hover
    // en una capa de opacidad (un color nunca se interpola hacia
    // "transparent": en Qt pasa por tonos negros a mitad de fundido).
    component TileMenuRow: Rectangle {
        id: tileMenuRow

        property string label: ""
        property string icon: ""
        signal activated()

        width: parent ? parent.width : 0
        height: 32
        radius: Theme.radius
        color: "transparent"

        GlassCard {
            anchors.fill: parent
            radius: Theme.radius
            fill: Theme.chipHover
            hovered: tileMenuRowHover.hovered
            opacity: tileMenuRowHover.hovered ? 1 : 0
            bevel: 6
        }

        Row {
            anchors {
                left: parent.left
                right: parent.right
                leftMargin: 10
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            spacing: 10

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 16
                source: IconResolver.source(tileMenuRow.icon,
                    "application-x-executable")
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 26
                text: tileMenuRow.label
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                font.weight: Font.Medium
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        HoverHandler {
            id: tileMenuRowHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: tileMenuRow.activated()
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: root.close()
    }

    // Ctrl+H con el menú de apps abierto: enseña o vuelve a esconder las
    // apps ocultas de la cuadrícula.
    Shortcut {
        sequence: "Ctrl+H"
        enabled: root.active && root.mode === "apps"
        onActivated: root.toggleHidden()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.close()
    }

    Item {
        id: card
        // Posición entera: centrar a medio píxel hacía que la textura de
        // la capa Liquid Glass se remuestreara torcida y las esquinas
        // redondeadas salieran a veces como mordidas.
        x: Math.round((parent.width - width) / 2 * ShellLayout.uiScale)
            / ShellLayout.uiScale
        y: Math.round((parent.height - height) / 2 * ShellLayout.uiScale)
            / ShellLayout.uiScale
        // Tamaño ajustado a la rejilla de píxeles físicos: a escala
        // fraccionaria un ancho que no cae en píxel entero hacía que la
        // textura de la capa del shader pintara una línea recta en un
        // borde de la tarjeta.
        width: Math.round(root.cardWidth * ShellLayout.uiScale)
            / ShellLayout.uiScale
        height: Math.round(root.cardHeight * ShellLayout.uiScale)
            / ShellLayout.uiScale
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.92
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation {
                duration: root.active ? 200 : root.animClose
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.active ? root.animOpen : root.animClose
                easing.type: root.active ? Easing.OutBack : Easing.InCubic
                easing.overshoot: 1.2
            }
        }

        transform: Translate {
            y: root.active ? 0 : 14
            Behavior on y {
                NumberAnimation {
                    duration: root.active ? root.animOpen : root.animClose
                    easing.type: root.active ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 1.2
                }
            }
        }

        // Marca la geometría de la tarjeta para la región de blur (cardSurface
        // está oculta porque la dibuja el MultiEffect).
        Item {
            id: cardBounds
            anchors.fill: parent
        }

        RectangularShadow {
            anchors.fill: parent
            visible: false && Theme.liquidGlass
                && !GameMode.active
            radius: ShellLayout.retroRadius(24)
            blur: 32
            offset: Qt.vector2d(0, 10)
            color: Qt.rgba(0, 0, 0, 0.35)
        }

        // En Liquid Glass el MultiEffect se destruye: si apunta a la misma
        // tarjeta que lleva el shader, comparte su textura y la encoge con
        // shadowScale (la tarjeta dejaría de cubrir su tamaño real).
        Loader {
            active: !Theme.liquidGlass && !Theme.comic && !GameMode.active
            anchors.fill: parent

            sourceComponent: Component {
                MultiEffect {
                    id: cardFx
                    source: cardSurface
                    anchors.fill: parent
                    // Sombra amplia y suave: el desenfoque grande evita el
                    // borde duro, el desplazamiento vertical la "levanta" y
                    // la escala algo menor que 1 impide que asome como un
                    // marco alrededor de la tarjeta.
                    blurMax: 16
                    shadowEnabled: true
                    shadowColor: "black"
                    shadowOpacity: 0.38
                    shadowBlur: 0.5
                    shadowScale: 0.97
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 16
                }
            }
        }

        Rectangle {
            id: cardSurface
            anchors.fill: parent
            radius: ShellLayout.retroRadius(24)
            color: Theme.surface
            // El filo de énfasis lo pinta ShellOutline (trazo antialiased)
            // en modo normal; aquí queda sólo el contorno estructural fino.
            border.width: (ShellLayout.shellAccentBorder
                && !Theme.liquidGlass) || Theme.liquidGlass || Theme.comic
                ? 0 : 1
            border.color: Theme.m3OutlineVariant
            // Normal: la dibuja el MultiEffect con su sombra. Liquid Glass:
            // esta capa hace de máscara del shader y la sombra la pone
            // RectangularShadow.
            visible: Theme.liquidGlass || Theme.comic || GameMode.active
            layer.enabled: (Theme.liquidGlass || Theme.comic)
                && !GameMode.active
            layer.effect: Theme.pixel ? pixelEffect
                : (Theme.acuarela ? acuarelaEffect
                    : (Theme.crt ? crtEffect
                        : (Theme.nevada ? nevadaEffect
                    : (Theme.nebula ? nebulaEffect
                    : (Theme.tela ? telaEffect
                        : (Theme.comic ? comicEffect : liquidEffect))))))

            property Component comicEffect: Component {
                ComicSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                    dotAmount: 0.4
                }
            }

            property Component pixelEffect: Component {
                PixelSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                    dither: 0.55
                }
            }

            property Component acuarelaEffect: Component {
                AcuarelaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                    wash: 0.65
                }
            }

            property Component crtEffect: Component {
                CrtSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: "#000000"
                    outline: 2.5
                    scan: 0.7
                    grille: 0.55
                }
            }

            property Component telaEffect: Component {
                TelaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                }
            }

            property Component nebulaEffect: Component {
                NebulaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 1.8
                }
            }

            property Component nevadaEffect: Component {
                NevadaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 2
                }
            }

            property Component liquidEffect: Component {
                LiquidGlass {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    glassAlpha: 0.68
                }
            }
        }

        // Filo de énfasis con las esquinas lisas: el border del Rectangle se
        // pixela en las curvas. En Liquid Glass lo pinta el shader de la
        // superficie (borderStrength), así que aquí sólo fuera de él.
        ShellOutline {
            anchors.fill: parent
            radius: cardSurface.radius
            outlineColor: Theme.shellOutlineColor
            outlineWidth: Theme.shellOutlineWidth
            visible: ShellLayout.shellAccentBorder && !Theme.liquidGlass
        }

        // Evita que un clic en el fondo de la tarjeta cierre el menú.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: {}
        }

        Rectangle {
            id: rail
            x: root.railInset
            y: root.railInset
            width: root.railWidth - 2 * root.railInset
            height: parent.height - 2 * root.railInset
            radius: ShellLayout.retroRadius(18)
            color: "transparent"

            GlassCard {
                anchors.fill: parent
                radius: rail.radius
                fill: Theme.chip
                bevel: 6
            }

            Column {
                id: categoryColumn
                anchors {
                    top: parent.top
                    topMargin: 12
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 3

                Repeater {
                    model: root.categories
                    delegate: RailButton {
                        icon: modelData.icon
                        glyph: modelData.glyph || ""
                        tint: modelData.tint !== false
                        selected: root.mode === "apps"
                            && root.category === modelData.key
                        onActivated: root.selectCategory(modelData.key)
                    }
                }
            }
        }

        Item {
            id: contentArea
            anchors {
                left: rail.right
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                leftMargin: 20 + root.railInset
                rightMargin: 20
                topMargin: 18
                bottomMargin: 18
            }

            Rectangle {
                id: searchBox
                anchors {
                    left: parent.left
                    right: topControls.left
                    rightMargin: 12
                    top: parent.top
                }
                height: 46
                radius: ShellLayout.retroRadius(height / 2)
                color: "transparent"

                GlassCard {
                    anchors.fill: parent
                    radius: searchBox.radius
                    fill: Theme.chip
                }

                Rectangle {
                    anchors.fill: parent
                    radius: searchBox.radius
                    color: "transparent"
                    border.width: searchInput.activeFocus ? 1 : 0
                    border.color: Theme.m3Primary
                }

                Item {
                    id: searchIcon
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18

                    IconImage {
                        anchors.fill: parent
                        source: IconResolver.firstOf(["edit-find", "system-search", "edit-find-symbolic"])
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.iconTintMuted
                        }
                    }
                }

                TextInput {
                    id: searchInput
                    anchors {
                        left: searchIcon.right
                        right: clearButton.left
                        leftMargin: 10
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    height: 30
                    clip: true
                    color: Theme.text
                    selectionColor: Theme.m3Primary
                    selectedTextColor: Theme.m3OnPrimary
                    font.family: Theme.fontUI
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    verticalAlignment: TextInput.AlignVCenter

                    onTextChanged: {
                        root.resetSelection();
                        root.spotlightIndex = 0;
                        emojiGrid.currentIndex = 0;
                        root.scheduleFileSearch();
                    }

                    onTextEdited: root.noteTyping()

                    Keys.onEscapePressed: root.close()
                    // Flechas: en apps mueven la selección sin quitar el foco al
                    // buscador; en emoji y portapapeles pasan el foco a su lista.
                    Keys.onDownPressed: {
                        if (root.spotlightActive)
                            root.moveSpotlight("down");
                        else if (root.mode === "apps")
                            root.moveAppSelection("down");
                        else if (root.mode === "emoji")
                            emojiGrid.forceActiveFocus();
                        else
                            clipboardList.forceActiveFocus();
                    }
                    Keys.onUpPressed: function(event) {
                        if (root.spotlightActive)
                            root.moveSpotlight("up");
                        else if (root.mode === "apps")
                            root.moveAppSelection("up");
                        else
                            event.accepted = false;
                    }
                    Keys.onLeftPressed: function(event) {
                        if (root.spotlightActive)
                            event.accepted = false;
                        else if (root.mode === "apps" && root.filteredApps.length > 0)
                            root.moveAppSelection("left");
                        else
                            event.accepted = false;
                    }
                    Keys.onRightPressed: function(event) {
                        if (root.spotlightActive)
                            event.accepted = false;
                        else if (root.mode === "apps" && root.filteredApps.length > 0)
                            root.moveAppSelection("right");
                        else
                            event.accepted = false;
                    }
                    Keys.onReturnPressed: root.activateSelection()
                    Keys.onEnterPressed: root.activateSelection()
                }

                Text {
                    id: placeholder
                    anchors {
                        left: searchInput.left
                        right: searchInput.right
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.mode === "emoji"
                        ? "Buscar emojis…"
                        : root.mode === "clipboard"
                            ? "Buscar en el portapapeles…"
                            : "Buscar aplicaciones…"
                    color: Theme.textDim
                    font: searchInput.font
                    elide: Text.ElideRight
                    visible: searchInput.text.length === 0
                }

                Item {
                    id: clearButton
                    anchors {
                        right: escBadge.left
                        rightMargin: 4
                        verticalCenter: parent.verticalCenter
                    }
                    width: searchInput.text.length > 0 ? 26 : 0
                    height: 26
                    opacity: width > 0 ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
                    }

                    GlassCard {
                        anchors.fill: parent
                        radius: ShellLayout.retroRadius(13)
                        fill: Theme.chipHover
                        hovered: true
                        opacity: clearHover.hovered ? 1 : 0
                        visible: opacity > 0
                        bevel: 4
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: clearHover.hovered ? Theme.text : Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 18
                    }

                    HoverHandler {
                        id: clearHover
                        enabled: clearButton.width > 0
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: clearButton.width > 0
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchInput.text = "";
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                Rectangle {
                    id: escBadge
                    anchors {
                        right: parent.right
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    width: 30
                    height: 22
                    radius: ShellLayout.retroRadius(6)
                    color: Theme.surface

                    Text {
                        anchors.centerIn: parent
                        text: "Esc"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
            }

            Row {
                id: topControls
                anchors {
                    right: parent.right
                    top: parent.top
                }
                width: implicitWidth
                height: 46
                spacing: 8

                Rectangle {
                    id: viewToggle
                    visible: root.mode === "apps" && !root.spotlightActive
                    width: 38
                    height: 38
                    y: (topControls.height - height) / 2
                    radius: ShellLayout.retroRadius(19)
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: viewToggle.radius
                        fill: Theme.chip
                        hovered: viewToggleHover.hovered
                        bevel: 6
                    }

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 17
                        source: IconResolver.source(root.appsView === "grid"
                            ? "view-list" : "view-grid", "view-list")
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.iconTintMuted
                        }
                    }

                    HoverHandler {
                        id: viewToggleHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.appsView = root.appsView === "grid" ? "list" : "grid";
                            root.resetSelection();
                            Qt.callLater(function() {
                                if (root.active)
                                    searchInput.forceActiveFocus();
                            });
                        }
                    }
                }

                Rectangle {
                    id: modeTabsBox
                    width: modeTabsRow.implicitWidth + 8
                    height: 46
                    y: (topControls.height - height) / 2
                    radius: ShellLayout.retroRadius(23)
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: modeTabsBox.radius
                        fill: Theme.chip
                    }

                    Row {
                        id: modeTabsRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: root.modeTabs

                            delegate: Rectangle {
                                id: modeTab
                                width: modeTabRow.implicitWidth + 26
                                height: 38
                                radius: ShellLayout.retroRadius(19)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: ShellLayout.retroRadius(19)
                                    fill: Theme.chipHover
                                    active: root.mode === modelData.key
                                    hovered: modeTabHover.hovered
                                    bevel: 5
                                }

                                Row {
                                    id: modeTabRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    IconImage {
                                        anchors.verticalCenter: parent.verticalCenter
                                        implicitSize: 14
                                        source: IconResolver.source(modelData.icon,
                                            "application-x-executable")
                                        layer.enabled: true
                                        layer.effect: MultiEffect {
                                            colorization: 1.0
                                            colorizationColor: root.mode === modelData.key
                                                ? Theme.m3OnPrimary
                                                : Theme.iconTintMuted
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: root.mode === modelData.key
                                            ? Theme.m3OnPrimary
                                            : Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                }

                                HoverHandler {
                                    id: modeTabHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectMode(modelData.key)
                                }
                            }
                        }
                    }
                }
            }

            Item {
                id: scopeBar
                anchors {
                    top: searchBox.bottom
                    left: parent.left
                    right: parent.right
                    topMargin: 12
                }
                height: root.spotlightActive ? 26 : 0
                visible: root.spotlightActive

                Row {
                    id: scopeRow
                    spacing: 6

                    Repeater {
                        model: root.searchScopes

                        delegate: Rectangle {
                            id: scopeChip
                            readonly property bool active: root.effectiveScope === modelData.key
                            width: scopeLabel.implicitWidth + 22
                            height: 26
                            radius: ShellLayout.retroRadius(13)
                            color: "transparent"

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(13)
                                fill: Theme.chipHover
                                active: scopeChip.active
                                hovered: scopeHover.hovered
                                bevel: 4
                            }

                            Text {
                                id: scopeLabel
                                anchors.centerIn: parent
                                text: modelData.label
                                color: scopeChip.active ? Theme.m3OnPrimary : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            HoverHandler {
                                id: scopeHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectSpotlightScope(modelData.key)
                            }
                        }
                    }
                }
            }

            Item {
                id: body
                anchors {
                    top: scopeBar.bottom
                    topMargin: root.spotlightActive ? 10 : 0
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                clip: true

                // Recorrido del puntero por el cuerpo del menú. Se mide en
                // coordenadas de esta área, así que no salta cuando la lista
                // se desplaza con el teclado bajo un cursor quieto.
                HoverHandler {
                    onPointChanged: root.notePointerPosition(
                        point.position.x, point.position.y)
                }

                Item {
                    id: appsGridPane
                    anchors.fill: parent
                    visible: root.mode === "apps" && !root.spotlightActive
                        && root.appsView === "grid"

                    Column {
                        id: gridHeader
                        width: parent.width - 22
                        spacing: 6
                        visible: root.filteredApps.length > 0

                        Column {
                            width: parent.width
                            spacing: 4
                            visible: root.category === "all"
                                && root.recentApps.length > 0

                            Row {
                                spacing: 6

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitSize: 13
                                    source: IconResolver.source("document-open-recent",
                                        "document-open-recent")
                                    layer.enabled: true
                                    layer.effect: MultiEffect {
                                        colorization: 1.0
                                        colorizationColor: Theme.iconTintMuted
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Recientes"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Row {
                                spacing: 2

                                Repeater {
                                    id: recentRepeater
                                    model: root.recentApps

                                    delegate: Item {
                                        id: recentCell
                                        width: 96
                                        height: 100

                                        AppTile {
                                            id: recentTile
                                            anchors.fill: parent
                                            entry: modelData
                                            selected: recentTile.hovered
                                            dimmed: root.isHidden(modelData)
                                            onActivated: root.launchEntry(modelData)
                                            onHoverEntered: root.recentHovered = true
                                            onHoverExited: root.recentHovered = false
                                            onContextRequested: root.openTileMenu(modelData, recentCell)
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            spacing: 6

                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: 13
                                source: IconResolver.source("applications-all",
                                    "applications-all")
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: Theme.iconTintMuted
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.category === "all"
                                    ? "Todas las aplicaciones"
                                    : (root.categories[root.categories.findIndex(
                                        function(item) {
                                            return item.key === root.category;
                                        })] || {}).label
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            visible: root.showHidden
                            text: "Las apps ocultas van al final, atenuadas · Ctrl+H para esconderlas otra vez"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                        }
                    }

                    GridView {
                        id: appGrid
                        anchors {
                            top: gridHeader.bottom
                            topMargin: gridHeader.visible ? 8 : 0
                            left: parent.left
                            right: parent.right
                            rightMargin: 22
                            bottom: parent.bottom
                        }
                        visible: root.mode === "apps"
                            && !root.spotlightActive
                            && root.appsView === "grid"
                        model: root.filteredApps
                        reuseItems: false
                        cellWidth: root.appCellWidth
                        cellHeight: root.appCellHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        keyNavigationWraps: true

                        delegate: Item {
                            id: gridCell
                            width: appGrid.cellWidth
                            height: appGrid.cellHeight
                            // Ola de tiles: desfase capped por indice con micro-pop;
                            // al cerrar el desfase vale cero y la despedida es 1:1.
                            opacity: root.active ? 1 : 0
                            scale: root.active ? 1 : 0.95
                            transformOrigin: Item.Center
                            transform: Translate {
                                y: root.active ? 0 : Math.min(6 + index * 2, 18)
                                Behavior on y {
                                    NumberAnimation {
                                        duration: root.active ? root.animOpen : root.animClose
                                        easing.type: root.active ? Easing.OutQuint : Easing.OutCubic
                                    }
                                }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: root.active ? root.animOpen : root.animClose
                                    easing.type: root.active ? Easing.OutBack : Easing.OutCubic
                                    easing.overshoot: 1.02
                                }
                            }
                            Behavior on opacity {
                                SequentialAnimation {
                                    PauseAnimation {
                                        duration: root.active ? Math.min(index * 10, 150) : 0
                                    }
                                    NumberAnimation {
                                        duration: root.active ? root.animOpen : root.animClose
                                        easing.type: root.active ? Easing.OutQuint : Easing.OutCubic
                                    }
                                }
                            }

                            AppTile {
                                anchors.centerIn: parent
                                width: Math.min(146, parent.width - 8)
                                entry: modelData
                                selected: root.safeIndex === index
                                    && !root.recentHovered
                                dimmed: root.isHidden(modelData)
                                onActivated: root.launchEntry(modelData)
                                onHoverEntered: root.noteHover(index)
                                onHoverExited: root.noteHoverExit(index)
                                onContextRequested: root.openTileMenu(modelData, gridCell)
                            }
                        }

                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: {
                            const entry = appGrid.model[appGrid.currentIndex];
                            if (entry)
                                root.launchEntry(entry);
                        }
                    }

                    Item {
                        id: alphabetIndex
                        anchors {
                            right: parent.right
                            top: appGrid.top
                            bottom: appGrid.bottom
                        }
                        width: 18
                        visible: root.filteredApps.length > 1
                            && root.letterIndexes.length > 1
                            && root.appsView === "grid"

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Repeater {
                                model: root.letterIndexes

                                delegate: Rectangle {
                                    id: letterButton
                                    readonly property bool activeLetter:
                                        root.currentLetter === modelData.letter
                                    width: 18
                                    height: 16
                                    radius: ShellLayout.retroRadius(8)
                                    color: "transparent"

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: ShellLayout.retroRadius(8)
                                        fill: Theme.chipHover
                                        active: letterButton.activeLetter
                                        hovered: letterHover.hovered
                                        opacity: letterButton.activeLetter
                                            || letterHover.hovered ? 1 : 0
                                        visible: opacity > 0
                                        bevel: 3
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.letter
                                        color: letterButton.activeLetter
                                            ? Theme.m3OnPrimary
                                            : Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }

                                    HoverHandler {
                                        id: letterHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.jumpToLetter(modelData.index)
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: appsListPane
                    anchors.fill: parent
                    visible: root.mode === "apps" && !root.spotlightActive
                        && root.appsView === "list"

                    ListView {
                        id: appList
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: Math.min(244, parent.width * 0.36)
                        model: root.filteredApps
                        spacing: 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        keyNavigationWraps: true

                        delegate: Rectangle {
                            id: appListRow
                            readonly property bool selectedRow: root.safeIndex === index
                            width: appList.width
                            height: 52
                            radius: ShellLayout.retroRadius(12)
                            color: "transparent"

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(12)
                                fill: Theme.chipHover
                                hovered: true
                                opacity: appListRow.selectedRow || listRowHover.hovered
                                    ? 1 : 0
                                visible: opacity > 0
                                bevel: 5
                            }

                            Row {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    leftMargin: 10
                                    rightMargin: 10
                                    verticalCenter: parent.verticalCenter
                                }
                                height: 36
                                spacing: 10

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitSize: 30
                                    source: root.entryIcon(modelData)
                                    layer.enabled: ShellLayout.appMenuIconTint
                                    layer.effect: MultiEffect {
                                        colorization: 1.0
                                        colorizationColor: appListRow.selectedRow
                                            ? Theme.iconTint : Theme.iconTintMuted
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 40
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: root.entryName(modelData)
                                        color: appListRow.selectedRow
                                            ? Theme.text : Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        width: parent.width
                                        text: root.categoryLabel(modelData)
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }
                            }

                            HoverHandler {
                                id: listRowHover
                                cursorShape: Qt.PointingHandCursor
                                onHoveredChanged: {
                                    if (hovered)
                                        root.noteHover(index);
                                    else
                                        root.noteHoverExit(index);
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.chooseApp(index)
                                onDoubleClicked: root.launchEntry(modelData)
                            }
                        }

                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: {
                            const entry = appList.model[appList.currentIndex];
                            if (entry)
                                root.launchEntry(entry);
                        }
                    }

                    Item {
                        id: appDetail
                        anchors {
                            left: appList.right
                            leftMargin: 16
                            right: parent.right
                            top: parent.top
                            bottom: parent.bottom
                        }
                        visible: root.filteredApps.length > 0
                        readonly property var entry: root.selectedApp
                        readonly property var actions: root.quickActionsFor(root.selectedApp)

                        GlassCard {
                            anchors.fill: parent
                            radius: ShellLayout.retroRadius(18)
                            fill: Theme.chip
                        }

                        Flickable {
                            id: detailFlick
                            anchors.fill: parent
                            anchors.margins: 20
                            contentHeight: detailColumn.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height

                            Column {
                                id: detailColumn
                                width: detailFlick.width
                                spacing: 14

                                Row {
                                    width: parent.width
                                    spacing: 16

                                    Rectangle {
                                        width: 68
                                        height: 68
                                        radius: ShellLayout.retroRadius(18)
                                        color: Theme.surface

                                        IconImage {
                                            anchors.centerIn: parent
                                            implicitSize: 50
                                            source: root.entryIcon(appDetail.entry)
                                            layer.enabled: ShellLayout.appMenuIconTint
                                            layer.effect: MultiEffect {
                                                colorization: 1.0
                                                colorizationColor: Theme.iconTint
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 84
                                        spacing: 4

                                        Text {
                                            width: parent.width
                                            text: root.entryName(appDetail.entry)
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 20
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }

                                        Text {
                                            width: parent.width
                                            text: root.entrySubtitle(appDetail.entry)
                                            color: Theme.textDim
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            maximumLineCount: 2
                                        }
                                    }
                                }

                                Row {
                                    spacing: 8

                                    PillButton {
                                        label: "Abrir"
                                        icon: "media-playback-start"
                                        primary: true
                                        enabled: appDetail.entry !== null
                                        onActivated: root.launchEntry(appDetail.entry)
                                    }

                                    PillButton {
                                        label: root.isPinned(appDetail.entry)
                                            ? "Desanclar" : "Anclar"
                                        icon: root.isPinned(appDetail.entry)
                                            ? "non-starred" : "starred"
                                        enabled: appDetail.entry !== null
                                        onActivated: root.togglePin(appDetail.entry)
                                    }

                                    PillButton {
                                        label: "Ubicación"
                                        icon: "folder-open"
                                        enabled: appDetail.entry !== null
                                        onActivated: root.openEntryLocation(appDetail.entry)
                                    }
                                }

                                Text {
                                    text: "Acciones rápidas"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    topPadding: 4
                                }

                                Column {
                                    id: quickActionsColumn
                                    width: parent.width
                                    spacing: 4

                                    Repeater {
                                        model: appDetail.actions

                                        delegate: Rectangle {
                                            id: quickActionRow
                                            width: quickActionsColumn.width
                                            height: 42
                                            radius: ShellLayout.retroRadius(12)
                                            color: "transparent"

                                            GlassCard {
                                                anchors.fill: parent
                                                radius: ShellLayout.retroRadius(12)
                                                fill: Theme.chipHover
                                                hovered: true
                                                opacity: quickActionHover.hovered ? 1 : 0
                                                visible: opacity > 0
                                                bevel: 5
                                            }

                                            Row {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    leftMargin: 12
                                                    rightMargin: 12
                                                    verticalCenter: parent.verticalCenter
                                                }
                                                spacing: 10

                                                IconImage {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    implicitSize: 16
                                                    source: IconResolver.source(modelData.icon,
                                                        "application-x-executable")
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: parent.width - 26
                                                    text: modelData.name
                                                    color: Theme.text
                                                    font.family: Theme.fontUI
                                                    font.pixelSize: 12
                                                    font.weight: Font.Medium
                                                    elide: Text.ElideRight
                                                    maximumLineCount: 1
                                                }
                                            }

                                            HoverHandler {
                                                id: quickActionHover
                                                cursorShape: Qt.PointingHandCursor
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                acceptedButtons: Qt.LeftButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.action)
                                                        root.launchAction(modelData.action, appDetail.entry);
                                                    else
                                                        root.launchDetachedCommand(modelData.command, appDetail.entry);
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        visible: appDetail.actions.length === 0
                                        text: "Sin acciones rápidas"
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                    }
                                }

                                Text {
                                    text: root.usageSummary(appDetail.entry)
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                GridView {
                    id: emojiGrid
                    anchors.fill: parent
                    visible: root.mode === "emoji"
                    model: root.filteredEmojis
                    cellWidth: root.emojiCellWidth
                    cellHeight: root.emojiCellHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationWraps: true

                    delegate: Item {
                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        GlassCard {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: ShellLayout.retroRadius(12)
                            fill: Theme.chipHover
                            hovered: true
                            opacity: emojiHover.hovered ? 1 : 0
                            visible: opacity > 0
                            bevel: 4

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.char
                            font.family: "Noto Color Emoji"
                            font.pixelSize: 26
                        }

                        HoverHandler {
                            id: emojiHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.insertEmoji(modelData.char)
                        }
                    }

                    Keys.onEscapePressed: root.close()
                    Keys.onReturnPressed: {
                        const emoji = emojiGrid.model[emojiGrid.currentIndex];
                        if (emoji)
                            root.insertEmoji(emoji.char);
                    }
                }

                Item {
                    id: clipboardView
                    anchors.fill: parent
                    visible: root.mode === "clipboard"

                    Item {
                        id: clipboardHeader
                        width: parent.width
                        height: 28

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Portapapeles"
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        Item {
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            width: 54
                            height: 26
                            visible: root.clipboardItems.length > 0

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(13)
                                fill: Theme.chipHover
                                hovered: true
                                opacity: clearHistoryHover.hovered ? 1 : 0
                                visible: opacity > 0
                                bevel: 4
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Limpiar"
                                color: clearHistoryHover.hovered
                                    ? Theme.m3Primary
                                    : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }

                            HoverHandler {
                                id: clearHistoryHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearClipboard()
                            }
                        }
                    }

                    ListView {
                        id: clipboardList
                        anchors {
                            top: clipboardHeader.bottom
                            topMargin: 4
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        model: root.filteredClipboard
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Item {
                            id: clipDelegate

                            readonly property bool imagePreview: {
                                const low = String(modelData.text).toLowerCase();
                                return low.endsWith(".png") || low.endsWith(".jpg")
                                    || low.endsWith(".jpeg") || low.endsWith(".webp");
                            }

                            width: clipboardList.width
                            height: 140

                            // Dos capas: el chip se enciende con el hover y el
                            // contenido vive fuera de él para no heredar su
                            // opacidad (igual que los emojis y el raíl).
                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(12)
                                fill: Theme.chipHover
                                hovered: true
                                opacity: clipHover.hovered ? 1 : 0
                                visible: opacity > 0
                                bevel: 5

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durFast
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            Image {
                                id: clipImage
                                anchors {
                                    left: parent.left
                                    leftMargin: 14
                                    verticalCenter: parent.verticalCenter
                                }
                                width: 64
                                height: 64
                                // `source` se evalúa aunque la miniatura esté
                                // oculta: con el texto crudo, cada entrada del
                                // historial (HTML, URLs, rutas .rar) se abría
                                // como imagen y disparaba descargas y
                                // decodificaciones que no llevaban a nada.
                                source: clipDelegate.imagePreview
                                    ? modelData.text : ""
                                sourceSize.width: 64
                                sourceSize.height: 64
                                cache: false
                                asynchronous: true
                                fillMode: Image.PreserveAspectFit
                                visible: clipDelegate.imagePreview
                            }

                            Column {
                                anchors {
                                    left: clipDelegate.imagePreview
                                        ? clipImage.right : parent.left
                                    leftMargin: clipDelegate.imagePreview ? 12 : 14
                                    right: parent.right
                                    rightMargin: 14
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: root.preview(modelData.text)
                                    textFormat: Text.PlainText
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    text: root.formatTime(modelData.ts)
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                }
                            }

                            HoverHandler {
                                id: clipHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyClipboard(modelData.text)
                            }
                        }

                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: {
                            const item = clipboardList.model[clipboardList.currentIndex];
                            if (item)
                                root.copyClipboard(item.text);
                        }
                    }

                    Text {
                        visible: root.filteredClipboard.length === 0
                        anchors.centerIn: parent
                        text: searchInput.text.length > 0
                            ? "No hay coincidencias"
                            : "El historial está vacío"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 13
                    }
                }

                Item {
                    id: spotlightPane
                    anchors.fill: parent
                    visible: root.spotlightActive

                    ListView {
                        id: spotlightList
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: searchHintRow.top
                            bottomMargin: 6
                        }
                        model: root.spotlightItems
                        currentIndex: root.safeSpotlightIndex
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        section.property: "section"
                        section.delegate: Rectangle {
                            width: spotlightList.width
                            height: 26
                            color: "transparent"

                            Text {
                                anchors {
                                    left: parent.left
                                    bottom: parent.bottom
                                    leftMargin: 8
                                    bottomMargin: 4
                                }
                                text: section
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.6
                            }
                        }

                        delegate: Rectangle {
                            id: spotlightRow
                            readonly property bool isBest: modelData.best === true
                            width: spotlightList.width
                            height: spotlightRow.isBest ? 64 : 48
                            radius: ShellLayout.retroRadius(14)
                            color: "transparent"

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(14)
                                fill: Theme.chipHover
                                hovered: true
                                opacity: !spotlightRow.isBest
                                    && (root.safeSpotlightIndex === index
                                        || spotHover.hovered) ? 1 : 0
                            }

                            GlassCard {
                                anchors.fill: parent
                                radius: ShellLayout.retroRadius(14)
                                fill: Theme.m3Primary
                                active: true
                                opacity: spotlightRow.isBest ? 1 : 0
                            }

                            Row {
                                anchors {
                                    fill: parent
                                    leftMargin: spotlightRow.isBest ? 14 : 12
                                    rightMargin: 14
                                }
                                spacing: 12

                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: spotlightRow.isBest ? 40 : 30
                                    height: width

                                    Text {
                                        visible: modelData.kind === "emoji"
                                        anchors.centerIn: parent
                                        text: modelData.char || ""
                                        font.family: "Noto Color Emoji"
                                        font.pixelSize: spotlightRow.isBest ? 28 : 20
                                    }

                                    IconImage {
                                        visible: modelData.kind !== "emoji"
                                        anchors.centerIn: parent
                                        implicitSize: spotlightRow.isBest ? 34 : 24
                                        source: root.spotlightIconSource(modelData)
                                        layer.enabled: modelData.kind === "app"
                                            ? ShellLayout.appMenuIconTint
                                            : (spotlightRow.isBest
                                                && modelData.kind !== "emoji")
                                        layer.effect: MultiEffect {
                                            colorization: 1.0
                                            colorizationColor: modelData.kind === "app"
                                                ? (spotlightRow.isBest
                                                    ? Theme.m3OnPrimary
                                                    : Theme.iconTintMuted)
                                                : Theme.m3OnPrimary
                                        }
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - (spotlightRow.isBest ? 40 : 30)
                                        - 12 - (spotlightRow.isBest ? 76 : 0)
                                    spacing: 2

                                    Text {
                                        width: parent.width
                                        text: modelData.title || ""
                                        color: spotlightRow.isBest
                                            ? Theme.m3OnPrimary : Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: spotlightRow.isBest ? 14 : 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        width: parent.width
                                        text: modelData.subtitle || ""
                                        color: spotlightRow.isBest
                                            ? Theme.m3OnPrimary : Theme.textDim
                                        opacity: spotlightRow.isBest ? 0.8 : 1
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }

                                Row {
                                    visible: spotlightRow.isBest
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5

                                    Rectangle {
                                        width: 24
                                        height: 22
                                        radius: ShellLayout.retroRadius(6)
                                        color: Theme.m3OnPrimary
                                        opacity: 0.22

                                        Text {
                                            anchors.centerIn: parent
                                            text: "↵"
                                            color: Theme.m3OnPrimary
                                            font.pixelSize: 12
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.spotlightActionLabel(modelData)
                                        color: Theme.m3OnPrimary
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            HoverHandler {
                                id: spotHover
                                cursorShape: Qt.PointingHandCursor
                                onHoveredChanged: {
                                    // Al escribir, la lista se reconstruye y
                                    // la fila que queda bajo el puntero quieto
                                    // recibe hover sin que el ratón se mueva:
                                    // sólo selecciona si el ratón manda, si
                                    // no Enter abriría esa y no lo buscado.
                                    if (hovered) {
                                        root.hoveredSpotlightIndex = index;
                                        if (root.selector.mode === "mouse")
                                            root.spotlightIndex = index;
                                    } else if (root.hoveredSpotlightIndex === index) {
                                        root.hoveredSpotlightIndex = -1;
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activateSpotlight(index)
                            }
                        }

                        Keys.onEscapePressed: root.close()
                        Keys.onReturnPressed: root.activateSpotlight(root.safeSpotlightIndex)
                    }

                    Row {
                        id: searchHintRow
                        anchors {
                            left: parent.left
                            bottom: parent.bottom
                        }
                        height: 22
                        spacing: 14

                        Repeater {
                            model: root.searchHints

                            delegate: Row {
                                spacing: 5

                                GlassCard {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20
                                    height: 18
                                    radius: ShellLayout.retroRadius(5)
                                    fill: Theme.chip
                                    bevel: 3

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.key
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }

                    Text {
                        visible: root.spotlightItems.length === 0
                        anchors.centerIn: parent
                        text: root.spotlightEmptyText()
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 13
                    }
                }

                Text {
                    visible: root.mode === "apps" && !root.spotlightActive
                        && root.filteredApps.length === 0
                    anchors.centerIn: parent
                    text: "No hay aplicaciones"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                }

                Text {
                    visible: root.mode === "emoji" && root.filteredEmojis.length === 0
                    anchors.centerIn: parent
                    text: "No hay emojis"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                }
            }

            // Con el menú del tile abierto, un clic en cualquier parte de la
            // tarjeta lo cierra y se queda con el clic, como un menú de
            // contexto. Acepta todos los botones para que un clic derecho
            // fuera de la burbuja no le llegue a un tile de abajo.
            MouseArea {
                anchors.fill: parent
                z: 40
                enabled: root.tileMenuEntry !== null
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                onClicked: root.closeTileMenu()
            }

            // Menú flotante de la app (clic derecho sobre un tile). Mismo
            // lenguaje que los FloatingMenu de Configs rápidas: burbuja chip
            // con borde, asomo con escala desde el tile y filas de 32 px.
            Rectangle {
                id: tileMenu

                readonly property bool open: root.tileMenuEntry !== null
                // Debajo del tile no cabe: se abre hacia arriba, igual que
                // los FloatingMenu con `above`.
                readonly property bool above: root.tileMenuAnchor.y
                    + root.tileMenuAnchor.height + height + 6 > card.height - 8

                x: Math.max(8, Math.min(
                    root.tileMenuAnchor.x + root.tileMenuAnchor.width / 2 - width / 2,
                    card.width - width - 8))
                y: tileMenu.above
                    ? Math.max(8, root.tileMenuAnchor.y - height - 6)
                    : root.tileMenuAnchor.y + root.tileMenuAnchor.height + 6
                width: 244
                height: Math.min(tileMenuHolder.childrenRect.height + 16, 352)
                z: 50
                visible: opacity > 0
                opacity: tileMenu.open ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                }

                // Asoma desde el borde del tile con un leve escalado, para
                // que no aparezca de golpe sobre la cuadrícula.
                scale: tileMenu.open ? 1.0 : 0.96
                transformOrigin: tileMenu.above ? Item.Bottom : Item.Top
                Behavior on scale {
                    NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                }
                transform: Translate {
                    y: tileMenu.open ? 0 : (tileMenu.above ? 5 : -5)
                    Behavior on y {
                        NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                    }
                }

                radius: Theme.radius + 4
                color: "transparent"
                clip: true

                GlassCard {
                    anchors.fill: parent
                    radius: tileMenu.radius
                    fill: Theme.chip
                }

                Rectangle {
                    anchors.fill: parent
                    radius: tileMenu.radius
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.m3Outline
                }

                // Se traga los clics (y el hover) para que no lleguen a los
                // tiles que queden debajo de la burbuja.
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.AllButtons
                }

                Item {
                    id: tileMenuHolder
                    x: 8
                    y: 8
                    width: tileMenu.width - 16

                    Column {
                        id: tileMenuColumn
                        width: parent.width
                        spacing: 6

                        // Info de la app: icono, nombre y categoría, lo mismo
                        // que encabeza el panel de detalle del modo lista.
                        Row {
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                width: 44
                                height: 44
                                radius: ShellLayout.retroRadius(12)
                                color: Theme.surface

                                IconImage {
                                    anchors.centerIn: parent
                                    implicitSize: 30
                                    source: root.entryIcon(root.tileMenuEntry)
                                    layer.enabled: ShellLayout.appMenuIconTint
                                    layer.effect: MultiEffect {
                                        colorization: 1.0
                                        colorizationColor: Theme.iconTint
                                    }
                                }
                            }

                            Column {
                                width: parent.width - 54
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: root.entryName(root.tileMenuEntry)
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    width: parent.width
                                    text: root.entrySubtitle(root.tileMenuEntry)
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }
                        }

                        TileMenuRow {
                            label: "Abrir"
                            icon: "media-playback-start"
                            onActivated: root.launchEntry(root.tileMenuEntry)
                        }

                        TileMenuRow {
                            label: root.isPinned(root.tileMenuEntry)
                                ? "Desanclar" : "Anclar"
                            icon: root.isPinned(root.tileMenuEntry)
                                ? "non-starred" : "starred"
                            onActivated: {
                                root.togglePin(root.tileMenuEntry);
                                root.closeTileMenu();
                            }
                        }

                        TileMenuRow {
                            label: "Ubicación"
                            icon: "folder-open"
                            onActivated: root.openEntryLocation(root.tileMenuEntry)
                        }

                        TileMenuRow {
                            label: root.isHidden(root.tileMenuEntry)
                                ? "Mostrar" : "Ocultar"
                            icon: root.isHidden(root.tileMenuEntry)
                                ? "view-visible" : "view-hidden"
                            onActivated: {
                                root.toggleHide(root.tileMenuEntry);
                                root.closeTileMenu();
                            }
                        }

                        // Acciones estándar del .desktop (nueva ventana,
                        // perfil nuevo, etc.), como en el modo lista.
                        Repeater {
                            model: root.tileMenuActions

                            delegate: TileMenuRow {
                                label: modelData.name
                                icon: modelData.icon
                                onActivated: {
                                    if (modelData.action)
                                        root.launchAction(modelData.action, root.tileMenuEntry);
                                    else
                                        root.launchDetachedCommand(modelData.command, root.tileMenuEntry);
                                }
                            }
                        }

                        Text {
                            visible: root.tileMenuActions.length === 0
                            width: parent.width
                            topPadding: 2
                            text: "Sin acciones rápidas"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}

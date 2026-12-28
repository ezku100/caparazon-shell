import Quickshell
import Quickshell.Io
import QtQuick
import "DockEntries.js" as DockEntries

// Lógica de apps del dock reutilizada por la Barra dock.
// Lee y escribe el mismo ~/.config/caparazon/dock.json que el dock
// independiente (que se oculta mientras la Barra dock está activa), así que
// anclar, desanclar, lanzar y enfocar se comportan igual en ambos modos.
Item {
    id: root
    visible: false
    width: 0
    height: 0

    property string activeAppId: ""
    property var windowAppIds: []

    readonly property string openAppScript: decodeURIComponent(
        String(Qt.resolvedUrl("../secondmenu/openapp.sh")).replace(/^file:\/\//, ""))

    readonly property var defaultPinnedApps: [
        {
            key: "zen",
            name: "Zen Browser",
            entryId: "app.zen_browser.zen.desktop",
            icon: "app.zen_browser.zen",
            matches: ["app.zen_browser.zen", "zen"],
            command: ["flatpak", "run", "app.zen_browser.zen"],
            newCommand: ["flatpak", "run", "app.zen_browser.zen", "--blank-window"],
            pinned: true
        },
        {
            key: "steam",
            name: "Steam",
            entryId: "steam.desktop",
            icon: "steam",
            matches: ["steam"],
            command: ["steam"],
            newCommand: ["steam"],
            pinned: true
        },
        {
            key: "dolphin",
            name: "Dolphin",
            entryId: "org.kde.dolphin.desktop",
            icon: "org.kde.dolphin",
            matches: ["org.kde.dolphin", "dolphin"],
            command: ["dolphin"],
            newCommand: ["dolphin"],
            pinned: true
        },
        {
            key: "limusic",
            name: "limusic",
            entryId: "limusic.desktop",
            icon: "limusic-app",
            matches: ["limusic", "limusic-app"],
            command: ["limusic-app"],
            newCommand: ["limusic-app"],
            pinned: true
        },
        {
            key: "waydroid",
            name: "Waydroid",
            entryId: "Waydroid.desktop",
            icon: "waydroid",
            matches: ["waydroid"],
            command: ["waydroid", "first-launch"],
            newCommand: ["waydroid", "first-launch"],
            pinned: true
        }
    ]

    readonly property string configHome: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        return (xdg && xdg.length > 0) ? xdg : Quickshell.env("HOME") + "/.config";
    }
    readonly property string pinsPath: configHome + "/caparazon/dock.json"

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
            property var pinned: root.defaultPinnedApps
            property bool dockPinned: false
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.appEntryCache = {};
        }
    }

    readonly property var pinnedApps: pinsAdapter.pinned || []
    property var appEntryCache: ({})

    // Apps con ventanas abiertas que no están ancladas, agrupadas por appId.
    readonly property var runningApps: {
        const ids = root.windowAppIds || [];
        const seen = ({});
        const result = [];

        for (let i = 0; i < ids.length; ++i) {
            const raw = String(ids[i] || "");
            const id = normalizeId(raw);
            if (!id || seen[id])
                continue;

            let isPinned = false;
            for (let j = 0; j < root.pinnedApps.length; ++j) {
                if (matchesApp(root.pinnedApps[j], raw)) {
                    isPinned = true;
                    break;
                }
            }
            if (isPinned)
                continue;

            const entry = desktopEntryForAppId(raw);
            seen[id] = true;
            result.push({
                key: "running:" + id,
                name: entry && entry.name ? entry.name : displayName(raw),
                entryId: entry ? entry.id + ".desktop" : id + ".desktop",
                icon: entry && entry.icon ? entry.icon : raw,
                iconCandidates: DockEntries.iconCandidates(entry, raw),
                focusId: id,
                matches: [raw],
                command: [],
                newCommand: [],
                pinned: false
            });
        }

        return result;
    }

    readonly property var dockApps: root.pinnedApps.concat(root.runningApps)

    Process {
        id: windowActionProcess
        running: false
        property string target: ""
        property string active: ""

        command: [
            "caparazon-wm", "window-action",
            windowActionProcess.active,
            windowActionProcess.target
        ]
    }

    function normalizeId(id) {
        return String(id || "").toLowerCase().replace(/\.desktop$/, "");
    }

    function entryMatchesAppId(entry, id) {
        return DockEntries.matchesAppId(entry, id);
    }

    function desktopEntryForAppId(value) {
        const raw = String(value || "");
        if (!raw)
            return null;

        const id = normalizeId(raw);
        if (root.appEntryCache[id] !== undefined)
            return root.appEntryCache[id];

        const candidates = [raw, id];
        for (let i = 0; i < candidates.length; ++i) {
            const entry = DesktopEntries.byId(candidates[i]);
            if (entry) {
                root.appEntryCache[id] = entry;
                return entry;
            }
        }

        const guessed = DesktopEntries.heuristicLookup(raw)
            || DesktopEntries.heuristicLookup(id)
            || DesktopEntries.heuristicLookup(displayName(raw));
        if (guessed) {
            root.appEntryCache[id] = guessed;
            return guessed;
        }

        const entries = DesktopEntries.applications
            ? DesktopEntries.applications.values
            : [];
        for (let i = 0; i < entries.length; ++i) {
            const entry = entries[i];
            if (entry && DockEntries.matchesAppId(entry, raw)) {
                if (entries.length > 0)
                    root.appEntryCache[id] = entry;
                return entry;
            }
        }

        if (entries.length > 0)
            root.appEntryCache[id] = null;
        return null;
    }

    function matchesApp(app, appId) {
        const key = normalizeId(appId);
        if (!key)
            return false;

        const candidates = app.matches || [app.entryId];
        for (let i = 0; i < candidates.length; ++i) {
            if (key === normalizeId(candidates[i]))
                return true;
        }
        return false;
    }

    function appId(app) {
        if (!app)
            return "";
        if (app.focusId)
            return normalizeId(app.focusId);
        if (app.matches && app.matches.length > 0)
            return normalizeId(app.matches[0]);
        return normalizeId(app.entryId || app.key);
    }

    function isPinned(app) {
        const id = appId(app);
        if (!id)
            return false;
        for (let i = 0; i < root.pinnedApps.length; ++i) {
            if (matchesApp(root.pinnedApps[i], id))
                return true;
        }
        return false;
    }

    function desktopEntry(app) {
        if (!app)
            return null;
        const value = app.focusId
            || (app.matches && app.matches[0])
            || app.entryId
            || app.key;
        return desktopEntryForAppId(value)
            || DesktopEntries.heuristicLookup(app.name);
    }

    function cleanCommand(command) {
        const result = [];
        for (let i = 0; i < (command || []).length; ++i) {
            const arg = String(command[i]);
            if (arg.indexOf("@@") !== 0)
                result.push(arg);
        }
        return result;
    }

    function matchesFor(app, id) {
        const result = [];
        const candidates = [id, app.focusId, app.entryId]
            .concat(app.matches || []);
        for (let i = 0; i < candidates.length; ++i) {
            const candidate = normalizeId(candidates[i]);
            if (candidate && result.indexOf(candidate) === -1)
                result.push(candidate);
        }
        return result;
    }

    function savePinned(list) {
        pinsAdapter.pinned = list;
        pinsFile.writeAdapter();
    }

    function pinApp(app) {
        if (!app || isPinned(app))
            return;

        const entry = desktopEntry(app);
        const id = entry ? entry.id : appId(app);
        const command = entry && entry.command && entry.command.length > 0
            ? cleanCommand(entry.command)
            : (app.command || []);
        const newCommand = app.newCommand && app.newCommand.length > 0
            ? app.newCommand
            : command;

        const pinnedApp = {
            key: "pinned:" + id,
            name: entry && entry.name ? entry.name : app.name,
            entryId: entry ? entry.id + ".desktop" : (app.entryId || id + ".desktop"),
            icon: entry && entry.icon ? entry.icon : app.icon,
            matches: matchesFor(app, id),
            command: command,
            newCommand: newCommand,
            pinned: true
        };

        savePinned(root.pinnedApps.concat([pinnedApp]));
    }

    function unpinApp(app) {
        const id = appId(app);
        if (!id)
            return;
        const next = [];
        for (let i = 0; i < root.pinnedApps.length; ++i) {
            if (!matchesApp(root.pinnedApps[i], id))
                next.push(root.pinnedApps[i]);
        }
        if (next.length !== root.pinnedApps.length)
            savePinned(next);
    }

    function countFor(app) {
        let count = 0;
        const ids = root.windowAppIds || [];
        for (let i = 0; i < ids.length; ++i) {
            if (matchesApp(app, ids[i]))
                ++count;
        }
        return count;
    }

    function isFocused(app) {
        return matchesApp(app, root.activeAppId);
    }

    function displayName(appId) {
        let name = normalizeId(appId);
        if (name.indexOf("org.kde.") === 0)
            name = name.substring(8);
        name = name.replace(/[._-]+/g, " ").trim();
        return name ? name.charAt(0).toUpperCase() + name.slice(1) : appId;
    }

    function targetIdsFor(app) {
        const ids = [];
        const candidates = [app.focusId, app.entryId].concat(app.matches || []);
        for (let i = 0; i < candidates.length; ++i) {
            const id = normalizeId(candidates[i]);
            if (id && ids.indexOf(id) === -1)
                ids.push(id);
        }
        return ids;
    }

    function activateApp(app) {
        const ids = targetIdsFor(app);
        if (ids.length === 0)
            return;

        windowActionProcess.target = ids.join("|");
        windowActionProcess.active = root.activeAppId;

        if (windowActionProcess.running) {
            windowActionProcess.running = false;
            Qt.callLater(function() {
                windowActionProcess.running = true;
            });
            return;
        }

        windowActionProcess.running = true;
    }

    function launch(app, newInstance) {
        if (!app)
            return;
        // Las apps que ya tienen ventanas se enfocan en vez de duplicarse.
        if (app.pinned === false || (!newInstance && countFor(app) > 0)) {
            activateApp(app);
            return;
        }

        const command = newInstance ? app.newCommand : app.command;
        if (command && command.length > 0) {
            Quickshell.execDetached(
                ["systemd-run", "--user", "--scope", "--collect"]
                    .concat(command));
            return;
        }

        if (app.entryId)
            Quickshell.execDetached([root.openAppScript, app.entryId]);
    }
}

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../../theme"
import "../../components"
import "../icons"
import "DockEntries.js" as DockEntries
import "../../theme/BarDockFusion.js" as BarDockFusion

// Dock compacto embebido en la propia línea de la barra. Sustituye al panel
// del dock cuando ambos comparten borde: una sola fila/columna, sin capas
// superpuestas entre la barra y el dock.
Item {
    id: root

    property string placement: "top"
    property bool vertical: false
    property var windowAppIds: []
    property string activeAppId: ""
    property var menuState: null
    property var barScreen: null
    // Largo máximo disponible dentro de la línea de la barra.
    property real maxLength: 100000

    signal musicRequested()
    signal swipeRequested(string direction)

    readonly property int buttonBox: 40
    readonly property int buttonSpacing: 6
    readonly property real compactScale: root.buttonBox / 44
    // La tarjeta del reproductor ocupa el mismo alto visible que la barra.
    readonly property real musicScale: root.vertical
        ? root.buttonBox / 44 : root.buttonBox / 42
    readonly property real musicWidth: root.vertical
        ? root.buttonBox : Math.round(256 * root.musicScale)
    readonly property real musicHeight: root.vertical
        ? Math.round(42 * root.musicScale) : root.buttonBox
    readonly property string openAppScript: decodeURIComponent(
        String(Qt.resolvedUrl("../secondmenu/openapp.sh")).replace(/^file:\/\//, ""))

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
            property var pinned: DockEntries.defaultPinnedApps()
            property bool dockPinned: false
            property real dockScale: 1.0
            property bool dockRecolor: true
            property real dockRecolorStrength: 1.0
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

    readonly property var runningApps: {
        const ids = root.windowAppIds || [];
        const seen = ({});
        const result = [];
        for (let i = 0; i < ids.length; ++i) {
            const raw = String(ids[i] || "");
            const id = root.normalizeId(raw);
            if (!id || seen[id])
                continue;
            let isPinned = false;
            for (let j = 0; j < root.pinnedApps.length; ++j) {
                if (root.matchesApp(root.pinnedApps[j], raw)) {
                    isPinned = true;
                    break;
                }
            }
            if (isPinned)
                continue;
            const entry = root.desktopEntryForAppId(raw);
            seen[id] = true;
            result.push({
                key: "running:" + id,
                name: entry && entry.name ? entry.name : root.displayName(raw),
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
    readonly property bool hasMusic: musicWidget.hasPlayer
    readonly property real naturalLength: {
        const apps = root.dockApps.length;
        const count = apps + (root.hasMusic ? 1 : 0);
        if (count <= 0)
            return 0;
        const musicSize = root.vertical ? root.musicHeight : root.musicWidth;
        return apps * root.buttonBox
            + (root.hasMusic ? musicSize : 0)
            + (count - 1) * root.buttonSpacing;
    }
    readonly property real effectiveLength:
        BarDockFusion.inlineDockWidth(root.naturalLength, root.maxLength)
    // Si el espacio no alcanza, encoge el grupo completo para mostrar todos
    // los iconos en vez de recortarlos.
    readonly property real fitRatio:
        root.naturalLength > 0 && root.maxLength > 0
            ? Math.min(1, root.maxLength / root.naturalLength) : 1

    readonly property bool recolorEnabled: pinsAdapter.dockRecolor !== false
    readonly property real recolorStrength: {
        const value = Number(pinsAdapter.dockRecolorStrength);
        return isFinite(value) ? Math.max(0.2, Math.min(1.0, value)) : 1.0;
    }

    visible: (root.dockApps.length > 0 || root.hasMusic)
        && root.effectiveLength > 0
    implicitWidth: root.vertical ? root.buttonBox : root.effectiveLength
    implicitHeight: root.vertical ? root.effectiveLength : root.buttonBox
    width: implicitWidth
    height: implicitHeight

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

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        interactive: root.vertical
            ? contentHeight > height
            : contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: root.vertical ? width : root.effectiveLength
        contentHeight: root.vertical ? root.effectiveLength : height

        Row {
            id: dockRow
            visible: !root.vertical
            spacing: root.buttonSpacing
            scale: root.fitRatio
            transformOrigin: Item.TopLeft
            y: Math.round((flick.height - height * root.fitRatio) / 2)

            Item {
                visible: musicWidget.hasPlayer
                width: visible ? root.musicWidth : 0
                height: root.buttonBox

                MusicWidget {
                    id: musicWidget
                    anchors.centerIn: parent
                    scale: root.musicScale
                    transformOrigin: Item.Center
                    orientationActive: !root.vertical
                    compact: false
                    swipeEnabled: true
                    onActivated: root.musicRequested()
                    onSwipeRequested: function(direction) {
                        root.swipeRequested(direction);
                    }
                }
            }

            Repeater {
                model: root.dockApps

                delegate: Item {
                    id: compactSlot
                    required property var modelData
                    width: root.buttonBox
                    height: root.buttonBox

                    DockApp {
                        anchors.centerIn: parent
                        scale: root.compactScale
                        transformOrigin: Item.Center
                        dragEnabled: false
                        swipeEnabled: true
                        app: compactSlot.modelData
                        instanceCount: root.countFor(compactSlot.modelData)
                        focused: root.isFocused(compactSlot.modelData)
                        placement: root.placement
                        recolorEnabled: root.recolorEnabled
                        recolorStrength: root.recolorStrength
                        onActivated: function(newInstance) {
                            appMenu.close();
                            root.launch(compactSlot.modelData, newInstance);
                        }
                        onMenuRequested: function(anchor) {
                            root.openAppMenu(compactSlot.modelData, compactSlot);
                        }
                        onSwipeRequested: function(direction) {
                            root.swipeRequested(direction);
                        }
                    }
                }
            }
        }

        Column {
            id: dockColumn
            visible: root.vertical
            spacing: root.buttonSpacing
            scale: root.fitRatio
            transformOrigin: Item.TopLeft
            x: Math.round((flick.width - width * root.fitRatio) / 2)

            Item {
                visible: musicTile.hasPlayer
                width: visible ? root.buttonBox : 0
                height: visible ? root.musicHeight : 0

                MusicWidget {
                    id: musicTile
                    anchors.centerIn: parent
                    scale: root.musicScale
                    transformOrigin: Item.Center
                    orientationActive: root.vertical
                    compact: true
                    swipeEnabled: true
                    onActivated: root.musicRequested()
                    onSwipeRequested: function(direction) {
                        root.swipeRequested(direction);
                    }
                }
            }

            Repeater {
                model: root.dockApps

                delegate: Item {
                    id: compactVerticalSlot
                    required property var modelData
                    width: root.buttonBox
                    height: root.buttonBox

                    DockApp {
                        anchors.centerIn: parent
                        scale: root.compactScale
                        transformOrigin: Item.Center
                        dragEnabled: false
                        swipeEnabled: true
                        app: compactVerticalSlot.modelData
                        instanceCount: root.countFor(compactVerticalSlot.modelData)
                        focused: root.isFocused(compactVerticalSlot.modelData)
                        placement: root.placement
                        recolorEnabled: root.recolorEnabled
                        recolorStrength: root.recolorStrength
                        onActivated: function(newInstance) {
                            appMenu.close();
                            root.launch(compactVerticalSlot.modelData, newInstance);
                        }
                        onMenuRequested: function(anchor) {
                            root.openAppMenu(compactVerticalSlot.modelData,
                                compactVerticalSlot);
                        }
                        onSwipeRequested: function(direction) {
                            root.swipeRequested(direction);
                        }
                    }
                }
            }
        }
    }

    DockMenu {
        id: appMenu
        menuState: root.menuState
        placement: root.placement

        onPinRequested: root.pinApp(appMenu.app)
        onUnpinRequested: root.unpinApp(appMenu.app)
        onNewWindowRequested: root.launch(appMenu.app, true)
    }

    PanelWindow {
        id: menuClickCatcher
        screen: root.barScreen
        visible: appMenu.opened || appMenu.closing
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        exclusiveZone: 0
        focusable: false
        color: "transparent"
        WlrLayershell.namespace: "utility"

        mask: Region {
            x: 0
            y: 0
            width: root.barScreen ? root.barScreen.width : 0
            height: root.barScreen ? root.barScreen.height : 0
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: appMenu.close()
        }
    }

    function normalizeId(id) {
        return String(id || "").toLowerCase().replace(/\.desktop$/, "");
    }

    function desktopEntryForAppId(value) {
        const raw = String(value || "");
        if (!raw)
            return null;
        const id = root.normalizeId(raw);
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
            || DesktopEntries.heuristicLookup(root.displayName(raw));
        if (guessed) {
            root.appEntryCache[id] = guessed;
            return guessed;
        }
        const entries = DesktopEntries.applications
            ? DesktopEntries.applications.values : [];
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
        const key = root.normalizeId(appId);
        if (!key)
            return false;
        const candidates = app.matches || [app.entryId];
        for (let i = 0; i < candidates.length; ++i) {
            if (key === root.normalizeId(candidates[i]))
                return true;
        }
        return false;
    }

    function appId(app) {
        if (!app)
            return "";
        if (app.focusId)
            return root.normalizeId(app.focusId);
        if (app.matches && app.matches.length > 0)
            return root.normalizeId(app.matches[0]);
        return root.normalizeId(app.entryId || app.key);
    }

    function isPinned(app) {
        const id = root.appId(app);
        if (!id)
            return false;
        for (let i = 0; i < root.pinnedApps.length; ++i) {
            if (root.matchesApp(root.pinnedApps[i], id))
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
        return root.desktopEntryForAppId(value)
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
        const candidates = [id, app.focusId, app.entryId].concat(app.matches || []);
        for (let i = 0; i < candidates.length; ++i) {
            const candidate = root.normalizeId(candidates[i]);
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
        if (!app || root.isPinned(app))
            return;
        const entry = root.desktopEntry(app);
        const id = entry ? entry.id : root.appId(app);
        const command = entry && entry.command && entry.command.length > 0
            ? root.cleanCommand(entry.command) : (app.command || []);
        const newCommand = app.newCommand && app.newCommand.length > 0
            ? app.newCommand : command;
        const pinnedApp = {
            key: "pinned:" + id,
            name: entry && entry.name ? entry.name : app.name,
            entryId: entry ? entry.id + ".desktop" : (app.entryId || id + ".desktop"),
            icon: entry && entry.icon ? entry.icon : app.icon,
            matches: root.matchesFor(app, id),
            command: command,
            newCommand: newCommand,
            pinned: true
        };
        root.savePinned(root.pinnedApps.concat([pinnedApp]));
    }

    function unpinApp(app) {
        const id = root.appId(app);
        if (!id)
            return;
        const next = [];
        for (let i = 0; i < root.pinnedApps.length; ++i) {
            if (!root.matchesApp(root.pinnedApps[i], id))
                next.push(root.pinnedApps[i]);
        }
        if (next.length !== root.pinnedApps.length)
            root.savePinned(next);
    }

    function openAppMenu(app, anchorItem) {
        if (!app || !anchorItem)
            return;
        const id = root.appId(app);
        const openId = appMenu.app ? root.appId(appMenu.app) : "";
        if (appMenu.opened && id && id === openId) {
            appMenu.close();
            return;
        }
        if (appMenu.opened)
            appMenu.close();
        appMenu.app = app;
        appMenu.entry = root.desktopEntry(app);
        appMenu.pinned = root.isPinned(app);
        appMenu.anchorItem = anchorItem;
        Qt.callLater(function() { appMenu.open(); });
    }

    function countFor(app) {
        let count = 0;
        const ids = root.windowAppIds || [];
        for (let i = 0; i < ids.length; ++i) {
            if (root.matchesApp(app, ids[i]))
                ++count;
        }
        return count;
    }

    function isFocused(app) {
        return root.matchesApp(app, root.activeAppId);
    }

    function displayName(appId) {
        let name = root.normalizeId(appId);
        if (name.indexOf("org.kde.") === 0)
            name = name.substring(8);
        name = name.replace(/[._-]+/g, " ").trim();
        return name ? name.charAt(0).toUpperCase() + name.slice(1) : appId;
    }

    function targetIdsFor(app) {
        const ids = [];
        const candidates = [app.focusId, app.entryId].concat(app.matches || []);
        for (let i = 0; i < candidates.length; ++i) {
            const id = root.normalizeId(candidates[i]);
            if (id && ids.indexOf(id) === -1)
                ids.push(id);
        }
        return ids;
    }

    function activateApp(app) {
        const ids = root.targetIdsFor(app);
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
        if (app.pinned === false || (!newInstance && root.countFor(app) > 0)) {
            root.activateApp(app);
            return;
        }
        const command = newInstance ? app.newCommand : app.command;
        if (command && command.length > 0) {
            Quickshell.execDetached(
                ["systemd-run", "--user", "--scope", "--collect"].concat(command));
            return;
        }
        if (app.entryId)
            Quickshell.execDetached([root.openAppScript, app.entryId]);
    }
}

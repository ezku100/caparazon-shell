import Quickshell
import QtQuick
import "../../theme"
import "../../components"
import "../dock"
import "BarDockLayout.js" as BarDockLayout

// Barra dock vertical: mismo orden que la horizontal de arriba abajo.
// Arriba lanzador, escritorios, reloj/aviso y música compacta; al centro
// exacto la tira de apps; abajo bandeja y controles de sistema acabando
// en el apagado.
Item {
    id: root

    anchors.fill: parent

    property var host: null
    property var apps: null

    property alias tray: tray

    readonly property bool atLeft: root.host ? root.host.atLeft : true
    readonly property real centerX: root.atLeft
        ? Theme.barHeight / 2
        : root.width - Theme.barHeight / 2
    readonly property int edgeInset: root.host ? root.host.edgeInset : 0
    readonly property int edgeMargin: Theme.padH + root.edgeInset
    // La Barra dock respira 2 px más arriba y abajo que la barra normal:
    // el lanzador y el apagado no quedan pegados a los extremos. Los
    // laterales (el grosor) no se tocan.
    readonly property int endMargin: root.edgeMargin + 2

    readonly property bool musicPresent: musicVertical.hasTrack
    readonly property int centerCount: root.apps ? root.apps.dockApps.length : 0

    readonly property var plan: BarDockLayout.plan({
        length: root.height,
        margin: root.endMargin,
        clusterGap: 10,
        itemGap: 14,
        launcher: 26,
        workspaces: workspaces.implicitHeight,
        clockFull: clockSlot.verticalHeight,
        clockCompact: clockSlot.verticalHeight,
        hasTrack: root.musicPresent,
        musicFull: 38,
        musicMini: 38,
        trayCount: tray.itemCount,
        trayExpanded: tray.itemCount > 0 ? tray.itemCount * 28 + 38 : 0,
        trayCollapsed: 26,
        trayGap: 16,
        statusAll: statusIcons.allStatusCount,
        statusActive: statusIcons.activeStatusCount,
        statusItemLen: 26,
        statusSpacing: 4,
        centerCount: root.centerCount,
        itemSize: 36,
        itemSpacing: 5,
        overflowSize: 36,
        maxVisible: ShellLayout.barDockMaxApps,
        expandCenter: root.height >= 1000
    })

    readonly property int visibleApps: Math.min(
        root.centerCount, Math.max(0, root.plan.visibleApps))

    readonly property bool popupOpen: appMenu.opened || overflow.opened
        || musicVertical.controlsOpen || tray.popupOpened
        || clockSlot.captureOpen || FloatingMenus.active !== null

    readonly property bool islands: ShellLayout.shellIslands
    readonly property bool modMenu: (Modules.revision, Modules.enabled("bardock", "menu"))
    readonly property bool modWorkspaces: (Modules.revision, Modules.enabled("bardock", "workspaces"))
    readonly property bool modClock: (Modules.revision, Modules.enabled("bardock", "clock"))
    readonly property bool modMusic: (Modules.revision, Modules.enabled("bardock", "music"))
    readonly property bool modApps: (Modules.revision, Modules.enabled("bardock", "apps"))
    readonly property bool modTray: (Modules.revision, Modules.enabled("bardock", "tray"))
    readonly property bool modStatus: (Modules.revision, Modules.enabled("bardock", "status"))
    readonly property bool modSession: (Modules.revision, Modules.enabled("bardock", "session"))
    readonly property var extraModules: {
        const rev = Modules.revision;
        const disksRev = MountedDisks.revision;
        return ["disks", "downloads", "trash"]
            .filter(id => Modules.enabled("bardock", id)
                && (id !== "disks" || MountedDisks.hasDisks))
            .sort((a, b) => Modules.rank("bardock", a) - Modules.rank("bardock", b));
    }
    readonly property real islandPad: 6
    readonly property bool musicShown: musicVertical.visible
    readonly property var islandYs: [
        topCluster.y + launcher.y - islandPad,
        topCluster.y + workspaces.y - islandPad,
        topCluster.y + clockSlot.y - islandPad - 6,
        topCluster.y + musicVertical.y - islandPad,
        centerStrip.y - islandPad,
        bottomCluster.y + tray.y - islandPad,
        bottomCluster.y + statusIcons.y - islandPad,
        bottomCluster.y + statusIcons.y + statusIcons.powerY - islandPad,
        bottomCluster.y + extraGroup.y - islandPad
    ]
    readonly property var islandHs: [
        launcher.height + islandPad * 2,
        workspaces.height + islandPad * 2,
        clockSlot.height + islandPad * 2 + 12,
        musicVertical.height + islandPad * 2,
        centerStrip.height + islandPad * 2,
        tray.height + islandPad * 2,
        statusIcons.powerY - 26 + islandPad * 2,
        statusIcons.powerHeight + islandPad * 2,
        extraGroup.height + islandPad * 2
    ]
    readonly property var islandShown: [
        root.modMenu, root.modWorkspaces, root.modClock,
        root.musicShown && root.modMusic,
        root.modApps && root.centerCount > 0,
        root.modTray && tray.itemCount > 0, root.modStatus,
        root.modSession, root.extraModules.length > 0
    ]

    function openContextMenu(app, anchor) {
        if (!app || !anchor || !root.apps)
            return;
        const id = root.apps.appId(app);
        const openId = appMenu.app ? root.apps.appId(appMenu.app) : "";
        if (appMenu.opened && id && id === openId) {
            appMenu.close();
            return;
        }
        if (appMenu.opened)
            appMenu.close();
        if (overflow.opened)
            overflow.close();
        tray.closePopup();
        appMenu.app = app;
        appMenu.entry = root.apps.desktopEntry(app);
        appMenu.pinned = root.apps.isPinned(app);
        appMenu.anchorItem = anchor;
        Qt.callLater(function() { appMenu.open(); });
    }

    function closePopups() {
        if (appMenu.opened)
            appMenu.close();
        if (overflow.opened)
            overflow.close();
        tray.closePopup();
    }

    function launch(app, newInstance) {
        if (!root.apps || !app)
            return;
        root.closePopups();
        root.apps.launch(app, newInstance);
    }

    // Islas: menú, escritorios, hora, música, apps, bandeja, sistema,
    // sesión y extras (descargas y papelera en la suya).
    Repeater {
        model: root.islands ? 9 : 0
        GlassCard {
            required property int index
            visible: root.islandShown[index]
            radius: Theme.capsuleRadius
            comicStrong: true
            fill: Theme.comic ? Qt.darker(Theme.m3Primary, 1.9) : Theme.surface
            x: root.centerX - Theme.barHeight / 2
            y: root.islandYs[index]
            width: Theme.barHeight
            height: root.islandHs[index]
            Behavior on y {
                enabled: index !== 5 && index !== 3
                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
            }
            Behavior on height {
                enabled: index !== 5 && index !== 3
                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
            }
        }
    }

    // ── Arriba ───────────────────────────────────────────────────────────
    Column {
        id: topCluster

        width: Theme.barHeight
        x: Math.round(root.centerX - width / 2)
        y: root.endMargin
        spacing: root.islands ? 24 : 14

        LauncherButton {
            id: launcher
            visible: root.modMenu
            anchors.horizontalCenter: parent.horizontalCenter
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openAppMenu();
            }
        }

        Workspaces {
            id: workspaces
            visible: root.modWorkspaces
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            screenName: root.host && root.host.screen
                ? root.host.screen.name : ""
            service: root.host ? root.host.workspacesService : null
        }

        BarDockClockSlot {
            id: clockSlot
            visible: root.modClock
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            // Barra dock: sólo hora para ahorrar espacio.
            compact: true
            tipAbove: false
            barAtLeft: root.atLeft
            notificationServer: root.host ? root.host.notificationServer : null
            suppressed: root.host && root.host.quickState
                ? root.host.quickState.doNotDisturb : false
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openSecondMenu();
            }
        }

        BarDockMusicVertical {
            id: musicVertical
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.modMusic && root.musicPresent && root.plan.music !== "hidden"
            barAtLeft: root.atLeft
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openMusicMenu();
            }
        }
    }

    // ── Centro exacto: tira de apps en columna ───────────────────────────
    BarDockAppStrip {
        id: centerStrip
        visible: root.modApps

        x: Math.round(root.centerX - width / 2)
        y: Math.round(root.plan.centerOffset - height / 2)
        vertical: true
        placement: root.host ? root.host.position : "left"
        apps: root.apps
        plan: root.plan
        overflowOpened: overflow.opened
        onLaunchRequested: function(app, newInstance) {
            root.launch(app, newInstance);
        }
        onMenuRequested: function(app, anchor) {
            root.openContextMenu(app, anchor);
        }
        onOverflowRequested: {
            if (overflow.opened) {
                overflow.close();
            } else {
                if (appMenu.opened)
                    appMenu.close();
                tray.closePopup();
                overflow.show();
            }
        }
    }

    // ── Abajo: bandeja y controles de sistema ────────────────────────────
    Column {
        id: bottomCluster

        width: Theme.barHeight
        x: Math.round(root.centerX - width / 2)
        y: parent.height - root.endMargin - height
        spacing: root.islands ? 20 : 16

        Column {
            id: extraGroup
            visible: root.extraModules.length > 0
            spacing: 5
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: root.extraModules
                delegate: ExtraModuleButton {
                    required property string modelData
                    kind: modelData
                    cellSize: 36
                    iconSize: 22
                    placement: root.host ? root.host.position : "left"
                }
            }
        }

        Tray {
            id: tray
            visible: root.modTray
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            barAtLeft: root.atLeft
            trayMenuState: root.host ? root.host.trayMenuState : null
            menusAbove: true
            layoutCollapsed: root.plan.trayCollapsed
        }

        BarDockStatusIcons {
            id: statusIcons
            showStatus: root.modStatus
            showSession: root.modSession
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            separatedPower: root.islands
            hideInactive: root.plan.hideInactiveStatus
            onQuickSettingsRequested: {
                root.closePopups();
                if (root.host)
                    root.host.openSecondMenu("rapidas");
            }
            onAudioRequested: {
                root.closePopups();
                if (root.host)
                    root.host.openSecondMenu("audio");
            }
            onEnergyRequested: {
                root.closePopups();
                if (root.host)
                    root.host.openSecondMenu("energia");
            }
            onPowerRequested: {
                root.closePopups();
                if (root.host)
                    root.host.openPowerMenu();
            }
        }
    }

    DockMenu {
        id: appMenu
        menuState: root.host ? root.host.trayMenuState : null
        placement: root.host ? root.host.position : "left"
        onPinRequested: if (root.apps) root.apps.pinApp(appMenu.app)
        onUnpinRequested: if (root.apps) root.apps.unpinApp(appMenu.app)
        onNewWindowRequested: if (root.apps)
            root.apps.launch(appMenu.app, true)
    }

    BarDockOverflowPopup {
        id: overflow

        anchorItem: centerStrip.overflowButton
        placement: root.host ? root.host.position : "left"
        apps: centerStrip.hiddenApps
        runningApps: centerStrip.hiddenRunning
        pinnedApps: centerStrip.hiddenPinned
        appsApi: root.apps
        onLaunchRequested: function(app, newInstance) {
            root.launch(app, newInstance);
        }
        onMenuRequested: function(app, anchor) {
            root.openContextMenu(app, anchor);
        }
    }

    Loader {
        active: overflow.opened || tray.popupOpened
        sourceComponent: Component {
            BarDockClickCatcher {
                host: root.host
                opened: true
                onDismissed: {
                    overflow.close();
                    tray.closePopup();
                }
            }
        }
    }
}

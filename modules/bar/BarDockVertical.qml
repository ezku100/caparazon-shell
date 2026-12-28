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
        overflowSize: 36
    })

    readonly property int visibleApps: Math.min(
        root.centerCount, Math.max(0, root.plan.visibleApps))

    readonly property bool popupOpen: appMenu.opened || overflow.opened
        || musicVertical.controlsOpen || tray.popupOpened
        || clockSlot.captureOpen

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

    // ── Arriba ───────────────────────────────────────────────────────────
    Column {
        id: topCluster

        width: Theme.barHeight
        x: Math.round(root.centerX - width / 2)
        y: root.endMargin
        spacing: 14

        LauncherButton {
            id: launcher
            anchors.horizontalCenter: parent.horizontalCenter
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openAppMenu();
            }
        }

        Workspaces {
            id: workspaces
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            screenName: root.host && root.host.screen
                ? root.host.screen.name : ""
            service: root.host ? root.host.workspacesService : null
        }

        BarDockClockSlot {
            id: clockSlot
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
            visible: root.musicPresent && root.plan.music !== "hidden"
            barAtLeft: root.atLeft
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openMusicMenu();
            }
        }
    }

    // ── Centro exacto: tira de apps en columna ───────────────────────────
    Column {
        id: centerStrip

        width: 36
        x: Math.round(root.centerX - width / 2)
        y: Math.round((parent.height - height) / 2)
        spacing: 5

        Repeater {
            model: root.visibleApps

            delegate: DockApp {
                id: appTile
                required property int index

                readonly property var appModel: root.apps
                    && index < root.apps.dockApps.length
                    ? root.apps.dockApps[index] : null

                width: 36
                height: 36
                app: appTile.appModel
                instanceCount: appTile.appModel && root.apps
                    ? root.apps.countFor(appTile.appModel) : 0
                focused: appTile.appModel && root.apps
                    ? root.apps.isFocused(appTile.appModel) : false
                placement: root.host ? root.host.position : "left"
                onActivated: function(newInstance) {
                    root.launch(appTile.appModel, newInstance);
                }
                onMenuRequested: function(anchor) {
                    root.openContextMenu(appTile.appModel, anchor);
                }
            }
        }

        BarDockOverflowButton {
            id: overflowButton

            visible: root.plan.overflow
            opened: overflow.opened
            onActivated: {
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
    }

    // ── Abajo: bandeja y controles de sistema ────────────────────────────
    Column {
        id: bottomCluster

        width: Theme.barHeight
        x: Math.round(root.centerX - width / 2)
        y: parent.height - root.endMargin - height
        spacing: 16

        Tray {
            id: tray
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            barAtLeft: root.atLeft
            trayMenuState: root.host ? root.host.trayMenuState : null
            menusAbove: true
            layoutCollapsed: root.plan.trayCollapsed
        }

        BarDockStatusIcons {
            id: statusIcons
            anchors.horizontalCenter: parent.horizontalCenter
            vertical: true
            hideInactive: root.plan.hideInactiveStatus
            onQuickSettingsRequested: {
                root.closePopups();
                if (root.host)
                    root.host.openSecondMenu("rapidas");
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

        anchorItem: overflowButton
        placement: root.host ? root.host.position : "left"
        apps: root.apps ? root.apps.dockApps : []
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

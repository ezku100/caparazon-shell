import Quickshell
import QtQuick
import "../../theme"
import "../../components"
import "../dock"
import "BarDockLayout.js" as BarDockLayout

// Barra dock horizontal: una sola barra con lanzador, escritorios,
// reloj/aviso, música, tira de apps centrada en el centro geométrico,
// bandeja y controles de sistema. Se usa en los bordes superior e inferior.
Item {
    id: root

    anchors.fill: parent

    property var host: null
    property var apps: null

    property alias tray: tray

    readonly property bool atBottom: root.host ? root.host.atBottom : false
    readonly property int edgeMargin: root.host ? root.host.edgeMargin : 14
    readonly property real centerY: root.atBottom
        ? Theme.shadowPad + (root.host ? root.host.thickness : Theme.barHeight) / 2
        : (root.host ? root.host.thickness : Theme.barHeight) / 2

    readonly property bool musicPresent: musicFull.hasPlayer
    readonly property int centerCount: root.apps ? root.apps.dockApps.length : 0

    readonly property var plan: BarDockLayout.plan({
        length: root.width,
        margin: root.edgeMargin,
        clusterGap: 10,
        itemGap: 14,
        launcher: launcher.implicitWidth,
        workspaces: workspaces.implicitWidth,
        clockFull: clockSlot.plannerFullWidth,
        clockCompact: clockSlot.plannerCompactWidth,
        hasTrack: root.musicPresent,
        musicFull: 256,
        musicMini: 64,
        trayCount: tray.itemCount,
        trayExpanded: tray.itemCount > 0 ? tray.itemCount * 28 + 38 : 0,
        trayCollapsed: 26,
        trayGap: 16,
        statusAll: statusIcons.allStatusCount,
        statusActive: statusIcons.activeStatusCount,
        statusItemLen: 28,
        statusSpacing: 4,
        centerCount: root.centerCount,
        itemSize: 36,
        itemSpacing: 5,
        overflowSize: 36
    })

    readonly property int visibleApps: Math.min(
        root.centerCount, Math.max(0, root.plan.visibleApps))

    readonly property bool popupOpen: appMenu.opened || overflow.opened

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
    }

    function launch(app, newInstance) {
        if (!root.apps || !app)
            return;
        root.closePopups();
        root.apps.launch(app, newInstance);
    }

    // ── Izquierda: lanzador, escritorios, reloj/aviso y música ───────────
    Row {
        id: leftCluster

        x: root.edgeMargin
        y: Math.round(root.centerY - height / 2)
        spacing: 14

        LauncherButton {
            id: launcher
            anchors.verticalCenter: parent.verticalCenter
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openAppMenu();
            }
        }

        Workspaces {
            id: workspaces
            anchors.verticalCenter: parent.verticalCenter
            vertical: false
            screenName: root.host && root.host.screen
                ? root.host.screen.name : ""
            service: root.host ? root.host.workspacesService : null
        }

        BarDockClockSlot {
            id: clockSlot
            anchors.verticalCenter: parent.verticalCenter
            // Barra dock: sólo hora para ahorrar espacio; la fecha vive en el
            // menú secundario (clic en el reloj).
            compact: true
            vertical: false
            tipAbove: root.atBottom
            barAtLeft: root.host ? root.host.atLeft : false
            barThickness: root.host ? root.host.thickness : Theme.barHeight
            notificationServer: root.host ? root.host.notificationServer : null
            suppressed: root.host && root.host.quickState
                ? root.host.quickState.doNotDisturb : false
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openSecondMenu();
            }
        }

        // El completo sirve además de fuente de reproductor/carátula al mini.
        // Se envuelve en un recorte de barHeight porque el widget declara
        // cardHeight 42 y la barra mide 40: sin el clip sobresalía 1 px por
        // cada lado y se veía "encima" de la barra.
        Item {
            id: musicFullClip
            anchors.verticalCenter: parent.verticalCenter
            height: Theme.barHeight
            width: musicFull.implicitWidth
            clip: true

            MusicWidget {
                id: musicFull
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenter: parent.horizontalCenter
                clip: true
                barDock: true
                visible: root.plan.music === "complete" && musicFull.hasPlayer
                orientationActive: visible
                onActivated: {
                    root.closePopups();
                    if (root.host)
                        root.host.openMusicMenu();
                }
            }
        }

        BarDockMusicMini {
            id: musicMini
            anchors.verticalCenter: parent.verticalCenter
            visible: root.plan.music === "mini" && musicMini.hasTrack
            sourceWidget: musicFull
            orientationActive: visible
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openMusicMenu();
            }
        }
    }

    // ── Centro: tira de apps anclada al centro geométrico de la barra ────
    Row {
        id: centerStrip

        x: Math.round((parent.width - width) / 2)
        y: Math.round(root.centerY - height / 2)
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
                placement: root.host ? root.host.position : "top"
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
                    overflow.show();
                }
            }
        }
    }

    // ── Derecha: bandeja y controles de sistema ──────────────────────────
    Row {
        id: rightCluster

        x: parent.width - root.edgeMargin - width
        y: Math.round(root.centerY - height / 2)
        spacing: 16

        Tray {
            id: tray
            anchors.verticalCenter: parent.verticalCenter
            trayMenuState: root.host ? root.host.trayMenuState : null
            menusAbove: root.atBottom
            barThickness: root.host ? root.host.thickness : Theme.barHeight
            layoutCollapsed: root.plan.trayCollapsed
        }

        BarDockStatusIcons {
            id: statusIcons
            anchors.verticalCenter: parent.verticalCenter
            vertical: false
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
        placement: root.host ? root.host.position : "top"
        onPinRequested: if (root.apps) root.apps.pinApp(appMenu.app)
        onUnpinRequested: if (root.apps) root.apps.unpinApp(appMenu.app)
        onNewWindowRequested: if (root.apps)
            root.apps.launch(appMenu.app, true)
    }

    BarDockOverflowPopup {
        id: overflow

        anchorItem: overflowButton
        placement: root.host ? root.host.position : "top"
        apps: root.apps ? root.apps.dockApps : []
        onLaunchRequested: function(app, newInstance) {
            root.launch(app, newInstance);
        }
        onMenuRequested: function(app, anchor) {
            root.openContextMenu(app, anchor);
        }
    }

    Loader {
        active: overflow.opened
        sourceComponent: Component {
            BarDockClickCatcher {
                host: root.host
                opened: true
                onDismissed: overflow.close()
            }
        }
    }
}

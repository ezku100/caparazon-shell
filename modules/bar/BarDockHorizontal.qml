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
        hasTrack: root.musicPresent && root.modMusic,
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
        overflowSize: 36,
        maxVisible: ShellLayout.barDockMaxApps,
        expandCenter: root.width >= 1700
    })

    readonly property int visibleApps: Math.min(
        root.centerCount, Math.max(0, root.plan.visibleApps))

    readonly property bool popupOpen: appMenu.opened || overflow.opened
        || FloatingMenus.active !== null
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
    readonly property real islandPad: root.width < 1100 ? 5 : 7
    readonly property bool musicShown: musicMini.visible || musicFull.visible
    readonly property real musicStart: musicMini.visible
        ? musicMini.x : musicFullClip.x
    readonly property real musicWidth: musicMini.visible
        ? musicMini.width : musicFullClip.width
    readonly property var islandXs: [
        leftCluster.x + launcher.x - islandPad,
        leftCluster.x + workspaces.x - islandPad,
        leftCluster.x + clockSlot.x - islandPad - 6,
        leftCluster.x + musicStart - islandPad,
        centerStrip.x - islandPad,
        rightCluster.x + tray.x - islandPad,
        rightCluster.x + statusIcons.x - islandPad,
        rightCluster.x + statusIcons.x + statusIcons.powerX - islandPad,
        rightCluster.x + extraGroup.x - islandPad
    ]
    readonly property var islandWs: [
        launcher.width + islandPad * 2,
        workspaces.width + islandPad * 2,
        clockSlot.width + islandPad * 2 + 12,
        musicWidth + islandPad * 2,
        centerStrip.width + islandPad * 2,
        tray.width + islandPad * 2,
        statusIcons.powerX - 26 + islandPad * 2,
        statusIcons.powerWidth + islandPad * 2,
        extraGroup.width + islandPad * 2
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
            x: root.islandXs[index]
            y: root.centerY - (root.host ? root.host.thickness : Theme.barHeight) / 2
            width: root.islandWs[index]
            height: root.host ? root.host.thickness : Theme.barHeight
            Behavior on x {
                enabled: index !== 5 && index !== 3
                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
            }
            Behavior on width {
                enabled: index !== 5 && index !== 3
                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
            }
        }
    }

    // ── Izquierda: lanzador, escritorios, reloj/aviso y música ───────────
    Row {
        id: leftCluster

        x: root.edgeMargin
        y: Math.round(root.centerY - height / 2)
        spacing: root.islands ? 26 : 14

        LauncherButton {
            id: launcher
            visible: root.modMenu
            anchors.verticalCenter: parent.verticalCenter
            onActivated: {
                root.closePopups();
                if (root.host)
                    root.host.openAppMenu();
            }
        }

        Workspaces {
            id: workspaces
            visible: root.modWorkspaces
            anchors.verticalCenter: parent.verticalCenter
            vertical: false
            screenName: root.host && root.host.screen
                ? root.host.screen.name : ""
            service: root.host ? root.host.workspacesService : null
        }

        BarDockClockSlot {
            id: clockSlot
            visible: root.modClock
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
            // Si el plan elige música mini u oculta, este recorte no debe
            // seguir reservando el ancho de la tarjeta completa en la fila.
            visible: root.plan.music === "complete" && musicFull.hasPlayer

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
    BarDockAppStrip {
        id: centerStrip
        visible: root.modApps

        x: Math.round(root.plan.centerOffset - width / 2)
        y: Math.round(root.centerY - height / 2)
        vertical: false
        placement: root.host ? root.host.position : "top"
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
                overflow.show();
            }
        }
    }

    // ── Derecha: bandeja y controles de sistema ──────────────────────────
    Row {
        id: rightCluster

        x: parent.width - root.edgeMargin - width
        y: Math.round(root.centerY - height / 2)
        spacing: root.islands ? 22 : 16

        // Extras agrupados: en Islas van en su capsulita, con la
        // misma separación entre iconos que la tira de apps. Sin
        // extras el grupo desaparece sin dejar hueco.
        Row {
            id: extraGroup
            visible: root.extraModules.length > 0
            spacing: 5
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: root.extraModules
                delegate: ExtraModuleButton {
                    required property string modelData
                    kind: modelData
                    cellSize: 36
                    iconSize: 22
                    placement: root.host ? root.host.position : "top"
                }
            }
        }

        Tray {
            id: tray
            visible: root.modTray
            anchors.verticalCenter: parent.verticalCenter
            trayMenuState: root.host ? root.host.trayMenuState : null
            menusAbove: root.atBottom
            barThickness: root.host ? root.host.thickness : Theme.barHeight
            layoutCollapsed: root.plan.trayCollapsed
        }

        BarDockStatusIcons {
            id: statusIcons
            showStatus: root.modStatus
            showSession: root.modSession
            anchors.verticalCenter: parent.verticalCenter
            vertical: false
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
        placement: root.host ? root.host.position : "top"
        onPinRequested: if (root.apps) root.apps.pinApp(appMenu.app)
        onUnpinRequested: if (root.apps) root.apps.unpinApp(appMenu.app)
        onNewWindowRequested: if (root.apps)
            root.apps.launch(appMenu.app, true)
    }

    BarDockOverflowPopup {
        id: overflow

        anchorItem: centerStrip.overflowButton
        placement: root.host ? root.host.position : "top"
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

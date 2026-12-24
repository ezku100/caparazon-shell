//@ pragma UseQApplication
// Evita texturas de vídeo corruptas/invisibles con Mesa 25.1+ en SteamOS
// (QtMultimedia + VideoOutput sobre superficies transparentes).
//@ pragma DefaultEnv QT_DISABLE_HW_TEXTURES_CONVERSION = 1
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import "modules/bar"
import "modules/appmenu"
import "modules/corners"
import "modules/dock"
import "modules/icons"
import "modules/music"
import "modules/wallpaper"
import "theme"

// Caparazón — punto de entrada.
// Una barra por pantalla (Quickshell.screens).
ShellRoot {
    id: shellRoot

    // Watcher de la ventana activa: un solo journalctl para todas las barras.
    ActiveWindowService {
        id: activeWindowService
    }

    // Avisos de batería baja (una sola instancia para todas las pantallas).
    BatteryAlertService {
        id: batteryAlertService
    }

    // Spectacle/Screenshot crea una ventana normal; los menús de la shell son
    // WlrLayer.Overlay y quedarían por encima de su interfaz de captura. Al
    // detectar la app de captura como activa se cierran los overlays.
    Connections {
        target: activeWindowService
        function onAppIdChanged() {
            if (shellRoot.isCaptureApp(activeWindowService.appId,
                    activeWindowService.title))
                shellRoot.closeOverlaysForCapture();
        }
        function onTitleChanged() {
            if (shellRoot.isCaptureApp(activeWindowService.appId,
                    activeWindowService.title))
                shellRoot.closeOverlaysForCapture();
        }
    }

    // Preferencias de Música compartidas por el panel, Configs y el
    // visualizador de fondo: una sola instancia evita que se pisen al
    // guardar y mantiene viva la preferencia con el menú cerrado.
    MusicSettings {
        id: musicSettingsStore
    }

    // Fondo propio de Caparazón Shell (imagen fija, GIF o vídeo): una capa por
    // pantalla en WlrLayer.Background, justo debajo del visualizador de
    // audio (Bottom), ventanas, barra y dock. Se activa desde el panel de
    // fondos y sólo se mapea si WallpaperSettings.enabled está encendido.
    Variants {
        model: Quickshell.screens
        delegate: WallpaperLayer {
            screen: modelData
        }
    }

    // Esquinas redondeadas de pantalla (Ambxst): una capa overlay sin
    // entrada por monitor, con el tamaño y el color del perfil activo.
    Variants {
        model: Quickshell.screens
        delegate: ScreenCorners {
            screen: modelData
            windows: activeWindowService.windows
        }
    }

    // Visualizador de audio de fondo: una instancia por pantalla mientras
    // está activado en Configs > Visualizador de audio. Cada ventana usa las
    // dimensiones reales de su monitor y normaliza la caja x/y/w/h, así que
    // se acomoda igual en cualquier resolución. Va sobre el wallpaper y
    // detrás de barra, dock y ventanas, y se funde cuando no hay audio.
    readonly property var desktopVisualizerScreens: {
        if (!musicSettingsStore.loaded || !musicSettingsStore.desktopVisualizer)
            return [];
        if (musicSettingsStore.desktopVisualizerSecondary)
            return Quickshell.screens;
        const primary = ShellLayout.primaryScreen;
        return primary !== null ? [primary] : [];
    }

    Component {
        id: desktopVisualizerComponent

        Variants {
            model: shellRoot.desktopVisualizerScreens
            delegate: DesktopVisualizer {
                enabled: musicSettingsStore.desktopVisualizer
                visualizerStyle: musicSettingsStore.desktopVisualizerStyle
                settings: musicSettingsStore
                screen: modelData
            }
        }
    }

    Loader {
        id: desktopVisualizerLoader
        active: musicSettingsStore.loaded
            && musicSettingsStore.desktopVisualizer
            && Quickshell.screens.length > 0
        sourceComponent: desktopVisualizerComponent
    }

    // Arranca (si hace falta) el puente KWin que publica escritorios ocupados.
    Process {
        id: desktopBridge
        running: true
        command: ["bash", Quickshell.env("HOME") + "/.local/bin/ezku-desktops-bootstrap.sh"]
    }

    // Muestreo de CPU/RAM: una sola instancia para todas las barras.
    ResourceMonitorService {
        id: resourceService
    }

    // Gestor de escritorios virtuales: un solo dbus-monitor para todas las barras.
    WorkspacesService {
        id: workspacesSvc
    }

    // Historial de portapapeles: un solo watcher para toda la shell.
    ClipboardHistoryService {
        id: clipboardHistoryService
    }

    // Vigilante del tema de iconos: reinicia la shell cuando KDE cambia de
    // tema, porque el proceso lee el tema una sola vez al arrancar.
    IconThemeWatcher {
        id: iconThemeWatcher
    }

    // Sonidos de eventos con el tema de sonido activo de KDE. El script lee
    // el tema de kdeglobals en cada reproducción: un tema recién instalado
    // y aplicado en Preferencias suena sin reiniciar la shell. Qt.resolvedUrl
    // devuelve una URL (file:///...), y execDetached necesita una ruta real.
    readonly property string playSoundScript: decodeURIComponent(
        String(Qt.resolvedUrl("scripts/playsound.sh")).replace(/^file:\/\//, ""))

    function playEventSound(event, volume) {
        if (!soundPrefs.enabled)
            return;
        const command = [shellRoot.playSoundScript, event];
        if (volume !== undefined)
            command.push(String(Math.max(0, Math.min(100, Math.round(volume)))));
        Quickshell.execDetached(command);
    }

    // Preferencias de sonido compartidas: la tarjeta Shell de Configs
    // escribe el interruptor y aquí se lee con watchChanges, sin reinicio.
    // El volumen de notificaciones vive en el mismo fichero para que
    // sobreviva a reinicios y lo pueda cambiar el menú de Calendario.
    FileView {
        id: soundPrefsFile
        path: ThemeStyle.configDir + "/sound.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: soundPrefs
            property bool enabled: true
            property int notificationVolume: 100
        }
    }

    // Crea sound.json si aún no existe: FileView vigila el fichero y, sin
    // él, el primer cambio hecho desde el menú podría no reflejarse hasta
    // reiniciar la shell.
    Process {
        id: soundPrefsInit
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"enabled\":true,\"notificationVolume\":100}' > \"$2\"",
            "bash",
            ThemeStyle.configDir,
            ThemeStyle.configDir + "/sound.json"
        ]
        onExited: soundPrefsFile.reload()
    }

    // Volumen: el sink por defecto agrupa todos los cambios (rueda del
    // chip, sliders de ajustes rápidos, teclas multimedia). El temporizador
    // junta los pasos seguidos de un mismo gesto en un solo click.
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    Timer {
        id: volumeSoundTimer
        interval: 200
        onTriggered: shellRoot.playEventSound("audio-volume-change")
    }

    Connections {
        target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
        function onVolumeChanged() {
            // Silenciar no es subir ni bajar: no suena, como en Plasma.
            if (!Pipewire.defaultAudioSink.audio.muted)
                volumeSoundTimer.restart();
        }
    }

    // La actualización encontrada celebra; el fallo del comprobador avisa.
    // UpdateStatus es un singleton: los avisos valgan con el panel abierto
    // o cerrado.
    Connections {
        target: UpdateStatus
        function onPendingChanged() {
            if (UpdateStatus.pending)
                shellRoot.playEventSound("completion-success");
        }
        function onStateChanged() {
            if (UpdateStatus.state === "error")
                shellRoot.playEventSound("dialog-error");
        }
    }

    // Estado persistente de notificaciones y ajustes rápidos. Respeta
    // XDG_CONFIG_HOME y cae a ~/.config/caparazon como el resto de la shell.
    readonly property string stateConfigDir: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0)
            ? xdg : Quickshell.env("HOME") + "/.config";
        return base + "/caparazon";
    }
    readonly property string notificationsPath:
        shellRoot.stateConfigDir + "/notifications.json"
    readonly property string quickStatePath:
        shellRoot.stateConfigDir + "/quick.json"
    readonly property int notificationHistoryLimit: 50
    readonly property int notificationHistoryDedupeWindow: 60000
    property bool notificationHistoryLoaded: false
    property bool quickStateWriteQueued: false
    // Evita que una recarga externa de quick.json (por ejemplo al aplicar un
    // perfil) dispare a su vez una escritura de vuelta.
    property bool quickStateSyncing: false
    property int notificationSequence: 0
    property var pendingHistoryWrites: []

    // Servidor de notificaciones: una sola instancia para toda la shell.
    // Las barras sólo consumen el modelo; así no se pelea el bus D-Bus.
    NotificationServer {
        id: notifServer
        keepOnReload: true
        bodySupported: true
        imageSupported: true
        actionsSupported: true

        onNotification: function(notification) {
            // El chip muestra una sola notificación: al llegar una nueva,
            // cerramos las anteriores para que no reaparezcan al expirar.
            const old = notifServer.trackedNotifications.values.slice();
            for (const item of old)
                item.dismiss();

            // Mantenerla en trackedNotifications mientras esté viva.
            notification.tracked = true;

            // El historial se guarda siempre, también con "No molestar":
            // sólo se silencian el sonido y el chip.
            const entryId = shellRoot.recordNotification(notification);
            if (entryId.length > 0 && notification.closed
                    && typeof notification.closed.connect === "function") {
                notification.closed.connect(function() {
                    if (shellRoot.quickState.liveEntryId !== entryId)
                        return;
                    shellRoot.quickState.liveEntryId = "";
                    shellRoot.quickState.liveActions = [];
                });
            }

            // Sonido del tema activo de KDE: las críticas avisan y el resto
            // notifica. "No molestar" silencia igual que silencia el chip.
            // El volumen es el elegido en Calendario > Volumen y sólo afecta
            // a los avisos, no al resto de sonidos de la shell.
            if (!quickState.doNotDisturb)
                shellRoot.playEventSound(
                    notification.urgency === NotificationUrgency.Critical
                        ? "dialog-warning" : "message-new-instant",
                    soundPrefs.notificationVolume);
        }
    }

    // Historial de notificaciones para el menú secundario: el servidor sólo
    // conserva la última (el chip cierra las anteriores), así que aquí se
    // guardan las más recientes, de la más nueva a la más vieja, y se
    // restauran desde notifications.json al arrancar o recargar la shell.
    ListModel {
        id: notificationHistoryModel
    }

    function cleanNotificationText(value) {
        let text = String(value || "");
        if (/<\/?[a-z][^>]*>/i.test(text))
            text = text.replace(/<style[\s\S]*?<\/style>/gi, " ")
                .replace(/<script[\s\S]*?<\/script>/gi, " ")
                .replace(/<[^>]*>/g, " ");
        return text.replace(/&nbsp;/gi, " ")
            .replace(/&amp;/gi, "&")
            .replace(/&lt;/gi, "<")
            .replace(/&gt;/gi, ">")
            .replace(/&quot;/gi, "\"")
            .replace(/&#39;/gi, "'")
            .replace(/\s+/g, " ").trim();
    }

    function notificationUrgencyName(value) {
        const text = value === null || value === undefined
            ? "" : String(value).toLowerCase();
        if (value === NotificationUrgency.Critical || value === 2
                || text === "critical")
            return "critical";
        if (value === NotificationUrgency.Low || value === 0
                || text === "low")
            return "low";
        return "normal";
    }

    function notificationActionsList(notification) {
        const result = [];
        const actions = notification && notification.actions
            ? notification.actions : [];
        for (let i = 0; i < actions.length; ++i) {
            const action = actions[i];
            if (!action)
                continue;
            const identifier = String(action.identifier || "");
            const text = String(action.text || action.label || identifier);
            if (identifier.length === 0 && text.length === 0)
                continue;
            result.push({
                identifier: identifier || text,
                text: text || identifier
            });
        }
        return result;
    }

    function parseNotificationActions(raw) {
        let actions = raw;
        if (typeof actions === "string") {
            try {
                actions = JSON.parse(actions);
            } catch (error) {
                actions = [];
            }
        }
        if (!Array.isArray(actions))
            return [];
        const result = [];
        for (const action of actions) {
            if (!action || typeof action !== "object")
                continue;
            const identifier = String(action.identifier || action.id || "");
            const text = String(action.text || action.label || identifier);
            if (identifier.length === 0 && text.length === 0)
                continue;
            result.push({
                identifier: identifier || text,
                text: text || identifier
            });
        }
        return result;
    }

    function nextHistoryEntryId() {
        shellRoot.notificationSequence += 1;
        return Date.now().toString(36) + "-"
            + shellRoot.notificationSequence;
    }

    function makeHistoryEntry(notification, timestamp) {
        const actions = shellRoot.notificationActionsList(notification);
        return {
            entryId: shellRoot.nextHistoryEntryId(),
            appName: String(notification.appName || ""),
            summary: String(notification.summary || ""),
            body: shellRoot.cleanNotificationText(notification.body || ""),
            appIcon: String(notification.appIcon || ""),
            image: String(notification.image || ""),
            desktopEntry: String(notification.desktopEntry || ""),
            urgency: shellRoot.notificationUrgencyName(notification.urgency),
            stamp: timestamp,
            timestamp: timestamp,
            actionsJson: JSON.stringify(actions)
        };
    }

    function historyEntryFromStored(raw, index) {
        if (!raw || typeof raw !== "object")
            return null;
        const storedStamp = raw.timestamp !== undefined
            ? raw.timestamp : raw.stamp;
        let stamp = Number(storedStamp);
        if (!isFinite(stamp) || stamp <= 0)
            stamp = Date.now();
        const actions = shellRoot.parseNotificationActions(
            raw.actions !== undefined ? raw.actions : raw.actionsJson);
        return {
            entryId: String(raw.entryId || raw.id
                || ("stored-" + stamp + "-" + index)),
            appName: String(raw.appName || ""),
            summary: String(raw.summary || ""),
            body: shellRoot.cleanNotificationText(raw.body || ""),
            appIcon: String(raw.appIcon || ""),
            image: String(raw.image || ""),
            desktopEntry: String(raw.desktopEntry || ""),
            urgency: shellRoot.notificationUrgencyName(raw.urgency),
            stamp: stamp,
            timestamp: stamp,
            actionsJson: JSON.stringify(actions)
        };
    }

    function sameHistoryNotification(a, b) {
        if (!a || !b)
            return false;
        if (String(a.appName || "") !== String(b.appName || "")
                || String(a.summary || "") !== String(b.summary || "")
                || String(a.body || "") !== String(b.body || "")
                || String(a.desktopEntry || "")
                    !== String(b.desktopEntry || "")
                || String(a.urgency || "normal")
                    !== String(b.urgency || "normal"))
            return false;
        return Math.abs(Number(a.stamp || 0) - Number(b.stamp || 0))
            <= shellRoot.notificationHistoryDedupeWindow;
    }

    function normalizeHistoryEntries(entries) {
        const sorted = entries.slice().sort(
            (a, b) => Number(b.stamp || 0) - Number(a.stamp || 0));
        const kept = [];
        for (const entry of sorted) {
            let duplicate = false;
            for (const existing of kept) {
                if (shellRoot.sameHistoryNotification(existing, entry)) {
                    duplicate = true;
                    break;
                }
            }
            if (!duplicate)
                kept.push(entry);
            if (kept.length >= shellRoot.notificationHistoryLimit)
                break;
        }
        return kept;
    }

    function insertHistoryEntry(entry) {
        for (let i = notificationHistoryModel.count - 1; i >= 0; --i) {
            const existing = notificationHistoryModel.get(i);
            if (shellRoot.sameHistoryNotification(existing, entry))
                notificationHistoryModel.remove(i);
        }
        notificationHistoryModel.insert(0, entry);
        while (notificationHistoryModel.count
                > shellRoot.notificationHistoryLimit)
            notificationHistoryModel.remove(
                notificationHistoryModel.count - 1);
    }

    function attachLiveNotification(notification, entryId) {
        if (!notification || !entryId || entryId.length === 0)
            return;
        const live = {};
        live[entryId] = notification;
        shellRoot.quickState.liveNotifications = live;
        shellRoot.quickState.liveEntryId = entryId;
        shellRoot.quickState.liveActions =
            shellRoot.notificationActionsList(notification);
    }

    function recordNotification(notification) {
        const timestamp = Date.now();
        const entry = shellRoot.makeHistoryEntry(notification, timestamp);
        shellRoot.insertHistoryEntry(entry);
        shellRoot.persistNotification(entry);
        shellRoot.attachLiveNotification(notification, entry.entryId);
        return entry.entryId;
    }

    // Al recargar con keepOnReload el servidor conserva la notificación viva
    // pero no vuelve a emitir onNotification; si el archivo no la tenía aún,
    // se recupera aquí para no perderla ni dejar sin acciones al historial.
    function mergeTrackedNotifications() {
        const tracked = notifServer.trackedNotifications
            ? notifServer.trackedNotifications.values : [];
        if (tracked.length === 0)
            return;
        const notification = tracked[tracked.length - 1];
        const appName = String(notification.appName || "");
        const summary = String(notification.summary || "");
        const body = shellRoot.cleanNotificationText(notification.body || "");
        const desktopEntry = String(notification.desktopEntry || "");
        for (let i = 0; i < notificationHistoryModel.count; ++i) {
            const entry = notificationHistoryModel.get(i);
            if (String(entry.appName || "") === appName
                    && String(entry.summary || "") === summary
                    && String(entry.body || "") === body
                    && String(entry.desktopEntry || "") === desktopEntry) {
                shellRoot.attachLiveNotification(
                    notification, String(entry.entryId || ""));
                return;
            }
        }
        shellRoot.recordNotification(notification);
    }

    function persistNotification(entry) {
        const payload = {
            appName: entry.appName,
            summary: entry.summary,
            body: entry.body,
            appIcon: entry.appIcon,
            image: entry.image,
            desktopEntry: entry.desktopEntry,
            urgency: entry.urgency,
            timestamp: entry.timestamp,
            actions: shellRoot.parseNotificationActions(entry.actionsJson)
        };
        shellRoot.pendingHistoryWrites.push(JSON.stringify(payload));
        shellRoot.flushHistoryWrites();
    }

    function flushHistoryWrites() {
        if (historyWriter.running
                || shellRoot.pendingHistoryWrites.length === 0)
            return;
        const payload = shellRoot.pendingHistoryWrites.shift();
        historyWriter.command = [
            "caparazon-state",
            "add-history", "--path", shellRoot.notificationsPath,
            "--entry", payload
        ];
        historyWriter.running = true;
    }

    Process {
        id: historyWriter
        onExited: shellRoot.flushHistoryWrites()
    }

    function applyLoadedHistory(raw) {
        if (shellRoot.notificationHistoryLoaded)
            return;
        let stored = [];
        const text = String(raw || "").trim();
        if (text.length > 0) {
            try {
                const parsed = JSON.parse(text);
                if (Array.isArray(parsed))
                    stored = parsed;
                else if (parsed && Array.isArray(parsed.notifications))
                    stored = parsed.notifications;
            } catch (error) {
                stored = [];
            }
        }
        const combined = [];
        for (let i = 0; i < notificationHistoryModel.count; ++i)
            combined.push(notificationHistoryModel.get(i));
        for (let i = 0; i < stored.length; ++i) {
            const entry = shellRoot.historyEntryFromStored(stored[i], i);
            if (entry)
                combined.push(entry);
        }
        const normalized = shellRoot.normalizeHistoryEntries(combined);
        notificationHistoryModel.clear();
        for (const entry of normalized)
            notificationHistoryModel.append(entry);
        shellRoot.notificationHistoryLoaded = true;
        shellRoot.mergeTrackedNotifications();
    }

    Process {
        id: notificationHistoryLoader
        running: true
        command: [
            "caparazon-state",
            "load-history", "--path", shellRoot.notificationsPath
        ]
        stdout: StdioCollector {
            onStreamFinished: shellRoot.applyLoadedHistory(text)
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && !shellRoot.notificationHistoryLoaded)
                shellRoot.applyLoadedHistory("");
        }
    }

    // Estado global del menú de energía: una sola capa para todas las
    // pantallas, pero los botones sólo se dibujan en la pantalla activa.
    property QtObject powerMenuState: QtObject {
        property bool opened: false
        property bool closing: false
        property var activeScreen: null
        property var lastScreen: null

        function open(screen) {
            activeScreen = screen;
            lastScreen = screen;
            closing = false;
            opened = true;
        }

        function close() {
            if (!opened) return;
            // `closing` va antes para que el Loader no desmonte la ventana
            // durante el fundido de salida.
            closing = true;
            opened = false;
        }

        function finishClose() {
            closing = false;
            activeScreen = null;
        }
    }

    // Estado global del menú de aplicaciones. Sólo hay una tarjeta, en la
    // pantalla cuya barra lo abrió.
    property QtObject appMenuState: QtObject {
        property bool opened: false
        property bool closing: false
        property var activeScreen: null
        // Última pantalla donde se abrió; el atajo de teclado la reutiliza.
        property var lastScreen: null
        property string mode: "apps"
        property string category: "all"

        // El modo es opcional y compatible con las llamadas de siempre:
        // sin él abre en Apps; con "wallpapers" entra directo en Fondos.
        function open(screen, wantedMode) {
            if (secondMenuState.opened)
                secondMenuState.close();
            activeScreen = screen;
            lastScreen = screen;
            closing = false;
            const wanted = wantedMode ? String(wantedMode) : "apps";
            const valid = ["apps", "emoji", "clipboard", "wallpapers"];
            mode = valid.indexOf(wanted) !== -1 ? wanted : "apps";
            category = "all";
            opened = true;
        }

        function close() {
            if (!opened)
                return;
            // Primero `closing`: el Loader conserva la ventana mientras dura
            // el fundido de salida.
            closing = true;
            opened = false;
        }

        function finishClose() {
            closing = false;
            activeScreen = null;
        }
    }

    // Estado global del menú secundario (calendario). Es independiente del
    // de apps: abrir uno cierra al otro.
    property QtObject secondMenuState: QtObject {
        property bool opened: false
        property bool closing: false
        property var activeScreen: null
        property var lastScreen: null
        property string category: "calendario"

        // La categoría es opcional: si no se indica se conserva la última.
        // El reloj pide "calendario" y el widget de música del dock "musica".
        function open(screen, wantedCategory) {
            if (appMenuState.opened)
                appMenuState.close();
            activeScreen = screen;
            lastScreen = screen;
            if (wantedCategory)
                category = wantedCategory;
            closing = false;
            opened = true;
        }

        function close() {
            if (!opened)
                return;
            // Primero `closing`: el Loader conserva la ventana mientras dura
            // el fundido de salida.
            closing = true;
            opened = false;
        }

        function finishClose() {
            closing = false;
            activeScreen = null;
        }
    }

    // Estado global de los ajustes rápidos: "no molestar" silencia el chip
    // de notificaciones y "mantener despierto" inhibe la inactividad. Se
    // guarda en quick.json y se restaura al arrancar o recargar la shell.
    property QtObject quickState: QtObject {
        property bool doNotDisturb: false
        property bool keepAwake: false
        property bool loaded: false

        // Notificación activa (la única viva en NotificationServer) para
        // ejecutar sus acciones desde el historial.
        property string liveEntryId: ""
        property var liveActions: []
        property var liveNotifications: ({})

        function liveNotification(entryId) {
            const notification = liveNotifications[String(entryId || "")];
            if (!notification)
                return null;
            const values = notifServer.trackedNotifications
                ? notifServer.trackedNotifications.values : [];
            return values.indexOf(notification) !== -1 ? notification : null;
        }

        function invokeNotificationAction(entryId, identifier) {
            const notification = liveNotification(entryId);
            if (!notification || !notification.actions)
                return false;
            const wanted = String(identifier || "");
            for (let i = 0; i < notification.actions.length; ++i) {
                const action = notification.actions[i];
                if (!action)
                    continue;
                const actionId = String(action.identifier || "");
                const actionText = String(
                    action.text || action.label || actionId);
                if (actionId === wanted
                        || (actionId.length === 0 && actionText === wanted)) {
                    action.invoke();
                    return true;
                }
            }
            return false;
        }

        function invokeLiveAction(identifier) {
            return invokeNotificationAction(liveEntryId, identifier);
        }
    }

    function setQuickStateValues(doNotDisturb, keepAwake) {
        shellRoot.quickStateSyncing = true;
        shellRoot.quickState.doNotDisturb = doNotDisturb === true;
        shellRoot.quickState.keepAwake = keepAwake === true;
        shellRoot.quickStateSyncing = false;
    }

    function applyQuickState(raw) {
        if (shellRoot.quickState.loaded)
            return;
        let data = {};
        const text = String(raw || "").trim();
        if (text.length > 0) {
            try {
                const parsed = JSON.parse(text);
                if (parsed && typeof parsed === "object"
                        && !Array.isArray(parsed))
                    data = parsed;
            } catch (error) {
                data = {};
            }
        }
        shellRoot.setQuickStateValues(data.doNotDisturb, data.keepAwake);
        shellRoot.quickState.loaded = true;
    }

    function flushQuickStateWrite() {
        if (!shellRoot.quickState.loaded
                || !shellRoot.quickStateWriteQueued
                || quickStateWriter.running)
            return;
        shellRoot.quickStateWriteQueued = false;
        quickStateWriter.command = [
            "caparazon-state",
            "save-quick", "--path", shellRoot.quickStatePath,
            "--do-not-disturb",
            shellRoot.quickState.doNotDisturb ? "true" : "false",
            "--keep-awake",
            shellRoot.quickState.keepAwake ? "true" : "false"
        ];
        quickStateWriter.running = true;
    }

    function saveQuickState() {
        if (!shellRoot.quickState.loaded)
            return;
        shellRoot.quickStateWriteQueued = true;
        shellRoot.flushQuickStateWrite();
    }

    Connections {
        target: shellRoot.quickState
        function onDoNotDisturbChanged() {
            if (!shellRoot.quickStateSyncing)
                shellRoot.saveQuickState();
        }
        function onKeepAwakeChanged() {
            if (!shellRoot.quickStateSyncing)
                shellRoot.saveQuickState();
        }
    }

    // quick.json también puede cambiar desde fuera (scripts/ajustes): se
    // recarga en caliente sin reiniciar la shell y sin escribir de vuelta.
    FileView {
        id: quickStateFile
        preload: false
        blockAllReads: true
        blockWrites: true
        path: shellRoot.quickStatePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: quickStateAdapter
            property bool doNotDisturb: false
            property bool keepAwake: false
        }

        onLoaded: {
            if (!shellRoot.quickState.loaded)
                return;
            const nextDnd = quickStateAdapter.doNotDisturb === true;
            const nextAwake = quickStateAdapter.keepAwake === true;
            if (shellRoot.quickState.doNotDisturb === nextDnd
                    && shellRoot.quickState.keepAwake === nextAwake)
                return;
            shellRoot.setQuickStateValues(nextDnd, nextAwake);
        }
    }

    Process {
        id: quickStateLoader
        running: true
        command: [
            "caparazon-state",
            "load-quick", "--path", shellRoot.quickStatePath
        ]
        stdout: StdioCollector {
            onStreamFinished: shellRoot.applyQuickState(text)
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && !shellRoot.quickState.loaded)
                shellRoot.applyQuickState("");
        }
    }

    Process {
        id: quickStateWriter
        onExited: shellRoot.flushQuickStateWrite()
    }

    // Ventana auxiliar de 1×1 px para el inhibidor de inactividad. El
    // protocolo de Wayland exige una ventana mapeada asociada al inhibidor,
    // pero una ventana visible cuesta su propio contexto GL y su hilo de
    // render aunque mida 1×1: sólo se mapea mientras "mantener despierto"
    // está activo.
    PanelWindow {
        id: keepAwakeWindow
        visible: shellRoot.quickState.keepAwake
        implicitWidth: 1
        implicitHeight: 1
        color: "transparent"
        anchors { top: true; left: true }
        exclusiveZone: 0
        focusable: false
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        // "utility": fuera de Overview y sin el deslizamiento de KWin.
        WlrLayershell.namespace: "utility"
    }

    IdleInhibitor {
        id: idleInhibitor
        window: keepAwakeWindow
        enabled: shellRoot.quickState.keepAwake
    }

    // Pantalla donde abre el menú cuando se invoca por teclado: la última en
    // la que se abrió (si sigue conectada) o, si no, la primera.
    function appMenuScreen() {
        const last = shellRoot.appMenuState.lastScreen;
        for (let i = 0; i < Quickshell.screens.length; ++i) {
            if (Quickshell.screens[i] === last)
                return last;
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    // Pantalla donde abre el menú secundario por teclado.
    function secondMenuScreen() {
        const last = shellRoot.secondMenuState.lastScreen;
        for (let i = 0; i < Quickshell.screens.length; ++i) {
            if (Quickshell.screens[i] === last)
                return last;
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    // Pantalla donde abre el menú de sesión por teclado.
    function powerMenuScreen() {
        const last = shellRoot.powerMenuState.lastScreen;
        for (let i = 0; i < Quickshell.screens.length; ++i) {
            if (Quickshell.screens[i] === last)
                return last;
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    // Pantalla cuyo nombre de salida coincide (p. ej. "DP-1"); null si no hay.
    function screenByName(name) {
        for (let i = 0; i < Quickshell.screens.length; ++i) {
            if (Quickshell.screens[i].name === name)
                return Quickshell.screens[i];
        }
        return null;
    }

    // Pantalla activa (ventana enfocada o cursor) vía caparazon-wm; el
    // backend kwin/niri resuelve el nombre y el menú abre ahí.
    Process {
        id: activeOutputQuery
        command: ["caparazon-wm", "active-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                const screen = (name && shellRoot.screenByName(name))
                    || shellRoot.appMenuScreen();
                shellRoot.appMenuState.open(screen);
            }
        }
    }

    // Igual que activeOutputQuery, pero para el menú secundario (calendario).
    Process {
        id: secondOutputQuery
        command: ["caparazon-wm", "active-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                const screen = (name && shellRoot.screenByName(name))
                    || shellRoot.secondMenuScreen();
                shellRoot.secondMenuState.open(screen);
            }
        }
    }

    // Control por línea de comandos / atajos de KDE:
    //   quickshell -p <ruta> ipc call menu toggle   (también: open, close)
    IpcHandler {
        target: "menu"

        function toggle(): void {
            if (shellRoot.appMenuState.opened)
                shellRoot.appMenuState.close();
            else
                activeOutputQuery.running = true;
        }

        function open(): void {
            if (!shellRoot.appMenuState.opened)
                activeOutputQuery.running = true;
        }

        function close(): void {
            shellRoot.appMenuState.close();
        }
    }

    // Control del menú secundario (calendario).
    IpcHandler {
        target: "menu2"

        function toggle(): void {
            if (shellRoot.secondMenuState.opened)
                shellRoot.secondMenuState.close();
            else
                secondOutputQuery.running = true;
        }

        // La categoría es opcional: "quickshell ipc call menu2 open sistema".
        function open(category: string): void {
            if (!shellRoot.secondMenuState.opened)
                secondOutputQuery.running = true;
            if (category)
                shellRoot.secondMenuState.category = category;
        }

        function close(): void {
            shellRoot.secondMenuState.close();
        }
    }

    // Control del menú de sesión (bloquear, cerrar sesión, reiniciar, apagar).
    IpcHandler {
        target: "power"

        function toggle(): void {
            if (shellRoot.powerMenuState.opened)
                shellRoot.powerMenuState.close();
            else
                shellRoot.powerMenuState.open(shellRoot.powerMenuScreen());
        }

        function open(): void {
            if (!shellRoot.powerMenuState.opened)
                shellRoot.powerMenuState.open(shellRoot.powerMenuScreen());
        }

        function close(): void {
            shellRoot.powerMenuState.close();
        }
    }

    // Estado global de menús de bandeja: sólo puede haber uno abierto.
    property QtObject trayMenuState: QtObject {
        property var active: null

        function activate(menu) {
            if (active && active !== menu) {
                // Si el activo es un submenú, cerrar su menú raíz; cerrar
                // solo el submenú dejaría el menú del icono anterior abierto.
                const top = typeof active.topMenu === "function"
                    ? active.topMenu()
                    : active;
                if (top !== menu)
                    top.close();
            }
            active = menu;
        }

        function deactivate(menu) {
            if (active === menu)
                active = null;
        }
    }

    function isCaptureApp(appId, title) {
        const text = (String(appId || "") + " " + String(title || "")).toLowerCase();
        return text.indexOf("spectacle") >= 0
            || text.indexOf("ksnapshot") >= 0
            || text.indexOf("screenshot") >= 0;
    }

    // Cierra los overlays de la shell de forma inmediata (sin animación de
    // cierre) para que la interfaz de Spectacle no quede dibujada detrás de
    // ellos. Los Loader de las barras los desmontan al vaciar activeScreen.
    function closeOverlaysForCapture() {
        const states = [appMenuState, secondMenuState, powerMenuState];
        for (let i = 0; i < states.length; ++i) {
            const state = states[i];
            if (!state)
                continue;
            state.opened = false;
            state.closing = false;
            state.activeScreen = null;
        }
        const activeTray = trayMenuState ? trayMenuState.active : null;
        if (activeTray) {
            const top = typeof activeTray.topMenu === "function"
                ? activeTray.topMenu()
                : activeTray;
            if (top && typeof top.close === "function")
                top.close();
            trayMenuState.active = null;
        }
    }

    // Permite que los disparadores de captura (reloj, Configs rápidas) pidan
    // el cierre inmediato antes de abrir Spectacle.
    IpcHandler {
        target: "overlays"

        function close(): void {
            shellRoot.closeOverlaysForCapture();
        }
    }

    // Una barra por pantalla. Las apagadas desde el panel quedan ocultas
    // (ver Bar.shown), no destruidas: sus menús se usan desde el dock o los
    // atajos aunque no haya barra a la vista.
    Variants {
        model: Quickshell.screens
        delegate: Bar {
            shown: ShellLayout.barShownFor(modelData)
            position: ShellLayout.effectiveBarPosition
            anchored: ShellLayout.effectiveBarAnchored
            workspacesService: workspacesSvc
            powerMenuState: shellRoot.powerMenuState
            appMenuState: shellRoot.appMenuState
            secondMenuState: shellRoot.secondMenuState
            quickState: shellRoot.quickState
            clipboardHistory: clipboardHistoryService
            notificationHistory: notificationHistoryModel
            trayMenuState: shellRoot.trayMenuState
            notificationServer: notifServer
            activeWindowAppId: activeWindowService.appId
            windows: activeWindowService.windows
            windowAppIds: activeWindowService.windowAppIds
            musicSettings: musicSettingsStore
            cpuUsage: resourceService.cpu
            ramUsage: resourceService.ram
            gpuUsage: resourceService.gpu
            swapUsage: resourceService.swap
            networkUsage: resourceService.network
            resources: resourceService
        }
    }

    Variants {
        model: ShellLayout.dockScreens
        delegate: Dock {
            screen: modelData
            position: ShellLayout.effectiveDockPosition
            activeAppId: activeWindowService.appId
            windowAppIds: activeWindowService.windowAppIds
            windows: activeWindowService.windows
            appMenuState: shellRoot.appMenuState
            secondMenuState: shellRoot.secondMenuState
            trayMenuState: shellRoot.trayMenuState
            workspacesService: workspacesSvc
        }
    }

}

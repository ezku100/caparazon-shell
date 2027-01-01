//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import "modules/bar"
import "modules/appmenu"
import "modules/dock"
import "modules/icons"
import "modules/music"
import "modules/osd"
import "theme"

// Caparazón — punto de entrada.
// Una barra por pantalla (Quickshell.screens).
ShellRoot {
    id: shellRoot

    // Al cerrar un menú su ventana se destruye, pero el motor QML retiene
    // componentes, imágenes y shaders en caché y la RAM no baja (medido:
    // recorrer las categorías del submenú suma ~40 MB que se quedan).
    // gc() diferido, ya destruida la ventana, la devuelve.
    Timer {
        id: menuGcTimer
        interval: 600
        onTriggered: gc()
    }

    // Watcher de la ventana activa: un solo journalctl para todas las barras.
    ActiveWindowService {
        id: activeWindowService
    }

    // Preferencias de Música compartidas por el panel, Configs y el
    // visualizador de fondo: una sola instancia evita que se pisen al
    // guardar y mantiene viva la preferencia con el menú cerrado.
    MusicSettings {
        id: musicSettingsStore
    }

    // Eventos locales: tocar el singleton lo mantiene vivo para que los
    // recordatorios avisen aunque el calendario esté cerrado.
    readonly property var localEvents: LocalEvents

    // Caratula de la pantalla de bloqueo al dia con la pista actual.
    readonly property var lockScreenSync: LockScreenSync

    // OSD propio (píldora flotante): sustituye al de KDE, que el
    // instalador apaga en plasmarc para que no haya doble aviso.
    Osd {
        secondMenuState: shellRoot.secondMenuState
        appMenuState: shellRoot.appMenuState
    }

    // Visualizador de audio de fondo: una ventana por monitor mientras está
    // activado en Configs > Diseño. Por defecto se crea en todos los monitores
    // (principal y secundarios); si el usuario apaga la opción de monitores
    // secundarios, sólo vive en el principal. Cada una se coloca sobre el
    // wallpaper de su pantalla y detrás de barra, dock y ventanas, y se funde
    // cuando no hay reproducción.
    readonly property var desktopVisualizerScreens: {
        if (!musicSettingsStore.loaded || !musicSettingsStore.desktopVisualizer)
            return [];
        if (musicSettingsStore.desktopVisualizerSecondary)
            return Quickshell.screens;
        const primary = ShellLayout.primaryScreen;
        return primary !== null ? [primary] : [];
    }

    // Segundo visualizador de fondo: mismas reglas que el primero pero con
    // estado propio (estilo, posición, altura, apariencia y pantallas), así
    // pueden sonar a la vez en bordes distintos.
    readonly property var desktopVisualizer2Screens: {
        if (!musicSettingsStore.loaded || !musicSettingsStore.desktopVisualizer2)
            return [];
        if (musicSettingsStore.desktopVisualizer2Secondary)
            return Quickshell.screens;
        const primary = ShellLayout.primaryScreen;
        return primary !== null ? [primary] : [];
    }

    Variants {
        model: shellRoot.desktopVisualizer2Screens
        delegate: DesktopVisualizer {
            enabled: musicSettingsStore.desktopVisualizer2 && !GameMode.active
            visualizerStyle: musicSettingsStore.desktopVisualizer2Style
            visualizerPosition: musicSettingsStore.desktopVisualizer2Position
            visualizerHeight: musicSettingsStore.desktopVisualizer2Height
            barsCount: musicSettingsStore.desktopVisualizer2BarsCount
            solidCount: musicSettingsStore.desktopVisualizer2SolidCount
            ledCount: musicSettingsStore.desktopVisualizer2LedCount
            segmentsCount: musicSettingsStore.desktopVisualizer2SegmentsCount
            glassSolidCount: musicSettingsStore.desktopVisualizer2GlassSolidCount
            glassSegmentsCount: musicSettingsStore.desktopVisualizer2GlassSegmentsCount
            barsThickness: musicSettingsStore.desktopVisualizer2BarsThickness
            barsRounding: musicSettingsStore.desktopVisualizer2BarsRounding
            barsOpacity: musicSettingsStore.desktopVisualizer2BarsOpacity
            wavesThickness: musicSettingsStore.desktopVisualizer2WavesThickness
            wavesOpacity: musicSettingsStore.desktopVisualizer2WavesOpacity
            swellThickness: musicSettingsStore.desktopVisualizer2SwellThickness
            swellOpacity: musicSettingsStore.desktopVisualizer2SwellOpacity
            solidThickness: musicSettingsStore.desktopVisualizer2SolidThickness
            solidRounding: musicSettingsStore.desktopVisualizer2SolidRounding
            solidOpacity: musicSettingsStore.desktopVisualizer2SolidOpacity
            segmentsThickness: musicSettingsStore.desktopVisualizer2SegmentsThickness
            segmentsRounding: musicSettingsStore.desktopVisualizer2SegmentsRounding
            segmentsOpacity: musicSettingsStore.desktopVisualizer2SegmentsOpacity
            glassSwellThickness: musicSettingsStore.desktopVisualizer2GlassSwellThickness
            glassSwellOpacity: musicSettingsStore.desktopVisualizer2GlassSwellOpacity
            glassSolidThickness: musicSettingsStore.desktopVisualizer2GlassSolidThickness
            glassSolidRounding: musicSettingsStore.desktopVisualizer2GlassSolidRounding
            glassSolidOpacity: musicSettingsStore.desktopVisualizer2GlassSolidOpacity
            glassSegmentsThickness: musicSettingsStore.desktopVisualizer2GlassSegmentsThickness
            glassSegmentsRounding: musicSettingsStore.desktopVisualizer2GlassSegmentsRounding
            glassSegmentsOpacity: musicSettingsStore.desktopVisualizer2GlassSegmentsOpacity
            ledThickness: musicSettingsStore.desktopVisualizer2LedThickness
            ledRounding: musicSettingsStore.desktopVisualizer2LedRounding
            ledOpacity: musicSettingsStore.desktopVisualizer2LedOpacity
            auroraOpacity: musicSettingsStore.desktopVisualizer2AuroraOpacity
            embersOpacity: musicSettingsStore.desktopVisualizer2EmbersOpacity
            sparklesOpacity: musicSettingsStore.desktopVisualizer2SparklesOpacity
            gain: musicSettingsStore.desktopVisualizer2Gain
            attack: musicSettingsStore.desktopVisualizer2Attack
            release: musicSettingsStore.desktopVisualizer2Release
            useCustomColor: musicSettingsStore.desktopVisualizer2UseCustomColor
            customColor: musicSettingsStore.desktopVisualizer2CustomColor
            ledRows: musicSettingsStore.desktopVisualizer2LedRows
            ledPeaks: musicSettingsStore.desktopVisualizer2LedPeaks
            ledMirror: musicSettingsStore.desktopVisualizer2LedMirror
            segmentsRows: musicSettingsStore.desktopVisualizer2SegmentsRows
            segmentsPeaks: musicSettingsStore.desktopVisualizer2SegmentsPeaks
            segmentsMirror: musicSettingsStore.desktopVisualizer2SegmentsMirror
            glassSegmentsRows: musicSettingsStore.desktopVisualizer2GlassSegmentsRows
            glassSegmentsPeaks: musicSettingsStore.desktopVisualizer2GlassSegmentsPeaks
            glassSegmentsMirror: musicSettingsStore.desktopVisualizer2GlassSegmentsMirror
            auroraThickness: musicSettingsStore.desktopVisualizer2AuroraThickness
            auroraRibbons: musicSettingsStore.desktopVisualizer2AuroraRibbons
            auroraSpeed: musicSettingsStore.desktopVisualizer2AuroraSpeed
            rainDensity: musicSettingsStore.desktopVisualizer2RainDensity
            rainSpeed: musicSettingsStore.desktopVisualizer2RainSpeed
            rainOpacity: musicSettingsStore.desktopVisualizer2RainOpacity
            scopeThickness: musicSettingsStore.desktopVisualizer2ScopeThickness
            scopeOpacity: musicSettingsStore.desktopVisualizer2ScopeOpacity
            lavaScale: musicSettingsStore.desktopVisualizer2LavaScale
            lavaSpeed: musicSettingsStore.desktopVisualizer2LavaSpeed
            lavaOpacity: musicSettingsStore.desktopVisualizer2LavaOpacity
            retrowaveSpeed: musicSettingsStore.desktopVisualizer2RetrowaveSpeed
            retrowaveOpacity: musicSettingsStore.desktopVisualizer2RetrowaveOpacity
        }
    }

    Variants {
        model: shellRoot.desktopVisualizerScreens
        delegate: DesktopVisualizer {
            enabled: musicSettingsStore.desktopVisualizer && !GameMode.active
            visualizerStyle: musicSettingsStore.desktopVisualizerStyle
            visualizerPosition: musicSettingsStore.desktopVisualizerPosition
            visualizerHeight: musicSettingsStore.desktopVisualizerHeight
            barsCount: musicSettingsStore.desktopVisualizerBarsCount
            solidCount: musicSettingsStore.desktopVisualizerSolidCount
            ledCount: musicSettingsStore.desktopVisualizerLedCount
            segmentsCount: musicSettingsStore.desktopVisualizerSegmentsCount
            glassSolidCount: musicSettingsStore.desktopVisualizerGlassSolidCount
            glassSegmentsCount: musicSettingsStore.desktopVisualizerGlassSegmentsCount
            barsThickness: musicSettingsStore.desktopVisualizerBarsThickness
            barsRounding: musicSettingsStore.desktopVisualizerBarsRounding
            barsOpacity: musicSettingsStore.desktopVisualizerBarsOpacity
            wavesThickness: musicSettingsStore.desktopVisualizerWavesThickness
            wavesOpacity: musicSettingsStore.desktopVisualizerWavesOpacity
            swellThickness: musicSettingsStore.desktopVisualizerSwellThickness
            swellOpacity: musicSettingsStore.desktopVisualizerSwellOpacity
            solidThickness: musicSettingsStore.desktopVisualizerSolidThickness
            solidRounding: musicSettingsStore.desktopVisualizerSolidRounding
            solidOpacity: musicSettingsStore.desktopVisualizerSolidOpacity
            segmentsThickness: musicSettingsStore.desktopVisualizerSegmentsThickness
            segmentsRounding: musicSettingsStore.desktopVisualizerSegmentsRounding
            segmentsOpacity: musicSettingsStore.desktopVisualizerSegmentsOpacity
            glassSwellThickness: musicSettingsStore.desktopVisualizerGlassSwellThickness
            glassSwellOpacity: musicSettingsStore.desktopVisualizerGlassSwellOpacity
            glassSolidThickness: musicSettingsStore.desktopVisualizerGlassSolidThickness
            glassSolidRounding: musicSettingsStore.desktopVisualizerGlassSolidRounding
            glassSolidOpacity: musicSettingsStore.desktopVisualizerGlassSolidOpacity
            glassSegmentsThickness: musicSettingsStore.desktopVisualizerGlassSegmentsThickness
            glassSegmentsRounding: musicSettingsStore.desktopVisualizerGlassSegmentsRounding
            glassSegmentsOpacity: musicSettingsStore.desktopVisualizerGlassSegmentsOpacity
            ledThickness: musicSettingsStore.desktopVisualizerLedThickness
            ledRounding: musicSettingsStore.desktopVisualizerLedRounding
            ledOpacity: musicSettingsStore.desktopVisualizerLedOpacity
            auroraOpacity: musicSettingsStore.desktopVisualizerAuroraOpacity
            embersOpacity: musicSettingsStore.desktopVisualizerEmbersOpacity
            sparklesOpacity: musicSettingsStore.desktopVisualizerSparklesOpacity
            gain: musicSettingsStore.desktopVisualizerGain
            attack: musicSettingsStore.desktopVisualizerAttack
            release: musicSettingsStore.desktopVisualizerRelease
            useCustomColor: musicSettingsStore.desktopVisualizerUseCustomColor
            customColor: musicSettingsStore.desktopVisualizerCustomColor
            ledRows: musicSettingsStore.desktopVisualizerLedRows
            ledPeaks: musicSettingsStore.desktopVisualizerLedPeaks
            ledMirror: musicSettingsStore.desktopVisualizerLedMirror
            segmentsRows: musicSettingsStore.desktopVisualizerSegmentsRows
            segmentsPeaks: musicSettingsStore.desktopVisualizerSegmentsPeaks
            segmentsMirror: musicSettingsStore.desktopVisualizerSegmentsMirror
            glassSegmentsRows: musicSettingsStore.desktopVisualizerGlassSegmentsRows
            glassSegmentsPeaks: musicSettingsStore.desktopVisualizerGlassSegmentsPeaks
            glassSegmentsMirror: musicSettingsStore.desktopVisualizerGlassSegmentsMirror
            auroraThickness: musicSettingsStore.desktopVisualizerAuroraThickness
            auroraRibbons: musicSettingsStore.desktopVisualizerAuroraRibbons
            auroraSpeed: musicSettingsStore.desktopVisualizerAuroraSpeed
            rainDensity: musicSettingsStore.desktopVisualizerRainDensity
            rainSpeed: musicSettingsStore.desktopVisualizerRainSpeed
            rainOpacity: musicSettingsStore.desktopVisualizerRainOpacity
            scopeThickness: musicSettingsStore.desktopVisualizerScopeThickness
            scopeOpacity: musicSettingsStore.desktopVisualizerScopeOpacity
            lavaScale: musicSettingsStore.desktopVisualizerLavaScale
            lavaSpeed: musicSettingsStore.desktopVisualizerLavaSpeed
            lavaOpacity: musicSettingsStore.desktopVisualizerLavaOpacity
            retrowaveSpeed: musicSettingsStore.desktopVisualizerRetrowaveSpeed
            retrowaveOpacity: musicSettingsStore.desktopVisualizerRetrowaveOpacity
        }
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

    // Servidor de notificaciones: una sola instancia para toda la shell.
    // Las barras sólo consumen el modelo; así no se pelea el bus D-Bus.
    NotificationServer {
        id: notifServer
        keepOnReload: true
        bodySupported: true
        imageSupported: true

        onNotification: function(notification) {
            // El chip muestra una sola notificación: al llegar una nueva,
            // cerramos las anteriores para que no reaparezcan al expirar.
            const old = notifServer.trackedNotifications.values.slice();
            for (const item of old)
                item.dismiss();

            // Mantenerla en trackedNotifications mientras esté viva.
            notification.tracked = true;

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
    // guardan las más recientes, de la más nueva a la más vieja.
    ListModel {
        id: notificationHistoryModel
    }

    Connections {
        target: notifServer
        function onNotification(notification) {
            notificationHistoryModel.insert(0, {
                appName: String(notification.appName || ""),
                summary: String(notification.summary || ""),
                body: String(notification.body || ""),
                appIcon: String(notification.appIcon || ""),
                desktopEntry: String(notification.desktopEntry || ""),
                stamp: Date.now()
            });
            while (notificationHistoryModel.count > 30)
                notificationHistoryModel.remove(notificationHistoryModel.count - 1);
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
            opened = false;
            closing = true;
        }

        function finishClose() {
            closing = false;
            activeScreen = null;
            menuGcTimer.restart();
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

        function open(screen) {
            if (secondMenuState.opened)
                secondMenuState.close();
            activeScreen = screen;
            lastScreen = screen;
            closing = false;
            mode = "apps";
            category = "all";
            opened = true;
        }

        function close() {
            if (!opened)
                return;
            opened = false;
            closing = true;
        }

        function finishClose() {
            closing = false;
            activeScreen = null;
            menuGcTimer.restart();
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
            opened = false;
            closing = true;
        }

        function finishClose() {
            closing = false;
            activeScreen = null;
            menuGcTimer.restart();
        }
    }

    // Estado global de los ajustes rápidos: "no molestar" silencia el chip
    // de notificaciones y "mantener despierto" inhibe la inactividad.
    property QtObject quickState: QtObject {
        property bool doNotDisturb: false
        property bool keepAwake: false
    }

    // Modo Gaming: no molestar y perfil de energía en rendimiento
    // mientras dura, restaurando lo que hubiera al salir. El fondo
    // animado no se toca: es de cada quien (Waywallen, plugins de KDE).
    property bool gameSavedDnd: false
    property string gameSavedProfile: ""

    Connections {
        target: GameMode
        function onActiveChanged() {
            if (GameMode.active) {
                shellRoot.gameSavedDnd = shellRoot.quickState.doNotDisturb;
                shellRoot.quickState.doNotDisturb = true;
                shellRoot.gameSavedProfile = "";
                if (!gamePowerQuery.running)
                    gamePowerQuery.running = true;
            } else {
                shellRoot.quickState.doNotDisturb = shellRoot.gameSavedDnd;
                if (shellRoot.gameSavedProfile.length > 0) {
                    Quickshell.execDetached(["caparazon-wm", "power-profile",
                        "--set", shellRoot.gameSavedProfile]);
                    shellRoot.gameSavedProfile = "";
                }
            }
        }
    }

    Process {
        id: gamePowerQuery
        command: ["caparazon-wm", "power-profile"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!GameMode.active)
                    return;
                try {
                    const doc = JSON.parse(text);
                    const choices = Array.isArray(doc.choices)
                        ? doc.choices : [];
                    if (choices.indexOf("performance") === -1)
                        return;
                    if (typeof doc.profile === "string"
                            && doc.profile.length > 0
                            && doc.profile !== "performance") {
                        shellRoot.gameSavedProfile = doc.profile;
                        Quickshell.execDetached(["caparazon-wm",
                            "power-profile", "--set", "performance"]);
                    }
                } catch (e) { }
            }
        }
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
            trayMenuState: shellRoot.trayMenuState
            secondMenuState: shellRoot.secondMenuState
        }
    }
}

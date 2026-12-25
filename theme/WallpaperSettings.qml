pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "../modules/wallpaper/WallpaperLogic.js" as WallpaperLogic

/*
  Ajustes del motor de fondos en ~/.config/caparazon/wallpaper.json, con
  escritura atómica y seguimiento de cambios externos.
*/

Item {
    id: root
    visible: false

    // Las carpetas de fondos no están fijas: el usuario las elige en el
    // panel Fondos y se guardan en wallpaper.json.
    readonly property var validSchemes: [
        "scheme-tonal-spot",
        "scheme-vibrant",
        "scheme-expressive",
        "scheme-content",
        "scheme-fidelity",
        "scheme-neutral",
        "scheme-monochrome",
        "scheme-rainbow",
        "scheme-fruit-salad"
    ]
    readonly property var validTransitions: ["fade", "zoom", "slide"]
    readonly property int minTransitionMs: 200
    readonly property int maxTransitionMs: 1500
    readonly property int defaultTransitionMs: 300

    readonly property string configDir: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0)
            ? xdg : Quickshell.env("HOME") + "/.config";
        return base + "/caparazon";
    }
    readonly property string configPath: root.configDir + "/wallpaper.json"
    readonly property string cacheDir: {
        const xdg = Quickshell.env("XDG_CACHE_HOME");
        const base = (xdg && xdg.length > 0)
            ? xdg : Quickshell.env("HOME") + "/.cache";
        return base + "/caparazon";
    }
    readonly property string homeDir: Quickshell.env("HOME") || ""
    // Binarios del backend Go instalados en PATH (~/.local/bin).
    readonly property string scriptPath: "caparazon-wallpaper"
    readonly property string kdeSyncPath: "caparazon-kde-wallpaper"
    readonly property string kdeThemeSyncPath: "caparazon-kde-theme"
    // En Plasma la capa QML WallpaperLayer va en WlrLayer.Bottom (sobre el
    // escritorio de Plasma y bajo las ventanas) y el plugin
    // org.caparazon.shell.wallpaper queda debajo como respaldo estático.
    readonly property bool plasmaSession: {
        const desktop = (String(Quickshell.env("XDG_CURRENT_DESKTOP") || "")
            + ":" + String(Quickshell.env("XDG_SESSION_DESKTOP") || ""))
            .toUpperCase();
        if (desktop.indexOf("NIRI") >= 0)
            return false;
        if (desktop.indexOf("KDE") >= 0 || desktop.indexOf("PLASMA") >= 0)
            return true;
        const full = String(Quickshell.env("KDE_FULL_SESSION") || "")
            .toLowerCase();
        return full === "true" || full === "1" || full === "yes";
    }

    // ── Configuración persistida ───────────────────────────────────────
    property bool enabled: false
    property string current: ""
    property var folders: []
    property string scheme: "scheme-tonal-spot"
    property bool colorsFromWallpaper: true
    property string transition: "fade"
    property int transitionMs: 300
    property bool kenBurns: false
    property bool loaded: false
    property bool syncing: false
    property bool savePending: false
    property bool kdeSyncRunning: false
    property bool kdeSyncPending: false
    property string kdeSyncError: ""
    property string kdeSyncStdout: ""
    property string kdeSyncStderr: ""
    // Además del wallpaper, el esquema de color del tema global Caparazón se
    // regenera con la paleta del fondo: así el splash de KDE y las ventanas
    // usan el último color extraído, no el del arranque anterior.
    property bool kdeThemeSyncRunning: false
    property bool kdeThemeSyncPending: false

    // ── Estado del escaneo y de la extracción ──────────────────────────
    property var wallpapers: []
    property var scannedFolders: []
    property bool scanning: false
    property string scanError: ""
    property bool extracting: false
    property string extractError: ""
    property string lastExtracted: ""
    property string pickError: ""

    property string lastExtractTarget: ""
    property string lastExtractScheme: ""
    property bool scanPending: false
    property bool extractPending: false
    property bool paletteSyncPending: false
    property string scanStdout: ""
    property string scanStderr: ""
    property string extractStdout: ""
    property string extractStderr: ""

    function normalizeDuration(value) {
        const number = typeof value === "number" ? value : Number(value);
        if (value === null || value === undefined || value === ""
                || !isFinite(number))
            return root.defaultTransitionMs;
        const rounded = Math.round(number);
        if (rounded < root.minTransitionMs)
            return root.minTransitionMs;
        if (rounded > root.maxTransitionMs)
            return root.maxTransitionMs;
        return rounded;
    }

    function expandFolder(folder) {
        return WallpaperLogic.expandFolder(folder, root.homeDir);
    }

    // Con el motor apagado la paleta vuelve al acento del sistema. Si
    // ThemeStyle todavía no está listo, onLoadedChanged reintenta.
    function syncPaletteSource() {
        if (typeof ThemeStyle === "undefined"
                || typeof ThemeStyle.setPaletteSource !== "function")
            return;
        if (!ThemeStyle.loaded) {
            root.paletteSyncPending = true;
            return;
        }
        root.paletteSyncPending = false;
        if (root.enabled && root.colorsFromWallpaper) {
            ThemeStyle.setPaletteSource("wallpaper");
        } else {
            ThemeStyle.setPaletteSource("accent");
        }
    }

    // ── Carga y validación de wallpaper.json ───────────────────────────
    function applyAdapter() {
        const wasLoaded = root.loaded;
        const prevCurrent = root.current;
        const prevScheme = root.scheme;
        const prevEnabled = root.enabled;
        const prevColors = root.colorsFromWallpaper;
        const prevFolders = JSON.stringify(root.folders || []);
        const prevTransition = root.transition;
        const prevTransitionMs = root.transitionMs;
        const prevKenBurns = root.kenBurns;

        const nextEnabled = adapter.enabled === true;
        const nextCurrent = typeof adapter.current === "string"
            ? adapter.current.trim() : "";
        const cleanFolders = WallpaperLogic.cleanFolderList(adapter.folders);
        const nextFolders = cleanFolders;
        const nextScheme = root.validSchemes.indexOf(adapter.scheme) >= 0
            ? adapter.scheme : "scheme-tonal-spot";
        const nextColors = adapter.colorsFromWallpaper === true;
        const nextTransition =
            root.validTransitions.indexOf(adapter.transition) >= 0
                ? adapter.transition : "fade";
        const nextDuration = root.normalizeDuration(adapter.transitionMs);
        const nextKenBurns = adapter.kenBurns === true;

        const needsRewrite =
            adapter.enabled !== nextEnabled
            || adapter.current !== nextCurrent
            || JSON.stringify(cleanFolders) !== JSON.stringify(nextFolders)
            || adapter.scheme !== nextScheme
            || adapter.colorsFromWallpaper !== nextColors
            || adapter.transition !== nextTransition
            || adapter.transitionMs !== nextDuration
            || adapter.kenBurns !== nextKenBurns;

        root.syncing = true;
        root.enabled = nextEnabled;
        root.current = nextCurrent;
        root.folders = nextFolders;
        root.scheme = nextScheme;
        root.colorsFromWallpaper = nextColors;
        root.transition = nextTransition;
        root.transitionMs = nextDuration;
        root.kenBurns = nextKenBurns;
        root.syncing = false;
        root.loaded = true;

        root.syncPaletteSource();
        const paletteInputsChanged = !wasLoaded
            || prevCurrent !== root.current
            || prevScheme !== root.scheme
            || prevEnabled !== root.enabled
            || prevColors !== root.colorsFromWallpaper;
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "" && paletteInputsChanged)
            root.extractColors();

        if (needsRewrite)
            root.scheduleSave();
        if (!wasLoaded)
            root.refresh();
        else if (prevFolders !== JSON.stringify(root.folders || []))
            root.refresh();

        const kdeInputsChanged = !wasLoaded
            || prevEnabled !== root.enabled
            || prevCurrent !== root.current
            || prevTransition !== root.transition
            || prevTransitionMs !== root.transitionMs
            || prevKenBurns !== root.kenBurns;
        if (kdeInputsChanged)
            root.scheduleKdeSync();

        // Con el motor activo y colores del fondo, la extracción que sigue
        // programa la sincronización al terminar; en el resto de casos se
        // sincroniza ya la paleta efectiva (acento o fondo ya extraído).
        const extractsPalette = root.enabled && root.colorsFromWallpaper
            && root.current !== "";
        if (!wasLoaded && !extractsPalette && root.current !== "")
            root.scheduleKdeThemeSync();
    }

    // ── Escritura atómica ──────────────────────────────────────────────
    function configText() {
        return JSON.stringify({
            "enabled": root.enabled,
            "current": root.current,
            "folders": root.folders || [],
            "scheme": root.scheme,
            "colorsFromWallpaper": root.colorsFromWallpaper,
            "transition": root.transition,
            "transitionMs": root.transitionMs,
            "kenBurns": root.kenBurns
        });
    }

    function scheduleSave() {
        if (!root.loaded)
            return;
        saveTimer.restart();
    }

    function flushSave() {
        if (!root.loaded)
            return;
        if (writer.running) {
            root.savePending = true;
            return;
        }
        root.savePending = false;
        writer.command = [
            "bash", "-c",
            "mkdir -p \"$1\"; printf '%s\\n' \"$2\" > \"$3.tmp\" && mv \"$3.tmp\" \"$3\"",
            "bash",
            root.configDir,
            root.configText(),
            root.configPath
        ];
        writer.running = true;
    }

    // ── Setters públicos ───────────────────────────────────────────────
    function setEnabled(value) {
        const next = value === true;
        if (root.enabled === next)
            return false;
        root.syncing = true;
        root.enabled = next;
        root.syncing = false;
        root.scheduleSave();
        root.syncPaletteSource();
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "")
            root.extractColors();
        else if (root.current !== "")
            root.scheduleKdeThemeSync();
        root.scheduleKdeSync();
        return true;
    }

    function setCurrent(path) {
        const next = String(path || "").trim();
        if (next.length === 0)
            return false;
        if (root.current === next && root.enabled)
            return false;
        root.syncing = true;
        root.current = next;
        root.enabled = true;
        root.syncing = false;
        root.scheduleSave();
        root.syncPaletteSource();
        if (root.colorsFromWallpaper)
            root.extractColors();
        else
            root.scheduleKdeThemeSync();
        root.scheduleKdeSync();
        return true;
    }

    // Suelta el fondo propio y deja de gestionar el escritorio de KDE.
    // Conserva `current` para poder volver a encender el motor con el mismo
    // fondo; la paleta efectiva pasa a "accent" mientras esté apagado.
    // No se invoca la sincronización con KDE: apagar el motor no debe pisar
    // el fondo que el usuario tenga en Plasma.
    function clearToKde() {
        return root.setEnabled(false);
    }

    function folderForStorage(path) {
        const value = String(path || "").trim();
        if (value.length === 0)
            return "";
        const home = String(root.homeDir || "").replace(/\/+$/, "");
        if (home.length > 0) {
            if (value === home)
                return "~";
            if (value.indexOf(home + "/") === 0)
                return "~" + value.slice(home.length);
        }
        return value;
    }

    function setFolders(list) {
        const cleaned = WallpaperLogic.cleanFolderList(list);
        if (JSON.stringify(cleaned) === JSON.stringify(root.folders || []))
            return false;
        root.syncing = true;
        root.folders = cleaned;
        root.syncing = false;
        root.scheduleSave();
        if (root.loaded)
            root.refresh();
        return true;
    }

    function addFolder(path) {
        const expanded = root.expandFolder(String(path || "").trim());
        if (expanded.length === 0)
            return false;
        const current = WallpaperLogic.cleanFolderList(root.folders) || [];
        return root.setFolders(current.concat([root.folderForStorage(expanded)]));
    }

    function removeFolder(folder) {
        const target = String(folder || "");
        const current = WallpaperLogic.cleanFolderList(root.folders) || [];
        const next = [];
        for (let i = 0; i < current.length; ++i) {
            if (current[i] !== target)
                next.push(current[i]);
        }
        if (next.length === current.length)
            return false;
        return root.setFolders(next);
    }

    // Abre el selector nativo de carpetas (kdialog en Plasma, zenity como
    // respaldo) y añade la elegida a las carpetas de fondos.
    function chooseFolder() {
        if (folderPicker.running)
            return false;
        const folders = WallpaperLogic.cleanFolderList(root.folders) || [];
        const start = folders.length > 0
            ? root.expandFolder(folders[0])
            : (root.homeDir || "/");
        root.pickError = "";
        folderPicker.command = [
            "bash", "-c",
            'if command -v kdialog >/dev/null 2>&1; then exec kdialog --title "Elegir carpeta de fondos" --getexistingdirectory "$1"; fi; ' +
            'if command -v zenity >/dev/null 2>&1; then exec zenity --file-selection --directory --title="Elegir carpeta de fondos" --filename="$1/"; fi; ' +
            'exit 127',
            "bash",
            start
        ];
        folderPicker.running = true;
        return true;
    }

    function handleFolderPicked(exitCode, output) {
        const path = String(output || "").trim();
        if (exitCode === 0 && path.length > 0) {
            root.addFolder(path);
            root.pickError = "";
        } else if (exitCode === 127) {
            root.pickError = "No hay selector de carpetas disponible (kdialog o zenity).";
        }
    }

    function setScheme(value) {
        if (root.validSchemes.indexOf(value) < 0)
            return false;
        if (root.scheme === value)
            return false;
        root.syncing = true;
        root.scheme = value;
        root.syncing = false;
        root.scheduleSave();
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "")
            root.extractColors();
        return true;
    }

    function setColorsFromWallpaper(value) {
        const next = value === true;
        if (root.colorsFromWallpaper === next)
            return false;
        root.syncing = true;
        root.colorsFromWallpaper = next;
        root.syncing = false;
        root.scheduleSave();
        root.syncPaletteSource();
        if (root.enabled && next && root.current !== "")
            root.extractColors();
        else if (root.current !== "")
            root.scheduleKdeThemeSync();
        return true;
    }

    function setTransition(value) {
        if (root.validTransitions.indexOf(value) < 0)
            return false;
        if (root.transition === value)
            return false;
        root.syncing = true;
        root.transition = value;
        root.syncing = false;
        root.scheduleSave();
        root.scheduleKdeSync();
        return true;
    }

    function setTransitionMs(value) {
        const number = typeof value === "number" ? value : Number(value);
        if (value === null || value === undefined || value === ""
                || !isFinite(number))
            return false;
        const next = root.normalizeDuration(number);
        if (root.transitionMs === next)
            return false;
        root.syncing = true;
        root.transitionMs = next;
        root.syncing = false;
        root.scheduleSave();
        root.scheduleKdeSync();
        return true;
    }

    function setKenBurns(value) {
        const next = value === true;
        if (root.kenBurns === next)
            return false;
        root.syncing = true;
        root.kenBurns = next;
        root.syncing = false;
        root.scheduleSave();
        root.scheduleKdeSync();
        return true;
    }

    // ── Sincronización del fondo con KDE Plasma ────────────────────────
    // La shell sólo manda el estado actual al sincronizador; éste habla con
    // plasmashell por D-Bus (evaluateScript) si hay sesión Plasma y el
    // plugin de Caparazón está instalado, o cae a org.kde.image. No bloquea la
    // UI y coalesce cambios rápidos: si hay un proceso en marcha se encola
    // una única nueva pasada con los valores más recientes.
    function kdeSyncArgs() {
        const args = [
            root.kdeSyncPath,
            "--path", root.current,
            "--transition", root.transition,
            "--duration-ms", String(root.transitionMs)
        ];
        args.push(root.kenBurns ? "--ken-burns=1" : "--ken-burns=0");
        return args;
    }

    function scheduleKdeSync() {
        if (!root.loaded || !root.enabled || root.current === ""
                || !root.plasmaSession) {
            kdeSyncTimer.stop();
            root.kdeSyncPending = false;
            return;
        }
        kdeSyncTimer.restart();
    }

    function applyKdeSync() {
        if (!root.loaded || !root.enabled || root.current === ""
                || !root.plasmaSession)
            return false;
        if (kdeSyncProcess.running) {
            root.kdeSyncPending = true;
            return false;
        }
        root.kdeSyncPending = false;
        root.kdeSyncError = "";
        root.kdeSyncStdout = "";
        root.kdeSyncStderr = "";
        root.kdeSyncRunning = true;
        kdeSyncProcess.command = root.kdeSyncArgs();
        kdeSyncProcess.running = true;
        return true;
    }

    function kdeThemeSyncSource() {
        return root.enabled && root.colorsFromWallpaper
            ? "wallpaper" : "accent";
    }

    function kdeThemeSyncArgs() {
        // El estilo activo decide la paleta; la fuente efectiva puede ser el
        // último fondo extraído o el acento del sistema si el motor está
        // apagado o no pinta los colores.
        if (root.kdeThemeSyncSource() === "wallpaper") {
            return [
                root.kdeThemeSyncPath, "--sync", "--no-apply",
                "--palette-source", "wallpaper", "--style", ThemeStyle.style
            ];
        }
        return [
            root.kdeThemeSyncPath, "--sync", "--no-apply",
            "--palette-source", "accent", "--style", ThemeStyle.style
        ];
    }

    function applyKdeThemeSync() {
        if (!root.loaded || !root.plasmaSession || root.current === "")
            return false;
        if (typeof ThemeStyle === "undefined" || !ThemeStyle.loaded) {
            root.kdeThemeSyncPending = true;
            return false;
        }
        if (kdeThemeSyncProcess.running) {
            root.kdeThemeSyncPending = true;
            return false;
        }
        root.kdeThemeSyncPending = false;
        root.kdeThemeSyncRunning = true;
        kdeThemeSyncProcess.command = root.kdeThemeSyncArgs();
        kdeThemeSyncProcess.running = true;
        return true;
    }

    function scheduleKdeThemeSync() {
        return root.applyKdeThemeSync();
    }

    function handleKdeThemeSyncExit() {
        root.kdeThemeSyncRunning = false;
        if (root.kdeThemeSyncPending) {
            root.kdeThemeSyncPending = false;
            root.applyKdeThemeSync();
        }
    }

    function handleKdeSyncExit(exitCode) {
        root.kdeSyncRunning = false;
        if (exitCode !== 0) {
            const detail = String(root.kdeSyncStderr || "").trim()
                || String(root.kdeSyncStdout || "").trim();
            root.kdeSyncError = WallpaperLogic.parseError(detail,
                "No se pudo aplicar el fondo a KDE.");
        } else {
            root.kdeSyncError = "";
        }
        if (root.kdeSyncPending) {
            root.kdeSyncPending = false;
            if (root.enabled && root.current !== "")
                root.applyKdeSync();
        }
    }

    // Reacciones a cambios directos de propiedades (además de los setters).
    onEnabledChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        root.syncPaletteSource();
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "")
            root.extractColors();
        else if (root.current !== "")
            root.scheduleKdeThemeSync();
        root.scheduleKdeSync();
    }
    onCurrentChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "")
            root.extractColors();
        else if (root.current !== "")
            root.scheduleKdeThemeSync();
        root.scheduleKdeSync();
    }
    onColorsFromWallpaperChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        root.syncPaletteSource();
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "")
            root.extractColors();
        else if (root.current !== "")
            root.scheduleKdeThemeSync();
    }
    onSchemeChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        if (root.enabled && root.colorsFromWallpaper
                && root.current !== "")
            root.extractColors();
    }
    onTransitionChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        root.scheduleKdeSync();
    }
    onTransitionMsChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        root.scheduleKdeSync();
    }
    onKenBurnsChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        root.scheduleKdeSync();
    }
    onFoldersChanged: {
        if (root.syncing)
            return;
        root.scheduleSave();
        if (root.loaded)
            root.refresh();
    }

    // ── Escaneo del catálogo ───────────────────────────────────────────
    function scanCommand() {
        const command = [root.scriptPath, "scan"];
        const folders = WallpaperLogic.cleanFolderList(root.folders);
        for (let i = 0; i < folders.length; ++i) {
            const expanded = root.expandFolder(folders[i]);
            if (expanded.length === 0)
                continue;
            command.push("--dir");
            command.push(expanded);
        }
        command.push("--cache", root.cacheDir);
        return command;
    }

    function refresh() {
        const folders = WallpaperLogic.cleanFolderList(root.folders) || [];
        if (folders.length === 0) {
            root.scanPending = false;
            root.scanning = false;
            root.scanError = "";
            root.wallpapers = [];
            root.scannedFolders = [];
            return;
        }
        if (scanProcess.running) {
            root.scanPending = true;
            return;
        }
        root.scanPending = false;
        root.scanning = true;
        root.scanError = "";
        root.scanStdout = "";
        root.scanStderr = "";
        scanProcess.command = root.scanCommand();
        scanProcess.running = true;
    }

    function handleScanExit(exitCode) {
        if ((WallpaperLogic.cleanFolderList(root.folders) || []).length === 0) {
            root.scanning = false;
            root.scanPending = false;
            root.scanError = "";
            root.wallpapers = [];
            root.scannedFolders = [];
            return;
        }
        root.scanning = false;
        const parsed = exitCode === 0
            ? WallpaperLogic.parseScan(root.scanStdout) : null;
        if (exitCode !== 0 || !parsed) {
            root.scanError = WallpaperLogic.parseError(root.scanStderr,
                "No se pudieron leer los fondos.");
        } else {
            root.wallpapers = parsed.wallpapers;
            if (parsed.folders.length > 0)
                root.scannedFolders = parsed.folders;
            root.scanError = "";
        }
        if (root.scanPending) {
            root.scanPending = false;
            root.refresh();
        }
    }

    // ── Extracción de paleta ───────────────────────────────────────────
    function extractCommand() {
        return [
            root.scriptPath, "extract", root.current,
            "--cache", root.cacheDir, "--scheme", root.scheme
        ];
    }

    function extractColors() {
        if (!root.enabled || root.current === "")
            return false;
        if (extractProcess.running) {
            root.extractPending = true;
            return true;
        }
        root.extracting = true;
        root.extractError = "";
        root.extractStdout = "";
        root.extractStderr = "";
        root.lastExtractTarget = root.current;
        root.lastExtractScheme = root.scheme;
        extractProcess.command = root.extractCommand();
        extractProcess.running = true;
        return true;
    }

    function handleExtractExit(exitCode) {
        root.extracting = false;
        const target = root.lastExtractTarget;
        const stillCurrent = root.enabled && root.colorsFromWallpaper
            && target === root.current
            && root.lastExtractScheme === root.scheme;
        // Si mientras se extraía cambió el fondo o el esquema, este resultado
        // ya no sirve: no se pinta su paleta ni se pisa lastExtracted. La
        // extracción pendiente del destino actual arranca justo abajo.
        if (stillCurrent) {
            if (exitCode !== 0) {
                root.extractError = WallpaperLogic.parseError(
                    root.extractStderr,
                    "No se pudieron extraer los colores del fondo.");
            } else {
                const parsed = WallpaperLogic.parseExtract(root.extractStdout);
                if (!parsed) {
                    root.extractError =
                        "No se pudo interpretar la paleta extraída.";
                } else {
                    root.lastExtracted = parsed.source.length > 0
                        ? parsed.source : target;
                    root.extractError = "";
                    if (typeof MatugenPalette !== "undefined"
                            && typeof MatugenPalette.reload === "function")
                        MatugenPalette.reload();
                    root.syncPaletteSource();
                    root.scheduleKdeThemeSync();
                }
            }
        }
        if (root.extractPending) {
            root.extractPending = false;
            if (root.enabled && root.current !== "")
                root.extractColors();
        } else if (root.enabled && root.colorsFromWallpaper
                && root.current !== ""
                && (root.lastExtracted !== root.current
                    || root.extractError !== "")) {
            // Un fallo de extracción no debe quedarse pegado al cambiar de
            // fondo si quedó un resultado viejo en la caché.
            if (root.lastExtracted !== root.current)
                root.extractColors();
        }
    }

    Connections {
        target: ThemeStyle
        function onLoadedChanged() {
            if (!ThemeStyle.loaded || !root.loaded)
                return;
            root.syncPaletteSource();
            if (root.enabled && root.colorsFromWallpaper
                    && root.current !== "" && !root.extracting
                    && root.lastExtracted !== root.current)
                root.extractColors();
            if (root.kdeThemeSyncPending)
                root.scheduleKdeThemeSync();
        }
        function onStyleChanged() {
            if (!root.loaded || !root.plasmaSession)
                return;
            root.scheduleKdeThemeSync();
        }
        function onPaletteSourceChanged() {
            if (!root.loaded || !root.plasmaSession)
                return;
            root.scheduleKdeThemeSync();
        }
    }

    Timer {
        id: saveTimer
        interval: 80
        repeat: false
        onTriggered: root.flushSave()
    }

    Process {
        id: writer
        onExited: {
            if (root.savePending)
                root.flushSave();
        }
    }

    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"enabled\":false,\"current\":\"\",\"folders\":[],\"scheme\":\"scheme-tonal-spot\",\"colorsFromWallpaper\":true,\"transition\":\"fade\",\"transitionMs\":700,\"kenBurns\":false}' > \"$2\"",
            "bash",
            root.configDir,
            root.configPath
        ]
        onExited: file.reload()
    }

    FileView {
        id: file
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property bool enabled: false
            property string current: ""
            property var folders: []
            property string scheme: "scheme-tonal-spot"
            property bool colorsFromWallpaper: true
            property string transition: "fade"
            property int transitionMs: 300
            property bool kenBurns: false
        }
    }

    Connections {
        target: file
        function onLoaded() {
            root.applyAdapter();
        }
    }

    Process {
        id: folderPicker
        property string output: ""
        stdout: StdioCollector {
            onStreamFinished: folderPicker.output = String(text || "")
        }
        onExited: (exitCode) => {
            root.handleFolderPicked(exitCode, folderPicker.output);
            folderPicker.output = "";
        }
    }

    Process {
        id: scanProcess
        stdout: StdioCollector {
            onStreamFinished: root.scanStdout = String(text || "")
        }
        stderr: StdioCollector {
            onStreamFinished: root.scanStderr = String(text || "")
        }
        onExited: (exitCode) => root.handleScanExit(exitCode)
    }

    Process {
        id: extractProcess
        stdout: StdioCollector {
            onStreamFinished: root.extractStdout = String(text || "")
        }
        stderr: StdioCollector {
            onStreamFinished: root.extractStderr = String(text || "")
        }
        onExited: (exitCode) => root.handleExtractExit(exitCode)
    }

    Timer {
        id: kdeSyncTimer
        interval: 140
        repeat: false
        onTriggered: root.applyKdeSync()
    }

    Process {
        id: kdeSyncProcess
        stdout: StdioCollector {
            onStreamFinished: root.kdeSyncStdout = String(text || "")
        }
        stderr: StdioCollector {
            onStreamFinished: root.kdeSyncStderr = String(text || "")
        }
        onExited: (exitCode) => root.handleKdeSyncExit(exitCode)
    }

    Process {
        id: kdeThemeSyncProcess
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: root.handleKdeThemeSyncExit()
    }
}

pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "StyleProfiles.js" as StyleProfiles

/*
  Estilo de color, perfil visual y fuente de paleta de la shell. Persiste en
  ~/.config/caparazon/style.json y aplica el estilo automático por hora.
*/
Item {
    id: root
    visible: false

    readonly property var styles: [
        "material", "oled", "perla", "ghost", "mamba-negra"
    ]
    readonly property string configDir: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0)
            ? xdg : Quickshell.env("HOME") + "/.config";
        return base + "/caparazon";
    }
    readonly property string configPath: configDir + "/style.json"

    readonly property string paletteCacheDir: {
        const xdg = Quickshell.env("XDG_CACHE_HOME")
        const base = (xdg && xdg.length > 0) ? xdg : Quickshell.env("HOME") + "/.cache"
        return base + "/caparazon"
    }

    readonly property var paletteSources: ["accent", "wallpaper"]

    property string style: "material"
    property bool autoStyle: false
    property string profile: "caparazon"
    property string paletteSource: "accent"
    // Forma independiente del perfil: "auto" respeta la forma del estilo;
    // los demás valores la sobrescriben sin cambiar paleta ni estilo.
    readonly property var shapeBarOptions: ["auto", "lip", "contained", "pill"]
    readonly property var shapeDockOptions: ["auto", "default", "floating", "integrated"]
    readonly property var shapeCornerOptions: ["auto", "round", "square", "cut"]
    property string shapeBar: "auto"
    property string shapeDock: "auto"
    property string shapeCorners: "auto"
    // Esquinas redondeadas de pantalla (capas overlay en las cuatro
    // esquinas del monitor, como enableCorners de Ambxst).
    property bool screenCorners: true
    property bool loaded: false
    property bool syncing: false

    readonly property var profiles: StyleProfiles.ids()

    readonly property string paletteFile: {
        if (root.paletteSource === "wallpaper")
            return "colors-wallpaper-" + root.style + ".json";
        if (root.style === "oled")
            return "colors-oled.json";
        if (root.style === "perla")
            return "colors-perla.json";
        if (root.style === "ghost")
            return "colors-ghost.json";
        if (root.style === "mamba-negra")
            return "colors-mamba-negra.json";
        return "colors.json";
    }

    function palettePathFor(name, source) {
        const mode = source === "wallpaper" ? "wallpaper" : "accent";
        const safeName = root.styles.indexOf(name) >= 0 ? name : "material";
        if (mode === "wallpaper")
            return root.paletteCacheDir + "/colors-wallpaper-" + safeName + ".json";
        if (safeName === "oled")
            return root.paletteCacheDir + "/colors-oled.json";
        if (safeName === "perla")
            return root.paletteCacheDir + "/colors-perla.json";
        if (safeName === "ghost")
            return root.paletteCacheDir + "/colors-ghost.json";
        if (safeName === "mamba-negra")
            return root.paletteCacheDir + "/colors-mamba-negra.json";
        return root.paletteCacheDir + "/colors.json";
    }

    function wallpaperPalettePathFor(name) {
        return root.palettePathFor(name, "wallpaper");
    }

    function setStyle(value) {
        if (root.styles.indexOf(value) === -1)
            return;
        if (root.style === value)
            return;

        root.style = value;
    }

    function setPaletteSource(value) {
        if (root.paletteSources.indexOf(value) === -1)
            return false;
        if (root.paletteSource === value)
            return true;
        root.paletteSource = value;
        return true;
    }

    function setProfile(value) {
        if (!StyleProfiles.isValidId(value))
            return false;
        const normalized = StyleProfiles.normalizeId(value);
        if (root.profile === normalized)
            return true;
        root.profile = normalized;
        return true;
    }

    function setShapeBar(value) {
        if (root.shapeBarOptions.indexOf(value) === -1)
            return false;
        if (root.shapeBar === value)
            return true;
        root.shapeBar = value;
        return true;
    }

    function setShapeDock(value) {
        if (value === "island")
            value = "floating";
        if (root.shapeDockOptions.indexOf(value) === -1)
            return false;
        if (root.shapeDock === value)
            return true;
        root.shapeDock = value;
        return true;
    }

    function setShapeCorners(value) {
        if (root.shapeCornerOptions.indexOf(value) === -1)
            return false;
        if (root.shapeCorners === value)
            return true;
        root.shapeCorners = value;
        return true;
    }

    function setScreenCorners(value) {
        const wanted = value === true;
        if (root.screenCorners === wanted)
            return false;
        root.screenCorners = wanted;
        return true;
    }

    function setShape(bar, dock, corners) {
        if (dock === "island")
            dock = "floating";
        if (root.shapeBarOptions.indexOf(bar) === -1
                || root.shapeDockOptions.indexOf(dock) === -1
                || root.shapeCornerOptions.indexOf(corners) === -1)
            return false;
        if (root.shapeBar === bar && root.shapeDock === dock
                && root.shapeCorners === corners)
            return true;
        root.syncing = true;
        root.shapeBar = bar;
        root.shapeDock = dock;
        root.shapeCorners = corners;
        root.syncing = false;
        root.save();
        return true;
    }

    function applyProfile(value) {
        if (!StyleProfiles.isValidId(value))
            return false;
        const normalized = StyleProfiles.normalizeId(value);
        const info = StyleProfiles.profile(normalized);
        const paletteStyle = info ? info.palette : null;
        const nextStyle = (normalized !== "caparazon" && paletteStyle
            && root.styles.indexOf(paletteStyle) >= 0)
            ? paletteStyle : null;

        root.syncing = true;
        root.profile = normalized;
        if (nextStyle)
            root.setStyle(nextStyle);
        root.syncing = false;
        root.save();
        return true;
    }

    function styleForHour(hour) {
        if (hour >= 6 && hour < 12)
            return "perla";
        if (hour >= 12 && hour < 19)
            return "material";
        return "oled";
    }

    function applyAutoStyle() {
        if (!root.autoStyle)
            return;
        root.setStyle(root.styleForHour(new Date().getHours()));
    }

    function setAutoStyle(value) {
        if (root.autoStyle === value)
            return;
        root.autoStyle = value;
        root.applyAutoStyle();
    }

    function save() {
        if (!root.loaded)
            return;

        writer.command = [
            "bash", "-c",
            "printf '%s\\n' \"$1\" > \"$2.tmp\" && mv \"$2.tmp\" \"$2\"",
            "bash",
            "{\"style\":\"" + root.style + "\",\"auto\":"
                + (root.autoStyle ? "true" : "false")
                + ",\"profile\":\"" + root.profile
                + "\",\"paletteSource\":\"" + root.paletteSource
                + "\",\"shapeBar\":\"" + root.shapeBar
                + "\",\"shapeDock\":\"" + root.shapeDock
                + "\",\"shapeCorners\":\"" + root.shapeCorners
                + "\",\"screenCorners\":" + (root.screenCorners ? "true" : "false")
                + "}",
            root.configPath
        ];
        writer.running = true;
    }

    onStyleChanged: if (!root.syncing) root.save()
    onAutoStyleChanged: if (!root.syncing) root.save()
    onProfileChanged: if (!root.syncing) root.save()
    onPaletteSourceChanged: if (!root.syncing) root.save()
    onShapeBarChanged: if (!root.syncing) root.save()
    onShapeDockChanged: if (!root.syncing) root.save()
    onShapeCornersChanged: if (!root.syncing) root.save()
    onScreenCornersChanged: if (!root.syncing) root.save()

    Timer {
        interval: 30000
        repeat: true
        running: root.autoStyle
        onTriggered: root.applyAutoStyle()
    }

    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"style\":\"material\",\"profile\":\"caparazon\",\"paletteSource\":\"accent\"}' > \"$2\"",
            "bash",
            root.configDir,
            root.configPath
        ]
        onExited: file.reload()
    }

    Process {
        id: writer
    }

    FileView {
        id: file
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property string style: "material"
            property bool auto: false
            property string profile: "caparazon"
            property string paletteSource: "accent"
            property string shapeBar: "auto"
            property string shapeDock: "auto"
            property string shapeCorners: "auto"
            property bool screenCorners: true
        }
    }

    Connections {
        target: file
        function onLoaded() {
            // Se aplica en cada recarga, no sólo la primera vez: así los
            // cambios externos (CLI caparazon, edición de style.json) se ven en
            // caliente sin reiniciar y los guardados propios no generan bucles
            // porque asignan los mismos valores.
            root.syncing = true;
            root.style = root.styles.indexOf(adapter.style) === -1
                ? "material"
                : adapter.style;
            root.autoStyle = adapter.auto === true;
            root.profile = StyleProfiles.isValidId(adapter.profile)
                ? StyleProfiles.normalizeId(adapter.profile)
                : "caparazon";
            root.paletteSource = root.paletteSources.indexOf(adapter.paletteSource) === -1
                ? "accent"
                : adapter.paletteSource;
            root.shapeBar = root.shapeBarOptions.indexOf(adapter.shapeBar) === -1
                ? "auto" : adapter.shapeBar;
            const adapterDock = adapter.shapeDock === "island"
                ? "floating" : adapter.shapeDock;
            root.shapeDock = root.shapeDockOptions.indexOf(adapterDock) === -1
                ? "auto" : adapterDock;
            root.shapeCorners = root.shapeCornerOptions.indexOf(adapter.shapeCorners) === -1
                ? "auto" : adapter.shapeCorners;
            root.screenCorners = adapter.screenCorners !== false;
            root.syncing = false;
            root.loaded = true;
            if (root.autoStyle)
                root.applyAutoStyle();
        }
    }
}

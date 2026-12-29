pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

/*
  Estilo de color activo de la shell: material, oled, perla, ghost,
  mamba negra, liquid glass o cómic.

  Se guarda en ~/.config/caparazon/style.json como
  {"style":"oled","auto":false} y se escribe de forma atómica (a un .tmp y
  renombrando). MatugenPalette lee la paleta que corresponde al estilo.

  Con "auto" activo el estilo lo elige la hora: mañana Perla, tarde Material
  y noche OLED. El reloj revisa cada medio minuto y reaplica al cruzar una
  franja; al apagarlo se queda el estilo que estuviera puesto.
*/
Item {
    id: root
    visible: false

    readonly property var styles: [
        "material", "oled", "perla", "ghost", "mamba-negra",
        "liquid-glass", "comic", "vidrio-mamba", "tinta-mamba",
        "cristal-anime", "mamba-anime", "neon", "pixel", "pixel-mamba",
        "acuarela", "acuarela-mamba", "crt", "tela", "tela-mamba",
        "nebula", "nebula-mamba", "nevada", "nevada-mamba"
    ]
    // Estilos normales, sin shader: los unicos que admite el Modo Marea.
    readonly property var normalStyles: [
        "material", "oled", "perla", "ghost", "mamba-negra"
    ]

    function isNormalStyle(value) {
        return root.normalStyles.indexOf(value) !== -1;
    }

    // Equivalente normal de un estilo con shader para entrar a Marea:
    // las variantes Mamba caen en Mamba Negra y el resto en Material.
    function normalEquivalent(value) {
        if (root.isNormalStyle(value))
            return value;
        if (value.indexOf("mamba") !== -1 || value === "neon")
            return "mamba-negra";
        return "material";
    }

    readonly property string configDir: Quickshell.env("HOME") + "/.config/caparazon"
    readonly property string configPath: configDir + "/style.json"

    readonly property string paletteCacheDir: {
        const xdg = Quickshell.env("XDG_CACHE_HOME")
        const base = (xdg && xdg.length > 0) ? xdg : Quickshell.env("HOME") + "/.cache"
        return base + "/caparazon"
    }

    property string style: "material"
    property bool autoStyle: false
    property bool loaded: false

    readonly property string paletteFile: {
        if (root.style === "oled")
            return "colors-oled.json";
        if (root.style === "perla")
            return "colors-perla.json";
        if (root.style === "ghost")
            return "colors-ghost.json";
        if (root.style === "mamba-negra")
            return "colors-mamba-negra.json";
        if (root.style === "liquid-glass")
            return "colors-liquid-glass.json";
        if (root.style === "comic")
            return "colors-comic.json";
        if (root.style === "vidrio-mamba")
            return "colors-vidrio-mamba.json";
        if (root.style === "tinta-mamba")
            return "colors-tinta-mamba.json";
        if (root.style === "cristal-anime")
            return "colors-cristal-anime.json";
        if (root.style === "mamba-anime")
            return "colors-mamba-anime.json";
        if (root.style === "neon")
            return "colors-neon.json";
        if (root.style === "pixel")
            return "colors-pixel.json";
        if (root.style === "pixel-mamba")
            return "colors-pixel-mamba.json";
        if (root.style === "acuarela")
            return "colors-acuarela.json";
        if (root.style === "acuarela-mamba")
            return "colors-acuarela-mamba.json";
        if (root.style === "crt")
            return "colors-crt.json";
        if (root.style === "tela")
            return "colors-tela.json";
        if (root.style === "tela-mamba")
            return "colors-tela-mamba.json";
        if (root.style === "nebula")
            return "colors-nebula.json";
        if (root.style === "nebula-mamba")
            return "colors-nebula-mamba.json";
        if (root.style === "nevada")
            return "colors-nevada.json";
        if (root.style === "nevada-mamba")
            return "colors-nevada-mamba.json";
        return "colors.json";
    }

    function palettePathFor(name) {
        if (name === "oled")
            return root.paletteCacheDir + "/colors-oled.json";
        if (name === "perla")
            return root.paletteCacheDir + "/colors-perla.json";
        if (name === "ghost")
            return root.paletteCacheDir + "/colors-ghost.json";
        if (name === "mamba-negra")
            return root.paletteCacheDir + "/colors-mamba-negra.json";
        if (name === "liquid-glass")
            return root.paletteCacheDir + "/colors-liquid-glass.json";
        if (name === "comic")
            return root.paletteCacheDir + "/colors-comic.json";
        if (name === "vidrio-mamba")
            return root.paletteCacheDir + "/colors-vidrio-mamba.json";
        if (name === "tinta-mamba")
            return root.paletteCacheDir + "/colors-tinta-mamba.json";
        if (name === "cristal-anime")
            return root.paletteCacheDir + "/colors-cristal-anime.json";
        if (name === "mamba-anime")
            return root.paletteCacheDir + "/colors-mamba-anime.json";
        if (name === "neon")
            return root.paletteCacheDir + "/colors-neon.json";
        if (name === "pixel")
            return root.paletteCacheDir + "/colors-pixel.json";
        if (name === "pixel-mamba")
            return root.paletteCacheDir + "/colors-pixel-mamba.json";
        if (name === "acuarela")
            return root.paletteCacheDir + "/colors-acuarela.json";
        if (name === "acuarela-mamba")
            return root.paletteCacheDir + "/colors-acuarela-mamba.json";
        if (name === "crt")
            return root.paletteCacheDir + "/colors-crt.json";
        if (name === "tela")
            return root.paletteCacheDir + "/colors-tela.json";
        if (name === "tela-mamba")
            return root.paletteCacheDir + "/colors-tela-mamba.json";
        if (name === "nebula")
            return root.paletteCacheDir + "/colors-nebula.json";
        if (name === "nebula-mamba")
            return root.paletteCacheDir + "/colors-nebula-mamba.json";
        if (name === "nevada")
            return root.paletteCacheDir + "/colors-nevada.json";
        if (name === "nevada-mamba")
            return root.paletteCacheDir + "/colors-nevada-mamba.json";
        return root.paletteCacheDir + "/colors.json";
    }

    function setStyle(value) {
        if (root.styles.indexOf(value) === -1)
            return;
        if (root.style === value)
            return;

        root.style = value;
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
                + (root.autoStyle ? "true" : "false") + "}",
            root.configPath
        ];
        writer.running = true;
    }

    onStyleChanged: save()
    onAutoStyleChanged: save()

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
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"style\":\"material\"}' > \"$2\"",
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
        }
    }

    Connections {
        target: file
        function onLoaded() {
            if (root.loaded)
                return;

            root.style = root.styles.indexOf(adapter.style) === -1
                ? "material"
                : adapter.style;
            root.autoStyle = adapter.auto === true;
            root.loaded = true;
            if (root.autoStyle)
                root.applyAutoStyle();
        }
    }
}

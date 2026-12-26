import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"

/*
  Diseño — visualizadores de fondo del escritorio.

  Reúne en una categoría propia lo que antes vivía en la tarjeta Música de
  Configs de Caparazón Shell: el visualizador de fondo (silencio, escamas,
  mareas, oleaje, núcleo, segmentos, LED, aurora, brasas o destellos) y el
  interruptor para
  limitarlo al monitor principal o mostrarlo también en los monitores
  secundarios. El visualizador del modo compacto (vinilo o cassette) sigue
  en Configs de Caparazón Shell.

  La instancia de preferencias vive en shell.qml y se comparte con Música y
  las ventanas de fondo. Sigue el lenguaje del resto de categorías: rail
  global, tablero de tarjetas ConfigCard y tokens del tema; el tablero cabe
  en el alto visible y el Flickable sólo aparece si la ventana es muy baja.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Preferencia compartida con MusicPanel, Configs y las ventanas de
    // fondo (la instancia vive en shell.qml).
    property var musicSettings: null

    // Visualizador que se está editando: "1" o "2". El selector del
    // encabezado alterna y todas las tarjetas de la categoría editan el
    // elegido; cada uno tiene estilo, posición y apariencia propios.
    property string configuring: "1"

    readonly property bool editingSecond: root.configuring === "2"

    readonly property var slotRows: [
        { key: "1", label: "1" },
        { key: "2", label: "2" }
    ]

    readonly property string currentDesktopVisualizerMode: {
        const s = root.musicSettings;
        if (!s)
            return "off";
        return root.editingSecond
            ? s.desktopVisualizer2Mode
            : s.desktopVisualizerMode;
    }

    readonly property bool showOnSecondary: {
        const s = root.musicSettings;
        if (!s)
            return true;
        return root.editingSecond
            ? s.desktopVisualizer2Secondary
            : s.desktopVisualizerSecondary;
    }

    // Estado de cada slot, para la vista previa de monitores con los dos.
    readonly property bool firstActive:
        root.musicSettings ? root.musicSettings.desktopVisualizer : false
    readonly property bool secondActive:
        root.musicSettings ? root.musicSettings.desktopVisualizer2 : false
    readonly property bool firstOnSecondary: root.musicSettings
        ? root.musicSettings.desktopVisualizerSecondary : false
    readonly property bool secondOnSecondary: root.musicSettings
        ? root.musicSettings.desktopVisualizer2Secondary : false

    function slotStyle(slot) {
        const s = root.musicSettings;
        if (!s)
            return "off";
        return slot === 2 ? s.desktopVisualizer2Style : s.desktopVisualizerStyle;
    }

    readonly property int screenCount: ShellLayout.screens.length

    readonly property var desktopVisualizerRows: [
        {
            key: "off",
            label: "Silencio",
            icon: "off",
            note: "Apaga el visualizador."
        },
        {
            key: "bars",
            label: "Escamas",
            icon: "bars",
            note: "Escamas que crecen desde el borde inferior."
        },
        {
            key: "waves",
            label: "Mareas",
            icon: "waves",
            note: "Marea suave que rellena el borde inferior."
        },
        {
            key: "swell",
            label: "Oleaje",
            icon: "swell",
            note: "Ola opaca con degradado, como la Marea del modo superior."
        },
        {
            key: "solid",
            label: "Núcleo",
            icon: "solid",
            note: "Barras redondeadas y opacas, como el modo compacto."
        },
        {
            key: "segments",
            label: "Segmentos",
            icon: "segments",
            note: "Barras sólidas partidas en bloques, como un Núcleo troceado."
        },
        {
            key: "led",
            label: "LED",
            icon: "led",
            note: "Ecualizador de segmentos retro, como un Hi-Fi de los 80."
        },
        {
            key: "aurora",
            label: "Aurora",
            icon: "aurora",
            note: "Cintas de luz que ondean al ritmo de la música."
        },
        {
            key: "embers",
            label: "Brasas",
            icon: "embers",
            note: "Brasas que ascienden, más densas cuanto más suena."
        },
        {
            key: "sparkles",
            label: "Destellos",
            icon: "sparkles",
            note: "Un campo de estrellas que titila al ritmo."
        },
        {
            key: "rain",
            label: "Lluvia digital",
            icon: "rain",
            note: "Glifos que caen por columnas al ritmo de la música."
        },
        {
            key: "scope",
            label: "Osciloscopio",
            icon: "scope",
            note: "Trazo de onda verde sobre una retícula de osciloscopio."
        },
        {
            key: "lava",
            label: "Lava",
            icon: "lava",
            note: "Burbujas de lava que hierven con los graves."
        },
        {
            key: "retrowave",
            label: "Retrowave",
            icon: "retrowave",
            note: "Sol, montañas y rejilla synthwave en perspectiva."
        }
    ]

    // Efectos del visualizador de Modo Marea (la ola de la barra), con
    // nombres del mismo estilo evocador que los visualizadores: Ola,
    // Bajamar, Cresta, Cresta con halo, Marea bicolor, Pulso de golpe y
    // Rompeolas (barra recta sólida + Oleaje en el espacio restante).
    readonly property var mareaEffectRows: [
        { key: "ola", label: "Ola" },
        { key: "bajamar", label: "Bajamar" },
        { key: "orilla", label: "Cresta" },
        { key: "halo", label: "Cresta con halo" },
        { key: "bicolor", label: "Marea bicolor" },
        { key: "pulso", label: "Pulso de golpe" },
        { key: "rompeolas", label: "Rompeolas" }
    ]

    function labelFor(rows, key) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].key === key)
                return rows[i].label;
        }
        return "";
    }


    function iconFor(rows, key) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].key === key)
                return rows[i].icon || "";
        }
        return "";
    }

    readonly property string desktopSubtitle:
        root.configuring + " · "
        + root.labelFor(root.desktopVisualizerRows,
            root.currentDesktopVisualizerMode)
        + (root.showOnSecondary
            ? " · todos los monitores"
            : " · sólo el principal")

    readonly property string currentPosition: {
        const s = root.musicSettings;
        if (!s)
            return "bottom";
        return root.editingSecond
            ? s.desktopVisualizer2Position
            : s.desktopVisualizerPosition;
    }
    readonly property string geometrySubtitle:
        root.labelFor(root.positionRows, root.currentPosition)

    readonly property var positionRows: [
        { key: "bottom", label: "Abajo" },
        { key: "top", label: "Arriba" },
        { key: "left", label: "Izquierda" },
        { key: "right", label: "Derecha" }
    ]

    // Paleta de atajos para el color propio y utilidades de tono.
    readonly property var customColorPresets: [
        "#ff7a5c", "#ffd166", "#7bd88f", "#62d7ff",
        "#8b7cff", "#ff6bd6", "#ffffff"
    ]

    function colorHue(value) {
        const hex = String(value || "").replace("#", "");
        if (hex.length !== 6)
            return 0;
        const r = parseInt(hex.substr(0, 2), 16) / 255;
        const g = parseInt(hex.substr(2, 2), 16) / 255;
        const b = parseInt(hex.substr(4, 2), 16) / 255;
        const max = Math.max(r, g, b);
        const min = Math.min(r, g, b);
        if (max === min)
            return 0;
        let h = 0;
        if (max === r)
            h = ((g - b) / (max - min)) % 6;
        else if (max === g)
            h = (b - r) / (max - min) + 2;
        else
            h = (r - g) / (max - min) + 4;
        h /= 6;
        if (h < 0)
            h += 1;
        return Math.round(h * 360) % 360;
    }

    function hslToHex(hue, sat, light) {
        const h = (((Number(hue) % 360) + 360) % 360) / 60;
        const c = (1 - Math.abs(2 * light - 1)) * sat;
        const x = c * (1 - Math.abs(h % 2 - 1));
        let r = 0;
        let g = 0;
        let b = 0;
        if (h < 1) {
            r = c; g = x;
        } else if (h < 2) {
            r = x; g = c;
        } else if (h < 3) {
            g = c; b = x;
        } else if (h < 4) {
            g = x; b = c;
        } else if (h < 5) {
            r = x; b = c;
        } else {
            r = c; b = x;
        }
        const m = light - c / 2;
        const channel = (v) => Math.round(
            Math.max(0, Math.min(1, v + m)) * 255).toString(16).padStart(2, "0");
        return "#" + channel(r) + channel(g) + channel(b);
    }

    // Controles de apariencia del estilo activo. El valor visible es un
    // porcentaje; la transparencia se invierte al guardar (0 % = opaco,
    // 90 % = casi invisible). Las mejoras comunes (sensibilidad, ataque,
    // caída y color propio) se añaden a todos los estilos.
    readonly property var styleAdjustments: {
        const s = root.musicSettings;
        if (!s)
            return [];
        const style = root.currentDesktopVisualizerMode;
        const two = root.editingSecond;
        const get = (suffix) => two
            ? s["desktopVisualizer2" + suffix]
            : s["desktopVisualizer" + suffix];
        const slider = (key, label, value, from, to, opts) => {
            const o = opts || {};
            return {
                kind: "slider",
                key: key,
                label: label,
                from: from,
                to: to,
                invert: o.invert === true,
                step: o.step || 1,
                scale: o.scale === undefined ? 100 : o.scale,
                suffix: o.suffix === undefined ? "%" : o.suffix,
                value: Math.round(value)
            };
        };
        const transparency = (opacity, key) => slider(
            key, "Transparencia", (1 - opacity) * 100, 0, 90, {invert: true});
        const count = (key, label, value, from, to) => slider(
            key, label, value, from === undefined ? 8 : from,
            to === undefined ? 128 : to, {scale: 1, suffix: ""});
        const height = slider("height", "Altura", get("Height") * 100, 5, 40);
        const common = () => [
            slider("gain", "Sensibilidad", get("Gain") * 100, 50, 200),
            slider("attack", "Ataque", get("Attack") * 100, 5, 100),
            slider("release", "Caída", get("Release") * 100, 5, 100)
        ];
        const useCustom = get("UseCustomColor") === true;
        const customColor = get("CustomColor") || "#ff7a5c";
        const colorRows = () => [{
            kind: "toggle",
            key: "useCustomColor",
            label: "Color propio",
            note: "Usar un color propio en vez del tema.",
            value: useCustom
        }].concat(useCustom ? [
            { kind: "swatches", key: "customColor", label: "Color",
                value: customColor },
            { kind: "hue", key: "customHue", label: "Tono",
                from: 0, to: 359, step: 1, suffix: "°",
                value: root.colorHue(customColor) }
        ] : []);

        if (style === "bars") {
            return [
                height,
                count("barsCount", "Cantidad", get("BarsCount")),
                slider("barsThickness", "Grosor",
                    get("BarsThickness") * 100, 20, 100),
                slider("barsRounding", "Redondeo",
                    get("BarsRounding") * 100, 0, 100),
                transparency(get("BarsOpacity"), "barsOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "waves") {
            return [
                height,
                slider("wavesThickness", "Grosor",
                    get("WavesThickness") * 100, 30, 100),
                transparency(get("WavesOpacity"), "wavesOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "swell") {
            return [
                height,
                slider("swellThickness", "Grosor",
                    get("SwellThickness") * 100, 25, 100),
                transparency(get("SwellOpacity"), "swellOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "solid") {
            return [
                height,
                count("solidCount", "Cantidad", get("SolidCount")),
                slider("solidThickness", "Grosor",
                    get("SolidThickness") * 100, 20, 100),
                slider("solidRounding", "Redondeo",
                    get("SolidRounding") * 100, 0, 100),
                transparency(get("SolidOpacity"), "solidOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "segments") {
            return [
                height,
                count("segmentsCount", "Cantidad", get("SegmentsCount")),
                count("segmentsRows", "Filas", get("SegmentsRows"), 4, 12),
                slider("segmentsThickness", "Grosor",
                    get("SegmentsThickness") * 100, 20, 100),
                slider("segmentsRounding", "Redondeo",
                    get("SegmentsRounding") * 100, 0, 100),
                transparency(get("SegmentsOpacity"), "segmentsOpacity"),
                { kind: "toggle", key: "segmentsPeaks", label: "Picos",
                    note: "Marca el pico de cada columna.",
                    value: get("SegmentsPeaks") === true },
                { kind: "toggle", key: "segmentsMirror", label: "Espejo",
                    note: "Refleja el espectro desde el centro.",
                    value: get("SegmentsMirror") === true }
            ].concat(common(), colorRows());
        }
        if (style === "led") {
            return [
                height,
                count("ledCount", "Cantidad", get("LedCount")),
                count("ledRows", "Filas", get("LedRows"), 4, 12),
                slider("ledThickness", "Grosor",
                    get("LedThickness") * 100, 20, 100),
                slider("ledRounding", "Redondeo",
                    get("LedRounding") * 100, 0, 100),
                transparency(get("LedOpacity"), "ledOpacity"),
                { kind: "toggle", key: "ledPeaks", label: "Picos",
                    note: "Marca el pico de cada columna.",
                    value: get("LedPeaks") !== false },
                { kind: "toggle", key: "ledMirror", label: "Espejo",
                    note: "Refleja el espectro desde el centro.",
                    value: get("LedMirror") === true }
            ].concat(common(), colorRows());
        }
        if (style === "aurora") {
            return [
                height,
                slider("auroraThickness", "Grosor",
                    get("AuroraThickness") * 100, 50, 150),
                count("auroraRibbons", "Cintas",
                    get("AuroraRibbons"), 1, 6),
                slider("auroraSpeed", "Velocidad",
                    get("AuroraSpeed") * 100, 50, 200),
                transparency(get("AuroraOpacity"), "auroraOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "embers") {
            return [
                height,
                transparency(get("EmbersOpacity"), "embersOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "sparkles") {
            return [
                height,
                transparency(get("SparklesOpacity"), "sparklesOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "rain") {
            return [
                height,
                slider("rainDensity", "Densidad",
                    get("RainDensity") * 100, 15, 100),
                slider("rainSpeed", "Velocidad",
                    get("RainSpeed") * 100, 25, 200),
                transparency(get("RainOpacity"), "rainOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "scope") {
            return [
                height,
                slider("scopeThickness", "Grosor",
                    get("ScopeThickness") * 100, 10, 100),
                transparency(get("ScopeOpacity"), "scopeOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "lava") {
            return [
                height,
                slider("lavaScale", "Tamaño",
                    get("LavaScale") * 100, 50, 150),
                slider("lavaSpeed", "Velocidad",
                    get("LavaSpeed") * 100, 25, 200),
                transparency(get("LavaOpacity"), "lavaOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "retrowave") {
            return [
                height,
                slider("retrowaveSpeed", "Velocidad",
                    get("RetrowaveSpeed") * 100, 25, 200),
                transparency(get("RetrowaveOpacity"), "retrowaveOpacity")
            ].concat(common(), colorRows());
        }
        return [];
    }

    function applyAdjustment(row, value) {
        const s = root.musicSettings;
        if (!s || !row)
            return;
        const two = root.editingSecond;
        const setAppearance = (key, val) => {
            if (two)
                s.setDesktopVisualizer2Appearance(key, val);
            else
                s.setDesktopVisualizerAppearance(key, val);
        };
        if (row.kind === "toggle") {
            setAppearance(row.key, value === true);
            return;
        }
        if (row.kind === "swatches") {
            setAppearance(row.key, String(value));
            return;
        }
        if (row.kind === "hue") {
            setAppearance("customColor", root.hslToHex(value, 0.75, 0.62));
            return;
        }
        if (row.key === "height") {
            if (two)
                s.setDesktopVisualizer2Height(value / 100);
            else
                s.setDesktopVisualizerHeight(value / 100);
            return;
        }
        if (row.key === "barsCount" || row.key === "solidCount"
                || row.key === "ledCount" || row.key === "segmentsCount") {
            if (two)
                s.setDesktopVisualizer2BarCount(row.key, value);
            else
                s.setDesktopVisualizerBarCount(row.key, value);
            return;
        }
        const scale = row.scale === undefined ? 100 : row.scale;
        const normalized = row.invert ? 1 - value / 100 : value / scale;
        setAppearance(row.key, normalized);
    }

    readonly property string screensSubtitle:
        root.screenCount <= 1
            ? "Un monitor detectado"
            : root.screenCount + " monitores detectados"

    readonly property bool visualizerActive:
        root.currentDesktopVisualizerMode !== "off"
    readonly property bool secondaryActive:
        root.visualizerActive && root.showOnSecondary


    // Selector 1 / 2 que va en el encabezado de la tarjeta del
    // visualizador: elige cuál de los dos se edita en toda la categoría.
    Component {
        id: slotSegmented

        SegmentedChoice {
            options: root.slotRows
            value: root.configuring
            onPicked: (key) => root.configuring = key
        }
    }

    readonly property real columnGap: 10
    readonly property real rowGap: 8
    readonly property real leftColumnWidth: Math.max(250,
        Math.round((width - columnGap) * 0.62))
    readonly property real rightColumnWidth: Math.max(180,
        width - columnGap - leftColumnWidth)

    // El alto del tablero lo manda el submenú; si la ventana es muy baja se
    // conserva un mínimo legible y el Flickable de la categoría aparece.
    readonly property real boardHeight: Math.max(512, root.height)

    Column {
        id: body

        width: root.width
        spacing: 0

        Row {
            id: board

            width: parent.width
            height: root.boardHeight
            spacing: root.columnGap

            ConfigCard {
                id: desktopCard

                width: root.leftColumnWidth
                height: root.boardHeight
                title: "Visualizador de fondo"
                subtitle: root.desktopSubtitle
                iconKind: root.iconFor(root.desktopVisualizerRows,
                    root.currentDesktopVisualizerMode)
                headerAction: slotSegmented
                headerActionWidth: 96

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: root.desktopVisualizerRows

                        delegate: Rectangle {
                            id: styleOption

                            required property var modelData

                            readonly property bool current:
                                root.currentDesktopVisualizerMode
                                    === styleOption.modelData.key

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 72
                            radius: 14
                            color: styleOption.current
                                ? Theme.m3Primary
                                : Theme.chipHover

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 5

                                ConfigIcon {
                                    anchors.horizontalCenter:
                                        parent.horizontalCenter
                                    width: 26
                                    height: 26
                                    kind: styleOption.modelData.icon
                                    color: styleOption.current
                                        ? Theme.m3OnPrimary
                                        : Theme.text
                                }

                                Text {
                                    anchors.horizontalCenter:
                                        parent.horizontalCenter
                                    text: styleOption.modelData.label
                                    color: styleOption.current
                                        ? Theme.m3OnPrimary
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 11
                                    font.weight: styleOption.current
                                        ? Font.DemiBold
                                        : Font.Normal
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.musicSettings)
                                        return;
                                    if (root.editingSecond)
                                        root.musicSettings.setDesktopVisualizer2Mode(
                                            styleOption.modelData.key);
                                    else
                                        root.musicSettings.setDesktopVisualizerMode(
                                            styleOption.modelData.key);
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 72
                        text: "Efecto Marea"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    // Siete efectos: un desplegable compacto cabe donde
                    // el segmentado se quedaba sin ancho para las etiquetas.
                    DropdownChoice {
                        Layout.fillWidth: true
                        compact: true
                        opensUpward: true
                        visibleRows: root.mareaEffectRows.length
                        options: root.mareaEffectRows
                        value: ShellLayout.mareaEffect
                        onPicked: (key) => ShellLayout.setMareaEffect(key)
                    }
                }
            }

            // Columna derecha: pantallas, colocación y ajustes del estilo
            // activo, como las columnas de tarjetas de Configs.
            Column {
                id: rightColumn

                width: root.rightColumnWidth
                height: root.boardHeight
                spacing: 8

                ConfigCard {
                    id: screensCard

                    width: parent.width
                    height: 178
                    contentSpacing: 6
                    title: "Pantallas"
                    subtitle: root.screensSubtitle
                    iconKind: "monitor"

                    SettingSwitch {
                        Layout.fillWidth: true
                        compact: true
                        label: "Monitores secundarios"
                        note: root.showOnSecondary
                            ? "También en las demás pantallas."
                            : "Sólo en el monitor principal."
                        value: root.showOnSecondary
                        onToggled: {
                            if (!root.musicSettings)
                                return;
                            if (root.editingSecond)
                                root.musicSettings.setDesktopVisualizer2Secondary(
                                    !root.showOnSecondary);
                            else
                                root.musicSettings.setDesktopVisualizerSecondary(
                                    !root.showOnSecondary);
                        }
                    }

                    // Vista previa de los monitores: el principal siempre
                    // que el visualizador esté encendido y el secundario
                    // según el interruptor.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 64
                        radius: 14
                        color: Theme.chipHover

                        Row {
                            anchors.centerIn: parent
                            spacing: 8

                            Column {
                                spacing: 5

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 82
                                    height: 50
                                    radius: 7
                                    color: root.firstActive || root.secondActive
                                        ? Theme.m3Primary
                                        : Theme.chip

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.durFast }
                                    }

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5

                                        ConfigIcon {
                                            width: 22
                                            height: 22
                                            kind: root.iconFor(
                                                root.desktopVisualizerRows,
                                                root.slotStyle(1))
                                            color: root.firstActive
                                                ? Theme.m3OnPrimary
                                                : Theme.textDim
                                        }

                                        ConfigIcon {
                                            width: 22
                                            height: 22
                                            kind: root.iconFor(
                                                root.desktopVisualizerRows,
                                                root.slotStyle(2))
                                            color: root.secondActive
                                                ? Theme.m3OnPrimary
                                                : Theme.textDim
                                        }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Principal"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 9
                                }
                            }

                            Column {
                                visible: root.screenCount > 1
                                spacing: 5

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 68
                                    height: 42
                                    radius: 6
                                    readonly property bool lit:
                                        (root.firstActive && root.firstOnSecondary)
                                        || (root.secondActive
                                            && root.secondOnSecondary)
                                    color: lit ? Theme.m3Primary : Theme.chip

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.durFast }
                                    }

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        ConfigIcon {
                                            width: 20
                                            height: 20
                                            kind: root.iconFor(
                                                root.desktopVisualizerRows,
                                                root.slotStyle(1))
                                            color: root.firstActive
                                                && root.firstOnSecondary
                                                ? Theme.m3OnPrimary
                                                : Theme.textDim
                                        }

                                        ConfigIcon {
                                            width: 20
                                            height: 20
                                            kind: root.iconFor(
                                                root.desktopVisualizerRows,
                                                root.slotStyle(2))
                                            color: root.secondActive
                                                && root.secondOnSecondary
                                                ? Theme.m3OnPrimary
                                                : Theme.textDim
                                        }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Secundario"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 9
                                }
                            }
                        }
                    }
                }

                ConfigCard {
                    id: geometryCard

                    width: parent.width
                    height: 104
                    contentSpacing: 6
                    title: "Posición"
                    subtitle: root.configuring + " · " + root.geometrySubtitle
                    iconKind: "layout"

                    // Sin rótulo interior: el título ya dice "Posición" y el
                    // subtítulo enseña la del visualizador elegido.
                    SegmentedChoice {
                        Layout.fillWidth: true
                        compact: true
                        height: 26
                        options: root.positionRows
                        value: root.currentPosition
                        onPicked: (key) => {
                            if (!root.musicSettings)
                                return;
                            if (root.editingSecond)
                                root.musicSettings.setDesktopVisualizer2Position(key);
                            else
                                root.musicSettings.setDesktopVisualizerPosition(key);
                        }
                    }
                }

                ConfigCard {
                    id: styleCard

                    visible: root.visualizerActive
                    width: parent.width
                    height: Math.max(0, root.boardHeight
                        - screensCard.height - geometryCard.height
                        - 2 * rightColumn.spacing)
                    contentSpacing: 3
                    title: "Ajustes"
                    subtitle: root.labelFor(root.desktopVisualizerRows,
                        root.currentDesktopVisualizerMode)
                    iconKind: root.iconFor(root.desktopVisualizerRows,
                        root.currentDesktopVisualizerMode)

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: adjustmentsColumn.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: contentHeight > height
                        flickableDirection: Flickable.VerticalFlick

                        Column {
                            id: adjustmentsColumn
                            width: parent.width
                            spacing: 2

                            Repeater {
                                model: root.styleAdjustments

                                delegate: Item {
                                    id: adjustmentRow

                                    required property var modelData

                                    readonly property bool isToggle:
                                        modelData.kind === "toggle"
                                    readonly property bool isSwatches:
                                        modelData.kind === "swatches"
                                    readonly property bool isHue:
                                        modelData.kind === "hue"

                                    width: adjustmentsColumn.width
                                    implicitHeight: isToggle ? 30
                                        : isSwatches ? 28
                                        : isHue ? 23 : 23

                                    SettingSlider {
                                        anchors.fill: parent
                                        visible: !adjustmentRow.isToggle
                                            && !adjustmentRow.isSwatches
                                        compact: true
                                        label: adjustmentRow.modelData.label
                                        from: adjustmentRow.modelData.from !== undefined
                                            ? adjustmentRow.modelData.from : 0
                                        to: adjustmentRow.modelData.to !== undefined
                                            ? adjustmentRow.modelData.to : 100
                                        step: adjustmentRow.modelData.step !== undefined
                                            ? adjustmentRow.modelData.step : 1
                                        suffix: adjustmentRow.modelData.suffix !== undefined
                                            ? adjustmentRow.modelData.suffix : "%"
                                        value: adjustmentRow.modelData.value !== undefined
                                            ? adjustmentRow.modelData.value : 0
                                        onCommitted: (value) =>
                                            root.applyAdjustment(
                                                adjustmentRow.modelData, value)
                                    }

                                    SettingSwitch {
                                        anchors.fill: parent
                                        visible: adjustmentRow.isToggle
                                        compact: true
                                        label: adjustmentRow.modelData.label
                                        note: adjustmentRow.modelData.note || ""
                                        value: adjustmentRow.modelData.value === true
                                        onToggled: root.applyAdjustment(
                                            adjustmentRow.modelData,
                                            !(adjustmentRow.modelData.value === true))
                                    }

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: adjustmentRow.isSwatches
                                        spacing: 5

                                        Text {
                                            width: 40
                                            text: adjustmentRow.modelData.label
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Repeater {
                                            model: root.customColorPresets

                                            delegate: Rectangle {
                                                required property var modelData

                                                readonly property bool selected:
                                                    String(adjustmentRow.modelData.value)
                                                        .toLowerCase()
                                                    === String(modelData).toLowerCase()
                                                width: 18
                                                height: 18
                                                radius: 9
                                                color: modelData
                                                border.width: selected ? 2 : 0
                                                border.color: Theme.text

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.applyAdjustment(
                                                        adjustmentRow.modelData,
                                                        modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

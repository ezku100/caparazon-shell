import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Diseño — visualizadores de fondo del escritorio.

  Reúne en una categoría propia lo que antes vivía en la tarjeta Música de
  Configs de Caparazón Shell: la forma del visualizador de fondo (silencio,
  escamas, mareas, oleaje, núcleo, segmentos, sus versiones de cristal,
  LED, aurora, brasas, destellos, lluvia digital, osciloscopio, lava o
  retrowave), su posición y apariencia, y el interruptor para limitarlo al
  monitor principal o mostrarlo también en los monitores secundarios. El
  visualizador del modo compacto (vinilo o cassette) sigue en Configs de
  Caparazón Shell.

  La instancia de preferencias vive en shell.qml y se comparte con Música y
  las ventanas de fondo. Sigue el lenguaje del resto de categorías: rail
  global, tablero de tarjetas ConfigCard y tokens del tema; los 17 estilos
  caben completos en la tarjeta izquierda y el Flickable de la categoría
  sólo aparece si la ventana es muy baja.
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

    readonly property bool mirrorFirst: {
        const s = root.musicSettings;
        return s ? s.desktopVisualizer2UseFirst === true : false;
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
            key: "glassSwell",
            label: "Oleaje Cristal",
            icon: "glassSwell",
            note: "Oleaje tallado en vidrio translúcido con bisel y filo perla."
        },
        {
            key: "glassSolid",
            label: "Núcleo Cristal",
            icon: "glassSolid",
            note: "Núcleo de cristal con bisel, cáustica interior y grano."
        },
        {
            key: "glassSegments",
            label: "Segmentos Cristal",
            icon: "glassSegments",
            note: "Segmentos en bloques de vidrio con picos y espejo."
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
        { key: "rompeolas", label: "Rompeolas" },
        { key: "nieve", label: "Nieve" }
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

    readonly property var positionRows: [
        { key: "bottom", label: "Abajo" },
        { key: "top", label: "Arriba" },
        { key: "left", label: "Izquierda" },
        { key: "right", label: "Derecha" }
    ]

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
            // Selector de color propio: botón de fila completa que abre
            // el ShellColorPicker dentro del panel (el mismo del filo de
            // la shell), así sigue el tema y la forma activa. Ya no hay
            // selector nativo ni atajos sueltos de tono.
            { kind: "picker", key: "customColor", label: "Color",
                value: customColor }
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
        if (style === "glassSwell") {
            return [
                height,
                slider("glassSwellThickness", "Grosor",
                    get("GlassSwellThickness") * 100, 25, 100),
                transparency(get("GlassSwellOpacity"), "glassSwellOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "glassSolid") {
            return [
                height,
                count("glassSolidCount", "Cantidad", get("GlassSolidCount")),
                slider("glassSolidThickness", "Grosor",
                    get("GlassSolidThickness") * 100, 20, 100),
                slider("glassSolidRounding", "Redondeo",
                    get("GlassSolidRounding") * 100, 0, 100),
                transparency(get("GlassSolidOpacity"), "glassSolidOpacity")
            ].concat(common(), colorRows());
        }
        if (style === "glassSegments") {
            return [
                height,
                count("glassSegmentsCount", "Cantidad", get("GlassSegmentsCount")),
                count("glassSegmentsRows", "Filas", get("GlassSegmentsRows"), 4, 12),
                slider("glassSegmentsThickness", "Grosor",
                    get("GlassSegmentsThickness") * 100, 20, 100),
                slider("glassSegmentsRounding", "Redondeo",
                    get("GlassSegmentsRounding") * 100, 0, 100),
                transparency(get("GlassSegmentsOpacity"), "glassSegmentsOpacity"),
                { kind: "toggle", key: "glassSegmentsPeaks", label: "Picos",
                    note: "Marca el pico de cada columna.",
                    value: get("GlassSegmentsPeaks") === true },
                { kind: "toggle", key: "glassSegmentsMirror", label: "Espejo",
                    note: "Refleja el espectro desde el centro.",
                    value: get("GlassSegmentsMirror") === true }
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
        if (row.kind === "picker") {
            // El selector de color solo escribe el color propio del
            // visualizador que se esté editando.
            setAppearance("customColor", String(value));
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
                || row.key === "ledCount" || row.key === "segmentsCount"
                || row.key === "glassSolidCount"
                || row.key === "glassSegmentsCount") {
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

    // Alto del tablero: el submenú marca el espacio visible; un mínimo
    // legible deja que el Flickable exterior aparezca sólo en ventanas muy
    // bajas. La tarjeta de estilos ocupa toda la columna izquierda para que
    // los 17 visualizadores entren completos.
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

                // Cuatro columnas: 4+4+4+2 entran de sobra en el alto de la
                // columna izquierda sin recortar la última fila.
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 4
                    columnSpacing: 6
                    rowSpacing: 6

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
                            Layout.minimumHeight: 58
                            radius: ShellLayout.retroRadius(14)
                            color: styleOption.current
                                ? Theme.m3Primary
                                : Theme.chipHover

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 4

                                ConfigIcon {
                                    anchors.horizontalCenter:
                                        parent.horizontalCenter
                                    width: 24
                                    height: 24
                                    kind: styleOption.modelData.icon
                                    color: styleOption.current
                                        ? Theme.m3OnPrimary
                                        : Theme.text
                                }

                                Text {
                                    anchors.horizontalCenter:
                                        parent.horizontalCenter
                                    width: parent.parent.width - 8
                                    horizontalAlignment: Text.AlignHCenter
                                    text: styleOption.modelData.label
                                    color: styleOption.current
                                        ? Theme.m3OnPrimary
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: styleOption.current
                                        ? Font.DemiBold
                                        : Font.Normal
                                    elide: Text.ElideRight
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

            // Columna derecha: pantallas (sólo el interruptor, sin vista
            // previa que gastaba alto) y ajustes del visualizador elegido,
            // con la posición integrada arriba.
            Column {
                id: rightColumn

                width: root.rightColumnWidth
                height: root.boardHeight
                spacing: root.rowGap

                ConfigCard {
                    id: screensCard

                    width: parent.width
                    height: 106
                    contentSpacing: 0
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
                }

                ConfigCard {
                    id: styleCard

                    width: parent.width
                    height: Math.max(0, root.boardHeight
                        - screensCard.height - root.rowGap)
                    contentSpacing: 4
                    title: "Ajustes"
                    subtitle: root.labelFor(root.desktopVisualizerRows,
                        root.currentDesktopVisualizerMode)
                    iconKind: root.iconFor(root.desktopVisualizerRows,
                        root.currentDesktopVisualizerMode)

                    // Opción sólo para el visualizador 2: hereda en vivo
                    // estilo, pantallas, altura y apariencia del primero;
                    // la posición sigue siendo independiente.
                    SettingSwitch {
                        Layout.fillWidth: true
                        compact: true
                        visible: root.editingSecond
                        label: "Usar ajustes del visualizador 1"
                        note: root.mirrorFirst
                            ? "Mismo estilo; sólo cambia la posición."
                            : "Comparte estilo y ajustes del 1."
                        value: root.mirrorFirst
                        onToggled: {
                            if (!root.musicSettings)
                                return;
                            root.musicSettings.setDesktopVisualizer2UseFirst(
                                !root.mirrorFirst);
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.preferredWidth: 52
                            text: "Posición"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        SegmentedChoice {
                            Layout.fillWidth: true
                            compact: true
                            height: 24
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

                    Flickable {
                        visible: root.visualizerActive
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
                                    readonly property bool isPicker:
                                        modelData.kind === "picker"

                                    width: adjustmentsColumn.width
                                    implicitHeight:
                                        (isToggle || isPicker) ? 30 : 23

                                    SettingSlider {
                                        anchors.fill: parent
                                        visible: !adjustmentRow.isToggle
                                            && !adjustmentRow.isPicker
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

                                    // Selector de color propio: fila
                                    // completa clicable que abre el
                                    // ShellColorPicker dentro del panel.
                                    Rectangle {
                                        id: pickerButton

                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 28
                                        visible: adjustmentRow.isPicker
                                        radius: ShellLayout.retroRadius(10)
                                        color: pickerMouse.containsMouse
                                            ? Theme.chipHover : Theme.chip

                                        Behavior on color {
                                            ColorAnimation { duration: Theme.durFast }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 6

                                            Text {
                                                Layout.preferredWidth: 40
                                                text: adjustmentRow.modelData.label
                                                color: Theme.text
                                                font.family: Theme.fontUI
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                Layout.preferredWidth: 30
                                                Layout.preferredHeight: 14
                                                radius: ShellLayout.retroRadius(3)
                                                color: String(adjustmentRow.modelData.value)
                                                border.width: 1
                                                border.color: Theme.m3OutlineVariant
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: String(adjustmentRow.modelData.value)
                                                    .toUpperCase()
                                                color: Theme.textDim
                                                font.family: Theme.fontUI
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: "Elegir…"
                                                color: Theme.m3Primary
                                                font.family: Theme.fontUI
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        MouseArea {
                                            id: pickerMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: visualizerColorPicker.open(
                                                String(adjustmentRow.modelData.value))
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

    // Selector libre del color propio del visualizador: vive dentro del
    // panel para no abrir una ventana nativa detrás de la shell. Al aceptar
    // escribe customColor del visualizador que se esté editando
    // (applyAdjustment resuelve principal o secundario).
    Item {
        id: pickerHost

        x: root.contentX
        y: root.contentY
        width: root.width
        height: root.height
        z: 1000

        ShellColorPicker {
            id: visualizerColorPicker

            anchors.fill: parent
            title: "Color del visualizador"
            onAccepted: (hex) => root.applyAdjustment(
                { kind: "picker", key: "customColor" }, hex)
        }
    }
}

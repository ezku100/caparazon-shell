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

    readonly property string currentDesktopVisualizerMode: musicSettings
        ? musicSettings.desktopVisualizerMode
        : "off"

    readonly property bool showOnSecondary: musicSettings
        ? musicSettings.desktopVisualizerSecondary
        : true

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
        root.labelFor(root.desktopVisualizerRows,
            root.currentDesktopVisualizerMode)
        + (root.showOnSecondary
            ? " · todos los monitores"
            : " · sólo el principal")

    readonly property string currentPosition: root.musicSettings
        ? root.musicSettings.desktopVisualizerPosition
        : "bottom"
    readonly property string geometrySubtitle:
        root.labelFor(root.positionRows, root.currentPosition)

    readonly property var positionRows: [
        { key: "bottom", label: "Abajo" },
        { key: "top", label: "Arriba" },
        { key: "left", label: "Izquierda" },
        { key: "right", label: "Derecha" }
    ]

    // Controles de apariencia del estilo activo. El valor visible es un
    // porcentaje; la transparencia se invierte al guardar (0 % = opaco,
    // 90 % = casi invisible).
    readonly property var styleAdjustments: {
        const s = root.musicSettings;
        if (!s)
            return [];
        const style = root.currentDesktopVisualizerMode;
        const transparency = (opacity, key) => ({
            key: key,
            label: "Transparencia",
            from: 0,
            to: 90,
            invert: true,
            step: 1,
            suffix: " %",
            value: Math.round((1 - opacity) * 100)
        });
        const percent = (key, label, value, from, to) => ({
            key: key,
            label: label,
            from: from,
            to: to,
            invert: false,
            step: 1,
            suffix: " %",
            value: Math.round(value * 100)
        });
        const count = (key, value) => ({
            key: key,
            label: "Cantidad",
            from: 8,
            to: 128,
            invert: false,
            step: 1,
            suffix: "",
            value: Math.round(value)
        });
        const height = percent("height", "Altura",
            s.desktopVisualizerHeight, 5, 40);

        if (style === "bars") {
            return [
                height,
                count("barsCount", s.desktopVisualizerBarsCount),
                percent("barsThickness", "Grosor",
                    s.desktopVisualizerBarsThickness, 20, 100),
                percent("barsRounding", "Redondeo",
                    s.desktopVisualizerBarsRounding, 0, 100),
                transparency(s.desktopVisualizerBarsOpacity, "barsOpacity")
            ];
        }
        if (style === "waves") {
            return [
                height,
                percent("wavesThickness", "Grosor",
                    s.desktopVisualizerWavesThickness, 30, 100),
                transparency(s.desktopVisualizerWavesOpacity, "wavesOpacity")
            ];
        }
        if (style === "swell") {
            return [
                height,
                percent("swellThickness", "Grosor",
                    s.desktopVisualizerSwellThickness, 25, 100),
                transparency(s.desktopVisualizerSwellOpacity, "swellOpacity")
            ];
        }
        if (style === "solid") {
            return [
                height,
                count("solidCount", s.desktopVisualizerSolidCount),
                percent("solidThickness", "Grosor",
                    s.desktopVisualizerSolidThickness, 20, 100),
                percent("solidRounding", "Redondeo",
                    s.desktopVisualizerSolidRounding, 0, 100),
                transparency(s.desktopVisualizerSolidOpacity, "solidOpacity")
            ];
        }
        if (style === "segments") {
            return [
                height,
                count("segmentsCount", s.desktopVisualizerSegmentsCount),
                percent("segmentsThickness", "Grosor",
                    s.desktopVisualizerSegmentsThickness, 20, 100),
                percent("segmentsRounding", "Redondeo",
                    s.desktopVisualizerSegmentsRounding, 0, 100),
                transparency(s.desktopVisualizerSegmentsOpacity,
                    "segmentsOpacity")
            ];
        }
        if (style === "led") {
            return [
                height,
                count("ledCount", s.desktopVisualizerLedCount),
                percent("ledThickness", "Grosor",
                    s.desktopVisualizerLedThickness, 20, 100),
                percent("ledRounding", "Redondeo",
                    s.desktopVisualizerLedRounding, 0, 100),
                transparency(s.desktopVisualizerLedOpacity, "ledOpacity")
            ];
        }
        if (style === "aurora")
            return [height, transparency(
                s.desktopVisualizerAuroraOpacity, "auroraOpacity")];
        if (style === "embers")
            return [height, transparency(
                s.desktopVisualizerEmbersOpacity, "embersOpacity")];
        if (style === "sparkles")
            return [height, transparency(
                s.desktopVisualizerSparklesOpacity, "sparklesOpacity")];
        return [];
    }

    function applyAdjustment(row, value) {
        const s = root.musicSettings;
        if (!s || !row)
            return;
        if (row.key === "height") {
            s.setDesktopVisualizerHeight(value / 100);
            return;
        }
        if (row.key === "barsCount" || row.key === "solidCount"
                || row.key === "ledCount" || row.key === "segmentsCount") {
            s.setDesktopVisualizerBarCount(row.key, value);
            return;
        }
        const normalized = row.invert ? 1 - value / 100 : value / 100;
        s.setDesktopVisualizerAppearance(row.key, normalized);
    }


    readonly property string screensSubtitle:
        root.screenCount <= 1
            ? "Un monitor detectado"
            : root.screenCount + " monitores detectados"

    readonly property bool visualizerActive:
        root.currentDesktopVisualizerMode !== "off"
    readonly property bool secondaryActive:
        root.visualizerActive && root.showOnSecondary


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
                                    if (root.musicSettings)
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
                            if (root.musicSettings)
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
                                    color: root.visualizerActive
                                        ? Theme.m3Primary
                                        : Theme.chip

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.durFast }
                                    }

                                    ConfigIcon {
                                        anchors.centerIn: parent
                                        width: 26
                                        height: 26
                                        kind: root.iconFor(
                                            root.desktopVisualizerRows,
                                            root.currentDesktopVisualizerMode)
                                        color: root.visualizerActive
                                            ? Theme.m3OnPrimary
                                            : Theme.textDim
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
                                    color: root.secondaryActive
                                        ? Theme.m3Primary
                                        : Theme.chip

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.durFast }
                                    }

                                    ConfigIcon {
                                        anchors.centerIn: parent
                                        width: 24
                                        height: 24
                                        kind: root.iconFor(
                                            root.desktopVisualizerRows,
                                            root.currentDesktopVisualizerMode)
                                        color: root.secondaryActive
                                            ? Theme.m3OnPrimary
                                            : Theme.textDim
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
                    subtitle: root.geometrySubtitle
                    iconKind: "layout"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.preferredWidth: 58
                            text: "Posición"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        SegmentedChoice {
                            Layout.fillWidth: true
                            compact: true
                            height: 26
                            options: root.positionRows
                            value: root.currentPosition
                            onPicked: (key) => {
                                if (root.musicSettings)
                                    root.musicSettings.setDesktopVisualizerPosition(key);
                            }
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

                    Item { Layout.fillHeight: true }

                    Repeater {
                        model: root.styleAdjustments

                        delegate: SettingSlider {
                            required property var modelData

                            Layout.fillWidth: true
                            compact: true
                            label: modelData.label
                            from: modelData.from
                            to: modelData.to
                            step: modelData.step
                            suffix: modelData.suffix
                            value: modelData.value
                            onCommitted: (value) => root.applyAdjustment(
                                modelData, value)
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}

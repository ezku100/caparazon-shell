import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"

/*
  Configs de Caparazón Shell — tablero de apariencia, disposición y escala.

  La propuesta exterior era una ventana independiente con su propia barra
  lateral. En Caparazón ya existe un rail global para las categorías del
  menú secundario, así que aquí se adapta la parte útil: un tablero de
  tarjetas, una vista previa de la barra y el dock, controles compactos y
  previews reales de las paletas.

  Se conservan todas las funciones del panel anterior:

  - las cinco paletas se generan con accent-theme y el acento de KDE;
    Material usa los roles oscuros tal cual, OLED parte de ellos y sube la
    saturación, Perla usa los roles claros, Ghost parte de Perla con
    superficies blancas puras pero con los acentos de OLED, y Mamba Negra
    parte de OLED sin el boost de saturación. El panel sólo cambia ThemeStyle; MatugenPalette lee la
    paleta elegida y el resto de la interfaz se repinta sola.

  - el modo del dock (dinámico o anclado) vive en la clave "dockPinned" de
    dock.json, el mismo archivo que lee el dock; se parchea con python3 para
    no reescribir la lista de apps ancladas que también vive ahí.

  - el modo día/noche delega en ThemeStyle: activo, el estilo lo elige la
    hora (mañana Perla, tarde Material, noche OLED); manual, se queda el
    elegido a mano. Tocar un estilo mientras está activo lo devuelve a
    manual.

  - la escala sigue usando los mismos pasos discretos. El deslizador nuevo
    cae siempre en uno de ellos y, al elegir, reinicia la shell.

  - la actualización se revisa sola cada hora, pero la tarjeta "Shell"
    permite comprobarla al momento; cuando hay commits pendientes aparece
    el botón para aplicarla.

  Si una paleta no está instalada, su tarjeta queda desactivada con un aviso
  y la paleta activa vuelve a Material para no quedarse sin colores.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Preferencia compartida con MusicPanel y el visualizador de fondo (la
    // instancia vive en shell.qml). Sólo se usa aquí para el visualizador
    // del modo compacto; las formas del fondo viven en la categoría Diseño.
    property var musicSettings: null

    readonly property string currentVisualizer: musicSettings
        ? musicSettings.visualizer
        : "vinyl"

    readonly property var visualizerRows: [
        {
            key: "vinyl",
            label: "Vinilo"
        },
        {
            key: "retro",
            label: "Cassette"
        }
    ]

    readonly property var styleRows: [
        {
            key: "material",
            label: "Material",
            note: "Material 3, sigue al acento de KDE."
        },
        {
            key: "oled",
            label: "OLED",
            note: "Negro puro con acentos más vivos."
        },
        {
            key: "perla",
            label: "Perla",
            note: "Blanco perla con acentos en tono claro."
        },
        {
            key: "ghost",
            label: "Ghost",
            note: "Base blanca pura con los acentos vivos de OLED."
        },
        {
            key: "mamba-negra",
            label: "Mamba Negra",
            note: "Negro OLED con el acento saturado de Perla."
        }
    ]

    readonly property var availablePalettes: {
        const list = [];
        if (materialFile.loaded)
            list.push("material");
        if (oledFile.loaded)
            list.push("oled");
        if (perlaFile.loaded)
            list.push("perla");
        if (ghostFile.loaded)
            list.push("ghost");
        if (mambaNegraFile.loaded)
            list.push("mamba-negra");
        return list;
    }

    // Un FileView sin archivo nunca emite loaded: sin el rastro de fallos,
    // una paleta ausente y una que aún carga serían indistinguibles.
    property bool materialFailed: false
    property bool oledFailed: false
    property bool perlaFailed: false
    property bool ghostFailed: false
    property bool mambaNegraFailed: false

    readonly property bool palettesSettled:
        (materialFile.loaded || root.materialFailed)
            && (oledFile.loaded || root.oledFailed)
            && (perlaFile.loaded || root.perlaFailed)
            && (ghostFile.loaded || root.ghostFailed)
            && (mambaNegraFile.loaded || root.mambaNegraFailed)

    // La tarjeta de cada estilo enseña las muestras de su propia paleta. Se
    // resuelve con una función para que el Repeater no se reconstruya cada
    // vez que cambia el acento.
    function previewFor(key) {
        if (key === "oled")
            return oledAdapter;
        if (key === "perla")
            return perlaAdapter;
        if (key === "ghost")
            return ghostAdapter;
        if (key === "mamba-negra")
            return mambaNegraAdapter;
        return materialAdapter;
    }

    // El regreso a Material sólo puede decidirse cuando las cinco paletas
    // están resueltas: durante la carga una paleta ausente se ve igual que
    // una pendiente y pisaría el estilo guardado al abrir el panel.
    function reconcileActiveStyle() {
        if (ThemeStyle.autoStyle)
            return;
        if (!root.palettesSettled)
            return;
        if (root.availablePalettes.length === 0)
            return;
        if (root.availablePalettes.indexOf(ThemeStyle.style) === -1)
            ThemeStyle.setStyle("material");
    }

    onAvailablePalettesChanged: root.reconcileActiveStyle()
    onPalettesSettledChanged: root.reconcileActiveStyle()

    readonly property var modeRows: [
        {
            key: "auto",
            label: "Automático",
            note: "06–12 Perla · 12–19 Material · 19–06 OLED."
        },
        {
            key: "manual",
            label: "Manual",
            note: "Eliges el estilo de arriba y se queda."
        }
    ]

    readonly property var barPositionRows: [
        {
            key: "top",
            label: "Arriba",
            note: "Nace del borde superior; la curva cóncava queda arriba."
        },
        {
            key: "bottom",
            label: "Abajo",
            note: "Espejada: nace del borde inferior, con la sombra hacia arriba."
        },
        {
            key: "left",
            label: "Izquierda",
            note: "Vertical: todo el alto del monitor y el mismo grosor que la horizontal."
        },
        {
            key: "right",
            label: "Derecha",
            note: "Vertical espejada: nace del borde derecho."
        }
    ]

    readonly property var dockPositionRows: [
        {
            key: "top",
            label: "Arriba",
            note: "Espejado: se oculta hacia arriba y el borde caliente es el superior.",
            // En Modo Marea el borde superior es de la barra.
            disabled: ShellLayout.mareaActive
        },
        {
            key: "bottom",
            label: "Abajo",
            note: "Se oculta y sube al acercar el ratón al borde inferior."
        },
        {
            key: "left",
            label: "Izquierda",
            note: "Columna vertical: se oculta hacia la izquierda."
        },
        {
            key: "right",
            label: "Derecha",
            note: "Columna vertical: se oculta hacia la derecha."
        }
    ]

    readonly property var dockModeRows: [
        {
            key: "dynamic",
            label: "Dinámico",
            note: "Se oculta y sube al acercar el ratón al borde."
        },
        {
            key: "anchored",
            label: "Anclado",
            note: "Siempre visible y reserva su franja en pantalla."
        }
    ]

    readonly property var barModeRows: [
        {
            key: "dynamic",
            label: "Dinámica",
            note: "Se oculta y sale al acercar el ratón al borde.",
            // En Modo Marea la barra va siempre anclada arriba.
            disabled: ShellLayout.mareaActive
        },
        {
            key: "anchored",
            label: "Anclada",
            note: "Siempre visible y reserva su franja en pantalla."
        }
    ]

    readonly property bool dockAnchored: dockConfig.dockPinned === true

    readonly property var scaleRows: [
        {
            key: "0.5",
            label: "50 %",
            note: "Todo a la mitad: cabe mucho más en pantallas pequeñas."
        },
        {
            key: "0.75",
            label: "75 %",
            note: "Algo más compacto que el tamaño de diseño."
        },
        {
            key: "0.8",
            label: "80 %",
            note: "Más compacta sin perder demasiada legibilidad."
        },
        {
            key: "0.9",
            label: "90 %",
            note: "Ligeramente más pequeña que el tamaño de diseño."
        },
        {
            key: "1",
            label: "100 %",
            note: "Tamaño de diseño de la shell."
        },
        {
            key: "1.25",
            label: "125 %",
            note: "Algo más grande, para pantallas de mucha resolución."
        },
        {
            key: "1.5",
            label: "150 %",
            note: "Todo a 1.5x: más cómodo en pantallas muy densas."
        }
    ]

    readonly property string scaleValue: {
        const held = scaleFile.text().trim().replace(/^QT_SCALE_FACTOR=/, "");
        for (let i = 0; i < root.scaleRows.length; i++) {
            if (root.scaleRows[i].key === held)
                return held;
        }
        return "1";
    }

    // La escala es una variable de entorno del servicio, no un ajuste de QML:
    // el drop-in de systemd lee este fichero al arrancar. Se escribe atómico
    // para no dejar texto a medias si la shell se reinicia en ese momento.
    // El drop-in se reescribe aquí también porque quien actualice con un
    // simple git pull no habrá pasado por install.sh.
    readonly property string scalePatch: [
        "import os, sys",
        "path = sys.argv[1]",
        "wanted = sys.argv[2]",
        "dropin = sys.argv[3]",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    handle.write('QT_SCALE_FACTOR=' + wanted + '\\n')",
        "os.replace(tmp, path)",
        "os.makedirs(os.path.dirname(dropin), exist_ok=True)",
        "with open(dropin, 'w', encoding='utf-8') as handle:",
        "    handle.write('[Service]\\nEnvironmentFile=-%h/.config/caparazon/scale.env\\n')"
    ].join("\n")

    // Parche mínimo de dock.json: python3 toca sólo "dockPinned" y conserva
    // la lista de apps ancladas que administra el dock. Escritura atómica
    // (a .tmp y renombrando) para que el watcher del dock nunca lea a medias.
    readonly property string dockModePatch: [
        "import json, os, sys",
        "path = sys.argv[1]",
        "wanted = sys.argv[2] == '1'",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "data = {}",
        "try:",
        "    with open(path, encoding='utf-8') as handle:",
        "        loaded = json.load(handle)",
        "    if isinstance(loaded, dict):",
        "        data = loaded",
        "except (OSError, ValueError):",
        "    data = {}",
        "data['dockPinned'] = wanted",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    json.dump(data, handle)",
        "os.replace(tmp, path)"
    ].join("\n")

    function noteFor(rows, key) {
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].key === key)
                return rows[i].note;
        }
        return "";
    }

    function labelFor(rows, key) {
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].key === key)
                return rows[i].label;
        }
        return "";
    }

    function setDockAnchored(anchored) {
        if (root.dockAnchored === anchored)
            return;
        dockModeWriter.command = [
            "python3", "-c", root.dockModePatch,
            ThemeStyle.configDir + "/dock.json",
            anchored ? "1" : "0"
        ];
        dockModeWriter.running = true;
    }

    function setScale(key) {
        if (root.scaleValue === key)
            return;
        scaleWriter.command = [
            "python3", "-c", root.scalePatch,
            ThemeStyle.configDir + "/scale.env",
            key,
            ThemeStyle.configDir + "/../systemd/user/"
                + "caparazon-shell.service.d/scale.conf"
        ];
        scaleWriter.running = true;
    }

    // El interruptor de sonidos vive en sound.json: se parchea con python3
    // igual que dock.json, por si el archivo gana claves más adelante.
    readonly property string soundPrefsPatch: [
        "import json, os, sys",
        "path = sys.argv[1]",
        "wanted = sys.argv[2] == '1'",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "data = {}",
        "try:",
        "    with open(path, encoding='utf-8') as handle:",
        "        loaded = json.load(handle)",
        "    if isinstance(loaded, dict):",
        "        data = loaded",
        "except (OSError, ValueError):",
        "    data = {}",
        "data['enabled'] = wanted",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    json.dump(data, handle)",
        "os.replace(tmp, path)"
    ].join("\n")

    readonly property bool soundsEnabled: soundPrefsPanel.enabled

    // El tema de sonido lo aplica Plasma en kdeglobals ([Sounds] Theme);
    // la nota del interruptor lo enseña y watchChanges lo mantiene al día.
    readonly property string soundTheme: root.parseSoundTheme(kdeGlobalsFile.text())

    function setSoundsEnabled(enabled) {
        if (root.soundsEnabled === enabled)
            return;
        soundPrefsWriter.command = [
            "python3", "-c", root.soundPrefsPatch,
            ThemeStyle.configDir + "/sound.json",
            enabled ? "1" : "0"
        ];
        soundPrefsWriter.running = true;
    }

    function parseSoundTheme(text) {
        const lines = String(text).split("\n");
        let inSounds = false;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line === "[Sounds]") {
                inSounds = true;
                continue;
            }
            if (line.startsWith("["))
                inSounds = false;
            if (inSounds && line.startsWith("Theme="))
                return line.slice(6).trim() || "ocean";
        }
        return "ocean";
    }

    function updateStatusText() {
        if (!UpdateStatus.loaded || UpdateStatus.repo === "")
            return "Actualizaciones no disponibles.";
        if (UpdateStatus.state === "checking")
            return "Buscando actualizaciones…";
        if (UpdateStatus.state === "updating")
            return "Actualizando y reiniciando la shell…";
        if (UpdateStatus.dirty)
            return "Tienes cambios locales: actualiza a mano.";
        if (UpdateStatus.state === "available")
            return UpdateStatus.pendingText;
        if (UpdateStatus.state === "offline")
            return "Sin conexión; se reintentará sola.";
        if (UpdateStatus.state === "error")
            return "No se pudo actualizar; mira update.log.";
        if (UpdateStatus.state === "uptodate")
            return "Estás al día.";
        return "Se revisa sola cada hora.";
    }

    readonly property real columnGap: 12
    readonly property real dashboardGap: 8
    readonly property real rightColumnWidth: Math.max(210,
        Math.min(270, (root.width - root.columnGap) * 0.38))
    readonly property real leftColumnWidth: Math.max(260,
        root.width - root.columnGap - root.rightColumnWidth)
    readonly property real rightColumnX: root.leftColumnWidth + root.columnGap

    // Las alturas se derivan del espacio visible del submenú. Así el tablero
    // completo entra en la tarjeta y no necesita un scroll vertical propio.
    readonly property real appearanceHeight: Math.max(188, root.height * 0.42)
    // Con poco alto lógico (1080p a 150 %) manda el mínimo de esta tarjeta, la
    // que más filas tiene, y entonces el panel sí se desplaza.
    readonly property real layoutHeight: Math.max(290,
        root.height - root.appearanceHeight - root.dashboardGap)
    readonly property real scaleHeight: Math.max(138, root.height * 0.33)
    // Música cede un poco de alto y Shell pide más: acoge el interruptor de
    // sonidos de eventos.
    readonly property real musicHeight: Math.max(134, root.height * 0.32)
    readonly property real shellHeight: Math.max(148,
        root.height - root.scaleHeight - root.musicHeight - 2 * root.dashboardGap)

    // Qué elemento se está configurando en la tarjeta Barra y dock: "bar" o
    // "dock". El selector del encabezado alterna entre ambos.
    property string configuring: "bar"

    // Selector Auto / Manual que va en el encabezado de la tarjeta Apariencia.
    Component {
        id: modeSegmented

        SegmentedChoice {
            options: root.modeRows
            value: ThemeStyle.autoStyle ? "auto" : "manual"
            onPicked: (key) => ThemeStyle.setAutoStyle(key === "auto")
        }
    }

    // Selector Barra / Dock que va en el encabezado de la tarjeta homónima.
    Component {
        id: targetSegmented

        SegmentedChoice {
            options: [
                { key: "bar", label: "Barra" },
                { key: "dock", label: "Dock" }
            ]
            value: root.configuring
            onPicked: (key) => root.configuring = key
        }
    }

    Column {
        id: body

        width: root.width
        height: root.height
        spacing: 0

        Item {
            id: dashboard

            width: root.width
            height: Math.max(root.height,
                root.appearanceHeight + root.dashboardGap + root.layoutHeight)

            // La escala se declara primero en el código para conservar el
            // orden de lectura del panel: primero los ajustes que cambian la
            // medida y después la apariencia.
            ConfigCard {
                id: scaleCard

                x: root.rightColumnX
                y: 0
                width: root.rightColumnWidth
                height: root.scaleHeight
                title: "Escala"
                subtitle: root.labelFor(root.scaleRows, root.scaleValue)
                iconKind: "scale"

                // Botones discretos en lugar de deslizador: la shell sólo
                // admite pasos conocidos. La cuadrícula reparte el ancho de
                // la tarjeta, así los chips nunca se salen de ella.
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.scaleRows

                        delegate: Rectangle {
                            id: scaleChip

                            required property var modelData

                            readonly property bool current:
                                root.scaleValue === scaleChip.modelData.key

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 12
                            color: scaleChip.current
                                ? Theme.m3Primary
                                : Theme.chipHover

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: scaleChip.modelData.label
                                color: scaleChip.current
                                    ? Theme.m3OnPrimary
                                    : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: scaleChip.current
                                    ? Font.DemiBold
                                    : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setScale(scaleChip.modelData.key)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "Se aplica al reiniciar la shell."
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
            }

            ConfigCard {
                id: appearanceCard

                x: 0
                y: 0
                width: root.leftColumnWidth
                height: root.appearanceHeight
                title: "Apariencia"
                subtitle: root.labelFor(root.styleRows, ThemeStyle.style)
                    + " · " + (ThemeStyle.autoStyle ? "Automático" : "Manual")
                iconKind: "palette"
                headerAction: modeSegmented

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 5
                    columnSpacing: 6

                    Repeater {
                        model: root.styleRows

                        delegate: Rectangle {
                            id: row

                            required property var modelData

                            readonly property bool current:
                                ThemeStyle.style === row.modelData.key
                            readonly property bool available:
                                root.availablePalettes.indexOf(row.modelData.key) !== -1

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 14
                            color: Theme.chip
                            border.width: row.current ? 2 : 1
                            border.color: row.current
                                ? Theme.m3Primary
                                : Theme.m3OutlineVariant
                            opacity: row.available ? 1 : 0.5

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 7

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 10
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop {
                                            position: 0.0
                                            color: root.previewFor(row.modelData.key)
                                                .surfaceContainer
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: root.previewFor(row.modelData.key)
                                                .surfaceContainerHigh
                                        }
                                    }

                                    Rectangle {
                                        anchors {
                                            top: parent.top
                                            left: parent.left
                                            margins: 7
                                        }
                                        width: parent.width * 0.6
                                        height: 7
                                        radius: 3.5
                                        color: root.previewFor(row.modelData.key)
                                            .surfaceContainerHigh
                                    }

                                    Rectangle {
                                        anchors {
                                            bottom: parent.bottom
                                            left: parent.left
                                            margins: 7
                                        }
                                        width: parent.width * 0.34
                                        height: 8
                                        radius: 4
                                        color: root.previewFor(row.modelData.key)
                                            .primary
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: row.modelData.label
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: row.current ? Font.DemiBold : Font.Normal
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    wrapMode: Text.WordWrap
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: row.available
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ThemeStyle.setAutoStyle(false);
                                    ThemeStyle.setStyle(row.modelData.key);
                                }
                            }
                        }
                    }
                }
            }

            ConfigCard {
                id: musicCard

                x: root.rightColumnX
                y: root.scaleHeight + root.dashboardGap
                width: root.rightColumnWidth
                height: root.musicHeight
                title: "Música"
                iconKind: "music"

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    // Vinilo / Cassette: una sola fila con los dos botones,
                    // sin etiqueta extra. El visualizador de fondo y el
                    // estilo del Modo Marea viven en Diseño.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 26
                        spacing: 6

                        Repeater {
                            model: root.visualizerRows

                            delegate: Rectangle {
                                id: musicOption

                                required property var modelData

                                readonly property bool current:
                                    root.currentVisualizer === musicOption.modelData.key

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                // chipHover como los extras de niri configs: la
                                // tarjeta ya es chip, un chip igual no se ve.
                                color: musicOption.current
                                    ? Theme.m3Primary
                                    : Theme.chipHover

                                Behavior on color {
                                    ColorAnimation { duration: Theme.durFast }
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    ConfigIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 13
                                        height: 13
                                        kind: musicOption.modelData.key === "retro"
                                            ? "cassette"
                                            : "vinyl"
                                        color: musicOption.current
                                            ? Theme.m3OnPrimary
                                            : Theme.text
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: musicOption.modelData.label
                                        color: musicOption.current
                                            ? Theme.m3OnPrimary
                                            : Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: musicOption.current
                                            ? Font.DemiBold
                                            : Font.Normal
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.musicSettings)
                                            root.musicSettings.setVisualizer(musicOption.modelData.key);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ConfigCard {
                id: layoutCard

                x: 0
                y: root.appearanceHeight + root.dashboardGap
                width: root.leftColumnWidth
                height: root.layoutHeight
                title: "Barra y dock"
                subtitle: root.configuring === "bar"
                    ? "Barra: "
                        + root.labelFor(root.barPositionRows, ShellLayout.barPosition).toLowerCase()
                        + ", " + (ShellLayout.barAnchored ? "anclada" : "dinámica")
                    : "Dock: "
                        + root.labelFor(root.dockPositionRows, ShellLayout.dockPosition).toLowerCase()
                        + ", " + (root.dockAnchored ? "anclado" : "dinámico")
                iconKind: "layout"
                headerAction: targetSegmented

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    ColumnLayout {
                        Layout.preferredWidth: 170
                        Layout.maximumWidth: 170
                        Layout.fillHeight: true
                        spacing: 6

                        // Vista previa del escritorio: la barra y el dock en su
                        // borde; la del elemento elegido se resalta.
                        Rectangle {
                            id: desktopPreview

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 14
                            color: Theme.m3SurfaceContainer
                            clip: true

                            Rectangle {
                                id: previewSurface

                                anchors.fill: parent
                                anchors.margins: 5
                                radius: 10
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0.0
                                        color: Theme.m3SurfaceContainerHigh
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: Theme.m3SurfaceContainerHighest
                                    }
                                }

                                Rectangle {
                                    id: previewBar

                                    readonly property bool horizontal:
                                        ShellLayout.barPosition === "top"
                                        || ShellLayout.barPosition === "bottom"

                                    width: previewBar.horizontal
                                        ? previewSurface.width - 18
                                        : 12
                                    height: previewBar.horizontal
                                        ? 12
                                        : previewSurface.height - 18
                                    x: ShellLayout.barPosition === "left"
                                        ? 7
                                        : ShellLayout.barPosition === "right"
                                            ? previewSurface.width - width - 7
                                            : (previewSurface.width - width) / 2
                                    y: ShellLayout.barPosition === "top"
                                        ? 7
                                        : ShellLayout.barPosition === "bottom"
                                            ? previewSurface.height - height - 7
                                            : (previewSurface.height - height) / 2
                                    radius: 4
                                    color: Theme.m3Primary
                                    opacity: root.configuring === "bar" ? 1 : 0.45

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.durFast }
                                    }
                                }

                                Rectangle {
                                    id: previewDock

                                    readonly property bool horizontal:
                                        ShellLayout.dockPosition === "top"
                                        || ShellLayout.dockPosition === "bottom"

                                    width: previewDock.horizontal ? 52 : 10
                                    height: previewDock.horizontal ? 10 : 52
                                    x: ShellLayout.dockPosition === "left"
                                        ? 7
                                        : ShellLayout.dockPosition === "right"
                                            ? previewSurface.width - width - 7
                                            : (previewSurface.width - width) / 2
                                    y: ShellLayout.dockPosition === "top"
                                        ? 7
                                        : ShellLayout.dockPosition === "bottom"
                                            ? previewSurface.height - height - 7
                                            : (previewSurface.height - height) / 2
                                    radius: 5
                                    color: Theme.m3OnSurface
                                    opacity: root.configuring === "dock" ? 1 : 0.45

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.durFast }
                                    }
                                }
                            }
                        }

                        // Vale para las dos pestañas: el menú se abre desde
                        // la barra y desde el dock.
                        CompactToggle {
                            Layout.fillWidth: true
                            label: "Categorías sin clic"
                            description: "En el menú de aplicaciones, basta con pasar el ratón"
                            value: ShellLayout.appMenuHover
                            onToggled: ShellLayout.setAppMenuHover(!ShellLayout.appMenuHover)
                        }
                    }

                    // Controles del elemento elegido en el encabezado:
                    // etiquetas arriba y controles a todo el ancho para
                    // aprovechar el espacio de la tarjeta.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 6

                        Text {
                            text: "Modo"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                        }

                        SegmentedChoice {
                            Layout.fillWidth: true
                            height: 32
                            options: root.configuring === "bar"
                                ? root.barModeRows : root.dockModeRows
                            value: root.configuring === "bar"
                                ? (ShellLayout.effectiveBarAnchored ? "anchored" : "dynamic")
                                : (root.dockAnchored ? "anchored" : "dynamic")
                            onPicked: (key) => {
                                if (root.configuring === "bar")
                                    ShellLayout.setBarAnchored(key === "anchored");
                                else
                                    root.setDockAnchored(key === "anchored");
                            }
                        }

                        Text {
                            text: "Posición" + (ShellLayout.mareaActive && root.configuring === "dock"
                                ? " (arriba va la barra)" : "")
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                        }

                        PositionPicker {
                            Layout.fillWidth: true
                            options: root.configuring === "bar"
                                ? root.barPositionRows : root.dockPositionRows
                            value: root.configuring === "bar"
                                ? ShellLayout.barPosition : ShellLayout.effectiveDockPosition
                            onPicked: (key) => {
                                if (root.configuring === "bar")
                                    ShellLayout.setBarPosition(key);
                                else
                                    ShellLayout.setDockPosition(key);
                            }
                        }

                        // Aviso de las restricciones del Modo Marea mientras
                        // está activo: la barra va anclada arriba. Para el
                        // dock lo dice la etiqueta de «Posición».
                        Text {
                            visible: ShellLayout.mareaActive && root.configuring === "bar"
                            text: "En Modo Marea la barra va anclada arriba: la opción Dinámica está desactivada hasta desactivar el modo."
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            CompactToggle {
                                Layout.fillWidth: true
                                label: "Principal"
                                description: root.configuring === "bar"
                                    ? "Barra en el monitor principal"
                                    : "Dock en el monitor principal"
                                value: root.configuring === "bar"
                                    ? ShellLayout.barOnPrimary : ShellLayout.dockOnPrimary
                                available: root.configuring === "bar"
                                    ? (!ShellLayout.barOnPrimary
                                        || ShellLayout.barPrimaryCanTurnOff)
                                    : true
                                onToggled: {
                                    if (root.configuring === "bar")
                                        ShellLayout.setBarOnPrimary(!ShellLayout.barOnPrimary);
                                    else
                                        ShellLayout.setDockOnPrimary(!ShellLayout.dockOnPrimary);
                                }
                            }

                            CompactToggle {
                                Layout.fillWidth: true
                                label: "Secund."
                                description: root.configuring === "bar"
                                    ? "Barra en monitores secundarios"
                                    : "Dock en monitores secundarios"
                                value: root.configuring === "bar"
                                    ? ShellLayout.barOnSecondary : ShellLayout.dockOnSecondary
                                onToggled: {
                                    if (root.configuring === "bar")
                                        ShellLayout.setBarOnSecondary(!ShellLayout.barOnSecondary);
                                    else
                                        ShellLayout.setDockOnSecondary(!ShellLayout.dockOnSecondary);
                                }
                            }
                        }

                        // Aspecto del elemento elegido: barra de borde a
                        // borde, o dock con los colores del tema de KDE.
                        CompactToggle {
                            // El Modo Marea ya usa todo el ancho.
                            visible: root.configuring !== "bar" || !ShellLayout.mareaActive
                            Layout.fillWidth: true
                            label: root.configuring === "bar"
                                ? "Barra completa" : "Iconos originales"
                            description: root.configuring === "bar"
                                ? "Barra de borde a borde, sin forma de muesca"
                                : "Iconos del dock con los colores del tema de KDE"
                            value: root.configuring === "bar"
                                ? ShellLayout.barFull : ShellLayout.dockOriginalIcons
                            onToggled: {
                                if (root.configuring === "bar")
                                    ShellLayout.setBarFull(!ShellLayout.barFull);
                                else
                                    ShellLayout.setDockOriginalIcons(!ShellLayout.dockOriginalIcons);
                            }
                        }

                        CompactToggle {
                            visible: root.configuring === "dock"
                            Layout.fillWidth: true
                            label: "Botón de aplicaciones"
                            description: "Abre el menú de aplicaciones desde el dock"
                            value: ShellLayout.dockLauncher
                            onToggled: ShellLayout.setDockLauncher(!ShellLayout.dockLauncher)
                        }

                        // Anclada, la barra ya muestra la hora.
                        CompactToggle {
                            visible: root.configuring === "bar" && !ShellLayout.mareaActive
                            Layout.fillWidth: true
                            label: "Hora siempre visible"
                            description: "Muesca con la hora mientras la barra está oculta"
                            value: ShellLayout.barClockNotch
                            available: !ShellLayout.effectiveBarAnchored
                            onToggled: ShellLayout.setBarClockNotch(!ShellLayout.barClockNotch)
                        }
                    }
                }
            }

            ConfigCard {
                id: shellCard

                x: root.rightColumnX
                y: root.scaleHeight + root.musicHeight + 2 * root.dashboardGap
                width: root.rightColumnWidth
                height: root.shellHeight
                title: "Shell"
                subtitle: "Actualización de la shell"
                glyph: "猫"

                readonly property bool upToDate:
                    UpdateStatus.loaded && UpdateStatus.repo !== ""
                    && UpdateStatus.state === "uptodate"
                readonly property bool hasProblem:
                    UpdateStatus.dirty || UpdateStatus.state === "error"
                readonly property bool canCheck: UpdateStatus.loaded
                    && UpdateStatus.repo !== ""
                    && !UpdateStatus.dirty
                    && UpdateStatus.state !== "updating"

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Indicador de estado: al día, problema o revisando.
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: shellCard.upToDate
                            ? Theme.m3Primary
                            : shellCard.hasProblem
                                ? Theme.m3ErrorContainer
                                : Theme.chipHover

                        Behavior on color {
                            ColorAnimation { duration: Theme.durFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: shellCard.upToDate
                                ? "✓"
                                : shellCard.hasProblem
                                    ? "!"
                                    : "…"
                            color: shellCard.upToDate
                                ? Theme.m3OnPrimary
                                : shellCard.hasProblem
                                    ? Theme.m3OnErrorContainer
                                    : Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.updateStatusText()
                        color: UpdateStatus.state === "error"
                            ? Theme.m3Error
                            : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    Rectangle {
                        id: updateButton

                        Layout.preferredWidth: updateLabel.implicitWidth + 24
                        height: 32
                        radius: 11
                        color: UpdateStatus.pending && !UpdateStatus.dirty
                            ? Theme.m3Primary
                            : Theme.chipHover
                        opacity: shellCard.canCheck ? 1 : 0.6

                        Behavior on color {
                            ColorAnimation { duration: Theme.durFast }
                        }

                        Text {
                            id: updateLabel

                            anchors.centerIn: parent
                            text: UpdateStatus.pending && !UpdateStatus.dirty
                                ? "Actualizar ahora"
                                : UpdateStatus.state === "updating"
                                    ? "Actualizando…"
                                    : UpdateStatus.state === "checking"
                                        ? "Buscando…"
                                        : "Buscar"
                            color: UpdateStatus.pending && !UpdateStatus.dirty
                                ? Theme.m3OnPrimary
                                : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: shellCard.canCheck
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (UpdateStatus.pending && !UpdateStatus.dirty)
                                    UpdateStatus.startUpdate();
                                else
                                    UpdateStatus.refresh();
                            }
                        }
                    }
                }

                // Sonidos de la shell: el interruptor vive junto a la
                // tarjeta de actualización; la nota enseña el tema activo.
                SettingSwitch {
                    Layout.fillWidth: true
                    compact: true
                    label: "Sonidos de eventos"
                    note: "Tema: " + root.soundTheme
                    value: root.soundsEnabled
                    onToggled: root.setSoundsEnabled(!root.soundsEnabled)
                }
            }
        }
    }

    FileView {
        id: dockConfigFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.configDir + "/dock.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: dockConfig
            property bool dockPinned: false
        }
    }

    Process {
        id: dockModeWriter
        onExited: dockConfigFile.reload()
    }

    FileView {
        id: scaleFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.configDir + "/scale.env"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    Process {
        id: scaleWriter
        onExited: shellRestart.running = true
    }

    FileView {
        id: soundPrefsFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.configDir + "/sound.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: soundPrefsPanel
            property bool enabled: true
        }
    }

    Process {
        id: soundPrefsWriter
        onExited: soundPrefsFile.reload()
    }

    FileView {
        id: kdeGlobalsFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.config/kdeglobals"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    // El reinicio va desacoplado en su propia sesión: si muriera con la shell
    // no llegaría a relanzarla.
    Process {
        id: shellRestart
        command: [
            "setsid", "sh", "-c",
            "sleep 0.5; systemctl --user daemon-reload; systemctl --user restart caparazon-shell.service"
        ]
    }

    FileView {
        id: materialFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("material")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.materialFailed = true

        JsonAdapter {
            id: materialAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: oledFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("oled")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.oledFailed = true

        JsonAdapter {
            id: oledAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: perlaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("perla")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.perlaFailed = true

        JsonAdapter {
            id: perlaAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: ghostFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("ghost")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.ghostFailed = true

        JsonAdapter {
            id: ghostAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: mambaNegraFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("mamba-negra")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.mambaNegraFailed = true

        JsonAdapter {
            id: mambaNegraAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }
}

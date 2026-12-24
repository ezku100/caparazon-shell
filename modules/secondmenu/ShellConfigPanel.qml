import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../music"
import "../music/visualizer"
import "../music/visualizer/lib/color.js" as VizColor
import "../music/visualizer/lib/viz.js" as Viz

/*
  Configs de Caparazón Shell: apariencia (forma, estilo y paleta), barra y
  dock, batería, escala, música, actualizaciones y sonidos de eventos.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Preferencia compartida con MusicPanel y el visualizador de fondo (la
    // instancia vive en shell.qml).
    property var musicSettings: null
    // La tarjeta Barra y dock es una entrada al panel único "Barra y dock".
    signal openBarDockRequested()

    // Mensaje de error al guardar la escala (el reinicio sólo ocurre si el
    // CLI confirma la escritura).
    property string scaleError: ""

    readonly property string currentVisualizer: musicSettings
        ? musicSettings.visualizer
        : "vinyl"

    readonly property var visualizerRows: [
        {
            key: "vinyl",
            label: "Vinilo",
            note: "Disco girando con la carátula, como hasta ahora."
        },
        {
            key: "retro",
            label: "Cassette",
            note: "Cassette con carretes y cinta; se muestra en modo compacto."
        }
    ]

    // Los 16 estilos del port del visualizador de Ryoku; las claves y las
    // descripciones salen de lib/viz.js para que UI y motor no se separen.
    readonly property var desktopVisualizerRows: Viz.styles

    readonly property var vizShapeOptions: root.vizOptionRows(
        Viz.shapeValues, ["Redondeadas", "Planas"])
    readonly property var vizGrowOptions: root.vizOptionRows(
        Viz.growValues, ["Arriba", "Abajo", "Centro", "Izquierda", "Derecha"])
    readonly property var vizFpsOptions: root.vizOptionRows(
        ["30", "45", "60"], ["30", "45", "60"])
    readonly property var vizAuraShapeOptions: root.vizOptionRows(
        Viz.auraShapes, ["Flujo", "Cinta", "Células", "Filamento"])
    readonly property var vizAuraMaterialOptions: root.vizOptionRows(
        Viz.auraMaterials, ["Seda", "Aurora", "Contorno", "Líquido"])
    readonly property var vizAuraEffectOptions: root.vizOptionRows(
        Viz.auraEffects, ["Limpio", "Destello", "Eco", "Prisma", "Fulgor",
                          "Cáustica", "Resplandor"])
    readonly property var vizAuraColorModeOptions: root.vizOptionRows(
        Viz.auraColorModes, ["Flujo", "Espectro", "Pulso", "Fijo"])
    readonly property var vizAuraJoinOptions: root.vizOptionRows(
        Viz.auraJoins, ["Auto", "Separadas"])
    readonly property var vizAuraFlowOptions: root.vizOptionRows(
        Viz.auraFlows, ["Horario", "Antihorario"])
    readonly property var vizAuraProfileOptions: root.vizOptionRows(
        Viz.auraProfiles, ["Plano", "Graves", "Cálido", "Voz", "Agudos",
                           "Sonrisa"])

    // Filas del bloque Campo (aura): todas las perillas del shader, con los
    // mismos rangos que VisualizerOptions de Ryoku (auraDepth en px reales).
    readonly property var vizAuraEnumRows: [
        { key: "auraShape", label: "Movimiento", options: root.vizAuraShapeOptions },
        { key: "auraMaterial", label: "Material", options: root.vizAuraMaterialOptions },
        { key: "auraEffect", label: "Efecto", options: root.vizAuraEffectOptions },
        { key: "auraColorMode", label: "Modo de color", options: root.vizAuraColorModeOptions },
        { key: "auraJoin", label: "Esquinas", options: root.vizAuraJoinOptions },
        { key: "auraFlow", label: "Flujo", options: root.vizAuraFlowOptions },
        { key: "auraProfile", label: "Perfil", options: root.vizAuraProfileOptions }
    ]

    readonly property var vizAuraSliderRows: [
        { key: "auraDepth", label: "Alcance", from: 24, to: 600, step: 1, scale: 1, suffix: " px" },
        { key: "auraThickness", label: "Ancho del cuerpo", from: 5, to: 60, step: 1, scale: 100, suffix: " %" },
        { key: "auraSpan", label: "Tramo", from: 20, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraTaper", label: "Desvanecido", from: 0, to: 50, step: 1, scale: 100, suffix: " %" },
        { key: "auraCornerRadius", label: "Radio de esquina", from: 0, to: 64, step: 1, scale: 1, suffix: " px" },
        { key: "auraCornerBlend", label: "Mezcla de esquina", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraEffectStrength", label: "Fuerza del efecto", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraColorSpeed", label: "Deriva de color", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraOpacity", label: "Opacidad del campo", from: 20, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraBodyOpacity", label: "Opacidad del cuerpo", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraCrestStrength", label: "Cresta", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraGlow", label: "Brillo", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraGlowSpread", label: "Difusión del brillo", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraAudioRange", label: "Rango de audio", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraDetail", label: "Detalle", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraBassDrive", label: "Impulso de graves", from: 0, to: 150, step: 1, scale: 100, suffix: " %" },
        { key: "auraTrebleDrive", label: "Impulso de agudos", from: 0, to: 150, step: 1, scale: 100, suffix: " %" },
        { key: "auraTransient", label: "Golpe transitorio", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraBeatGlow", label: "Brillo de golpe", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraCompression", label: "Compresión", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraSensitivity", label: "Sensibilidad", from: 0, to: 200, step: 1, scale: 100, suffix: " %" },
        { key: "auraMotionSpeed", label: "Velocidad de movimiento", from: 0, to: 300, step: 1, scale: 100, suffix: " %" },
        { key: "auraIdleMotion", label: "Deriva en reposo", from: 0, to: 100, step: 1, scale: 100, suffix: " %" },
        { key: "auraAttack", label: "Ataque", from: 20, to: 300, step: 1, scale: 100, suffix: " %" },
        { key: "auraRelease", label: "Caída", from: 20, to: 300, step: 1, scale: 100, suffix: " %" },
        { key: "auraAccent", label: "Acento del perfil", from: 0, to: 100, step: 1, scale: 100, suffix: " %" }
    ]

    readonly property var vizAuraEdgeRows: [
        { key: "top", label: "Arriba" },
        { key: "right", label: "Derecha" },
        { key: "bottom", label: "Abajo" },
        { key: "left", label: "Izquierda" }
    ]

    // Estado derivado del estilo activo: filas que no aplican se ocultan,
    // igual que en VisualizerOptions de Ryoku.
    readonly property var viz: root.musicSettings
    readonly property string vizStyle: root.viz ? root.viz.desktopVisualizerStyle : "bars"
    readonly property bool vizAura: Viz.isAura(root.vizStyle)
    readonly property bool vizShapeSet: Viz.shapeApplies(root.vizStyle)
    readonly property bool vizGrowSet: Viz.growApplies(root.vizStyle)
    readonly property bool vizPolarSet: Viz.polarApplies(root.vizStyle)
    readonly property bool vizBloomSet: Viz.bloomApplies(root.vizStyle)
    readonly property bool vizSegSet: Viz.segmentsApply(root.vizStyle)
    readonly property bool vizReflSet: root.viz
        ? Viz.reflectionApplies(root.vizStyle, root.viz.vizGrow) : false
    readonly property var vizThemePrimary: ({
        r: Theme.m3Primary.r, g: Theme.m3Primary.g, b: Theme.m3Primary.b, a: 1
    })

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

    // Chips táctiles de los umbrales de batería. BatterySettings valida
    // igualmente los rangos al recibir el clic; los chips imposibles
    // (crítica >= baja o baja <= crítica) se pintan apagados.
    readonly property var batteryWarningChoices: [15, 20, 25, 30]
    readonly property var batteryCriticalChoices: [5, 10, 15]

    // La escala es una variable de entorno del servicio, no un ajuste de QML:
    // el drop-in de systemd lee este fichero al arrancar. Se escribe atómico
    // para no dejar texto a medias si la shell se reinicia en ese momento.
    // El drop-in se reescribe aquí también porque quien actualice con un
    // simple git pull no habrá pasado por install.sh.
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

    function vizOptionRows(keys, labels) {
        const out = [];
        for (let i = 0; i < keys.length; i++)
            out.push({ key: String(keys[i]), label: labels[i] || String(keys[i]) });
        return out;
    }

    // Valor numérico actual de una perilla del bloque Campo.
    function vizValueOf(key) {
        if (!root.musicSettings)
            return 0;
        switch (key) {
        case "auraDepth": return root.musicSettings.vizAuraDepth;
        case "auraThickness": return root.musicSettings.vizAuraThickness;
        case "auraSpan": return root.musicSettings.vizAuraSpan;
        case "auraTaper": return root.musicSettings.vizAuraTaper;
        case "auraCornerRadius": return root.musicSettings.vizAuraCornerRadius;
        case "auraCornerBlend": return root.musicSettings.vizAuraCornerBlend;
        case "auraEffectStrength": return root.musicSettings.vizAuraEffectStrength;
        case "auraColorSpeed": return root.musicSettings.vizAuraColorSpeed;
        case "auraOpacity": return root.musicSettings.vizAuraOpacity;
        case "auraBodyOpacity": return root.musicSettings.vizAuraBodyOpacity;
        case "auraCrestStrength": return root.musicSettings.vizAuraCrestStrength;
        case "auraGlow": return root.musicSettings.vizAuraGlow;
        case "auraGlowSpread": return root.musicSettings.vizAuraGlowSpread;
        case "auraAudioRange": return root.musicSettings.vizAuraAudioRange;
        case "auraDetail": return root.musicSettings.vizAuraDetail;
        case "auraBassDrive": return root.musicSettings.vizAuraBassDrive;
        case "auraTrebleDrive": return root.musicSettings.vizAuraTrebleDrive;
        case "auraTransient": return root.musicSettings.vizAuraTransient;
        case "auraBeatGlow": return root.musicSettings.vizAuraBeatGlow;
        case "auraCompression": return root.musicSettings.vizAuraCompression;
        case "auraSensitivity": return root.musicSettings.vizAuraSensitivity;
        case "auraMotionSpeed": return root.musicSettings.vizAuraMotionSpeed;
        case "auraIdleMotion": return root.musicSettings.vizAuraIdleMotion;
        case "auraAttack": return root.musicSettings.vizAuraAttack;
        case "auraRelease": return root.musicSettings.vizAuraRelease;
        case "auraAccent": return root.musicSettings.vizAuraAccent;
        }
        return 0;
    }

    // Valor de texto actual de un desplegable del bloque Campo.
    function vizStringOf(key) {
        if (!root.musicSettings)
            return "";
        switch (key) {
        case "auraShape": return root.musicSettings.vizAuraShape;
        case "auraMaterial": return root.musicSettings.vizAuraMaterial;
        case "auraEffect": return root.musicSettings.vizAuraEffect;
        case "auraColorMode": return root.musicSettings.vizAuraColorMode;
        case "auraJoin": return root.musicSettings.vizAuraJoin;
        case "auraFlow": return root.musicSettings.vizAuraFlow;
        case "auraProfile": return root.musicSettings.vizAuraProfile;
        }
        return "";
    }

    // Al activar el degradado ambos extremos tienen que existir: fija el
    // color base y su gemelo más claro si faltaban, sin hex fijos en QML.
    function ensureVizStops() {
        if (!root.musicSettings)
            return;
        if (!root.musicSettings.vizHasColor) {
            root.musicSettings.setVizColor(
                VizColor.hexOf(root.vizThemePrimary));
        }
        if (!root.musicSettings.vizHasColor2) {
            root.musicSettings.setVizColor2(
                VizColor.hexOf(VizColor.lighter(root.vizThemePrimary, 1.5)));
        }
    }

    function setScale(key) {
        if (root.scaleValue === key)
            return;
        root.scaleError = "";
        scaleWriter.command = [
            "caparazon-state", "scale",
            ThemeStyle.configDir + "/scale.env",
            ThemeStyle.configDir + "/../systemd/user/"
                + "caparazon-shell.service.d/scale.conf",
            key
        ];
        scaleWriter.running = true;
    }

    // El interruptor de sonidos vive en sound.json: se actualiza con
    // caparazon-state conservando el resto de claves del archivo.
    readonly property bool soundsEnabled: soundPrefsPanel.enabled

    // El tema de sonido lo aplica Plasma en kdeglobals ([Sounds] Theme);
    // la nota del interruptor lo enseña y watchChanges lo mantiene al día.
    readonly property string soundTheme: root.parseSoundTheme(kdeGlobalsFile.text())

    function setSoundsEnabled(enabled) {
        if (root.soundsEnabled === enabled)
            return;
        soundPrefsWriter.command = [
            "caparazon-state", "set",
            ThemeStyle.configDir + "/sound.json",
            "enabled", enabled ? "true" : "false"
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

    // Interruptor de avisos de batería en el encabezado de su tarjeta.
    Component {
        id: batteryToggle

        CompactToggle {
            height: 44
            label: "Avisos"
            value: BatterySettings.enabled
            onToggled: BatterySettings.setEnabled(!BatterySettings.enabled)
        }
    }

    Column {
        id: body

        width: root.width
        height: implicitHeight
        spacing: 0

        // Apariencia unificada: estilo visual, paleta y perfiles (escenas)
        // comparten una sola tarjeta con tres pestañas claras.
        Item {
            id: appearanceSection

            width: root.width
            height: appearanceCard.height + root.dashboardGap
            implicitHeight: height

            AppearancePanel {
                id: appearanceCard

                x: 0
                y: 0
                width: root.width
                height: implicitHeight
            }
        }

        // Tablero: izquierda con Barra y dock, Música y Batería; derecha con
        // Escala y Shell. Cada tarjeta mide su contenido y el Flickable único
        // del panel hace el resto sin recortar nada.
        Item {
            id: dashboard

            width: root.width
            height: Math.max(leftColumn.implicitHeight,
                rightColumn.implicitHeight) + root.dashboardGap
            implicitHeight: height

            Column {
                id: leftColumn

                width: root.leftColumnWidth
                spacing: root.dashboardGap

                ConfigCard {
                    id: layoutCard
                    width: parent.width
                    height: implicitHeight
                    title: "Barra y dock"
                    subtitle: "Módulos, posición, ancho y apps del dock"
                    iconKind: "layout"

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            text: "Todas las opciones de la barra y del dock están reunidas en un único panel: modo, posición, monitores, ancho, módulos, tamaño del dock y apps ancladas."
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        StyledSurface {
                            id: openBarDockButton
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: 12
                            variant: openBarDockHover.hovered
                                ? "primaryFocus" : "primary"
                            showBorder: false

                            Text {
                                anchors.centerIn: parent
                                text: "Abrir Barra y dock"
                                color: Theme.surfaceItemColor("primary")
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            HoverHandler {
                                id: openBarDockHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openBarDockRequested()
                            }
                        }
                    }
                }

                ConfigCard {
                    id: musicCard
                    width: parent.width
                    // La tarjeta crece con su contenido: el único
                    // Flickable del panel hace el resto sin
                    // recortar ningún ajuste.
                    height: implicitHeight
                    title: "Música"
                    subtitle: "Vinilo o cassette en modo compacto"
                    iconKind: "music"

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Vinilo / Cassette: una sola línea compacta (icono
                        // inline + texto), con la misma etiqueta a la izquierda.
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            spacing: 6

                            Text {
                                Layout.preferredWidth: 72
                                Layout.fillHeight: true
                                verticalAlignment: Text.AlignVCenter
                                text: "Compacto"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Repeater {
                                model: root.visualizerRows

                                delegate: StyledSurface {
                                    id: musicOption

                                    required property var modelData

                                    readonly property bool current:
                                        root.currentVisualizer === musicOption.modelData.key

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 13
                                    variant: musicOption.current
                                        ? "primary" : "chip"
                                    showBorder: false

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
                                                ? Theme.surfaceItemColor("primary")
                                                : Theme.iconTint
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: musicOption.modelData.label
                                            color: musicOption.current
                                                ? Theme.surfaceItemColor("primary")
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

                        Text {
                            Layout.fillWidth: true
                            text: root.noteFor(root.visualizerRows, root.currentVisualizer)
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                            maximumLineCount: 2
                        }
                    }
                }

                ConfigCard {
                    id: batteryCard
                    width: parent.width
                    height: implicitHeight
                    title: "Batería"
                    subtitle: BatterySettings.enabled
                        ? "Baja " + BatterySettings.warningThreshold
                            + " % · Crítica "
                            + BatterySettings.criticalThreshold + " %"
                        : "Avisos desactivados"
                    glyph: "電"
                    headerAction: batteryToggle
                    headerActionWidth: 96

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: "Batería baja · "
                                    + BatterySettings.warningThreshold + " %"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                wrapMode: Text.NoWrap
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: root.batteryWarningChoices

                                    delegate: StyledSurface {
                                        id: warningChip

                                        required property int modelData

                                        readonly property bool current:
                                            BatterySettings.warningThreshold
                                                === warningChip.modelData
                                        readonly property bool available:
                                            warningChip.modelData
                                                > BatterySettings.criticalThreshold

                                        Layout.fillWidth: true
                                        Layout.minimumHeight: 36
                                        Layout.preferredHeight: 36
                                        height: 36
                                        radius: 12
                                        variant: warningChip.current
                                            ? "primary" : "chip"
                                        showBorder: false
                                        opacity: warningChip.available ? 1 : 0.45

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 4
                                            horizontalAlignment: Text.AlignHCenter
                                            text: warningChip.modelData + " %"
                                            color: warningChip.current
                                                ? Theme.surfaceItemColor("primary")
                                                : Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: warningChip.available
                                            cursorShape: warningChip.available
                                                ? Qt.PointingHandCursor
                                                : Qt.ArrowCursor
                                            onClicked: {
                                                BatterySettings.setWarningThreshold(
                                                    warningChip.modelData);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: "Batería crítica · "
                                    + BatterySettings.criticalThreshold + " %"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                wrapMode: Text.NoWrap
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: root.batteryCriticalChoices

                                    delegate: StyledSurface {
                                        id: criticalChip

                                        required property int modelData

                                        readonly property bool current:
                                            BatterySettings.criticalThreshold
                                                === criticalChip.modelData
                                        readonly property bool available:
                                            criticalChip.modelData
                                                < BatterySettings.warningThreshold

                                        Layout.fillWidth: true
                                        Layout.minimumHeight: 36
                                        Layout.preferredHeight: 36
                                        height: 36
                                        radius: 12
                                        variant: criticalChip.current
                                            ? "primary" : "chip"
                                        showBorder: false
                                        opacity: criticalChip.available ? 1 : 0.45

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 4
                                            horizontalAlignment: Text.AlignHCenter
                                            text: criticalChip.modelData + " %"
                                            color: criticalChip.current
                                                ? Theme.surfaceItemColor("primary")
                                                : Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: criticalChip.available
                                            cursorShape: criticalChip.available
                                                ? Qt.PointingHandCursor
                                                : Qt.ArrowCursor
                                            onClicked: {
                                                BatterySettings.setCriticalThreshold(
                                                    criticalChip.modelData);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Column {
                id: rightColumn

                x: root.rightColumnX
                width: root.rightColumnWidth
                spacing: root.dashboardGap

                ConfigCard {
                    id: scaleCard
                    width: parent.width
                    height: implicitHeight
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

                            delegate: StyledSurface {
                                id: scaleChip

                                required property var modelData

                                readonly property bool current:
                                    root.scaleValue === scaleChip.modelData.key

                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: 12
                                variant: scaleChip.current
                                    ? "primary" : "chip"
                                showBorder: false

                                Text {
                                    anchors.centerIn: parent
                                    text: scaleChip.modelData.label
                                    color: scaleChip.current
                                        ? Theme.surfaceItemColor("primary")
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
                        text: root.scaleError.length > 0
                            ? root.scaleError
                            : "Se aplica al reiniciar la shell."
                        color: root.scaleError.length > 0
                            ? Theme.m3Error
                            : Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                    }
                }

                ConfigCard {
                    id: shellCard
                    width: parent.width
                    height: implicitHeight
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

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            // Indicador de estado: al día, problema o revisando.
                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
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
                        }

                        // A ancho completo: en la columna estrecha el texto
                        // largo («Actualizar ahora») no deja sitio al estado.
                        StyledSurface {
                            id: updateButton

                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            height: 32
                            radius: 11
                            variant: UpdateStatus.pending && !UpdateStatus.dirty
                                ? "primary" : "chip"
                            showBorder: false
                            opacity: shellCard.canCheck ? 1 : 0.6

                            Text {
                                id: updateLabel

                                anchors.centerIn: parent
                                width: Math.max(0, parent.width - 16)
                                horizontalAlignment: Text.AlignHCenter
                                text: UpdateStatus.pending && !UpdateStatus.dirty
                                    ? "Actualizar ahora"
                                    : UpdateStatus.state === "updating"
                                        ? "Actualizando…"
                                        : UpdateStatus.state === "checking"
                                            ? "Buscando…"
                                            : "Buscar"
                                color: UpdateStatus.pending && !UpdateStatus.dirty
                                    ? Theme.surfaceItemColor("primary")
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
        }

        // Visualizador de audio de fondo: tarjeta propia a ancho completo
        // para que todos los estilos y perillas quepan y se lean sin recortes.
        ConfigCard {
            id: visualizerCard

            width: parent.width
            height: implicitHeight
            title: "Visualizador de audio"
            subtitle: "16 estilos, colocación por pantalla, color, forma y campo aura"
            iconKind: "multimedia"

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // Visualizador de fondo: interruptor maestro y los
                // 16 estilos y ajustes del port de Ryoku.
                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    text: "Estilo y ajustes"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                SettingSwitch {
                    Layout.fillWidth: true
                    compact: true
                    label: "Visualizador de fondo"
                    note: root.musicSettings && root.musicSettings.desktopVisualizer
                        ? "Activo · " + Viz.labelOf(root.vizStyle)
                        : "Apagado"
                    value: root.musicSettings
                        ? root.musicSettings.desktopVisualizer : false
                    onToggled: {
                        if (root.musicSettings) {
                            root.musicSettings.setDesktopVisualizer(
                                !root.musicSettings.desktopVisualizer);
                        }
                    }
                }

                ColumnLayout {
                    id: vizControls

                    Layout.fillWidth: true
                    spacing: 4
                    visible: root.musicSettings
                        && root.musicSettings.desktopVisualizer

                    // ── Estilo ───────────────────────────
                    Text {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        text: "Estilo"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    GridLayout {
                        id: vizStyleGrid
                        Layout.fillWidth: true
                        columns: 4
                        columnSpacing: 4
                        rowSpacing: 4

                        Repeater {
                            model: root.desktopVisualizerRows

                            delegate: StyledSurface {
                                id: vizStyleChip

                                required property var modelData

                                readonly property bool current:
                                    root.viz
                                    && root.viz.desktopVisualizerStyle
                                        === vizStyleChip.modelData.key

                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: 9
                                variant: vizStyleChip.current
                                    ? "primary" : "internalbg"
                                showBorder: false

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 4
                                    horizontalAlignment: Text.AlignHCenter
                                    text: vizStyleChip.modelData.label
                                    color: vizStyleChip.current
                                        ? Theme.surfaceItemColor("primary")
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.musicSettings) {
                                            root.musicSettings.setDesktopVisualizerStyle(
                                                vizStyleChip.modelData.key);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Viz.noteOf(root.vizStyle)
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.vizStyle === "frame"
                        text: "El marco ocupa todo el borde de la pantalla; la caja y la colocación no aplican."
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }

                    // ── Colocación ───────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 4
                        visible: !root.vizAura && root.vizStyle !== "frame"

                        Text {
                            Layout.fillWidth: true
                            text: "Colocación"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "La caja se normaliza en cada pantalla: se acomoda al tamaño y resolución de cada monitor."
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Ancho"
                            labelWidth: 70
                            from: 4
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizW * 100 : 100
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.sizeVizBox(v / 100, root.musicSettings.vizH);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.sizeVizBox(v / 100, root.musicSettings.vizH);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Alto"
                            labelWidth: 70
                            from: 3
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizH * 100 : 42
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.sizeVizBox(root.musicSettings.vizW, v / 100);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.sizeVizBox(root.musicSettings.vizW, v / 100);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Centro X"
                            labelWidth: 70
                            from: 0
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? (root.viz.vizX + root.viz.vizW / 2) * 100 : 50
                            onMoved: (v) => {
                                if (root.musicSettings) {
                                    root.musicSettings.moveVizBox(
                                        v / 100 - root.musicSettings.vizW / 2,
                                        root.musicSettings.vizY);
                                }
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings) {
                                    root.musicSettings.moveVizBox(
                                        v / 100 - root.musicSettings.vizW / 2,
                                        root.musicSettings.vizY);
                                }
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Centro Y"
                            labelWidth: 70
                            from: 0
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? (root.viz.vizY + root.viz.vizH / 2) * 100 : 79
                            onMoved: (v) => {
                                if (root.musicSettings) {
                                    root.musicSettings.moveVizBox(
                                        root.musicSettings.vizX,
                                        v / 100 - root.musicSettings.vizH / 2);
                                }
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings) {
                                    root.musicSettings.moveVizBox(
                                        root.musicSettings.vizX,
                                        v / 100 - root.musicSettings.vizH / 2);
                                }
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Giro"
                            labelWidth: 70
                            from: -180
                            to: 180
                            step: 1
                            suffix: "°"
                            value: root.viz
                                ? (root.viz.vizAngle > 180
                                    ? root.viz.vizAngle - 360
                                    : root.viz.vizAngle)
                                : 0
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.rotateViz(v);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.rotateViz(v);
                            }
                        }

                        GridLayout {
                            id: vizPlaceGrid
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 4
                            rowSpacing: 4

                            Repeater {
                                model: [
                                    { key: "centre", label: "Centro" },
                                    { key: "square", label: "Cuadrado" },
                                    { key: "fullwidth", label: "Ancho completo" },
                                    { key: "top", label: "Arriba" },
                                    { key: "middle", label: "Medio" },
                                    { key: "bottom", label: "Abajo" }
                                ]

                                delegate: StyledSurface {
                                    id: vizPlaceChip

                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 26
                                    radius: 9
                                    variant: "chip"
                                    showBorder: false

                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 4
                                        horizontalAlignment: Text.AlignHCenter
                                        text: vizPlaceChip.modelData.label
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.musicSettings) {
                                                root.musicSettings.applyVizPlacePreset(
                                                    vizPlaceChip.modelData.key);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── Color ────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: "Color"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        SettingSwitch {
                            Layout.fillWidth: true
                            compact: true
                            visible: !root.vizAura
                            label: "Degradado"
                            note: root.viz && root.viz.vizHasColor && root.viz.vizHasColor2
                                ? "De la base al segundo color"
                                : "Actívalo para fijar dos paradas"
                            value: root.viz ? root.viz.vizGradient : false
                            onToggled: {
                                if (!root.musicSettings)
                                    return;
                                if (!root.musicSettings.vizGradient)
                                    root.ensureVizStops();
                                root.musicSettings.setVizGradient(
                                    !root.musicSettings.vizGradient);
                            }
                        }

                        VizHexField {
                            Layout.fillWidth: true
                            label: "Color base"
                            value: root.viz ? root.viz.vizColor : ""
                            showSwatch: true
                            onCommitted: (value) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizColor(value);
                            }
                        }

                        VizHexField {
                            Layout.fillWidth: true
                            visible: !root.vizAura
                                && (root.viz ? root.viz.vizGradient : false)
                            label: "Segundo color"
                            value: root.viz ? root.viz.vizColor2 : ""
                            showSwatch: true
                            onCommitted: (value) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizColor2(value);
                            }
                        }

                        VizHexField {
                            Layout.fillWidth: true
                            visible: root.vizAura
                            label: "Campo 2"
                            value: root.viz ? root.viz.vizAuraColor2 : ""
                            showSwatch: true
                            onCommitted: (value) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizAuraColor2(value);
                            }
                        }

                        VizHexField {
                            Layout.fillWidth: true
                            visible: root.vizAura
                            label: "Campo 3"
                            value: root.viz ? root.viz.vizAuraColor3 : ""
                            showSwatch: true
                            onCommitted: (value) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizAuraColor3(value);
                            }
                        }

                        StyledSurface {
                            id: vizAutoColor

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            visible: root.viz && (root.viz.vizHasColor
                                || (root.vizAura
                                    && (root.viz.vizHasAura2
                                        || root.viz.vizHasAura3)))
                            radius: 9
                            variant: autoColorHover.hovered
                                ? "focus" : "chip"
                            showBorder: false

                            Text {
                                anchors.centerIn: parent
                                text: "Seguir la paleta del tema"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            HoverHandler {
                                id: autoColorHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.musicSettings)
                                        root.musicSettings.clearVizColor();
                                }
                            }
                        }
                    }

                    // ── Reproducción ─────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: "Reproducción"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        SettingSwitch {
                            Layout.fillWidth: true
                            compact: true
                            label: "Onda en silencio"
                            note: "Deja una onda mínima cuando no suena nada."
                            value: root.viz ? root.viz.vizIdleWave : true
                            onToggled: {
                                if (root.musicSettings) {
                                    root.musicSettings.setVizSetting("idleWave",
                                        !root.musicSettings.vizIdleWave);
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.preferredWidth: 84
                                text: "Fotogramas"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            SegmentedChoice {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                compact: true
                                options: root.vizFpsOptions
                                value: root.viz ? String(root.viz.vizFps) : "60"
                                onPicked: (key) => {
                                    if (root.musicSettings)
                                        root.musicSettings.setVizSetting("fps", key);
                                }
                            }
                        }

                        SettingSwitch {
                            Layout.fillWidth: true
                            compact: true
                            label: "Adaptativo"
                            note: "Baja los fps si la shell se sobrecarga."
                            value: root.viz ? root.viz.vizAdaptive : true
                            onToggled: {
                                if (root.musicSettings) {
                                    root.musicSettings.setVizSetting("adaptive",
                                        !root.musicSettings.vizAdaptive);
                                }
                            }
                        }
                    }

                    // ── Forma ────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: "Forma"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            visible: !root.vizAura
                            label: "Bandas"
                            labelWidth: 96
                            from: root.vizStyle === "petals" ? 4 : 16
                            to: 128
                            step: 1
                            suffix: ""
                            value: root.viz ? root.viz.vizBars : 64
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("bars", v);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("bars", v);
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: root.vizShapeSet

                            Text {
                                Layout.preferredWidth: 96
                                text: "Esquinas"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            DropdownChoice {
                                Layout.fillWidth: true
                                compact: true
                                options: root.vizShapeOptions
                                value: root.viz ? root.viz.vizShape : "rounded"
                                onPicked: (key) => {
                                    if (root.musicSettings)
                                        root.musicSettings.setVizSetting("shape", key);
                                }
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            visible: root.vizSegSet
                            label: "Segmentos"
                            labelWidth: 96
                            from: 3
                            to: 24
                            step: 1
                            suffix: ""
                            value: root.viz ? root.viz.vizSegments : 10
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("segments", v);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("segments", v);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            visible: root.viz
                                ? Viz.thicknessApplies(root.vizStyle)
                                : root.vizShapeSet
                            label: "Grosor"
                            labelWidth: 96
                            from: 20
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizThickness * 100 : 58
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("thickness", v / 100);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("thickness", v / 100);
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: root.vizGrowSet

                            Text {
                                Layout.preferredWidth: 96
                                text: "Crecimiento"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            DropdownChoice {
                                Layout.fillWidth: true
                                compact: true
                                options: root.vizGrowOptions
                                value: root.viz ? root.viz.vizGrow : "up"
                                onPicked: (key) => {
                                    if (root.musicSettings)
                                        root.musicSettings.setVizSetting("grow", key);
                                }
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            visible: root.vizPolarSet
                            label: "Rotación"
                            labelWidth: 96
                            from: -30
                            to: 30
                            step: 1
                            suffix: "°"
                            value: root.viz ? root.viz.vizSpin : 0
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("spin", v);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("spin", v);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            visible: root.vizReflSet
                            label: "Reflejo"
                            labelWidth: 96
                            from: 0
                            to: 30
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizReflection * 100 : 10
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("reflection", v / 100);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("reflection", v / 100);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            visible: root.vizBloomSet
                            label: "Brillo"
                            labelWidth: 96
                            from: 0
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizBloom * 100 : 60
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("bloom", v / 100);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("bloom", v / 100);
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 4
                            rowSpacing: 4

                            StyledSurface {
                                id: vizMirrorChip

                                readonly property bool current:
                                    root.viz && root.viz.vizMirror
                                visible: !root.vizAura && root.vizStyle !== "frame"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: 9
                                variant: vizMirrorChip.current
                                    ? "primary" : "internalbg"
                                showBorder: false

                                Text {
                                    anchors.centerIn: parent
                                    text: "Espejo"
                                    color: vizMirrorChip.current
                                        ? Theme.surfaceItemColor("primary")
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.musicSettings)
                                            root.musicSettings.toggleVizMirror();
                                    }
                                }
                            }

                            StyledSurface {
                                id: vizPeaksChip

                                readonly property bool current:
                                    root.viz && root.viz.vizPeaks
                                visible: root.viz ? Viz.peaksApply(root.vizStyle) : false
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: 9
                                variant: vizPeaksChip.current
                                    ? "primary" : "internalbg"
                                showBorder: false

                                Text {
                                    anchors.centerIn: parent
                                    text: "Picos"
                                    color: vizPeaksChip.current
                                        ? Theme.surfaceItemColor("primary")
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.musicSettings)
                                            root.musicSettings.toggleVizPeaks();
                                    }
                                }
                            }

                            StyledSurface {
                                id: vizFlipChip

                                visible: root.vizStyle !== "frame"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: 9
                                variant: "internalbg"
                                showBorder: false

                                Text {
                                    anchors.centerIn: parent
                                    text: "Voltear"
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.musicSettings)
                                            root.musicSettings.flipVisualizer();
                                    }
                                }
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Ganancia"
                            labelWidth: 96
                            from: 50
                            to: 200
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizGain * 100 : 100
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("gain", v / 100);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("gain", v / 100);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Suavizado"
                            labelWidth: 96
                            from: 0
                            to: 100
                            step: 1
                            suffix: " %"
                            value: root.viz ? root.viz.vizSmoothing * 100 : 50
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("smoothing", v / 100);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("smoothing", v / 100);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Inclinación X"
                            labelWidth: 96
                            from: -35
                            to: 35
                            step: 1
                            suffix: "°"
                            value: root.viz ? root.viz.vizTiltX : 0
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("tiltX", v);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("tiltX", v);
                            }
                        }

                        SettingSlider {
                            Layout.fillWidth: true
                            compact: true
                            label: "Inclinación Y"
                            labelWidth: 96
                            from: -35
                            to: 35
                            step: 1
                            suffix: "°"
                            value: root.viz ? root.viz.vizTiltY : 0
                            onMoved: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("tiltY", v);
                            }
                            onCommitted: (v) => {
                                if (root.musicSettings)
                                    root.musicSettings.setVizSetting("tiltY", v);
                            }
                        }

                        StyledSurface {
                            id: vizLevelChip

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 9
                            variant: levelHover.hovered
                                ? "focus" : "internalbg"
                            showBorder: false

                            Text {
                                anchors.centerIn: parent
                                text: "Nivelar inclinación"
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            HoverHandler {
                                id: levelHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.musicSettings)
                                        root.musicSettings.levelVizTilt();
                                }
                            }
                        }
                    }

                    // ── Campo (aura) ─────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 4
                        visible: root.vizAura

                        Text {
                            Layout.fillWidth: true
                            text: "Campo"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        GridLayout {
                            id: vizAuraEdgeGrid
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 4
                            rowSpacing: 4

                            Repeater {
                                model: root.vizAuraEdgeRows

                                delegate: StyledSurface {
                                    id: vizEdgeChip

                                    required property var modelData

                                    readonly property bool current:
                                        root.viz
                                        && root.viz.hasAuraEdge(vizEdgeChip.modelData.key)

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 26
                                    radius: 9
                                    variant: vizEdgeChip.current
                                        ? "primary" : "internalbg"
                                    showBorder: false

                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 4
                                        horizontalAlignment: Text.AlignHCenter
                                        text: vizEdgeChip.modelData.label
                                        color: vizEdgeChip.current
                                            ? Theme.surfaceItemColor("primary")
                                            : Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.musicSettings) {
                                                root.musicSettings.toggleAuraEdge(
                                                    vizEdgeChip.modelData.key);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        GridLayout {
                            id: vizAuraEnumGrid
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 12
                            rowSpacing: 4

                            Repeater {
                                model: root.vizAuraEnumRows

                                delegate: RowLayout {
                                    id: vizEnumRow

                                    required property var modelData

                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        Layout.preferredWidth: 104
                                        text: vizEnumRow.modelData.label
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    DropdownChoice {
                                        Layout.fillWidth: true
                                        compact: true
                                        options: vizEnumRow.modelData.options
                                        value: root.vizStringOf(vizEnumRow.modelData.key)
                                        onPicked: (key) => {
                                            if (root.musicSettings) {
                                                root.musicSettings.setVizSetting(
                                                    vizEnumRow.modelData.key, key);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: root.vizAuraSliderRows

                            delegate: SettingSlider {
                                id: vizAuraSlider

                                required property var modelData

                                Layout.fillWidth: true
                                compact: true
                                label: vizAuraSlider.modelData.label
                                labelWidth: 152
                                from: vizAuraSlider.modelData.from
                                to: vizAuraSlider.modelData.to
                                step: vizAuraSlider.modelData.step
                                suffix: vizAuraSlider.modelData.suffix
                                value: root.vizValueOf(vizAuraSlider.modelData.key)
                                    * vizAuraSlider.modelData.scale
                                onMoved: (v) => {
                                    if (root.musicSettings) {
                                        root.musicSettings.setVizSetting(
                                            vizAuraSlider.modelData.key,
                                            v / vizAuraSlider.modelData.scale);
                                    }
                                }
                                onCommitted: (v) => {
                                    if (root.musicSettings) {
                                        root.musicSettings.setVizSetting(
                                            vizAuraSlider.modelData.key,
                                            v / vizAuraSlider.modelData.scale);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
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
        onExited: (exitCode) => {
            if (exitCode === 0) {
                shellRestart.running = true;
                return;
            }
            root.scaleError = "No se pudo guardar la escala.";
        }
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
}

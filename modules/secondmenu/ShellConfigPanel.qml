import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../icons"
import "../music"

/*
  Configs de Caparazón Shell — estilo, monitores y posición.

  Las cinco paletas las genera accent-theme con el acento de KDE: Material usa
  los roles oscuros tal cual, OLED parte de ellos y sube la saturación, Perla
  usa los roles claros, Ghost parte de Perla con superficies blancas puras y
  Mamba Negra parte de OLED sin el boost de saturación. El panel sólo cambia
  ThemeStyle; MatugenPalette lee la paleta elegida y el resto de la interfaz
  se repinta sola.

  El modo del dock (dinámico o anclado) vive en la clave "dockPinned" de
  dock.json, el mismo archivo que lee el dock; se parchea con python3 para
  no reescribir la lista de apps ancladas que también vive ahí.

  El modo día/noche delega en ThemeStyle: activo, el estilo lo elige la hora
  (mañana Perla, tarde Material, noche OLED); manual, se queda el elegido a
  mano. Tocar un estilo mientras está activo lo devuelve a manual.

  La actualización se revisa sola cada hora, pero la fila "Buscar
  actualizaciones" la comprueba al momento; cuando hay commits pendientes
  aparece debajo la fila para aplicarla.

  Si una paleta no está instalada, su fila queda desactivada con un aviso y
  la paleta activa vuelve a Material para no quedarse sin colores.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Preferencia compartida con MusicPanel (la instancia vive en SecondMenu).
    property var musicSettings: null

    readonly property var visualizerRows: [
        {
            key: "vinyl",
            label: "Vinilo",
            note: "Disco girando con la carátula, como hasta ahora."
        },
        {
            key: "retro",
            label: "Retro",
            note: "Cassette con carretes y cinta; se muestra en modo compacto."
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
            note: "Base blanca pura con las cápsulas en un blanco casi igual."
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

    // La fila de cada estilo enseña las muestras de su propia paleta. Se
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
            key: "bottom",
            label: "Abajo",
            note: "Se oculta y sube al acercar el ratón al borde inferior."
        },
        {
            key: "top",
            label: "Arriba",
            note: "Espejado: se oculta hacia arriba y el borde caliente es el superior."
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
            note: "Se oculta y sale al acercar el ratón al borde."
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

    Column {
        id: body
        width: root.width
        spacing: 10

        // Cabecera con la misma altura que la del monitor: el título se
        // centra con anclas y sin altura explícita no se dibujaría.
        Row {
            width: parent.width
            height: 22

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Configs de Caparazón Shell"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
        }

        Text {
            width: parent.width
            visible: UpdateStatus.loaded && UpdateStatus.repo !== ""
            text: "Actualización de la shell"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        Rectangle {
            id: updateRow

            visible: UpdateStatus.pending
            width: parent.width
            height: 54
            radius: 14
            color: Theme.m3Primary
            opacity: UpdateStatus.state === "available" && !UpdateStatus.dirty
                ? 1
                : 0.65

            Behavior on opacity {
                NumberAnimation { duration: Theme.durFast }
            }

            Column {
                anchors {
                    left: parent.left
                    leftMargin: 14
                    right: parent.right
                    rightMargin: 14
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2

                Text {
                    width: parent.width
                    text: "Actualizar ahora"
                    color: Theme.m3OnPrimary
                    font.family: Theme.fontUI
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: {
                        if (UpdateStatus.state === "updating")
                            return "Actualizando y reiniciando la shell…";
                        if (UpdateStatus.dirty)
                            return "Tienes cambios locales: actualiza a mano.";
                        if (UpdateStatus.state === "offline")
                            return "Sin conexión; se reintentará solo.";
                        if (UpdateStatus.state === "error")
                            return "No se pudo actualizar; mira update.log.";
                        return UpdateStatus.pendingText;
                    }
                    color: Theme.m3OnPrimary
                    opacity: 0.85
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !UpdateStatus.dirty
                    && UpdateStatus.state !== "updating"
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (UpdateStatus.state === "available")
                        UpdateStatus.startUpdate();
                    else
                        UpdateStatus.refresh();
                }
            }
        }

        Rectangle {
            id: checkRow

            visible: UpdateStatus.loaded && UpdateStatus.repo !== ""
            width: parent.width
            height: 54
            radius: 14
            color: Theme.chip
            opacity: checkRow.canCheck ? 1 : 0.6

            readonly property bool canCheck: !UpdateStatus.busy
            readonly property string note: {
                switch (UpdateStatus.state) {
                case "checking":
                    return "Buscando…";
                case "uptodate":
                    return "Estás al día.";
                case "available":
                    return UpdateStatus.pendingText;
                case "offline":
                    return "Sin conexión; se reintenta sola cada hora.";
                case "error":
                    return "No se pudo comprobar; mira update.log.";
                default:
                    return "Se revisa sola cada hora.";
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: Theme.durFast }
            }

            Column {
                anchors {
                    left: parent.left
                    leftMargin: 14
                    right: refreshIcon.left
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2

                Text {
                    width: parent.width
                    text: "Buscar actualizaciones"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: checkRow.note
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            IconImage {
                id: refreshIcon

                anchors {
                    right: parent.right
                    rightMargin: 14
                    verticalCenter: parent.verticalCenter
                }
                implicitSize: 16
                source: IconResolver.firstOf([
                    "view-refresh",
                    "view-refresh-symbolic"
                ])
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: Theme.textDim
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: checkRow.canCheck
                cursorShape: Qt.PointingHandCursor
                onClicked: UpdateStatus.refresh()
            }
        }

        Text {
            width: parent.width
            text: "Monitores"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        // Cada elemento junta aquí todo lo suyo: dónde se muestra, en qué
        // borde y cómo se comporta. Mezclarlos dejaba medias opciones en
        // sitios distintos del panel.
        Text {
            width: parent.width
            text: "Barra"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        // El principal es el que KDE marca como principal (prioridad 1 de
        // kscreen), así que la shell coincide con lo que decide Plasma.
        // La barra no se puede apagar en todas las pantallas: es la única
        // entrada a estos menús.
        ToggleRow {
            width: parent.width
            label: "Barra en el monitor principal"
            note: ShellLayout.barPrimaryCanTurnOff || !ShellLayout.barOnPrimary
                ? "Apágala si prefieres la barra sólo en las demás pantallas."
                : "Al menos una pantalla conserva la barra."
            value: ShellLayout.barOnPrimary
            available: !ShellLayout.barOnPrimary
                || ShellLayout.barPrimaryCanTurnOff
            onToggled: ShellLayout.setBarOnPrimary(!ShellLayout.barOnPrimary)
        }

        ToggleRow {
            width: parent.width
            label: "Barra en monitores secundarios"
            note: "Se instala en todas las pantallas menos la principal de KDE."
            value: ShellLayout.barOnSecondary
            onToggled: ShellLayout.setBarOnSecondary(!ShellLayout.barOnSecondary)
        }

        // Barra y dock sólo cambian de borde: su forma (curva cóncava pegada
        // al filo) y sus animaciones se espejan, no se rediseñan.
        Text {
            width: parent.width
            text: "Posición"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
        }

        SegmentedChoice {
            width: parent.width
            options: root.barPositionRows
            value: ShellLayout.barPosition
            onPicked: (key) => ShellLayout.setBarPosition(key)
        }

        Text {
            width: parent.width
            text: root.noteFor(root.barPositionRows, ShellLayout.barPosition)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Modo"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
        }

        SegmentedChoice {
            width: parent.width
            options: root.barModeRows
            value: ShellLayout.barAnchored ? "anchored" : "dynamic"
            onPicked: (key) => ShellLayout.setBarAnchored(key === "anchored")
        }

        Text {
            width: parent.width
            text: root.noteFor(root.barModeRows,
                ShellLayout.barAnchored ? "anchored" : "dynamic")
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Dock"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        ToggleRow {
            width: parent.width
            label: "Dock en el monitor principal"
            note: "El dock es opcional en cualquier pantalla."
            value: ShellLayout.dockOnPrimary
            onToggled: ShellLayout.setDockOnPrimary(!ShellLayout.dockOnPrimary)
        }

        ToggleRow {
            width: parent.width
            label: "Dock en monitores secundarios"
            note: "Apágalo para tener el dock sólo en el principal."
            value: ShellLayout.dockOnSecondary
            onToggled: ShellLayout.setDockOnSecondary(!ShellLayout.dockOnSecondary)
        }

        Text {
            width: parent.width
            text: "Posición"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
        }

        SegmentedChoice {
            width: parent.width
            options: root.dockPositionRows
            value: ShellLayout.dockPosition
            onPicked: (key) => ShellLayout.setDockPosition(key)
        }

        Text {
            width: parent.width
            text: root.noteFor(root.dockPositionRows, ShellLayout.dockPosition)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Modo"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
        }

        SegmentedChoice {
            width: parent.width
            options: root.dockModeRows
            value: root.dockAnchored ? "anchored" : "dynamic"
            onPicked: (key) => root.setDockAnchored(key === "anchored")
        }

        Text {
            width: parent.width
            text: root.noteFor(root.dockModeRows,
                root.dockAnchored ? "anchored" : "dynamic")
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Escala"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        SegmentedChoice {
            width: parent.width
            options: root.scaleRows
            value: root.scaleValue
            onPicked: (key) => root.setScale(key)
        }

        Text {
            width: parent.width
            text: root.noteFor(root.scaleRows, root.scaleValue)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Se aplica al reiniciar la shell: al elegir, se reinicia sola."
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Música"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        SegmentedChoice {
            width: parent.width
            options: root.visualizerRows
            value: root.musicSettings ? root.musicSettings.visualizer : "vinyl"
            onPicked: (key) => {
                if (root.musicSettings)
                    root.musicSettings.setVisualizer(key);
            }
        }

        Text {
            width: parent.width
            text: root.noteFor(root.visualizerRows,
                root.musicSettings ? root.musicSettings.visualizer : "vinyl")
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "El cassette aparece en el modo compacto; el vinilo sigue en el panel normal."
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: "Estilo de color"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        Column {
            width: parent.width
            spacing: 8

            Repeater {
                model: root.styleRows

                delegate: Rectangle {
                    id: row

                    required property var modelData

                    readonly property bool current:
                        ThemeStyle.style === row.modelData.key
                    readonly property bool available:
                        root.availablePalettes.indexOf(row.modelData.key) !== -1

                    width: parent.width
                    height: 54
                    radius: 14
                    color: row.current ? Theme.m3Primary : Theme.chip
                    opacity: row.available ? 1 : 0.55

                    Behavior on color {
                        ColorAnimation { duration: Theme.durFast }
                    }

                    // Muestras: fondo, superficie y acento del estilo.
                    Row {
                        id: swatches
                        anchors {
                            right: parent.right
                            rightMargin: 14
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 4

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 5
                            color: root.previewFor(row.modelData.key).surfaceContainer
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 5
                            color: root.previewFor(row.modelData.key).surfaceContainerHigh
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 5
                            color: root.previewFor(row.modelData.key).primary
                        }
                    }

                    Row {
                        anchors {
                            left: parent.left
                            leftMargin: 14
                            right: swatches.left
                            rightMargin: 12
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 10

                        Rectangle {
                            width: 12
                            height: 12
                            radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: row.current ? Theme.m3OnPrimary : "transparent"
                            border.width: row.current ? 0 : 1
                            border.color: Theme.m3Outline
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 22
                            spacing: 2

                            Text {
                                width: parent.width
                                text: row.modelData.label
                                color: row.current
                                    ? Theme.m3OnPrimary
                                    : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: row.available
                                    ? row.modelData.note
                                    : "Falta instalar esta paleta"
                                color: row.current
                                    ? Theme.m3OnPrimary
                                    : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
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

        Text {
            width: parent.width
            text: "Modo día/noche"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx
        }

        SegmentedChoice {
            width: parent.width
            options: root.modeRows
            value: ThemeStyle.autoStyle ? "auto" : "manual"
            onPicked: (key) => ThemeStyle.setAutoStyle(key === "auto")
        }

        Text {
            width: parent.width
            text: root.noteFor(root.modeRows,
                ThemeStyle.autoStyle ? "auto" : "manual")
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            elide: Text.ElideRight
        }

    }

    FileView {
        id: dockConfigFile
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
        path: ThemeStyle.configDir + "/scale.env"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    Process {
        id: scaleWriter
        onExited: shellRestart.running = true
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

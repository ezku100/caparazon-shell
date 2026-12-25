import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"

/*
  Diseño — visualizadores de fondo del escritorio.

  Reúne en una categoría propia lo que antes vivía en la tarjeta Música de
  Configs de Caparazón Shell: el visualizador de fondo (silencio, escamas,
  mareas o núcleo) y el interruptor para limitarlo al monitor principal o
  mostrarlo también en los monitores secundarios. El visualizador del modo
  compacto (vinilo o cassette) sigue en Configs de Caparazón Shell.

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
            key: "solid",
            label: "Núcleo",
            icon: "solid",
            note: "Barras redondeadas y opacas, como el modo compacto."
        },
        {
            key: "swell",
            label: "Oleaje",
            icon: "swell",
            note: "Ola opaca con degradado, como la Marea del modo superior."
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
            key: "lightning",
            label: "Rayos",
            icon: "audio",
            note: "Barras tipo rayo con halo y partículas."
        }
    ]

    function labelFor(rows, key) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].key === key)
                return rows[i].label;
        }
        return "";
    }

    function noteFor(rows, key) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].key === key)
                return rows[i].note;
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

    readonly property string screensSubtitle:
        root.screenCount <= 1
            ? "Un monitor detectado"
            : root.screenCount + " monitores detectados"

    readonly property bool visualizerActive:
        root.currentDesktopVisualizerMode !== "off"
    readonly property bool secondaryActive:
        root.visualizerActive && root.showOnSecondary

    function screensSummary() {
        const detected = root.screenCount <= 1
            ? "1 monitor detectado"
            : root.screenCount + " monitores detectados";
        if (!root.visualizerActive)
            return "El visualizador está en silencio. Al encenderlo aparecerá en "
                + (root.showOnSecondary
                    ? "todos los monitores"
                    : "el monitor principal")
                + " (" + detected + ").";
        if (!root.showOnSecondary)
            return "El fondo aparece sólo en el monitor principal ("
                + detected + ").";
        return "El fondo aparece en todos los monitores ("
            + detected + ").";
    }

    readonly property real columnGap: 10
    readonly property real rowGap: 8
    readonly property real leftColumnWidth: Math.max(250,
        Math.round((width - columnGap) * 0.62))
    readonly property real rightColumnWidth: Math.max(180,
        width - columnGap - leftColumnWidth)

    // El alto del tablero lo manda el submenú; si la ventana es muy baja se
    // conserva un mínimo legible y el Flickable de la categoría aparece.
    readonly property real boardHeight: Math.max(380, root.height)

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

                Text {
                    Layout.fillWidth: true
                    text: root.noteFor(root.desktopVisualizerRows,
                        root.currentDesktopVisualizerMode)
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
            }

            // Dónde se pinta el visualizador de fondo.
            ConfigCard {
                id: screensCard

                width: root.rightColumnWidth
                height: root.boardHeight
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

                // Vista previa de los monitores: el principal siempre que el
                // visualizador esté encendido y el secundario según el
                // interruptor.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 94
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

                Text {
                    Layout.fillWidth: true
                    text: root.screensSummary()
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}

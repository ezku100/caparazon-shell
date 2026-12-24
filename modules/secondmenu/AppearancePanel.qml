import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Apariencia de Caparazón Shell: un único lugar para elegir el estilo visual, la
  paleta de color y los perfiles (escenas) guardados.

  Tres ejes independientes en una sola tarjeta, sin escenas ni presets:
  - Forma: barra, dock y esquinas (se guardan como overrides en style.json).
  - Estilo visual: texturas, superficies, sombras y tipografía (StyleProfiles.js).
  - Paleta: Material, OLED, Perla, Ghost o Mamba Negra, con modo automático.

  Elegir uno no pisa a los otros: el estilo no cambia la paleta ni la forma
  elegida, y la paleta no revierte el perfil visual. Todo sale de ThemeStyle,
  StyleProfiles.js y components/StyledSurface; sin colores hardcodeados ni
  controles de Qt.
*/
ConfigCard {
    id: appearancePanel

    property string tab: "forma"
    property bool materialFailed: false
    property bool oledFailed: false
    property bool perlaFailed: false
    property bool ghostFailed: false
    property bool mambaNegraFailed: false

    readonly property var tabRows: [
        { key: "forma", label: "Forma" },
        { key: "estilo", label: "Estilo visual" },
        { key: "paleta", label: "Paleta" }
    ]

    readonly property var tabHints: ({
        forma: "Cambia la forma de la barra, del dock y de las esquinas por separado. No cambia el estilo ni la paleta.",
        estilo: "Cambia texturas, superficies, sombras y tipografía. La forma y la paleta elegidas se mantienen.",
        paleta: "Elige los colores de la interfaz. Se combinan con el estilo visual y el modo automático cambia la paleta según la hora."
    })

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

    readonly property var modeRows: [
        {
            key: "auto",
            label: "Automático",
            note: "06–12 Perla · 12–19 Material · 19–06 OLED."
        },
        {
            key: "manual",
            label: "Manual",
            note: "Eliges la paleta de arriba y se queda."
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
    readonly property bool palettesSettled:
        (materialFile.loaded || appearancePanel.materialFailed)
            && (oledFile.loaded || appearancePanel.oledFailed)
            && (perlaFile.loaded || appearancePanel.perlaFailed)
            && (ghostFile.loaded || appearancePanel.ghostFailed)
            && (mambaNegraFile.loaded || appearancePanel.mambaNegraFailed)

    function styleLabel(key) {
        for (let i = 0; i < appearancePanel.styleRows.length; ++i) {
            if (appearancePanel.styleRows[i].key === key)
                return appearancePanel.styleRows[i].label;
        }
        return String(key || "");
    }

    function hintFor(key) {
        const hint = appearancePanel.tabHints[String(key || "estilo")];
        return hint ? hint : appearancePanel.tabHints.estilo;
    }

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

    // Muestras de la paleta para las vistas previas. Mientras el FileView
    // aún no ha cargado se cae a los tokens del tema activo, sin colores
    // hardcodeados en QML.
    function previewField(key, field) {
        const adapter = appearancePanel.previewFor(key);
        const value = adapter && adapter[field] ? String(adapter[field]) : "";
        if (value.length > 0)
            return value;
        if (field === "primary")
            return Theme.m3Primary;
        if (field === "surfaceContainerHigh")
            return Theme.m3SurfaceContainerHigh;
        return Theme.m3SurfaceContainer;
    }

    // El regreso a Material sólo puede decidirse cuando las cinco paletas
    // están resueltas: durante la carga una paleta ausente se ve igual que
    // una pendiente y pisaría el estilo guardado al abrir el panel.
    function reconcileActiveStyle() {
        if (ThemeStyle.autoStyle)
            return;
        if (!appearancePanel.palettesSettled)
            return;
        if (appearancePanel.availablePalettes.length === 0)
            return;
        if (appearancePanel.availablePalettes.indexOf(ThemeStyle.style) === -1)
            ThemeStyle.setStyle("material");
    }

    onAvailablePalettesChanged: appearancePanel.reconcileActiveStyle()
    onPalettesSettledChanged: appearancePanel.reconcileActiveStyle()

    title: "Apariencia"
    subtitle: Theme.profileKanji + " " + Theme.profileName
        + " · " + appearancePanel.styleLabel(ThemeStyle.style)
        + " · " + (ThemeStyle.autoStyle ? "Automático" : "Manual")
    iconKind: "palette"
    glyph: "猫"
    contentSpacing: 8

    SegmentedChoice {
        Layout.fillWidth: true
        options: appearancePanel.tabRows
        value: appearancePanel.tab
        onPicked: (key) => appearancePanel.tab = key
    }

    Text {
        Layout.fillWidth: true
        text: appearancePanel.hintFor(appearancePanel.tab)
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 10
        wrapMode: Text.WordWrap
        maximumLineCount: 3
        elide: Text.ElideRight
    }

    // ── Pestaña Forma ─────────────────────────────────────────────────
    FormaPanel {
        Layout.fillWidth: true
        visible: appearancePanel.tab === "forma"
    }

    // ── Pestaña Estilo visual ─────────────────────────────────────────
    StyleProfilesPanel {
        Layout.fillWidth: true
        visible: appearancePanel.tab === "estilo"
    }

    // ── Pestaña Paleta ────────────────────────────────────────────────
    ColumnLayout {
        Layout.fillWidth: true
        visible: appearancePanel.tab === "paleta"
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Modo de paleta"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 11
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            SegmentedChoice {
                Layout.preferredWidth: 200
                compact: true
                options: appearancePanel.modeRows
                value: ThemeStyle.autoStyle ? "auto" : "manual"
                onPicked: (key) => ThemeStyle.setAutoStyle(key === "auto")
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 5
            columnSpacing: 6

            Repeater {
                model: appearancePanel.styleRows

                delegate: StyledSurface {
                    id: paletteCard

                    required property var modelData

                    readonly property bool current:
                        ThemeStyle.style === paletteCard.modelData.key
                    readonly property bool available:
                        appearancePanel.availablePalettes
                            .indexOf(paletteCard.modelData.key) !== -1

                    Layout.fillWidth: true
                    Layout.preferredHeight: 106
                    radius: 14
                    showBorder: false
                    variant: paletteCard.current
                        ? "primary"
                        : (paletteHover.hovered ? "focus" : "chip")
                    opacity: paletteCard.available ? 1 : 0.5

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 5

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            border.width: 1
                            border.color: paletteCard.current
                                ? Theme.surfaceItemColor("primary")
                                : Theme.m3OutlineVariant
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0.0
                                    color: appearancePanel.previewField(
                                        paletteCard.modelData.key, "surfaceContainer")
                                }
                                GradientStop {
                                    position: 1.0
                                    color: appearancePanel.previewField(
                                        paletteCard.modelData.key, "surfaceContainerHigh")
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
                                color: appearancePanel.previewField(
                                    paletteCard.modelData.key, "surfaceContainerHigh")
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
                                color: appearancePanel.previewField(
                                    paletteCard.modelData.key, "primary")
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: paletteCard.modelData.label
                            color: paletteCard.current
                                ? Theme.surfaceItemColor("primary")
                                : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: paletteCard.current
                                ? Font.DemiBold : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                        }
                    }

                    HoverHandler {
                        id: paletteHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: paletteCard.available
                        cursorShape: paletteCard.available
                            ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            // La paleta y el estilo visual son independientes:
                            // cambiar el color no revierte la forma elegida.
                            ThemeStyle.setAutoStyle(false);
                            ThemeStyle.setStyle(paletteCard.modelData.key);
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: ThemeStyle.autoStyle
                ? "Automático: " + appearancePanel.styleLabel(ThemeStyle.style)
                    + " según la hora. Toca una paleta para fijarla en Manual."
                : "Caparazón, Dotsquared, Material y Liquid Glass siguen la paleta "
                    + "elegida; Aero, Aqua, GNOME, Manga, Retro, Lithic, Adwaita y "
                    + "Fluent conservan su paleta característica."
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }
    }

    // ── Paletas cacheadas para las vistas previas ─────────────────────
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
        onLoadFailed: appearancePanel.materialFailed = true

        JsonAdapter {
            id: materialAdapter
            property string surfaceContainer: ""
            property string surfaceContainerHigh: ""
            property string primary: ""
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
        onLoadFailed: appearancePanel.oledFailed = true

        JsonAdapter {
            id: oledAdapter
            property string surfaceContainer: ""
            property string surfaceContainerHigh: ""
            property string primary: ""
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
        onLoadFailed: appearancePanel.perlaFailed = true

        JsonAdapter {
            id: perlaAdapter
            property string surfaceContainer: ""
            property string surfaceContainerHigh: ""
            property string primary: ""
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
        onLoadFailed: appearancePanel.ghostFailed = true

        JsonAdapter {
            id: ghostAdapter
            property string surfaceContainer: ""
            property string surfaceContainerHigh: ""
            property string primary: ""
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
        onLoadFailed: appearancePanel.mambaNegraFailed = true

        JsonAdapter {
            id: mambaNegraAdapter
            property string surfaceContainer: ""
            property string surfaceContainerHigh: ""
            property string primary: ""
        }
    }
}

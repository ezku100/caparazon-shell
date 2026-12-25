import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../icons"
import "../secondmenu"
import "WallpaperLogic.js" as WallpaperLogic

/*
  Panel de fondos de pantalla de Caparazón Shell.

  Se carga como componente dentro del Loader del menú secundario con
  anchors.fill: parent. Tiene su propio Flickable porque el panel del menú no
  hace scroll; las tarjetas crecen por implicitHeight y todo el color sale de
  Theme. Permite activar el motor propio, elegir el esquema de color del
  fondo, la transición, la duración, el zoom lento y un fondo de la galería,
  o volver al wallpaper de KDE.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    property string filter: "all"

    readonly property var schemeOptions: [
        {
            key: "scheme-tonal-spot",
            label: "Tonal Spot",
            note: "Acento equilibrado con superficies neutras, el Material 3 clásico."
        },
        {
            key: "scheme-vibrant",
            label: "Vibrante",
            note: "Colores más saturados y vivos a partir del fondo."
        },
        {
            key: "scheme-expressive",
            label: "Expresivo",
            note: "Mezcla atrevida de tonos primarios y terciarios."
        },
        {
            key: "scheme-content",
            label: "Contenido",
            note: "La paleta sigue los colores dominantes de la imagen."
        },
        {
            key: "scheme-fidelity",
            label: "Fidelidad",
            note: "Conserva el color original del fondo con matices suaves."
        },
        {
            key: "scheme-neutral",
            label: "Neutral",
            note: "Superficies casi grises con un acento discreto."
        },
        {
            key: "scheme-monochrome",
            label: "Monocromo",
            note: "Un solo tono para toda la interfaz."
        },
        {
            key: "scheme-rainbow",
            label: "Arcoíris",
            note: "Más variedad de tonos derivados del fondo."
        },
        {
            key: "scheme-fruit-salad",
            label: "Ensalada de frutas",
            note: "Colores juguetones y contrastados."
        }
    ]

    readonly property var transitionOptions: [
        { key: "fade", label: "Fundido" },
        { key: "zoom", label: "Zoom" },
        { key: "slide", label: "Deslizamiento" }
    ]

    readonly property var filterOptions: [
        { key: "all", label: "Todos" },
        { key: "image", label: "Fijos" },
        { key: "animated", label: "Animados" },
        { key: "video", label: "Vídeos" }
    ]

    readonly property int galleryColumns: Math.max(2, Math.min(4,
        Math.floor((galleryCard.width - 24 + 8) / 132)))

    readonly property string foldersText: {
        const folders = WallpaperSettings.folders || [];
        return folders.length > 0
            ? folders.join(" · ")
            : "sin carpetas configuradas";
    }

    readonly property string engineStatus:
        WallpaperSettings.enabled && WallpaperSettings.current !== ""
            ? "Motor de Caparazón · " + root.currentWallpaperName()
            : "Fondo de KDE"

    readonly property var visibleWallpapers: {
        const all = WallpaperSettings.wallpapers || [];
        if (root.filter === "all")
            return all;
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            const item = all[i];
            if (!item)
                continue;
            const kind = WallpaperLogic.kindFor(item.path);
            if (kind === root.filter
                    || (root.filter === "animated" && kind === "video"))
                out.push(item);
        }
        return out;
    }

    function currentWallpaperName() {
        const current = String(WallpaperSettings.current || "");
        if (current.length === 0)
            return "Sin fondo";
        const all = WallpaperSettings.wallpapers || [];
        for (let i = 0; i < all.length; ++i) {
            const item = all[i];
            if (item && item.path === current && item.name)
                return String(item.name);
        }
        const base = WallpaperLogic.baseName(current);
        const dot = base.lastIndexOf(".");
        return dot > 0 ? base.slice(0, dot) : base;
    }

    function schemeNote(key) {
        for (let i = 0; i < root.schemeOptions.length; ++i) {
            if (root.schemeOptions[i].key === key)
                return root.schemeOptions[i].note;
        }
        return "";
    }

    function countFor(filterKey) {
        const all = WallpaperSettings.wallpapers || [];
        if (filterKey === "all")
            return all.length;
        let count = 0;
        for (let i = 0; i < all.length; ++i) {
            const item = all[i];
            if (!item)
                continue;
            const kind = WallpaperLogic.kindFor(item.path);
            if (kind === filterKey
                    || (filterKey === "animated" && kind === "video"))
                ++count;
        }
        return count;
    }

    Component.onCompleted: {
        if (!WallpaperSettings.scanning)
            WallpaperSettings.refresh();
    }

    Column {
        id: body

        width: root.width
        spacing: 10

        // ── Cabecera ───────────────────────────────────────────────────
        RowLayout {
            width: parent.width
            height: 44
            spacing: 10

            LineIcon {
                name: "wallpaper"
                size: 24
                color: Theme.m3Primary
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: "Fondos de pantalla"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.engineStatus
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            StyledSurface {
                id: kdeButton

                readonly property bool available: WallpaperSettings.enabled
                Layout.preferredWidth: kdeLabel.implicitWidth + 24
                Layout.preferredHeight: 38
                radius: Theme.radius
                variant: kdeMouse.containsMouse ? "focus" : "chip"
                showBorder: false

                Text {
                    id: kdeLabel

                    anchors.centerIn: parent
                    text: "Usar fondo de KDE"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    id: kdeMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: WallpaperSettings.clearToKde()
                }
            }

            StyledSurface {
                id: refreshButton

                Layout.preferredWidth: refreshLabel.implicitWidth + 24
                Layout.preferredHeight: 38
                radius: Theme.radius
                variant: refreshMouse.containsMouse ? "focus" : "chip"
                showBorder: false

                Text {
                    id: refreshLabel

                    anchors.centerIn: parent
                    text: WallpaperSettings.scanning
                        ? "Recargando…" : "Recargar"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    id: refreshMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: WallpaperSettings.refresh()
                }
            }
        }

        // ── Ajustes del motor ──────────────────────────────────────────
        ConfigCard {
            id: settingsCard

            width: body.width
            // El desplegable de esquema flota por encima de la galería
            // cuando está abierto.
            z: schemeDropdown.open ? 20 : 0
            title: "Ajustes de fondos"
            subtitle: "Motor propio, transición y paleta"
            iconKind: "wallpaper"
            contentSpacing: 8

            SettingSwitch {
                Layout.fillWidth: true
                label: "Usar motor de Caparazón"
                note: "En Plasma aplica el fondo con el plugin de Caparazón; en niri usa su capa propia."
                value: WallpaperSettings.enabled
                onToggled: WallpaperSettings.setEnabled(
                    !WallpaperSettings.enabled)
            }

            Text {
                Layout.fillWidth: true
                visible: WallpaperSettings.kdeSyncRunning
                    || WallpaperSettings.kdeSyncError !== ""
                text: WallpaperSettings.kdeSyncError !== ""
                    ? "No se pudo aplicar el fondo en KDE: "
                        + WallpaperSettings.kdeSyncError
                    : "Aplicando fondo en KDE…"
                color: WallpaperSettings.kdeSyncError !== ""
                    ? Theme.m3Error : Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            SettingSwitch {
                Layout.fillWidth: true
                label: "Colores del fondo"
                note: "Extrae una paleta Material 3 con matugen; sólo se aplica con el motor activo."
                value: WallpaperSettings.colorsFromWallpaper
                onToggled: WallpaperSettings.setColorsFromWallpaper(
                    !WallpaperSettings.colorsFromWallpaper)
            }

            RowLayout {
                id: schemeRow

                Layout.fillWidth: true
                spacing: 8
                // La fila entera se eleva: la lista del desplegable vive
                // dentro de este RowLayout y debe quedar por encima de los
                // controles siguientes (Transición, Duración, Zoom…).
                z: schemeDropdown.open ? 40 : 0

                Text {
                    text: "Esquema de color"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    Layout.preferredWidth: 108
                    elide: Text.ElideRight
                }

                DropdownChoice {
                    id: schemeDropdown

                    Layout.fillWidth: true
                    options: root.schemeOptions
                    value: WallpaperSettings.scheme
                    placeholder: "Esquema"
                    // Son nueve esquemas: mostrarlos todos evita depender de
                    // las flechas de desplazamiento del desplegable.
                    visibleRows: 9
                    onPicked: (key) => WallpaperSettings.setScheme(key)
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.schemeNote(WallpaperSettings.scheme)
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                text: "Transición"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            SegmentedChoice {
                Layout.fillWidth: true
                options: root.transitionOptions
                value: WallpaperSettings.transition
                onPicked: (key) => WallpaperSettings.setTransition(key)
            }

            SettingSlider {
                Layout.fillWidth: true
                label: "Duración"
                value: WallpaperSettings.transitionMs
                from: 200
                to: 1500
                step: 50
                suffix: " ms"
                onCommitted: (value) =>
                    WallpaperSettings.setTransitionMs(value)
            }

            SettingSwitch {
                Layout.fillWidth: true
                label: "Zoom lento"
                note: "Ken Burns suave en imágenes fijas; no se aplica a GIF ni vídeo."
                value: WallpaperSettings.kenBurns
                onToggled: WallpaperSettings.setKenBurns(
                    !WallpaperSettings.kenBurns)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                StyledSurface {
                    id: extractButton

                    readonly property bool available: WallpaperSettings.enabled
                        && WallpaperSettings.current !== ""
                        && !WallpaperSettings.extracting
                    Layout.preferredWidth: extractLabel.implicitWidth + 28
                    Layout.preferredHeight: 38
                    radius: Theme.radius
                    variant: extractButton.available ? "primary" : "chip"
                    showBorder: false

                    Text {
                        id: extractLabel

                        anchors.centerIn: parent
                        text: WallpaperSettings.extracting
                            ? "Extrayendo…" : "Extraer colores ahora"
                        color: extractButton.available
                            ? Theme.surfaceItemColor("primary")
                            : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: extractButton.available
                        cursorShape: enabled
                            ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: WallpaperSettings.extractColors()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (WallpaperSettings.extracting)
                            return "Extrayendo colores…";
                        if (WallpaperSettings.extractError !== "")
                            return WallpaperSettings.extractError;
                        if (WallpaperSettings.lastExtracted !== "")
                            return "Paleta lista: " + WallpaperLogic.baseName(
                                WallpaperSettings.lastExtracted);
                        return "La paleta se aplica al tema de la shell.";
                    }
                    color: WallpaperSettings.extractError !== ""
                        ? Theme.m3Error : Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Carpetas de fondos"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    StyledSurface {
                        id: pickFolderButton

                        Layout.preferredWidth: pickFolderLabel.implicitWidth + 26
                        Layout.preferredHeight: 32
                        radius: Theme.radius
                        variant: pickFolderHover.hovered
                            ? "primaryFocus" : "primary"
                        showBorder: false

                        Text {
                            id: pickFolderLabel

                            anchors.centerIn: parent
                            text: "Elegir carpeta…"
                            color: Theme.surfaceItemColor("primary")
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        HoverHandler {
                            id: pickFolderHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperSettings.chooseFolder()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: (WallpaperSettings.folders || []).length === 0
                    text: "Sin carpetas configuradas. Elige una carpeta para buscar fondos."
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }

                Repeater {
                    model: WallpaperSettings.folders || []

                    delegate: StyledSurface {
                        id: folderRow

                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 10
                        variant: "internalbg"
                        showBorder: false

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 5
                            spacing: 8

                            LineIcon {
                                name: "folder"
                                size: 16
                                color: Theme.iconTintMuted
                            }

                            Text {
                                Layout.fillWidth: true
                                text: String(folderRow.modelData || "")
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }

                            StyledSurface {
                                Layout.preferredWidth: removeLabel.implicitWidth + 16
                                Layout.preferredHeight: 24
                                radius: 8
                                variant: removeHover.hovered ? "focus" : "chip"
                                showBorder: false

                                Text {
                                    id: removeLabel
                                    anchors.centerIn: parent
                                    text: "Quitar"
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                HoverHandler {
                                    id: removeHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: WallpaperSettings.removeFolder(
                                        String(folderRow.modelData))
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: WallpaperSettings.pickError !== ""
                    text: WallpaperSettings.pickError
                    color: Theme.m3Error
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }
        }

        // ── Galería ────────────────────────────────────────────────────
        ConfigCard {
            id: galleryCard

            width: body.width
            title: "Galería de fondos"
            subtitle: {
                const total = (WallpaperSettings.wallpapers || []).length;
                return total > 0
                    ? total + " fondos disponibles"
                    : "Sin fondos escaneados";
            }
            iconKind: "wallpaper"
            contentSpacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: root.filterOptions

                    delegate: StyledSurface {
                        id: filterChip

                        required property var modelData

                        readonly property bool active:
                            root.filter === filterChip.modelData.key
                        Layout.preferredWidth: filterLabel.implicitWidth + 22
                        Layout.preferredHeight: 36
                        radius: Theme.radiusPill
                        variant: filterChip.active ? "primary" : "chip"
                        showBorder: false

                        Text {
                            id: filterLabel

                            anchors.centerIn: parent
                            text: filterChip.modelData.label
                                + " (" + root.countFor(
                                    filterChip.modelData.key) + ")"
                            color: filterChip.active
                                ? Theme.surfaceItemColor("primary")
                                : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.filter =
                                filterChip.modelData.key
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: WallpaperSettings.scanning
                    text: "Actualizando…"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }
            }

            Text {
                Layout.fillWidth: true
                visible: WallpaperSettings.scanError !== ""
                text: "No se pudieron leer los fondos: "
                    + WallpaperSettings.scanError
                color: Theme.m3Error
                font.family: Theme.fontUI
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: WallpaperSettings.scanning
                    && (WallpaperSettings.wallpapers || []).length === 0
                text: "Buscando fondos en " + root.foldersText + "…"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: !WallpaperSettings.scanning
                    && WallpaperSettings.scanError === ""
                    && (WallpaperSettings.wallpapers || []).length === 0
                text: "No hay fondos en " + root.foldersText
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: !WallpaperSettings.scanning
                    && (WallpaperSettings.wallpapers || []).length > 0
                    && root.visibleWallpapers.length === 0
                text: "No hay fondos de este tipo."
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            GridLayout {
                id: galleryGrid

                Layout.fillWidth: true
                visible: root.visibleWallpapers.length > 0
                columns: root.galleryColumns
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: root.visibleWallpapers

                    delegate: Rectangle {
                        id: wallpaperCard

                        required property var modelData

                        readonly property string path:
                            String(modelData.path || "")
                        readonly property string itemName:
                            String(modelData.name
                                || WallpaperLogic.baseName(path))
                        readonly property string kind:
                            WallpaperLogic.kindFor(path)
                        readonly property string thumb:
                            String(modelData.thumb || "")
                        readonly property string previewSource:
                            thumb.length > 0 ? thumb
                            : (kind === "image" ? path : "")
                        readonly property bool current:
                            WallpaperSettings.current === path
                        readonly property real thumbHeight: Math.max(48,
                            Math.round((Math.max(1, wallpaperCard.width - 12)
                                * 9) / 16))

                        Layout.fillWidth: true
                        Layout.preferredHeight: thumbHeight + 34
                        radius: Theme.radiusSmall
                        color: cardMouse.containsMouse
                            ? Theme.chipHover : Theme.chip
                        border.width: current ? 2 : 0
                        border.color: Theme.m3Primary
                        clip: true

                        Behavior on color {
                            ColorAnimation { duration: Theme.durFast }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight:
                                    wallpaperCard.thumbHeight
                                radius: Theme.radiusSmall
                                color: Theme.chipHover
                                clip: true

                                LineIcon {
                                    anchors.centerIn: parent
                                    visible: wallpaperCard.previewSource.length
                                            === 0
                                        || previewImage.status === Image.Error
                                    name: (wallpaperCard.kind === "video"
                                            || wallpaperCard.kind === "animated")
                                        ? "play" : "wallpaper"
                                    size: 24
                                    color: Theme.iconTintMuted
                                }

                                Image {
                                    id: previewImage

                                    anchors.fill: parent
                                    visible: wallpaperCard.previewSource.length
                                            > 0
                                        && status !== Image.Error
                                    source: WallpaperLogic.fileUrl(wallpaperCard.previewSource)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    sourceSize.width: 240
                                    sourceSize.height: 135
                                }

                                Rectangle {
                                    anchors {
                                        left: parent.left
                                        bottom: parent.bottom
                                        margins: 4
                                    }
                                    height: 16
                                    width: typeLabel.implicitWidth + 8
                                    radius: 4
                                    color: Theme.chipHover

                                    Text {
                                        id: typeLabel

                                        anchors.centerIn: parent
                                        text: WallpaperLogic.kindLabel(
                                            wallpaperCard.kind)
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: wallpaperCard.itemName
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: wallpaperCard.current
                                    ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        MouseArea {
                            id: cardMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperSettings.setCurrent(
                                wallpaperCard.path)
                        }
                    }
                }
            }
        }
    }
}

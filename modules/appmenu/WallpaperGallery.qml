import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "../wallpaper/WallpaperLogic.js" as WallpaperLogic

// Galería de fondos dentro del menú central (launcher).
//
// Lee el catálogo del singleton WallpaperSettings y lo presenta como una
// rejilla vertical desplazable de tarjetas con miniatura, nombre, tipo y
// marca de activo. Pulsar una tarjeta llama a WallpaperSettings.setCurrent()
// para cambiar el fondo al momento; el motor se enciende si estaba apagado.
// El panel usa un único Flickable vertical (sin scrolls anidados) y respeta
// la estética Material 3 opaca: superficies por tono, acento sólo para
// foco/estado y hover por opacidad en dos capas.
Item {
    id: root

    // Texto del buscador del menú; filtra por nombre o ruta del fondo.
    property string query: ""
    property string activeFilter: "all"
    // Tarjeta enfocada con el teclado (no tiene por qué ser la activa).
    property int selectedIndex: 0
    property string statusMessage: ""

    readonly property var allWallpapers: WallpaperSettings.wallpapers || []
    readonly property bool hasFolders: (WallpaperSettings.folders || []).length > 0
    readonly property string currentPath: String(WallpaperSettings.current || "")

    readonly property var filterOptions: [
        { key: "all",      label: "Todos" },
        { key: "image",    label: "Imágenes" },
        { key: "animated", label: "GIF" },
        { key: "video",    label: "Vídeos" }
    ]

    readonly property var filteredWallpapers: {
        const all = root.allWallpapers;
        const wanted = String(root.activeFilter || "all");
        const q = String(root.query || "").trim().toLowerCase();
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            const item = all[i];
            if (!item)
                continue;
            const path = String(item.path || "");
            if (path.length === 0)
                continue;
            const kind = WallpaperLogic.normalizeKind(item.kind, path);
            if (wanted !== "all" && kind !== wanted)
                continue;
            if (q.length > 0) {
                const name = root.itemName(item);
                const haystack = (name + " " + path + " "
                    + String(item.folder || "")).toLowerCase();
                if (haystack.indexOf(q) === -1)
                    continue;
            }
            out.push(item);
        }
        return out;
    }

    readonly property int safeIndex: Math.max(0, Math.min(
        root.selectedIndex, Math.max(0, root.filteredWallpapers.length - 1)))

    // Rejilla adaptable: las columnas se calculan según el ancho disponible y
    // cada tarjeta reparte el ancho restante para no dejar huecos laterales.
    readonly property int cardSpacing: 10
    readonly property int gridColumns: {
        const available = Math.max(1, Math.round(root.width));
        const minCard = 188;
        return Math.max(1, Math.floor(
            (available + root.cardSpacing) / (minCard + root.cardSpacing)));
    }
    readonly property int cardWidth: {
        const columns = Math.max(1, root.gridColumns);
        const usable = Math.max(1, Math.round(root.width)
            - (columns - 1) * root.cardSpacing);
        return Math.max(140, Math.floor(usable / columns));
    }
    readonly property real thumbHeight: Math.round((root.cardWidth - 12) * 9 / 16)
    readonly property int cardHeight: root.thumbHeight + 34

    readonly property string activeName: {
        const current = root.currentPath;
        if (current.length === 0)
            return "";
        for (let i = 0; i < root.allWallpapers.length; ++i) {
            const item = root.allWallpapers[i];
            if (item && String(item.path || "") === current)
                return root.itemName(item);
        }
        return root.nameFromPath(current);
    }

    readonly property string subtitleText: {
        const total = root.allWallpapers.length;
        const countText = total === 1 ? "1 fondo" : total + " fondos";
        if (!root.hasFolders)
            return countText + " · sin carpetas configuradas";
        if (WallpaperSettings.scanning && total === 0)
            return "Buscando fondos…";
        if (root.currentPath === "")
            return "Sin fondo activo · " + countText;
        const prefix = WallpaperSettings.enabled
            ? "Motor activo · " : "Fondo de KDE · ";
        return prefix + root.activeName + " · " + countText;
    }

    readonly property string emptyMessage: {
        if (WallpaperSettings.scanning && root.allWallpapers.length === 0)
            return "Buscando fondos en tus carpetas…";
        if (WallpaperSettings.scanError !== "")
            return "No se pudieron leer los fondos: " + WallpaperSettings.scanError;
        if (!root.hasFolders)
            return "Aún no hay carpetas de fondos configuradas.\nAñádelas en Ajustes → Fondos de pantalla.";
        if (root.allWallpapers.length === 0)
            return "No hay fondos en las carpetas configuradas.";
        if (String(root.query || "").trim().length > 0)
            return "Ningún fondo coincide con la búsqueda.";
        return "No hay fondos de este tipo.";
    }

    readonly property bool footerError: WallpaperSettings.extractError !== ""
        || WallpaperSettings.kdeSyncError !== ""

    readonly property string footerText: {
        if (WallpaperSettings.extractError !== "")
            return "No se pudieron extraer los colores: "
                + WallpaperSettings.extractError;
        if (WallpaperSettings.kdeSyncError !== "")
            return "Aviso al aplicar el fondo en KDE: "
                + WallpaperSettings.kdeSyncError;
        if (root.statusMessage !== "")
            return root.statusMessage;
        if (root.filteredWallpapers.length > 0)
            return "Pulsa una tarjeta para aplicarla · rueda o flechas para desplazarte";
        return "";
    }

    function nameFromPath(path) {
        const base = WallpaperLogic.baseName(String(path || ""));
        const dot = base.lastIndexOf(".");
        return dot > 0 ? base.slice(0, dot) : base;
    }

    function itemName(item) {
        const path = String(item && item.path || "");
        const name = String(item && item.name || "").trim();
        return name.length > 0 ? name : root.nameFromPath(path);
    }

    function kindOf(item) {
        const path = String(item && item.path || "");
        return WallpaperLogic.normalizeKind(item && item.kind, path);
    }

    function kindText(item) {
        return WallpaperLogic.kindLabel(root.kindOf(item));
    }

    function previewSource(item) {
        const path = String(item && item.path || "");
        const thumb = String(item && item.thumb || "");
        if (thumb.length > 0)
            return thumb;
        return root.kindOf(item) === "image" ? path : "";
    }

    function countFor(filterKey) {
        const all = root.allWallpapers;
        if (filterKey === "all")
            return all.length;
        let count = 0;
        for (let i = 0; i < all.length; ++i) {
            const item = all[i];
            if (item && root.kindOf(item) === filterKey)
                ++count;
        }
        return count;
    }

    function setFilter(key) {
        const next = String(key || "all");
        if (root.activeFilter === next)
            return;
        root.activeFilter = next;
        root.selectedIndex = 0;
        root.statusMessage = "";
        root.scrollToSelection(false);
    }

    function select(index, scroll) {
        const list = root.filteredWallpapers;
        if (!list || list.length === 0) {
            root.selectedIndex = 0;
            return;
        }
        const clamped = Math.max(0, Math.min(index, list.length - 1));
        if (root.selectedIndex !== clamped)
            root.selectedIndex = clamped;
        if (scroll)
            root.scrollToSelection(true);
    }

    // Navegación por la rejilla: izquierda/derecha avanzan una tarjeta y
    // arriba/abajo una fila completa, sin salir del catálogo.
    function moveSelection(direction) {
        const list = root.filteredWallpapers;
        if (!list || list.length === 0)
            return;
        const count = list.length;
        const columns = Math.max(1, root.gridColumns);
        let next = root.safeIndex;
        if (direction === "left")
            next = Math.max(0, next - 1);
        else if (direction === "right")
            next = Math.min(count - 1, next + 1);
        else if (direction === "up")
            next = Math.max(0, next - columns);
        else
            next = Math.min(count - 1, next + columns);
        if (root.selectedIndex !== next)
            root.selectedIndex = next;
        root.statusMessage = "";
        root.scrollToSelection(true);
    }

    // Al desplazar la rejilla con la rueda o un gesto táctil, la selección
    // sigue a la primera tarjeta visible para que Enter aplique lo que se ve.
    function syncSelectionToView() {
        const list = root.filteredWallpapers;
        if (!list || list.length === 0)
            return;
        const columns = Math.max(1, root.gridColumns);
        const step = root.cardHeight + root.cardSpacing;
        if (step <= 0)
            return;
        const row = Math.max(0, Math.floor(galleryFlick.contentY / step));
        const index = Math.min(list.length - 1, row * columns);
        if (root.selectedIndex !== index) {
            root.selectedIndex = index;
            root.statusMessage = "";
        }
    }

    function activateCurrent() {
        const list = root.filteredWallpapers;
        if (!list || list.length === 0)
            return;
        const item = list[root.safeIndex];
        if (item)
            root.applyWallpaper(String(item.path || ""));
    }

    function applyWallpaper(path) {
        const target = String(path || "").trim();
        if (target.length === 0)
            return;
        const name = root.itemName({ path: target });
        const applied = WallpaperSettings.setCurrent(target);
        // setCurrent enciende el motor por sí mismo; se conserva esta
        // comprobación para cubrir cualquier estado apagado previo.
        if (!WallpaperSettings.enabled)
            WallpaperSettings.setEnabled(true);
        root.statusMessage = applied
            ? "Fondo aplicado: " + name
            : "Ese fondo ya está activo: " + name;
    }

    function scrollToSelection(animate) {
        if (galleryFlick.height <= 0 || galleryFlick.contentHeight <= 0)
            return;
        const columns = Math.max(1, root.gridColumns);
        const step = root.cardHeight + root.cardSpacing;
        const list = root.filteredWallpapers;
        const index = list && list.length > 0 ? root.safeIndex : 0;
        const row = Math.floor(index / columns);
        const maxY = Math.max(0, galleryFlick.contentHeight - galleryFlick.height);
        const target = Math.max(0, Math.min(
            row * step - (galleryFlick.height - root.cardHeight) / 2, maxY));
        scrollAnim.stop();
        if (animate && !galleryFlick.dragging && !galleryFlick.moving) {
            scrollAnim.to = target;
            scrollAnim.start();
        } else {
            galleryFlick.contentY = target;
        }
    }

    function clampSelection() {
        const count = root.filteredWallpapers.length;
        if (count === 0) {
            if (root.selectedIndex !== 0)
                root.selectedIndex = 0;
            return;
        }
        if (root.selectedIndex >= count)
            root.selectedIndex = count - 1;
        if (root.selectedIndex < 0)
            root.selectedIndex = 0;
        Qt.callLater(function() {
            if (root.visible)
                root.scrollToSelection(false);
        });
    }

    onFilteredWallpapersChanged: root.clampSelection()
    onQueryChanged: {
        root.selectedIndex = 0;
        root.statusMessage = "";
    }
    onVisibleChanged: {
        if (!root.visible) {
            scrollAnim.stop();
            return;
        }
        root.statusMessage = "";
        root.clampSelection();
        Qt.callLater(function() {
            if (root.visible)
                root.scrollToSelection(false);
        });
    }

    NumberAnimation {
        id: scrollAnim
        target: galleryFlick
        property: "contentY"
        duration: Theme.dur
        easing.type: Easing.OutQuart
    }

    // ── Cabecera ───────────────────────────────────────────────────────
    Item {
        id: header
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: 32

        Row {
            anchors {
                left: parent.left
                right: refreshButton.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 8

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18

                LineIcon {
                    id: headerLineIcon
                    anchors.centerIn: parent
                    name: "wallpaper"
                    size: 18
                    color: Theme.m3Primary
                }

                IconImage {
                    anchors.centerIn: parent
                    visible: !headerLineIcon.available
                    implicitSize: 18
                    source: IconResolver.source("preferences-desktop-wallpaper",
                        "image-x-generic")
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.m3Primary
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 26
                spacing: 1

                Text {
                    width: parent.width
                    text: "Fondos de pantalla"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    width: parent.width
                    text: root.subtitleText
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }

        StyledSurface {
            id: refreshButton
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            width: refreshRow.implicitWidth + 20
            height: 28
            radius: 14
            variant: refreshHover.hovered ? "focus" : "chip"
            showBorder: false

            Row {
                id: refreshRow
                anchors.centerIn: parent
                spacing: 5

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13

                    LineIcon {
                        id: refreshLineIcon
                        anchors.centerIn: parent
                        name: "refresh"
                        size: 13
                        color: Theme.iconTintMuted
                    }

                    IconImage {
                        anchors.centerIn: parent
                        visible: !refreshLineIcon.available
                        implicitSize: 13
                        source: IconResolver.source("view-refresh", "view-refresh")
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.iconTintMuted
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: WallpaperSettings.scanning ? "Recargando…" : "Recargar"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }

            HoverHandler {
                id: refreshHover
                cursorShape: Qt.PointingHandCursor
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: WallpaperSettings.refresh()
            }
        }
    }

    // ── Filtros por tipo ───────────────────────────────────────────────
    Item {
        id: filterBar
        anchors {
            top: header.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
        }
        height: 26

        Row {
            id: filterRow
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            spacing: 6

            Repeater {
                model: root.filterOptions

                delegate: StyledSurface {
                    id: filterChip
                    required property var modelData
                    readonly property bool active:
                        root.activeFilter === filterChip.modelData.key

                    width: filterLabel.implicitWidth + 20
                    height: 26
                    radius: 13
                    variant: filterChip.active ? "primary" : "chip"
                    showBorder: false

                    StyledSurface {
                        anchors.fill: parent
                        variant: "focus"
                        radius: 13
                        showBorder: false
                        opacity: !filterChip.active && filterHover.hovered ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.durFast
                                easing.type: Easing.OutQuart
                            }
                        }
                    }

                    Text {
                        id: filterLabel
                        anchors.centerIn: parent
                        text: filterChip.modelData.label + " ("
                            + root.countFor(filterChip.modelData.key) + ")"
                        color: filterChip.active
                            ? Theme.surfaceItemColor("primary") : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: filterHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setFilter(filterChip.modelData.key)
                    }
                }
            }
        }

        Text {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            visible: WallpaperSettings.scanning && root.allWallpapers.length > 0
            text: "Actualizando…"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
        }
    }

    // ── Galería en rejilla (desplazamiento vertical) ───────────────────
    Item {
        id: galleryArea
        anchors {
            top: filterBar.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
            bottom: footer.top
            bottomMargin: 4
        }
        clip: true

        Flickable {
            id: galleryFlick
            anchors.fill: parent
            contentWidth: width
            contentHeight: Math.max(galleryFlick.height,
                galleryGrid.implicitHeight + 4)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            visible: root.filteredWallpapers.length > 0

            onMovementStarted: scrollAnim.stop()
            onFlickEnded: root.syncSelectionToView()

            // Rueda y touchpad desplazan la rejilla arriba/abajo sin mover
            // la selección fuera de lo visible.
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    const maxY = Math.max(0,
                        galleryFlick.contentHeight - galleryFlick.height);
                    if (maxY <= 0)
                        return;
                    const pixel = event.pixelDelta ? event.pixelDelta.y : 0;
                    const angle = event.angleDelta ? event.angleDelta.y : 0;
                    const delta = pixel !== 0 ? pixel : (angle / 120) * 88;
                    if (delta === 0)
                        return;
                    galleryFlick.contentY = Math.max(0, Math.min(
                        maxY, galleryFlick.contentY - delta));
                    root.syncSelectionToView();
                    event.accepted = true;
                }
            }

            Grid {
                id: galleryGrid
                x: 0
                y: 2
                width: galleryFlick.width
                columns: Math.max(1, root.gridColumns)
                spacing: root.cardSpacing

                Repeater {
                    model: root.filteredWallpapers

                    delegate: Rectangle {
                        id: wallpaperCard
                        required property var modelData
                        required property int index

                        readonly property string path:
                            String(wallpaperCard.modelData.path || "")
                        readonly property bool current:
                            root.currentPath === wallpaperCard.path
                        readonly property bool selected:
                            root.safeIndex === index
                            && root.filteredWallpapers.length > 0
                        readonly property string preview:
                            root.previewSource(wallpaperCard.modelData)
                        readonly property string kind:
                            root.kindOf(wallpaperCard.modelData)

                        width: root.cardWidth
                        height: root.cardHeight
                        radius: Theme.radiusSmall
                        color: Theme.chip
                        clip: true

                        // Hover por opacidad en una capa aparte para no
                        // interpolar colores hacia transparente.
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: Theme.chipHover
                            opacity: cardHover.hovered ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast
                                    easing.type: Easing.OutQuart
                                }
                            }
                        }

                        Column {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            Rectangle {
                                width: parent.width
                                height: root.thumbHeight
                                radius: Theme.radiusSmall
                                color: Theme.chipHover
                                clip: true

                                Image {
                                    id: previewImage
                                    anchors.fill: parent
                                    visible: wallpaperCard.preview.length > 0
                                        && status !== Image.Error
                                    source: wallpaperCard.preview.length > 0
                                        ? WallpaperLogic.fileUrl(wallpaperCard.preview)
                                        : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    sourceSize.width: 264
                                    sourceSize.height: 148
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    visible: wallpaperCard.preview.length === 0
                                        || previewImage.status === Image.Error

                                    Item {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 24
                                        height: 24

                                        LineIcon {
                                            id: cardFallbackIcon
                                            anchors.centerIn: parent
                                            name: wallpaperCard.kind === "image"
                                                ? "wallpaper" : "play"
                                            size: 22
                                            color: Theme.iconTintMuted
                                        }

                                        IconImage {
                                            anchors.centerIn: parent
                                            visible: !cardFallbackIcon.available
                                            implicitSize: 22
                                            source: IconResolver.source(
                                                wallpaperCard.kind === "image"
                                                    ? "preferences-desktop-wallpaper"
                                                    : "media-playback-start",
                                                "image-x-generic")
                                            layer.enabled: true
                                            layer.effect: MultiEffect {
                                                colorization: 1.0
                                                colorizationColor: Theme.iconTintMuted
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        visible: wallpaperCard.kind !== "image"
                                        text: root.kindText(wallpaperCard.modelData)
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }
                                }

                                Rectangle {
                                    anchors {
                                        left: parent.left
                                        bottom: parent.bottom
                                        margins: 5
                                    }
                                    width: typeLabel.implicitWidth + 10
                                    height: 17
                                    radius: 5
                                    color: Theme.chipHover

                                    Text {
                                        id: typeLabel
                                        anchors.centerIn: parent
                                        text: root.kindText(wallpaperCard.modelData)
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }
                                }

                                StyledSurface {
                                    anchors {
                                        top: parent.top
                                        right: parent.right
                                        topMargin: 5
                                        rightMargin: 5
                                    }
                                    visible: wallpaperCard.current
                                    width: activeLabel.implicitWidth + 14
                                    height: 18
                                    radius: 9
                                    variant: "primary"
                                    showBorder: false

                                    Text {
                                        id: activeLabel
                                        anchors.centerIn: parent
                                        text: "Activo"
                                        color: Theme.surfaceItemColor("primary")
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: root.itemName(wallpaperCard.modelData)
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: wallpaperCard.current
                                    ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        // Foco de teclado: contorno de acento de 1 px, como
                        // el foco de búsqueda del menú.
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.width: wallpaperCard.selected ? 1 : 0
                            border.color: Theme.m3Primary
                        }

                        HoverHandler {
                            id: cardHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.select(index, false);
                                root.applyWallpaper(wallpaperCard.path);
                            }
                        }
                    }
                }
            }
        }

        // Estados vacíos, de carga y de error.
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 24, 360)
            spacing: 8
            visible: root.filteredWallpapers.length === 0

            Item {
                width: parent.width
                height: 28

                Item {
                    anchors.centerIn: parent
                    width: 28
                    height: 28

                    LineIcon {
                        id: emptyLineIcon
                        anchors.centerIn: parent
                        name: "wallpaper"
                        size: 26
                        color: Theme.iconTintMuted
                    }

                    IconImage {
                        anchors.centerIn: parent
                        visible: !emptyLineIcon.available
                        implicitSize: 26
                        source: IconResolver.source("preferences-desktop-wallpaper",
                            "image-x-generic")
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.iconTintMuted
                        }
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.emptyMessage
                color: WallpaperSettings.scanError !== ""
                    ? Theme.m3Error : Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Item {
                width: parent.width
                height: 30
                visible: WallpaperSettings.scanError !== ""

                StyledSurface {
                    anchors.centerIn: parent
                    width: retryLabel.implicitWidth + 24
                    height: 30
                    radius: 15
                    variant: retryHover.hovered ? "primaryFocus" : "primary"
                    showBorder: false

                    Text {
                        id: retryLabel
                        anchors.centerIn: parent
                        text: "Reintentar"
                        color: Theme.surfaceItemColor("primary")
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: retryHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WallpaperSettings.refresh()
                    }
                }
            }
        }
    }

    // ── Pie de estado ──────────────────────────────────────────────────
    Item {
        id: footer
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 18

        Text {
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            text: root.footerText
            color: root.footerError ? Theme.m3Error : Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }
}
